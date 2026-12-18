export TERMINFO=/data/local/zsh/terminfo
export TERM=xterm-256color
init_alias(){
  alias l='ls --color=auto'
  alias la='l -a'
  alias ll='l -l'
  alias lla='l -la'
  alias lsd='l -ld */'
  alias dir='l'   
}
zinit(){
  init_alias
}
bindkey '^?' backward-delete-char
bindkey '^H' backward-delete-char
zinit