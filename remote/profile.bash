# shellcheck shell=bash
# ===========================================================================
# cli_tweaks -- light bash profile for remote machines (Raspberry Pi & co)
# ===========================================================================
# Sent over ssh by  remote/sshp HOST  and read by the remote bash straight from
# the connection: no file is written there and nothing is installed. Close the
# session and the machine is as it was (except for its ~/.bash_history, which
# gets the commands you typed, as in any ssh session).
#
# Rules for this file:
#   * ONE self-contained file: there is nothing next to it on the other side.
#   * bash alone must be enough. fzf, eza, bat, btop, tldr, zoxide are used
#     when that machine happens to have them, and never expected.
#   * Keep it quick: a Pi starts processes slowly, so no command runs at start
#     or in the prompt unless it has to.
#   * Same names and keys as Ubuntu24/configs/ -- that is the original.
#
# Not here, on purpose: grey autosuggestions and the highlighted Tab menu.
# Those are ble.sh, a whole line editor written in bash.
# ===========================================================================

# --- 0. Settings: what the prompt looks like -----------------------------------
# Edit in the repo, run install.sh --configs, connect again. Colours are the numbers of a terminal colour
# code: 1 = bold; 38;5;N = text and 48;5;N = background in colour N of 256
# (see them all:  for i in {0..255}; do printf '\e[48;5;%sm %s \e[0m' $i $i; done).
ct_badge='ssh'                          # the word before the host's name
ct_badge_colour='1;38;5;16;48;5;215'    # black on orange
ct_user_colour='38;5;215'               # user@hostname: orange (root: red)
ct_path_colour='1;38;5;141'             # the folder: magenta
ct_path='\w'                            # \w = ~/project   \W = project
                                        # $PWD = /home/pi/project

# --- 1. Start like a normal login -------------------------------------------
# bash was started with --rcfile, so it read none of the machine's own files.
# Read them first (PATH, ROS, virtualenvs ...); everything below goes on top.
#
# The welcome text (MOTD) comes first, as on a login: sshd prints it only when
# no command is given, and sshp gives one. PAM has just refreshed the dynamic
# part (/etc/update-motd.d: the "Linux raspberrypi 6.6 ..." line); /etc/motd is
# the fixed part. ~/.hushlogin silences both, as always.
if [ -t 1 ] && [ -n "${SSH_TTY-}" ] && [ ! -e ~/.hushlogin ]; then
    for __ct_f in /run/motd.dynamic /etc/motd; do
        [ -r "$__ct_f" ] && [ -s "$__ct_f" ] && cat "$__ct_f"
    done
fi
[ -r /etc/profile ] && . /etc/profile
for __ct_f in ~/.bash_profile ~/.bash_login ~/.profile; do
    # like bash itself: only the first one that exists
    if [ -r "$__ct_f" ]; then . "$__ct_f"; break; fi
done
unset __ct_f

__ct_has() { command -v "$1" >/dev/null 2>&1; }

# ssh passes on the locale of YOUR machine; a Pi often has not generated it, and
# then Cyrillic and arrows break while typing. C.UTF-8 is there on any Debian.
if __ct_has locale && [ "$(locale charmap 2>/dev/null)" != UTF-8 ]; then
    # LANG too, not just LC_CTYPE: with an unknown LANG bash stays in the byte
    # locale whatever LC_CTYPE says.
    unset "${!LC_@}"
    export LANG=C.UTF-8
fi
export LESSHISTFILE=-       # less must not leave a ~/.lesshst behind

# --- 2. History --------------------------------------------------------------
HISTCONTROL=ignoreboth:erasedups
HISTSIZE=100000
HISTFILESIZE=200000
shopt -s histappend checkwinsize

# --- 3. Completion -----------------------------------------------------------
if ! declare -F _completion_loader >/dev/null && ! declare -F _comp_load >/dev/null; then
    [ -r /usr/share/bash-completion/bash_completion ] && . /usr/share/bash-completion/bash_completion
fi

# Tab: completes what is certain and lists the choices; Tab again walks through
# them on the command line, Shift+Tab walks back. Just go on typing to accept.
bind 'set show-all-if-ambiguous on'
bind 'set menu-complete-display-prefix on'
bind 'set print-completions-horizontally on'    # row by row, like Ubuntu's menu
bind 'set page-completions off'                 # no --More--
bind 'set completion-ignore-case on'
bind 'set mark-symlinked-directories on'
bind 'set colored-stats on'
bind 'set colored-completion-prefix on'
bind 'set bell-style none'
bind 'TAB: menu-complete'
bind '"\e[Z": menu-complete-backward'

# --- 4. Keys -----------------------------------------------------------------
# Up / Down: history that starts with what is already typed (both spellings of
# the arrows: normal and "application" mode).
bind '"\e[A": history-search-backward'
bind '"\e[B": history-search-forward'
bind '"\eOA": history-search-backward'
bind '"\eOB": history-search-forward'
# Words: Ctrl+arrows (Ubuntu, Windows) and Alt+arrows (macOS).
bind '"\e[1;5C": forward-word'
bind '"\e[1;5D": backward-word'
bind '"\e[1;3C": forward-word'
bind '"\e[1;3D": backward-word'
# Ctrl+Backspace, Ctrl+Delete (Alt+Backspace is readline's own).
bind '"\C-h": backward-kill-word'
bind '"\e[3;5~": kill-word'

# F1: tldr, else man, for the command being typed.
__ct_f1() {
    local -a w
    read -ra w <<< "${READLINE_LINE-}"
    local i=0
    while (( i < ${#w[@]} )); do
        case ${w[i]} in
            sudo|env|time|nohup|nice|command|exec) ;;
            -*)           (( i > 0 )) || break ;;
            [A-Za-z_]*=*) ;;
            *)            break ;;
        esac
        (( i++ ))
    done
    local cmd=${w[i]-}
    [[ $cmd ]] || return 0
    if __ct_has tldr && tldr "$cmd" 2>/dev/null; then return; fi
    man "$cmd" 2>/dev/null || echo "F1: no tldr page and no man page for '$cmd'"
}
bind -x '"\eOP": __ct_f1'

# --- 5. fzf and zoxide, if this machine has them -------------------------------
if __ct_has fzf; then
    if __ct_has fdfind; then
        export FZF_DEFAULT_COMMAND='fdfind --type f --hidden --exclude .git --exclude .vscode --exclude .vscode-shared --exclude .cache --exclude .config --exclude .local'
        export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
        export FZF_ALT_C_COMMAND=${FZF_DEFAULT_COMMAND/type f/type d}
    fi
    if [ -r /usr/share/doc/fzf/examples/key-bindings.bash ]; then
        . /usr/share/doc/fzf/examples/key-bindings.bash     # Debian's package
    else
        eval "$(fzf --bash 2>/dev/null)"                    # fzf 0.48 and newer
    fi
fi
if __ct_has zoxide && ! declare -F __zoxide_z >/dev/null; then eval "$(zoxide init bash)"; fi

# --- 6. Commands -------------------------------------------------------------
# unalias first: the machine's own .bashrc usually has `alias l='ls -CF'`, and an
# alias would be expanded inside the function definitions below.
unalias l la lss tree fin c top htop t tls ta tk tn gs gd gl 2>/dev/null

alias c='clear'
alias gs='git status'
alias gd='git diff'
alias gl='git log --graph'
alias grep='grep --color=auto'
__ct_has batcat && ! __ct_has bat && alias bat='batcat'
if __ct_has btop; then alias top='btop' htop='btop'
elif __ct_has htop; then alias top='htop'; fi

# l: list · la: with folder sizes · lss: the biggest last
if __ct_has eza; then
    alias l='eza -AlF --icons=always --group-directories-first'
    alias la='eza -AlF --icons=always --group-directories-first --total-size'
    alias lss='eza -AlF --icons=always --group-directories-first --total-size --sort=size --reverse'
else
    alias l='ls -lAhF --color=auto --group-directories-first'
    la()  { du -ahd1 -- "${1:-.}" 2>/dev/null | sort -k2; }
    lss() { du -ahd1 -- "${1:-.}" 2>/dev/null | sort -h; }
fi

# tree [N] [DIR]: N levels deep; tree1 ... tree9 = tree N
tree() {
    local depth=
    if [[ ${1-} =~ ^[0-9]+$ ]]; then depth=$1; shift; fi
    if __ct_has eza; then
        eza --tree --icons=always ${depth:+--level="$depth"} "$@"
    elif [[ $(type -P tree) ]]; then
        command tree -C ${depth:+-L "$depth"} "$@"
    else
        # Neither is installed: indent what find prints.
        ( cd -- "${1:-.}" && pwd &&
          find . -mindepth 1 ${depth:+-maxdepth "$depth"} -name .git -prune -o -mindepth 1 -print 2>/dev/null |
          LC_ALL=C sort | sed -e 's;^\./;;' -e 's;[^/]*/;    ;g' -e 's;^;    ;' )
    fi
}
for __ct_n in 1 2 3 4 5 6 7 8 9; do
    eval "tree$__ct_n() { tree $__ct_n \"\$@\"; }"
done
unset __ct_n

# fin TEXT: find by name, from the current folder
fin() {
    if [[ $# -ne 1 ]]; then echo "Usage: fin <text>   (searches from the current directory)"; return 1; fi
    if __ct_has fdfind; then fdfind --hidden --no-ignore -- "$1"
    else find . -iname "*$1*" 2>/dev/null; fi
}

if __ct_has tmux; then
    alias t='tmux'
    alias tls='tmux ls'
    tn() { tmux new -s "s$(date +%H%M%S)"; }
    ta() { tmux attach || echo "No tmux sessions found"; }
    tk() {
        if [[ ${TMUX-} ]]; then tmux kill-session; return; fi
        tmux ls 2>/dev/null || { echo "No tmux sessions found"; return 0; }
        local reply
        read -rp 'Kill ALL tmux sessions above? [y/N] ' reply
        if [[ $reply == [yY]* ]]; then tmux kill-server; fi
    }
fi

# --- 7. Prompt -----------------------------------------------------------------
#      ssh devkit  pi@raspberrypi ~/project
#     branch
#     ▸                       red after a command that failed
# Deliberately NOT the colours of the local prompt (shared/starship.toml): one
# look must tell which machine this is. Looks are set at the top of this file.
# \001 / \002 tell readline that the colour codes take no room on the screen.
__ct_git() {
    local b
    b=$(git symbolic-ref --short -q HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
    [[ $b ]] && printf '\n\001\e[33m\002%s\001\e[0m\002' "$b"
}
__ct_rc=0
(( EUID == 0 )) && ct_user_colour='1;31'
# The name you typed after sshp; without it, the address you came in by.
__ct_ip=${SSH_CONNECTION-}; __ct_ip=${__ct_ip#* * }; __ct_ip=${__ct_ip%% *}
__ct_host=${CLI_TWEAKS_HOST:-${__ct_ip:-$HOSTNAME}}
# First thing in PROMPT_COMMAND: keep the exit code, and write the history now --
# a dropped connection must not lose it.
PROMPT_COMMAND="__ct_rc=\$?; history -a${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
PS1='\[\e]0;$ct_badge $__ct_host: \w\a\]\n'                       # window title
PS1+='\[\e[${ct_badge_colour}m\] $ct_badge $__ct_host \[\e[0m\] '
PS1+='\[\e[${ct_user_colour}m\]\u@\h\[\e[0m\] '
PS1+='\[\e[${ct_path_colour}m\]'$ct_path'\[\e[0m\]'
__ct_has git && PS1+='$(__ct_git)'
PS1+='\n\[\e[1;$((__ct_rc ? 31 : 32))m\]▸\[\e[0m\] '
# WezTerm's Ctrl+B y (copy the last output) and Alt+PgUp / PgDn need these marks.
# ssh does not pass TERM_PROGRAM on; sshp does, under this name.
if [[ ${CLI_TWEAKS_TERM-} == WezTerm ]]; then
    PS1='\[\e]133;D;$__ct_rc\a\e]133;A\a\]'$PS1
    PS0='\e]133;C\a'
fi

# --- 8. keys + the greeting ------------------------------------------------------
# keys lists only what works on THIS machine: a row that starts with "?name "
# needs that program, and is left out without it (the last line names those).
__ct_can() {
    case $1 in
        fzf) declare -F fzf-file-widget >/dev/null ;;    # its key bindings, not just the program
        man) __ct_has tldr || __ct_has man ;;            # F1 is happy with either
        *)   __ct_has "$1" ;;
    esac
}
keys() {
    local line k d need missing='' pager=cat
    __ct_has less && pager='less -FRX'
    {
    while IFS= read -r line; do
        if [[ $line == '?'* ]]; then
            need=${line%% *}; need=${need#'?'}; line=${line#* }
            if ! __ct_can "$need"; then
                [[ " $missing " == *" $need "* ]] || missing+="${missing:+ }$need"
                continue
            fi
        fi
        case $line in
            '# '*)   printf '\e[34m%s\e[0m\n' "${line#'# '}" ;;
            *$'\t'*) k=${line%%$'\t'*} d=${line#*$'\t'}
                     printf '  \e[36m%s\e[0m%*s%s\n' "$k" $(( 26 - ${#k} )) '' "$d" ;;
            *)       printf '%s\n' "$line" ;;
        esac
    done <<'KEYS'
# cli_tweaks, remote profile · for this session only

# COMMANDS
l  la  lss	list files · + folder sizes · biggest last
tree [N] [DIR]	tree, N levels deep · tree1 … tree9 = tree N
fin TEXT	find files by name, from the current folder
?git gs  gd  gl	git status · git diff · git log graph
c	clear the screen
?tmux t  tls  ta  tn  tk	tmux · list · attach · new · kill
?zoxide z PART	jump to a visited folder
?bat bat FILE	show a file with syntax colours
?btop top  htop	btop system monitor

# TYPING A COMMAND
Tab	complete; the choices show up right away
Tab again  Shift+Tab	next · previous choice; keep typing to accept it
↑  ↓	history starting with what you typed
Ctrl+R	search the history
Ctrl+← →  or  Alt+← →	jump one word
Ctrl+Backspace	delete the word on the left (Alt+Backspace too)
Ctrl+Delete	delete the word on the right
?fzf Ctrl+T  Alt+C	fzf: file · folder to cd into
?man F1	tldr or man for the command you are typing

# THE CONNECTION
Enter  ~  .	drop a session that hangs
plain shell	sudo -i, tmux panes and ssh from here are not tweaked
KEYS
    if [[ $missing ]]; then
        printf '\nNot on this machine, so not listed: %s\n' "$missing"
    fi
    } | $pager
}

if [[ -t 1 && ${CLI_TWEAKS_BANNER-1} != 0 ]]; then
    printf '\e[35m=^.^=\e[0m \e[33mcli_tweaks\e[0m on %s%s for this session only · type \e[34mkeys\e[0m for every hotkey\n' \
        "$__ct_host" "$([[ $__ct_ip && $__ct_ip != "$__ct_host" ]] && echo " ($__ct_ip)")"
fi
