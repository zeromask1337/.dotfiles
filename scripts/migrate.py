#!/usr/bin/env python3
"""Replace the old directory links without applying anything through them."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

home = Path.home().resolve()
repo = home / ".dotfiles"
state = home / ".local/state/dotfiles"
if Path.cwd().resolve() != repo.resolve() or not (repo / ".git").exists():
    raise SystemExit("Run this from ~/.dotfiles.")
if not (home / ".config/mise/config.toml").samefile(repo / ".config/mise/config.toml"):
    raise SystemExit("Expected mise to be loaded from this checkout.")

def run(*args):
    return subprocess.check_output(args, text=True)

# Ask mise for the selected OS variants. Never reimplement its selector logic.
entries = json.loads(run("mise", "dotfiles", "status", "--json"))["files"]
links = {Path(f["target"][2:]) for f in entries if f["target"].startswith("~/.config/")}
if Path(".config/scripts") not in links or Path(".config/zsh/environment.zsh") not in links:
    raise SystemExit("Missing dotfile declarations. Check the installed version of mise.")
links.add(Path(".config/mise"))
if any(".." in rel.parts or not (repo / rel).exists() for rel in links):
    raise SystemExit("Missing or invalid source. Check mise dotfiles status.")

# Keep inactive platform files in Git. These two generated files were tracked
# by older checkouts and must instead survive as machine-local data.
tracked = set(map(Path, run("git", "ls-files", "-z", "--", ".config").split("\0")[:-1]))
tracked -= {Path(".config/configstore/lighthouse.json"), Path(".config/tailscale/ssh_known_hosts")}
parents = {p for rel in tracked | links for p in rel.parents}
state.mkdir(parents=True, exist_ok=True, mode=0o700)
backup = Path(tempfile.mkdtemp(prefix="migration-", dir=state))
print(f"Migration backup: {backup}", flush=True)

def save(rel):
    # A backed-up symlink must never become the parent of another backup.
    dest = backup / str(rel).replace("/", "__")
    (home / rel).rename(dest)
    return dest

def split(rel):
    """Prepare a directory beside the link and swap only after the copy succeeds."""
    source = repo / rel
    target = home / rel
    if not target.is_symlink() or target.resolve() != source.resolve():
        return
    local = []

    def exclude(folder, names):
        skip = []
        for name in names:
            child = (Path(folder) / name).relative_to(repo)
            if child in links or child in tracked:
                skip.append(name)
            elif child not in parents and (child.parent in parents or child.parent == rel):
                local.append(child)
        return skip

    with tempfile.TemporaryDirectory(dir=target.parent, prefix=".dotfiles-") as tmp:
        staged = Path(tmp) / "config"
        if source.is_dir():
            shutil.copytree(source, staged, symlinks=True, ignore=exclude)
        else:
            staged.mkdir()
        for link in links:
            if rel in link.parents:
                dest = staged / link.relative_to(rel)
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.symlink_to(repo / link)
        old = save(rel)
        try:
            staged.rename(target)
        except BaseException:
            old.rename(target)
            raise
    # Keep the original local files in the private backup, outside Git.
    for child in local:
        dest = backup / "data" / child
        dest.parent.mkdir(parents=True, exist_ok=True)
        (repo / child).rename(dest)

# Older Linux installs also linked the macOS-only LinearMouse directory.
for parent in sorted({p for link in links for p in link.parents if p.parts}
                     | {Path(".config/configstore"), Path(".config/tailscale"), Path(".config/linearmouse")}):
    split(parent)

# On Omarchy the two XKB files may already exist as ordinary local files.
# Only identical copies are adopted, with their originals kept for rollback.
for rel in links:
    path = home / rel
    if path.is_file() and not path.is_symlink() and not path.samefile(repo / rel):
        if path.read_bytes() == (repo / rel).read_bytes():
            save(rel)
            path.symlink_to(repo / rel)

# Retire broken OpenCode links only when they point into this checkout's scripts.
for path in (home / ".local/bin").glob("opencode-*"):
    if path.is_symlink() and not path.exists() and path.resolve().parent == repo / ".config/scripts":
        save(path.relative_to(home))

for name in (".Brewfile", ".tmux.conf.local", ".config/cron", ".config/aerospace", ".config/kanata"):
    rel = Path(name)
    path = home / rel
    if rel not in links and path.is_symlink() and repo.resolve() in path.resolve().parents:
        save(rel)

subprocess.run(["scripts/check-layout"], check=True)
subprocess.run(["mise", "dotfiles", "apply"], check=True)
subprocess.run(["scripts/retire-jobs"], check=True)
