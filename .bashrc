# ==============================================================================
# ADDED FROM ZSHRC (bash-compatible versions)
# ==============================================================================

# --- Aliases -------------------------------------------------------------------

alias docker-compose="docker compose"
alias c='clear'
alias mark='pwd > ~/.lastdir'
alias jump='cd $(cat ~/.lastdir 2>/dev/null || echo ~)'

alias lm='command ls --color=auto -lhtA'
alias lss='command ls --color=auto -lhSA'
alias ld='command ls --color=auto -d .[!.]*/ */ 2>/dev/null'
alias lh='command ls --color=auto -d .[!.]*'
alias lsf='command ls --color=always -lhA | grep -v "^d"'
alias l@='command ls --color=always -lA | grep "^l"'
alias lx='find . -maxdepth 1 -type f -executable -exec ls --color=auto -lh {} +'
alias lt='du -sh .'

alias dus='command ls -lSh'
alias dud='du -sh .'
command -v colordiff >/dev/null 2>&1 && alias diff='colordiff'

alias ff='find . -type f -name'
alias fdir='find . -type d -name'
alias tf='tail -f'
alias count='find . -maxdepth 1 -type f | wc -l'

alias gl='git log --oneline --decorate --graph'
alias gla='git log --oneline --decorate --graph --all'

alias dsa='docker stop -t 0 $(docker ps -q)'
alias dps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
alias dlogs='docker logs -f'

alias myip='curl -s myip.dnsomatic.com'
alias localip='ip -4 addr show | grep -oP "(?<=inet\s)\d+(\.\d+){3}" | grep -v 127.0.0.1'
alias ports='ss -tulanp'
alias lsof-port='lsof -i'
alias ping='ping -c 5'

alias path='echo -e ${PATH//:/\\n}'
alias now='date +"%Y-%m-%d %T %Z (UTC%:z)"'
alias nowunix='date +%s'
alias serve='python3 -m http.server 8000'
alias cwd='pwd | tr -d "\n" | xclip -selection clipboard && echo "PWD copied: $(pwd)"'
alias clast='fc -ln -1 | tr -d "\n" | xclip -selection clipboard && echo "Last command copied."'

alias cport='check_port'
alias skill='smart_kill'
alias kill_process='smart_kill'
alias tree="command tree -C -I 'node_modules|dist|.git|.next|.gitignore|.DS_Store|.env|.env.local|.cache|.vscode|.idea|coverage|build|out|tmp|.turbo|.eslintcache'"

# --- Functions -----------------------------------------------------------------

# lfcd: cd into the directory lf was in when you quit it
lfcd() {
  cd "$(command lf -print-last-dir "$@")"
}

# gitaddr <https-or-ssh-url>   set origin remote (adds it if missing), ensuring an ssh-agent is running
gitaddr() {
  local url="$1" new

  if [[ -z "$url" || "$url" == -h || "$url" == --help ]]; then
    _usage "gitaddr" "Set the origin remote (adds it if missing) and make sure an ssh-agent is running." \
      "gitaddr <https-or-ssh-url>" \
      "gitaddr https://github.com/user/repo.git" \
      "gitaddr git@github.com:user/repo.git"
    return 1
  fi

  if [[ "$url" == http://* || "$url" == https://* ]]; then
    new=$(sed -E 's#^https?://([^@/]+@)?([^/]+)/(.+)$#git@\2:\3#' <<< "$url")
  elif [[ "$url" == git@* ]]; then
    new="$url"
  else
    echo "gitaddr: unrecognized URL format: $url" >&2
    return 1
  fi

  # ssh-add -l exits with 2 when it cannot reach an agent
  ssh-add -l >/dev/null 2>&1
  if [[ $? -eq 2 ]]; then
    eval "$(ssh-agent -s)" >/dev/null
  fi

  if git remote get-url origin >/dev/null 2>&1; then
    git remote set-url origin "$new"
  else
    git remote add origin "$new"
  fi && echo "origin -> $new"
}

# pretty: auto-format JSON / XML / CSV / text from stdin
pretty() {
  local tmp first
  tmp=$(mktemp) || return 1
  cat > "$tmp"
  [ -s "$tmp" ] || { rm -f "$tmp"; return 0; }
  first=$(tr -d ' \t\r\n' < "$tmp" | head -c1)

  if [ "$first" = "{" ] || [ "$first" = "[" ]; then
    if command -v jq >/dev/null 2>&1 && jq -e . < "$tmp" >/dev/null 2>&1; then
      jq . < "$tmp"; rm -f "$tmp"; return
    elif command -v python3 >/dev/null 2>&1 && python3 -m json.tool < "$tmp" 2>/dev/null; then
      rm -f "$tmp"; return
    fi
  fi
  if [ "$first" = "<" ]; then
    if command -v xmllint >/dev/null 2>&1 && xmllint --format "$tmp" 2>/dev/null; then
      rm -f "$tmp"; return
    fi
  fi
  if command -v column >/dev/null 2>&1; then
    for d in $'\t' ',' '|' ';'; do
      if awk -v d="$d" 'NR<=5{n=gsub(d,d); if(NR==1)c=n; else if(n!=c)bad=1} END{exit !(c>0&&NR>=2&&!bad)}' "$tmp"; then
        column -s "$d" -t < "$tmp"; rm -f "$tmp"; return
      fi
    done
  fi
  cat "$tmp"; rm -f "$tmp"
}

# npmnc: npm install with a /tmp cache
npmnc() { npm install "$@" --cache /tmp/npm-cache; }

# toolv: versions of common tools
toolv() {
  local entry name cmd
  local tools=(
    "python|python3 --version" "php|php --version" "rust|rustc --version"
    "cargo|cargo --version" "java|java -version" "ruby|ruby --version"
    "c++|g++ --version" "gcc|gcc --version" "node|node --version" "go|go version"
  )
  for entry in "${tools[@]}"; do
    name="${entry%%|*}"; cmd="${entry#*|}"
    if command -v "${cmd%% *}" >/dev/null 2>&1; then
      printf "%-8s %s\n" "$name" "$($cmd 2>&1 | head -n1)"
    else
      printf "%-8s %s\n" "$name" "not installed"
    fi
  done
}

# nowcountry: time in another place
nowcountry() {
  declare -A zones=(
    [usa]=America/New_York [us]=America/New_York ["new york"]=America/New_York
    [california]=America/Los_Angeles ["los angeles"]=America/Los_Angeles
    [canada]=America/Toronto [brazil]=America/Sao_Paulo [mexico]=America/Mexico_City
    [uk]=Europe/London [england]=Europe/London [ireland]=Europe/Dublin
    [france]=Europe/Paris [germany]=Europe/Berlin [spain]=Europe/Madrid
    [italy]=Europe/Rome [sweden]=Europe/Stockholm [netherlands]=Europe/Amsterdam
    [turkey]=Europe/Istanbul [russia]=Europe/Moscow [ukraine]=Europe/Kyiv
    [egypt]=Africa/Cairo [nigeria]=Africa/Lagos ["south africa"]=Africa/Johannesburg
    [uae]=Asia/Dubai [dubai]=Asia/Dubai [iran]=Asia/Tehran
    [india]=Asia/Kolkata [pakistan]=Asia/Karachi [china]=Asia/Shanghai
    [japan]=Asia/Tokyo [korea]=Asia/Seoul [singapore]=Asia/Singapore
    [australia]=Australia/Sydney ["new zealand"]=Pacific/Auckland
  )
  if [ $# -eq 0 ]; then
    for k in "new york" uk germany iran india china japan australia; do
      printf '%-16s %s\n' "$k" "$(TZ="${zones[$k]}" date +"%Y-%m-%d %H:%M:%S %Z")"
    done
    return
  fi
  local query="${*,,}" zone="${zones[$query]:-$*}"
  if [ -e "/usr/share/zoneinfo/$zone" ]; then
    printf '%-16s %s\n' "$*" "$(TZ="$zone" date +"%Y-%m-%d %H:%M:%S %Z")"
  else
    echo "nowcountry: unknown place '$*'" >&2; return 1
  fi
}

# explain_port <port>: listening process, parent, container and systemd unit
explain_port() {
  local port="$1"
  if [[ -z "$port" || "$port" == -h || "$port" == --help ]]; then
    echo "Usage: explain_port <port 1-65535>"; return 2
  fi
  local sockets pid
  sockets=$(ss -H -lntup "sport = :$port" 2>/dev/null)
  if [ -z "$sockets" ]; then
    echo "Nothing is listening on port $port."; return 1
  fi
  echo "== LISTENERS on $port =="
  echo "$sockets"
  for pid in $(grep -oE 'pid=[0-9]+' <<< "$sockets" | cut -d= -f2 | sort -nu); do
    echo; echo "== PROCESS $pid =="
    ps -o user=,comm=,args= -p "$pid"
    echo "parent: $(ps -o ppid= -p "$pid" | xargs -I{} ps -o args= -p {})"
    local cg unit
    cg=$(cat "/proc/$pid/cgroup" 2>/dev/null)
    unit=$(grep -oE '[^/]+\.(service|scope)' <<< "$cg" | grep -v '^init\.scope$' | tail -n1)
    [ -n "$unit" ] && echo "unit: $unit ($(systemctl is-active "$unit" 2>/dev/null))"
    local cid
    cid=$(sed -nE 's#.*(/docker/|docker-|libpod-)([0-9a-f]{12,64}).*#\2#p' <<< "$cg" | head -n1)
    [ -n "$cid" ] && echo "container: $(docker inspect --format '{{.Name}} ({{.Config.Image}}, {{.State.Status}})' "$cid" 2>/dev/null)"
  done
}

# profx [-t seconds] <command...>: profile via perf / built-in profilers (simple)
profx() {
  local tlimit=""
  if [ "$1" = "-t" ]; then tlimit="$2"; shift 2; fi
  [ $# -eq 0 ] && { echo "Usage: profx [-t seconds] <command...>"; return 1; }
  local out="report_$(date +%Y%m%d_%H%M%S).txt"
  echo ">>> Profiling: $*  (Ctrl+C or -t to stop)"
  if [ -n "$tlimit" ]; then
    timeout "$tlimit" perf record -g -o "${out%.txt}.data" -- "$@"
  else
    perf record -g -o "${out%.txt}.data" -- "$@"
  fi
  perf report -i "${out%.txt}.data" --stdio 2>/dev/null | head -n 60 | tee "$out"
  echo "Report saved to $out"
}

# altare_proxy: SOCKS5 proxy via ssh
altare_proxy() {
  echo "Starting SOCKS5 proxy on 127.0.0.1:1080 via nl-ams03.altare.global..."
  echo "Press Ctrl+C to stop."
  ssh -i ~/.ssh/id_ed25519 -p 25459 -D 1080 -N root@nl-ams03.altare.global
  echo "Proxy stopped."
}

# --- opm helpers ---------------------------------------------------------------
_OPM_IMG=openresty/openresty:bookworm-fat

opm-build()  { docker run --rm -v "$PWD":/work -w /work -v ~/.opmrc:/root/.opmrc "$_OPM_IMG" opm build "$@"; }
opm-upload() { docker run --rm -it -v "$PWD":/work -w /work -v ~/.opmrc:/root/.opmrc "$_OPM_IMG" opm upload "$@"; }
opm-get() {
  docker run --rm "$_OPM_IMG" sh -c '
    for p in $(opm search "$1" | grep -o "^[^ ]*/[^ ]*" | grep "^$1/"); do opm get "$p"; done' sh "${1:-fadedreams}"
}
opm-get-uploads() {
  local who="${1:-fadedreams}"
  curl -fsSL https://opm.openresty.org/uploads | sed 's/<[^>]*>/\n/g' \
    | grep -v '^[[:space:]]*$' | grep -i -A4 "$who/" | head -40
}

# --- nvm (lazy loaded) ---------------------------------------------------------
export NVM_DIR="$HOME/.config/nvm"
nvm() {
  unset -f nvm
  [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
  [ -s "$NVM_DIR/bash_completion" ] && . "$NVM_DIR/bash_completion"
  nvm "$@"
}
