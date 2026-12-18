export HOME=/data/local/zsh
export ZDOTDIR=/data/local/zsh/conf
export TERMINFO=/data/local/zsh/terminfo
export TERM=xterm-256color
function init_vars {
  HISTFILE=~/.zsh_history
  HISTSIZE=100000
  SAVEHIST=100000
  HISTORY_IGNORE='(ls|ll|la|l|lt|lr|cd|cd *|pwd|clear|cls|exit|q|d|fcd|fopen)'
  setopt EXTENDED_HISTORY SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE \
         HIST_VERIFY HIST_REDUCE_BLANKS HIST_FIND_NO_DUPS HIST_SAVE_NO_DUPS HIST_EXPIRE_DUPS_FIRST

  setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT AUTO_RESUME
  setopt COMPLETE_IN_WORD ALWAYS_TO_END ALWAYS_LAST_PROMPT NUMERIC_GLOB_SORT MAGIC_EQUAL_SUBST
  setopt INTERACTIVE_COMMENTS CORRECT LONG_LIST_JOBS NOTIFY EXTENDED_GLOB
  setopt BASH_AUTO_LIST COMBINING_CHARS
  unsetopt BEEP FLOW_CONTROL
  WORDCHARS='*?_-.[]~&;!#$%^(){}<>'
  KEYTIMEOUT=1

  typeset -gU path
  path=($HOME/.local/bin $HOME/bin $path)
  [[ -d /data/adb/ksu/bin ]] && path=(/data/adb/ksu/bin $path)

  if [[ -z ${EDITOR-} ]]; then
    if (( $+commands[nvim] )); then EDITOR=nvim
    elif (( $+commands[vim] )); then EDITOR=vim
    elif (( $+commands[vi] )); then EDITOR=vi
    fi
  fi
  [[ -n ${EDITOR-} ]] && export EDITOR

  (( $+commands[less] )) && export PAGER=less
  export LESS='-R' 2>/dev/null
  export LESS_TERMCAP_mb=$'\e[1;32m'
  export LESS_TERMCAP_md=$'\e[1;32m'
  export LESS_TERMCAP_me=$'\e[0m'
  export LESS_TERMCAP_se=$'\e[0m'
  export LESS_TERMCAP_so=$'\e[01;44;33m'
  export LESS_TERMCAP_ue=$'\e[0m'
  export LESS_TERMCAP_us=$'\e[1;4;31m'
}
function init_alias {
  alias l='ls --color=auto'
  alias la='l -a'
  alias ll='l -l'
  alias lla='l -la'
  alias lsd='l -ld */'
  alias dir='l'  
  alias .1='cd ..'
  alias .2='cd ../..'
  alias .3='cd ../../..'
  alias .4='cd ../../../..'
  alias .5='cd ../../../../..'
  alias .6='cd ../../../../../..'
  alias .7='cd ../../../../../../..'
  alias .8='cd ../../../../../../../..'
  alias .9='cd ../../../../../../../../..'
  alias ..='cd ..'
  alias ...='cd ../..'
  alias d='dirs -v'
  alias q='exit'
  alias c='clear'
  alias cls='clear'
  alias h='fc -l -20'
  alias now='date +"%F %T"'
  alias md='mkdir -p'
  alias rd='rmdir'
  alias path='print -l $path'
  alias reload='exec zsh'
  alias take='mkcd'
  alias kernel='uname -r'
  alias tarls='tar -tf'
  alias chmodx='chmod +x'
  alias chmod644='chmod 644'
  alias chmod755='chmod 755'
  alias home='cd ~'
  alias tmp='cd /tmp' 
  alias cp='cp -i'
  alias mv='mv -i'
  alias rm='rm -i'
  alias df='df -h'
  alias du='du -sh'
  alias grep='grep --color=auto'
  alias egrep='grep -E --color=auto'
  alias fgrep='grep -F --color=auto'

  alias ls='ls --color=auto'
  alias l='ls --color=auto'
  alias la='ls -a --color=auto'
  alias ll='ls -l --color=auto'
  alias lla='ls -la --color=auto'
  alias lsd='ls -ld */'

  (( $+commands[vi] )) && alias vi='vi'
  (( $+commands[vim] )) && alias vi='vim'
  (( $+commands[wget] )) && alias wget='wget -c'
  (( $+commands[rsync] )) && alias rsync='rsync -avzP'
  (( $+commands[unzip] )) && alias zipls='unzip -l'
  alias tailf='tail -f'
  alias inodes='df -i'
  [[ -r /proc/loadavg ]] && alias load='cat /proc/loadavg'

  (( $+functions[mkcd] )) && alias take='mkcd'
  (( $+functions[portkill] )) && alias killport='portkill'
}
function init_keybindings {
  [[ -o interactive ]] || return 0
  bindkey -e
  if (( $+widgets[history-substring-search-up] )); then
    bindkey '^[[A' history-substring-search-up
    bindkey '^[[B' history-substring-search-down
  else
    bindkey '^[[A' history-beginning-search-backward
    bindkey '^[[B' history-beginning-search-forward
  fi
  bindkey '^[[1;5C' forward-word
  bindkey '^[[1;5D' backward-word
  bindkey '^[[1;3C' forward-word
  bindkey '^[[1;3D' backward-word
  bindkey '^[[H' beginning-of-line
  bindkey '^[[F' end-of-line
  bindkey '^[[1~' beginning-of-line
  bindkey '^[[4~' end-of-line
  bindkey '^[[3~' delete-char
  bindkey '^[[3;5~' backward-kill-word
  bindkey '^[[3;3~' kill-word
  if (( $+widgets[history-substring-search-up] )); then
    bindkey '^[[5~' history-substring-search-up
    bindkey '^[[6~' history-substring-search-down
  else
    bindkey '^[[5~' history-beginning-search-backward
    bindkey '^[[6~' history-beginning-search-forward
  fi
  bindkey '^[[Z' reverse-menu-complete
  autoload -Uz edit-command-line
  zle -N edit-command-line
  bindkey '^X^E' edit-command-line
  zle -N insert-date
  bindkey '^X^D' insert-date
}
function calc {
  [[ $# -gt 0 ]] || { echo "用法: calc <表达式>,例如 calc '2**10'" >&2; return 1; }
  print $(( $* ))
}
function b64e { if (( $# )); then base64 -w 0 "$@"; else base64 -w 0; fi; }
function b64d { base64 -d "$@"; }
function histgrep {
  [[ -n ${1-} ]] || { echo "用法: histgrep <关键词>" >&2; return 1; }
  fc -l 1 | grep -i -- "$1"
}
function zinit {
  init_vars
  init_keybindings
  init_alias
}
bindkey '^?' backward-delete-char
bindkey '^H' backward-delete-char
zinit