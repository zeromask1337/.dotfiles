"""Offline smoke tests against the installed mise and Git, with synthetic user data."""
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LINUX = platform.system() == "Linux"
MISE = shutil.which("mise")


class Dotfiles(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name).resolve()
        self.repo = self.home / ".dotfiles"
        self.cfg = self.home / ".config"
        self.source = self.home / "source"
        self.bin = self.home / "bin"
        self.bin.mkdir()
        (self.bin / "mise").symlink_to(MISE)
        self.stub("crontab", 'if [ "$1" = -l ]; then cat "$HOME/cron"; else cp "$1" "$HOME/cron"; fi')
        self.env = dict(HOME=str(self.home), USER="dotfiles-test",
                        PATH=f"{self.bin}:/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin",
                        MISE_OFFLINE="1", MISE_SELF_UPDATE_AUTO="0", MISE_AUTO_INSTALL="0",
                        MISE_TASK_RUN_AUTO_INSTALL="0", MISE_TRUSTED_CONFIG_PATHS=str(self.home),
                        GIT_CONFIG_NOSYSTEM="1", GIT_ALLOW_PROTOCOL="file", NO_COLOR="1", CI="true")
        files = subprocess.check_output(
            ["git", "ls-files", "-coz", "--exclude-standard"], cwd=ROOT
        ).decode().split("\0")
        for name in files:
            if not name or not (ROOT / name).is_file():
                continue
            if name in (".config/tailscale/ssh_known_hosts", ".config/configstore/lighthouse.json"):
                continue
            path = self.source / name
            path.parent.mkdir(exist_ok=True, parents=True)
            shutil.copy2(ROOT / name, path)
        self.cmd("git", "init", "-q", "-b", "master", self.source)
        self.commit("fixture")

    def cmd(self, *args, cwd=None, fail=False):
        result = subprocess.run(args, cwd=cwd or self.home, env=self.env, capture_output=True,
                                text=True, timeout=60)
        detail = f"{args}\n{result.stdout}\n{result.stderr}"
        self.assertEqual(result.returncode != 0, fail, detail)
        self.assertNotIn("unknown key", result.stderr, detail)
        self.assertNotIn("unknown field", result.stderr, detail)
        return result.stdout + (result.stderr if fail else "")

    def commit(self, msg):
        self.cmd("git", "add", "-A", cwd=self.source)
        self.cmd("git", "-c", "user.name=Test", "-c", "user.email=test@example.com",
                 "commit", "-qm", msg, cwd=self.source)

    def stub(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/sh\nset -eu\n" + body + "\n")
        path.chmod(0o755)

    def bootstrap(self):
        self.cmd("mise", "bootstrap", "--from", self.source.as_uri(),
                 "--from-dir", self.repo, "--config-dir", ".config/mise", "--only", "dotfiles", "-y")

    def check_links(self):
        self.assertTrue((self.cfg / "mise").is_symlink())
        entries = json.loads(self.cmd("mise", "dotfiles", "status", "--json"))["files"]
        self.assertGreater(len(entries), 20)
        self.assertTrue(all(f["state"] == "applied" for f in entries), entries)
        for name in ("hypr/game-mode.lua", "hypr/input.lua", "hypr/bindings.lua", "xkb/rules/evdev",
                     "xkb/symbols/localkeys", "zsh/omarchy.zsh", "tailscale/boot.conf"):
            self.assertEqual((self.cfg / name).is_symlink(), LINUX, name)
        for name in ("linearmouse/linearmouse.json", "zsh/macos.zsh"):
            self.assertEqual((self.cfg / name).is_symlink(), not LINUX, name)
        spaceman = self.home / "Library/Application Support/Spaceman/config.toml"
        self.assertEqual(spaceman.is_symlink(), not LINUX)
        if not LINUX:
            self.assertTrue(spaceman.samefile(self.repo / ".config/spaceman/config.toml"))
        self.assertTrue((self.home / ".local/bin/opencode-t3-setup").is_file())
        self.assertFalse((self.cfg / "lazygit").is_symlink())
        preview = self.cmd("mise", "dotfiles", "apply", "--dry-run")
        self.assertFalse([line for line in preview.splitlines() if "scripts/check-layout" not in line])
        self.assertEqual(self.cmd("git", "status", "--porcelain", cwd=self.repo), "")

    def test_bootstrap(self):
        self.bootstrap()
        self.check_links()
        for file in [self.home / ".zprofile", self.home / ".zshrc", *self.cfg.glob("zsh/*.zsh")]:
            self.cmd("zsh", "-fn", file)
        self.env["PATH"] += ":/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin"
        self.env["AGENT_BROWSER_CONFIG"] = str(self.cfg / "agent-browser/real-profile.json")
        self.cmd("zsh", "-fc", 'source "$HOME/.zprofile"; source "$HOME/.zprofile"; '
                 '[[ "$path[1]" == "$HOME/.local/bin" && -z ${AGENT_BROWSER_CONFIG-} ]] && '
                 '[[ $OSTYPE != linux* || $PATH != *linuxbrew* ]]')
        self.cmd("zsh", "-fic", 'source "$HOME/.zshrc"; alias oc; [[ $path[1] == $HOME/.local/bin ]]')

    def test_native_packages(self):
        self.bootstrap()
        managers = json.loads(self.cmd("mise", "bootstrap", "packages", "status", "--json"))
        if LINUX:
            self.assertEqual(set(managers), {"pacman"})
            packages = {p["package"] for p in managers["pacman"]["packages"]}
            self.assertTrue({"github-cli", "go-yq", "timew", "wl-clipboard", "keyd"} <= packages)
            if shutil.which("pacman"):
                available = set(self.cmd("pacman", "-Slq").splitlines())
                if available:
                    self.assertFalse(packages - available)
        else:
            self.assertEqual(set(managers), {"brew", "brew-cask"})

    def test_legacy_config(self):
        self.cmd("git", "clone", "-q", self.source, self.repo)
        self.cfg.symlink_to(".dotfiles/.config")
        for file in ("lazygit/state.yml", "private/app.data", "tailscale/ssh_known_hosts", "opencode/.env"):
            path = self.cfg / file
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_text("untouched")
        error = self.cmd("mise", "bootstrap", "--only", "dotfiles", "--force-dotfiles", "-y", fail=True)
        self.assertIn("Refusing to apply", error)
        self.assertTrue((self.repo / ".config/nvim/init.lua").is_file())
        self.cmd("python3", "scripts/migrate.py", cwd=self.repo)
        self.assertFalse(self.cfg.is_symlink())
        for file in ("lazygit/state.yml", "private/app.data", "tailscale/ssh_known_hosts", "opencode/.env"):
            self.assertEqual((self.cfg / file).read_text(), "untouched")
            self.assertFalse((self.repo / ".config" / file).exists())
        self.check_links()

    def test_legacy_app_links(self):
        self.cmd("git", "clone", "-q", self.source, self.repo)
        self.cfg.mkdir()
        local_bin = self.home / ".local/bin"
        local_bin.mkdir(parents=True)
        old = local_bin / "opencode-retired"
        old.symlink_to(self.repo / ".config/scripts/opencode-retired")
        custom = local_bin / "opencode-custom"
        custom.symlink_to(self.home / "other/opencode-custom")
        current = local_bin / "opencode-current"
        current.symlink_to(self.repo / ".config/scripts/opencode-t3-setup")
        for name in ("mise", "lazygit", "timewarrior", "tailscale", "kanata", "linearmouse"):
            (self.cfg / name).symlink_to(self.repo / ".config" / name)
        (self.cfg / "tailscale/authkey").write_text("private fixture")
        if LINUX:
            shutil.copytree(self.repo / ".config/xkb", self.cfg / "xkb")
        self.cmd("python3", "scripts/migrate.py", cwd=self.repo)
        self.assertFalse(old.is_symlink())
        self.assertTrue(custom.is_symlink())
        self.assertTrue(current.is_file())
        self.assertEqual((self.cfg / "tailscale/authkey").read_text(), "private fixture")
        self.assertFalse((self.cfg / "linearmouse").is_symlink())
        self.check_links()

    def test_sync(self):
        self.bootstrap()
        (self.source / "README.md").write_text("fast-forward\n")
        self.commit("advance")
        self.cmd("scripts/sync", cwd=self.repo)
        self.assertEqual((self.repo / "README.md").read_text(), "fast-forward\n")
        (self.repo / "README.md").write_text("local edits")
        self.cmd("scripts/sync", cwd=self.repo, fail=True)
        self.assertEqual((self.repo / "README.md").read_text(), "local edits")
        self.cmd("git", "-c", "user.name=Test", "-c", "user.email=test@example.com",
                 "commit", "-qam", "local commit", cwd=self.repo)
        head = self.cmd("git", "rev-parse", "HEAD", cwd=self.repo)
        (self.source / "README.md").write_text("different remote change")
        self.commit("diverge")
        self.cmd("scripts/sync", cwd=self.repo, fail=True)
        self.assertEqual(self.cmd("git", "rev-parse", "HEAD", cwd=self.repo), head)
        self.assertEqual((self.repo / "README.md").read_text(), "local edits")

    def test_retire_cron(self):
        other = "15 9 * * * echo custom\n"
        cron = self.home / "cron"
        cron.write_text('# Crontab managed in ~/.dotfiles/.config/cron/crontab\n' + other +
                        '0 3 * * * mkdir -p "$HOME/.local/state/cron" && brew upgrade >> "$HOME/.local/state/cron/brew-upgrade.log" 2>&1\n')
        self.cmd("scripts/retire-jobs", cwd=self.source)
        self.assertIn(other, cron.read_text())
        self.assertNotIn("brew upgrade", cron.read_text())

    def test_tailscale_starting(self):
        config = self.cfg / "tailscale"
        config.mkdir(parents=True)
        # Override the resolved binary in this fixture even on a real Arch host.
        (config / "boot.conf").write_text('TSCTL="$HOME/bin/tailscale"\nsleep() { :; }\n')
        self.stub("tailscale", """
if [ "$1" = status ]; then
    head -1 "$HOME/states"
    tail -n +2 "$HOME/states" > "$HOME/next"
    mv "$HOME/next" "$HOME/states"
else
    echo "$*"
fi""")
        (self.home / "states").write_text(
            "".join(json.dumps({"BackendState": s}) + "\n" for s in ("NoState", "Starting", "Running")))
        out = self.cmd(".config/scripts/tailscale-boot", cwd=self.source)
        self.assertEqual(out.strip(), "set --ssh=1 --accept-routes=0 --accept-dns=1")

    def test_opencode_version_before_login(self):
        self.bootstrap()
        # T3 probes the binary even on a new host with no project links or login.
        self.stub("infisical", 'echo "unexpected secret lookup" >&2; exit 1')
        self.stub("opencode", 'test "$1" = --version && echo "opencode v2.5.1"')
        for tool in ("infisical", "opencode"):
            (self.home / ".local/bin" / tool).symlink_to(self.bin / tool)
        version = self.cmd(self.home / ".local/bin/opencode-t3-setup", "--version")
        # Arch prefers the installed /usr/bin/opencode over the desktop wrapper.
        self.assertRegex(version.strip(), r"^(?:opencode )?v?\d+\.\d+\.\d+(?:[-+][\w.+-]+)?$")

    def test_opencode_launcher(self):
        self.bootstrap()
        launcher = self.home / ".local/bin/opencode-t3-setup"
        self.assertTrue(launcher.samefile(self.cfg / "scripts/opencode-t3-setup"))
        # Inspect the nested command without fetching secrets or running a server.
        self.stub("infisical", 'printf "%s\\n" "$@"')
        (self.home / ".local/bin/infisical").symlink_to(self.bin / "infisical")
        args = ["serve", "--hostname=127.0.0.1", "--port=4567"]
        projects = self.home / ".infisical/projects"
        for project, filename in (("agents", ".infisical.yaml"), ("services", ".infisical.json")):
            error = self.cmd(launcher, *args, fail=True)
            self.assertIn(f"Missing Infisical project '{project}'", error)
            (projects / project).mkdir(parents=True)
            (projects / project / filename).touch()

        def run_args(project):
            return ["secrets-manager", "run", "--log-level", "warn", "--project-config-dir",
                    str(projects / project), "--env", "dev", "--"]

        launch = self.cmd(launcher, *args).splitlines()
        binary = "/usr/bin/opencode" if LINUX and os.access("/usr/bin/opencode", os.X_OK) else "opencode"
        self.assertEqual(launch, [*run_args("agents"), "infisical", *run_args("services"), binary, *args])
        self.stub("infisical", 'echo "login required" >&2; exit 1')
        self.assertEqual(self.cmd(launcher, *args, fail=True).strip(), "login required")

    def test_editor_shallow_restore(self):
        plugin = self.home / ".local/share/nvim/lazy/example"
        pin = self.cmd("git", "rev-parse", "HEAD", cwd=self.source).strip()
        (self.source / "README.md").write_text("newer version")
        self.commit("advance")
        self.cmd("git", "clone", "--depth=1", self.source.as_uri(), plugin)
        self.cmd("git", "cat-file", "-e", pin, cwd=plugin, fail=True)
        lock = self.source / ".config/nvim/lazy-lock.json"
        original = json.dumps({"example": {"branch": "master", "commit": pin}})
        lock.write_text(original)
        self.stub("nvim", 'test -f "$DOTFILES_NVIM_LOCKFILE"')
        self.cmd("scripts/editor", cwd=self.source)
        self.cmd("git", "cat-file", "-e", pin, cwd=plugin)
        self.stub("nvim", 'echo "{}" > "$DOTFILES_NVIM_LOCKFILE"')
        self.cmd("scripts/editor", cwd=self.source, fail=True)
        self.assertEqual(lock.read_text(), original)


if __name__ == "__main__":
    unittest.main(verbosity=2)
