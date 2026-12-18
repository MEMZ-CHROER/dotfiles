# ============================================================
#  .zshrc — 主要面向 Linux(Debian/Ubuntu/Kali),MSYS2 捎带兼容
#  注意:
#   - p10k instant prompt 只能出现在文件最顶部,且只执行一次
#   - 本文件必须使用 LF 换行(仓库里的 .gitattributes 已强制)
#   - 外部工具全部先检测再用,缺东西只会少功能,不会报错
#   - 函数导出默认开启:函数体写到 ~/.local/share/zsh/functions,
#     并在 ~/.zshenv 里 autoload(只对子 zsh 生效);
#     ZSH_EXPORT_FUNCTIONS=0 关闭,zsh-export-functions 强制刷新
# ============================================================

# ---- p10k instant prompt(必须尽早,且只执行一次)----
typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# 本文件的路径,用于导出函数时静态扫描这里的 function 定义
typeset -g ZSH_CONFIG_FILE=${(%):-%x}
[[ -n $ZSH_CONFIG_FILE ]] || ZSH_CONFIG_FILE=${ZDOTDIR:-$HOME}/.zshrc

# Custom Functions BEGINNING
function update_zshrc {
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

function install_zinit {
  local dir="${ZINIT_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/zinit}"
  if [[ -d "$dir/zinit.git" ]]; then
    echo "zinit 已经装好了: $dir/zinit.git"
    install_omz_plugins
    return 0
  fi
  command -v git >/dev/null 2>&1 || { echo "没有 git,先装 git 再来"; return 1; }
  mkdir -p "$dir" || return 1
  git clone --depth 1 https://github.com/zdharma-continuum/zinit.git "$dir/zinit.git" || {
    echo "clone 失败,检查一下网络或者代理"
    return 1
  }
  echo "zinit 装好了,执行 exec zsh(或 rz)重启就生效"
  install_omz_plugins
}

# 从 oh-my-zsh 复制常用小插件到本地(只装一次,之后启动纯本地 source)
# zinit 的单文件 snippet 每次启动都会联网查 Last-Modified,不适合 <1s 启动
function install_omz_plugins {
  local base=${XDG_DATA_HOME:-$HOME/.local/share}/zsh
  local src=$base/ohmyzsh
  local dest=$base/omz-plugins
  local -a names=(
    extract magic-enter fancy-ctrl-z copybuffer copyfile copypath
    web-search sudo encode64 gitignore rand-quote jsontools pip npm yarn
    command-not-found
  )

  command mkdir -p "$base" "$dest" 2>/dev/null || return 1

  if [[ ! -r $src/plugins/extract/extract.plugin.zsh ]]; then
    command -v git >/dev/null 2>&1 || { echo "没有 git,先装 git"; return 1; }
    local tmp=$base/.ohmyzsh.tmp.$$
    if ! command git clone --depth 1 --quiet https://github.com/ohmyzsh/ohmyzsh.git "$tmp" 2>/dev/null; then
      [[ -e $tmp ]] && command mv "$tmp" "$tmp.failed.$(date +%s)"
      GIT_SSH_COMMAND='ssh -o BatchMode=yes' \
        command git clone --depth 1 --quiet git@github.com:ohmyzsh/ohmyzsh.git "$tmp" 2>/dev/null || {
        [[ -e $tmp ]] && command mv "$tmp" "$tmp.failed.$(date +%s)"
        echo "oh-my-zsh 克隆失败(HTTPS/SSH 都不行),检查网络/代理/SSH key"
        return 1
      }
    fi
    [[ -e $src ]] && command mv "$src" "$src.old.$(date +%s)"
    command mv "$tmp" "$src" || return 1
  fi

  local n
  for n in $names; do
    [[ -r $src/plugins/$n/$n.plugin.zsh ]] || continue
    command cp "$src/plugins/$n/$n.plugin.zsh" "$dest/$n.plugin.zsh" 2>/dev/null || :
  done
  # Windows 上 git 可能带回 CRLF
  (( $+commands[sed] )) && command sed -i 's/\r$//' "$dest"/*.plugin.zsh 2>/dev/null
  echo "OMZ 插件已安装到: $dest"
}

function init_omz_plugins {
  local dir=${XDG_DATA_HOME:-$HOME/.local/share}/zsh/omz-plugins
  [[ -d $dir ]] || return 0
  # yarn 插件默认启动时执行 `yarn global bin`,会多花 0.5s;关掉
  zstyle ':omz:plugins:yarn' global-path no
  local n
  for n in extract magic-enter fancy-ctrl-z copybuffer copyfile copypath \
           web-search sudo encode64 gitignore rand-quote jsontools \
           pip npm yarn command-not-found; do
    [[ -r $dir/$n.plugin.zsh ]] || continue
    case $n in
      # zle/bindkey 相关的只在交互式 shell 里加载
      magic-enter|fancy-ctrl-z|copybuffer|sudo) [[ -o interactive ]] || continue ;;
      rand-quote) (( $+commands[curl] )) || continue ;;
      jsontools)  (( $+commands[node] || $+commands[python3] || $+commands[ruby] )) || continue ;;
      pip)        (( $+commands[pip3] || $+commands[pip] )) || continue ;;
      npm)        (( $+commands[npm] )) || continue ;;
      yarn)       (( $+commands[yarn] )) || continue ;;
    esac
    source "$dir/$n.plugin.zsh"
  done
}

# 常用 tput 能力直接输出 ANSI,避免插件启动时 fork 多次 tput(MSYS 上很慢);
# 其他能力仍转给真正的 tput。
function tput {
  case $1 in
    sgr0)  print -n $'\e[0m' ;;
    bold)  print -n $'\e[1m' ;;
    setaf) print -n $'\e[38;5;'"${2:-7}"'m' ;;
    setab) print -n $'\e[48;5;'"${2:-0}"'m' ;;
    *)     command tput "$@" ;;
  esac
}

function _sudo {
  if (( $+commands[sudo] )); then
    sudo "$@"
  else
    "$@"
  fi
}

# ---------- 目录 / 文件 ----------
function mkcd {
  [[ -n ${1-} ]] || { echo "用法: mkcd <目录>" >&2; return 1; }
  mkdir -p -- "$1" && cd -- "$1"
}

function cdf {
  [[ -n ${1-} ]] || { echo "用法: cdf <文件或目录>" >&2; return 1; }
  if [[ -d $1 ]]; then cd -- "$1"; else cd -- "${1:h}"; fi
}

function backup {
  [[ -n ${1-} ]] || { echo "用法: backup <文件>" >&2; return 1; }
  cp -a -- "$1" "$1.$(date +%Y%m%d-%H%M%S).bak" && echo "已备份: $1.*.bak"
}

function targz {
  [[ -n ${1-} ]] || { echo "用法: targz <目录或文件>" >&2; return 1; }
  local out="${1%/}.tar.gz"
  tar -czf "$out" -- "$1" && echo "已生成 $out"
}

function zipdir {
  [[ -n ${1-} ]] || { echo "用法: zipdir <目录>" >&2; return 1; }
  (( $+commands[zip] )) || { echo "没装 zip" >&2; return 1; }
  local out="${1%/}.zip"
  zip -r "$out" -- "$1" && echo "已生成 $out"
}

# ---------- 系统 / 网络 ----------
function localip {
  if [[ $OSTYPE == linux* ]] && (( $+commands[ip] )); then
    ip -4 -o addr show scope global | awk '{print $2, $4}'
  elif (( $+commands[ipconfig] )); then
    ipconfig 2>/dev/null | grep -i 'IPv4'
  else
    echo "没有 ip/ipconfig 可用" >&2
    return 1
  fi
}

function myip {
  if (( $+commands[curl] )); then
    curl -fsS --max-time 5 https://ifconfig.me/ip || echo "获取失败"
  elif (( $+commands[wget] )); then
    wget -qO- --timeout=5 https://ifconfig.me/ip
  else
    echo "需要 curl 或 wget" >&2
    return 1
  fi
}

function ports {
  if [[ $OSTYPE == linux* ]] && (( $+commands[ss] )); then
    ss -tulpn
  elif (( $+commands[netstat] )); then
    netstat -ano | grep -i listen
  else
    echo "没有 ss/netstat 可用" >&2
    return 1
  fi
}

function portkill {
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

function psg {
  [[ $# -gt 0 ]] || { echo "用法: psg <关键词>" >&2; return 1; }
  ps aux | grep -i -- "$*" | grep -v grep
}

function psmem { ps aux --sort=-%mem | head -n 11; }
function pscpu { ps aux --sort=-%cpu | head -n 11; }

function cputemp {
  local f
  for f in /sys/class/thermal/thermal_zone*/temp(N); do
    print -r -- "$(basename "${f%/temp}"): $(( $(<"$f") / 1000 ))°C"
  done
}

function upgradable {
  (( $+commands[apt] )) || { echo "没有 apt" >&2; return 1; }
  apt list --upgradable 2>/dev/null | tail -n +2
}

function du1 { du -h --max-depth=1 "${1:-.}" 2>/dev/null | sort -h; }

function mounts {
  if (( $+commands[column] )); then
    mount | column -t
  else
    mount
  fi
}

function gw { ip route 2>/dev/null | awk '/^default/ {print $3; exit}'; }

function pg {
  [[ $# -gt 0 ]] || { echo "用法: pg <关键词>" >&2; return 1; }
  (( $+commands[pgrep] )) || { echo "没有 pgrep" >&2; return 1; }
  pgrep -af -- "$*"
}

function ff {
  [[ -n ${1-} ]] || { echo "用法: ff <文件名片段>" >&2; return 1; }
  find . -iname "*$1*" 2>/dev/null
}

function gr {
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

function dnsq {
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

function own {
  [[ -n ${1-} ]] || { echo "用法: own <文件路径>" >&2; return 1; }
  (( $+commands[dpkg] )) || { echo "没有 dpkg" >&2; return 1; }
  dpkg -S -- "$1" 2>/dev/null
}

function aptsources {
  local f
  for f in /etc/apt/sources.list /etc/apt/sources.list.d/*; do
    [[ -f $f ]] || continue
    print -r -- "==> $f <=="
    cat "$f"
  done
}

function hold {
  [[ -n ${1-} ]] || { echo "用法: hold <包名...>" >&2; return 1; }
  _sudo apt-mark hold "$@"
}

function unhold {
  [[ -n ${1-} ]] || { echo "用法: unhold <包名...>" >&2; return 1; }
  _sudo apt-mark unhold "$@"
}

function dpl { dpkg -l 2>/dev/null | grep -i -- "${1:-}"; }

function slog {
  [[ -n ${1-} ]] || { echo "用法: slog <服务名>" >&2; return 1; }
  journalctl -u "$1" -f
}

function wprov {
  (( $+commands[apt-file] )) || { echo "没装 apt-file(apt install apt-file)" >&2; return 1; }
  apt-file search "$@"
}

function rebootreq {
  if [[ -f /var/run/reboot-required ]]; then
    echo "需要重启:"
    cat /var/run/reboot-required 2>/dev/null
  else
    echo "不需要重启"
  fi
}

function trash {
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

function urlencode {
  (( $+commands[python3] )) || { echo "需要 python3" >&2; return 1; }
  python3 -c 'import sys,urllib.parse; print(urllib.parse.quote(" ".join(sys.argv[1:])))' "$@"
}

function urldecode {
  (( $+commands[python3] )) || { echo "需要 python3" >&2; return 1; }
  python3 -c 'import sys,urllib.parse; print(urllib.parse.unquote(" ".join(sys.argv[1:])))' "$@"
}

function proxy {
  [[ -n ${1-} ]] || { echo "用法: proxy <地址,如 http://127.0.0.1:7890>" >&2; return 1; }
  export http_proxy=$1 https_proxy=$1 all_proxy=$1
  export HTTP_PROXY=$1 HTTPS_PROXY=$1 ALL_PROXY=$1
  echo "proxy = $1"
}

function noproxy {
  unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY
  echo "proxy 已关闭"
}

function mank {
  [[ $# -gt 0 ]] || { echo "用法: mank <关键词>" >&2; return 1; }
  man -k "$*" 2>/dev/null | head -n 30
}

function httpcode {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s -o /dev/null -w '%{http_code}\n' "$@"
}

function httptime {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s -o /dev/null -w 'DNS:%{time_namelookup}s 连接:%{time_connect}s TLS:%{time_appconnect}s 首字节:%{time_starttransfer}s 总计:%{time_total}s\n' "$@"
}

function trace {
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

function lsofport {
  [[ -n ${1-} ]] || { echo "用法: lsofport <端口>" >&2; return 1; }
  (( $+commands[lsof] )) || { echo "没有 lsof" >&2; return 1; }
  _sudo lsof -Pni ":$1"
}

function bigfiles {
  find "${1:-.}" -type f -size +100M -exec ls -lh {} + 2>/dev/null | sort -k5 -h
}

function pkgfiles {
  [[ -n ${1-} ]] || { echo "用法: pkgfiles <包名>" >&2; return 1; }
  (( $+commands[dpkg] )) || { echo "没有 dpkg" >&2; return 1; }
  dpkg -L "$1"
}

function aptlog {
  local f=/var/log/apt/history.log
  [[ -r $f ]] || { echo "没有 $f" >&2; return 1; }
  tail -n "${1:-50}" "$f"
}

function jvacuum {
  (( $+commands[journalctl] )) || { echo "没有 journalctl" >&2; return 1; }
  _sudo journalctl --vacuum-time="${1:-7d}"
}

function agent {
  (( $+commands[ssh-agent] )) || { echo "没有 ssh-agent" >&2; return 1; }
  if [[ -z ${SSH_AUTH_SOCK-} ]]; then
    eval "$(ssh-agent -s)" >/dev/null
  fi
  ssh-add "$@"
}

function makej {
  command make -j"$(nproc 2>/dev/null || echo 2)" "$@"
}

function oldfiles { find "${1:-.}" -type f -mtime +"${2:-30}" -ls 2>/dev/null; }

function emptydirs { find "${1:-.}" -type d -empty 2>/dev/null; }

function brokenlinks { find "${1:-.}" -xtype l 2>/dev/null; }

function countfiles { find "${1:-.}" -type f 2>/dev/null | wc -l; }

function retry {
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

function notify {
  if (( $+commands[notify-send] )); then
    notify-send "${1:-通知}" "${2:-完成}"
  else
    printf '\a%s\n' "${1:-完成}"
  fi
}

function oom {
  (( $+commands[journalctl] )) || { echo "没有 journalctl" >&2; return 1; }
  journalctl -k -g 'out of memory|oom-kill' 2>/dev/null | tail -n 50
}

function hw {
  if (( $+commands[lshw] )); then
    _sudo lshw -short
  elif (( $+commands[lspci] )); then
    lspci -nn
  else
    echo "没有 lshw/lspci" >&2
    return 1
  fi
}

function mkiso {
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

function gituser { git config user.name; git config user.email; }

# ---------- 备份(borg / restic) ----------
function borginit {
  [[ -n ${1-} ]] || { echo "用法: borginit <仓库目录>" >&2; return 1; }
  (( $+commands[borg] )) || { echo "没装 borgbackup" >&2; return 1; }
  borg init --encryption=repokey-blake2 "$1"
}

function borgbackup {
  [[ -n ${1-} && -n ${2-} ]] || { echo "用法: borgbackup <仓库目录> <要备份的路径>" >&2; return 1; }
  (( $+commands[borg] )) || { echo "没装 borgbackup" >&2; return 1; }
  borg create --stats --progress --compression zstd \
    "${1%/}::$(hostname -s 2>/dev/null || hostname)-$(date +%Y-%m-%d_%H%M)" "$2"
}

function borglist {
  [[ -n ${1-} ]] || { echo "用法: borglist <仓库目录>" >&2; return 1; }
  (( $+commands[borg] )) || { echo "没装 borgbackup" >&2; return 1; }
  borg list "$1"
}

function borgcheck {
  [[ -n ${1-} ]] || { echo "用法: borgcheck <仓库目录>" >&2; return 1; }
  (( $+commands[borg] )) || { echo "没装 borgbackup" >&2; return 1; }
  borg check "$1"
}

function borgprune {
  [[ -n ${1-} ]] || { echo "用法: borgprune <仓库目录>" >&2; return 1; }
  (( $+commands[borg] )) || { echo "没装 borgbackup" >&2; return 1; }
  borg prune --stats --keep-daily=7 --keep-weekly=4 --keep-monthly=6 "$1"
}

function resticinit {
  [[ -n ${1-} ]] || { echo "用法: resticinit <仓库目录>" >&2; return 1; }
  (( $+commands[restic] )) || { echo "没装 restic" >&2; return 1; }
  restic -r "$1" init
}

function resticbackup {
  [[ -n ${1-} && -n ${2-} ]] || { echo "用法: resticbackup <仓库> <要备份的路径>" >&2; return 1; }
  (( $+commands[restic] )) || { echo "没装 restic" >&2; return 1; }
  restic -r "$1" backup "$2"
}

function resticsnap {
  [[ -n ${1-} ]] || { echo "用法: resticsnap <仓库>" >&2; return 1; }
  (( $+commands[restic] )) || { echo "没装 restic" >&2; return 1; }
  restic -r "$1" snapshots
}

function resticrestore {
  [[ $# -ge 3 ]] || { echo "用法: resticrestore <仓库> <快照ID> <目标目录>" >&2; return 1; }
  (( $+commands[restic] )) || { echo "没装 restic" >&2; return 1; }
  restic -r "$1" restore "$2" --target "$3"
}

function resticprune {
  [[ -n ${1-} ]] || { echo "用法: resticprune <仓库>" >&2; return 1; }
  (( $+commands[restic] )) || { echo "没装 restic" >&2; return 1; }
  restic -r "$1" forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune
}

# ---------- SSH ----------
function sshcfg {
  [[ -r ~/.ssh/config ]] || { echo "没有 ~/.ssh/config" >&2; return 1; }
  awk '/^[Hh]ost[[:space:]]/ { for (i = 2; i <= NF; i++) if ($i !~ /[*?]/) print $i }' ~/.ssh/config
}

function sshadd {
  [[ -n ${1-} && -n ${2-} ]] || { echo "用法: sshadd <别名> <user@host> [端口] [私钥]" >&2; return 1; }
  local name=$1 target=$2 port=${3:-22} key=${4:-}
  local cfg=~/.ssh/config
  mkdir -p ~/.ssh
  chmod 700 ~/.ssh
  touch "$cfg"
  chmod 600 "$cfg"
  {
    print -r -- ""
    print -r -- "Host $name"
    print -r -- "  HostName ${target#*@}"
    if [[ $target == *@* ]]; then
      print -r -- "  User ${target%%@*}"
    fi
    print -r -- "  Port $port"
    [[ -n $key ]] && print -r -- "  IdentityFile $key"
  } >> "$cfg"
  echo "已添加 Host $name 到 $cfg"
}

# ---------- systemd user unit ----------
function unitnew {
  [[ -n ${1-} ]] || { echo "用法: unitnew <名称> [启动命令]" >&2; return 1; }
  local name=$1 exec=${2:-/usr/bin/true}
  local dir=$HOME/.config/systemd/user
  local f="$dir/$name.service"
  [[ -e $f ]] && { echo "$f 已存在" >&2; return 1; }
  mkdir -p "$dir"
  cat > "$f" <<EOF
[Unit]
Description=$name

[Service]
Type=simple
ExecStart=$exec
Restart=on-failure
RestartSec=5
WorkingDirectory=$HOME

[Install]
WantedBy=default.target
EOF
  systemctl --user daemon-reload 2>/dev/null
  echo "已创建 $f"
  echo "启用: systemctl --user enable --now $name"
}

function unitedit {
  [[ -n ${1-} ]] || { echo "用法: unitedit <名称>" >&2; return 1; }
  systemctl --user edit --full "$1"
}

function unitlogs {
  [[ -n ${1-} ]] || { echo "用法: unitlogs <名称>" >&2; return 1; }
  journalctl --user -u "$1" -f
}

# ---------- HTTP 压测 ----------
function httpbench {
  [[ -n ${1-} ]] || { echo "用法: httpbench <url> [请求数] [并发]" >&2; return 1; }
  local url=$1 n=${2:-100} c=${3:-10}
  if (( $+commands[ab] )); then
    ab -n "$n" -c "$c" "$url"
  elif (( $+commands[wrk] )); then
    wrk -t"$c" -c"$c" -d10s "$url"
  elif (( $+commands[hey] )); then
    hey -n "$n" -c "$c" "$url"
  else
    echo "需要 ab(apache2-utils)/wrk/hey" >&2
    return 1
  fi
}

# ---------- cron ----------
function cronadd {
  [[ $# -ge 2 ]] || { echo '用法: cronadd "分 时 日 月 周" <命令>' >&2; return 1; }
  (( $+commands[crontab] )) || { echo "没有 crontab" >&2; return 1; }
  local schedule=$1; shift
  ( crontab -l 2>/dev/null; printf '%s %s\n' "$schedule" "$*" ) | crontab -
  echo "已添加: $schedule $*"
}

function cronrm {
  [[ -n ${1-} ]] || { echo "用法: cronrm <匹配内容>" >&2; return 1; }
  (( $+commands[crontab] )) || { echo "没有 crontab" >&2; return 1; }
  crontab -l 2>/dev/null | grep -v -F -- "$1" | crontab -
  echo "已删除匹配 '$1' 的行"
}

# ---------- apt 源切换 ----------
function aptmirror {
  local mirror=${1-}
  if [[ -z $mirror ]]; then
    echo "用法: aptmirror <镜像主机>"
    echo "  Debian: mirrors.tuna.tsinghua.edu.cn | mirrors.aliyun.com | mirrors.ustc.edu.cn | deb.debian.org"
    echo "  Ubuntu: mirrors.tuna.tsinghua.edu.cn | mirrors.aliyun.com | archive.ubuntu.com"
    return 1
  fi
  [[ $mirror =~ ^[A-Za-z0-9.-]+$ ]] || { echo "镜像主机格式不对(只填主机名)" >&2; return 1; }
  (( $+commands[apt] )) || { echo "没有 apt" >&2; return 1; }
  local files=() f
  for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
    [[ -f $f ]] && files+=("$f")
  done
  (( ${#files} )) || { echo "没找到 apt 源文件" >&2; return 1; }
  local backup=$HOME/.apt-sources-backup-$(date +%Y%m%d-%H%M%S)
  mkdir -p "$backup"
  for f in "${files[@]}"; do
    _sudo cp -- "$f" "$backup/$(basename "$f")" || return 1
  done
  echo "已备份到 $backup"
  for f in "${files[@]}"; do
    _sudo sed -i -E \
      's#(https?://)(deb\.debian\.org|security\.debian\.org|archive\.ubuntu\.com|security\.ubuntu\.com|ports\.ubuntu\.com)#\1'"$mirror"'#g' \
      "$f" || return 1
  done
  echo "已把官方主机替换为 $mirror,下一步执行 aptup"
}

# ---------- 更多系统 / 文件工具 ----------
function mkfile {
  [[ -n ${1-} ]] || { echo "用法: mkfile <大小,如 10M> [文件名]" >&2; return 1; }
  local size=$1 name=${2:-file}
  if (( $+commands[fallocate] )); then
    fallocate -l "$size" "$name"
  else
    truncate -s "$size" "$name"
  fi
}

function mntiso {
  [[ $# -ge 2 ]] || { echo "用法: mntiso <iso> <挂载点>" >&2; return 1; }
  _sudo mkdir -p "$2" && _sudo mount -o loop,ro "$1" "$2"
}

function umnt {
  [[ -n ${1-} ]] || { echo "用法: umnt <挂载点>" >&2; return 1; }
  _sudo umount "$1"
}

function emptytrash {
  if (( $+commands[gio] )); then
    gio trash --empty
  else
    echo "需要 gio(glib)" >&2
    return 1
  fi
}

function perm {
  [[ $# -gt 0 ]] || { echo "用法: perm <文件...>" >&2; return 1; }
  stat -c '%A %U:%G %n' "$@" 2>/dev/null || stat -f '%Sp %Su:%Sg %N' "$@"
}

function tarxz {
  [[ -n ${1-} ]] || { echo "用法: tarxz <目录或文件>" >&2; return 1; }
  local out="${1%/}.tar.xz"
  tar -cJf "$out" -- "$1" && echo "已生成 $out"
}

function randhex {
  (( $+commands[openssl] )) || { echo "需要 openssl" >&2; return 1; }
  openssl rand -hex "${1:-16}"
}

function killtree {
  [[ -n ${1-} ]] || { echo "用法: killtree <pid>" >&2; return 1; }
  (( $+commands[pkill] )) || { echo "没有 pkill" >&2; return 1; }
  pkill -TERM -P "$1" 2>/dev/null
  kill -TERM "$1" 2>/dev/null
}

function colortest {
  local i
  for i in {0..255}; do
    printf '\e[38;5;%dm%3d\e[0m ' "$i" "$i"
    (( (i + 1) % 16 == 0 )) && echo
  done
}

function dice { echo $(( RANDOM % ${1:-6} + 1 )); }
function coin { (( RANDOM % 2 )) && echo 正 || echo 反; }

function countdown {
  local n=${1:-5}
  while (( n > 0 )); do
    printf '\r%2d ' "$n"
    sleep 1
    (( n-- ))
  done
  echo
}

function every {
  [[ $# -ge 2 ]] || { echo "用法: every <秒> <命令...>" >&2; return 1; }
  local s=$1; shift
  while true; do
    clear 2>/dev/null
    "$@"
    sleep "$s"
  done
}

function geoip {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s "http://ip-api.com/json/${1:-}"
}

function ipinfo {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s "https://ipinfo.io/${1:-}"
}

function pipoutdated {
  if (( $+commands[pip3] )); then
    pip3 list --outdated
  elif (( $+commands[pip] )); then
    pip list --outdated
  else
    echo "没有 pip" >&2
    return 1
  fi
}

function pipup {
  [[ -n ${1-} ]] || { echo "用法: pipup <包名...>" >&2; return 1; }
  if (( $+commands[pip3] )); then
    pip3 install --upgrade "$@"
  elif (( $+commands[pip] )); then
    pip install --upgrade "$@"
  else
    echo "没有 pip" >&2
    return 1
  fi
}

function gitrecent {
  git for-each-ref --sort=-committerdate \
    --format='%(refname:short)  %(committerdate:relative)' refs/heads 2>/dev/null | head -n 10
}

function gitcount { git rev-list --count HEAD 2>/dev/null; }

function gitamend { git commit --amend --no-edit "$@"; }

function gitunstage { git restore --staged -- "$@" 2>/dev/null || git reset HEAD -- "$@"; }

function kns {
  [[ -n ${1-} ]] || { echo "用法: kns <命名空间>" >&2; return 1; }
  kubectl config set-context --current --namespace="$1"
}

function kctx {
  if [[ -n ${1-} ]]; then
    kubectl config use-context "$1"
  else
    kubectl config get-contexts
  fi
}

function klogs {
  [[ -n ${1-} ]] || { echo "用法: klogs <pod> [容器]" >&2; return 1; }
  kubectl logs -f "$@"
}

function ksh {
  [[ -n ${1-} ]] || { echo "用法: ksh <pod> [shell]" >&2; return 1; }
  kubectl exec -it "$1" -- "${2:-sh}"
}

function insert-date { LBUFFER+="$(date +%F)"; }

function today { date +%F; }
function tomorrow { date -d tomorrow +%F 2>/dev/null || date -v+1d +%F; }
function yesterday { date -d yesterday +%F 2>/dev/null || date -v-1d +%F; }

function largest { du -ah "${1:-.}" 2>/dev/null | sort -rh | head -n "${2:-20}"; }

function newest {
  find "${1:-.}" -type f -printf '%T@ %p\n' 2>/dev/null \
    | sort -rn | head -n "${2:-10}" | cut -d' ' -f2-
}

function pathadd {
  [[ -d ${1-} ]] || { echo "用法: pathadd <目录>" >&2; return 1; }
  typeset -gU path
  path=("$1" $path)
  echo "PATH 前插: $1"
}

function wifi {
  if (( $+commands[nmcli] )); then
    nmcli device wifi list
  elif (( $+commands[iwlist] )); then
    _sudo iwlist scan 2>/dev/null | grep -E 'ESSID|Signal'
  else
    echo "没有 nmcli/iwlist" >&2
    return 1
  fi
}

function sshgen {
  [[ -n ${1-} ]] || { echo "用法: sshgen <邮箱或备注>" >&2; return 1; }
  ssh-keygen -t ed25519 -C "$1"
}

function diffdir {
  [[ $# -ge 2 ]] || { echo "用法: diffdir <目录1> <目录2>" >&2; return 1; }
  diff -r "$1" "$2"
}

function mime {
  (( $+commands[file] )) || { echo "没有 file" >&2; return 1; }
  file --mime-type -b "$@"
}

function gitignore {
  [[ -n ${1-} ]] || { echo "用法: gitignore <语言,语言>" >&2; return 1; }
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -sL "https://www.toptal.com/developers/gitignore/api/$1" >> .gitignore \
    && echo "已追加 $1 模板到 .gitignore"
}

function gpgenc {
  [[ -n ${1-} && -f $1 ]] || { echo "用法: gpgenc <文件>" >&2; return 1; }
  (( $+commands[gpg] )) || { echo "没有 gpg" >&2; return 1; }
  gpg -c --output "$1.gpg" "$1"
}

function gpgdec {
  [[ -n ${1-} && -f $1 ]] || { echo "用法: gpgdec <文件.gpg>" >&2; return 1; }
  (( $+commands[gpg] )) || { echo "没有 gpg" >&2; return 1; }
  gpg -d "$1"
}

function aesenc {
  [[ -n ${1-} && -f $1 ]] || { echo "用法: aesenc <文件>" >&2; return 1; }
  (( $+commands[openssl] )) || { echo "需要 openssl" >&2; return 1; }
  openssl enc -aes-256-cbc -pbkdf2 -salt -in "$1" -out "$1.enc"
}

function aesdec {
  [[ -n ${1-} && -f $1 ]] || { echo "用法: aesdec <文件.enc>" >&2; return 1; }
  (( $+commands[openssl] )) || { echo "需要 openssl" >&2; return 1; }
  openssl enc -d -aes-256-cbc -pbkdf2 -in "$1" -out "${1%.enc}"
}

function certgen {
  [[ -n ${1-} ]] || { echo "用法: certgen <域名>" >&2; return 1; }
  (( $+commands[openssl] )) || { echo "需要 openssl" >&2; return 1; }
  # MSYS/Git Bash 会把 /CN=... 当路径转换,这里关掉(Linux 上这两个变量无影响)
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' \
    openssl req -x509 -newkey rsa:4096 -sha256 -days 365 -nodes \
    -keyout "$1.key" -out "$1.crt" -subj "/CN=$1"
}

function certinfo {
  [[ -n ${1-} && -f $1 ]] || { echo "用法: certinfo <证书>" >&2; return 1; }
  openssl x509 -in "$1" -noout -subject -issuer -dates
}

if [[ -o interactive ]]; then
  function _term_title { print -Pn '\e]0;%~\a' }
  precmd_functions+=(_term_title)

  # 长命令完成后通知(默认关闭;在 .zshrc 里设 ZSH_LONG_NOTIFY=30 启用,单位秒)
  if (( ${ZSH_LONG_NOTIFY:-0} > 0 )) && zmodload zsh/datetime 2>/dev/null; then
    _long_cmd_start=0
    function _long_cmd_preexec { _long_cmd_start=$EPOCHSECONDS }
    function _long_cmd_precmd {
      (( _long_cmd_start > 0 )) || return 0
      local d=$(( EPOCHSECONDS - _long_cmd_start ))
      _long_cmd_start=0
      (( d >= ZSH_LONG_NOTIFY )) && notify "命令完成" "耗时 ${d}s"
    }
    preexec_functions+=(_long_cmd_preexec)
    precmd_functions+=(_long_cmd_precmd)
  fi
fi

# ---------- 版本管理器懒加载(不存在就跳过,启动零开销) ----------
if [[ -s $HOME/.nvm/nvm.sh ]]; then
  function nvm { unset -f nvm; source "$HOME/.nvm/nvm.sh"; nvm "$@"; }
fi
if (( $+commands[pyenv] )); then
  function pyenv { unset -f pyenv; eval "$(command pyenv init -)"; pyenv "$@"; }
fi
if (( $+commands[rbenv] )); then
  function rbenv { unset -f rbenv; eval "$(command rbenv init -)"; rbenv "$@"; }
fi
if [[ -s $HOME/.asdf/asdf.sh ]]; then
  function asdf { unset -f asdf; source "$HOME/.asdf/asdf.sh"; asdf "$@"; }
fi

function flushdns {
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

function sysinfo {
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

function hosts {
  if (( $+commands[sudo] )); then
    sudo -e /etc/hosts
  else
    "${EDITOR:-vi}" /etc/hosts
  fi
}

function weather {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -s "wttr.in/${1:-}?lang=zh&m" || echo "获取失败"
}

function sshls {
  [[ -r ~/.ssh/known_hosts ]] || { echo "没有 ~/.ssh/known_hosts" >&2; return 1; }
  awk '{print $1}' ~/.ssh/known_hosts | tr ',' '\n' | grep -v '^|' | sort -u
}

function pubkey {
  local f found=0
  for f in ~/.ssh/*.pub(N); do
    print -r -- "# $f"
    cat "$f"
    found=1
  done
  (( found )) || { echo "没有找到公钥" >&2; return 1; }
}

function headers {
  (( $+commands[curl] )) || { echo "需要 curl" >&2; return 1; }
  curl -sIL "$@"
}

function sslcheck {
  [[ -n ${1-} ]] || { echo "用法: sslcheck <域名>" >&2; return 1; }
  (( $+commands[openssl] )) || { echo "需要 openssl" >&2; return 1; }
  openssl s_client -connect "$1:443" -servername "$1" </dev/null 2>/dev/null \
    | openssl x509 -noout -subject -issuer -dates
}

function battery {
  local b
  for b in /sys/class/power_supply/BAT*(N); do
    print -r -- "$(basename "$b"): $(<"$b/capacity")% ($(<"$b/status"))"
  done
}

function gitroot {
  local r
  r=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$r" || {
    echo "不在 git 仓库里" >&2
    return 1
  }
}

function gitsize { git count-objects -vH; }

function sysup {
  if (( $+commands[apt] )); then
    _sudo apt update && _sudo apt upgrade
  fi
  if (( $+functions[zup] )); then
    zup
  fi
}

function epoch { date +%s; }
function fromepoch { [[ -n ${1-} ]] && date -d "@$1"; }

# ---------- 开发 / 杂项 ----------
function pyclean {
  find . -type d -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null
  find . -type f -name '*.pyc' -delete 2>/dev/null
}

function venv {
  local dir=${1:-.venv}
  (( $+commands[python3] )) || { echo "没找到 python3" >&2; return 1; }
  [[ -d $dir ]] || python3 -m venv "$dir" || return 1
  local act="$dir/bin/activate"
  [[ -f $act ]] || act="$dir/Scripts/activate"
  [[ -f $act ]] || { echo "没找到 activate 脚本" >&2; return 1; }
  source "$act"
}

function deb {
  [[ -n ${1-} && -f $1 ]] || { echo "用法: deb <xxx.deb>" >&2; return 1; }
  (( $+commands[dpkg] )) || { echo "这不是 Debian/Ubuntu 系?" >&2; return 1; }
  _sudo dpkg -i -- "$1" || _sudo apt-get -f install -y
}

function histstat {
  fc -l 1 | sed 's/^ *[0-9]* *//' | sort | uniq -c | sort -rn | head -20
}

function histgrep {
  [[ -n ${1-} ]] || { echo "用法: histgrep <关键词>" >&2; return 1; }
  fc -l 1 | grep -i -- "$1"
}

function zhelp {
  print -r -- "目录文件 : mkcd take cdf ff fcd fopen trash emptytrash backup targz tarxz zipdir mkfile perm du1 largest newest oldfiles countfiles"
  print -r -- "搜索     : gr ff fd fdfind fcd fopen fkill"
  print -r -- "系统网络 : sysinfo hw battery cputemp psg pg psmem pscpu ports portkill lsofport load gw"
  print -r -- "网络     : myip localip geoip ipinfo dnsq trace httpcode httptime headers sslcheck cert wifi"
  print -r -- "Debian   : aptup aptfull aptin aptrm aptpurge aptauto aptse aptl aptshow aptpolicy aptfix aptclean aptsources upgradable hold unhold own pkgfiles wprov deb aptmirror aptlog"
  print -r -- "systemd  : sst sstart sstop sre sen senow sdis sreload sfailed stimers srunning senabled scat sshow ssockets jctl jerr jlog jtoday jprev jboot jkernel jlist jgrep jusage slog jvacuum"
  print -r -- "user unit: senu susu suru unitls unitnew unitedit unitlogs"
  print -r -- "docker   : dps dpsa di dlog dexec dstop dstart drm drmi dco dcu dcd dcl dclean dstats dvols dnets dip dsh dbash dstopall"
  print -r -- "k8s      : k kns kctx klogs ksh"
  print -r -- "git      : gitroot gitrecent gitcount gitsize gituser gitamend gitunstage fbr gitignore"
  print -r -- "python   : venv pyclean pipoutdated pipup"
  print -r -- "备份     : borginit borgbackup borglist borgcheck borgprune resticinit resticbackup resticsnap resticrestore resticprune"
  print -r -- "ssh      : sshcfg sshadd sshgen sshls pubkey agent scid"
  print -r -- "加密     : randpw randhex gpgenc gpgdec aesenc aesdec certgen certinfo b64e b64d"
  print -r -- "杂项     : calc timer serve open clipcopy clippaste notify weather qr colortest dice coin countdown every histstat histgrep"
  print -r -- "子进程   : zsh-export-functions(重新导出函数给子 zsh)"
  print -r -- "插件     : install_zinit install_omz_plugins zlist zstatus"
  print -r -- "更新     : zshconfig reload rz zup sysup update_zshrc zhelp"
}

function randpw {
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

function b64e { if (( $# )); then base64 -w 0 "$@"; else base64 -w 0; fi; }
function b64d { base64 -d "$@"; }

if (( $+commands[qrencode] )); then
  function qr { print -r -- "$*" | qrencode -t ANSIUTF8; }
fi

function calc {
  [[ $# -gt 0 ]] || { echo "用法: calc <表达式>,例如 calc '2**10'" >&2; return 1; }
  print $(( $* ))
}

function timer {
  local start=$SECONDS
  "$@"
  local rc=$?
  echo "耗时 $(( SECONDS - start )) 秒"
  return $rc
}

function serve {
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

function open {
  if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
    cmd.exe //c start "" "$@"
  elif (( $+commands[xdg-open] )); then
    xdg-open "$@"
  else
    echo "没有可用的打开方式" >&2
    return 1
  fi
}

function clipcopy {
  local input=${1-} cmd
  if (( $+commands[clip.exe] )); then
    cmd=(clip.exe)
  elif (( $+commands[wl-copy] )); then
    cmd=(wl-copy)
  elif (( $+commands[xclip] )); then
    cmd=(xclip -selection clipboard)
  elif (( $+commands[xsel] )); then
    cmd=(xsel --clipboard --input)
  else
    echo "没有剪贴板工具" >&2
    return 1
  fi
  # 可选参数:从文件读;否则从 stdin 读(兼容 pbcopy / copyfile)
  if [[ -n $input ]]; then
    "${cmd[@]}" < "$input"
  else
    "${cmd[@]}"
  fi
}

function clippaste {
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

function zup {
  if (( $+functions[zinit] )); then
    zinit self-update
    zinit update --all
  else
    echo "zinit 没装,先运行 install_zinit" >&2
    return 1
  fi
}

function zshconfig {
  "${EDITOR:-vi}" ~/.zshrc
}

function toggle-sudo {
  if [[ $BUFFER == sudo\ * ]]; then
    BUFFER=${BUFFER#sudo }
  else
    BUFFER="sudo $BUFFER"
  fi
  CURSOR=${#BUFFER}
}

# ---------- fzf 小工具(没有 fzf 时调用会报错,不影响启动) ----------
function fcd {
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

function fopen {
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

function fkill {
  local line pid
  line=$(ps -ef 2>/dev/null | sed 1d | fzf --height 40%) || return
  pid=$(print -r -- "$line" | awk '{print $2}')
  [[ -n $pid ]] && kill -9 "$pid" && echo "已结束进程 $pid"
}

function fbr {
  (( $+commands[git] && $+commands[fzf] )) || { echo "需要 git 和 fzf" >&2; return 1; }
  local b
  b=$(git branch --all --format='%(refname:short)' 2>/dev/null | grep -v '^origin/HEAD$' | fzf) || return
  [[ -n $b ]] && { git switch "${b#origin/}" 2>/dev/null || git checkout "${b#origin/}"; }
}
# Custom Functions END

function init_prefixes {
  # instant prompt 已在文件顶部处理,这里固定提示级别就行
  typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
}

function init_vars {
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
  setopt BASH_AUTO_LIST COMBINING_CHARS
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
    export FZF_CTRL_T_OPTS=${FZF_CTRL_T_OPTS:-'--preview "bat --style=numbers --color=always {} 2>/dev/null || cat {}"'}
    export FZF_ALT_C_OPTS=${FZF_ALT_C_OPTS:-'--preview "eza --tree --level=2 --color=always {} 2>/dev/null || ls -1 {}"'}
  fi

  # ---- zsh 自带的小工具 ----
  autoload -Uz zmv zargs zcalc zcp zln
  alias mmv='noglob zmv -W'

  ez="eza --icons=always --color=always --group-directories-first --git"
}

function init_zinit {
  local zinit_src="${ZINIT_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/zinit}/zinit.git/zinit.zsh"
  if [[ ! -r $zinit_src ]]; then
    echo "没找到 zinit($zinit_src),插件和主题这次先跳过。"
    echo "想补上就运行 install_zinit,然后 exec zsh"
    return 1
  fi
  # 减少 zinit 启动时的磁盘访问
  typeset -gA ZINIT
  ZINIT[OPTIMIZE_OUT_DISK_ACCESSES]=1
  source "$zinit_src"
  autoload -Uz _zinit
  (( ${+_comps} )) && _comps[zinit]=_zinit

  # 补全建议策略(必须在 light 之前设置)
  typeset -g ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
  typeset -g ZSH_AUTOSUGGEST_STRATEGY=(history completion)
  typeset -g ZSH_AUTOSUGGEST_USE_ASYNC=1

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

  zinit ice lucid proto"$proto" && zinit light mafredri/zsh-async
  zinit ice lucid proto"$proto" && zinit light zsh-users/zsh-history-substring-search
  zinit ice wait lucid atload'_zsh_autosuggest_start; bindkey "^ " autosuggest-accept' proto"$proto" && zinit light zsh-users/zsh-autosuggestions
  zinit ice wait lucid proto"$proto" && zinit light agkozak/zsh-z
  zinit ice wait lucid proto"$proto" && zinit light MichaelAquilina/zsh-you-should-use
  # 直接告诉 autopair 原始 widget,避免它 source 时 fork bindkey/cut(MSYS 上很慢)
  typeset -g AUTOPAIR_SPC_WIDGET='self-insert'
  typeset -g AUTOPAIR_BKSPC_WIDGET='backward-delete-char'
  typeset -g AUTOPAIR_DELWORD_WIDGET='backward-kill-word'
  zinit ice wait lucid proto"$proto" && zinit light hlissner/zsh-autopair

  # ---- oh-my-zsh 小插件 ----
  # 这些插件由 install_omz_plugins 复制到本地目录,启动时直接 source。
  # 不走 zinit snippet:单文件 snippet 每次启动都会联网查 Last-Modified,
  # 既拖慢启动,又让离线 shell 卡住。
  typeset -g MAGIC_ENTER_GIT_COMMAND='git status -sb'
  typeset -g MAGIC_ENTER_OTHER_COMMAND='ls -lh'
  # fzf 书签(默认 Ctrl+G 会和 send-break 冲突,改到 Ctrl+X Ctrl+G)
  if (( $+commands[fzf] )); then
    typeset -g FZF_MARKS_JUMP='^X^G'
    # 预置命令,避免插件 source 时 fork `fzf --version`
    typeset -g FZF_MARKS_COMMAND='fzf --height 40% --reverse'
    zinit ice wait lucid pick'fzf-marks.plugin.zsh' proto"$proto" && zinit light urbainvaes/fzf-marks
  fi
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
  # MSYS/Cygwin 上 gitstatusd 的 fifo 建不起来,关掉避免报错和慢速回退
  [[ $OSTYPE == (msys|cygwin)* ]] && typeset -g POWERLEVEL9K_DISABLE_GITSTATUS=true
  zinit ice depth=1 proto"$proto" && zinit light romkatv/powerlevel10k
  [[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
  return 0
}

function init_completion {
  zmodload zsh/complist 2>/dev/null
  local cache_dir=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
  [[ -d $cache_dir ]] || mkdir -p -- "$cache_dir" 2>/dev/null
  # zinit 已经跑过 compinit 就跳过;没有 zinit 时保证补全可用
  if (( ! ${+_comps} )); then
    autoload -Uz compinit
    # dump 固定在缓存目录,不随 ZDOTDIR 变化而重新全量扫描 fpath
    compinit -C -d "$cache_dir/.zcompdump"
  fi
  zstyle ':completion:*' use-cache on
  zstyle ':completion:*' cache-path "$cache_dir"
  zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
  zstyle ':completion:*' squeeze-slashes true
  zstyle ':completion:*' special-dirs true
  zstyle ':completion:*' list-suffixes true
  zstyle ':completion:*' expand prefix suffix
  zstyle ':completion:*' insert-unambiguous true
  zstyle ':completion:*' accept-exact-dirs true
  zstyle ':completion:*:manuals' separate-sections true
  zstyle ':completion:*' ignored-patterns '*.o|*.pyc|*.swp|*~|.DS_Store|*.tmp'
  zstyle ':completion:*:cd:*' tag-order local-directories directory-stack path-directories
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

function init_aliases {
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
  alias ws='web_search'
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
    alias ldirs="${ez} -D"
  else
    # 没有 eza 就退回系统 ls(GNU coreutils 都支持这些参数)
    alias ls='ls --color=auto --group-directories-first'
    alias l='ls --color=auto --group-directories-first'
    alias la='ls -lAh --color=auto --group-directories-first'
    alias ll='ls -lh --color=auto --group-directories-first'
    alias lr='ls -lR --color=auto --group-directories-first'
    alias lt='ls -R --color=auto --group-directories-first'
    alias ltr='ls -lht --color=auto --group-directories-first'
    alias ldirs='ls -d */ --color=auto'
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
    alias tn='tmux new -s'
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
  alias fstab='cat /etc/fstab'
  alias osrel='cat /etc/os-release'
  (( $+commands[gpg] )) && alias gpgkeys='gpg --list-secret-keys --keyid-format=long'
  (( $+commands[lsusb] )) && alias usb='lsusb'
  (( $+commands[crontab] )) && alias cronls='crontab -l'
  (( $+commands[crontab] )) && alias croned='crontab -e'
  (( $+commands[vim] )) && alias vi='vim'
  alias tailf='tail -f'
  (( $+commands[unzip] )) && alias zipls='unzip -l'
  alias chmodx='chmod +x'
  alias chmod644='chmod 644'
  alias chmod755='chmod 755'
  alias pbcopy='clipcopy'
  alias pbpaste='clippaste'
  alias home='cd ~'
  alias tmp='cd /tmp'
  [[ -d $HOME/Downloads ]] && alias dl='cd ~/Downloads'
  [[ -d $HOME/Desktop ]] && alias desk='cd ~/Desktop'
  [[ -d $HOME/.config ]] && alias cfg='cd ~/.config'
  (( $+commands[speedtest-cli] )) && alias speedtest='speedtest-cli'
  (( $+commands[yt-dlp] )) && alias ytmp3='yt-dlp -x --audio-format mp3'
  (( $+functions[p10k] )) && alias p10kconfig='p10k configure'
  (( $+functions[zinit] )) && alias zlist='zinit list'
  (( $+functions[zinit] )) && alias zstatus='zinit status'
}

function init_platform {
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
        alias senu='systemctl --user enable --now'
        alias susu='systemctl --user status'
        alias suru='systemctl --user restart'
        alias unitls='systemctl --user list-units --type=service --all'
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
        alias ssockets='systemctl list-sockets'
        if (( $+commands[journalctl] )); then
          alias jctl='journalctl -f'
          alias juser='journalctl --user'
          alias jerr='journalctl -p err -b'
          alias jlog='journalctl -xe'
          alias jtoday='journalctl --since today'
          alias jprev='journalctl -b -1'
          alias jboot='journalctl -b'
          alias jkernel='journalctl -k'
          alias jlist='journalctl --list-boots'
          alias jgrep='journalctl -g'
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
        function dclean { docker system prune -af --volumes; }
        function dstats { docker stats --no-stream; }
        function dvols { docker volume ls; }
        function dnets { docker network ls; }
        function dip { [[ -n ${1-} ]] && docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$1"; }
        function dsh { [[ -n ${1-} ]] && docker exec -it "$1" sh; }
        function dbash { [[ -n ${1-} ]] && docker exec -it "$1" bash; }
        function dstopall { docker stop $(docker ps -q) 2>/dev/null; }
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
      (( ! $+commands[pip] )) && (( $+commands[pip3] )) && alias pip='noglob pip3'
      (( $+commands[python3] )) && alias py='python3'
      (( $+commands[hexdump] )) && alias hex='hexdump -C'
      (( $+commands[md5sum] )) && alias md5='md5sum'
      (( $+commands[sha1sum] )) && alias sha1='sha1sum'
      (( $+commands[sha256sum] )) && alias sha256='sha256sum'
      (( $+commands[lscpu] )) && alias cpu='lscpu'
      (( $+commands[smartctl] )) && alias smart='_sudo smartctl -a'
      (( $+commands[wg] )) && alias wgshow='_sudo wg show'
      (( $+commands[lspci] )) && alias pci='lspci -nn'
      (( $+commands[sensors] )) && alias sensors='sensors -A'
      (( $+commands[nvme] )) && alias nvmel='_sudo nvme list'
      (( $+commands[blkid] )) && alias blkid='_sudo blkid'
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

function init_keybindings {
  [[ -o interactive ]] || return 0
  bindkey -e
  # 上下方向键:优先用 history-substring-search,没有就退回按前缀搜索
  if (( $+widgets[history-substring-search-up] )); then
    bindkey '^[[A' history-substring-search-up
    bindkey '^[[B' history-substring-search-down
  else
    bindkey '^[[A' history-beginning-search-backward
    bindkey '^[[B' history-beginning-search-forward
  fi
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
  if (( $+widgets[history-substring-search-up] )); then
    bindkey '^[[5~' history-substring-search-up
    bindkey '^[[6~' history-substring-search-down
  else
    bindkey '^[[5~' history-beginning-search-backward
    bindkey '^[[6~' history-beginning-search-forward
  fi
  bindkey '^[[Z' reverse-menu-complete
  # Ctrl+X Ctrl+E:用编辑器改当前命令
  autoload -Uz edit-command-line
  zle -N edit-command-line
  bindkey '^X^E' edit-command-line
  # Ctrl+X Ctrl+D:插入今天日期
  zle -N insert-date
  bindkey '^X^D' insert-date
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

function init_postfixes {
  # 还没有 postfixes,先固定一下提示级别
  typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
}

# 把本文件定义的函数写到 fpath 目录,并在 ~/.zshenv 里 autoload,
# 这样子 zsh 进程(zsh -c、zsh script.zsh)首次调用时会自动加载。
# 注意:zsh 没有 bash 的 export -f;非 zsh 子进程无法使用这些函数。
function init_export_functions {
  local dir=${XDG_DATA_HOME:-$HOME/.local/share}/zsh/functions
  local src=${ZSH_CONFIG_FILE:-}
  local stamp=$dir/.zshrc-stamp
  local zshenv=${ZDOTDIR:-$HOME}/.zshenv
  local force=${1-}

  [[ -r $src ]] || return 0

  # 快速路径:配置没更新、目录和 stamp 都在,就不再扫描整个 .zshrc
  local need_regen=1
  if [[ -z $force && -d $dir && -f $stamp && -f $dir/.names ]] && { [[ -z $src ]] || [[ ! $src -nt $stamp ]]; }; then
    need_regen=0
  fi

  if (( need_regen )); then
    # 只导出本文件里 `function name ...` 定义过的函数,不碰 zsh/插件的函数。
    # 用 zsh 自己读文件/切词,避免每次启动都 fork sed/awk。
    typeset -ga ZSH_EXPORTED_FUNCS
    ZSH_EXPORTED_FUNCS=()
    local -a lines
    lines=("${(@f)$(<"$src")}")
    local line name
    for line in $lines; do
      line=${line#"${line%%[![:space:]]*}"}
      [[ $line == function[[:space:]]* ]] || continue
      line=${line#function}
      line=${line#"${line%%[![:space:]]*}"}
      name=${line%%[[:space:]]*}
      name=${name%()}
      [[ -n $name ]] && ZSH_EXPORTED_FUNCS+=($name)
    done
    ZSH_EXPORTED_FUNCS=(${(u)ZSH_EXPORTED_FUNCS})

    local -a present
    local f
    for f in $ZSH_EXPORTED_FUNCS; do
      [[ $f == init_export_functions || $f == zshinit ]] && continue
      (( $+functions[$f] )) && present+=($f)
    done
    ZSH_EXPORTED_FUNCS=($present)
    (( ${#ZSH_EXPORTED_FUNCS} )) || return 0

    local sig=${(j:,:)${(o)ZSH_EXPORTED_FUNCS}}
    command mkdir -p "$dir" 2>/dev/null || return 1
    local old=
    [[ -r $stamp ]] && old=$(<"$stamp")

    # 函数集合变了、配置更新过、或第一次,才重新生成
    if [[ $old != $sig ]] || { [[ -n $src ]] && [[ $src -nt $stamp ]]; }; then
      local existing
      for f in $ZSH_EXPORTED_FUNCS; do
        (( $+functions[$f] )) || continue
        print -r -- "${functions[$f]}" > "$dir/$f" 2>/dev/null || :
      done
      # 清掉已经改名的旧函数文件(只删这个专用目录里的普通文件)
      for existing in "$dir"/*(N.); do
        f=${existing:t}
        (( ${ZSH_EXPORTED_FUNCS[(Ie)$f]} )) || command rm -f "$existing" 2>/dev/null
      done
      print -rl -- $ZSH_EXPORTED_FUNCS > "$dir/.names" 2>/dev/null
      print -r -- "$sig" > "$stamp" 2>/dev/null
    fi
  fi

  if [[ -r $zshenv ]] && [[ "$(<"$zshenv")" == *'zsh exported functions (managed by .zshrc)'* ]]; then
    return 0
  fi
  if [[ -f $zshenv && ! -w $zshenv ]]; then
    print -u2 -- "无法写入 $zshenv,子进程函数未启用"
    return 1
  fi

  [[ -d ${ZDOTDIR:-$HOME} ]] || return 1
  if [[ -f $zshenv ]]; then
    command cp "$zshenv" "$zshenv.bak.$(date +%Y%m%d%H%M%S)" 2>/dev/null
    print -r -- '' >> "$zshenv" 2>/dev/null
  fi
  command cat >> "$zshenv" 2>/dev/null <<'ZSHENV_EOF'
# >>> zsh exported functions (managed by .zshrc) >>>
if [[ ! -o interactive ]] && [[ -s ${XDG_DATA_HOME:-$HOME/.local/share}/zsh/functions/.names ]]; then
  typeset -U fpath
  fpath=("${XDG_DATA_HOME:-$HOME/.local/share}/zsh/functions" $fpath)
  autoload -Uz ${(f)"$(<${XDG_DATA_HOME:-$HOME/.local/share}/zsh/functions/.names)"}
fi
# <<< zsh exported functions <<<
ZSHENV_EOF
}

function zsh-export-functions {
  # 装了新工具后想立刻补导出函数,跑这个(不用等 .zshrc 改时间)
  init_export_functions force
}

function zshinit {
  init_prefixes
  init_vars
  init_zinit
  init_completion
  init_aliases
  init_platform
  init_keybindings
  init_postfixes
  init_omz_plugins
  (( ${ZSH_EXPORT_FUNCTIONS:-1} )) && init_export_functions
}

# ======RUN======
zshinit
