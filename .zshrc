# ============================================================
#  .zshrc — 主要面向 Linux(Debian/Ubuntu/Kali),MSYS2 捎带兼容
#  注意:
#   - p10k instant prompt 只能出现在文件最顶部,且只执行一次
#   - 本文件必须使用 LF 换行(仓库里的 .gitattributes 已强制)
#   - 外部工具全部先检测再用,缺东西只会少功能,不会报错
# ============================================================

# ---- p10k instant prompt(必须尽早,且只执行一次)----
typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Custom Functions BEGINNING
update_zshrc() {
  local zsh_loc=${commands[zsh]:-}
  if [[ -z $zsh_loc && -n ${SHELL-} && ${SHELL:t} == zsh* ]]; then
    zsh_loc=$SHELL
  fi
  if [[ -z $zsh_loc && -x /proc/$$/exe ]]; then   # 仅 Linux 有的兜底
    zsh_loc=/proc/$$/exe
  fi

  local dir=${ZSH_UPDATE_DIR:-}
  if [[ -z $dir ]]; then
    case $OSTYPE in
      linux*)        dir=/sd/kali-share ;;
      cygwin*|msys*) dir=$HOME/.zshrc-share ;;
      *)             dir=$HOME/.zshrc-share ;;
    esac
  fi

  if [[ ! -d $dir ]]; then
    echo "未找到目录,请将要替换的zshrc放到 $dir"
    mkdir -p "$dir"
    return 1
  fi
  if [[ ! -f ~/.zshrc ]]; then
    echo "你的zshrc飞走了~快找回来然后我们继续吧OvO"
    return 1
  fi

  local files=("$dir"/*.zshrc(DN.))
  if (( ${#files} != 1 )); then
    echo "目录下 *.zshrc 文件数量不对(现在是 ${#files} 个)"
    echo "请确保 $dir 下只有一个 .zshrc 文件"
    return 1
  fi

  echo "正在替换..."
  local timestamp=$(date +"%Y-%m-%d_%H_%M_%S")
  cp ~/.zshrc "$dir/$timestamp.zshrc.bak"
  mv -f "${files[1]}" ~/.zshrc
  # 从 Windows 拷来的文件可能带 CRLF,Linux 的 zsh 会因此直接报错
  sed -i 's/\r$//' ~/.zshrc
  echo "替换完成！"

  if [[ -n $zsh_loc && -x $zsh_loc ]]; then
    exec "$zsh_loc"
  else
    echo "没找到 zsh 可执行文件,替换已完成,请手动执行 exec zsh"
  fi
}

install_zinit() {
  local dir="${ZINIT_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/zinit}"
  if [[ -d "$dir/zinit.git" ]]; then
    echo "zinit 已经装好了: $dir/zinit.git"
    return 0
  fi
  command -v git >/dev/null 2>&1 || { echo "没有 git,先装 git 再来"; return 1; }
  mkdir -p "$dir" || return 1
  git clone --depth 1 https://github.com/zdharma-continuum/zinit.git "$dir/zinit.git" || {
    echo "clone 失败,检查一下网络或者代理"
    return 1
  }
  echo "zinit 装好了,执行 exec zsh(或 rz)重启就生效"
}

_sudo() {
  if (( $+commands[sudo] )); then
    sudo "$@"
  else
    "$@"
  fi
}

# ---------- 目录 / 文件 ----------
mkcd() {
  [[ -n ${1-} ]] || { echo "用法: mkcd <目录>" >&2; return 1; }
  mkdir -p -- "$1" && cd -- "$1"
}

cdf() {
  [[ -n ${1-} ]] || { echo "用法: cdf <文件或目录>" >&2; return 1; }
  if [[ -d $1 ]]; then cd -- "$1"; else cd -- "${1:h}"; fi
}

backup() {
  [[ -n ${1-} ]] || { echo "用法: backup <文件>" >&2; return 1; }
  cp -a -- "$1" "$1.$(date +%Y%m%d-%H%M%S).bak" && echo "已备份: $1.*.bak"
}

targz() {
  [[ -n ${1-} ]] || { echo "用法: targz <目录或文件>" >&2; return 1; }
  local out="${1%/}.tar.gz"
  tar -czf "$out" -- "$1" && echo "已生成 $out"
}

zipdir() {
  [[ -n ${1-} ]] || { echo "用法: zipdir <目录>" >&2; return 1; }
  (( $+commands[zip] )) || { echo "没装 zip" >&2; return 1; }
  local out="${1%/}.zip"
  zip -r "$out" -- "$1" && echo "已生成 $out"
}

# ---------- 系统 / 网络 ----------
localip() {
  if [[ $OSTYPE == linux* ]] && (( $+commands[ip] )); then
    ip -4 -o addr show scope global | awk '{print $2, $4}'
  elif (( $+commands[ipconfig] )); then
    ipconfig 2>/dev/null | grep -i 'IPv4'
  else
    echo "没有 ip/ipconfig 可用" >&2
    return 1
  fi
}

myip() {
  if (( $+commands[curl] )); then
    curl -fsS --max-time 5 https://ifconfig.me/ip || echo "获取失败"
  elif (( $+commands[wget] )); then
    wget -qO- --timeout=5 https://ifconfig.me/ip
  else
    echo "需要 curl 或 wget" >&2
    return 1
  fi
}

ports() {
  if [[ $OSTYPE == linux* ]] && (( $+commands[ss] )); then
    ss -tulpn
  elif (( $+commands[netstat] )); then
    netstat -ano | grep -i listen
  else
    echo "没有 ss/netstat 可用" >&2
    return 1
  fi
}

portkill() {
  [[ -n ${1-} ]] || { echo "用法: portkill <端口>" >&2; return 1; }
  local pid
  if (( $+commands[ss] )); then
    pid=$(ss -tulpn 2>/dev/null | awk -v p=":$1\$" '$4 ~ p' \
          | sed -n 's/.*pid=\([0-9]\+\).*/\1/p' | head -n1)
  elif (( $+commands[lsof] )); then
    pid=$(lsof -ti "tcp:$1" 2>/dev/null | head -n1)
  else
    echo "需要 ss 或 lsof" >&2
    return 1
  fi
  if [[ -n $pid ]]; then
    kill -9 "$pid" && echo "已结束进程 $pid"
  else
    echo "没找到占用端口 $1 的进程" >&2
    return 1
  fi
}

psg() {
  [[ $# -gt 0 ]] || { echo "用法: psg <关键词>" >&2; return 1; }
  ps aux | grep -i -- "$*" | grep -v grep
}

psmem() { ps aux --sort=-%mem | head -n 11; }
pscpu() { ps aux --sort=-%cpu | head -n 11; }

cputemp() {
  local f
  for f in /sys/class/thermal/thermal_zone*/temp(N); do
    print -r -- "$(basename "${f%/temp}"): $(( $(<"$f") / 1000 ))°C"
  done
}

upgradable() {
  (( $+commands[apt] )) || { echo "没有 apt" >&2; return 1; }
  apt list --upgradable 2>/dev/null | tail -n +2
}

du1() { du -h --max-depth=1 "${1:-.}" 2>/dev/null | sort -h; }

mounts() {
  if (( $+commands[column] )); then
    mount | column -t
  else
    mount
  fi
}

gw() { ip route 2>/dev/null | awk '/^default/ {print $3; exit}'; }

pg() {
  [[ $# -gt 0 ]] || { echo "用法: pg <关键词>" >&2; return 1; }
  (( $+commands[pgrep] )) || { echo "没有 pgrep" >&2; return 1; }
  pgrep -af -- "$*"
}

ff() {
  [[ -n ${1-} ]] || { echo "用法: ff <文件名片段>" >&2; return 1; }
  find . -iname "*$1*" 2>/dev/null
}

gr() {
  [[ $# -gt 0 ]] || { echo "用法: gr <模式> [路径...]" >&2; return 1; }
  if (( $+commands[rg] )); then
    rg --hidden --glob '!.git' "$@"
  else
    local pat=$1; shift
    grep -rn --color=auto --exclude-dir=.git --exclude-dir=.svn \
         --exclude-dir=node_modules --exclude-dir=.venv --exclude-dir=__pycache__ \
         -- "$pat" "${@:-.}"
  fi
}

dnsq() {
  [[ -n ${1-} ]] || { echo "用法: dnsq <域名>" >&2; return 1; }
  if (( $+commands[dig] )); then
    dig +short "$1"
  elif (( $+commands[getent] )); then
    getent hosts "$1"
  elif (( $+commands[nslookup] )); then
    nslookup "$1"
  else
    echo "没有 dig/getent/nslookup" >&2
    return 1
  fi
}

own() {
  [[ -n ${1-} ]] || { echo "用法: own <文件路径>" >&2; return 1; }
  (( $+commands[dpkg] )) || { echo "没有 dpkg" >&2; return 1; }
  dpkg -S -- "$1" 2>/dev/null
}

aptsources() {
  local f
  for f in /etc/apt/sources.list /etc/apt/sources.list.d/*; do
    [[ -f $f ]] || continue
    print -r -- "==> $f <=="
    cat "$f"
  done
}

hold() {
  [[ -n ${1-} ]] || { echo "用法: hold <包名...>" >&2; return 1; }
  _sudo apt-mark hold "$@"
}

unhold() {
  [[ -n ${1-} ]] || { echo "用法: unhold <包名...>" >&2; return 1; }
  _sudo apt-mark unhold "$@"
}

dpl() { dpkg -l 2>/dev/null | grep -i -- "${1:-}"; }

slog() {
  [[ -n ${1-} ]] || { echo "用法: slog <服务名>" >&2; return 1; }
  journalctl -u "$1" -f
}

wprov() {
  (( $+commands[apt-file] )) || { echo "没装 apt-file(apt install apt-file)" >&2; return 1; }
  apt-file search "$@"
}

rebootreq() {
  if [[ -f /var/run/reboot-required ]]; then
    echo "需要重启:"
    cat /var/run/reboot-required 2>/dev/null
  else
    echo "不需要重启"
  fi
}

trash() {
  [[ $# -gt 0 ]] || { echo "用法: trash <文件...>" >&2; return 1; }
  if (( $+commands[gio] )); then
    gio trash "$@"
    return
  fi
  local d=$HOME/.local/share/Trash/files
  mkdir -p "$d" || return 1
  local f
  for f in "$@"; do
    mv -- "$f" "$d/$(basename -- "$f").$(date +%s%N)" || return 1
  done
}

urlencode() {
  (( $+commands[python3] )) || { echo "需要 python3" >&2; return 1; }
  python3 -c 'import sys,urllib.parse; print(urllib.parse.quote(" ".join(sys.argv[1:])))' "$@"
}

urldecode() {
  (( $+commands[python3] )) || { echo "需要 python3" >&2; return 1; }
  python3 -c 'import sys,urllib.parse; print(urllib.parse.unquote(" ".join(sys.argv[1:])))' "$@"
}

proxy() {
  [[ -n ${1-} ]] || { echo "用法: proxy <地址,如 http://127.0.0.1:7890>" >&2; return 1; }
  export http_proxy=$1 https_proxy=$1 all_proxy=$1
  export HTTP_PROXY=$1 HTTPS_PROXY=$1 ALL_PROXY=$1
  echo "proxy = $1"
}

noproxy() {
  unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY
  echo "proxy 已关闭"
}

mank() {
  [[ $# -gt 0 ]] || { echo "用法: mank <关键词>" >&2; return 1; }
  man -k "$*" 2>/dev/null | head -n 30
}

httpcode() {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s -o /dev/null -w '%{http_code}\n' "$@"
}

httptime() {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s -o /dev/null -w 'DNS:%{time_namelookup}s 连接:%{time_connect}s TLS:%{time_appconnect}s 首字节:%{time_starttransfer}s 总计:%{time_total}s\n' "$@"
}

trace() {
  [[ -n ${1-} ]] || { echo "用法: trace <主机>" >&2; return 1; }
  if (( $+commands[mtr] )); then
    _sudo mtr -rwzbc 10 "$1"
  elif (( $+commands[traceroute] )); then
    traceroute "$1"
  else
    echo "没有 mtr/traceroute" >&2
    return 1
  fi
}

lsofport() {
  [[ -n ${1-} ]] || { echo "用法: lsofport <端口>" >&2; return 1; }
  (( $+commands[lsof] )) || { echo "没有 lsof" >&2; return 1; }
  _sudo lsof -Pni ":$1"
}

bigfiles() {
  find "${1:-.}" -type f -size +100M -exec ls -lh {} + 2>/dev/null | sort -k5 -h
}

pkgfiles() {
  [[ -n ${1-} ]] || { echo "用法: pkgfiles <包名>" >&2; return 1; }
  (( $+commands[dpkg] )) || { echo "没有 dpkg" >&2; return 1; }
  dpkg -L "$1"
}

aptlog() {
  local f=/var/log/apt/history.log
  [[ -r $f ]] || { echo "没有 $f" >&2; return 1; }
  tail -n "${1:-50}" "$f"
}

jvacuum() {
  (( $+commands[journalctl] )) || { echo "没有 journalctl" >&2; return 1; }
  _sudo journalctl --vacuum-time="${1:-7d}"
}

agent() {
  (( $+commands[ssh-agent] )) || { echo "没有 ssh-agent" >&2; return 1; }
  if [[ -z ${SSH_AUTH_SOCK-} ]]; then
    eval "$(ssh-agent -s)" >/dev/null
  fi
  ssh-add "$@"
}

makej() {
  command make -j"$(nproc 2>/dev/null || echo 2)" "$@"
}

oldfiles() { find "${1:-.}" -type f -mtime +"${2:-30}" -ls 2>/dev/null; }

emptydirs() { find "${1:-.}" -type d -empty 2>/dev/null; }

brokenlinks() { find "${1:-.}" -xtype l 2>/dev/null; }

countfiles() { find "${1:-.}" -type f 2>/dev/null | wc -l; }

retry() {
  local n=${1:-3}
  [[ $n == <-> ]] || { echo "用法: retry <次数> <命令...>" >&2; return 1; }
  shift
  (( $# )) || { echo "用法: retry <次数> <命令...>" >&2; return 1; }
  local i
  for (( i = 1; i <= n; i++ )); do
    "$@" && return 0
    (( i < n )) && sleep 1
  done
  return 1
}

notify() {
  if (( $+commands[notify-send] )); then
    notify-send "${1:-通知}" "${2:-完成}"
  else
    printf '\a%s\n' "${1:-完成}"
  fi
}

oom() {
  (( $+commands[journalctl] )) || { echo "没有 journalctl" >&2; return 1; }
  journalctl -k -g 'out of memory|oom-kill' 2>/dev/null | tail -n 50
}

hw() {
  if (( $+commands[lshw] )); then
    _sudo lshw -short
  elif (( $+commands[lspci] )); then
    lspci -nn
  else
    echo "没有 lshw/lspci" >&2
    return 1
  fi
}

mkiso() {
  [[ -n ${1-} ]] || { echo "用法: mkiso <目录>" >&2; return 1; }
  local out="${1%/}.iso"
  if (( $+commands[xorriso] )); then
    xorriso -as mkisofs -R -J -o "$out" "$1"
  elif (( $+commands[genisoimage] )); then
    genisoimage -R -J -o "$out" "$1"
  elif (( $+commands[mkisofs] )); then
    mkisofs -R -J -o "$out" "$1"
  else
    echo "需要 xorriso/genisoimage/mkisofs" >&2
    return 1
  fi
  [[ -f $out ]] && echo "已生成 $out"
}

gituser() { git config user.name; git config user.email; }

# ---------- 版本管理器懒加载(不存在就跳过,启动零开销) ----------
if [[ -s $HOME/.nvm/nvm.sh ]]; then
  nvm() { unset -f nvm; source "$HOME/.nvm/nvm.sh"; nvm "$@"; }
fi
if (( $+commands[pyenv] )); then
  pyenv() { unset -f pyenv; eval "$(command pyenv init -)"; pyenv "$@"; }
fi
if (( $+commands[rbenv] )); then
  rbenv() { unset -f rbenv; eval "$(command rbenv init -)"; rbenv "$@"; }
fi
if [[ -s $HOME/.asdf/asdf.sh ]]; then
  asdf() { unset -f asdf; source "$HOME/.asdf/asdf.sh"; asdf "$@"; }
fi

flushdns() {
  if (( $+commands[resolvectl] )); then
    _sudo resolvectl flush-caches
  elif (( $+commands[systemd-resolve] )); then
    _sudo systemd-resolve --flush-caches
  elif (( $+commands[nscd] )); then
    _sudo nscd -i hosts
  else
    echo "没有找到 DNS 缓存服务" >&2
    return 1
  fi
}

sysinfo() {
  if (( $+commands[fastfetch] )); then fastfetch; return 0; fi
  if (( $+commands[neofetch] )); then neofetch; return 0; fi
  local os
  os=$( ( . /etc/os-release 2>/dev/null; print -r -- "${PRETTY_NAME:-unknown}" ) )
  print -r -- "系统    : $(uname -srm)"
  print -r -- "发行版  : ${os:-unknown}"
  print -r -- "运行时间: $(uptime -p 2>/dev/null || uptime)"
  (( $+commands[free] )) && free -h
  (( $+commands[df] )) && df -h / 2>/dev/null
  return 0
}

hosts() {
  if (( $+commands[sudo] )); then
    sudo -e /etc/hosts
  else
    "${EDITOR:-vi}" /etc/hosts
  fi
}

weather() {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s "wttr.in/${1:-}?lang=zh&m" || echo "获取失败"
}

sshls() {
  [[ -r ~/.ssh/known_hosts ]] || { echo "没有 ~/.ssh/known_hosts" >&2; return 1; }
  awk '{print $1}' ~/.ssh/known_hosts | tr ',' '\n' | grep -v '^|' | sort -u
}

pubkey() {
  local f found=0
  for f in ~/.ssh/*.pub(N); do
    print -r -- "# $f"
    cat "$f"
    found=1
  done
  (( found )) || { echo "没有找到公钥" >&2; return 1; }
}

headers() {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -sIL "$@"
}

sslcheck() {
  [[ -n ${1-} ]] || { echo "用法: sslcheck <域名>" >&2; return 1; }
  (( $+commands[openssl] )) || { echo "需要 openssl" >&2; return 1; }
  openssl s_client -connect "$1:443" -servername "$1" </dev/null 2>/dev/null \
    | openssl x509 -noout -subject -issuer -dates
}

battery() {
  local b
  for b in /sys/class/power_supply/BAT*(N); do
    print -r -- "$(basename "$b"): $(<"$b/capacity")% ($(<"$b/status"))"
  done
}

gitroot() {
  local r
  r=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$r" || {
    echo "不在 git 仓库里" >&2
    return 1
  }
}

gitsize() { git count-objects -vH; }

sysup() {
  if (( $+commands[apt] )); then
    _sudo apt update && _sudo apt upgrade
  fi
  if (( $+functions[zup] )); then
    zup
  fi
}

epoch() { date +%s; }
fromepoch() { [[ -n ${1-} ]] && date -d "@$1"; }

# ---------- 开发 / 杂项 ----------
pyclean() {
  find . -type d -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null
  find . -type f -name '*.pyc' -delete 2>/dev/null
}

venv() {
  local dir=${1:-.venv}
  (( $+commands[python3] )) || { echo "没找到 python3" >&2; return 1; }
  [[ -d $dir ]] || python3 -m venv "$dir" || return 1
  local act="$dir/bin/activate"
  [[ -f $act ]] || act="$dir/Scripts/activate"
  [[ -f $act ]] || { echo "没找到 activate 脚本" >&2; return 1; }
  source "$act"
}

deb() {
  [[ -n ${1-} && -f $1 ]] || { echo "用法: deb <xxx.deb>" >&2; return 1; }
  (( $+commands[dpkg] )) || { echo "这不是 Debian/Ubuntu 系?" >&2; return 1; }
  _sudo dpkg -i -- "$1" || _sudo apt-get -f install -y
}

histstat() {
  fc -l 1 | sed 's/^ *[0-9]* *//' | sort | uniq -c | sort -rn | head -20
}

randpw() {
  local n=${1:-24}
  if (( $+commands[openssl] )); then
    openssl rand -base64 64 | tr -dc 'A-Za-z0-9!@#%^&*' | head -c "$n"; echo
  elif [[ -r /dev/urandom ]]; then
    LC_ALL=C tr -dc 'A-Za-z0-9!@#%^&*' < /dev/urandom | head -c "$n"; echo
  else
    echo "需要 openssl 或 /dev/urandom" >&2
    return 1
  fi
}

b64e() { if (( $# )); then base64 -w 0 "$@"; else base64 -w 0; fi; }
b64d() { base64 -d "$@"; }

if (( $+commands[qrencode] )); then
  qr() { print -r -- "$*" | qrencode -t ANSIUTF8; }
fi

calc() {
  [[ $# -gt 0 ]] || { echo "用法: calc <表达式>,例如 calc '2**10'" >&2; return 1; }
  print $(( $* ))
}

timer() {
  local start=$SECONDS
  "$@"
  local rc=$?
  echo "耗时 $(( SECONDS - start )) 秒"
  return $rc
}

serve() {
  local port=${1:-8000}
  if (( $+commands[python3] )); then
    python3 -m http.server "$port"
  elif (( $+commands[python] )); then
    python -m http.server "$port"
  else
    echo "没找到 python,起不了服务" >&2
    return 1
  fi
}

open() {
  if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    cmd.exe //c start "" "$@"
  elif (( $+commands[xdg-open] )); then
    xdg-open "$@"
  else
    echo "没有可用的打开方式" >&2
    return 1
  fi
}

clipcopy() {
  if (( $+commands[clip.exe] )); then
    clip.exe
  elif (( $+commands[wl-copy] )); then
    wl-copy
  elif (( $+commands[xclip] )); then
    xclip -selection clipboard
  elif (( $+commands[xsel] )); then
    xsel --clipboard --input
  else
    echo "没有剪贴板工具" >&2
    return 1
  fi
}

clippaste() {
  if (( $+commands[powershell.exe] )); then
    powershell.exe -NoProfile -Command Get-Clipboard
  elif (( $+commands[wl-paste] )); then
    wl-paste
  elif (( $+commands[xclip] )); then
    xclip -selection clipboard -o
  elif (( $+commands[xsel] )); then
    xsel --clipboard --output
  else
    echo "没有剪贴板工具" >&2
    return 1
  fi
}

zup() {
  if (( $+functions[zinit] )); then
    zinit self-update
    zinit update --all
  else
    echo "zinit 没装,先运行 install_zinit" >&2
    return 1
  fi
}

zshconfig() {
  "${EDITOR:-vi}" ~/.zshrc
}

toggle-sudo() {
  if [[ $BUFFER == sudo\ * ]]; then
    BUFFER=${BUFFER#sudo }
  else
    BUFFER="sudo $BUFFER"
  fi
  CURSOR=${#BUFFER}
}

# ---------- fzf 小工具(没有 fzf 时调用会报错,不影响启动) ----------
fcd() {
  local dir
  if (( $+commands[fd] )); then
    dir=$(fd --type d --hidden --exclude .git | fzf)
  elif (( $+commands[fdfind] )); then
    dir=$(fdfind --type d --hidden --exclude .git | fzf)
  else
    dir=$(find . -name .git -prune -o -type d -print 2>/dev/null | fzf)
  fi
  [[ -n $dir ]] && cd -- "$dir"
}

fopen() {
  local file
  if (( $+commands[fd] )); then
    file=$(fd --type f --hidden --exclude .git | fzf)
  elif (( $+commands[fdfind] )); then
    file=$(fdfind --type f --hidden --exclude .git | fzf)
  else
    file=$(find . -name .git -prune -o -type f -print 2>/dev/null | fzf)
  fi
  [[ -n $file ]] && "${EDITOR:-vi}" "$file"
}

fkill() {
  local line pid
  line=$(ps -ef 2>/dev/null | sed 1d | fzf --height 40%) || return
  pid=$(print -r -- "$line" | awk '{print $2}')
  [[ -n $pid ]] && kill -9 "$pid" && echo "已结束进程 $pid"
}

fbr() {
  (( $+commands[git] && $+commands[fzf] )) || { echo "需要 git 和 fzf" >&2; return 1; }
  local b
  b=$(git branch --all --format='%(refname:short)' 2>/dev/null | grep -v '^origin/HEAD$' | fzf) || return
  [[ -n $b ]] && { git switch "${b#origin/}" 2>/dev/null || git checkout "${b#origin/}"; }
}
# Custom Functions END

init_prefixes() {
  # instant prompt 已在文件顶部处理,这里固定提示级别就行
  typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
}

init_vars() {
  # ---- 历史 ----
  HISTFILE=~/.zsh_history
  HISTSIZE=100000
  SAVEHIST=100000
  HISTORY_IGNORE='(ls|ll|la|l|lt|lr|cd|cd *|pwd|clear|cls|exit|q|d|fcd|fopen)'
  setopt EXTENDED_HISTORY SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE \
         HIST_VERIFY HIST_REDUCE_BLANKS HIST_FIND_NO_DUPS HIST_SAVE_NO_DUPS HIST_EXPIRE_DUPS_FIRST

  # ---- 交互体验 ----
  setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT AUTO_RESUME
  setopt COMPLETE_IN_WORD ALWAYS_TO_END ALWAYS_LAST_PROMPT NUMERIC_GLOB_SORT MAGIC_EQUAL_SUBST
  setopt INTERACTIVE_COMMENTS CORRECT LONG_LIST_JOBS NOTIFY EXTENDED_GLOB
  unsetopt BEEP FLOW_CONTROL
  WORDCHARS='*?_-.[]~&;!#$%^(){}<>'   # 去掉 /,Ctrl+W 按路径分段删
  KEYTIMEOUT=1

  # ---- PATH(去重 + 本地 bin)----
  typeset -gU path
  path=($HOME/.local/bin $HOME/bin $path)

  # ---- 编辑器 / 分页器 / man 颜色 ----
  if [[ -z ${EDITOR-} ]]; then
    if (( $+commands[nvim] )); then EDITOR=nvim
    elif (( $+commands[vim] )); then EDITOR=vim
    elif (( $+commands[nano] )); then EDITOR=nano
    fi
  fi
  [[ -n ${EDITOR-} ]] && export EDITOR
  export PAGER=${PAGER:-less}
  export LESS='-R'
  # GPG 的 pinentry 需要正确的 TTY
  [[ -o interactive && -z ${GPG_TTY-} ]] && export GPG_TTY=$(tty)
  export LESS_TERMCAP_mb=$'\e[1;32m'
  export LESS_TERMCAP_md=$'\e[1;32m'
  export LESS_TERMCAP_me=$'\e[0m'
  export LESS_TERMCAP_se=$'\e[0m'
  export LESS_TERMCAP_so=$'\e[01;44;33m'
  export LESS_TERMCAP_ue=$'\e[0m'
  export LESS_TERMCAP_us=$'\e[1;4;31m'

  # ---- fzf 默认参数 ----
  if (( $+commands[fzf] )); then
    export FZF_DEFAULT_OPTS=${FZF_DEFAULT_OPTS:-'--height 50% --layout=reverse --border --info=inline'}
    if [[ -z ${FZF_DEFAULT_COMMAND-} ]]; then
      if (( $+commands[fd] )); then
        export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
      elif (( $+commands[fdfind] )); then
        export FZF_DEFAULT_COMMAND='fdfind --type f --hidden --exclude .git'
      fi
    fi
  fi

  # ---- zsh 自带的小工具 ----
  autoload -Uz zmv zargs zcalc zcp zln
  alias mmv='noglob zmv -W'

  ez="eza --icons=always --color=always --group-directories-first --git"
}

init_zinit() {
  local zinit_src="${ZINIT_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/zinit}/zinit.git/zinit.zsh"
  if [[ ! -r $zinit_src ]]; then
    echo "没找到 zinit($zinit_src),插件和主题这次先跳过。"
    echo "想补上就运行 install_zinit,然后 exec zsh"
    return 1
  fi
  source "$zinit_src"
  autoload -Uz _zinit
  (( ${+_comps} )) && _comps[zinit]=_zinit

  # 补全建议策略(必须在 light 之前设置)
  typeset -g ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
  typeset -g ZSH_AUTOSUGGEST_STRATEGY=(history completion)

  # 插件拉取协议:Linux 默认 ssh(有 key 时),Windows 默认 https;
  # 可用 ZINIT_PROTO=https / ZINIT_PROTO=ssh 强制指定
  local proto
  case $OSTYPE in
    linux*) proto=${ZINIT_PROTO:-ssh} ;;
    *)      proto=${ZINIT_PROTO:-https} ;;
  esac
  if [[ $proto == ssh ]]; then
    local keys=(~/.ssh/id_*(N))
    if (( ${#keys} == 0 )); then
      echo "没找到 SSH key,插件改用 https 拉取"
      proto=https
    fi
  fi

  zinit ice wait lucid atload'_zsh_autosuggest_start' proto"$proto" && zinit light zsh-users/zsh-autosuggestions
  zinit ice wait lucid proto"$proto" && zinit light zsh-users/command-not-found
  zinit ice wait lucid proto"$proto" && zinit light zsh-users/git
  zinit ice wait lucid proto"$proto" && zinit light agkozak/zsh-z
  zinit ice wait lucid proto"$proto" && zinit light le0me55i/zsh-extract
  zinit ice wait lucid proto"$proto" && zinit light MichaelAquilina/zsh-you-should-use
  zinit ice wait lucid proto"$proto" && zinit light hlissner/zsh-autopair
  if (( $+commands[direnv] )); then
    zinit ice wait lucid proto"$proto" && zinit light ptavares/zsh-direnv
  fi
  zinit ice lucid proto"$proto" && zinit light zsh-users/zsh-completions
  if (( $+commands[fzf] )); then
    zinit ice lucid proto"$proto" && zinit light Aloxaf/fzf-tab
  else
    echo "没装 fzf,fzf-tab 先跳过(装好后重开终端即可)"
  fi
  zinit ice lucid proto"$proto" && zinit light zdharma-continuum/fast-syntax-highlighting

  # 主题(没有 .p10k.zsh 时不弹配置向导)
  [[ -f ~/.p10k.zsh ]] || typeset -g POWERLEVEL9K_DISABLE_CONFIGURATION_WIZARD=true
  zinit ice depth=1 proto"$proto" && zinit light romkatv/powerlevel10k
  [[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
  return 0
}

init_completion() {
  zmodload zsh/complist 2>/dev/null
  # zinit 已经跑过 compinit 就跳过;没有 zinit 时保证补全可用
  if (( ! ${+_comps} )); then
    autoload -Uz compinit
    compinit -C
  fi

  local cache_dir=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
  [[ -d $cache_dir ]] || mkdir -p -- "$cache_dir" 2>/dev/null
  zstyle ':completion:*' use-cache on
  zstyle ':completion:*' cache-path "$cache_dir"
  zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
  zstyle ':completion:*' squeeze-slashes true
  zstyle ':completion:*' special-dirs true
  zstyle ':completion:*' list-suffixes true
  zstyle ':completion:*' expand prefix suffix
  zstyle ':completion:*' group-name ''
  zstyle ':completion:*:descriptions' format '%F{yellow}-- %d --%f'
  zstyle ':completion:*' list-prompt '%S%p%f  -- 还有更多,继续按 Tab --'
  zstyle ':completion:*' select-prompt '%S%p%f  -- 输入以缩小范围 --'

  if (( $+commands[fzf] )); then
    zstyle ':fzf-tab:*' fzf-flags --height=60%
    zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always $realpath 2>/dev/null || ls -1 $realpath'
  else
    zstyle ':completion:*' menu select
  fi
  [[ -n ${LS_COLORS-} ]] && zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
}

init_aliases() {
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
  alias rez='exec zsh'
  alias rz='zshinit'
  alias e='${EDITOR:-vi}'
  alias o='open'
  alias x='extract'
  alias take='mkcd'
  alias killport='portkill'
  alias calc='noglob calc'
  alias cp='cp -i'
  alias mv='mv -i'
  alias rm='rm -I'
  alias sudo='sudo '
  alias df='df -h'
  alias du='du -sh'
  alias grep='grep --color=auto --exclude-dir={.git,.svn,.hg,node_modules,.venv,__pycache__}'
  alias egrep='egrep --color=auto'
  alias fgrep='fgrep --color=auto'
  if (( $+commands[eza] )); then
    alias ls="${ez}"
    alias l="${ez}"
    alias la="${ez} -a"
    alias ll="${ez} -l"
    alias lr="${ez} -lR"
    alias lt="${ez} --tree"
    alias ltr="${ez} -l --sort=modified"
  else
    # 没有 eza 就退回系统 ls(GNU coreutils 都支持这些参数)
    alias ls='ls --color=auto --group-directories-first'
    alias l='ls --color=auto --group-directories-first'
    alias la='ls -lAh --color=auto --group-directories-first'
    alias ll='ls -lh --color=auto --group-directories-first'
    alias lr='ls -lR --color=auto --group-directories-first'
    alias lt='ls -R --color=auto --group-directories-first'
    alias ltr='ls -lht --color=auto --group-directories-first'
  fi
  (( $+commands[nvim] )) && alias vim='nvim'
  if (( $+commands[btop] )); then alias top='btop'
  elif (( $+commands[htop] )); then alias top='htop'
  fi
  (( $+commands[lazygit] )) && alias lg='lazygit'
  (( $+commands[yt-dlp] )) && alias ytdl='yt-dlp'
  (( $+commands[kubectl] )) && alias k='kubectl'
  if (( $+commands[tmux] )); then
    alias t='tmux'
    alias ta='tmux attach'
    alias tl='tmux list-sessions'
    alias tk='tmux kill-session -t'
  fi
  (( $+commands[wget] )) && alias wget='wget -c'
  (( $+commands[rsync] )) && alias rsync='rsync -avzP'
  (( $+commands[ssh-copy-id] )) && alias scid='ssh-copy-id'
  (( $+commands[pstree] )) && alias pstree='pstree -p'
  alias kernel='uname -r'
  alias tarls='tar -tf'
  (( $+commands[sha512sum] )) && alias sha512='sha512sum'
  (( $+commands[terraform] )) && alias tf='terraform'
  (( $+commands[gh] )) && alias ghpr='gh pr view --web'
  (( $+commands[lsb_release] )) && alias distro='lsb_release -a'
  # zsh 命名目录:cd ~dl / ~cfg / ~desk
  [[ -d $HOME/Downloads ]] && hash -d dl=$HOME/Downloads
  [[ -d $HOME/Desktop ]] && hash -d desk=$HOME/Desktop
  [[ -d $HOME/.config ]] && hash -d cfg=$HOME/.config
  # 后缀别名:直接敲 notes.md / log.txt 就能打开
  if (( $+commands[less] )); then
    alias -s txt=less
    alias -s md=less
    alias -s log=less
  fi
  (( $+commands[jq] )) && alias -s json='jq .'
  (( $+commands[yq] )) && alias yaml='yq .'
  (( $+commands[xmllint] )) && alias xml='xmllint --format'
  (( $+commands[column] )) && alias csv='column -t -s,'
  (( $+commands[jq] )) && alias jsonl='jq -c .'
  alias inodes='df -i'
  [[ -r /proc/loadavg ]] && alias load='cat /proc/loadavg'
  alias cert='sslcheck'
  (( $+commands[lsusb] )) && alias usb='lsusb'
  (( $+functions[p10k] )) && alias p10kconfig='p10k configure'
}

init_platform() {
  case $OSTYPE in
    linux*)
      # ---- apt(Debian/Ubuntu/Kali)----
      if (( $+commands[apt] )); then
        alias aptup='_sudo apt update && _sudo apt upgrade'
        alias aptfull='_sudo apt full-upgrade'
        alias aptin='_sudo apt install'
        alias aptrm='_sudo apt remove'
        alias aptpurge='_sudo apt purge'
        alias aptauto='_sudo apt autoremove'
        alias aptse='apt search'
        alias aptl='apt list --installed'
        alias aptshow='apt show'
        alias aptpolicy='apt policy'
        alias aptmanual='apt-mark showmanual'
        alias aptdl='apt-get download'
        alias holds='apt-mark showhold'
        alias aptfix='_sudo apt --fix-broken install'
        alias aptclean='_sudo apt clean && _sudo apt autoremove'
      fi
      # ---- systemd ----
      if (( $+commands[systemctl] )); then
        alias sst='systemctl status'
        alias suser='systemctl --user'
        alias sstart='_sudo systemctl start'
        alias sstop='_sudo systemctl stop'
        alias sre='_sudo systemctl restart'
        alias sen='_sudo systemctl enable'
        alias senow='_sudo systemctl enable --now'
        alias sdis='_sudo systemctl disable'
        alias sreload='_sudo systemctl daemon-reload'
        alias sfailed='systemctl --failed'
        alias stimers='systemctl list-timers --all'
        alias srunning='systemctl list-units --type=service --state=running'
        alias senabled='systemctl list-unit-files --state=enabled'
        alias scat='systemctl cat'
        alias sshow='systemctl show'
        if (( $+commands[journalctl] )); then
          alias jctl='journalctl -f'
          alias juser='journalctl --user'
          alias jerr='journalctl -p err -b'
          alias jlog='journalctl -xe'
          alias jtoday='journalctl --since today'
          alias jprev='journalctl -b -1'
          alias jboot='journalctl -b'
          alias jusage='journalctl --disk-usage'
        fi
        if (( $+commands[systemd-analyze] )); then
          alias sblame='systemd-analyze blame'
          alias scritical='systemd-analyze critical-chain'
        fi
      fi
      # ---- docker ----
      if (( $+commands[docker] )); then
        alias dps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
        alias dpsa='docker ps -a --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
        alias di='docker images'
        alias dlog='docker logs -f --tail=200'
        alias dexec='docker exec -it'
        alias dstop='docker stop'
        alias dstart='docker start'
        alias drm='docker rm'
        alias drmi='docker rmi'
        alias dco='docker compose'
        alias dcu='docker compose up -d'
        alias dcd='docker compose down'
        alias dcl='docker compose logs -f'
        dclean() { docker system prune -af --volumes; }
      fi
      # ---- snap(Ubuntu)----
      if (( $+commands[snap] )); then
        alias snl='snap list'
        alias snr='_sudo snap refresh'
        alias sni='_sudo snap install'
        alias snrm='_sudo snap remove'
      fi
      # ---- flatpak ----
      if (( $+commands[flatpak] )); then
        alias fpl='flatpak list'
        alias fpi='flatpak install'
        alias fpu='flatpak update'
        alias fpr='flatpak run'
        alias fprem='flatpak uninstall'
      fi
      # ---- NetworkManager(Ubuntu 桌面常用)----
      if (( $+commands[nmcli] )); then
        alias nml='nmcli device wifi list'
        alias nmc='nmcli connection show'
        alias nmu='nmcli connection up'
        alias nmd='nmcli connection down'
      fi
      # ---- 防火墙(Ubuntu/Debian 常用)----
      if (( $+commands[ufw] )); then
        alias ufws='_sudo ufw status verbose'
        alias ufwe='_sudo ufw enable'
        alias ufwd='_sudo ufw disable'
        alias ufwa='_sudo ufw allow'
        alias ufwr='_sudo ufw deny'
      fi
      # ---- 常见命令的替代名 / 默认参数 ----
      (( ! $+commands[fd] )) && (( $+commands[fdfind] )) && alias fd='fdfind'
      (( ! $+commands[bat] )) && (( $+commands[batcat] )) && alias bat='batcat'
      (( ! $+commands[python] )) && (( $+commands[python3] )) && alias python='python3'
      (( ! $+commands[pip] )) && (( $+commands[pip3] )) && alias pip='pip3'
      (( $+commands[python3] )) && alias py='python3'
      (( $+commands[hexdump] )) && alias hex='hexdump -C'
      (( $+commands[md5sum] )) && alias md5='md5sum'
      (( $+commands[sha1sum] )) && alias sha1='sha1sum'
      (( $+commands[sha256sum] )) && alias sha256='sha256sum'
      (( $+commands[lscpu] )) && alias cpu='lscpu'
      (( $+commands[smartctl] )) && alias smart='_sudo smartctl -a'
      (( $+commands[wg] )) && alias wgshow='_sudo wg show'
      (( $+commands[fdisk] )) && alias fdiskl='_sudo fdisk -l'
      (( $+commands[parted] )) && alias partedl='_sudo parted -l'
      (( $+commands[swapon] )) && alias swapl='swapon --show'
      (( $+commands[ip] )) && alias route='ip route'
      (( $+commands[ip] )) && alias neigh='ip neigh'
      (( $+commands[tree] )) && alias tree='tree -C --dirsfirst'
      (( $+commands[lsblk] )) && alias lsblk='lsblk -o NAME,FSTYPE,SIZE,MOUNTPOINT,LABEL'
      (( $+commands[dmesg] )) && alias dmesg='_sudo dmesg -T'
      (( $+commands[colordiff] )) && alias diff='colordiff'
      (( $+commands[jq] )) && alias json='jq .'
      (( $+commands[uuidgen] )) && alias uuid='uuidgen'
      (( $+commands[ip] )) && alias ip='ip -c'
      (( $+commands[ip] )) && alias ipa='ip -c addr'
      (( $+commands[ip] )) && alias ipr='ip -c route'
      (( $+commands[free] )) && alias free='free -h'
      (( $+commands[ping] )) && alias ping='ping -c 5'
      zstyle ':completion:*:sudo:*' command-path /usr/local/sbin /usr/local/bin /usr/sbin /usr/bin /sbin /bin
      zstyle ':completion:*:*:kill:*:processes' command 'ps -u $USER -o pid,%cpu,tty,cputime,cmd'
      zstyle ':completion:*:processes' command 'ps -u $USER -o pid,%cpu,tty,cputime,cmd'
      ;;
    cygwin*|msys*)
      alias winpath='cygpath -w'
      alias unixpath='cygpath -u'
      if (( $+commands[pacman] )); then
        alias pacup='pacman -Syu'
        alias pacin='pacman -S'
        alias pacse='pacman -Ss'
        alias pacrm='pacman -Rns'
      fi
      ;;
  esac
}

init_keybindings() {
  [[ -o interactive ]] || return 0
  bindkey -e
  # 上下方向键:按当前行前缀搜索历史
  bindkey '^[[A' history-beginning-search-backward
  bindkey '^[[B' history-beginning-search-forward
  # Ctrl/Alt + 左右:按词移动
  bindkey '^[[1;5C' forward-word
  bindkey '^[[1;5D' backward-word
  bindkey '^[[1;3C' forward-word
  bindkey '^[[1;3D' backward-word
  # Home / End / Delete / Shift+Tab
  bindkey '^[[H' beginning-of-line
  bindkey '^[[F' end-of-line
  bindkey '^[[1~' beginning-of-line
  bindkey '^[[4~' end-of-line
  bindkey '^[[3~' delete-char
  bindkey '^[[3;5~' backward-kill-word
  bindkey '^[[3;3~' kill-word
  bindkey '^[[5~' history-beginning-search-backward
  bindkey '^[[6~' history-beginning-search-forward
  bindkey '^[[Z' reverse-menu-complete
  # Ctrl+X Ctrl+E:用编辑器改当前命令
  autoload -Uz edit-command-line
  zle -N edit-command-line
  bindkey '^X^E' edit-command-line
  # Ctrl+X Ctrl+S:给当前命令加上/去掉 sudo
  zle -N toggle-sudo
  bindkey '^X^S' toggle-sudo

  # fzf 的 Ctrl+R / Ctrl+T / Alt+C
  if (( $+commands[fzf] )); then
    local f
    for f in /usr/share/fzf/key-bindings.zsh /usr/share/doc/fzf/examples/key-bindings.zsh ~/.fzf.zsh; do
      if [[ -r $f ]]; then
        source "$f"
        break
      fi
    done
  fi
}

init_postfixes() {
  # 还没有 postfixes,先固定一下提示级别
  typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
}

zshinit() {
  init_prefixes
  init_vars
  init_zinit
  init_completion
  init_aliases
  init_platform
  init_keybindings
  init_postfixes
}

# ======RUN======
zshinit
