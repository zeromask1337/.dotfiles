"""Opt-in live smoke test for the OpenCode v2 launch sequence used by T3."""
from base64 import b64encode
from http.client import HTTPConnection
import json
import os
from pathlib import Path
import secrets
import select
import signal
import socket
import subprocess
import time


def check(launcher):
    env = dict(os.environ, PATH="/usr/bin:/bin", OPENCODE_PASSWORD=secrets.token_urlsafe(32))
    env.pop("OPENCODE_SERVER_PASSWORD", None)
    version = subprocess.check_output([launcher, "--version"], env=env, text=True, timeout=10)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    with subprocess.Popen(
        [launcher, "serve", "--hostname=127.0.0.1", f"--port={port}"],
        env=env, cwd=Path.home(), start_new_session=True,
        stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    ) as server:
        try:
            # T3 reads the listening URL from stdout, then verifies /api/info.
            deadline = time.monotonic() + 30
            output = b""
            while f"server listening on http://127.0.0.1:{port}".encode() not in output.lower():
                remaining = max(0, deadline - time.monotonic())
                if not select.select([server.stdout], [], [], remaining)[0]:
                    raise TimeoutError("OpenCode did not announce its URL within 30 seconds")
                chunk = os.read(server.stdout.fileno(), 4096)
                if not chunk:
                    raise RuntimeError("OpenCode exited before announcing its URL. Check infisical login status "
                                       "and the Agents and Services project links.")
                output += chunk
            auth = b64encode(f"opencode:{env['OPENCODE_PASSWORD']}".encode()).decode()
            client = HTTPConnection("127.0.0.1", port, timeout=5)
            try:
                client.request("GET", "/api/info")
                response = client.getresponse()
                response.read()
                if response.status != 401:
                    raise RuntimeError("Expected HTTP 401 without the generated password")

                def get(path):
                    client.request("GET", path, headers={"Authorization": f"Basic {auth}"})
                    response = client.getresponse()
                    if response.status != 200:
                        raise RuntimeError(f"OpenCode rejected {path} (HTTP {response.status})")
                    return json.load(response)

                info = get("/api/info")
                if not isinstance(info["pid"], int) or info["version"] != version.strip().split()[-1].lstrip("v"):
                    raise RuntimeError("OpenCode server and CLI versions differ")
                print(f"OpenCode {info['version']} accepted the T3 password on loopback.")
                config = json.loads((Path.home() / ".config/opencode/opencode.json").read_text())
                # Plugins populate the model list asynchronously after startup.
                deadline = time.monotonic() + 15
                while not any(f"{m['providerID']}/{m['modelID']}" == config["model"] and m["enabled"]
                              for m in get("/api/model")["data"]):
                    if time.monotonic() >= deadline:
                        raise RuntimeError("The configured model was not enabled in the T3 server")
                    time.sleep(0.5)
                print(f"Model {config['model']} is enabled.")
            finally:
                client.close()
        finally:
            if server.poll() is None:
                os.killpg(server.pid, signal.SIGTERM)
                try:
                    server.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    os.killpg(server.pid, signal.SIGKILL)


if __name__ == "__main__":
    check(Path.home() / ".config/scripts/opencode-t3-setup")
