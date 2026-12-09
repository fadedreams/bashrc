# --- General ------------------------------------------------------------------

alias v="nvim"
alias vi=vim
alias py="python3"
alias docker-compose="docker compose"
alias reload='exec zsh'          # clean restart instead of re-sourcing
alias c='clear'

# --- Safety (ask before overwriting / deleting) -------------------------------

alias rm='rm -I'
alias cp='cp -i'
alias mv='mv -i'
alias mkdir='mkdir -pv'

# mkcd <dir>   create a directory (and parents) and cd into it
mkcd() {
  if (( $# == 0 )) || [[ "$1" == -h || "$1" == --help ]]; then
    _usage "mkcd" "Create a directory (with parents) and cd into it." \
      "mkcd <dir>" \
      "mkcd projects/new-app  # create and enter" \
      "mkcd ~/tmp/scratch     # ~ and absolute paths work"
    return 1
  fi
  mkdir -p -- "$1" && cd -- "$1"
}

# --- Navigation ---------------------------------------------------------------

alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'

alias mark='pwd > ~/.lastdir'
alias jump='cd $(cat ~/.lastdir 2>/dev/null || echo ~)'

# --- Listing files (the "ls family") ------------------------------------------

alias ls='command ls --color=auto'
alias l='command ls -CF --color=auto'

# ll: detailed list with octal permissions and risky-permission highlighting.
#   ll              # current directory
#   ll somefile     # one file or directory
# Safer long listing with permission-risk hints.
ll() {
    local show_dir_itself=0 limit=0 sort_flag="" by_size=0 reverse=0 want_help=0 spec dir_totals=1

    # Bare "ll" shows the usage examples.
    (( $# )) || want_help=1

    # Options may come in any order, before the paths.
    while (( $# )); do
        if [[ "$1" == "-h" || "$1" == "--help" ]]; then
            want_help=1
        elif [[ "$1" == "-D" ]]; then
            dir_totals=2
        elif [[ "$1" == "-n" ]]; then
            dir_totals=0
        elif [[ "$1" == "-d" ]]; then
            show_dir_itself=1
            dir_totals=2
        elif [[ "$1" =~ ^([0-9]+[ms]?r?|[ms]r?|r)$ ]]; then
            spec="$1"
            if [[ "$spec" == *r ]]; then
                reverse=1
                spec="${spec%r}"
            fi
            case "$spec" in
                *m) sort_flag="-t" ;;
                *s) by_size=1 ;;
            esac
            limit="${spec%[ms]}"
            limit="${limit:-0}"
        elif [[ "$1" == "--" ]]; then
            shift
            break
        else
            break
        fi
        shift
    done

    if (( want_help )); then
        _usage "ll" "Long listing with octal permissions and risky-permission highlighting." \
          "ll [-d] [-D] [-n] [N][m|s][r] [path...]" \
          "ll .              # list the current directory" \
          "ll m / ll s       # everything, newest / largest first" \
          "ll r              # everything, reverse name order" \
          "ll mr / ll sr     # everything, oldest / smallest first" \
          "ll 10             # first 10 by name" \
          "ll 10m            # 10 newest" \
          "ll 10s            # 10 largest" \
          "ll 5s /var/log    # 5 largest in /var/log" \
          "ll -D .           # include folder sizes even in ~ or /" \
          "ll -n .           # skip folder sizes (faster)" \
          "ll -d ~/.ssh      # the directory itself and its total size" \
          "ll .env app.py    # specific files" \
          "ll ./s            # a file or directory actually named s, m, r, 10..."
        printf '\nFolder sizes include everything inside; skipped in ~ and / unless -D.\n'
        printf 'If a big folder is slow, press Ctrl-C and use -n.\n'
        printf 'Risky permissions are highlighted in red (color terminals only).\n'
        return 0
    fi

    local use_color=1
    if [[ ! -t 1 || -n "$NO_COLOR" ]]; then
        use_color=0
    fi

    if (( use_color )); then
        printf "\033[1;36m%-4s %-3s %-3s %-3s %-4s  %-10s %-10s %7s  %-12s %s\033[0m\n" \
            TYPE USR GRP OTH MODE OWNER GROUP SIZE DATE NAME
        printf "\033[2m%-4s %-3s %-3s %-3s %-4s\033[0m\n" "|" rwx rwx rwx oct
    else
        printf "%-4s %-3s %-3s %-3s %-4s  %-10s %-10s %7s  %-12s %s\n" \
            TYPE USR GRP OTH MODE OWNER GROUP SIZE DATE NAME
        printf "%-4s %-3s %-3s %-3s %-4s\n" "|" rwx rwx rwx oct
    fi

    (( $# )) || set -- .

    # Split into "list as entries" and "list contents", so that files
    # given together are sorted and limited as one group.
    local p
    local files=() dirs=() ls_opts=(-l)
    for p in "$@"; do
        if [[ -d "$p" && "$show_dir_itself" -eq 0 ]]; then
            dirs+=("$p")
        else
            files+=("$p")
        fi
    done

    [[ -n "$sort_flag" ]] && ls_opts+=("$sort_flag")
    # Size order is done after directory totals are known, not by ls.
    (( reverse && ! by_size )) && ls_opts+=(-r)

    # Each group is: marker, directory totals from du, then the ls lines.
    {
        if (( ${#files[@]} )); then
            printf '@group\n'
            for p in "${files[@]}"; do
                if [[ -d "$p" && ! -L "$p" ]] &&
                   (( dir_totals )) &&
                   [[ $dir_totals == 2 || ! ( "$p" -ef "$HOME" || "$p" -ef / ) ]]; then
                    command du -sk -- "$p" 2>/dev/null | command sed 's/^/@du /'
                fi
            done
            command ls -d "${ls_opts[@]}" -- "${files[@]}"
        fi
        if (( ${#dirs[@]} )); then
            for p in "${dirs[@]}"; do
                printf '@group\n'
                if (( dir_totals == 1 )) && [[ "$p" -ef "$HOME" || "$p" -ef / ]]; then
                    printf 'Folder sizes skipped for %s (slow). Use -D to include them.\n' "$p" >&2
                elif (( dir_totals )); then (
                    builtin cd -- "$p" >/dev/null 2>&1 &&
                    command find . -mindepth 1 -maxdepth 1 -type d -exec du -sk {} + 2>/dev/null |
                        command sed 's/^/@du /'
                ); fi
                command ls -A "${ls_opts[@]}" -- "$p"
            done
        fi
    } | awk -v color="$use_color" -v limit="$limit" -v by_size="$by_size" -v reverse="$reverse" '
    # ---------- helpers ----------
    function c(code, s) {
        return color ? "\033[" code "m" s "\033[0m" : s
    }

    function oct(t) {
        return (substr(t,1,1)=="r"?4:0) + \
               (substr(t,2,1)=="w"?2:0) + \
               (substr(t,3,1)~/[xst]/?1:0)
    }

    # Returns number with unit; sets global sz_unit for coloring.
    function human(b, u,i,r) {
        split("B KB MB GB TB PB",u," ")
        i=1
        b+=0
        while (b>=1024 && i<6) {
            b/=1024
            i++
        }
        sz_unit=i
        if (i==1) return b "B"
        r=(b<10)?sprintf("%.1f",b):sprintf("%.0f",b)
        sub(/\.0$/,"",r)
        return r u[i]
    }

    function secret(n) {
        if (n ~ /^\.env/) return 1
        if (n ~ /\.env$/) return 1
        if (n ~ /\.(pem|key|p12|pfx|jks|keystore|ppk|gpg|asc|kdbx|tfvars|tfstate)$/) return 1
        if (n ~ /^id_(rsa|dsa|ecdsa|ed25519)$/) return 1
        if (n ~ /^\.(npmrc|pypirc|netrc|pgpass|my\.cnf|git-credentials|htpasswd|dockercfg|boto|s3cfg|vault_pass)$/) return 1
        if (n ~ /^(credentials|secrets?|token|kubeconfig|wp-config\.php|service-account.*)(\..*)?$/) return 1
        return 0
    }

    # Color a 3-char permission triplet. r=yellow, w=red, x=green, -=dim,
    # s/S/t/T=magenta. For "other", w and x get loud (bold red).
    function permc(t, is_oth,   out,i,ch) {
        out=""
        for (i=1; i<=3; i++) {
            ch=substr(t,i,1)
            if      (ch=="r")            out = out c("33", ch)
            else if (ch=="w")            out = out c(is_oth ? "1;31" : "31", ch)
            else if (ch=="x")            out = out c(is_oth ? "1;31" : "32", ch)
            else if (ch ~ /[sStT]/)      out = out c("1;35", ch)
            else                         out = out c("90", ch)
        }
        return out
    }

    function typec(s,   ty) {
        ty=substr(s,1,1)
        if (ty=="d") return c("1;34", s)
        if (ty=="l") return c("36", s)
        if (ty=="-") return c("90", s)
        if (ty=="b" || ty=="c") return c("1;33", s)
        return c("35", s)   # pipes, sockets, etc.
    }

    function sizec(s, unit, is_dev) {
        if (is_dev)        return c("35", s)
        if (unit<=2)       return c("32", s)     # B, KB
        if (unit==3)       return c("33", s)     # MB
        return c("1;31", s)                      # GB+
    }

    # Print one group, sorted by size if asked, up to the limit.
    function flush(   i,j,k,l) {
        if (by_size) {
            for (i=2; i<=n; i++) {
                k=key[i]; l=row[i]
                for (j=i-1; j>=1 && (reverse ? key[j]>k : key[j]<k); j--) {
                    key[j+1]=key[j]; row[j+1]=row[j]
                }
                key[j+1]=k; row[j+1]=l
            }
        }
        for (i=1; i<=n; i++) {
            if (limit+0 > 0 && i > limit+0) break
            print row[i]
            shown++
        }
        total += n
        n=0
        split("", du)
    }

    # ---------- main ----------
    $0 == "@group" { flush(); next }

    /^@du / {
        line=substr($0,5)
        tab=index(line,"\t")
        dname=substr(line,tab+1)
        sub(/^\.\//, "", dname)
        du[dname] = substr(line,1,tab-1) * 1024
        next
    }

    $1 == "total" { next }

    {
        p=$1
        ty=substr(p,1,1)

        is_device=($5 ~ /,$/)
        offset=is_device ? 1 : 0

        # Take the name as the rest of the line, keeping repeated spaces.
        name=$0
        for (i=1; i<=8+offset; i++) sub(/^[ \t]*[^ \t]+/, "", name)
        sub(/^ /, "", name)

        bytes = is_device ? 0 : $5+0
        if (ty=="d" && (name in du)) bytes=du[name]
        if (is_device) { sz=$5 $6; sz_unit=0 } else { sz=human(bytes) }

        # No total for this folder: show "-" and keep it last in size order.
        if (ty=="d" && !(name in du)) {
            sz="-"; sz_unit=1
            bytes = reverse ? 1e18 : -1
        }

        usr=substr(p,2,3)
        grp=substr(p,5,3)
        oth=substr(p,8,3)

        mode=oct(usr) oct(grp) oct(oth)

        special=(substr(p,4,1)~/[sS]/?4:0) + \
                (substr(p,7,1)~/[sS]/?2:0) + \
                (substr(p,10,1)~/[tT]/?1:0)

        if (special) mode=special mode

        risky=0

        # World-writable file, or world-writable dir without sticky bit.
        if (ty!="l" && substr(p,9,1)=="w" && !(ty=="d" && substr(p,10,1)~/[tT]/)) risky=1

        # setuid/setgid
        if (substr(p,4,1)~/[sS]/ || substr(p,7,1)~/[sS]/) risky=1

        # Match on the file name only: drop any link target and directory part.
        lname=tolower(name)
        if (ty=="l") sub(/ -> .*/, "", lname)
        sub(/\/+$/, "", lname)
        sub(/.*\//, "", lname)

        # Secret-looking file readable by group or others.
        # (Symlink permissions are always rwx, so skip links.)
        if (ty!="l" && secret(lname) && (substr(p,5,1)=="r" || substr(p,8,1)=="r")) risky=1

        # Private SSH keys should normally be 600 (or read-only 400).
        if (ty=="-" && lname ~ /^id_(rsa|dsa|ecdsa|ed25519)$/ && mode != "600" && mode != "400") risky=1

        # Is it executable by anyone?
        is_exec = (ty=="-" && (substr(p,4,1)~/[xs]/ || substr(p,7,1)~/[xs]/ || substr(p,10,1)~/[xt]/))

        # ----- format fields (pad first, then color) -----
        mode_fmt = sprintf("%-4s", mode)
        owner_fmt = sprintf("%-10s", $3)
        group_fmt = sprintf("%-10s", $4)
        size_fmt  = sprintf("%7s", sz)
        date_fmt  = sprintf("%-12s", sprintf("%s %2s %5s",$(6+offset),$(7+offset),$(8+offset)))

        if (risky) {
            mode_fmt = c("1;31", mode_fmt)
            name_fmt = c("1;31", name)
        } else {
            mode_fmt = c("2", mode_fmt)
            if      (ty=="d")  name_fmt = c("1;34", name)
            else if (ty=="l")  name_fmt = c("36", name)
            else if (is_exec)  name_fmt = c("1;32", name)
            else if (secret(lname)) name_fmt = c("33", name)
            else               name_fmt = name
        }

        owner_fmt = c(($3=="root") ? "1;31" : "33", owner_fmt)
        group_fmt = c("33", group_fmt)
        size_fmt  = sizec(size_fmt, sz_unit, is_device)
        date_fmt  = c("34", date_fmt)

        key[++n]=bytes
        row[n]=sprintf("%s %s %s %s %s  %s %s %s  %s %s", \
            typec(sprintf("%-4s", ty)) , permc(usr,0), permc(grp,0), permc(oth,1), mode_fmt, \
            owner_fmt, group_fmt, size_fmt, date_fmt, name_fmt)
    }

    END {
        flush()
        footer=sprintf("Showing %d of %d item%s", shown, total, total==1 ? "" : "s")
        print c("2", footer)
    }'
}

# lsp: the old fancy "ls" (size-sorted, dirs first, risky perms in red).
# A function (not an alias) so it can take arguments: lsp somedir
# Tip: pass a single directory. Several args make ls print "dir:" headings.
function lsp() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "lsp" "Like ll, but sorted by size (largest first), directories listed first." \
          "lsp [dir]" \
          "lsp               # current directory" \
          "lsp /var/log      # one directory"
        return 0
    fi
    printf "\033[1;36m%-4s %-3s %-3s %-3s %-4s  %-10s %-10s %-7s %-12s %s\033[0m\n" TYPE USR GRP OTH MODE OWNER GROUP SIZE DATE NAME
    printf "\033[2m%-4s %-3s %-3s %-3s %-4s\033[0m\n" "|" rwx rwx rwx oct
    command ls -lAhS "$@" | awk 'function o(t){return (substr(t,1,1)=="r"?4:0)+(substr(t,2,1)=="w"?2:0)+(substr(t,3,1)~/[xst]/?1:0)} function s(n){return (n ~ /^\.env/ || n ~ /\.env$/ || n ~ /\.(pem|key|p12|pfx|jks|keystore|ppk|gpg|asc|kdbx|tfvars|tfstate)$/ || n ~ /^id_(rsa|dsa|ecdsa|ed25519)$/ || n ~ /^\.(npmrc|pypirc|netrc|pgpass|my\.cnf|git-credentials|htpasswd|dockercfg|boto|s3cfg|vault_pass)$/ || n ~ /^(credentials|secrets?|token|kubeconfig|wp-config\.php|service-account.*)(\..*)?$/)} NR>1 {p=$1; ty=substr(p,1,1); name=$9; for(i=10;i<=NF;i++) name=name " " $i; oth=substr(p,8,3); x=substr(oth,3,1); mode=o(substr(p,2,3)) o(substr(p,5,3)) o(oth); sp=(substr(p,4,1)~/[sS]/?4:0)+(substr(p,7,1)~/[sS]/?2:0)+(substr(p,10,1)~/[tT]/?1:0); if (sp) mode=sp mode; d=0; if (ty!="l") { if (substr(p,9,1)=="w" && !(ty=="d" && substr(p,10,1)~/[tT]/)) d=1; if (substr(p,4,1)~/[sS]/ || substr(p,7,1)~/[sS]/) d=1; if (s(tolower(name)) && substr(p,8,1)=="r") d=1 } mp=sprintf("%-4s",mode); if (d) { mp="\033[1;31m" mp "\033[0m"; name="\033[1;31m" name "\033[0m" } if (x=="x" || x=="t") oth=substr(oth,1,2) "\033[1;31m" x "\033[0m"; line=sprintf("%-4s %s %s %s %s  %-10s %-10s %-7s %-12s %s", ty, substr(p,2,3), substr(p,5,3), oth, mp, $3, $4, $5, sprintf("%s %2s %5s",$6,$7,$8), name); if (ty=="d") dd[++nd]=line; else f[++nf]=line} END {for(i=1;i<=nd;i++) print dd[i]; for(i=1;i<=nf;i++) print f[i]}'
}

# lb: like lsp, without the octal mode column
#   lb              # current directory
#   lb /etc         # another directory
function lb() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "lb" "Like lsp, without the octal mode column. Sorted by size, dirs first." \
          "lb [dir]" \
          "lb          # current directory" \
          "lb /etc     # another directory"
        return 0
    fi
    printf "\033[1;36m%-4s %-3s %-3s %-3s  %-10s %-10s %-7s %-12s %s\033[0m\n" TYPE USR GRP OTH OWNER GROUP SIZE DATE NAME
    printf "\033[2m%-4s %-3s %-3s %-3s\033[0m\n" "|" rwx rwx rwx
    command ls -lAhS "$@" | awk 'NR>1 {p=$1; name=$9; for(i=10;i<=NF;i++) name=name " " $i; line=sprintf("%-4s %s %s %s  %-10s %-10s %-7s %-12s %s", substr(p,1,1), substr(p,2,3), substr(p,5,3), substr(p,8,3), $3, $4, $5, sprintf("%s %2s %5s",$6,$7,$8), name); if (substr(p,1,1)=="d") d[++nd]=line; else f[++nf]=line} END {for(i=1;i<=nd;i++) print d[i]; for(i=1;i<=nf;i++) print f[i]}'
}

#list by modification time
alias lm='command ls --color=auto -lhtA'
#list by size
alias lss='command ls --color=auto -lhSA'
#list directories
alias ld='command ls --color=auto -d .[!.]*/ */ 2>/dev/null'
#list hidden
alias lh='command ls --color=auto -d .[!.]*'
#list files only (renamed from lf: it shadowed the lf file manager)
alias lsf='command ls --color=always -lhA | grep -v "^d"'
#list symlinks
alias l@='command ls --color=always -lA | grep "^l"'
#list executables
alias lx='find . -maxdepth 1 -type f -executable -exec ls --color=auto -lh {} +'
#list total
alias lt='du -sh .'

# --- Disk usage ---------------------------------------------------------------

alias df='df -h'
alias dus='command ls -lSh'
alias dud='du -sh .'

# --- Search / colors ----------------------------------------------------------

alias grep='grep --color=auto'
(( $+commands[colordiff] )) && alias diff='colordiff'
alias tree="command tree -C -I 'node_modules|dist|.git|.next|.gitignore|.DS_Store|.env|.env.local|.cache|.vscode|.idea|coverage|build|out|tmp|.turbo|.eslintcache'"

# --- Files --------------------------------------------------------------------

alias ff='find . -type f -name'
alias fdir='find . -type d -name'
alias tf='tail -f'
alias count='find . -maxdepth 1 -type f | wc -l'

# --- Git ----------------------------------------------------------------------

alias gd='git diff'
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline --decorate --graph'
alias gla='git log --oneline --decorate --graph --all'

# --- Docker -------------------------------------------------------------------

alias dsa='docker stop -t 0 $(docker ps -q)'
alias dps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
alias dlogs='docker logs -f'

# docker_login [username]   log in to Docker Hub
docker_login() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "docker_login" "Log in to Docker Hub. Defaults to fadedreams7." \
      "docker_login [username]" \
      "docker_login           # default user" \
      "docker_login myuser    # another user"
    return 0
  fi
  docker login -u "${1:-fadedreams7}"
}

# docker_me   print the Docker Hub user you are logged in as
docker_me() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "docker_me" "Show the Docker Hub username stored in your credentials." \
      "docker_me" \
      "docker_me"
    return 0
  fi
  local registry="https://index.docker.io/v1/"
  local helper
  helper=$(jq -r '.credsStore // empty' ~/.docker/config.json 2>/dev/null)

  if [ -n "$helper" ]; then
    echo "$registry" | "docker-credential-$helper" get 2>/dev/null | jq -r '.Username // "not logged in"'
  else
    # no credential helper: creds are stored base64-encoded in config.json
    jq -r --arg r "$registry" '.auths[$r].auth // empty' ~/.docker/config.json 2>/dev/null \
      | base64 -d 2>/dev/null | cut -d: -f1
  fi
}

# dka   kill all running containers (no graceful stop)
dka() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "dka" "Force-kill every running container (no graceful stop)." \
      "dka" \
      "dka  # kill everything running"
    return 0
  fi
  local -a c=(${(f)"$(docker ps -q)"})
  (( $#c )) && docker kill $c
}

# dda   remove ALL containers, images and volumes (asks first)
dda() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "dda" "DESTRUCTIVE: remove ALL containers, images and volumes after a y/N prompt." \
      "dda" \
      "dda  # asks for confirmation first"
    return 0
  fi
  read -q "?Remove ALL containers, images and volumes? [y/N] " || { echo; return 1 }
  echo
  local -a c=(${(f)"$(docker ps -aq)"}) i=(${(f)"$(docker images -aq)"})
  (( $#c )) && docker rm -f $c
  (( $#i )) && docker rmi -f $i
  docker system prune -a -f --volumes
}

# --- Network ------------------------------------------------------------------

alias myip='curl -s myip.dnsomatic.com'
alias localip='ip -4 addr show | grep -oP "(?<=inet\s)\d+(\.\d+){3}" | grep -v 127.0.0.1'
alias ports='ss -tulanp'
alias lsof-port='lsof -i'
alias ping='ping -c 5'

# --- Misc ---------------------------------------------------------------------

alias path='echo -e ${PATH//:/\\n}'
alias now='date +"%Y-%m-%d %T %Z (UTC%:z)"'
alias nowunix='date +%s'

# nowcountry <country|city|Region/City>   time in another place
nowcountry() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "nowcountry" "Print the current time in another place. No argument shows a short list." \
      "nowcountry [country|city|Region/City]" \
      "nowcountry japan" \
      "nowcountry \"new york\"" \
      "nowcountry Europe/Paris  # raw IANA zone name" \
      "nowcountry               # short list of common places"
    return 0
  fi
  typeset -A zones=(
    usa America/New_York    us America/New_York    "new york" America/New_York
    california America/Los_Angeles                 "los angeles" America/Los_Angeles
    canada America/Toronto  brazil America/Sao_Paulo   mexico America/Mexico_City
    uk Europe/London        england Europe/London  ireland Europe/Dublin
    france Europe/Paris     germany Europe/Berlin  spain Europe/Madrid
    italy Europe/Rome       sweden Europe/Stockholm    netherlands Europe/Amsterdam
    turkey Europe/Istanbul  russia Europe/Moscow   ukraine Europe/Kyiv
    egypt Africa/Cairo      nigeria Africa/Lagos   "south africa" Africa/Johannesburg
    uae Asia/Dubai          dubai Asia/Dubai       iran Asia/Tehran
    india Asia/Kolkata      pakistan Asia/Karachi  china Asia/Shanghai
    japan Asia/Tokyo        korea Asia/Seoul       singapore Asia/Singapore
    australia Australia/Sydney                     "new zealand" Pacific/Auckland
  )

  _nowcountry_one() {   # label zone
    printf '%-16s %s\n' "$1" "$(TZ="$2" date +"%Y-%m-%d %H:%M:%S %Z (UTC%:z)")"
  }

  if (( $# == 0 )); then
    local k
    for k in utc "new york" uk germany iran india china japan australia; do
      if [[ $k == utc ]]; then _nowcountry_one "UTC" UTC
      else _nowcountry_one "$k" "${zones[$k]}"; fi
    done
    unset -f _nowcountry_one
    return
  fi

  local query="${(L)*}" zone
  zone="${zones[$query]}"
  [[ -z $zone ]] && zone="$*"        # allow raw IANA names like Europe/Paris

  if [[ -e /usr/share/zoneinfo/$zone ]]; then
    _nowcountry_one "$*" "$zone"
  else
    echo "nowcountry: unknown place '$*'. Try a country from the list or a zone like Europe/Paris" >&2
    unset -f _nowcountry_one
    return 1
  fi
  unset -f _nowcountry_one
}


alias serve='python3 -m http.server 8000'
alias cwd='pwd | tr -d "\n" | xclip -selection clipboard && echo "PWD copied: $(pwd)"'
alias clast='fc -ln -1 | tr -d "\n" | xclip -selection clipboard && echo "Last command copied."'


# ==============================================================================
# I/O MONITOR: network & disk helpers for performance testing
#   Pure shell + awk, reads /proc directly (no sysstat needed).
#
#   net_io [iface] [interval=1] [count=0]      live network throughput/errors (count 0 = forever)
#   disk_io [device] [interval=1] [count=0]    live disk IOPS/throughput/await/queue/util
#   net_retrans [interval=1] [count=0]         TCP retransmit rate
#   sys_io_log [file] [iface] [dev] [interval] CSV log to correlate with test results
#   io_top_procs                               which processes are doing the I/O
#   io_snapshot [seconds=5]                    quick combined report
#   Ctrl+C stops any loop.
# ==============================================================================

_default_iface() {
  local i
  i=$(ip route show default 2>/dev/null | awk '{for(k=1;k<=NF;k++) if($k=="dev"){print $(k+1); exit}}')
  [ -z "$i" ] && i=$(awk -F: 'NR>2 {gsub(/ /,"",$1); if($1!="lo"){print $1; exit}}' /proc/net/dev)
  echo "$i"
}

_default_disk() {
  local d
  d=$(lsblk -ndo NAME,TYPE 2>/dev/null | awk '$2=="disk"{print $1; exit}')
  [ -z "$d" ] && d=$(awk '$3 ~ /^(sd[a-z]+|vd[a-z]+|xvd[a-z]+|nvme[0-9]+n[0-9]+)$/ {print $3; exit}' /proc/diskstats)
  echo "$d"
}

# rx_bytes rx_pkts rx_errs rx_drop tx_bytes tx_pkts tx_errs tx_drop
_net_snap()  { awk -v i="$1" '{sub(/:/," ")} $1==i {print $2,$3,$4,$5,$10,$11,$12,$13}' /proc/net/dev; }
# reads sect_read ms_read writes sect_written ms_write io_ticks weighted_ms
_disk_snap() { awk -v d="$1" '$3==d {print $4,$6,$7,$8,$10,$11,$13,$14}' /proc/diskstats; }
# retrans_segs out_segs
_tcp_snap()  { awk '/^Tcp:/ { if(!h){for(i=1;i<=NF;i++)n[$i]=i; h=1} else {print $n["RetransSegs"], $n["OutSegs"]} }' /proc/net/snmp; }

_net_calc() {  # prev cur interval -> rx_Mbps tx_Mbps rx_pps tx_pps errs drops
  awk -v p="$1" -v c="$2" -v t="$3" 'BEGIN{
    split(p,a," "); split(c,b," ");
    printf "%.2f %.2f %.0f %.0f %d %d",
      (b[1]-a[1])*8/1e6/t, (b[5]-a[5])*8/1e6/t,
      (b[2]-a[2])/t, (b[6]-a[6])/t,
      (b[3]-a[3])+(b[7]-a[7]), (b[4]-a[4])+(b[8]-a[8]) }'
}

_disk_calc() {  # prev cur interval -> r/s w/s rMB/s wMB/s await aqu-sz util%
  awk -v p="$1" -v c="$2" -v t="$3" 'BEGIN{
    split(p,a," "); split(c,b," ");
    dr=b[1]-a[1]; dw=b[4]-a[4]; ios=dr+dw;
    await = (ios>0) ? ((b[3]-a[3])+(b[6]-a[6]))/ios : 0;
    util  = (b[7]-a[7])/(t*1000)*100; if(util>100) util=100;
    printf "%.0f %.0f %.2f %.2f %.2f %.2f %.1f",
      dr/t, dw/t, (b[2]-a[2])*512/1048576/t, (b[5]-a[5])*512/1048576/t,
      await, (b[8]-a[8])/(t*1000), util }'
}

# net_io [iface] [interval=1] [count=0]
net_io() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "net_io" "Live RX/TX throughput, packets/s, errors and drops. Count 0 = until Ctrl+C." \
      "net_io [iface] [interval=1] [count=0]" \
      "net_io              # default interface, forever" \
      "net_io eth0 1 10    # eth0, every 1s, 10 samples"
    return 0
  fi
  local iface="${1:-$(_default_iface)}" interval="${2:-1}" count="${3:-0}" i=0 prev cur
  prev=$(_net_snap "$iface")
  [ -z "$prev" ] && { echo "net_io: interface '$iface' not found" >&2; return 1; }
  echo "Interface: $iface  (interval ${interval}s)"
  printf "%-9s %10s %10s %9s %9s %6s %6s\n" TIME RX_Mbps TX_Mbps RX_pps TX_pps ERRS DROPS
  while :; do
    sleep "$interval"
    cur=$(_net_snap "$iface")
    printf "%-9s %10s %10s %9s %9s %6s %6s\n" "$(date +%T)" $(_net_calc "$prev" "$cur" "$interval")
    prev=$cur; i=$((i+1))
    [ "$count" -gt 0 ] && [ "$i" -ge "$count" ] && break
  done
}

# disk_io [device] [interval=1] [count=0]
disk_io() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "disk_io" "Live IOPS, MB/s, await, queue size and utilisation. Count 0 = until Ctrl+C." \
      "disk_io [device] [interval=1] [count=0]" \
      "disk_io             # default disk, forever" \
      "disk_io sda 2 5     # sda, every 2s, 5 samples"
    return 0
  fi
  local dev="${1:-$(_default_disk)}" interval="${2:-1}" count="${3:-0}" i=0 prev cur
  dev="${dev#/dev/}"
  prev=$(_disk_snap "$dev")
  [ -z "$prev" ] && { echo "disk_io: device '$dev' not found in /proc/diskstats" >&2; return 1; }
  echo "Device: $dev  (interval ${interval}s)"
  printf "%-9s %8s %8s %9s %9s %9s %8s %6s\n" TIME r/s w/s rMB/s wMB/s await_ms aqu-sz util%
  while :; do
    sleep "$interval"
    cur=$(_disk_snap "$dev")
    printf "%-9s %8s %8s %9s %9s %9s %8s %6s\n" "$(date +%T)" $(_disk_calc "$prev" "$cur" "$interval")
    prev=$cur; i=$((i+1))
    [ "$count" -gt 0 ] && [ "$i" -ge "$count" ] && break
  done
}

# net_retrans [interval=1] [count=0]
net_retrans() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "net_retrans" "Live TCP retransmit rate and percentage of segments retransmitted." \
      "net_retrans [interval=1] [count=0]" \
      "net_retrans        # every 1s, forever" \
      "net_retrans 2 10   # every 2s, 10 samples"
    return 0
  fi
  local interval="${1:-1}" count="${2:-0}" i=0 prev cur
  prev=$(_tcp_snap)
  printf "%-9s %12s %12s %9s\n" TIME RETRANS/s OUTSEGS/s RETRANS%
  while :; do
    sleep "$interval"
    cur=$(_tcp_snap)
    awk -v p="$prev" -v c="$cur" -v t="$interval" -v ts="$(date +%T)" 'BEGIN{
      split(p,a," "); split(c,b," ");
      r=b[1]-a[1]; o=b[2]-a[2];
      printf "%-9s %12.1f %12.1f %8.2f%%\n", ts, r/t, o/t, (o>0)?r/o*100:0 }'
    prev=$cur; i=$((i+1))
    [ "$count" -gt 0 ] && [ "$i" -ge "$count" ] && break
  done
}

# sys_io_log [file] [iface] [dev] [interval]
#   Run in background during a load test, then plot next to response times.
#   sys_io_log io.csv & ; ...run test... ; kill %1
sys_io_log() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "sys_io_log" "Write network + disk metrics to a CSV every interval until you stop it." \
      "sys_io_log [file=io_log.csv] [iface] [dev] [interval=1]" \
      "sys_io_log &                      # default file, default devices" \
      "sys_io_log run1.csv eth0 sda 1 &  # explicit names" \
      "kill %1                           # stop it"
    return 0
  fi
  local file="${1:-io_log.csv}" iface="${2:-$(_default_iface)}" dev="${3:-$(_default_disk)}" interval="${4:-1}"
  local pn cn pd cd
  dev="${dev#/dev/}"
  echo "timestamp,rx_mbps,tx_mbps,rx_pps,tx_pps,net_errs,net_drops,r_s,w_s,rMB_s,wMB_s,await_ms,aqu_sz,util_pct" > "$file"
  pn=$(_net_snap "$iface"); pd=$(_disk_snap "$dev")
  while :; do
    sleep "$interval"
    cn=$(_net_snap "$iface"); cd=$(_disk_snap "$dev")
    echo "$(date +%FT%T),$(_net_calc "$pn" "$cn" "$interval" | tr ' ' ','),$(_disk_calc "$pd" "$cd" "$interval" | tr ' ' ',')" >> "$file"
    pn=$cn; pd=$cd
  done
}

# io_top_procs
#   Shows which processes are doing disk and network I/O (needs pidstat/iotop, nethogs).
io_top_procs() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "io_top_procs" "List the top processes by disk I/O (pidstat or iotop) and network (nethogs)." \
      "io_top_procs" \
      "io_top_procs  # needs sysstat/iotop and nethogs installed"
    return 0
  fi
  if command -v pidstat >/dev/null 2>&1; then
    echo "== Disk I/O per process (pidstat) =="; pidstat -d 1 3
  elif command -v iotop >/dev/null 2>&1; then
    echo "== Disk I/O per process (iotop) =="; sudo iotop -obn 3
  else
    echo "Install sysstat (pidstat) or iotop for per-process disk I/O."
  fi
  if command -v nethogs >/dev/null 2>&1; then
    echo "== Network per process (nethogs) =="; sudo nethogs -t -c 3
  else
    echo "Install nethogs for per-process network usage."
  fi
}

# io_snapshot [seconds=5]
#   Quick combined network + TCP retransmit + disk report.
io_snapshot() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "io_snapshot" "Print network, TCP retransmit and disk stats for N seconds." \
      "io_snapshot [seconds=5]" \
      "io_snapshot       # 5 seconds" \
      "io_snapshot 15    # 15 seconds"
    return 0
  fi
  local secs="${1:-5}"
  echo "### Network ###";        net_io "" 1 "$secs"
  echo; echo "### TCP retransmits ###"; net_retrans 1 "$secs"
  echo; echo "### Disk ###";     disk_io "" 1 "$secs"
}


# ==============================================================================
# UTILITIES
# ==============================================================================

# extract [-d DIR] [-l] [-f] ARCHIVE...
#   -d DIR  extract into DIR (default: ./<archive-name>/ if the archive has multiple top-level entries, else .)
#   -l      list contents only (after validation), don't extract
#   -f      skip the unsafe-path check (not recommended)
extract() {
  if [ -f "$1" ]; then
    echo "==> $1"
    case "$1" in
      *.tar.bz2) tar xjf "$1" ;;
      *.tar.gz)  tar xzf "$1" ;;
      *.tar.xz)  tar xJf "$1" ;;
      *.bz2)     bunzip2 "$1" ;;
      *.rar)     unrar x "$1" ;;
      *.gz)      gunzip "$1" ;;
      *.tar)     tar xf "$1" ;;
      *.tbz2)    tar xjf "$1" ;;
      *.tgz)     tar xzf "$1" ;;
      *.zip)     unzip "$1" ;;
      *.Z)       uncompress "$1" ;;
      *.7z)      7z x "$1" ;;
      *)         echo "extract: unsupported archive: $1" ;;
    esac
  else
    echo "extract: file not found: $1"
    return 1
  fi
}

# try 5 'bash <(curl -fsSL "https://raw.githubusercontent.com/fadedreams/cfg_server/main/elk9.sh?$(date +%s)")'
# try 'bash <(curl -fsSL "https://raw.githubusercontent.com/fadedreams/cfg_server/main/elk9.sh?$(date +%s)")'
try() {
  local delay=5
  if [[ $1 =~ ^[0-9]+$ ]]; then
    delay=$1
    shift
  fi
  until eval "$@"; do
    echo "try: failed (exit $?), retrying in ${delay}s... (Ctrl+C to stop)" >&2
    sleep "$delay"
  done
}

# ==============================================================================
# FILE PERMISSIONS & GROUPS
# ==============================================================================

# chp <file|dir>... <u|g|o|a combo> <perms>
#   perms: rwx, rw-, r-x, r--, ---  (exact, like r-x)  or  -  (no permissions)
chp() {
    if (( $# == 0 )) || [[ "$1" == -h || "$1" == --help ]]; then
        _usage "chp" "Set permissions for owner (u), group (g), others (o) or all (a)." \
          "chp <file|dir>... <u|g|o|a combo> <perms>" \
          "chp d1 u rwx          # owner: read/write/execute" \
          "chp d1 j.js g r-x     # group: read/execute on d1 and j.js" \
          "chp d1 go r--         # group + others: read only" \
          "chp d1 o -            # others: no permissions" \
          "chp d1 a r-x          # everyone: read/execute"
        printf '\nperms: rwx, rw-, r-x, r--, ---  (exact, like r-x)  or  -  (no permissions)\n'
        return 0
    fi

    if (( $# < 3 )); then
        echo "chp: need at least one file, a class, and perms" >&2
        return 1
    fi

    local who="${@[-2]}" perms="${@[-1]}"
    local files=("${@[1,-3]}")
    local re_who='^[ugoa]+$'
    local re_perms='^([r-][w-][x-]|[rwx]+|-)$'

    [[ "$who" =~ $re_who ]]     || { echo "chp: class must be letters from u,g,o,a" >&2; return 1; }
    [[ "$perms" =~ $re_perms ]] || { echo "chp: perms must look like rwx, r-x, r--, rw or - (none)" >&2; return 1; }

    perms="${perms//-/}"

    chmod "${who}=${perms}" -- "${files[@]}"
}

# --- helpers -----------------------------------------------------------------
_chmod_rwx() {  # $1 = octal digit, $2 = special flag letter (s|t) or empty
  local d=$1 sp=$2 out=""
  if (( d & 4 )); then out+="${CG}r${Z}"; else out+="${CD}-${Z}"; fi
  if (( d & 2 )); then out+="${CY}w${Z}"; else out+="${CD}-${Z}"; fi
  if (( d & 1 )); then
    case $sp in
      s) out+="${B}${CM}s${Z}" ;;
      t) out+="${B}${CM}t${Z}" ;;
      *) out+="${CR}x${Z}" ;;
    esac
  else
    case $sp in
      s) out+="${B}${CM}S${Z}" ;;
      t) out+="${B}${CM}T${Z}" ;;
      *) out+="${CD}-${Z}" ;;
    esac
  fi
  printf '%s' "$out"
}

_chmod_desc() {  # $1 = octal digit, $2 = file|directory
  local d=$1 kind=$2 rd wr ex res=""
  if [[ $kind == directory ]]; then
    rd="list names"; wr="create/delete/rename entries"; ex="enter (cd/access items)"
  else
    rd="read contents"; wr="modify contents"; ex="execute"
  fi
  (( d & 4 )) && res+="${res:+, }${CG}${rd}${Z}"
  (( d & 2 )) && res+="${res:+, }${CY}${wr}${Z}"
  (( d & 1 )) && res+="${res:+, }${CR}${ex}${Z}"
  printf '%s' "${res:-${CD}no access${Z}}"
}

_chmod_path_info() {  # prints "<octal> <owner>:<group>" for a path
  local p=$1 out
  if command -v stat >/dev/null 2>&1; then
    out=$(stat -c '%a %U:%G' -- "$p" 2>/dev/null) \
      || out=$(stat -f '%Lp %Su:%Sg' -- "$p" 2>/dev/null)
    [[ -n $out ]] && { printf '%s\n' "$out"; return 0; }
  fi

  # Fallback: derive the mode from `ls -ld`
  local perms links owner group rest i r w x v oct="" sp=0
  read -r perms links owner group rest <<<"$(command ls -ld -- "$p")" || return 1
  [[ -n $perms ]] || return 1
  for i in 0 1 2; do
    r=${perms:$((1 + i*3)):1}
    w=${perms:$((2 + i*3)):1}
    x=${perms:$((3 + i*3)):1}
    v=0
    [[ $r == r ]] && v=$((v + 4))
    [[ $w == w ]] && v=$((v + 2))
    [[ $x == [xst] ]] && v=$((v + 1))
    oct+=$v
    case "$i$x" in
      0[sS]) sp=$((sp + 4)) ;;
      1[sS]) sp=$((sp + 2)) ;;
      2[tT]) sp=$((sp + 1)) ;;
    esac
  done
  printf '%s%s %s:%s\n' "$sp" "$oct" "$owner" "$group"
}

# Colors come from variables set (as locals) in chmod_explain:
# CG green, CY yellow, CR red, CM magenta, CC cyan, CD dim, B bold, Z reset

# --- main --------------------------------------------------------------------
# chmod_explain <octal-mode | path>
chmod_explain() {
  local arg=$1 mode target="" kind=file info own=""
  local s u g o suid sgid sticky us gs ts sym tc
  local CG="" CY="" CR="" CM="" CC="" CD="" B="" Z=""
  local crit=() warn=() note=() m

  if [[ -z $arg || $arg == -h || $arg == --help ]]; then
    _usage "chmod_explain" "Decode a numeric mode or an existing path's permissions, with a risk review." \
      "chmod_explain <octal-mode | path>" \
      "chmod_explain 0644        # decode a numeric mode" \
      "chmod_explain 4755        # setuid, explained" \
      "chmod_explain ~/.ssh      # decode an existing path"
    printf '\nColors: auto on a terminal; NO_COLOR disables; EXPLAIN_CHMOD_COLOR=always forces.\n'
    return 1
  fi

  if [[ -e $arg || -L $arg ]]; then
    target=$arg
    info=$(_chmod_path_info "$target") || return 1
    mode=${info%% *}
    own=${info#* }
    [[ -d $target ]] && kind=directory
  elif [[ $arg =~ ^[0-7]{3,4}$ ]]; then
    mode=$arg
  else
    echo "chmod_explain: '$arg' is neither an existing path nor an octal mode" >&2
    return 1
  fi
  while (( ${#mode} < 4 )); do mode=0$mode; done

  # colors
  if [[ ${EXPLAIN_CHMOD_COLOR:-} == always || ( -t 1 && -z ${NO_COLOR:-} ) ]]; then
    CG=$'\e[32m'; CY=$'\e[33m'; CR=$'\e[31m'; CM=$'\e[35m'
    CC=$'\e[36m'; CD=$'\e[2m';  B=$'\e[1m';   Z=$'\e[0m'
  fi

  s=${mode:0:1}; u=${mode:1:1}; g=${mode:2:1}; o=${mode:3:1}
  suid=$(( s & 4 )); sgid=$(( s & 2 )); sticky=$(( s & 1 ))
  us=""; gs=""; ts=""
  (( suid ))   && us=s
  (( sgid ))   && gs=s
  (( sticky )) && ts=t

  sym="$(_chmod_rwx "$u" "$us")$(_chmod_rwx "$g" "$gs")$(_chmod_rwx "$o" "$ts")"
  tc=-; [[ $kind == directory ]] && tc="${B}${CC}d${Z}"

  # header
  if [[ -n $target ]]; then
    printf '%s%s%s  (%s%s%s, owner %s%s%s)\n' \
      "$B" "$target" "$Z" "$CC" "$kind" "$Z" "$CM" "$own" "$Z"
  fi
  printf '%sMode:%s %s%s%s  %s%s\n' "$B" "$Z" "$B" "$mode" "$Z" "$tc" "$sym"
  printf '  %suser  (owner):%s %s%s%s  %s\n' "$B$CC" "$Z" "$B" "$u" "$Z" "$(_chmod_desc "$u" "$kind")"
  printf '  %sgroup:        %s %s%s%s  %s\n'  "$B$CC" "$Z" "$B" "$g" "$Z" "$(_chmod_desc "$g" "$kind")"
  printf '  %sother:        %s %s%s%s  %s\n'  "$B$CC" "$Z" "$B" "$o" "$Z" "$(_chmod_desc "$o" "$kind")"

  # special bits
  printf '%sSpecial bits:%s\n' "$B" "$Z"
  if (( ! s )); then
    printf '  %snone%s\n' "$CD" "$Z"
  else
    if (( suid )); then
      if [[ $kind == file ]]; then
        printf '  %s%ssetuid (4):%s %sruns with the file OWNER'\''s privileges, not the caller'\''s%s\n' "$B" "$CR" "$Z" "$CR" "$Z"
      else
        printf '  %ssetuid (4):%s set on a directory; ignored on Linux\n' "$B$CM" "$Z"
      fi
    fi
    if (( sgid )); then
      if [[ $kind == file ]]; then
        printf '  %s%ssetgid (2):%s %sruns with the file'\''s GROUP privileges%s\n' "$B" "$CY" "$Z" "$CY" "$Z"
      else
        printf '  %ssetgid (2):%s new files in this directory inherit its group\n' "$B$CM" "$Z"
      fi
    fi
    if (( sticky )); then
      if [[ $kind == directory ]]; then
        printf '  %ssticky (1):%s only a file'\''s owner (or dir owner/root) can delete or rename entries\n' "$B$CM" "$Z"
      else
        printf '  %ssticky (1):%s set on a file; ignored on modern Linux\n' "$B$CM" "$Z"
      fi
    fi
  fi

  # risk analysis
  if [[ $kind == file ]]; then
    if (( suid )); then
      if (( o & 1 )); then
        crit+=("setuid + world-executable: any user runs this as the owner")
      else
        crit+=("setuid file: privilege-escalation target, audit carefully")
      fi
    fi
    (( sgid )) && warn+=("setgid file: runs with group privileges")
    (( suid && ! (u & 1) )) && note+=("'S' in user slot: setuid set but owner has no execute, so it has no effect")
    (( sgid && ! (g & 1) )) && note+=("'S' in group slot: setgid set but group has no execute")
  fi
  if (( o & 2 )); then
    if [[ $kind == directory ]] && (( sticky )); then
      note+=("world-writable but sticky (like /tmp): users can't delete each other's files")
    else
      crit+=("world-writable: any user can modify this")
    fi
  fi
  (( (g & 2) && ! (o & 2) )) && warn+=("group-writable: every group member can modify this")
  [[ $mode == 0777 ]] && crit+=("777: full access for everyone, almost never necessary")
  (( (o & 4) && ! (g & 4) )) && note+=("other can read but group cannot (unusual, usually a mistake)")
  (( o > g || g > u )) && note+=("a less-specific class has MORE access than a more-specific one (user >= group >= other is typical)")
  (( ! (u | g | o) )) && note+=("no permissions for anyone (only root can access)")

  if (( ${#crit[@]} + ${#warn[@]} + ${#note[@]} )); then
    printf '%sRisk review:%s\n' "$B" "$Z"
    for m in "${crit[@]}"; do printf '  %s%s[RISK]%s %s%s%s\n' "$B" "$CR" "$Z" "$CR" "$m" "$Z"; done
    for m in "${warn[@]}"; do printf '  %s%s[WARN]%s %s%s%s\n' "$B" "$CY" "$Z" "$CY" "$m" "$Z"; done
    for m in "${note[@]}"; do printf '  %s[info]%s %s%s%s\n' "$CC" "$Z" "$CD" "$m" "$Z"; done
  else
    printf '%sRisk review:%s %snothing unusual%s\n' "$B" "$Z" "$CG" "$Z"
  fi
}

# setg <file|dir>... <group> [perms]
#   Add a group (via ACL) to files/folders. Default perms: rwx.
setg() {
    if (( $# < 2 )) || [[ "$1" == -h || "$1" == --help ]]; then
        _usage "setg" "Add a group to files or folders via ACL. Default perms: rwx." \
          "setg <file|dir>... <group> [perms]" \
          "setg ./shared devs         # group 'devs' gets rwx" \
          "setg ./shared devs rx      # group 'devs' gets r-x" \
          "setg a.txt b.txt devs r    # two files, read-only"
        return 1
    fi
    local perms="rwx" group re='^([r-][w-][x-]|[rwx]+)$'
    local -a args=("$@")
    if (( $# >= 3 )) && [[ "${args[-1]}" =~ $re ]]; then
        perms="${args[-1]}"
        args=("${(@)args[1,-2]}")
    fi
    group="${args[-1]}"
    local -a files=("${(@)args[1,-2]}")
    setfacl -m "g:${group}:${perms}" -- "${files[@]}" 2>/dev/null \
        || sudo setfacl -m "g:${group}:${perms}" -- "${files[@]}"
}

# rmg <file|dir>... <group>   remove a group's ACL entry
rmg() {
    if (( $# < 2 )) || [[ "$1" == -h || "$1" == --help ]]; then
        _usage "rmg" "Remove a group's ACL entry from files or folders." \
          "rmg <file|dir>... <group>" \
          "rmg ./shared devs       # remove group 'devs' from ./shared" \
          "rmg a.txt b.txt devs    # from two files"
        return 1
    fi
    local group="${@[-1]}"
    local -a files=("${@[1,-2]}")
    setfacl -x "g:${group}" -- "${files[@]}" 2>/dev/null \
        || sudo setfacl -x "g:${group}" -- "${files[@]}"
}

# lg <file|dir>...   show the ACL group entries on paths
lg() {
    if (( $# == 0 )) || [[ "$1" == -h || "$1" == --help ]]; then
        _usage "lg" "Show the ACL group entries on paths." \
          "lg <file|dir>..." \
          "lg ./shared        # group ACLs on ./shared" \
          "lg a.txt b.txt     # several paths"
        return 1
    fi
    getfacl --omit-header --absolute-names -- "$@" | command grep -E '^(# file|group)'
}

# lga   list all groups on the system (sorted)
lga() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "lga" "List every group on the system, sorted." \
          "lga" \
          "lga              # all groups" \
          "lga | grep dev   # filter"
        return 0
    fi
    if [[ "$(uname)" == "Darwin" ]]; then
        dscl . list /Groups | sort
    else
        getent group | cut -d: -f1 | sort
    fi
}


# ==============================================================================
# GIT HELPERS
# ==============================================================================

# gitroot   cd to the top of the current git repository
gitroot() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "gitroot" "Change to the top-level directory of the current git repo." \
      "gitroot" \
      "cd src/components && gitroot   # back to the repo root"
    return 0
  fi
  local root
  root=$(git rev-parse --show-toplevel 2>/dev/null) || {
    print -u2 "Not inside a Git repository"
    return 1
  }
  cd "$root"
}

# gittest   load the ~/.ssh/fd key and test GitHub SSH login
gittest() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "gittest" "Load ~/.ssh/fd into the agent and check the GitHub SSH connection." \
      "gittest" \
      "gittest"
    return 0
  fi
  ssh-add ~/.ssh/fd 2>/dev/null
  ssh -T git@github.com
}

# gitadd [KEY_PATH | -ssh_private KEY_PATH] [-name NAME] [-email EMAIL]
#   Load an SSH key into the shared agent and set the global git identity.
gitadd() {
  local key="" arg_name="fadedreams" arg_email="fadedreams7@gmail.com"

  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "gitadd" "Load an SSH key into the agent and set the global git user.name/user.email." \
      "gitadd [KEY_PATH | -ssh_private KEY_PATH] [-name NAME] [-email EMAIL]" \
      "gitadd ~/.ssh/fd" \
      "gitadd -ssh_private ~/.ssh/fd" \
      "gitadd -ssh_private ~/.ssh/fd -name \"Other\" -email other@example.com"
    return 0
  fi

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -name)
        [[ -z "$2" ]] && { echo "-name needs a value"; return 1; }
        arg_name="$2"; shift 2 ;;
      -email)
        [[ -z "$2" ]] && { echo "-email needs a value"; return 1; }
        arg_email="$2"; shift 2 ;;
      -ssh_private)
        [[ -z "$2" ]] && { echo "-ssh_private needs a path"; return 1; }
        key="$2"; shift 2 ;;
      -*)
        echo "Unknown option: $1"
        _usage "gitadd" "Load an SSH key and set the git identity." \
          "gitadd [KEY_PATH | -ssh_private KEY_PATH] [-name NAME] [-email EMAIL]"
        return 1 ;;
      *)
        key="$1"; shift ;;
    esac
  done

  if [[ -n "$key" ]]; then
    key="${key/#\~/$HOME}"

    if [[ ! -f "$key" ]]; then
      echo "Key not found: $key"
      return 1
    fi

    # reuse the shared agent (started in the SSH AGENT section) instead of spawning a new one
    ssh-add "$key" || return 1
  fi

  git config --global user.name "$arg_name"
  git config --global user.email "$arg_email"

  gitme
}

# gitme   show the git identity in use
gitme() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "gitme" "Show the git user.name and user.email currently configured." \
      "gitme" \
      "gitme"
    return 0
  fi
  local name email
  name=$(git config user.name)
  email=$(git config user.email)

  if [[ -z "$name" && -z "$email" ]]; then
    echo "No git user configured."
    return 1
  fi

  echo "Name:   ${name:-<not set>}"
  echo "Email:  ${email:-<not set>}"
  echo "Source: $(git config --show-origin --get user.email | cut -f1)"
}

# gitssh [https-url | remote]   convert an HTTPS git URL to SSH form
gitssh() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "gitssh" "Convert an HTTPS git URL to SSH (git@host:path), or convert a remote in this repo." \
      "gitssh [https-url | remote]" \
      "gitssh https://github.com/fadedreams/chaos_eng_node_1.git" \
      "gitssh                 # origin of the current repo" \
      "gitssh upstream        # the 'upstream' remote"
    return 0
  fi
  # Convert HTTPS git URLs to SSH form.
  #   gitssh <https-url>   -> prints the SSH URL
  #   gitssh [remote]      -> converts that remote in the current repo (default: origin)
  local conv='s#^https://([^@/]+@)?([^/]+)/(.+)$#git@\2:\3#'

  if [[ "$1" == https://* ]]; then
    sed -E "$conv" <<< "$1"
    return
  fi

  local remote="${1:-origin}" url new
  url=$(git remote get-url "$remote" 2>/dev/null) || {
    echo "gitssh: no remote named '$remote'" >&2
    return 1
  }

  if [[ "$url" != https://* ]]; then
    echo "gitssh: '$remote' is already not HTTPS: $url"
    return 0
  fi

  new=$(sed -E "$conv" <<< "$url")
  git remote set-url "$remote" "$new" && echo "$remote: $url -> $new"
}

# gitset <https-or-ssh-url>   set the origin remote
gitset() {
  local url="$1" new

  if [[ -z "$url" || "$url" == -h || "$url" == --help ]]; then
    _usage "gitset" "Set the origin remote (adds it if missing)." \
      "gitset <https-or-ssh-url>" \
      "gitset https://github.com/user/repo.git" \
      "gitset git@github.com:user/repo.git"
    return 1
  fi

  if [[ "$url" == http://* || "$url" == https://* ]]; then
    # Strip scheme and optional user@, then turn the first "/" into ":"
    new=$(sed -E 's#^https?://([^@/]+@)?([^/]+)/(.+)$#git@\2:\3#' <<< "$url")
  elif [[ "$url" == git@* ]]; then
    new="$url"
  else
    echo "gitset: unrecognized URL format: $url" >&2
    return 1
  fi

  # Use set-url if origin exists, otherwise add it
  if git remote get-url origin >/dev/null 2>&1; then
    git remote set-url origin "$new"
  else
    git remote add origin "$new"
  fi && echo "origin -> $new"
}

# scan_leaks   scan staged git changes for secrets before committing
scan_leaks() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "scan_leaks" "Scan only the STAGED changes for secrets (gitleaks if installed, else built-in checks)." \
      "scan_leaks" \
      "git add -A && scan_leaks" \
      "git add app.py && scan_leaks"
    return 0
  fi
  emulate -L zsh
  setopt pipefail

  local repo diff_file findings_file
  local gitleaks_status=0 fallback_status=0

  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
    print -u2 "scan_leaks: not inside a Git repository"
    return 2
  }

  if git diff --cached --quiet; then
    print "scan_leaks: no staged changes"
    return 0
  fi

  repo="$(git rev-parse --show-toplevel)" || return 2
  diff_file="$(mktemp "${TMPDIR:-/tmp}/secret-scan.XXXXXX")" || return 2
  findings_file="$(mktemp "${TMPDIR:-/tmp}/secret-findings.XXXXXX")" || {
    rm -f "$diff_file"
    return 2
  }

  trap 'rm -f "$diff_file" "${diff_file}.added" "$findings_file"' EXIT INT TERM HUP

  git -C "$repo" diff --cached \
    --no-ext-diff \
    --unified=0 \
    --diff-filter=ACMR \
    -- . \
    ':(exclude)*.lock' \
    ':(exclude)package-lock.json' \
    ':(exclude)yarn.lock' \
    ':(exclude)pnpm-lock.yaml' \
    > "$diff_file" || return 2

  print "Scanning staged changes for secrets..."

  # Prefer gitleaks. Commands cover current and older gitleaks releases.
  if (( $+commands[gitleaks] )); then
    if gitleaks git --help >/dev/null 2>&1; then
      gitleaks git "$repo" \
        --pre-commit \
        --staged \
        --redact \
        --no-banner || gitleaks_status=$?
    else
      (
        cd "$repo" || exit 2
        gitleaks protect \
          --staged \
          --redact \
          --no-banner
      ) || gitleaks_status=$?
    fi

    if (( gitleaks_status != 0 )); then
      print -u2
      print -u2 "BLOCKED: gitleaks found a potential secret."
      print -u2 "Remove the secret, rotate it if exposed, then stage the safe version."
      return 1
    fi
  else
    print "gitleaks not found; using built-in fallback checks."
  fi

  # Extract only newly added lines. Exclude diff headers such as +++ b/file.
  sed -n '/^+/{
    /^\+\+\+ /d
    s/^+//
    p
  }' "$diff_file" > "${diff_file}.added"

  # Sensitive filenames added or modified.
  git -C "$repo" diff --cached --name-only --diff-filter=ACMR |
    grep -Ein \
      '(^|/)(\.env($|\.)|\.npmrc$|\.pypirc$|\.netrc$|credentials$|credentials\.json$|service[-_]?account.*\.json$|id_(rsa|dsa|ecdsa|ed25519)$|.*\.(pem|p12|pfx|key|keystore|jks)$)' \
      >> "$findings_file" 2>/dev/null

  # Known secret formats and suspicious assignments.
  grep -Ein \
    '-----BEGIN ([A-Z0-9 ]+ )?PRIVATE KEY-----|AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|gh[pousr]_[A-Za-z0-9]{30,255}|github_pat_[A-Za-z0-9_]{50,255}|glpat-[A-Za-z0-9_-]{20,255}|xox[baprs]-[A-Za-z0-9-]{10,255}|sk-(live|test)-[A-Za-z0-9]{16,255}|sk_live_[A-Za-z0-9]{16,255}|rk_live_[A-Za-z0-9]{16,255}|ya29\.[A-Za-z0-9_-]{20,255}|eyJ[a-zA-Z0-9_-]{10,}\.eyJ[a-zA-Z0-9_-]{10,}\.[a-zA-Z0-9_-]{10,}|(password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|client[_-]?secret|private[_-]?key)[[:space:]]*[:=][[:space:]]*["'\'']?[^"'\''[:space:]]{8,}' \
    "${diff_file}.added" >> "$findings_file" 2>/dev/null

  # Detect long, high-entropy strings when Python 3 is available.
  if (( $+commands[python3] )); then
    python3 - "${diff_file}.added" >> "$findings_file" <<'PY'
import math
import re
import sys

path = sys.argv[1]
candidate = re.compile(r'(?<![A-Za-z0-9+/=_-])([A-Za-z0-9+/=_-]{32,})(?![A-Za-z0-9+/=_-])')
ignored = re.compile(
    r'^(?:[0-9a-f]{32,64}|[A-Z_]{32,}|[a-z-]{32,}|[A-Za-z0-9_-]+\.(?:js|css|map))$'
)

def entropy(value):
    counts = {}
    for char in value:
        counts[char] = counts.get(char, 0) + 1
    length = len(value)
    return -sum(
        (count / length) * math.log2(count / length)
        for count in counts.values()
    )

with open(path, encoding="utf-8", errors="replace") as source:
    for line_number, line in enumerate(source, 1):
        for match in candidate.finditer(line):
            value = match.group(1)

            if ignored.match(value):
                continue

            score = entropy(value)
            threshold = 4.3 if len(value) < 64 else 4.0

            if score >= threshold:
                preview = value[:6] + "…" + value[-4:]
                print(
                    f"{line_number}: possible high-entropy secret "
                    f"({len(value)} chars, entropy {score:.2f}): {preview}"
                )
PY
  fi

  rm -f "${diff_file}.added"

  if [[ -s "$findings_file" ]]; then
    print -u2
    print -u2 "BLOCKED: potential secrets found in staged changes:"
    print -u2
    sed 's/^/  /' "$findings_file" >&2
    print -u2
    print -u2 "Review with: git diff --cached"
    print -u2 "Unstage with: git restore --staged <file>"
    print -u2 "If a real credential was exposed, rotate it immediately."
    fallback_status=1
  else
    print "Secret scan passed."
  fi

  return $fallback_status
}


# ==============================================================================
# CLIPBOARD: clip / clip_show
#    Works in zsh and bash. Handles macOS, SSH (OSC 52), xclip, xsel, wl-copy.
#
#      clip <file>                 copy a file's contents
#      clip <command> [args...]    run a command and copy its output
#      <cmd> | clip                copy piped output
#      clip_show ...               same, but also prints to the terminal
#
#    (The "| clip" -> "|& clip" accept-line rewrite is defined near the top,
#     before the plugins load.)
# ==============================================================================

# --- Progress helpers (draw on stderr, only when it's a terminal) --------------

# Spinner line. Usage: _clip_spinner <index> <label>
_clip_spinner() {
    [ -t 2 ] || return 0
    local frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
    local i=$(( $1 % 10 ))
    printf '\r\033[K%s %s' "${frames:$i:1}" "$2" >&2
}

# Progress bar. Usage: _clip_bar <bytes-done> <bytes-total>
_clip_bar() {
    [ -t 2 ] || return 0
    local cur=$1 total=$2 width=30 pct filled i bar=""
    [ "$total" -gt 0 ] || total=1
    if [ "$cur" -gt "$total" ]; then cur=$total; fi
    pct=$(( cur * 100 / total ))
    filled=$(( pct * width / 100 ))
    for (( i = 0; i < width; i++ )); do
        if [ "$i" -lt "$filled" ]; then bar+="█"; else bar+="░"; fi
    done
    printf '\r\033[K[%s] %3d%%  %d/%d KB' "$bar" "$pct" $(( cur / 1024 )) $(( total / 1024 )) >&2
}

_clip_progress_clear() {
    [ -t 2 ] || return 0
    printf '\r\033[K' >&2
}

# Stream a file to stdout in chunks, drawing the bar unless quiet.
# Usage: _clip_stream <file> <total-bytes> [quiet]
_clip_stream() {
    local f=$1 total=$2 q=$3 chunk=65535 off=0 i=0 cur
    while [ "$off" -lt "$total" ]; do
        dd if="$f" bs=$chunk skip=$i count=1 2>/dev/null
        off=$(( off + chunk ))
        i=$(( i + 1 ))
        cur=$off
        if [ "$cur" -gt "$total" ]; then cur=$total; fi
        if [ -z "$q" ]; then _clip_bar "$cur" "$total"; fi
    done
}

# --- Low-level: send a file's exact bytes to the right clipboard ---------------
# With "quiet" it draws nothing (used for periodic refreshes while streaming).
# Usage: _clip_send_file <file> [quiet]
_clip_send_file() {
    local f=$1 q=$2 total rc=0 b64="" chunk=65535 off=0 i=0 cur
    total=$(wc -c <"$f" | tr -d ' ')

    if [[ "$OSTYPE" == "darwin"* ]]; then
        _clip_stream "$f" "$total" "$q" | pbcopy; rc=$?
    elif [ -n "$SSH_CONNECTION" ] || [ -n "$SSH_CLIENT" ] || [ -n "$SSH_TTY" ]; then
        while [ "$off" -lt "$total" ]; do
            b64+=$(dd if="$f" bs=$chunk skip=$i count=1 2>/dev/null | base64 | tr -d '\n')
            off=$(( off + chunk ))
            i=$(( i + 1 ))
            cur=$off
            if [ "$cur" -gt "$total" ]; then cur=$total; fi
            if [ -z "$q" ]; then _clip_bar "$cur" "$total"; fi
        done
        if [ -n "$TMUX" ]; then
            printf '\033Ptmux;\033\033]52;c;%s\a\033\\' "$b64" > /dev/tty
        else
            printf '\033]52;c;%s\a' "$b64" > /dev/tty
        fi
        rc=0
    elif command -v xclip &> /dev/null; then
        _clip_stream "$f" "$total" "$q" | xclip -selection clipboard; rc=$?
    elif command -v xsel &> /dev/null; then
        _clip_stream "$f" "$total" "$q" | xsel --clipboard --input; rc=$?
    elif command -v wl-copy &> /dev/null; then
        _clip_stream "$f" "$total" "$q" | wl-copy; rc=$?
    else
        if [ -z "$q" ]; then _clip_progress_clear; fi
        echo "Error: No clipboard utility found" >&2
        return 1
    fi

    if [ -z "$q" ]; then _clip_progress_clear; fi
    return $rc
}

# --- clip: copy silently with progress (nothing printed to the terminal) -------
# Usage: clip <file> | clip <command> [args...] | <cmd> | clip
clip() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "clip" "Copy to the clipboard silently (with a progress indicator on a terminal)." \
          "clip <file> | clip <command> [args...] | <cmd> | clip" \
          "clip notes.txt         # a file's contents" \
          "clip git status        # a command's output" \
          "cat log.txt | clip     # piped input" \
          "git diff | clip        # zsh rewrites it to |& clip"
        return 0
    fi
    local tmp line n=0 interrupted=0 last=$SECONDS rc=0 size pid i=0
    local is_file=0 had_monitor=0

    # ---- Piped input (streaming-friendly) ----
    if [ $# -eq 0 ]; then
        if [ -t 0 ]; then
            _usage "clip" "Copy to the clipboard." \
              "clip <file> | clip <command> [args...] | <cmd> | clip"
            return 1
        fi
        tmp=$(mktemp) || return 1
        exec 3>>"$tmp"
        trap 'interrupted=1' INT

        while [ "$interrupted" -eq 0 ] && { IFS= read -r line || [ -n "$line" ]; }; do
            printf '%s\n' "$line" >&3
            n=$((n + 1))
            if [ "$n" -eq 1 ] || [ $((n % 20)) -eq 0 ]; then
                _clip_spinner "$n" "Streaming… $n lines, $(( $(wc -c <"$tmp") / 1024 )) KB"
            fi
            if [ $((SECONDS - last)) -ge 2 ]; then
                _clip_send_file "$tmp" quiet
                last=$SECONDS
            fi
        done

        trap - INT
        exec 3>&-
        _clip_progress_clear

        _clip_send_file "$tmp"
        rc=$?
        size=$(wc -c <"$tmp" | tr -d ' ')
        rm -f "$tmp"
        if [ "$rc" -ne 0 ]; then
            echo "Error: Failed to copy piped input" >&2
        elif [ "$interrupted" -eq 1 ]; then
            echo "✓ Interrupted. Copied $n lines so far ($(( size / 1024 )) KB)" >&2
            return 130
        else
            echo "✓ Copied piped input to clipboard ($n lines, $(( size / 1024 )) KB)" >&2
        fi
        return $rc
    fi

    # ---- Decide: file or command ----
    if [ $# -eq 1 ] && [ -f "$1" ] && [ -r "$1" ]; then
        is_file=1
    elif [ $# -gt 1 ] && [ -e "$1" ]; then
        echo "Error: '$1' exists as a file, but you passed extra arguments ($*)." >&2
        echo "If the filename has spaces, quote it: clip \"$*\"" >&2
        return 1
    fi

    # ---- File mode ----
    if [ "$is_file" -eq 1 ]; then
        _clip_send_file "$1"
        rc=$?
        if [ "$rc" -ne 0 ]; then
            echo "Error: Failed to copy '$1'" >&2
            return 1
        fi
        echo "✓ Copied contents of '$1' to clipboard"
        return 0
    fi

    # ---- Command mode (streaming-friendly) ----
    tmp=$(mktemp) || return 1

    if [ -n "$ZSH_VERSION" ]; then
        setopt local_options no_monitor no_notify
    else
        case $- in *m*) had_monitor=1; set +m ;; esac
    fi

    trap 'interrupted=1' INT
    { "$@" >"$tmp" 2>&1 & } 2>/dev/null
    pid=$!

    while kill -0 "$pid" 2>/dev/null; do
        if [ "$interrupted" -eq 1 ]; then
            kill "$pid" 2>/dev/null
            break
        fi
        _clip_spinner "$i" "Running '$*'… $(( $(wc -c <"$tmp") / 1024 )) KB captured"
        i=$((i + 1))
        if [ $((SECONDS - last)) -ge 2 ]; then
            _clip_send_file "$tmp" quiet
            last=$SECONDS
        fi
        sleep 0.1
    done

    wait "$pid" 2>/dev/null
    rc=$?
    trap - INT
    if [ "$had_monitor" -eq 1 ]; then set -m; fi
    _clip_progress_clear

    if [ "$interrupted" -eq 1 ]; then
        _clip_send_file "$tmp"
        rm -f "$tmp"
        echo "✓ Interrupted. Copied output so far to clipboard" >&2
        return 130
    fi

    if [ "$rc" -ne 0 ]; then
        echo "Error: Command failed" >&2
        cat "$tmp" >&2
        rm -f "$tmp"
        return 1
    fi

    _clip_send_file "$tmp"
    rc=$?
    rm -f "$tmp"
    if [ "$rc" -eq 0 ]; then
        echo "✓ Copied output of '$*' to clipboard"
    fi
    return $rc
}

# --- clip_show: like clip, but also prints the content to the terminal ---------
# Usage: clip_show <file> | clip_show <command> [args...] | <cmd> | clip_show
clip_show() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "clip_show" "Like clip, but also prints the content to the terminal." \
          "clip_show <file> | clip_show <command> [args...] | <cmd> | clip_show" \
          "clip_show notes.txt        # show and copy a file" \
          "clip_show ls -la           # show and copy a command's output" \
          "cat log.txt | clip_show    # show and copy piped input"
        return 0
    fi
    local tmp line n=0 interrupted=0 last=$SECONDS rc=0 size rcf

    # ---- Piped input: print each line live, copy as it arrives ----
    if [ $# -eq 0 ]; then
        if [ -t 0 ]; then
            _usage "clip_show" "Show and copy to the clipboard." \
              "clip_show <file> | clip_show <command> [args...] | <cmd> | clip_show"
            return 1
        fi
        tmp=$(mktemp) || return 1
        exec 3>>"$tmp"
        trap 'interrupted=1' INT

        while [ "$interrupted" -eq 0 ] && { IFS= read -r line || [ -n "$line" ]; }; do
            printf '%s\n' "$line"          # show in terminal
            printf '%s\n' "$line" >&3      # save for clipboard
            n=$((n + 1))
            if [ $((SECONDS - last)) -ge 2 ]; then
                _clip_send_file "$tmp" quiet
                last=$SECONDS
            fi
        done

        trap - INT
        exec 3>&-

        _clip_send_file "$tmp" quiet
        rc=$?
        size=$(wc -c <"$tmp" | tr -d ' ')
        rm -f "$tmp"
        if [ "$rc" -ne 0 ]; then
            echo "Error: Failed to copy piped input" >&2
        elif [ "$interrupted" -eq 1 ]; then
            echo "✓ Interrupted. Copied $n lines so far ($(( size / 1024 )) KB)" >&2
            return 130
        else
            echo "✓ Copied piped input to clipboard ($n lines, $(( size / 1024 )) KB)" >&2
        fi
        return $rc
    fi

    # ---- File mode: show the file, then copy it ----
    if [ $# -eq 1 ] && [ -f "$1" ] && [ -r "$1" ]; then
        cat "$1"
        if ! _clip_send_file "$1" quiet; then
            echo "Error: Failed to copy '$1'" >&2
            return 1
        fi
        echo "✓ Copied contents of '$1' to clipboard" >&2
        return 0
    elif [ $# -gt 1 ] && [ -e "$1" ]; then
        echo "Error: '$1' exists as a file, but you passed extra arguments ($*)." >&2
        echo "If the filename has spaces, quote it: clip_show \"$*\"" >&2
        return 1
    fi

    # ---- Command mode: run it, show output live, copy as it arrives ----
    rcf=$(mktemp) || return 1
    { "$@" 2>&1; echo $? >"$rcf"; } | clip_show
    rc=$(cat "$rcf" 2>/dev/null)
    rm -f "$rcf"
    if [ -z "$rc" ]; then rc=130; fi
    if [ "$rc" -ne 0 ] && [ "$rc" -ne 130 ]; then
        echo "⚠ Command exited with status $rc (output was still copied)" >&2
    fi
    return "$rc"
}


# ==============================================================================
# PORTS & PROCESSES
# ==============================================================================

# --- Ports --------------------------------------------------------------------

# kill_port <port> [port2 ...]   kill whatever listens on the given TCP ports
kill_port() {
    if (( $# == 0 )) || [[ "$1" == -h || "$1" == --help ]]; then
        _usage "kill_port" "Kill whatever listens on the given TCP ports (uses sudo)." \
          "kill_port <port> [port2 ...]" \
          "kill_port 3000                # one port" \
          "kill_port 3000 8080 5050      # several ports at once"
        return 1
    fi

    local port
    for port in "$@"; do
        local info
        info=$(sudo ss -lptn "sport = :$port" 2>/dev/null)
        if [ -z "$(echo "$info" | tail -n +2)" ]; then
            echo "No process found listening on port $port"
            continue
        fi
        echo "$info"
        sudo fuser -k "$port"/tcp 2>/dev/null
        sleep 0.5
        if sudo ss -lptn "sport = :$port" 2>/dev/null | grep -q LISTEN; then
            echo "⚠ Port $port may still be in use"
        else
            echo "✓ Port $port is now free"
        fi
    done
}

# kill9 <port>   force-kill the process on a TCP port (no checks)
kill9() {
  if [[ -z "$1" || "$1" == -h || "$1" == --help ]]; then
    _usage "kill9" "Force-kill (SIGKILL) whatever is listening on that TCP port." \
      "kill9 <port>" \
      "kill9 8080"
    return 1
  fi
  sudo fuser -k "$1"/tcp
}

# explain_port <port>
#   Pretty diagnostics for every process listening on a TCP or UDP port.
#   Works in zsh and bash (Linux).
explain_port() {
    local port="${1:-}"
    if [[ -z "$port" || "$port" == -h || "$port" == --help ]]; then
        _usage "explain_port" "Show the listening process, its parent, container and systemd unit." \
          "explain_port <port 1-65535>" \
          "explain_port 8080" \
          "NO_COLOR=1 explain_port 53     # no colors"
        return 2
    fi
    local sockets pid user args comm exe cwd ppid parent age cpu mem
    local cgroup unit unit_state unit_description unit_main_pid
    local namespace open_files
    local container_id runtime container_name container_image
    local container_status container_health compose_service
    local width=78 rule
    local -a pids root
    pids=()
    root=()

    # ---------- Color ---------------------------------------------------------

    local RESET="" BOLD="" DIM=""
    local RED="" GREEN="" YELLOW="" BLUE="" CYAN=""

    if [[ -t 1 && "${NO_COLOR:-0}" != 1 ]] &&
       command -v tput >/dev/null 2>&1 &&
       [[ $(tput colors 2>/dev/null || printf 0) -ge 8 ]]; then
        RESET=$(tput sgr0)
        BOLD=$(tput bold)
        DIM=$(tput dim)
        RED=$(tput setaf 1)
        GREEN=$(tput setaf 2)
        YELLOW=$(tput setaf 3)
        BLUE=$(tput setaf 4)
        CYAN=$(tput setaf 6)
    fi

    # Divider line: built with string replacement, not tr (tr breaks UTF-8).
    printf -v rule '%*s' "$width" ''
    rule=${rule// /─}

    # ---------- Formatting helpers -------------------------------------------

    _ep_title() {
        printf '\n%s%s%s\n  %s\n%s%s\n' \
            "$BOLD" "$CYAN" "$rule" "$1" "$rule" "$RESET"
    }

    _ep_section() {
        printf '\n%s%s%s%s\n' "$BOLD" "$BLUE" "$1" "$RESET"
    }

    _ep_row() {
        local label="$1"
        shift
        printf '  %s%-20s%s %s\n' "$DIM" "$label" "$RESET" "${*:-unknown}"
    }

    _ep_state() {
        case "$1" in
            active|running|healthy)
                printf '%s%s%s' "$GREEN" "$1" "$RESET" ;;
            failed|dead|exited|unhealthy)
                printf '%s%s%s' "$RED" "$1" "$RESET" ;;
            activating|deactivating|starting|restarting)
                printf '%s%s%s' "$YELLOW" "$1" "$RESET" ;;
            *)
                printf '%s' "${1:-unknown}" ;;
        esac
    }

    _ep_cleanup() {
        unset -f _ep_title _ep_section _ep_row _ep_state _ep_cleanup
    }

    # ---------- Validation ----------------------------------------------------

    if [[ ! "$port" =~ ^[0-9]+$ ]] ||
       (( 10#$port < 1 || 10#$port > 65535 )); then
        printf '%sUsage:%s explain_port <port 1-65535>\n' \
            "$YELLOW" "$RESET" >&2
        _ep_cleanup
        return 2
    fi

    if ! command -v ss >/dev/null 2>&1; then
        printf "%sexplain_port:%s 'ss' is required (package: iproute2).\n" \
            "$RED" "$RESET" >&2
        _ep_cleanup
        return 1
    fi

    # Use sudo only if it is already unlocked, so this never stops to ask
    # for a password. Run "sudo -v" first to see other users' processes.
    if (( EUID != 0 )) &&
       command -v sudo >/dev/null 2>&1 &&
       sudo -n true 2>/dev/null; then
        root=(sudo -n)
    fi

    # The ss filter matches the port exactly, so 80 never matches 8080.
    sockets=$("${root[@]}" ss -H -lntup "sport = :$port" 2>/dev/null)

    _ep_title "PORT $port"

    if [[ -z "$sockets" ]]; then
        printf '\n  %s●%s Nothing is listening on TCP or UDP port %s.\n\n' \
            "$YELLOW" "$RESET" "$port"
        _ep_cleanup
        return 1
    fi

    # ---------- Listener table ------------------------------------------------

    _ep_section "LISTENERS"

    printf '  %s%-7s %-11s %-30s %-16s %-8s%s\n' \
        "$BOLD" "PROTO" "STATE" "LOCAL ADDRESS" "PROCESS" "PID" "$RESET"
    printf '  %s %s %s %s %s\n' \
        "───────" "───────────" "──────────────────────────────" \
        "────────────────" "────────"

    awk '
        {
            process = "-"; pid = "-"
            if (match($0, /"[^"]+"/))
                process = substr($0, RSTART + 1, RLENGTH - 2)
            if (match($0, /pid=[0-9]+/))
                pid = substr($0, RSTART + 4, RLENGTH - 4)
            printf "  %-7s %-11s %-30s %-16.16s %-8s\n", $1, $2, $5, process, pid
        }
    ' <<< "$sockets"

    # Unique PIDs (plain read loop: mapfile does not exist in zsh).
    while IFS= read -r pid; do
        [[ -n "$pid" ]] && pids+=("$pid")
    done < <(grep -oE 'pid=[0-9]+' <<< "$sockets" | cut -d= -f2 | sort -nu)

    if (( ${#pids[@]} == 0 )); then
        printf '\n  %sProcess details are hidden%s (owned by another user).\n' \
            "$YELLOW" "$RESET"
        printf '  Unlock sudo, then run it again:\n'
        printf '    sudo -v && explain_port %s\n\n' "$port"
        _ep_cleanup
        return 0
    fi

    # ---------- Process details ----------------------------------------------

    for pid in "${pids[@]}"; do
        [[ -d "/proc/$pid" ]] || continue

        user=$("${root[@]}" ps -o user= -p "$pid" 2>/dev/null | awk '{$1=$1; print}')
        comm=$("${root[@]}" ps -o comm= -p "$pid" 2>/dev/null | awk '{$1=$1; print}')
        args=$("${root[@]}" ps -o args= -p "$pid" 2>/dev/null | awk '{$1=$1; print}')
        exe=$("${root[@]}" readlink -f "/proc/$pid/exe" 2>/dev/null)
        cwd=$("${root[@]}" readlink -f "/proc/$pid/cwd" 2>/dev/null)

        ppid="" age="" cpu="" mem=""
        read -r ppid age cpu mem < <(
            "${root[@]}" ps -o ppid=,etime=,%cpu=,%mem= -p "$pid" 2>/dev/null |
                awk '{$1=$1; print}'
        )

        parent=""
        [[ -n "$ppid" ]] && parent=$(
            "${root[@]}" ps -o args= -p "$ppid" 2>/dev/null | awk '{$1=$1; print}'
        )

        cgroup=$("${root[@]}" cat "/proc/$pid/cgroup" 2>/dev/null)
        namespace=$("${root[@]}" readlink "/proc/$pid/ns/net" 2>/dev/null)
        open_files=$(
            "${root[@]}" find "/proc/$pid/fd" -mindepth 1 -maxdepth 1 2>/dev/null |
                wc -l | tr -d ' '
        )

        unit=$(
            grep -oE '[^/]+\.(service|scope)' <<< "$cgroup" |
                grep -vE '^init\.scope$' |
                tail -n 1
        )

        unit_state="" unit_description="" unit_main_pid=""
        if [[ -n "$unit" ]] && command -v systemctl >/dev/null 2>&1; then
            unit_state=$(systemctl is-active "$unit" 2>/dev/null)
            unit_description=$(systemctl show "$unit" --property=Description --value 2>/dev/null)
            unit_main_pid=$(systemctl show "$unit" --property=MainPID --value 2>/dev/null)
        fi

        _ep_title "PROCESS $pid · ${comm:-unknown}"

        _ep_section "PROCESS"
        _ep_row "PID" "$pid"
        _ep_row "User" "${user:-unavailable}"
        _ep_row "Command" "${args:-unavailable}"
        _ep_row "Executable" "${exe:-unavailable}"
        _ep_row "Working directory" "${cwd:-unavailable}"
        _ep_row "Running time" "${age:-unavailable}"
        _ep_row "CPU / memory" "${cpu:-?}% CPU · ${mem:-?}% memory"
        _ep_row "Open files" "${open_files:-unavailable}"
        _ep_row "Network namespace" "${namespace:-unavailable}"

        _ep_section "PARENT"
        _ep_row "Parent PID" "${ppid:-unavailable}"
        _ep_row "Parent command" "${parent:-unavailable}"

        if command -v pstree >/dev/null 2>&1; then
            printf '\n'
            "${root[@]}" pstree -aps "$pid" 2>/dev/null | sed 's/^/  /'
        fi

        _ep_section "SOCKETS"
        awk -v wanted="pid=$pid," '
            index($0, wanted) {
                key = $1 " " $2 " " $5
                if (!seen[key]++) printf "  %-7s %-11s %s\n", $1, $2, $5
            }
        ' <<< "$sockets"

        _ep_section "SYSTEMD"
        if [[ -n "$unit" ]]; then
            _ep_row "Unit" "$unit"
            printf '  %s%-20s%s ' "$DIM" "Status" "$RESET"
            _ep_state "${unit_state:-unknown}"
            printf '\n'
            _ep_row "Description" "${unit_description:-unavailable}"
            _ep_row "Main PID" "${unit_main_pid:-unavailable}"
        else
            _ep_row "Unit" "none detected"
        fi
        _ep_row "Cgroup" "$(awk -F: 'NR == 1 {print $3}' <<< "$cgroup")"

        # ---------- Container detection ---------------------------------------

        container_id=$(
            sed -nE 's#.*(/docker/|docker-|libpod-)([0-9a-f]{12,64})(\.scope)?.*#\2#p' \
                <<< "$cgroup" | head -n 1
        )

        runtime="" container_name="" container_image=""
        container_status="" container_health="" compose_service=""

        if [[ -n "$container_id" ]]; then
            if command -v docker >/dev/null 2>&1 &&
               "${root[@]}" docker inspect "$container_id" >/dev/null 2>&1; then
                runtime="Docker"
                container_name=$("${root[@]}" docker inspect --format '{{.Name}}' "$container_id" 2>/dev/null)
                container_name="${container_name#/}"
                container_image=$("${root[@]}" docker inspect --format '{{.Config.Image}}' "$container_id" 2>/dev/null)
                container_status=$("${root[@]}" docker inspect --format '{{.State.Status}}' "$container_id" 2>/dev/null)
                container_health=$("${root[@]}" docker inspect \
                    --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}not configured{{end}}' \
                    "$container_id" 2>/dev/null)
                compose_service=$("${root[@]}" docker inspect \
                    --format '{{index .Config.Labels "com.docker.compose.service"}}' \
                    "$container_id" 2>/dev/null)
            elif command -v podman >/dev/null 2>&1 &&
                 "${root[@]}" podman inspect "$container_id" >/dev/null 2>&1; then
                runtime="Podman"
                container_name=$("${root[@]}" podman inspect --format '{{.Name}}' "$container_id" 2>/dev/null)
                container_image=$("${root[@]}" podman inspect --format '{{.ImageName}}' "$container_id" 2>/dev/null)
                container_status=$("${root[@]}" podman inspect --format '{{.State.Status}}' "$container_id" 2>/dev/null)
            fi
        fi

        _ep_section "CONTAINER"
        if [[ -n "$container_id" ]]; then
            _ep_row "Runtime" "${runtime:-unknown}"
            _ep_row "Container" "${container_name:-$container_id}"
            _ep_row "Container ID" "${container_id:0:12}"
            _ep_row "Image" "${container_image:-unavailable}"
            printf '  %s%-20s%s ' "$DIM" "Status" "$RESET"
            _ep_state "${container_status:-unknown}"
            printf '\n'
            if [[ -n "$container_health" ]]; then
                printf '  %s%-20s%s ' "$DIM" "Health" "$RESET"
                _ep_state "$container_health"
                printf '\n'
            fi
            [[ -n "$compose_service" ]] && _ep_row "Compose service" "$compose_service"
        else
            _ep_row "Container" "none detected"
        fi

        # ---------- Useful commands -------------------------------------------

        _ep_section "USEFUL COMMANDS"
        printf '  ps -fp %s\n' "$pid"
        printf '  sudo lsof -nP -p %s\n' "$pid"
        printf '  sudo strace -f -p %s\n' "$pid"

        if [[ "$unit" == *.service ]]; then
            printf '  systemctl status %s\n' "$unit"
            printf '  journalctl -u %s -f\n' "$unit"
        fi

        if [[ "$runtime" == "Docker" ]]; then
            printf '  docker logs --tail 100 -f %s\n' "${container_name:-$container_id}"
        elif [[ "$runtime" == "Podman" ]]; then
            printf '  podman logs --tail 100 -f %s\n' "${container_name:-$container_id}"
        fi
    done

    printf '\n'
    _ep_cleanup
}

# check_port: left unchanged on purpose (no-arg behavior lists busy ports).
check_port() {
    # No args: list all busy (listening) ports
    if [[ $# -eq 0 ]]; then
        echo "Listening ports (TCP/UDP):"
        sudo ss -tulnpH 2>/dev/null | awk '{printf "%-6s %-28s %s\n", $1, $5, $7}' | sort -u
        return 0
    fi

    local port out any_closed=0

    for port in "$@"; do
        # matches the port exactly, so 80 won't match 8080
        out=$(sudo ss -tulnpH 2>/dev/null | awk -v p=":$port" '$5 ~ p"$"')

        if [[ -n "$out" ]]; then
            echo "Port $port is OPEN"
            echo "$out"
        else
            echo "Port $port is CLOSED"
            any_closed=1
        fi
        echo "---"
    done

    return $any_closed
}
alias cport='check_port'

# scan_port [port | START-END] ...
#   Report which local ports are BUSY (listening) and which are FREE.
scan_port() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "scan_port" "Show which ports are BUSY (with process) and which are FREE. No args = 1-10000." \
      "scan_port [port | START-END] ..." \
      "scan_port                  # ports 1-10000" \
      "scan_port 3000 8080 5432   # specific ports" \
      "scan_port 3000-3010        # a range" \
      "scan_port 80 443 8000-8100 # mix of both"
    return 0
  fi
  local ports="" s busy
  [ $# -eq 0 ] && set -- 1-10000

  for s in "$@"; do
    case "$s" in
      *[!0-9-]*|""|-*|*-)
        echo "scan_port: invalid port or range '$s'" >&2; return 1 ;;
      *-*) ports+=$'\n'"$(seq "${s%-*}" "${s#*-}")" ;;
      *)   ports+=$'\n'"$s" ;;
    esac
  done
  ports=$(printf '%s\n' "$ports" | sed '/^$/d' | sort -nu)

  # Listening TCP/UDP sockets: "port proto process"
  busy=$(sudo ss -Hltunp 2>/dev/null | awk '{
      n = split($5, a, ":"); port = a[n]; proc = "-"
      if (match($0, /users:\(\("[^"]*"/)) proc = substr($0, RSTART+9, RLENGTH-10)
      print port, $1, proc }' | sort -n -u)

  printf '%s\n' "$ports" | awk -v busy="$busy" '
    BEGIN {
      R = "\033[1;31m"; G = "\033[1;32m"; C = "\033[1;36m"; D = "\033[2m"; Z = "\033[0m"
      n = split(busy, L, "\n")
      for (i = 1; i <= n; i++) {
        split(L[i], f, " "); if (f[1] == "") continue
        if (f[1] in proto) { if (index(proto[f[1]], f[2]) == 0) proto[f[1]] = proto[f[1]] "," f[2] }
        else { proto[f[1]] = f[2]; proc[f[1]] = f[3] }
      }
    }
    function flush() {
      if (start == "") return
      free = free (free == "" ? "" : ", ") (start == prev ? start : start "-" prev)
      start = ""
    }
    {
      p = $1; total++
      if (p in proto) {
        flush(); nb++
        brow = brow sprintf("  %s%-8s%s %-10s %s\n", R, p, Z, proto[p], proc[p])
      } else {
        nf++
        if (start != "" && p == prev + 1) { prev = p }
        else { flush(); start = p; prev = p }
      }
    }
    END {
      flush()
      printf "\n%sScanned %d port(s): %s%d busy%s, %s%d free%s\n", C, total, R, nb, C, G, nf, Z
      if (nb) {
        printf "\n%sBUSY%s\n", R, Z
        printf "  %s%-8s %-10s %s%s\n", D, "PORT", "PROTO", "PROCESS", Z
        printf "%s", brow
      }
      if (nf) {
        printf "\n%sFREE%s\n  %s\n", G, Z, free
      }
      print ""
    }'
}

# ssh_port_forward <local_port:remote_port> <user@host>
ssh_port_forward() {
  local mapping="$1"
  local target="$2"

  if [[ -z "$mapping" || -z "$target" || "$mapping" == -h || "$mapping" == --help ]]; then
    _usage "ssh_port_forward" "Forward a local port to a port on the remote host (foreground, Ctrl+C stops)." \
      "ssh_port_forward <local_port:remote_port> <user@host>" \
      "ssh_port_forward 8080:8080 m@5.161.157.120" \
      "ssh_port_forward 5433:5432 root@db.example.com  # local 5433 -> remote postgres"
    return 1
  fi

  local local_port="${mapping%%:*}"
  local remote_port="${mapping##*:}"

  echo "forwarding localhost:$local_port → $target:$remote_port"
  ssh -L "${local_port}:localhost:${remote_port}" "$target" -N
}

# --- Processes ----------------------------------------------------------------

# smart_kill [-f] <name|:port>   stop a process (and its children) by name or port
smart_kill() {
  if [[ -z "$1" || "$1" == -h || "$1" == --help ]]; then
    _usage "smart_kill" "Stop a process and its children by name, or whatever listens on :port." \
      "smart_kill [-f] <name|:port>" \
      "smart_kill php          # SIGTERM, then SIGKILL stragglers" \
      "smart_kill -f node      # SIGKILL right away" \
      "smart_kill :5050        # only whatever is on port 5050" \
      "smart_kill -f :5050     # force-kill the port holder"
    return 1
  fi
  local force=0 target= line pid pt out
  while [[ $# -gt 0 ]]; do
    case $1 in -f|-9|--force) force=1 ;; *) target=$1 ;; esac
    shift
  done
  if [[ -z $target ]]; then
    echo "usage: smart_kill [-f] <name|:port>"
    return 1
  fi

  local -a roots=() pids=() ports=()

  # --- find root PIDs ---
  if [[ $target == :* || $target =~ ^[0-9]+$ ]]; then
    while IFS= read -r line; do [[ -n $line ]] && roots+=("$line"); done \
      < <(lsof -t -nP -iTCP:"${target#:}" -sTCP:LISTEN 2>/dev/null)
  else
    while IFS= read -r line; do [[ -n $line ]] && roots+=("$line"); done \
      < <({ pgrep -x "$target"; pgrep -f "^(\S*/)?$target(\s|\$)"; } 2>/dev/null)
  fi

  # --- add children recursively, dedupe, skip this shell ---
  _sk_tree() {
    local p c
    for p in "$@"; do
      echo "$p"
      while IFS= read -r c; do [[ -n $c ]] && _sk_tree "$c"; done < <(pgrep -P "$p" 2>/dev/null)
    done
  }
  if ((${#roots[@]})); then
    while IFS= read -r line; do
      [[ -n $line && $line != "$$" ]] && pids+=("$line")
    done < <(_sk_tree "${roots[@]}" | sort -un)
  fi
  unset -f _sk_tree

  if ((${#pids[@]} == 0)); then
    echo "smart_kill: nothing found for '$target'"
    return 0
  fi

  # --- show what we found + ports ---
  printf '%-8s %-16s %s\n' PID NAME PORTS
  for pid in "${pids[@]}"; do
    out=$(lsof -a -p "$pid" -nP -iTCP -sTCP:LISTEN -Fn 2>/dev/null | sed -n 's/^n.*:\([0-9]*\)$/\1/p' | sort -u | tr '\n' ' ')
    for pt in ${=out}; do ports+=("$pt"); done
    printf '%-8s %-16s %s\n' "$pid" "$(ps -o comm= -p "$pid")" "${out:--}"
  done

  # --- kill ---
  if ((force)); then
    kill -KILL "${pids[@]}" 2>/dev/null
  else
    kill -TERM "${pids[@]}" 2>/dev/null
    sleep 1
    local -a alive=()
    for pid in "${pids[@]}"; do kill -0 "$pid" 2>/dev/null && alive+=("$pid"); done
    if ((${#alive[@]})); then
      echo "force-killing stragglers: ${alive[*]}"
      kill -KILL "${alive[@]}" 2>/dev/null
    fi
  fi
  sleep 0.3

  # --- make sure ports are free; force-kill any remaining holder ---
  local rc=0 holders
  if ((${#ports[@]})); then
    for pt in $(printf '%s\n' "${ports[@]}" | sort -un); do
      holders=$(lsof -t -nP -iTCP:"$pt" -sTCP:LISTEN 2>/dev/null | tr '\n' ' ')
      if [[ -n $holders ]]; then
        echo "port $pt still held by: $holders -> force-killing"
        kill -KILL ${=holders} 2>/dev/null
        sleep 0.3
      fi
      if lsof -t -nP -iTCP:"$pt" -sTCP:LISTEN >/dev/null 2>&1; then
        echo "port $pt STILL in use (try sudo)"; rc=1
      else
        echo "port $pt freed"
      fi
    done
  fi
  echo "killed ${#pids[@]} process(es)"
  return $rc
}

alias skill='smart_kill'
alias kill_process='smart_kill'

# find_process <name>   list processes whose command line matches a name
find_process() {
    if [ -z "$1" ] || [ "$1" = -h ] || [ "$1" = --help ]; then
        _usage "find_process" "List running processes whose command line contains the name." \
          "find_process <process_name>" \
          "find_process v2rayN" \
          "find_process node"
        return 1
    fi
    local process_name="$1"
    local results=$(ps aux | grep "$process_name" | grep -v grep)
    if [ -z "$results" ]; then
        echo "No processes found matching: $process_name"
        return 0
    fi
    echo "Processes matching '$process_name':"
    echo ""
    ps aux | grep "$process_name" | grep -v grep
    echo ""
    local count=$(echo "$results" | wc -l)
    echo "Found $count process(es)"
}


# ==============================================================================
# PACKAGE MANAGER UNLOCK HELPERS
#    Use when apt / dnf / pacman is stuck on a lock or half-finished state.
#    Paste-safe: no "set -e" and no "exit" (they use "return").
# ==============================================================================

# kill_apt   free apt/dpkg locks and repair a half-finished install (Debian/Ubuntu)
kill_apt() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "kill_apt" "Stop apt/dpkg processes, remove stale locks and repair dpkg. Use when apt is stuck." \
      "kill_apt" \
      "kill_apt"
    return 0
  fi
  local SUDO=""
  [ "$(id -u)" -ne 0 ] && SUDO="sudo"

  local locks=(
    /var/lib/dpkg/lock-frontend
    /var/lib/dpkg/lock
    /var/lib/apt/lists/lock
    /var/cache/apt/archives/lock
  )
  local procs='apt|apt-get|aptitude|dpkg|unattended-upgr|apt.systemd.dai|apt-daily|packagekitd|aptd|update-manager|synaptic|gnome-software'

  _kill_apt_held() {
    local f
    for f in "${locks[@]}"; do
      [ -e "$f" ] || continue
      if command -v fuser >/dev/null 2>&1; then
        $SUDO fuser "$f" >/dev/null 2>&1 && return 0
      fi
    done
    $SUDO pgrep -x "($procs)" >/dev/null 2>&1 && return 0
    return 1
  }

  echo "[kill_apt] Stopping apt-related services..."
  $SUDO systemctl stop unattended-upgrades apt-daily.service apt-daily-upgrade.service packagekit 2>/dev/null

  echo "[kill_apt] Killing apt/dpkg processes..."
  $SUDO pkill -9 -x "($procs)" 2>/dev/null
  if command -v fuser >/dev/null 2>&1; then
    local f
    for f in "${locks[@]}"; do
      [ -e "$f" ] && $SUDO fuser -k -9 "$f" >/dev/null 2>&1
    done
  fi

  local i=0
  while _kill_apt_held && [ "$i" -lt 15 ]; do sleep 1; i=$((i + 1)); done

  if _kill_apt_held; then
    echo "[kill_apt] Something still holds the lock. Inspect with: ps aux | grep -E 'apt|dpkg'"
    unset -f _kill_apt_held
    return 1
  fi

  echo "[kill_apt] Removing stale lock files (nothing holds them)..."
  $SUDO rm -f "${locks[@]}"

  echo "[kill_apt] Clearing partial downloads..."
  $SUDO rm -rf /var/lib/apt/lists/partial/* 2>/dev/null

  echo "[kill_apt] Repairing dpkg state..."
  $SUDO dpkg --configure -a
  $SUDO apt-get -o DPkg::Lock::Timeout=60 -f install -y

  unset -f _kill_apt_held
  echo "[kill_apt] apt is free."
}

# kill_dnf   free dnf/rpm locks and rebuild the rpm database (Fedora/RHEL)
kill_dnf() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "kill_dnf" "Stop dnf/rpm processes, remove stale locks, rebuild the rpm db and clean the cache." \
      "kill_dnf" \
      "kill_dnf"
    return 0
  fi
  local SUDO=""
  [ "$(id -u)" -ne 0 ] && SUDO="sudo"

  local locks=(
    /var/run/dnf.pid
    /var/run/yum.pid
    /var/lib/rpm/.rpm.lock
    /var/lib/rpm/.dbenv.lock
  )
  local procs='dnf|dnf5|dnf-3|yum|rpm|dnf-automatic|packagekitd|dnfdaemon-syste|dnfdaemon-serve|gnome-software'

  _kill_dnf_held() {
    local f
    for f in "${locks[@]}"; do
      [ -e "$f" ] || continue
      if command -v fuser >/dev/null 2>&1; then
        $SUDO fuser "$f" >/dev/null 2>&1 && return 0
      fi
    done
    $SUDO pgrep -x "($procs)" >/dev/null 2>&1 && return 0
    return 1
  }

  echo "[kill_dnf] Stopping dnf-related services..."
  $SUDO systemctl stop dnf-makecache.service dnf-automatic.service dnf-automatic-install.service \
    dnf-automatic-download.service dnf-automatic-notifyonly.service dnfdaemon.service packagekit 2>/dev/null

  echo "[kill_dnf] Killing dnf/rpm processes..."
  $SUDO pkill -9 -x "($procs)" 2>/dev/null
  if command -v fuser >/dev/null 2>&1; then
    local f
    for f in "${locks[@]}"; do
      [ -e "$f" ] && $SUDO fuser -k -9 "$f" >/dev/null 2>&1
    done
  fi

  local i=0
  while _kill_dnf_held && [ "$i" -lt 15 ]; do sleep 1; i=$((i + 1)); done

  if _kill_dnf_held; then
    echo "[kill_dnf] Something still holds the lock. Inspect with: ps aux | grep -E 'dnf|yum|rpm'"
    unset -f _kill_dnf_held
    return 1
  fi

  echo "[kill_dnf] Removing stale lock files (nothing holds them)..."
  $SUDO rm -f "${locks[@]}"
  $SUDO rm -f /var/lib/rpm/__db.* 2>/dev/null

  echo "[kill_dnf] Rebuilding rpm database..."
  $SUDO rpm --rebuilddb

  echo "[kill_dnf] Cleaning dnf cache..."
  $SUDO dnf clean all

  unset -f _kill_dnf_held
  echo "[kill_dnf] dnf is free."
}

# kill_pacman   free pacman locks and clear partial downloads (Arch)
kill_pacman() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "kill_pacman" "Stop pacman/AUR-helper processes, remove the db lock and partial downloads." \
      "kill_pacman" \
      "kill_pacman"
    return 0
  fi
  local SUDO=""
  [ "$(id -u)" -ne 0 ] && SUDO="sudo"

  local lock=/var/lib/pacman/db.lck
  local procs='pacman|yay|paru|pamac|pamac-daemon|pamac-manager|pamac-tray|pamac-tray-appi|octopi|packagekitd|gnome-software|discover'

  _kill_pacman_held() {
    if [ -e "$lock" ] && command -v fuser >/dev/null 2>&1; then
      $SUDO fuser "$lock" >/dev/null 2>&1 && return 0
    fi
    $SUDO pgrep -x "($procs)" >/dev/null 2>&1 && return 0
    return 1
  }

  echo "[kill_pacman] Stopping package-manager services..."
  $SUDO systemctl stop pamac-daemon packagekit 2>/dev/null

  echo "[kill_pacman] Killing pacman/pamac/AUR-helper processes..."
  $SUDO pkill -9 -x "($procs)" 2>/dev/null
  if [ -e "$lock" ] && command -v fuser >/dev/null 2>&1; then
    $SUDO fuser -k -9 "$lock" >/dev/null 2>&1
  fi

  local i=0
  while _kill_pacman_held && [ "$i" -lt 15 ]; do sleep 1; i=$((i + 1)); done

  if _kill_pacman_held; then
    echo "[kill_pacman] Something still holds the lock. Inspect with: ps aux | grep -E 'pacman|pamac|yay|paru'"
    unset -f _kill_pacman_held
    return 1
  fi

  echo "[kill_pacman] Removing stale lock (nothing holds it)..."
  $SUDO rm -f "$lock"

  echo "[kill_pacman] Clearing partial downloads..."
  $SUDO rm -rf /var/cache/pacman/pkg/download-* 2>/dev/null
  $SUDO find /var/cache/pacman/pkg -name '*.part' -delete 2>/dev/null

  unset -f _kill_pacman_held
  echo "[kill_pacman] pacman is free."
}


# ==============================================================================
# PROXY & SSH TUNNELS
# ==============================================================================

# --- Internal helpers ---------------------------------------------------------

_set_no_proxy() {
  local base="${NO_PROXY:-$no_proxy}" item
  for item in localhost 127.0.0.1 ::1; do
    case ",$base," in
      *",$item,"*) ;;
      *) base="${base:+$base,}$item" ;;
    esac
  done
  export NO_PROXY="$base" no_proxy="$base"
}

_clear_proxy_vars() {
  unset ALL_PROXY all_proxy \
        HTTP_PROXY http_proxy \
        HTTPS_PROXY https_proxy \
        FTP_PROXY ftp_proxy
  _set_no_proxy
}

# Export proxy URLs in both upper and lower case.
# Usage: _export_proxy_vars <http_url> <https_url> <all_url>
_export_proxy_vars() {
  export HTTP_PROXY="$1"  http_proxy="$1" \
         HTTPS_PROXY="$2" https_proxy="$2" \
         ALL_PROXY="$3"   all_proxy="$3"
  _set_no_proxy
}

# ssh wrapper: terminals like ghostty advertise a TERM that remote hosts don't know
function ssh() {
    if [[ "$TERM" == "xterm-ghostty" ]]; then
        TERM=xterm-256color command ssh "$@"
    else
        command ssh "$@"
    fi
}

# --- SSH-based tunnels --------------------------------------------------------

# set_ssh_terminal user@host [port]   route THIS terminal through an SSH SOCKS tunnel
set_ssh_terminal() {
  local target="$1"
  local port="${2:-10810}"
  local url="socks5h://127.0.0.1:$port"
  local sock="$HOME/.ssh/proxy-${target//[^a-zA-Z0-9]/_}.sock"

  if [[ -z "$target" || "$target" == -h || "$target" == --help || "$target" != *@* ]]; then
    _usage "set_ssh_terminal" "Route THIS terminal through an SSH SOCKS tunnel (default local port 10810)." \
      "set_ssh_terminal user@host [port]" \
      "set_ssh_terminal root@45.38.23.244         # default port 10810" \
      "set_ssh_terminal root@45.38.23.244 10811   # custom local port" \
      "unset_ssh                                  # stop it (or: unset_proxy)"
    return 1
  fi

  if ! ssh -S "$sock" -O check "$target" 2>/dev/null; then
    ssh -fN -D "127.0.0.1:$port" \
      -M -S "$sock" \
      -o ServerAliveInterval=30 \
      -o ServerAliveCountMax=3 \
      -o ExitOnForwardFailure=yes \
      "$target" || { echo "Failed to start tunnel"; return 1; }
  fi

  _export_proxy_vars "$url" "$url" "$url"

  echo "This terminal now goes through $target (socks5h://127.0.0.1:$port)"
}

# set_ssh_all user@host      Route the ENTIRE system through an SSH server
# set_ssh_all off            Stop it
set_ssh_all() {
  local target="$1"
  local pidfile="/tmp/set_ssh_all.pid"

  if [[ -z "$target" || "$target" == -h || "$target" == --help ]]; then
    _usage "set_ssh_all" "Route ALL system traffic through an SSH server (needs sshuttle and sudo)." \
      "set_ssh_all user@host   |   set_ssh_all off" \
      "set_ssh_all root@45.38.23.244" \
      "curl https://ifconfig.me     # should show the server's IP" \
      "set_ssh_all off"
    return 0
  fi

  if [[ "$target" == "off" || "$target" == "stop" ]]; then
    if sudo test -f "$pidfile"; then
      sudo kill "$(sudo cat "$pidfile")" 2>/dev/null
      sudo rm -f "$pidfile"
      echo "System-wide tunnel stopped"
    else
      echo "System-wide tunnel not running"
    fi
    return
  fi

  if [[ "$target" != *@* ]]; then
    _usage "set_ssh_all" "Route ALL system traffic through an SSH server." \
      "set_ssh_all user@host   |   set_ssh_all off"
    return 1
  fi

  if ! command -v sshuttle >/dev/null; then
    echo "sshuttle not installed. Install it with:"
    echo "  macOS:  brew install sshuttle"
    echo "  Debian/Ubuntu:  sudo apt install sshuttle"
    echo "  other:  pip install sshuttle"
    return 1
  fi

  if sudo test -f "$pidfile" && sudo kill -0 "$(sudo cat "$pidfile")" 2>/dev/null; then
    echo "Already running. Use: set_ssh_all off"
    return 1
  fi

  local host="${target#*@}"

  sudo sshuttle -D --pidfile="$pidfile" \
    -r "$target" 0.0.0.0/0 \
    --dns \
    -x "$host" \
    && echo "Entire system now routed through $target (stop with: set_ssh_all off)"
}

# set_ssh_port <port> user@host    SOCKS tunnel on a chosen local port
# set_ssh_port off <port>          Stop it
set_ssh_port() {
  local port="$1"
  local target="$2"
  local sock="$HOME/.ssh/sshport-${port}.sock"
  local url="socks5h://127.0.0.1:$port"

  if [[ -z "$port" || "$port" == -h || "$port" == --help ]]; then
    _usage "set_ssh_port" "Open a SOCKS5 tunnel on a local port and point this terminal at it." \
      "set_ssh_port <port> user@host   |   set_ssh_port off <port>" \
      "set_ssh_port 10808 root@45.38.23.244" \
      "set_ssh_port off 10808"
    return 0
  fi

  if [[ "$port" == "off" || "$port" == "stop" ]]; then
    local p="$2"
    sock="$HOME/.ssh/sshport-${p}.sock"
    _clear_proxy_vars
    ssh -S "$sock" -O exit dummy 2>/dev/null \
      && echo "Tunnel on port $p stopped, proxy vars cleared" \
      || echo "No tunnel on port $p, proxy vars cleared"
    return
  fi

  if [[ ! "$port" =~ ^[0-9]+$ || "$target" != *@* ]]; then
    _usage "set_ssh_port" "Open a SOCKS5 tunnel on a local port." \
      "set_ssh_port <port> user@host   |   set_ssh_port off <port>"
    return 1
  fi

  if ssh -S "$sock" -O check dummy 2>/dev/null; then
    echo "Tunnel already running on port $port"
  else
    ssh -fN -D "127.0.0.1:$port" \
      -M -S "$sock" \
      -o ServerAliveInterval=30 \
      -o ServerAliveCountMax=3 \
      -o ExitOnForwardFailure=yes \
      "$target" || { echo "Failed to start tunnel (is port $port in use?)"; return 1; }
  fi

  _export_proxy_vars "$url" "$url" "$url"

  echo "SOCKS5 on 127.0.0.1:$port via $target (this terminal is using it)"
}

# unset_ssh   close all SSH tunnels and clear proxy variables in this terminal
unset_ssh() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "unset_ssh" "Close every SSH SOCKS tunnel and the system-wide tunnel, and clear proxy vars." \
      "unset_ssh" \
      "unset_ssh"
    return 0
  fi
  local pidfile="/tmp/set_ssh_all.pid"
  local sock count=0

  if sudo test -f "$pidfile"; then
    sudo kill "$(sudo cat "$pidfile")" 2>/dev/null
    sudo rm -f "$pidfile"
    echo "Stopped system-wide tunnel (set_ssh_all)"
  fi

  while IFS= read -r sock; do
    [[ -n "$sock" ]] || continue
    if ssh -S "$sock" -O exit dummy 2>/dev/null; then
      echo "Closed tunnel: $(basename "$sock")"
      count=$((count + 1))
    fi
    rm -f "$sock"
  done < <(find "$HOME/.ssh" -maxdepth 1 \( -name 'sshport-*.sock' -o -name 'proxy-*.sock' \) 2>/dev/null)

  _clear_proxy_vars
  echo "Proxy env vars cleared in this terminal ($count SOCKS tunnel(s) closed)"
}

# set_ssh_proxy_jump <user1@vps1> <user2@vps2>
#   Route everything through vps2, reaching it via vps1 (double hop, sshuttle).
set_ssh_proxy_jump() {
    local vps1="$1"
    local vps2="$2"

    if [ -z "$vps1" ] || [ -z "$vps2" ] || [ "$vps1" = -h ] || [ "$vps1" = --help ]; then
        _usage "set_ssh_proxy_jump" "Route all traffic through vps2, reaching vps2 via vps1 (double hop, sshuttle)." \
          "set_ssh_proxy_jump <user1@vps1_ip> <user2@vps2_ip>" \
          "set_ssh_proxy_jump root@1.2.3.4 root@5.6.7.8"
        return 1
    fi

    local vps1_ip="${vps1##*@}"
    local vps2_ip="${vps2##*@}"

    sshuttle -r "$vps2" \
        --dns --to-ns 8.8.8.8 --to-ns 8.8.4.4 \
        --no-latency-control \
        --auto-hosts \
        --exclude "$vps1_ip" \
        --exclude "$vps2_ip" \
        --exclude 127.0.0.0/8 \
        --exclude 10.0.0.0/8 \
        --exclude 172.16.0.0/12 \
        --exclude 192.168.0.0/16 \
        --method=auto \
        -e "ssh -o Compression=no -o TCPKeepAlive=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=6 -o 'IPQoS=lowdelay throughput' -o Ciphers=chacha20-poly1305@openssh.com,aes128-gcm@openssh.com -o KexAlgorithms=curve25519-sha256 -o ProxyCommand='ssh -W %h:%p $vps1'" \
        0/0
}

# --- Terminal-only proxies (env vars) -----------------------------------------

# set_terminal_proxy_socks [host] <port>      or      <host:port>
#
# Also starts (or reuses) a local HTTP->SOCKS bridge via gost, because Bun
# (OpenCode's runtime) can't use socks:// proxies. Requires: gost, nc.
set_terminal_proxy_socks() {
    local default_host="127.0.0.1"
    local host="$default_host"
    local port
    local http_port="${OPENCODE_BRIDGE_PORT:-18118}"

    case "$#" in
        1)
            if [[ "$1" == -h || "$1" == --help ]]; then
                _usage "set_terminal_proxy_socks" "Send this terminal's traffic through a SOCKS5 proxy." \
                  "set_terminal_proxy_socks [host] <port>   or   <host:port>" \
                  "set_terminal_proxy_socks 1080" \
                  "set_terminal_proxy_socks 192.168.1.10 1080" \
                  "set_terminal_proxy_socks 127.0.0.1:1080"
                return 0
            fi
            if [[ "$1" == *:* ]]; then
                host="${1%:*}"
                port="${1##*:}"
            else
                port="$1"
            fi
            ;;
        2)
            host="$1"
            port="$2"
            ;;
        *)
            _usage "set_terminal_proxy_socks" "Send this terminal's traffic through a SOCKS5 proxy (default host $default_host)." \
              "set_terminal_proxy_socks [host] <port>   or   <host:port>" \
              "set_terminal_proxy_socks 1080" \
              "set_terminal_proxy_socks 192.168.1.10 1080" \
              "set_terminal_proxy_socks 127.0.0.1:1080"
            return 1
            ;;
    esac

    host="${host:-$default_host}"

    if [[ ! "$port" =~ ^[0-9]+$ ]] || (( port < 1 || port > 65535 )); then
        echo "Error: invalid port '$port'"
        return 1
    fi

    local url="socks5h://$host:$port"
    _export_proxy_vars "$url" "$url" "$url"
    echo "Terminal proxy set to $url"

    # --- HTTP bridge for OpenCode ---
    if ! command -v gost >/dev/null 2>&1; then
        echo "Warning: 'gost' not found, OpenCode won't be able to use the proxy."
        return 0
    fi

    local bridge="http://127.0.0.1:$http_port"
    local sig="gost -L $bridge -F socks5://$host:$port"

    if pgrep -f -- "$sig" >/dev/null 2>&1 && nc -z 127.0.0.1 "$http_port" 2>/dev/null; then
        # Same upstream already bridged (this tab or another): reuse it
        echo "OpenCode HTTP bridge already running: $bridge"
    else
        # Missing or pointing at a different SOCKS upstream: restart it
        pkill -f -- "gost -L $bridge" 2>/dev/null
        sleep 0.5
        if nc -z 127.0.0.1 "$http_port" 2>/dev/null; then
            echo "Error: port $http_port is used by something else. Set OPENCODE_BRIDGE_PORT to another port."
            return 1
        fi
        gost -L "$bridge" -F "socks5://$host:$port" >/dev/null 2>&1 &!
        sleep 0.3
        echo "OpenCode HTTP bridge started: $bridge"
    fi

    export OPENCODE_HTTP_PROXY="$bridge"
}

# proxy_test <host> <port> [url]
#   Test a proxy by trying each scheme and reporting HTTP status and time.
#   For the first scheme that works, also prints the exit IP the proxy gives you.
proxy_test() {
  if [[ -z "$1" || -z "$2" || "$1" == -h || "$1" == --help ]]; then
    _usage "proxy_test" "Try http, socks5h, socks5 and socks4a against a URL through a proxy; show status, time and exit IP." \
      "proxy_test <host> <port> [url]" \
      "proxy_test 127.0.0.1 10809" \
      "proxy_test 127.0.0.1 10808 https://example.com"
    return 1
  fi

  local host="$1" port="$2" url="${3:-https://www.google.com}"
  local scheme out code time first_ok="" ip

  if [[ ! "$port" =~ ^[0-9]+$ ]] || (( port < 1 || port > 65535 )); then
    echo "proxy_test: invalid port '$port'" >&2
    return 1
  fi

  echo "Testing proxy $host:$port -> $url"
  printf '%-10s %-6s %-8s %s\n' SCHEME CODE TIME RESULT
  printf '%-10s %-6s %-8s %s\n' ------ ---- ---- ------

  for scheme in http socks5h socks5 socks4a; do
    out=$(curl -s -o /dev/null -m 8 -x "$scheme://$host:$port" \
            -w '%{http_code} %{time_total}' "$url" 2>/dev/null)
    code="${out%% *}"
    time="${out##* }"

    if [[ -n "$code" && "$code" != "000" ]]; then
      printf '%-10s %-6s %-7ss %s\n' "$scheme" "$code" "$time" "OK"
      [[ -z "$first_ok" ]] && first_ok="$scheme"
    else
      printf '%-10s %-6s %-8s %s\n' "$scheme" "-" "-" "FAIL"
    fi
  done

  if [[ -z "$first_ok" ]]; then
    echo
    echo "No scheme worked. Is the proxy running? Check: nc -zv $host $port"
    return 1
  fi

  ip=$(curl -s -m 8 -x "$first_ok://$host:$port" https://api.ipify.org 2>/dev/null)
  echo
  echo "Exit IP via $first_ok: ${ip:-unavailable}"
}

# unset_terminal_proxy_socks   stop the gost bridge and clear proxy variables
unset_terminal_proxy_socks() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "unset_terminal_proxy_socks" "Stop the OpenCode HTTP bridge (gost) and clear proxy variables." \
          "unset_terminal_proxy_socks" \
          "unset_terminal_proxy_socks"
        return 0
    fi
    pkill -f -- "gost -L http://127.0.0.1:${OPENCODE_BRIDGE_PORT:-18118}" 2>/dev/null
    unset OPENCODE_HTTP_PROXY
    unset ALL_PROXY all_proxy HTTP_PROXY http_proxy HTTPS_PROXY https_proxy
    echo "Terminal proxy cleared"
}

# Wrapper: OpenCode gets the HTTP bridge; the rest of the terminal keeps SOCKS.
# Runs in a subshell so the exports don't leak into your session.
opencode() {
    if [[ -n "$OPENCODE_HTTP_PROXY" ]]; then
        (
            unset ALL_PROXY all_proxy
            export HTTP_PROXY="$OPENCODE_HTTP_PROXY" HTTPS_PROXY="$OPENCODE_HTTP_PROXY"
            export http_proxy="$OPENCODE_HTTP_PROXY" https_proxy="$OPENCODE_HTTP_PROXY"
            export NO_PROXY="localhost,127.0.0.1,::1" no_proxy="localhost,127.0.0.1,::1"
            command opencode "$@"
        )
    else
        command opencode "$@"
    fi
}

# set_terminal_proxy_http [host] <port>   (host defaults to 127.0.0.1)
set_terminal_proxy_http() {
    if [[ -z "$1" || "$1" == -h || "$1" == --help ]]; then
        _usage "set_terminal_proxy_http" "Send this terminal's HTTP/HTTPS traffic through an HTTP proxy (host defaults to 127.0.0.1)." \
          "set_terminal_proxy_http [host] <port>" \
          "set_terminal_proxy_http 7890" \
          "set_terminal_proxy_http 192.168.1.10 7890"
        return 0
    fi
    local host="127.0.0.1" port
    case "$#" in
        1) port="$1" ;;
        2) host="$1"; port="$2" ;;
        *) _usage "set_terminal_proxy_http" "Send HTTP/HTTPS traffic through an HTTP proxy." \
             "set_terminal_proxy_http [host] <port>"
           return 1 ;;
    esac
    local url="http://$host:$port"
    _export_proxy_vars "$url" "$url" ""
    unset ALL_PROXY all_proxy
    echo "Terminal proxy set to $url"
}

# set_terminal_proxy_v2raya / v2rayn / hiddify / mhm: presets for local proxy apps
set_terminal_proxy_v2raya() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "set_terminal_proxy_v2raya" "Point this terminal at the local v2rayA proxy (HTTP 20171, SOCKS 20170)." \
          "set_terminal_proxy_v2raya" \
          "set_terminal_proxy_v2raya"
        return 0
    fi
    _export_proxy_vars "http://127.0.0.1:20171" "http://127.0.0.1:20171" "socks5h://127.0.0.1:20170"
}

set_terminal_proxy_v2rayn() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "set_terminal_proxy_v2rayn" "Point this terminal at the local v2rayN proxy (port 10808)." \
          "set_terminal_proxy_v2rayn" \
          "set_terminal_proxy_v2rayn"
        return 0
    fi
    _export_proxy_vars "http://127.0.0.1:10808" "http://127.0.0.1:10808" "socks5://127.0.0.1:10808"
}

set_terminal_proxy_hiddify() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "set_terminal_proxy_hiddify" "Point this terminal at the local Hiddify proxy (port 12334)." \
          "set_terminal_proxy_hiddify" \
          "set_terminal_proxy_hiddify"
        return 0
    fi
    _export_proxy_vars "http://127.0.0.1:12334" "http://127.0.0.1:12334" "socks5://127.0.0.1:12334"
}

set_terminal_proxy_mhm() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "set_terminal_proxy_mhm" "Point this terminal at the local MHM SOCKS proxy (port 8085)." \
          "set_terminal_proxy_mhm" \
          "set_terminal_proxy_mhm"
        return 0
    fi
    _export_proxy_vars "socks5://127.0.0.1:8085" "socks5://127.0.0.1:8085" "socks5://127.0.0.1:8085"
}

# unset_terminal_proxy   clear proxy variables in this terminal
unset_terminal_proxy() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "unset_terminal_proxy" "Clear all proxy environment variables in this terminal." \
      "unset_terminal_proxy" \
      "unset_terminal_proxy"
    return 0
  fi
  _clear_proxy_vars
  echo "Terminal proxy variables cleared (NO_PROXY=$NO_PROXY)"
}

# unset_proxy   clear everything: SSH tunnels, system tunnel, proxy variables
unset_proxy() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "unset_proxy" "Clear SSH tunnels, the system-wide tunnel and proxy variables." \
      "unset_proxy" \
      "unset_proxy"
    return 0
  fi
  unset_ssh
  unset_terminal_proxy
  echo "Everything cleared: SSH tunnels, system-wide tunnel, and terminal proxy variables"
}

# --- SSH / apps through a local proxy -----------------------------------------

# ssh_proxy_v2rayn <user@host>   ssh through the local v2rayN SOCKS proxy
function ssh_proxy_v2rayn() {
    if [[ -z "$1" || "$1" == -h || "$1" == --help ]]; then
        _usage "ssh_proxy_v2rayn" "SSH to a host through the local v2rayN proxy (port 10808)." \
          "ssh_proxy_v2rayn <user@host>" \
          "ssh_proxy_v2rayn root@45.38.23.244"
        return 1
    fi
    /usr/bin/ssh -o "ProxyCommand=nc -X 5 -x 127.0.0.1:10808 %h %p" "$1"
}

# ssh_proxy_v2raya <user@host>   ssh through the local v2rayA SOCKS proxy
function ssh_proxy_v2raya() {
    if [[ -z "$1" || "$1" == -h || "$1" == --help ]]; then
        _usage "ssh_proxy_v2raya" "SSH to a host through the local v2rayA SOCKS proxy (port 20170)." \
          "ssh_proxy_v2raya <user@host>" \
          "ssh_proxy_v2raya root@45.38.23.244"
        return 1
    fi
    /usr/bin/ssh -o "ProxyCommand=nc -X 5 -x 127.0.0.1:20170 %h %p" "$1"
}

# vnc-tunnel <ip>   open an SSH tunnel for VNC (then connect to localhost:1)
function vnc-tunnel() {
    if [[ -z "$1" || "$1" == -h || "$1" == --help ]]; then
        _usage "vnc-tunnel" "Tunnel VNC (port 5901) from the remote host over SSH, via SOCKS 1080. Then connect TigerVNC to localhost:1 (not the remote IP)." \
          "vnc-tunnel <ip>" \
          "vnc-tunnel 95.182.100.214"
        return 1
    fi
    echo "Starting VNC tunnel to $1..."
    echo "Then connect TigerVNC to localhost:1 (not the remote IP)."
    ssh -o ProxyCommand="nc -X 5 -x 127.0.0.1:1080 %h %p" \
        -L 5901:localhost:5901 \
        -N root@$1
}

# brave_proxy [url]   open Brave through the local SOCKS proxy (port 10808)
brave_proxy() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "brave_proxy" "Open Brave routed through the local SOCKS proxy (port 10808)." \
          "brave_proxy [url...]" \
          "brave_proxy" \
          "brave_proxy https://example.com"
        return 0
    fi
    brave --proxy-server="socks5://127.0.0.1:10808" "$@" &
}

# thorium_proxy [url]   open Thorium through the local SOCKS proxy (port 10808)
thorium_proxy() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "thorium_proxy" "Open Thorium routed through the local SOCKS proxy (port 10808)." \
          "thorium_proxy [url...]" \
          "thorium_proxy" \
          "thorium_proxy https://example.com"
        return 0
    fi
    thorium-browser --proxy-server="socks5://127.0.0.1:10808" "$@" &
}

# --- Proxy diagnostics --------------------------------------------------------

# Print the default gateway IP (Linux and macOS)
_default_gateway() {
  local gw
  gw=$(ip route show default 2>/dev/null | awk '/default/ {print $3; exit}')
  if [ -z "$gw" ] && command -v route >/dev/null 2>&1; then
    gw=$(route -n get default 2>/dev/null | awk '/gateway:/ {print $2; exit}')
  fi
  [ -n "$gw" ] && echo "$gw"
}

# connect_shared_proxy [host] [port]   check that a proxy host:port is reachable
connect_shared_proxy() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "connect_shared_proxy" "Test whether a TCP port on a LAN proxy host is reachable (defaults 192.168.1.2:10808)." \
      "connect_shared_proxy [host] [port]" \
      "connect_shared_proxy" \
      "connect_shared_proxy 192.168.1.5 7890"
    return 0
  fi
  local host="${1:-192.168.1.2}"
  local port="${2:-10808}"
  nc -zv -w 5 "$host" "$port"
}

_detect_port_protocol() {
  local host="$1" port="$2"
  local found=() hex line code banner svc

  hex=$( (printf '\x05\x01\x00'; sleep 1) | nc -w 2 "$host" "$port" 2>/dev/null \
         | head -c 2 | od -An -tx1 | tr -d ' \n')
  case "$hex" in
    0500) found+=("SOCKS5 (no auth)") ;;
    0502) found+=("SOCKS5 (user/pass auth)") ;;
    05ff) found+=("SOCKS5 (auth required, none accepted)") ;;
  esac

  hex=$( (printf '\x04\x01\x00\x50\x01\x01\x01\x01\x00'; sleep 1) \
         | nc -w 2 "$host" "$port" 2>/dev/null | head -c 2 | od -An -tx1 | tr -d ' \n')
  case "$hex" in
    005a|005b|005c|005d) found+=("SOCKS4") ;;
  esac

  line=$( (printf 'CONNECT example.com:443 HTTP/1.1\r\nHost: example.com:443\r\n\r\n'; sleep 1) \
          | nc -w 2 "$host" "$port" 2>/dev/null | head -1 | tr -d '\r\0')
  if [[ "$line" == HTTP/* ]]; then
    code=$(awk '{print $2}' <<< "$line")
    case "$code" in
      200)         found+=("HTTP proxy (CONNECT ok)") ;;
      407)         found+=("HTTP proxy (auth required)") ;;
      403|502|503) found+=("HTTP proxy (CONNECT refused/failed: $code)") ;;
      *)           found+=("HTTP server (not a proxy, status $code)") ;;
    esac
  fi

  if [ ${#found[@]} -eq 0 ]; then
    banner=$( (sleep 1) | nc -w 2 "$host" "$port" 2>/dev/null \
              | head -c 80 | tr -cd '[:print:]\n' | head -1)
    case "$banner" in
      SSH-*)             found+=("SSH") ;;
      220*FTP*|220*ftp*) found+=("FTP") ;;
      220*)              found+=("SMTP/FTP (banner: ${banner:0:40})") ;;
      RFB*)              found+=("VNC") ;;
      *mysql*|*MariaDB*) found+=("MySQL/MariaDB") ;;
      "")                ;;
      *)                 found+=("Unknown (banner: ${banner:0:40})") ;;
    esac
  fi

  if [ ${#found[@]} -eq 0 ]; then
    svc=$(getent services "$port/tcp" 2>/dev/null | awk '{print $1}')
    found+=("${svc:+$svc (by port number)}")
    [ -z "${found[0]}" ] && found=("Unknown / silent (maybe TLS or custom)")
  fi

  # Join multiple matches (e.g. mixed-mode proxies answer both SOCKS5 and HTTP)
  local IFS=','
  echo "${found[*]}" | sed 's/,/ + /g'
}

# scan_shared_proxy [host] [common|all|START-END|port]
#   Scan a host for open ports and identify each one's protocol.
#   If host is omitted, the LAN is swept for hosts with proxy ports open
#   (gateway's /24 subnet), and each host found is scanned in full.
scan_shared_proxy() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "scan_shared_proxy" "Find open ports on a host and identify each protocol (SOCKS, HTTP, SSH...). With no host, sweep your LAN gateway's /24 for proxy ports." \
      "scan_shared_proxy [host] [common|all|START-END|port]" \
      "scan_shared_proxy                  # LAN sweep, common ports" \
      "scan_shared_proxy all              # LAN sweep, all ports" \
      "scan_shared_proxy 192.168.1.2      # one host, common ports" \
      "scan_shared_proxy 192.168.1.2 all  # one host, all ports" \
      "scan_shared_proxy 8000-9000        # LAN sweep, a port range"
    return 0
  fi
  local host mode

  # Allow skipping the host: if arg 1 looks like a mode, treat it as the mode
  if [[ "$1" =~ ^(common|all)$ || "$1" =~ ^[0-9]+(-[0-9]+)?$ ]]; then
    mode="$1"
    host=""
  else
    host="$1"
    mode="${2:-common}"
  fi

  mode="${mode:-common}"   # common | all | START-END | single port

  # ---- No host given: sweep the LAN for proxy hosts, then scan each one ----
  if [ -z "$host" ]; then
    local gw base self sweep hosts h i p rc=0

    gw=$(_default_gateway)
    if [ -z "$gw" ]; then
      echo "Could not detect the default gateway. Pass a host: scan_shared_proxy <ip> [mode]" >&2
      return 1
    fi

    base="${gw%.*}"                          # 192.168.1
    self=" $(hostname -I 2>/dev/null) "      # skip this machine
    sweep="1080 3128 7890 8080 10808 10809 12334 20170 20171"

    echo "No host given, sweeping $base.0/24 for proxy ports..."

    hosts=$(for i in $(seq 1 254); do
              [[ "$self" == *" $base.$i "* ]] && continue
              for p in ${=sweep}; do echo "$base.$i $p"; done
            done | xargs -P 200 -L1 bash -c 'nc -z -w 1 "$0" "$1" 2>/dev/null && echo "$0"' | sort -uV)

    if [ -z "$hosts" ]; then
      echo "No LAN host with a proxy port open on $base.0/24 (gateway: $gw)"
      return 1
    fi

    for h in ${(f)hosts}; do
      echo
      echo "=== $h ==="
      scan_shared_proxy "$h" "$mode" || rc=1
    done
    return $rc
  fi

  # ---- Host given: full scan with protocol detection ----
  local extra="1080 1081 1082 1086 1087 1088 1089 2080 2081 3128 3129 3306 3389 \
5432 5900 6379 7890 7891 7892 7893 7897 8000 8001 8008 8080 8081 8082 8088 8118 \
8123 8388 8443 8888 8889 9000 9050 9090 9150 9999 10800 10801 10802 10808 10809 \
10810 10811 12345 20170 20171 20172 20173 33210"

  local ports
  case "$mode" in
    common) ports=$({ seq 1 1024; tr ' ' '\n' <<< "$extra"; } | sort -un) ;;
    all)    ports=$(seq 1 65535) ;;
    *-*)    ports=$(seq "${mode%-*}" "${mode#*-}") ;;
    *)      ports="$mode" ;;
  esac

  echo "Scanning $host ($mode: $(wc -w <<< "$ports" | tr -d ' ') ports) ..."
  printf '\n%-8s %s\n' "PORT" "PROTOCOL"
  printf '%-8s %s\n' "----" "--------"

  local helper_file results_file found
  helper_file=$(mktemp)
  results_file=$(mktemp)
  {
    declare -f _detect_port_protocol 2>/dev/null || typeset -f _detect_port_protocol
  } > "$helper_file"

  echo "$ports" | tr ' ' '\n' \
    | xargs -P 200 -I{} bash -c '
        host="$1"; port="$2"; helper="$3"
        nc -z -w 1 "$host" "$port" 2>/dev/null || exit 0
        source "$helper"
        printf "%-8s %s\n" "$port" "$(_detect_port_protocol "$host" "$port")"
      ' _ "$host" {} "$helper_file" \
    | tee "$results_file"

  found=$(wc -l < "$results_file" | tr -d ' ')
  rm -f "$helper_file" "$results_file"

  echo
  if [ "${found:-0}" -eq 0 ]; then
    echo "No open ports found on $host."
    return 1
  fi
  echo "Done: $found open port(s) on $host."
}

# test_proxy [host] [port]   try http/socks5h/socks5/socks4a against google.com
test_proxy() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "test_proxy" "Try each proxy scheme (http, socks5h, socks5, socks4a) against google.com." \
      "test_proxy [host] [port]" \
      "test_proxy                  # defaults 192.168.1.2:10808" \
      "test_proxy 192.168.1.5 7890"
    return 0
  fi
  local host="${1:-192.168.1.2}"
  local port="${2:-10808}"
  local url="https://www.google.com"
  local scheme code ok=1

  echo "Testing proxy $host:$port -> $url ..."
  for scheme in http socks5h socks5 socks4a; do
    code=$(curl -s -o /dev/null -m 8 -w '%{http_code}' \
           -x "$scheme://$host:$port" "$url" 2>/dev/null)
    if [ -n "$code" ] && [ "$code" != "000" ]; then
      echo "  OK:   $scheme (HTTP $code)"
      ok=0
    else
      echo "  FAIL: $scheme"
    fi
  done

  return $ok
}

_set_no_proxy


# ==============================================================================
# NETWORK
# ==============================================================================

# --- Wi-Fi (NetworkManager) ---------------------------------------------------

wifi_me()      { nmcli con show; }                    # all saved connections
wifi_list()    { nmcli device wifi list; }            # networks in range
wifi_active()  { nmcli connection show --active; }    # currently active
wifi_on()      { nmcli radio wifi on; }
wifi_off()     { nmcli radio wifi off; }

# wifi_connect <name>   connect to a Wi-Fi network (asks for password if needed)
wifi_connect() {
    local name="$1"
    if [ -z "$name" ] || [ "$name" = -h ] || [ "$name" = --help ]; then
        _usage "wifi_connect" "Connect to a Wi-Fi network (asks for the password if it is new)." \
          "wifi_connect <wifi_name>" \
          "wifi_connect MyHomeWifi  # connect, prompt for password if needed"
        return 1
    fi
    nmcli --ask device wifi connect "$name"
}

# wifi_disconnect <connection_name>   bring a saved connection down
wifi_disconnect() {
    local name="$1"
    if [ -z "$name" ] || [ "$name" = -h ] || [ "$name" = --help ]; then
        _usage "wifi_disconnect" "Bring the named saved connection down." \
          "wifi_disconnect <wifi_name>" \
          "wifi_disconnect MyHomeWifi"
        return 1
    fi
    nmcli connection down "$name"
}

wifi_scan() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "wifi_scan" "Rescan for networks and list them." \
          "wifi_scan" \
          "wifi_scan"
        return 0
    fi
    nmcli device wifi rescan && nmcli device wifi list
}

wifi_status() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "wifi_status" "Show the Wi-Fi network you are connected to (signal, channel, rate)." \
          "wifi_status" \
          "wifi_status"
        return 0
    fi
    nmcli -f IN-USE,SSID,SIGNAL,BARS,CHAN,RATE device wifi list | grep '^\*'
}

# --- DNS (Shecan) -------------------------------------------------------------

# set_shecan_dns [connection] [dns1,dns2] | set_shecan_dns <dns1,dns2>
#   Defaults: connection DialupInternet, DNS 178.22.122.101,185.51.200.1 (Shecan).
set_shecan_dns() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "set_shecan_dns" "Set custom DNS on a NetworkManager connection and restart it (defaults: DialupInternet, Shecan DNS)." \
          "set_shecan_dns [connection] [dns1,dns2]   or   set_shecan_dns <dns1,dns2>" \
          "set_shecan_dns                       # DialupInternet with Shecan defaults" \
          "set_shecan_dns MyWifi" \
          "set_shecan_dns MyWifi 1.1.1.1,1.0.0.1"
        return 0
    fi
    local conn_name="${1:-DialupInternet}"
    local dns_servers="${2:-178.22.122.101,185.51.200.1}"
    if [ $# -eq 1 ]; then
        dns_servers="$1"
        conn_name="DialupInternet"
    fi
    echo "=== Setting Shecan DNS ==="
    echo "Connection   : $conn_name"
    echo "DNS Servers  : $dns_servers"
    echo "--------------------------------"
    nmcli connection modify "$conn_name" ipv4.dns "$dns_servers"
    nmcli connection modify "$conn_name" ipv4.ignore-auto-dns yes
    echo "Restarting connection..."
    nmcli connection down "$conn_name" && nmcli connection up "$conn_name"
    echo "=== Done! Current resolv.conf ==="
    cat /etc/resolv.conf
}

# unset_shecan_dns [connection]   restore automatic DNS on a connection
unset_shecan_dns() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "unset_shecan_dns" "Clear custom DNS and turn automatic DNS back on (default connection DialupInternet)." \
          "unset_shecan_dns [connection]" \
          "unset_shecan_dns" \
          "unset_shecan_dns MyWifi"
        return 0
    fi
    local conn_name="${1:-DialupInternet}"
    echo "=== Resetting DNS for: $conn_name ==="
    nmcli connection modify "$conn_name" ipv4.dns ""
    nmcli connection modify "$conn_name" ipv4.ignore-auto-dns no
    nmcli connection up "$conn_name"
    echo "=== DNS Reset Completed ==="
    cat /etc/resolv.conf
}

# --- Quick checks -------------------------------------------------------------

# curl_test   print your public IP as seen from the internet
curl_test() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "curl_test" "Print your public IP address." \
          "curl_test" \
          "curl_test"
        return 0
    fi
    curl https://api.ipify.org
}

# bat_info   battery status and percentage (laptops)
bat_info() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "bat_info" "Show battery status and charge percentage." \
          "bat_info" \
          "bat_info"
        return 0
    fi
    cat /sys/class/power_supply/BAT*/{status,capacity}
}

# scan_ports <IP>   quick nmap scan of the top 100 TCP/UDP ports on a host
scan_ports() {
    if [[ -z "$1" || "$1" == -h || "$1" == --help ]]; then
        _usage "scan_ports" "Run nmap on the top 100 TCP and UDP ports (needs sudo and nmap)." \
          "scan_ports <IP>" \
          "scan_ports 192.168.1.10"
        return 1
    fi
    sudo nmap -sS -sU --top-ports 100 -T5 --open "$1"
}

# ping_all [-c count] host1 host2 ...   ping several hosts in parallel
ping_all() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "ping_all" "Ping hosts in parallel and show loss, average latency and status." \
      "ping_all [-c count] host1 host2 ..." \
      "ping_all 8.8.8.8 1.1.1.1" \
      "ping_all -c 5 google.com github.com"
    return 0
  fi
  local count=3
  while [ $# -gt 0 ]; do
    case "$1" in
      -c) count="$2"; shift 2 ;;
      *)  break ;;
    esac
  done

  if [ $# -lt 1 ]; then
    _usage "ping_all" "Ping hosts in parallel." "ping_all [-c count] host1 host2 ..."
    return 1
  fi

  local host tmp i=0 failed=0 f wait_opt limit=$((count * 2 + 3))
  local -a tmo

  if [ "$(uname)" = "Darwin" ]; then wait_opt=2000; else wait_opt=2; fi

  if command -v timeout >/dev/null 2>&1; then
    tmo=(timeout "$limit")
  elif command -v gtimeout >/dev/null 2>&1; then
    tmo=(gtimeout "$limit")
  else
    tmo=(perl -e 'alarm shift; exec @ARGV' "$limit")
  fi

  tmp=$(mktemp -d)

  printf '%-26s %-8s %-12s %s\n' "HOST" "LOSS" "AVG" "RESULT"
  printf '%-26s %-8s %-12s %s\n' "----" "----" "---" "------"

  (
    for host in "$@"; do
      i=$((i + 1))
      (
        out=$("${tmo[@]}" ping -c "$count" -W "$wait_opt" "$host" 2>&1)
        rc=$?

        loss=$(grep -Eo '[0-9.]+% packet loss' <<< "$out" | grep -Eo '^[0-9.]+')
        avg=$(grep -E 'min/avg/max' <<< "$out" | awk -F'=' '{print $2}' | awk -F'/' '{print $2}')

        up=0
        if grep -qiE 'cannot resolve|unknown host|not known|name or service' <<< "$out"; then
          result="DNS FAILED"; loss="-"; avg="-"
        elif [ -z "$loss" ]; then
          if [ $rc -eq 124 ] || [ $rc -eq 142 ]; then
            result="HUNG (no reply before timeout)"
          else
            result="FAILED: $(head -1 <<< "$out")"
          fi
          loss="-"; avg="-"
        elif awk -v l="$loss" 'BEGIN{exit !(l >= 100)}'; then
          result="DOWN (no replies)"; loss="100%"; avg="-"
        elif awk -v l="$loss" 'BEGIN{exit !(l > 0)}'; then
          result="UP (packet loss)"; loss="${loss}%"; avg="${avg} ms"; up=1
        else
          result="UP"; loss="0%"; avg="${avg} ms"; up=1
        fi

        echo "$up" > "$tmp/$i.up"
        printf '%-26s %-8s %-12s %s\n' "$host" "$loss" "$avg" "$result"
      ) < /dev/null &
    done
    wait
  )

  for f in "$tmp"/*.up; do
    [ "$(cat "$f" 2>/dev/null)" != "1" ] && failed=1
  done

  rm -rf "$tmp"
  return $failed
}

# ssh_test [-u user] [-p default_port] [user_name] host1[:port] host2[:port] ...
#   Check whether SSH login works on several hosts in parallel. Default user: root.
ssh_test() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "ssh_test" "Check SSH login on several hosts in parallel. Default user: root." \
      "ssh_test [-u user] [-p default_port] [user_name] host1[:port] host2[:port] ..." \
      "ssh_test 217.60.39.156 31.56.146.152" \
      "ssh_test ubuntu 217.60.39.156" \
      "ssh_test -u ubuntu 217.60.39.156:2222" \
      "ssh_test -p 2222 217.60.39.156 31.56.146.152"
    return 0
  fi
  local default_port=22 user=root user_set=0
  while [ $# -gt 0 ]; do
    case "$1" in
      -p) default_port="$2"; shift 2 ;;
      -u) user="$2"; user_set=1; shift 2 ;;
      *)  break ;;
    esac
  done

  if [ $user_set -eq 0 ] && [ $# -ge 2 ] \
     && ! [[ "$1" =~ ^[0-9]+(\.[0-9]+){3}(:[0-9]+)?$ ]] && [[ "$1" != *.* ]]; then
    user="$1"; shift
  fi

  if [ $# -lt 1 ]; then
    _usage "ssh_test" "Check SSH login on several hosts in parallel." \
      "ssh_test [-u user] [-p default_port] [user_name] host1[:port] host2[:port] ..."
    return 1
  fi

  local target host port tmp i=0 failed=0 f
  local -a tmo

  if command -v timeout >/dev/null 2>&1; then
    tmo=(timeout 12)
  elif command -v gtimeout >/dev/null 2>&1; then
    tmo=(gtimeout 12)
  else
    tmo=(perl -e 'alarm shift; exec @ARGV' 12)
  fi

  tmp=$(mktemp -d)

  printf '%-28s %s\n' "TARGET" "RESULT"
  printf '%-28s %s\n' "------" "------"

  (
    for target in "$@"; do
      i=$((i + 1))
      host="${target%%:*}"
      port="$default_port"
      [[ "$target" == *:* ]] && port="${target##*:}"

      (
        out=$("${tmo[@]}" ssh -n \
                  -o BatchMode=yes \
                  -o ConnectTimeout=5 \
                  -o ConnectionAttempts=1 \
                  -o ServerAliveInterval=3 \
                  -o ServerAliveCountMax=1 \
                  -o StrictHostKeyChecking=accept-new \
                  -p "$port" "$user@$host" exit 2>&1)
        rc=$?

        if [ $rc -eq 0 ]; then
          result="OK (login works)"
        elif [ $rc -eq 124 ] || [ $rc -eq 142 ]; then
          result="HUNG (TCP connects but SSH never answers, likely firewall/tarpit)"
        elif grep -qi "permission denied" <<< "$out"; then
          result="PORT OPEN, auth failed (no key / wrong user)"
        elif grep -qi "host key verification failed\|identification has changed" <<< "$out"; then
          result="HOST KEY CHANGED (check ~/.ssh/known_hosts)"
        elif grep -qi "refused" <<< "$out"; then
          result="CONNECTION REFUSED (nothing listening on port $port)"
        elif grep -qi "timed out" <<< "$out"; then
          result="TIMEOUT (host down or port filtered)"
        elif grep -qi "no route\|unreachable" <<< "$out"; then
          result="UNREACHABLE (no route to host)"
        elif grep -qi "could not resolve" <<< "$out"; then
          result="DNS FAILED"
        else
          result="FAILED: $(head -1 <<< "$out")"
        fi

        echo "$rc" > "$tmp/$i.rc"
        printf '%-28s %s\n' "$user@$host:$port" "$result"
      ) < /dev/null &
    done
    wait
  )

  for f in "$tmp"/*.rc; do
    [ "$(cat "$f" 2>/dev/null)" != "0" ] && failed=1
  done

  rm -rf "$tmp"
  return $failed
}

# scan_server_ports [host] [common|all|START-END|port]
#   Fast TCP port scan with service names; shows owning process for local hosts.
scan_server_ports() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "scan_server_ports" "Fast TCP port scan with service names; shows the owning process for local hosts." \
      "scan_server_ports [host] [common|all|START-END|port]" \
      "scan_server_ports                         # this server, common ports" \
      "scan_server_ports 104.252.111.25 all      # all 65535 ports" \
      "scan_server_ports 127.0.0.1 10000-11000   # a range" \
      "scan_server_ports 104.252.111.25 10808    # one port"
    return 0
  fi
  local host="${1:-127.0.0.1}"
  local mode="${2:-common}"   # common | all | START-END | single port
  local extra="1080 1081 3128 3306 3389 5432 5900 6379 7890 8000 8080 8081 8088 \
8118 8388 8443 8888 9000 9050 9090 10800 10808 10809 10810 12345 20170 27017"

  local ports
  case "$mode" in
    common) ports=$({ seq 1 1024; tr ' ' '\n' <<< "$extra"; } | sort -un) ;;
    all)    ports=$(seq 1 65535) ;;
    *-*)    ports=$(seq "${mode%-*}" "${mode#*-}") ;;
    *)      ports="$mode" ;;
  esac

  echo "Scanning $host ($mode: $(wc -w <<< "$ports") ports) ..."

  local open
  open=$(printf '%s\n' ${(f)ports} \
    | xargs -P 200 -I{} timeout 1 bash -c \
        '(echo > /dev/tcp/$0/$1) 2>/dev/null && echo $1' "$host" {} \
    | sort -n)

  if [ -z "$open" ]; then
    echo "No open ports found on $host."
    return 1
  fi

  local is_local=0
  case "$host" in 127.*|localhost|"$(hostname -I 2>/dev/null | awk '{print $1}')"|104.252.111.25) is_local=1 ;; esac

  printf '\n%-8s %-16s %s\n' "PORT" "SERVICE" "PROCESS"
  printf '%-8s %-16s %s\n' "----" "-------" "-------"

  local p svc proc
  for p in ${(f)open}; do
    svc=$(getent services "$p/tcp" 2>/dev/null | awk '{print $1}')
    proc="-"
    if [ $is_local -eq 1 ]; then
      proc=$(sudo ss -Hltnp "sport = :$p" 2>/dev/null \
             | grep -o 'users:(("[^"]*"' | head -1 | sed 's/users:(("//; s/"$//')
      [ -z "$proc" ] && proc="-"
    fi
    printf '%-8s %-16s %s\n' "$p" "${svc:--}" "$proc"
  done
}

# --- flush: snapshot and hard-reset the network --------------------------------
#   flush save      snapshot the current working network state
#   flush restore   kill VPNs/proxies, reset routes + NetworkManager + DNS
#   flush status    show current network state
flush() {
  local ACTION="${1:-restore}" STATE_DIR="$HOME/.config/net-state"
  local R=$'\e[31m' G=$'\e[32m' Y=$'\e[33m' C=$'\e[36m' B=$'\e[1m' D=$'\e[2m' Z=$'\e[0m'

  if [[ "$ACTION" == -h || "$ACTION" == --help ]]; then
    _usage "flush" "Snapshot or hard-reset the network state." \
      "flush save | restore | status" \
      "flush save      # snapshot while the network is clean" \
      "flush restore   # kill VPN/proxy processes, reset routes, NetworkManager and DNS" \
      "flush status    # show current network and saved-state info"
    return 0
  fi

  _fl_head() { printf '\n%s%s%s%s\n%s%s%s\n' "$B" "$C" "$1" "$Z" "$D" "──────────────────────────────────────" "$Z"; }
  _fl_step() { printf '\n%s[%s]%s %s%s%s\n' "$D" "$1" "$Z" "$B" "$2" "$Z"; }
  _fl_ok()   { printf '  %s✓%s %s\n' "$G" "$Z" "$1"; }
  _fl_info() { printf '  %s↳%s %s\n' "$D" "$Z" "$1"; }
  _fl_warn() { printf '  %s!%s %s\n' "$Y" "$Z" "$1"; }
  _fl_bad()  { printf '  %s✗%s %s\n' "$R" "$Z" "$1"; }
  _fl_kv()   { printf '  %s%-14s%s %s\n' "$D" "$1" "$Z" "$2"; }
  _fl_dns()  { resolvectl status 2>/dev/null | awk '/DNS Servers/ {$1=$2=""; print; exit}' | xargs; }

  _fl_save() {
    _fl_head "Save network state"
    mkdir -p "$STATE_DIR"
    ip route show default > "$STATE_DIR/default_route"
    nmcli -t -f NAME,STATE,DEVICE con show --active > "$STATE_DIR/active_connections"
    resolvectl status 2>/dev/null > "$STATE_DIR/dns_state"
    cp /etc/resolv.conf "$STATE_DIR/resolv.conf.bak" 2>/dev/null
    ip route | awk '/default/ {print $5; exit}' > "$STATE_DIR/primary_iface"
    _fl_ok "saved to $STATE_DIR"
    _fl_kv "interface" "$(<"$STATE_DIR/primary_iface")"
    _fl_kv "connections" "$(awk -F: '{print $1}' "$STATE_DIR/active_connections" | paste -sd, -)"
  }

  _fl_restore() {
    _fl_head "Network hard reset"

    _fl_step "1/7" "Killing VPN / proxy processes"
    local p
    for p in openvpn sshuttle v2ray xray v2rayA; do
      if pgrep -f "$p" >/dev/null 2>&1; then
        sudo pkill -9 -f "$p" 2>/dev/null
        _fl_info "killed $p"
      fi
    done
    sleep 1

    _fl_step "2/7" "Removing virtual interfaces"
    local iface found=0
    for iface in ${(f)"$(ip -o link show | awk -F': ' '{print $2}' | grep -E '^(tun|tap|wg|vpn)')"}; do
      found=1
      _fl_info "removing $iface"
      sudo ip link set "$iface" down 2>/dev/null
      sudo ip link delete "$iface" 2>/dev/null
    done
    (( found )) || _fl_info "none found"

    _fl_step "3/7" "Resetting routing tables"
    sudo ip route flush table main 2>/dev/null
    sudo ip route flush cache 2>/dev/null
    sudo ip rule flush 2>/dev/null
    sudo ip rule add priority 0     lookup local   2>/dev/null
    sudo ip rule add priority 32766 lookup main    2>/dev/null
    sudo ip rule add priority 32767 lookup default 2>/dev/null
    _fl_ok "routes and rules reset"

    _fl_step "4/7" "Restarting NetworkManager"
    sudo systemctl stop NetworkManager; sleep 2
    sudo systemctl start NetworkManager; sleep 4
    _fl_ok "NetworkManager restarted"

    _fl_step "5/7" "Reconnecting"
    if [[ -f "$STATE_DIR/active_connections" ]]; then
      local name state device
      while IFS=: read -r name state device; do
        _fl_info "bringing up: $name (was on $device)"
        if nmcli con up "$name" &>/dev/null; then
          _fl_ok "connected: $name"
          break
        fi
      done < "$STATE_DIR/active_connections"
    else
      _fl_warn "no saved state, cycling networking"
      nmcli networking off; sleep 2; nmcli networking on
    fi
    sleep 3

    _fl_step "6/7" "Checking default route"
    if ! ip route | grep -q default; then
      _fl_warn "default route missing, restoring"
      [[ -f "$STATE_DIR/default_route" ]] && sudo ip route add ${=$(<"$STATE_DIR/default_route")} 2>/dev/null
      local PRIMARY
      PRIMARY=$(cat "$STATE_DIR/primary_iface" 2>/dev/null \
                || ip -o link show | grep -v lo | awk -F': ' '{print $2; exit}')
      nmcli dev connect "$PRIMARY" &>/dev/null
    else
      _fl_ok "$(ip route | grep default | head -n1)"
    fi

    _fl_step "7/7" "Resetting DNS"
    sudo resolvectl flush-caches 2>/dev/null
    sudo systemctl restart systemd-resolved 2>/dev/null
    if [[ -f "$STATE_DIR/resolv.conf.bak" ]] && ! grep -q nameserver /etc/resolv.conf 2>/dev/null; then
      sudo cp "$STATE_DIR/resolv.conf.bak" /etc/resolv.conf
      _fl_info "restored resolv.conf from backup"
    fi
    _fl_ok "DNS caches flushed"

    _fl_head "Result"
    sleep 2
    if ping -c 2 -W 3 8.8.8.8 &>/dev/null; then
      _fl_ok "${B}Internet OK${Z}"
      _fl_kv "route" "$(ip route | grep default | head -n1)"
      _fl_kv "dns" "$(_fl_dns || grep -m1 nameserver /etc/resolv.conf)"
    else
      _fl_bad "${B}Still no internet${Z}"
      _fl_info "sudo systemctl restart NetworkManager && nmcli networking off && nmcli networking on"
      _fl_info "sudo reboot"
    fi
  }

  _fl_status() {
    _fl_head "Current network state"
    _fl_kv "default route" "$(ip route | grep default | head -n1)"
    _fl_kv "connections" "$(nmcli -t -f NAME con show --active | paste -sd, -)"
    _fl_kv "dns" "$(_fl_dns || grep -m1 nameserver /etc/resolv.conf)"
    _fl_kv "interfaces" "$(ip -o link show up | awk -F': ' '{print $2}' | paste -sd' ' -)"
    if [[ -d $STATE_DIR ]]; then
      _fl_kv "saved state" "${G}$STATE_DIR${Z}"
    else
      _fl_kv "saved state" "${Y}none, run 'flush save' while the network is clean${Z}"
    fi
  }

  case "$ACTION" in
    save)    _fl_save ;;
    restore) _fl_restore ;;
    status)  _fl_status ;;
    *)
      _usage "flush" "Snapshot or hard-reset the network state." \
        "flush save | restore | status"
      ;;
  esac

  unfunction _fl_head _fl_step _fl_ok _fl_info _fl_warn _fl_bad _fl_kv _fl_dns \
             _fl_save _fl_restore _fl_status 2>/dev/null
}


# ==============================================================================
# QUICK DEV SERVERS  (serve the current directory; default port 3000)
# ==============================================================================

# pyserver [port]   Python static server for the current directory
pyserver() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "pyserver" "Serve the current directory with Python's built-in HTTP server." \
          "pyserver [port=3000]" \
          "pyserver" \
          "pyserver 8080"
        return 0
    fi
    python3 -m http.server "${1:-3000}"
}

# jsserver [port]   Node static server (npx downloads http-server on first run)
jsserver() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "jsserver" "Serve the current directory with http-server (via npx)." \
          "jsserver [port=3000]" \
          "jsserver" \
          "jsserver 8080"
        return 0
    fi
    npx --yes http-server -p "${1:-3000}"
}

# rustserver [port]   miniserve static server (needs: cargo install miniserve)
rustserver() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "rustserver" "Serve the current directory with miniserve (cargo install miniserve)." \
          "rustserver [port=3000]" \
          "rustserver" \
          "rustserver 8080"
        return 0
    fi
    miniserve -p "${1:-3000}" .
}

# phpserver [port]   PHP built-in dev server, listens on all interfaces
phpserver() {
    if [[ "$1" == -h || "$1" == --help ]]; then
        _usage "phpserver" "Start PHP's built-in server for the current directory on 0.0.0.0." \
          "phpserver [port=3000]" \
          "phpserver" \
          "phpserver 8080"
        return 0
    fi
    php -S "0.0.0.0:${1:-3000}"
}


# ==============================================================================
# SYSTEM MONITOR: syscheck
#     Live dashboard: CPU, memory, swap/zram, disk, network, top processes.
#     Usage: syscheck [interval_seconds=2] [rows=8]
#     Keys:  q quit · g group/ungroup · c sort cpu/mem · +/- rows
# ==============================================================================

_syscheck_frame() {
  local dir=$1 rows=$2 cols=$3 mode=$4 group=$5 iv=$6 hz=$7 nrows=$8
  {
    cat "$dir/state"
    echo "T0 $(date +%s.%N)"
    awk '/^cpu/ {print "C", $0}' /proc/stat
    awk '{print "LA", $1, $2, $3}' /proc/loadavg
    awk '{print "UP", $1}' /proc/uptime
    awk 'NR>2 {gsub(/:/," "); print "N", $0}' /proc/net/dev
    free -b | sed 's/^/F /'
    zramctl --bytes --noheadings --raw -o NAME,ALGORITHM,DISKSIZE,DATA,COMPR,TOTAL 2>/dev/null | sed 's/^/Z /'
    swapon --show=NAME,TYPE,SIZE,USED,PRIO --bytes --noheadings --raw 2>/dev/null | sed 's/^/S /'
    df -B1 --output=size,used,target -x tmpfs -x devtmpfs -x squashfs -x overlay -x efivarfs 2>/dev/null | awk 'NR>1 {print "D", $0}'
    find -L /sys/class/thermal -maxdepth 2 -name temp -type f -exec cat {} + 2>/dev/null | sed 's/^/TT /'
    find /sys/class/power_supply -maxdepth 1 -name 'BAT*' -exec sh -c 'echo "BB $(cat "$1/capacity") $(cat "$1/status")"' _ {} \; 2>/dev/null
    grep -H '^some' /proc/pressure/cpu /proc/pressure/memory /proc/pressure/io 2>/dev/null |
      awk '{n=split($1,a,"/"); sub(/:.*/,"",a[n]); split($2,v,"="); print "PR", a[n], v[2]}'
    command -v systemctl >/dev/null && systemctl --failed --no-legend --plain 2>/dev/null | awk 'END {print "FU", NR}'
    ps -eo pid=,rss=,etime=,args= 2>/dev/null | sed 's/^ */P /'
    cat /proc/[0-9]*/stat 2>/dev/null | sed 's/^/K /'
  } | awk -v host="$(hostname)" -v now="$(date +%H:%M:%S)" -v rows="$rows" -v cols="$cols" \
          -v mode="$mode" -v group="$group" -v iv="$iv" -v hz="$hz" -v nrows="$nrows" -v sf="$dir/state.new" '
  function human(b) { return b >= 2^30 ? sprintf("%.1fG", b/2^30) : b >= 2^20 ? sprintf("%.0fM", b/2^20) : sprintf("%.0fK", b/1024) }
  function rate(b)  { return b >= 2^20 ? sprintf("%.1f MB/s", b/2^20) : sprintf("%.0f KB/s", b/1024) }
  function dur(s,   d, h, m) { d = int(s/86400); h = int(s%86400/3600); m = int(s%3600/60); return (d ? d "d " : "") (h || d ? h "h " : "") m "m" }
  function col(f) { return f < .6 ? G : f < .85 ? Y : Rd }
  function bar(f, w,   i, n, s) {
    if (f > 1) f = 1; if (f < 0) f = 0
    n = int(f*w + 0.5); s = col(f)
    for (i = 1; i <= w; i++) { if (i == n+1) s = s D; s = s (i <= n ? "█" : "░") }
    return s Z0
  }
  function mbar(f, w,   i, n, s) {
    n = int(f*w + 0.5); s = (f > .8 ? M : f > .5 ? Bl : C)
    for (i = 1; i <= w; i++) { if (i == n+1) s = s D; s = s (i <= n ? "█" : "░") }
    return s Z0
  }
  function push(str, v,   a, k, i, o) {
    k = split(str " " v, a, " "); o = ""
    for (i = (k > W ? k-W+1 : 1); i <= k; i++) o = o (o == "" ? "" : " ") a[i]
    return o
  }
  function smax(str,   a, k, i, m) { k = split(str, a, " "); m = 0; for (i = 1; i <= k; i++) if (a[i]+0 > m) m = a[i]+0; return m }
  function spark(str, mx,   a, k, i, s, v) {
    k = split(str, a, " "); s = ""; if (mx <= 0) mx = 1
    for (i = 1; i <= k; i++) { v = a[i]/mx; if (v > 1) v = 1; s = s sp[int(v*7.999)+1] }
    return s
  }
  function emit(s) { L[++nl] = s }
  function sect(s) { emit(""); emit("  " B C s Z0 " " D "────────────────────────────────────────" Z0) }
  function pline(label, f, text) { emit(sprintf("  %s%-6s%s %s %s%3.0f%%%s  %s", B, label, Z0, bar(f, 24), B, f*100, Z0, text)) }
  function base(p,   a, k) { k = split(p, a, "/"); return a[k] }

  BEGIN { Z0="\033[0m"; D="\033[2m"; B="\033[1m"; G="\033[32m"; Y="\033[33m"; Rd="\033[31m"; C="\033[36m"; M="\033[35m"; Bl="\033[34m"
          split("▁ ▂ ▃ ▄ ▅ ▆ ▇ █", sp, " "); W = 30 }

  $1=="T0" { t0=$2 }
  $1=="PT" { pt=$2; havep=1 }
  $1=="PN" { prx=$2; ptx=$3 }
  $1=="PK" { pk[$2]=$3 }
  $1=="HC" { hc=substr($0,4) }  $1=="HM" { hm=substr($0,4) }
  $1=="HR" { hr=substr($0,4) }  $1=="HT" { ht=substr($0,4) }
  $1=="PC" { t=0; for (i=3;i<=10;i++) t+=$i; ptot[$2]=t; pidle[$2]=$6+$7 }
  $1=="C"  { t=0; for (i=3;i<=10;i++) t+=$i; ctot[$2]=t; cidle[$2]=$6+$7
             if ($2!="cpu") { nc++; cname[nc]=$2 }
             print "P" $0 > sf }
  $1=="N" && $2 !~ /^(lo$|veth|docker|br-)/ { rx+=$3; tx+=$11 }
  $1=="LA" { l1=$2; l5=$3; l15=$4 }
  $1=="UP" { upt=$2 }
  $1=="TT" { if ($2/1000 > tmax) tmax=$2/1000 }
  $1=="BB" { bcap=$2; bst=$3 }
  $1=="PR" { psi[$2]=$3; haspsi=1 }
  $1=="FU" { fu=$2; hasfu=1 }
  $1=="F" && $2=="Mem:"  { mt=$3; mu=$4; mc=$7; ma=$8 }
  $1=="F" && $2=="Swap:" { st=$3; su=$4 }
  $1=="Z" { zn++; zname[zn]=$2; zalg[zn]=$3; zsize[zn]=$4; zdata[zn]=$5; zcomp[zn]=$6; ztot[zn]=$7 }
  $1=="S" { sn++; sname[sn]=$2; stype[sn]=$3; ssize[sn]=$4; sused[sn]=$5; sprio[sn]=$6 }
  $1=="D" && $2>0 { k=$2 "," $3; if (!(k in dseen)) { dseen[k]=1; dn++; dsize[dn]=$2; dused[dn]=$3; tg=$4; for (i=5;i<=NF;i++) tg=tg " " $i; dtgt[dn]=tg } }
  $1=="K" { ln=substr($0,3); i=index(ln," ("); id=substr(ln,1,i-1)
            if (match(ln, /\) [^)]*$/)) { split(substr(ln,RSTART+2), kf, " "); tk[id]=kf[12]+kf[13] }
            print "PK " id " " tk[id] > sf }
  $1=="P" { pn++; ppid[pn]=$2; prss[pn]=$3; pet[pn]=$4
            exe=$5; name = (exe ~ /^\//) ? base(exe) : exe
            if (name ~ /^(python[0-9.]*|node|java|ruby|perl|bash|sh|zsh)$/ && $6 != "" && $6 !~ /^-/) name = name " " base($6)
            ct=""
            if ($0 ~ /-contentproc/) ct=$NF
            else if (match($0, /--type=[a-zA-Z-]+/)) ct=substr($0, RSTART+7, RLENGTH-7)
            pname[pn]=name; ptype[pn]=ct }

  END {
    dt = (havep && t0 > pt) ? t0 - pt : 0

    # ---- header ----
    emit("")
    emit(sprintf("  %s%s%s%s  %s·  %s  ·  up %s%s", B, C, host, Z0, D, now, dur(upt), Z0))
    s = sprintf("  %sload%s %s%s %s %s%s", D, Z0, (l1/nc < .7 ? G : l1/nc < 1 ? Y : Rd), l1, l5, l15, Z0)
    if (tmax > 0) s = s sprintf("  %s·%s  %s%d°C%s", D, Z0, (tmax < 65 ? G : tmax < 80 ? Y : Rd), tmax, Z0)
    if (bcap != "") s = s sprintf("  %s·%s  bat %s%% %s%s%s", D, Z0, bcap, D, tolower(bst), Z0)
    if (hasfu) s = s sprintf("  %s·%s  %s%d failed unit%s%s", D, Z0, (fu > 0 ? Rd : D), fu, (fu == 1 ? "" : "s"), Z0)
    emit(s)
    if (haspsi) emit(sprintf("  %spressure%s  cpu %s%s%%%s  mem %s%s%%%s  io %s%s%%%s  %s(stall avg10)%s",
        D, Z0, (psi["cpu"] < 5 ? G : psi["cpu"] < 20 ? Y : Rd), psi["cpu"], Z0,
        (psi["memory"] < 5 ? G : psi["memory"] < 20 ? Y : Rd), psi["memory"], Z0,
        (psi["io"] < 5 ? G : psi["io"] < 20 ? Y : Rd), psi["io"], Z0, D, Z0))

    # ---- cpu ----
    f = 0
    if (havep && ctot["cpu"] > ptot["cpu"]) f = 1 - (cidle["cpu"]-pidle["cpu"])/(ctot["cpu"]-ptot["cpu"])
    if (f < 0) f = 0
    if (havep) hc = push(hc, f*100)
    print "HC " hc > sf
    sect("CPU")
    pline("CPU", f, sprintf("%s%d threads%s   %s%s%s", D, nc, Z0, C, spark(hc, 100), Z0))
    s = ""
    for (i = 1; i <= nc; i++) { k = cname[i]; f = 0
      if (havep && ctot[k] > ptot[k]) f = 1 - (cidle[k]-pidle[k])/(ctot[k]-ptot[k])
      if (f < 0) f = 0; if (f > 1) f = 1
      s = s col(f) sp[int(f*7.999)+1] Z0 }
    emit(sprintf("  %s%-6s%s %s", B, "cores", Z0, s))

    # ---- memory ----
    sect("MEMORY")
    f = mt ? mu/mt : 0
    hm = push(hm, f*100); print "HM " hm > sf
    pline("RAM", f, sprintf("%7s / %-7s %s· avail %s · cache %s%s  %s%s%s", human(mu), human(mt), D, human(ma), human(mc), Z0, C, spark(hm, 100), Z0))
    if (st > 0) pline("Swap", su/st, sprintf("%7s / %-7s", human(su), human(st)))
    else emit(sprintf("  %s%-6s%s %soff%s", B, "Swap", Z0, D, Z0))
    for (i = 1; i <= zn; i++) {
      r = zcomp[i] ? zdata[i]/zcomp[i] : 0
      pline(base(zname[i]), zsize[i] ? zdata[i]/zsize[i] : 0, sprintf("%7s / %-7s %s%s · %.1f:1 · uses %s real RAM%s", human(zdata[i]), human(zsize[i]), D, zalg[i], r, human(ztot[i]), Z0))
    }
    for (i = 1; i <= sn; i++) if (sname[i] !~ /zram/)
      pline(base(sname[i]), ssize[i] ? sused[i]/ssize[i] : 0, sprintf("%7s / %-7s %s%s · prio %s%s", human(sused[i]), human(ssize[i]), D, stype[i], sprio[i], Z0))

    # ---- disk ----
    if (dn) {
      sect("DISK")
      for (i = 1; i <= dn && i <= 5; i++) { tg = dtgt[i]; if (length(tg) > 6) tg = substr(tg, length(tg)-5)
        pline(tg, dused[i]/dsize[i], sprintf("%7s / %-7s %s%s%s", human(dused[i]), human(dsize[i]), D, dtgt[i], Z0)) }
    }

    # ---- network ----
    rr = 0; tr = 0
    if (havep && dt > 0) { rr = (rx-prx)/dt; tr = (tx-ptx)/dt; if (rr < 0) rr = 0; if (tr < 0) tr = 0
      hr = push(hr, rr); ht = push(ht, tr) }
    print "PN " rx " " tx > sf; print "HR " hr > sf; print "HT " ht > sf; print "PT " t0 > sf
    mr = smax(hr); if (mr < 10240) mr = 10240
    mtx = smax(ht); if (mtx < 10240) mtx = 10240
    sect("NETWORK")
    emit(sprintf("  %s↓ %-11s%s %s%s%s", C, rate(rr), Z0, C, spark(hr, mr), Z0))
    emit(sprintf("  %s↑ %-11s%s %s%s%s   %ssince boot: ↓ %s  ↑ %s%s", M, rate(tr), Z0, M, spark(ht, mtx), Z0, D, human(rx), human(tx), Z0))

    # ---- processes ----
    ne = 0
    for (i = 1; i <= pn; i++) {
      id = ppid[i]; c = 0
      if (havep && dt > 0 && (id in pk) && (id in tk)) c = (tk[id]-pk[id])/hz/dt*100
      if (c < 0) c = 0
      if (group) { key = pname[i]; if (!(key in gi)) { gi[key] = ++ne; en[ne] = key }; g = gi[key] }
      else { g = ++ne; en[g] = pname[i] (ptype[i] != "" ? " · " ptype[i] : ""); eid[g] = id; eet[g] = pet[i] }
      er[g] += prss[i]; ec[g] += c; ek[g]++
    }
    avail = rows - 1 - nl - 4; if (nrows > avail) nrows = avail; if (nrows < 3) nrows = 3
    top = nrows < ne ? nrows : ne; mx = 0
    for (r = 1; r <= top; r++) {
      b = 0; bv = -1
      for (g = 1; g <= ne; g++) if (!used[g]) { v = (mode == "cpu") ? ec[g] : er[g]; if (v > bv) { bv = v; b = g } }
      used[b] = 1; ord[r] = b; if (er[b] > mx) mx = er[b]
    }
    sect(sprintf("TOP %d · by %s%s", top, (mode == "cpu" ? "cpu" : "memory"), (group ? " · grouped" : "")))
    emit(sprintf("  %s%-7s %6s %6s  %-12s %7s %10s  %s%s", D, (group ? "COUNT" : "PID"), "CPU", "MEM", "", "RSS", (group ? "" : "UP"), "PROCESS", Z0))
    w = cols - 58; if (w < 10) w = 10
    for (r = 1; r <= top; r++) { g = ord[r]
      cc = ec[g] >= 50 ? Rd : ec[g] >= 15 ? Y : G
      emit(sprintf("  %s%-7s%s %s%5.1f%%%s %5.1f%%  %s %7s %s%10s%s  %s%s%s",
        D, (group ? "x" ek[g] : eid[g]), Z0, cc, ec[g], Z0, (mt ? er[g]*1024/mt*100 : 0),
        mbar(mx ? er[g]/mx : 0, 12), human(er[g]*1024), D, (group ? "" : eet[g]), Z0, B, substr(en[g], 1, w), Z0))
    }
    emit("")
    emit(sprintf("  %sq quit · g group/ungroup · c sort cpu/mem · +/- rows · every %ss%s", D, iv, Z0))

    lim = rows - 1; if (lim > nl) lim = nl
    for (i = 1; i <= lim; i++) printf "%s\033[K\n", L[i]
    printf "\033[J"
  }'
  mv -f "$dir/state.new" "$dir/state" 2>/dev/null
}

# syscheck [interval=2] [rows=8]   live system dashboard (q to quit)
syscheck() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "syscheck" "Live dashboard: CPU, memory, swap, disk, network and top processes." \
      "syscheck [interval=2] [rows=8]" \
      "syscheck        # refresh every 2s, 8 process rows" \
      "syscheck 1 12   # refresh every 1s, 12 process rows"
    printf '\nKeys: q quit · g group/ungroup · c sort cpu/mem · +/- rows\n'
    return 0
  fi
  local interval="${1:-2}" nrows="${2:-8}" mode=mem group=1 key rows cols
  local hz; hz=$(getconf CLK_TCK 2>/dev/null || echo 100)
  local dir; dir=$(mktemp -d) || return
  : > "$dir/state"
  _syscheck_frame "$dir" 40 100 "$mode" "$group" "$interval" "$hz" "$nrows" >/dev/null
  tput smcup; tput civis; stty -echo 2>/dev/null
  trap 'tput cnorm; tput rmcup; stty echo 2>/dev/null; rm -rf "$dir"; trap - INT; return' INT
  sleep 0.4
  while true; do
    rows=$(tput lines); cols=$(tput cols)
    tput cup 0 0
    _syscheck_frame "$dir" "$rows" "$cols" "$mode" "$group" "$interval" "$hz" "$nrows"
    key=""
    if [[ -n $ZSH_VERSION ]]; then read -rs -k 1 -t "$interval" key 2>/dev/null
    else read -rsn1 -t "$interval" key; fi
    case $key in
      q|Q) break ;;
      g)   (( group = 1 - group )) ;;
      c)   [[ $mode == mem ]] && mode=cpu || mode=mem ;;
      +|=) (( nrows++ )) ;;
      -|_) (( nrows > 3 )) && (( nrows-- )) ;;
    esac
  done
  tput cnorm; tput rmcup; stty echo 2>/dev/null; rm -rf "$dir"; trap - INT
}


# ==============================================================================
# FORMAT
# ==============================================================================
# pretty: auto-detect and pretty-print whatever comes in on stdin.
# Usage:  ls -l | pretty     curl -s URL | pretty     pretty < file
# Handles: JSON / NDJSON, XML, HTML, CSV, TSV, YAML, and plain text.
# Optional helpers (used if installed): jq, xmllint, bat, python3.

# pretty: see usage above. Pipe anything in and it is formatted.
pretty() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "pretty" "Auto-detect JSON, XML/HTML, CSV/TSV, YAML or text on stdin and pretty-print it." \
      "<something> | pretty   or   pretty < file" \
      "curl -s https://api.github.com | pretty" \
      "cat data.csv | pretty" \
      "pretty < config.yaml"
    return 0
  fi
  local tmp first
  tmp=$(mktemp) || return 1
  trap 'rm -f "$tmp"' RETURN
  cat > "$tmp"
  [ -s "$tmp" ] || return 0

  local color=""
  [ -t 1 ] && color=1
  have() { command -v "$1" >/dev/null 2>&1; }

  # First non-whitespace character
  first=$(tr -d ' \t\r\n' < "$tmp" | head -c1)

  # ---- JSON / NDJSON ----
  if [ "$first" = "{" ] || [ "$first" = "[" ]; then
    if have jq && jq -e . < "$tmp" >/dev/null 2>&1; then
      if [ -n "$color" ]; then jq -C . < "$tmp"; else jq . < "$tmp"; fi
      return
    elif have python3 && python3 -m json.tool < "$tmp" 2>/dev/null; then
      return
    fi
  fi

  # ---- HTML / XML ----
  if [ "$first" = "<" ]; then
    if grep -qiE '<!doctype html|<html' "$tmp"; then
      if have xmllint; then
        xmllint --html --format "$tmp" 2>/dev/null && return
      fi
    else
      if have xmllint; then
        xmllint --format "$tmp" 2>/dev/null && return
      fi
    fi
    if have python3; then
      python3 -c 'import sys,xml.dom.minidom as m;print(m.parseString(sys.stdin.read()).toprettyxml(indent="  "))' < "$tmp" 2>/dev/null && return
    fi
  fi

  # ---- CSV / TSV (consistent delimiter count across first lines) ----
  local delim
  for delim in $'\t' ',' '|' ';'; do
    if awk -v d="$delim" '
        NR<=5 { n=gsub(d,d); if (NR==1) c=n; else if (n!=c) bad=1 }
        END { exit !(c>0 && NR>=2 && !bad) }' "$tmp"; then
      if have column; then
        column -s "$delim" -t < "$tmp"
        return
      fi
    fi
  done

  # ---- YAML-ish (key: value lines) ----
  if grep -qE '^[[:space:]]*[A-Za-z_][A-Za-z0-9_.-]*:[[:space:]]' "$tmp" && have bat; then
    bat --plain --language yaml --color=always < "$tmp" 2>/dev/null && return
  fi

  # ---- Fallback: plain text ----
  if have bat && [ -n "$color" ]; then
    bat --plain --paging=never < "$tmp"
  else
    cat "$tmp"
  fi
}


# ==============================================================================
# DEV TOOLS & PATH
#   (every entry is guarded, so a missing tool never prints an error at startup)
# ==============================================================================

path=($HOME/.local/share/gem/ruby/3.4.0/bin $path)
[[ -x /home/linuxbrew/.linuxbrew/bin/brew ]] && eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"
[[ -s $HOME/.bun/_bun ]]   && source "$HOME/.bun/_bun"
[[ -f $HOME/.local/bin/env ]] && . "$HOME/.local/bin/env"
path+=(/var/lib/snapd/snap/bin /usr/local/go/bin $HOME/go/bin $HOME/.config/.foundry/bin)
path=($HOME/.opencode/bin $path)

# --- nvm, lazy-loaded (nvm.sh alone costs 200-500 ms per shell) ---------------
# The newest installed node is put on PATH so node/npm work immediately; the
# real nvm only loads the first time you type `nvm`.
export NVM_DIR="$HOME/.config/nvm"
_nv=($NVM_DIR/versions/node/*(N/om[1]))
(( $#_nv )) && path=($_nv[1]/bin $path)
unset _nv
nvm() {
  unset -f nvm
  [[ -s $NVM_DIR/nvm.sh ]] && . "$NVM_DIR/nvm.sh"
  [[ -s $NVM_DIR/bash_completion ]] && . "$NVM_DIR/bash_completion"
  nvm "$@"
}

# gofetch [-v] <module>[@version]   show the latest (or a given) version of a Go module
gofetch() {
  if [ -z "$1" ] || [ "$1" = -h ] || [ "$1" = --help ]; then
    _usage "gofetch" "Show the latest (or a given) version of a Go module." \
      "gofetch [-v] <module>[@version]" \
      "gofetch github.com/fadedreams/gofuzzymind@v0.1.0" \
      "gofetch https://github.com/fadedreams/gofuzzymind@v0.1.0" \
      "gofetch -v github.com/fadedreams/gofuzzymind     # list all versions"
    return 1
  fi

  local list_versions=0
  if [ "$1" = "-v" ]; then
    list_versions=1
    shift
  fi

  local arg="$1"

  # strip scheme and pkg.go.dev prefix
  arg="${arg#http://}"
  arg="${arg#https://}"
  arg="${arg#pkg.go.dev/}"
  arg="${arg%/}"

  if [ "$list_versions" -eq 1 ]; then
    # versions listing wants the bare path
    GOPROXY=https://proxy.golang.org GO111MODULE=on go list -m -versions "${arg%%@*}"
    return
  fi

  # default to @latest if no version given
  case "$arg" in
    *@*) ;;
    *) arg="$arg@latest" ;;
  esac

  GOPROXY=https://proxy.golang.org GO111MODULE=on go list -m "$arg"
}

# npmnc <args>   npm install using a temporary cache in /tmp
npmnc() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "npmnc" "Run npm install with a /tmp cache (useful when ~/.npm is broken or full)." \
      "npmnc <npm install args>" \
      "npmnc express" \
      "npmnc -D typescript"
    return 0
  fi
  npm install "$@" --cache /tmp/npm-cache
}

# toolv   print the installed version of common languages and tools
toolv() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "toolv" "Print the version of python, php, rust, cargo, java, ruby, g++, gcc, node and go." \
      "toolv" \
      "toolv"
    return 0
  fi
  local name cmd entry

  # "label|command" pairs
  local tools=(
    "python|python3 --version"
    "php|php --version"
    "rust|rustc --version"
    "cargo|cargo --version"
    "java|java -version"
    "ruby|ruby --version"
    "c++|g++ --version"
    "gcc|gcc --version"
    "node|node --version"
    "go|go version"
  )

  for entry in "${tools[@]}"; do
    name="${entry%%|*}"
    cmd="${entry#*|}"

    if command -v "${cmd%% *}" >/dev/null 2>&1; then
      # java prints to stderr; 2>&1 captures it. head -n1 keeps it to one line.
      printf "%-8s %s\n" "$name" "$(${=cmd} 2>&1 | head -n1)"
    else
      printf "%-8s %s\n" "$name" "not installed"
    fi
  done
}

# OPM helpers (run inside the OpenResty docker image)
_OPM_IMG=openresty/openresty:bookworm-fat

# opm-build [args]   build an OPM package in the current directory (runs in docker)
opm-build() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "opm-build" "Build the OPM package in the current directory inside the OpenResty container." \
      "opm-build [opm args]" \
      "opm-build"
    return 0
  fi
  docker run --rm \
    -v "$PWD":/work -w /work \
    -v ~/.opmrc:/root/.opmrc \
    "$_OPM_IMG" opm build "$@"
}

# opm-upload [args]   upload the current package to opm.openresty.org (interactive)
opm-upload() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "opm-upload" "Upload the package in the current directory to OPM (needs ~/.opmrc)." \
      "opm-upload [opm args]" \
      "opm-upload"
    return 0
  fi
  docker run --rm -it \
    -v "$PWD":/work -w /work \
    -v ~/.opmrc:/root/.opmrc \
    "$_OPM_IMG" opm upload "$@"
}

# opm-get [author]   install every OPM package published by an author
opm-get() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "opm-get" "Install every OPM package whose name starts with <author>/." \
      "opm-get [author=fadedreams]" \
      "opm-get" \
      "opm-get fadedreams"
    return 0
  fi
  docker run --rm "$_OPM_IMG" sh -c '
    for p in $(opm search "$1" | grep -o "^[^ ]*/[^ ]*" | grep "^$1/"); do
      opm get "$p"
    done' sh "${1:-fadedreams}"
}

# opm-get-uploads [author]   list recent OPM uploads by an author (from the website)
opm-get-uploads() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "opm-get-uploads" "List recent package uploads for an author from opm.openresty.org." \
      "opm-get-uploads [author=fadedreams]" \
      "opm-get-uploads" \
      "opm-get-uploads someone"
    return 0
  fi
  local who="${1:-fadedreams}"
  curl -fsSL https://opm.openresty.org/uploads \
    | sed 's/<[^>]*>/\n/g' \
    | grep -v '^[[:space:]]*$' \
    | grep -i -A4 "$who/" \
    | head -40
}


# ---------- profx [-t seconds] [-l lang] <command...> ----------
# One entry point for all profilers below. Flags go BEFORE the command.
#   -t N      stop automatically after N seconds (default: run until Ctrl+C, press it once)
#   -l LANG   force a language: node|go|py|php|java|rust|cpp
# Auto-detected from the command: node, go, python*, php*, java.
# Pre-built binaries: target/{release,debug}/ path -> rust, Go binary -> go, else -> cpp (perf).
# Output: a report_<lang>_<timestamp>.txt in the current folder, plus the top lines on screen.
# Start your load test as soon as the ">>> Profiling" line appears.
#
# The per-language helpers (_prof_node, _prof_go, _prof_py, _prof_php, _prof_java,
# _prof_rust, _prof_cpp) are NOT defined in this file. Keep them in a separate file
# and it is sourced here:

[[ -f "$ZDOTDIR/profilers.zsh" ]] && source "$ZDOTDIR/profilers.zsh"

# ---------- Node: _prof_node ----------
# Install:  sudo pacman -S nodejs        # Arch
#           sudo apt install nodejs      # Debian / Ubuntu
#           sudo dnf install nodejs      # Fedora
# Uses node's built-in --prof, nothing else needed.
#   profx node server.js                          # until Ctrl+C
#   profx -t 30 node server.js                    # 30s window
#   profx node --env-file=.env server.js          # extra node flags/args work too
#   profx -t 30 node --max-old-space-size=4096 server.js --port 3000

# ---------- Go: _prof_go ----------
# Install:  sudo pacman -S go | sudo apt install golang-go | sudo dnf install golang
# Needs in your program:  import _ "net/http/pprof"  and an HTTP server on localhost:6060
#   (or on $PPROF_PORT, see below). Also needs curl.
#   profx go run main.go                          # until Ctrl+C
#   profx -t 30 go run .                          # 30s window
#   profx ./bottleneck-go                         # pre-built binary
#   PPROF_PORT=6161 profx go run main.go          # if 6060 is taken (your code must listen on it too)
# Output also keeps the raw profile (cpu_<ts>.pb.gz), open it with: go tool pprof -http=:8080 cpu_<ts>.pb.gz

# ---------- Python: _prof_py ----------
# Install:  sudo pacman -S python | sudo apt install python3 | sudo dnf install python3
# Uses the built-in cProfile, nothing else needed. Report is sorted by self time (tottime).
#   profx python server.py                        # until Ctrl+C
#   profx -t 30 python3 server.py --port 8000     # 30s window, script args work
#   profx ./venv/bin/python server.py             # use a venv's interpreter (packages come from the venv)
# Wrappers like "uv run python" or "poetry run python" don't work, point at the venv's python directly.

# ---------- PHP: _prof_php ----------
# Install:  sudo pacman -S xdebug               # Arch
#           sudo apt install php-xdebug         # Debian / Ubuntu (or php8.3-xdebug for a specific version)
#           sudo dnf install php-pecl-xdebug    # Fedora
# Xdebug must be loaded for the exact PHP binary you profile (check: php -m | grep -i xdebug).
#   profx php -S localhost:5050 server.php        # until Ctrl+C
#   profx -t 30 php -S localhost:5050 server.php  # 30s window (keep the load test shorter)
#   profx php8.3 -S localhost:5050 server.php     # specific PHP binary
# Raw cachegrind files are kept in prof_php_<ts>/ (open with kcachegrind / qcachegrind).

# ---------- Java: _prof_java ----------
# Install:  sudo pacman -S jdk-openjdk | sudo apt install default-jdk | sudo dnf install java-latest-openjdk-devel
# Needs a JDK (not just a JRE), because the "jfr" tool ships with it. JDK 21+ gives the nicest report.
#   profx java -jar app.jar                       # until Ctrl+C
#   profx -t 30 java -jar app.jar --port 8080     # 30s window
#   profx java Main.java                          # single-file source launch
#   profx java -cp . Main

# ---------- Rust: _prof_rust ----------
# Install:  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh     (or: sudo pacman -S rustup)
# Build first:  cargo build --release     (profile the binary, "cargo run" is not accepted)
# Needs the PROF_REPORT + pprof + ctrlc code in the app's main.rs (see bottleneck-rs):
# the app writes the report itself when it receives Ctrl+C / SIGINT.
#   profx ./target/release/myserver               # until Ctrl+C
#   profx -t 30 ./target/release/myserver         # 30s window
#   profx ./target/release/myserver --port 8080   # extra args work too
# A binary copied outside target/ is detected as C++, so use: profx -l rust ./myserver

# ---------- C / C++: _prof_cpp ----------
# Install:  # Arch / Manjaro / EndeavourOS
#           sudo pacman -S gcc perf
#           # Debian
#           sudo apt install g++ linux-perf
#           # Ubuntu
#           sudo apt install g++ linux-tools-generic linux-tools-$(uname -r)
#           # Fedora
#           sudo dnf install gcc-c++ perf
# Build with symbols for readable output:  g++ -O2 -g -fno-omit-frame-pointer server.cpp -o server
# If perf is blocked:  cat /proc/sys/kernel/perf_event_paranoid   (needs <= 1)
#   sudo sysctl kernel.perf_event_paranoid=1
#   profx ./server                                # until Ctrl+C
#   profx -t 30 ./server --port 8080              # 30s window, extra args work
# Run the built binary directly, not through make/cmake/gdb/valgrind (they are rejected).

# profx [-t seconds] [-l lang] <command...>   profile a running program
profx() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "profx" "Profile a program; press Ctrl+C (or wait for -t) to stop and write a report." \
      "profx [-t seconds] [-l node|go|py|php|java|rust|cpp] <command> [args...]" \
      "profx node server.js" \
      "profx -t 30 go run ." \
      "profx python3 app.py" \
      "profx php -S localhost:5050 server.php" \
      "profx java -jar app.jar" \
      "profx ./target/release/myserver" \
      "profx ./server"
    return 0
  fi
  local lang="" tflag=()

  while [ $# -gt 0 ]; do
    case "$1" in
      -t) tflag=(-t "$2"); shift 2 ;;
      -l) lang="$2"; shift 2 ;;
      *)  break ;;
    esac
  done

  if [ $# -eq 0 ]; then
    _usage "profx" "Profile a program (flags go BEFORE the command)." \
      "profx [-t seconds] [-l node|go|py|php|java|rust|cpp] <command> [args...]"
    return 1
  fi

  if [ -z "$lang" ]; then
    case "${1##*/}" in
      node|nodejs)               lang=node ;;
      go)                        lang=go ;;
      python|python[0-9]*|pypy*) lang=py ;;
      php|php[0-9]*)             lang=php ;;
      java)                      lang=java ;;
      *)
        # pre-built binary: Rust, Go or C/C++
        if [[ "$1" == */target/release/* || "$1" == */target/debug/* ]]; then
          lang=rust
        elif command -v go >/dev/null && go version -m "$1" >/dev/null 2>&1; then
          lang=go
        else
          lang=cpp
        fi ;;
    esac
  fi

  case "$lang" in
    node|go|py|php|java|rust|cpp)
      if ! (( $+functions[_prof_$lang] )); then
        echo "profx: _prof_$lang is not defined. Source the file that holds the _prof_* helpers." >&2
        return 1
      fi
      "_prof_$lang" "${tflag[@]}" "$@" ;;
    *) echo "Unknown language '$lang' (use node, go, py, php, java, rust or cpp)" >&2; return 1 ;;
  esac
}

