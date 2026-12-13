fpath+=(/opt/homebrew/share/zsh-completions /opt/homebrew/share/zsh/site-functions)
export ZSH="$HOME/.oh-my-zsh"
zstyle ':omz:update' mode disabled
if [[ -r "$ZSH/oh-my-zsh.sh" ]]; then
  source "$ZSH/oh-my-zsh.sh"
else
  autoload -Uz compinit && compinit
fi
(( $+commands[mise] )) && eval "$(mise activate zsh)"
(( $+commands[starship] )) && eval "$(starship init zsh)"
[[ -r /opt/homebrew/opt/fzf-tab/share/fzf-tab/fzf-tab.zsh ]] && source /opt/homebrew/opt/fzf-tab/share/fzf-tab/fzf-tab.zsh
(( $+commands[fzf] )) && source <(fzf --zsh)
[[ -s "$BUN_INSTALL/_bun" ]] && source "$BUN_INSTALL/_bun"
if [[ -r /opt/homebrew/opt/zsh-autosuggestions/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  source /opt/homebrew/opt/zsh-autosuggestions/share/zsh-autosuggestions/zsh-autosuggestions.zsh
  bindkey '^k' autosuggest-accept
fi

HISTFILE=$HOME/.zhistory
SAVEHIST=10000
HISTSIZE=12000
setopt share_history hist_expire_dups_first hist_ignore_dups hist_verify
alias aerorc="nvim ~/.config/aerospace/aerospace.toml"
alias fixmypackage='sudo xattr -r -c'
