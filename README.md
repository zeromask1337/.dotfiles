# Mac mini and Omarchy dotfiles

One checkout at `~/.dotfiles`. [The mise manifest](.config/mise/config.toml) selects native packages and links for each OS. Keep `~/.config` as a real directory. Application state, sign-ins, and machine-local files live there.

| | macOS | Omarchy x86-64 |
|---|---|---|
| Packages | Homebrew, casks, and selected taps | pacman using configured Arch and Omarchy repositories |
| Desktop | AeroSpace, LinearMouse, Kanata | Hyprland overrides, XKB, keyd |
| Shell | Oh My Zsh | omarchy-zsh with a plain Zsh fallback |
| Clipboard | pbcopy | wl-copy |
| Login jobs | launchd | systemd user units |

Mise manages shared developer tools. Omarchy needs no Homebrew installation or Linuxbrew PATH.

## Existing installs

Before pulling this layout for the first time, back up any local state stored inside the old checkout. In particular, Git used to track the Tailscale host cache and ignore the Neovim lockfile.

```sh
cd ~/.dotfiles
backup=$(mktemp -d "$HOME/dotfiles-backup.XXXXXX")
cp -a .config "$backup/config"
git pull --ff-only
mise run --skip-tools migrate
mise bootstrap --dry-run
```

The [migration](scripts/migrate.py) replaces the old whole-directory links, keeps unmanaged files, and adopts identical existing files. It backs up replaced links and the old managed crontab under `~/.local/state/dotfiles/`. Differing local files block the apply. Compare them first, move aside only the conflicts you want to replace, then rerun the migration. Avoid forcing an apply through any old directory links.

If the previously tracked host cache vanished during the pull, restore your own backup before connecting again.

```sh
if [ -f "$backup/config/tailscale/ssh_known_hosts" ] && [ ! -e "$HOME/.config/tailscale/ssh_known_hosts" ]; then
  mkdir -p "$HOME/.config/tailscale"
  cp -p "$backup/config/tailscale/ssh_known_hosts" "$HOME/.config/tailscale/"
fi
```

Run `mise bootstrap` once after reviewing the plan. Open a new login shell, [connect OpenCode to Infisical](#connect-opencode-to-infisical) if needed and check `mise run --skip-tools doctor`. Keep any old Linuxbrew directory until the new binaries are verified. No task deletes it.

## Fresh install

Install Git and a recent [mise](https://mise.jdx.dev/getting-started.html) with bootstrap and dotfile variants. On the Mac, install Homebrew first. On Omarchy, use the bundled mise or install it through pacman. Keep Arch up to date with `omarchy update` before installing packages.

```sh
mise bootstrap --from https://github.com/zeromask1337/.dotfiles.git \
  --from-dir ~/.dotfiles --config-dir .config/mise
```

Mise needs an empty or absent `~/.config/mise` for the first link. Preserve existing config files before replacing them. After bootstrap, [connect OpenCode to Infisical](#connect-opencode-to-infisical). On a stock Omarchy install, compare the existing Hyprland input and binding overrides with the repository versions. Keep the rest of the distribution's Hyprland directory in place.

On Omarchy, [keyd](.config/keyd/default.conf) turns a Caps Lock tap into F13, which XKB maps to the next keyboard layout, and turns a hold into Hyper (Ctrl + Alt + Super). The user files are linked automatically. To set up the system file on a fresh machine, review it first. Merge with any existing keyd rules.

```sh
cd ~/.dotfiles
if [ ! -e /etc/keyd/default.conf ]; then
  sudo install -Dm644 .config/keyd/default.conf /etc/keyd/default.conf
fi
sudo systemctl enable --now keyd
```

The Tailscale login unit assumes a working system daemon and a user authorized to change its preferences. Authentication state stays local. Use `tailscale-set-authkey` only if a new node needs a key.

## Mac shortcuts and gaming on Omarchy

Leave the NuPhy in Mac mode. Command sends Super and Option sends Alt. The [shortcut mappings](.config/hypr/bindings.lua) use the US key positions with both English and Russian active. Tap Caps Lock to switch languages; hold it for Hyper (Ctrl + Alt + Super). Physical Ctrl+C still interrupts a terminal command.

| Shortcut | Action |
|---|---|
| Cmd+Tab / Cmd+Shift+Tab | Cycle apps across Spaces in recent-use order. Hold Cmd and tap Tab to continue. |
| Option+1…9 / Option+0 | On the desktop, go to Space 1…9 or 10. Add Shift to move the window and follow it. |
| Option+Tab / Ctrl+← or → | Return to the previous Space or cycle through existing Spaces. |
| Cmd+1…9 / Cmd+Shift+[ or ] | In desktop apps, select a tab by number or go to the previous or next tab. |
| Cmd+T / Cmd+W / Cmd+Shift+T | Open, close or reopen a tab in apps that support it. Ghostty uses Ctrl+Shift+T and Ctrl+Shift+W for new and close. |
| Cmd+← or → / Option+← or → | Move by line or word. Add Shift to select. Cmd+↑ or ↓ goes to the document edges. |
| Cmd+M / Ctrl+Cmd+F / Cmd+Q | Minimize to the dock, toggle fullscreen or ask the focused window to close. |
| Hyper+H/J/K/L | Focus the window left/down/up/right. |
| Hyper+Shift+H/J/K/L | Swap the focused window left/down/up/right. |
| Hyper+T | Switch the current Space to its next mode (tiling → floating → scrolling). |
| Hyper+Shift+minus/equal | Shrink or grow the focused window along its layout axis by 50px. |
| Cmd+Space / Cmd+K | Open Omacast or search all active bindings. |

The [game bindings](.config/hypr/game-mode.lua) follow the focused game, including windowed and borderless games. **Alt+1…0 goes to the game. Cmd+1…0 switches Spaces during play.** Option+Tab still returns to the previous Space. Switching away restores desktop shortcuts. Insert toggles game mode for the current window if detection misses it or you want the desktop shortcuts back. Steam games with a `steam_app_*` window class and Gamescope open on Space 3.

While a game occupies Space 3, new desktop windows that would open there go to Space 1 silently. At launch, existing floating windows from other apps also move there, except pinned windows. Apps cannot request focus while the game on Space 3 has it. **Cmd+1** reaches the windows, and **Option+3** returns to the game. For a dialog inside the game, **Ctrl+Cmd+F** toggles fullscreen.

Steam draws its Shift+Tab overlay inside the game. On this NVIDIA machine, **Steam → Settings → Interface → Enable GPU accelerated rendering in web views** is off as a [workaround for overlay lag on Linux](https://github.com/ValveSoftware/steam-for-linux/issues/13513). This local Steam preference also affects the Library and Store. To undo it, turn the setting on and restart Steam.

If a game goes black, press Option+Tab to leave and Option+3 to return. **For a frozen Steam game, press Cmd+Option+Esc twice within four seconds.** The [recovery script](.config/scripts/steam-game-stop) checks for exactly one running Steam game scope on both presses. It force quits that launch even if its window has disappeared. Unsaved game progress is lost. Steam stays open.

For Deadlock, use Borderless Window at desktop resolution with minimize on focus loss disabled. Hyprland handles fullscreen and keeps sending frame callbacks while the game is hidden. These video preferences live in the local Steam profile. On a single-monitor KVM, [Spaces](.config/hypr/spaces.lua) skips Omarchy's workspace renumbering during Hyprland's temporary `FALLBACK` display and restores focus when the same output reconnects. Omarchy 4.6 uses `o.workspaces.reconcile` for this. Recheck that hook after a change to Omarchy's monitor handling.

Some Omarchy shortcuts moved to make room for editing. Cmd+Option+T opens Activity and Cmd+Option+N opens the editor. Cmd+Shift+P and Cmd+Shift+W now go to the app instead of opening Google Photos and Omawrite. Cmd+I is italic and Cmd+comma requests preferences. Use Ctrl+Cmd+comma for notification controls. F9 handles push-to-talk so right Option remains available. Ctrl+Cmd+X toggles dictation and Ctrl+Shift+Cmd+X opens Agents when dictation is installed.

## Day to day

| Command | What it does |
|---|---|
| `mise run --skip-tools doctor` | Check dotfile and Infisical project links, command-line packages, shell dependencies and legacy jobs. |
| `mise run sync` | Fetch the current upstream, fast-forward a clean checkout and apply links. Stops on divergence. |
| `mise bootstrap --only packages --dry-run` | Preview the native package plan. |
| `mise bootstrap` | Install missing packages and tools, apply links and configure login jobs and Git hooks. |
| `mise run update` | Run Omarchy's updater, a full pacman upgrade on plain Arch, or Homebrew on macOS, then update mise tools and regenerate completions. |
| `mise run aur` | Optionally install git-secrets, lazysql, pass-import and Kanata through yay or paru with interactive review. |
| `mise run editor` | Restore the Neovim lockfile, then install missing Mason tools and Tree-sitter parsers. |
| `mise run --skip-tools test` | Exercise bootstrap, package selection, migration, cron cleanup and Git sync in isolated homes. |
| `mise run --skip-tools test-opencode` | Start a temporary loopback server with Infisical, verify T3 authentication and check model availability. Sends no prompt. |

Use `git push` to publish commits. Shell exit, logout and cron never publish changes. Lefthook infers a commit scope for changes under a single app. Use an explicit scope for multi-app commits.

On Arch, use the full system updater instead of `mise bootstrap --update` or `mise bootstrap packages upgrade`. The latter can produce a [partial upgrade](https://mise.jdx.dev/bootstrap/packages/pacman.html#upgrade). After system updates, `mise bootstrap --only packages` installs newly declared packages.

## Local preferences and agents

- Keep personal shell overrides in `~/.config/zsh/local.zsh` and Git identity overrides in `~/.gitconfig_user`.
- The shell aliases, T3, Neovim and the login service share [one OpenCode launcher](.config/scripts/opencode-t3-setup). It loads the `dev` environment from both Infisical projects, Agents followed by Services. If either project is missing or fails to load, startup stops. The version probe works offline.
- In T3, set the OpenCode binary path to `~/.local/bin/opencode-t3-setup`. The existing `~/.config/scripts/opencode-t3-setup` path works too. For Neovim, run `mise run editor` to pick up OpenCode v2 support on an older install.
- Install the optional `firecrawl-local` and `cua-driver` commands on hosts that use those MCP servers. Host-specific settings and secrets stay outside Git.
- Ordinary `agent-browser` sessions use an isolated profile. `agent-browser-profile` opts into your signed-in profile per invocation and accepts standard agent-browser arguments. It replaces the old profile-copy helper.
- Keep vendored OpenCode skills in [the skills directory](.config/opencode/skill). Refresh individual skills separately from package upgrades and review the diff before committing. Private skills belong in `~/.config/protected-skills`.

### Connect OpenCode to Infisical

Sign in on each machine and link the matching project in each directory. Keep the login and project links outside Git.

```sh
infisical login
mkdir -p ~/.infisical/projects/agents ~/.infisical/projects/services
(cd ~/.infisical/projects/agents && infisical init)
(cd ~/.infisical/projects/services && infisical init)
mise run --skip-tools test-opencode
```

### Keep T3 Connect available on Omarchy

On the remote PC, `t3 status --json` shows whether T3 Connect is configured and the background service is installed. With Connect already enabled, run `t3 service install` once to keep the tunnel available when the desktop app closes. This preserves the existing access settings.

If T3 shows an offline tunnel alongside an OpenCode warning, check `systemctl --user status t3code.service` on the PC first. Once the tunnel reconnects, refresh the provider. Run `~/.local/bin/opencode-t3-setup --version` to check the version probe independently of Infisical.

## Just Neovim

```sh
git clone --filter=blob:none --sparse <repo-url> ~/.dotfiles
cd ~/.dotfiles
git sparse-checkout set .config/nvim
```

Link that directory to `~/.config/nvim` after saving any previous configuration. The full machine bootstrap requires the complete checkout.
