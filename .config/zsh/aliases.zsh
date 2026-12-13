alias zshrc="nvim ~/.zshrc"
alias tmuxrc="nvim ~/.config/tmux/tmux.conf"
alias ocrc="nvim ~/.config/opencode/opencode.json"
alias miserc="nvim ~/.config/mise/config.toml"
alias sshrc="nvim ~/.ssh/config"
alias hrc='hermes config edit'
alias lg="lazygit"
inv() {
  local -a files
  files=("${(@f)$(fzf -m --preview='bat --color=always -- {}')}")
  [[ -n ${files[1]} ]] && nvim -- "${files[@]}"
}

alias oc='opencode-t3-setup'
alias occ='opencode-t3-setup --continue'
alias ocr='opencode-t3-setup run'
