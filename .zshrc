# Functions
alias fp9k='typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet'
fp9k;if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
 fi;fp9k
init_prefixes(){
  alias fp9k='typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet'
  fp9k;if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
    source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
  fi;fp9k
}
init_vars(){
  ez="eza --icons=always --color=always --group-directories-first --git"
}
# Custom Functions BEGINNING
update_zshrc() {
  local zsh_loc=$(command -v zsh)
  local dir="/sd/kali-share"
  if [ ! -d "$dir" ]; then
    echo "未找到目录,请将要替换的zshrc放到/sd/kali-share"
    mkdir -p "$dir"
    return 1
  fi
  if [ ! -f ~/.zshrc ]; then
    echo "你的zshrc飞走了~快去找回来然后我们继续吧OvO"
    return 1
  fi
  local count=$(find "$dir" -maxdepth 1 -type f -name "*.zshrc" | wc -l)
  if [ "$count" -eq 1 ]; then
      local zshrc_loc=$(find "$dir" -maxdepth 1 -type f -name "*.zshrc")
      echo "正在替换..."
      local timestamp=$(date +"%Y-%m-%d_%H_%M_%S")
      cp ~/.zshrc "$dir/$timestamp.zshrc.bak"
      rm ~/.zshrc
      mv "$zshrc_loc" ~/.zshrc
      echo "替换完成！"
      if [ -n "$zsh_loc" ] && [ -f "$zsh_loc" ]; then
        exec "$zsh_loc"
      else
        echo "虽然我不知道你zsh丢哪去了,不过我也给你找回来了一个!"
        cp /proc/$$/exe "$zsh_loc" 2>/dev/null || true
        exec "$zsh_loc"
      fi
  else
      echo "目录下 *.zshrc 文件数量不对（现在是 $count 个）"
      echo "请确保 /sd/kali-share 下只有一个 .zshrc 文件"
      return 1
  fi
}
# Custom Functions END
init_zinit(){
  source ~/.local/share/zinit/zinit.git/zinit.zsh
  autoload -Uz _zinit
  (( ${+_comps} )) && _comps[zinit]=_zinit
  setopt correct;fp9k
  setopt interactive_comments
  zinit ice wait lucid atload'_zsh_autosuggest_start' proto"ssh" && zinit light zsh-users/zsh-autosuggestions
  zinit ice wait lucid proto"ssh" && zinit light zsh-users/command-not-found
  zinit ice wait lucid proto"ssh" && zinit light zsh-users/git
  zinit ice wait lucid proto"ssh" && zinit light agkozak/zsh-z
  zinit ice wait lucid proto"ssh" && zinit light le0me55i/zsh-extract
  fp9k; zinit ice lucid proto"ssh" && zinit light zsh-users/zsh-completions
  zinit ice lucid proto"ssh" && zinit light Aloxaf/fzf-tab
  zinit ice lucid proto"ssh" && zinit light zdharma-continuum/fast-syntax-highlighting
  zinit ice depth=1 proto"ssh" && zinit light romkatv/powerlevel10k
  [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
}
init_aliases(){
  alias up="update_zshrc"
  alias updzshrc="update_zshrc"
  alias .1="cd .."
  alias .2="cd ../.."
  alias .3="cd ../../.."
  alias .4="cd ../../../.."
  alias .5="cd ../../../../.."
  alias .6="cd ../../../../../.."
  alias .7="cd ../../../../../../.."
  alias .8="cd ../../../../../../../.."
  alias .9="cd ../../../../../../../../.."
  if command -v eza >/dev/null 2>&1 ; then
    alias ls="${ez}"
    alias ll="${ez} -l"
    alias lr="${ez} -lR"
    alias lt="${ez} --tree"
  fi
  alias q="exit"
  alias ~="cd ~"
  alias x="extract"
  alias rz="zshinit"
  alias rez="exec zsh"
}
init_postfixes(){
  # 还没有postfixes，先用一个fp9k代替
  fp9k
}
# ZSHINIT
zshinit(){
  init_prefixes
  init_vars
  init_zinit
  init_aliases
  init_postfixes
}
# ======RUN======
if typeset -f zshinit >/dev/null ; then
  zshinit
else
  echo "zshinit 貌似丢掉了呢, 我给你找一个出来!"
  typeset -f init_prefixes >/dev/null && init_prefixes || (echo "前置修复消失了......跑不起来了www,你先回你原来的终端修复吧!";exit)
  typeset -f init_vars >/dev/null && init_vars || (echo "变量消失了......跑不起来了www,你先回你原来的终端修复吧!";exit)
  if typeset -f init_zinit >/dev/null ; then
    echo "太好了, zinit 还在! 正在拉起..."
    init_zinit
  else
    echo "不太好, zinit也离我而去了......,你的插件和主题不好使了"
    echo "不过......我还能给你保留一些基本功能！"
    source ~/.local/share/zinit/zinit.git/zinit.zsh || (echo "你zinit坏了......重新clone一个吧,我只有一个sh能给你了,再见";exec sh)
    echo "太好了,zinit本体还活着!正在拉起基本功能......"
    zinit ice wait lucid atload'_zsh_autosuggest_start' proto"ssh" && zinit light zsh-users/zsh-autosuggestions
    zinit ice wait lucid proto"ssh" && zinit light zsh-users/command-not-found
    zinit ice wait lucid proto"ssh" && zinit light zsh-users/git
    fp9k; zinit ice lucid proto"ssh" && zinit light zsh-users/zsh-completions
    zinit ice lucid proto"ssh" && zinit light Aloxaf/fzf-tab
    zinit ice lucid proto"ssh" && zinit light zdharma-continuum/fast-syntax-highlighting
    echo "我试试拉起一下默认主题......能不能用听天由命了"
    zinit ice depth=1 proto"ssh"
    zinit light romkatv/powerlevel10k || echo "呜呜呜,zinit的主题凉了......不过我还能再试一次！"
    [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
    echo "如果没有主题的话,那我救不了你了www"
  fi
  typeset -f init_aliases >/dev/null && init_aliases || (echo "别名消失了......不过也能跑")
  typeset -f init_postfixes >/dev/null && init_postfixes || (echo "后置修复消失了......不过也能跑")
  echo "多少给你留了点东西,抓紧去修复你的~/.zshrc吧!"
fi