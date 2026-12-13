export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export BUN_INSTALL="${BUN_INSTALL:-$HOME/.bun}"
export STARSHIP_CONFIG="$XDG_CONFIG_HOME/starship.toml"
export EDITOR=nvim

# GUI apps and long-lived tmux servers may still export the former login default.
case ${AGENT_BROWSER_CONFIG-} in
  "$HOME/.config/agent-browser/real-profile.json"|"$HOME/.config/agent-browser/real-profile.linux.json")
    unset AGENT_BROWSER_CONFIG ;;
esac

typeset -gU path fpath
if [[ $OSTYPE == darwin* ]]; then
  export HOMEBREW_NO_ENV_HINTS=1
  path+=(/opt/homebrew/bin /opt/homebrew/sbin /Applications/Obsidian.app/Contents/MacOS)
fi

# An existing shell or terminal server can still carry the retired Linuxbrew paths.
if [[ $OSTYPE == linux* ]]; then
  path=(${path:#/home/linuxbrew/.linuxbrew/*})
fi
path=("$HOME/.local/bin" "$XDG_CONFIG_HOME/scripts" "$BUN_INSTALL/bin" "$HOME/.cargo/bin" $path)
export PATH
