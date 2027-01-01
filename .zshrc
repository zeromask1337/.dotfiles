[[ -o interactive ]] || return

source "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/environment.zsh"
source "$XDG_CONFIG_HOME/zsh/completions.zsh"
case $OSTYPE in
  darwin*) source "$XDG_CONFIG_HOME/zsh/macos.zsh" ;;
  linux*)  source "$XDG_CONFIG_HOME/zsh/omarchy.zsh" ;;
esac
# Keep personal wrappers ahead of packages added by mise and Omarchy.
path=("$HOME/.local/bin" "$XDG_CONFIG_HOME/scripts" $path)
source "$XDG_CONFIG_HOME/zsh/aliases.zsh"
if [[ -r "$XDG_CONFIG_HOME/zsh/local.zsh" ]]; then
  source "$XDG_CONFIG_HOME/zsh/local.zsh"
fi

if [[ -t 0 && -t 1 && $TERM != dumb && -z $TMUX && -z $ZSH_EXECUTION_STRING ]] && (( $+commands[tmux] )); then
  exec "$XDG_CONFIG_HOME/scripts/tmux-sessionizer.sh" "$PWD"
fi
