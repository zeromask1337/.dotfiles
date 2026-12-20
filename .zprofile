# Login shells and standalone interactive shells share the same PATH.
source "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/environment.zsh"
export PATH="$HOME/.local/bin:$PATH"
