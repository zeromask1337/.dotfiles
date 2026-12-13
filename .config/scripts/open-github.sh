#!/usr/bin/env bash
set -euo pipefail

directory=$(tmux display-message -p '#{pane_current_path}')
# gh understands both SSH and HTTPS remotes and opens the default OS browser.
exec gh -R "$(git -C "$directory" remote get-url origin)" browse
