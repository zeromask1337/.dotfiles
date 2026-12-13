# Ghostty starts Zsh even when the account login shell is Bash.
export SHELL=/usr/bin/zsh
if [[ -r /usr/share/omarchy-zsh/shell/zoptions && -r /usr/share/omarchy-zsh/shell/all ]]; then
  source /usr/share/omarchy-zsh/shell/zoptions
  source /usr/share/omarchy-zsh/shell/all
else
  autoload -Uz compinit && compinit
  (( $+commands[mise] )) && eval "$(mise activate zsh)"
  (( $+commands[starship] )) && eval "$(starship init zsh)"
  (( $+commands[zoxide] )) && eval "$(zoxide init zsh)"
  (( $+commands[fzf] )) && source <(fzf --zsh)
  [[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]] && source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
  [[ -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] && source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
