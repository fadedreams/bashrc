# ==============================================================================
#  .bashrc  (ported from .zshrc, needs bash 4.3+)
#  Prompt: starship   Navigation: zoxide, fzf, fd   CLI: eza, bat, nvim, ripgrep
# ==============================================================================

# Interactive shells only
[[ $- == *i* ]] || return 0

# Start clean: an existing alias (e.g. a distro "ll") would break a same-named function
unalias -a

# --- Help printer (replaces the one that lived in .zshenv) --------------------
# _usage <name> <description> <synopsis> [example...]
_usage() {
  printf '%s - %s\n\nUsage:\n  %s\n' "$1" "$2" "$3"
  shift 3
  (( $# )) || return 0
  printf '\nExamples:\n'
  printf '  %s\n' "$@"
}

# ==============================================================================
# ENVIRONMENT
# ==============================================================================
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
BASH_CONFIG_DIR="${BASH_CONFIG_DIR:-$HOME/.config/bash}"
command mkdir -p "$XDG_STATE_HOME/bash" "$XDG_CACHE_HOME"

export EDITOR=nvim VISUAL=nvim
export MANPAGER="sh -c 'col -bx | bat -l man -p'"

# fzf uses fd (called "fdfind" on Debian/Ubuntu)
_fd=fd
command -v fd >/dev/null 2>&1 || _fd=fdfind
export FZF_DEFAULT_COMMAND="$_fd --type f --hidden --exclude .git"
export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
unset _fd

# ==============================================================================
# SHELL CORE
# ==============================================================================
HISTFILE="$XDG_STATE_HOME/bash/history"
HISTSIZE=100000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
HISTTIMEFORMAT='%F %T  '
shopt -s histappend histverify cmdhist checkwinsize
shopt -s autocd cdspell interactive_comments

set -o vi                                  # stands in for zsh-vi-mode
bind 'set bell-style none'
bind 'set enable-bracketed-paste on'
bind 'set completion-ignore-case on'
bind 'set show-all-if-ambiguous on'
bind 'set colored-stats on'
bind -m vi-insert 'TAB: menu-complete'
bind -m vi-insert '"\e[Z": menu-complete-backward'
# Up/Down search history by what you've typed (prefix match)
bind -m vi-insert '"\e[A": history-search-backward'
bind -m vi-insert '"\e[B": history-search-forward'
bind -m vi-insert '"\C-l": clear-screen'

# --- lf file manager ----------------------------------------------------------
[[ -f ~/.config/lf/icons ]] && LF_ICONS=$(tr '\n' ':' < ~/.config/lf/icons)
export LF_ICONS

# lfcd: cd into the directory lf was in when you quit it
#   lfcd            # opens lf, and on quit cd's to the last directory it showed
lfcd() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "lfcd" "Open lf; when you quit, your shell cd's into the directory lf was in." \
      "lfcd [lf-args...]" \
      "lfcd                  # browse from the current directory" \
      "lfcd ~/Downloads      # start lf in ~/Downloads"
    return 0
  fi
  cd "$(command lf -print-last-dir "$@")"
}


# ==============================================================================
# COMPLETION, FZF & MODULAR CONFIG
# ==============================================================================
if ! shopt -oq posix; then
  for _f in /usr/share/bash-completion/bash_completion /etc/bash_completion \
            /opt/homebrew/etc/profile.d/bash_completion.sh; do
    [[ -r $_f ]] && { source "$_f"; break; }
  done
fi

if command -v fzf >/dev/null 2>&1; then
  if fzf --bash >/dev/null 2>&1; then          # fzf 0.48+
    eval "$(fzf --bash)"
  else
    for _f in /usr/share/fzf /usr/share/doc/fzf/examples \
              /opt/homebrew/opt/fzf/shell /usr/local/opt/fzf/shell; do
      [[ -f $_f/key-bindings.bash ]] || continue
      source "$_f/key-bindings.bash"
      [[ -f $_f/completion.bash ]] && source "$_f/completion.bash"
      break
    done
  fi
fi

# Optional extra files: ~/.config/bash/{fzf,aliases,bindings,plugins}.bash
for _f in fzf aliases bindings plugins; do
  [[ -f $BASH_CONFIG_DIR/$_f.bash ]] && source "$BASH_CONFIG_DIR/$_f.bash"
done
unset _f

command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"

# ==============================================================================
# SESSION: REMEMBER LAST DIRECTORY ACROSS TABS
# ==============================================================================
[[ -e /etc/profile.d/vte.sh ]] && source /etc/profile.d/vte.sh
export PREV_DIR_FILE="$HOME/.last_dir"

if [[ -z $GHOSTTY_INHERITED_CWD && -f $PREV_DIR_FILE ]]; then
  cd "$(cat "$PREV_DIR_FILE")" 2>/dev/null
fi

_save_last_dir() {
  local rc=$?
  pwd > "$PREV_DIR_FILE"
  history -a                  # write history immediately
  return $rc
}
[[ $PROMPT_COMMAND == *_save_last_dir* ]] ||
  PROMPT_COMMAND="_save_last_dir${PROMPT_COMMAND:+;$PROMPT_COMMAND}"

# zoxide goes after completion and prompt setup
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"

# ==============================================================================
# ALIASES
# ==============================================================================

# --- General ------------------------------------------------------------------

alias v="nvim"
alias vi=vim
alias py="python3"
alias docker-compose="docker compose"
alias reload='exec bash'         # clean restart instead of re-sourcing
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
command -v colordiff >/dev/null 2>&1 && alias diff='colordiff'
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
  local -a c
  mapfile -t c < <(docker ps -q)
  (( ${#c[@]} )) && docker kill "${c[@]}"
}

# dda   remove ALL containers, images and volumes (asks first)
dda() {
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "dda" "DESTRUCTIVE: remove ALL containers, images and volumes after a y/N prompt." \
      "dda" \
      "dda  # asks for confirmation first"
    return 0
  fi
  local reply
  read -r -n 1 -p "Remove ALL containers, images and volumes? [y/N] " reply
  echo
  [[ $reply == [yY] ]] || return 1
  local -a c i
  mapfile -t c < <(docker ps -aq)
  mapfile -t i < <(docker images -aq)
  (( ${#c[@]} )) && docker rm -f "${c[@]}"
  (( ${#i[@]} )) && docker rmi -f "${i[@]}"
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
  local -A zones=(
    [usa]=America/New_York
    [us]=America/New_York
    ["new york"]=America/New_York
    [california]=America/Los_Angeles
    ["los angeles"]=America/Los_Angeles
    [canada]=America/Toronto
    [brazil]=America/Sao_Paulo
    [mexico]=America/Mexico_City
    [uk]=Europe/London
    [england]=Europe/London
    [ireland]=Europe/Dublin
    [france]=Europe/Paris
    [germany]=Europe/Berlin
    [spain]=Europe/Madrid
    [italy]=Europe/Rome
    [sweden]=Europe/Stockholm
    [netherlands]=Europe/Amsterdam
    [turkey]=Europe/Istanbul
    [russia]=Europe/Moscow
    [ukraine]=Europe/Kyiv
    [egypt]=Africa/Cairo
    [nigeria]=Africa/Lagos
    ["south africa"]=Africa/Johannesburg
    [uae]=Asia/Dubai
    [dubai]=Asia/Dubai
    [iran]=Asia/Tehran
    [india]=Asia/Kolkata
    [pakistan]=Asia/Karachi
    [china]=Asia/Shanghai
    [japan]=Asia/Tokyo
    [korea]=Asia/Seoul
    [singapore]=Asia/Singapore
    [australia]=Australia/Sydney
    ["new zealand"]=Pacific/Auckland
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

  local query="$*" zone
  query="${query,,}"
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
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "extract" "Extract tar/zip/7z/rar/gz/bz2/xz/zst archives after an integrity check." \
      "extract [-d DIR] [-l] [-f] ARCHIVE..." \
      "extract foo.tar.gz              # extract next to the archive" \
      "extract -d ~/out a.zip b.7z     # several archives into one dir" \
      "extract -l release.tar.zst      # validate + list only" \
      "extract *.rar                   # glob works too"
    printf '\nFlags: -d DIR extract into DIR   -l list only   -f skip path-safety check\n'
    return 0
  fi
  local OPTIND=1 opt dest="" list_only=0 force=0
  while getopts ":d:lf" opt; do
    case $opt in
      d) dest=$OPTARG ;;
      l) list_only=1 ;;
      f) force=1 ;;
      *) echo "usage: extract [-d DIR] [-l] [-f] ARCHIVE..." >&2; return 2 ;;
    esac
  done
  shift $((OPTIND - 1))
  [[ $# -eq 0 ]] && { echo "usage: extract [-d DIR] [-l] [-f] ARCHIVE..." >&2; return 2; }

  # pick available 7-Zip binary
  local sz=""
  for c in 7zz 7z 7za; do command -v "$c" >/dev/null && { sz=$c; break; }; done

  _need() { command -v "$1" >/dev/null || { echo "extract: missing tool '$1'" >&2; return 1; }; }

  local rc=0 f
  for f in "$@"; do
    echo "==> $f"

    # --- basic validation ---
    [[ -e $f ]]  || { echo "  error: no such file" >&2; rc=1; continue; }
    [[ -f $f ]]  || { echo "  error: not a regular file" >&2; rc=1; continue; }
    [[ -r $f ]]  || { echo "  error: not readable" >&2; rc=1; continue; }
    [[ -s $f ]]  || { echo "  error: file is empty" >&2; rc=1; continue; }

    # --- detect type (extension first, magic bytes as fallback) ---
    local kind="" lower=${f,,}
    case $lower in
      *.tar.gz|*.tgz)           kind=tar.gz ;;
      *.tar.bz2|*.tbz2|*.tbz)   kind=tar.bz2 ;;
      *.tar.xz|*.txz)           kind=tar.xz ;;
      *.tar.zst|*.tzst)         kind=tar.zst ;;
      *.tar)                    kind=tar ;;
      *.zip|*.jar|*.war|*.apk)  kind=zip ;;
      *.7z)                     kind=7z ;;
      *.rar)                    kind=rar ;;
      *.gz)                     kind=gz ;;
      *.bz2)                    kind=bz2 ;;
      *.xz)                     kind=xz ;;
      *.zst)                    kind=zst ;;
      *)
        local magic; magic=$(file -b -- "$f" 2>/dev/null)
        case $magic in
          gzip*)  kind=$(gzip -dc -- "$f" 2>/dev/null | tar -tf - >/dev/null 2>&1 && echo tar.gz || echo gz) ;;
          bzip2*) kind=bz2 ;;
          XZ*)    kind=xz ;;
          Zstandard*) kind=zst ;;
          Zip*)   kind=zip ;;
          7-zip*) kind=7z ;;
          RAR*)   kind=rar ;;
          POSIX\ tar*) kind=tar ;;
        esac ;;
    esac
    [[ -n $kind ]] || { echo "  error: unrecognized archive format" >&2; rc=1; continue; }
    echo "  type: $kind"

    # --- integrity test + listing command ---
    local -a listing=()
    case $kind in
      tar.gz)  _need gzip  && gzip -t -- "$f"  || { echo "  error: corrupt gzip stream" >&2; rc=1; continue; }
               listing=(tar -tzf "$f") ;;
      tar.bz2) _need bzip2 && bzip2 -t -- "$f" || { echo "  error: corrupt bzip2 stream" >&2; rc=1; continue; }
               listing=(tar -tjf "$f") ;;
      tar.xz)  _need xz    && xz -t -- "$f"    || { echo "  error: corrupt xz stream" >&2; rc=1; continue; }
               listing=(tar -tJf "$f") ;;
      tar.zst) _need zstd  && zstd -tq -- "$f" || { echo "  error: corrupt zstd stream" >&2; rc=1; continue; }
               listing=(bash -c 'zstd -dc -- "$1" | tar -tf -' _ "$f") ;;
      tar)     tar -tf "$f" >/dev/null 2>&1    || { echo "  error: corrupt tar" >&2; rc=1; continue; }
               listing=(tar -tf "$f") ;;
      zip)     _need unzip && unzip -tqq -- "$f" >/dev/null 2>&1 || { echo "  error: corrupt zip" >&2; rc=1; continue; }
               listing=(unzip -Z1 -- "$f") ;;
      7z)      [[ -n $sz ]] || { echo "  error: need 7z/7zz/7za" >&2; rc=1; continue; }
               "$sz" t -bd -- "$f" >/dev/null 2>&1 || { echo "  error: corrupt 7z" >&2; rc=1; continue; }
               listing=(bash -c "\"$sz\" l -slt -ba -- \"\$1\" | sed -n 's/^Path = //p'" _ "$f") ;;
      rar)     if command -v unrar >/dev/null; then
                 unrar t -inul -- "$f" || { echo "  error: corrupt rar" >&2; rc=1; continue; }
                 listing=(unrar lb -- "$f")
               elif [[ -n $sz ]]; then
                 "$sz" t -bd -- "$f" >/dev/null 2>&1 || { echo "  error: corrupt rar" >&2; rc=1; continue; }
                 listing=(bash -c "\"$sz\" l -slt -ba -- \"\$1\" | sed -n 's/^Path = //p'" _ "$f")
               else echo "  error: need unrar or 7z" >&2; rc=1; continue; fi ;;
      gz)      _need gzip  && gzip -t -- "$f"  || { echo "  error: corrupt gzip" >&2; rc=1; continue; } ;;
      bz2)     _need bzip2 && bzip2 -t -- "$f" || { echo "  error: corrupt bzip2" >&2; rc=1; continue; } ;;
      xz)      _need xz    && xz -t -- "$f"    || { echo "  error: corrupt xz" >&2; rc=1; continue; } ;;
      zst)     _need zstd  && zstd -tq -- "$f" || { echo "  error: corrupt zstd" >&2; rc=1; continue; } ;;
    esac
    echo "  integrity: OK"

    # --- list / path-safety / top-level count (multi-file archives only) ---
    local out=${dest:-.} base top=1
    if (( ${#listing[@]} )); then
      local names; names=$("${listing[@]}" 2>/dev/null)
      if (( ! force )) && grep -Eq '(^/|(^|/)\.\.(/|$))' <<<"$names"; then
        echo "  error: archive contains absolute or '..' paths (use -f to override)" >&2
        rc=1; continue
      fi
      if (( list_only )); then printf '%s\n' "$names"; continue; fi
      top=$(sed 's|^\./||' <<<"$names" | cut -d/ -f1 | sort -u | grep -c .)
    elif (( list_only )); then
      echo "  (single-file compression; nothing to list)"; continue
    fi

    # avoid tarbombs: wrap in a folder if multiple top-level entries
    if [[ -z $dest ]] && (( top > 1 )); then
      base=$(basename -- "$f"); base=${base%.*}; base=${base%.tar}
      out=$base
    fi
    mkdir -p -- "$out" || { rc=1; continue; }

    # --- extract ---
    case $kind in
      tar.gz|tar.bz2|tar.xz|tar) tar -xf "$f" -C "$out" ;;
      tar.zst) zstd -dc -- "$f" | tar -xf - -C "$out" ;;
      zip)     unzip -q -- "$f" -d "$out" ;;
      7z)      "$sz" x -y -bd -o"$out" -- "$f" >/dev/null ;;
      rar)     if command -v unrar >/dev/null; then unrar x -y -inul -- "$f" "$out/"
               else "$sz" x -y -bd -o"$out" -- "$f" >/dev/null; fi ;;
      gz)      gzip  -dc -- "$f" > "$out/$(basename -- "${f%.*}")" ;;
      bz2)     bzip2 -dc -- "$f" > "$out/$(basename -- "${f%.*}")" ;;
      xz)      xz    -dc -- "$f" > "$out/$(basename -- "${f%.*}")" ;;
      zst)     zstd  -dc -- "$f" > "$out/$(basename -- "${f%.*}")" ;;
    esac
    if (( $? == 0 )); then echo "  extracted to: $out"; else echo "  error: extraction failed" >&2; rc=1; fi
  done
  unset -f _need
  return $rc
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

    local who="${@: -2:1}" perms="${@: -1}"
    local files=("${@:1:$#-2}")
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
        args=("${args[@]:0:${#args[@]}-1}")
    fi
    group="${args[-1]}"
    local -a files=("${args[@]:0:${#args[@]}-1}")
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
    local group="${@: -1}"
    local -a files=("${@:1:$#-1}")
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
    echo "Not inside a Git repository" >&2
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
scan_leaks() (
  if [[ "$1" == -h || "$1" == --help ]]; then
    _usage "scan_leaks" "Scan only the STAGED changes for secrets (gitleaks if installed, else built-in checks)." \
      "scan_leaks" \
      "git add -A && scan_leaks" \
      "git add app.py && scan_leaks"
    return 0
  fi
  set -o pipefail

  local repo diff_file findings_file
  local gitleaks_status=0 fallback_status=0

  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
    echo "scan_leaks: not inside a Git repository" >&2
    return 2
  }

  if git diff --cached --quiet; then
    echo "scan_leaks: no staged changes"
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

  echo "Scanning staged changes for secrets..."

  # Prefer gitleaks. Commands cover current and older gitleaks releases.
  if command -v gitleaks >/dev/null 2>&1; then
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
      echo >&2
      echo "BLOCKED: gitleaks found a potential secret." >&2
      echo "Remove the secret, rotate it if exposed, then stage the safe version." >&2
      return 1
    fi
  else
    echo "gitleaks not found; using built-in fallback checks."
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
  grep -Ein -e \
    '-----BEGIN ([A-Z0-9 ]+ )?PRIVATE KEY-----|AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|gh[pousr]_[A-Za-z0-9]{30,255}|github_pat_[A-Za-z0-9_]{50,255}|glpat-[A-Za-z0-9_-]{20,255}|xox[baprs]-[A-Za-z0-9-]{10,255}|sk-(live|test)-[A-Za-z0-9]{16,255}|sk_live_[A-Za-z0-9]{16,255}|rk_live_[A-Za-z0-9]{16,255}|ya29\.[A-Za-z0-9_-]{20,255}|eyJ[a-zA-Z0-9_-]{10,}\.eyJ[a-zA-Z0-9_-]{10,}\.[a-zA-Z0-9_-]{10,}|(password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|client[_-]?secret|private[_-]?key)[[:space:]]*[:=][[:space:]]*["'\'']?[^"'\''[:space:]]{8,}' \
    "${diff_file}.added" >> "$findings_file" 2>/dev/null

  # Detect long, high-entropy strings when Python 3 is available.
  if command -v python3 >/dev/null 2>&1; then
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
    echo >&2
    echo "BLOCKED: potential secrets found in staged changes:" >&2
    echo >&2
    sed 's/^/  /' "$findings_file" >&2
    echo >&2
    echo "Review with: git diff --cached" >&2
    echo "Unstage with: git restore --staged <file>" >&2
    echo "If a real credential was exposed, rotate it immediately." >&2
    fallback_status=1
  else
    echo "Secret scan passed."
  fi

  return $fallback_status
)


# ==============================================================================
# CLIPBOARD: clip / clip_show
#    Handles macOS, SSH (OSC 52), xclip, xsel, wl-copy.
#
#      clip <file>                 copy a file's contents
#      clip <command> [args...]    run a command and copy its output
#      <cmd> | clip                copy piped output
#      clip_show ...               same, but also prints to the terminal
#
#    Use "cmd |& clip" to copy errors along with output.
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
          "make |& clip           # use |& to include errors"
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

    case $- in *m*) had_monitor=1; set +m ;; esac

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
#   Linux only.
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

    # Unique PIDs.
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
      echo ""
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
    for pt in $out; do ports+=("$pt"); done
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
        kill -KILL $holders 2>/dev/null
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


# ==============================================================================
# SECRETS / API KEYS  (keep in a separate, untracked file)
# ==============================================================================
[[ -f $BASH_CONFIG_DIR/secrets.bash ]] && source "$BASH_CONFIG_DIR/secrets.bash"
