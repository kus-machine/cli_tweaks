# ============================================================================
# cli_tweaks -- ~/.zshrc for macOS (zsh)
# ----------------------------------------------------------------------------
# Deployed by  macos/install.sh --configs. The Ubuntu setup
# (Ubuntu24/configs/.bashrc + .bash_aliases + .blerc) is the canonical one;
# this file reproduces it in zsh. docs/PARITY.md lists what matches.
#
# Machine-local lines (PATH additions of other installers, secrets, your own
# aliases) go in ~/.zshrc.local -- sourced near the end of this file and never
# deployed, captured or removed by cli_tweaks. Do NOT append them here: the
# next --configs run replaces this whole file.
#
# Every tool is guarded (`command -v`), so a partial install never breaks the
# shell. ~/.zprofile (Homebrew's `brew shellenv`) is not ours and not touched.
#
# Order that matters:
#   compinit  ->  fzf  ->  zoxide      (both register completions with compdef)
#   zsh-syntax-highlighting LAST       (it wraps the widgets that exist then)
# ============================================================================

# Homebrew: /opt/homebrew on Apple Silicon, /usr/local on Intel. ~/.zprofile
# normally has put it on PATH already; -U keeps PATH free of duplicates when a
# shell is started from a shell.
# Added only when missing, never moved to the front again: a zsh started from
# an activated Python venv must keep the venv's python ahead of Homebrew's.
typeset -U path PATH
for __d in /usr/local/bin /opt/homebrew/bin; do
    (( ${path[(I)$__d]} )) || path=($__d $path)
done
unset __d
export EDITOR=nano

# Emacs keys on the line (Ctrl+A/E/K ...). Said out loud: zsh would switch to
# vi keys by itself if $EDITOR ever contained "vi".
bindkey -e


# ---------------------------------------------------------------------------
# History  --  big, no duplicates, shared live between every open window
# ---------------------------------------------------------------------------
HISTSIZE=100000
SAVEHIST=100000
HISTFILE=~/.zsh_history
setopt HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE
# SHARE_HISTORY: each command is written to the file right away AND read by
# the other windows before their next prompt -- Ubuntu's `history_share`.
# (INC_APPEND_HISTORY was set here too; zsh's manual says to use one or the
# other, and SHARE_HISTORY already includes it.)
setopt SHARE_HISTORY
setopt EXTENDED_HISTORY
setopt HIST_FCNTL_LOCK


# ---------------------------------------------------------------------------
# Completion  (first Tab: complete + list the choices, second Tab: pick one)
# ---------------------------------------------------------------------------
# Before fzf and zoxide: both call `compdef`, which compinit defines.
autoload -Uz compinit
compinit

unsetopt MENU_COMPLETE         # the first Tab never picks a choice by itself
setopt AUTO_MENU               # ... the second one opens the menu (see below)
setopt COMPLETE_IN_WORD        # bash-style behavior

# File colours for the completion list -- and for eza, which reads LS_COLORS
# too. cpp / h files in cyan.
LS_COLORS="di=34:ln=36:so=35:pi=33:ex=32:bd=33;01:cd=33;01:su=37;41:sg=30;43:tw=30;42:ow=34;42:"
LS_COLORS="${LS_COLORS}*.cpp=36:*.h=36:*.hpp=36:*.c=36:*.cc=36:*.cxx=36:"
export LS_COLORS
# `ma` = the highlighted menu item: Tokyo Night's #283457, as in .blerc; the
# nearest 256-colour shade where there is no truecolor (Terminal.app).
if [[ $COLORTERM == (truecolor|24bit) ]]; then
    zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS} 'ma=48;2;40;52;87'
else
    zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS} 'ma=48;5;237'
fi

# Tab completes the common part; when several choices are left they are
# listed right away. The second Tab opens the menu, as ble.sh does on Ubuntu:
# Tab / Shift+Tab / arrows walk the choices, Enter takes the highlighted one
# (without running the command), Esc leaves and puts the line back.
bindkey '^I' complete-word
if zmodload zsh/complist 2>/dev/null; then       # brings the menuselect keymap
    zstyle ':completion:*' menu select
    bindkey -M menuselect '^[[Z' reverse-menu-complete    # Shift+Tab
    bindkey -M menuselect '^['   send-break               # Esc
    # Spelled out because Esc is a key of its own here: both forms an arrow
    # can arrive in must stay longer matches of it.
    for __k in '^[[' '^[O'; do
        bindkey -M menuselect "${__k}A" up-line-or-history
        bindkey -M menuselect "${__k}B" down-line-or-history
        bindkey -M menuselect "${__k}C" forward-char
        bindkey -M menuselect "${__k}D" backward-char
    done
    unset __k
fi


# ---------------------------------------------------------------------------
# Inline autosuggestions  (grey text after the cursor)
# ---------------------------------------------------------------------------
# zsh-autosuggestions = ble.sh's auto-complete on Ubuntu = PSReadLine's
# InlinePrediction on Windows. → / End / Ctrl+F accept it, Alt+→ / Alt+F take
# one word. Grey 242 on all three platforms: it must read as "not typed yet".
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=242'
for __f in /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
           /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
    [[ -f $__f ]] && { source "$__f"; break; }
done
unset __f


# ---------------------------------------------------------------------------
# fzf  --  Ctrl+T file · Ctrl+R history · Alt+C cd · `**` then Tab
# ---------------------------------------------------------------------------
# Backend: fd, skipping VCS/editor/cache dirs and ~/.config, ~/.local so
# Ctrl+T from $HOME is not drowned in app state. The SAME exclude list is in
# Ubuntu24/configs/.bashrc and the Windows profile -- change all three.
# Only when fd is installed: pointing fzf at a missing command would leave
# Ctrl+T / Alt+C with an empty list instead of fzf's own file walker.
if command -v fd >/dev/null 2>&1; then
    __fd_excludes=""
    for __d in .git .vscode .vscode-shared .cache .config .local; do
        __fd_excludes+=" --exclude $__d"
    done
    export FZF_DEFAULT_COMMAND="fd --type f --hidden$__fd_excludes"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND="fd --type d --hidden$__fd_excludes"
    unset __fd_excludes __d
fi

# Previews, shown on the side of each picker (Ctrl+/ hides / shows them):
#   Ctrl+T  the file with syntax colours + line numbers (bat), or a folder's tree
#   Alt+C   the tree of the folder under the cursor (eza, 2 levels)
#   Ctrl+R  the whole command, wrapped -- long ones are cut off in the list
# bat's colours: "tokyonight_night" (shared/bat/themes, deployed by --configs);
# another one for previews and `bat` alike: `export BAT_THEME=synthwave84` in
# ~/.zshrc.local. Falls back to "ansi" when the theme file is missing, and
# without bat or eza to head / ls.
if command -v bat >/dev/null 2>&1; then
    if [[ -z ${BAT_THEME-} ]]; then
        if [[ -f ${XDG_CONFIG_HOME:-$HOME/.config}/bat/themes/tokyonight_night.tmTheme ]]; then
            export BAT_THEME=tokyonight_night
        else
            export BAT_THEME=ansi
        fi
    fi
    __fzf_file='bat --color=always --style=numbers --line-range=:300 {}'
else
    __fzf_file='head -300 {}'
fi
if command -v eza >/dev/null 2>&1; then
    __fzf_dir='eza --tree --level=2 --icons=always --color=always {} | head -200'
else
    __fzf_dir='ls -la {}'
fi
export FZF_CTRL_T_OPTS="--preview '[[ -d {} ]] && $__fzf_dir || $__fzf_file' --preview-window 'right,60%,border-left' --bind 'ctrl-/:toggle-preview'"
export FZF_ALT_C_OPTS="--preview '$__fzf_dir' --preview-window 'right,50%,border-left' --bind 'ctrl-/:toggle-preview'"
# {2..}: the history line without its leading number
# (printf, not echo: zsh's echo would act on a \n or \c inside the command)
export FZF_CTRL_R_OPTS="--preview 'printf \"%s\\n\" {2..}' --preview-window 'down,4,wrap,border-top' --bind 'ctrl-/:toggle-preview'"
unset __fzf_file __fzf_dir

# Key bindings + completion straight from the binary (fzf >= 0.48). This is
# all the old ~/.fzf.zsh did, so that file is no longer needed.
if command -v fzf >/dev/null 2>&1; then
    source <(fzf --zsh 2>/dev/null)
fi


# ---------------------------------------------------------------------------
# Keys on the line
# ---------------------------------------------------------------------------
# Word jumps: Alt+← / Alt+→  (the Mac habit, and the owner's choice
# 2026-12-21 -- on Ubuntu/Windows it is Ctrl+← →, which macOS itself takes for
# switching Spaces). Three spellings, because terminals disagree:
#   ^[[1;3D / ^[[1;3C   WezTerm, iTerm2 (xterm-style "Alt+arrow")
#   ^[b / ^[f           Terminal.app with "Use Option as Meta key"
#   ^[[1;5D / ^[[1;5C   Ctrl+← → -- works too once macOS's Mission Control
#                       shortcuts are off (System Settings > Keyboard >
#                       Keyboard Shortcuts > Mission Control)
# emacs-forward-word, not zsh's forward-word: it stops at the END of the word,
# like bash on Ubuntu and like Option+→ everywhere else on a Mac (zsh's own
# jumps on to the start of the next word). Both take one word of the grey
# suggestion.
bindkey '^[[1;3D' backward-word
bindkey '^[[1;3C' emacs-forward-word
bindkey '^[b'     backward-word
bindkey '^[f'     emacs-forward-word
bindkey '^[[1;5D' backward-word
bindkey '^[[1;5C' emacs-forward-word

# Word deletion. "Backspace" is the Mac's ⌫ Delete key, "Delete" is Fn+⌫.
#   Alt+Backspace   ^[^?      word on the left
#   Ctrl+Backspace  ^H        the same (Terminal.app cannot tell it from a
#                             plain Backspace; WezTerm can)
#   Alt+Delete      ^[[3;3~   word on the right     (also Alt+D)
#   Ctrl+Delete     ^[[3;5~   the same
bindkey '^[^?'    backward-kill-word
bindkey '^H'      backward-kill-word
bindkey '^[[3;3~' kill-word
bindkey '^[[3;5~' kill-word
bindkey '^[d'     kill-word
bindkey '^[[3~'   delete-char            # Delete (unbound in zsh by default)

# Home / End (Fn+← / Fn+→ on a Mac keyboard), both spellings.
bindkey '^[[H' beginning-of-line
bindkey '^[OH' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[OF' end-of-line

# Make zsh treat / as a word separator (like bash): a word jump stops at each
# part of a path.
WORDCHARS='*?_[]~=&;!#$%^(){}<>'

# UP/DOWN: prefix history search on everything typed so far, cursor at the end
# -- the same as bash/ble.sh on Ubuntu and PSReadLine on Windows.
# NOT zsh's `history-search-backward`: that one matches only the FIRST WORD of
# the line, so `git com`+UP would walk through every `git ...` command.
# Both the CSI (^[[A) and the application-mode (^[OA) arrow sequences are bound.
autoload -U up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search

# Alt+W: copy the line being typed to the clipboard (Ubuntu: the same key in
# ble.sh). With a region marked (Alt+Space, then move) only that part.
# Alt+Space, because zsh's own mark key, Ctrl+Space, is macOS's "switch input
# source" as soon as there are two keyboard layouts.
bindkey '^[ ' set-mark-command
# print -n: a trailing newline would submit the line when pasted.
__cli_tweaks_copy_line() {
    local text=$BUFFER
    if (( REGION_ACTIVE )); then
        if (( MARK < CURSOR )); then
            text=${BUFFER[MARK+1,CURSOR]}
        else
            text=${BUFFER[CURSOR+1,MARK]}
        fi
        REGION_ACTIVE=0
    fi
    [[ -n $text ]] || return 0
    print -rn -- "$text" | pbcopy
    zle -M "copied ${#text} characters"
}
if command -v pbcopy >/dev/null 2>&1; then
    zle -N __cli_tweaks_copy_line
    bindkey '^[w' __cli_tweaks_copy_line
fi

# F1: tldr examples for the command on the line being typed, tried as
# "cmd-subcommand" first (git commit -> git-commit), then "cmd", then man.
# Words that only wrap the real command are skipped first -- sudo, env, time,
# nohup, nice, command, exec, VAR=value and their -options -- so
# "sudo brew install" explains brew, not sudo. The line is left untouched.
# (On a Mac laptop F1 is Fn+F1, unless "Use F1, F2, etc. keys as standard
# function keys" is on in System Settings > Keyboard.)
__cli_tweaks_f1() {
    local -a w
    w=(${(z)BUFFER})
    local i=1
    while (( i <= $#w )); do
        case $w[i] in
            sudo|doas|env|time|nohup|nice|command|exec|builtin|noglob) ;;
            -*)                 (( i > 1 )) || break ;;   # options of the wrapper
            [A-Za-z_]*=*)       ;;                        # VAR=value
            *)                  break ;;
        esac
        (( i++ ))
    done
    local cmd=${w[i]-} sub=${w[i+1]-}
    [[ -n $cmd ]] || return 0   # empty line: nothing to explain
    zle -I                      # output goes above; zle redraws the line after
    if command -v tldr >/dev/null 2>&1; then
        if [[ -n $sub && $sub != -* ]] && tldr "$cmd-$sub" 2>/dev/null; then return 0; fi
        tldr "$cmd" 2>/dev/null && return 0
    fi
    # a widget's stdin is not the terminal; man's pager needs it
    man "$cmd" </dev/tty 2>/dev/null || print "F1: no tldr page and no man page for '$cmd'"
}
zle -N __cli_tweaks_f1
bindkey '^[OP'   __cli_tweaks_f1
bindkey '^[[11~' __cli_tweaks_f1


# ---------------------------------------------------------------------------
# Aliases and helpers  --  the same set as bash (Ubuntu) and pwsh (Windows)
# ---------------------------------------------------------------------------
alias c="clear"

alias gs='git status'
alias gd='git diff'
alias gl='git log --graph'

# eza is colored ls with icons.
# No -h here: for eza that is --header (a column-title row), not ls's
# "human-readable" -- eza prints human-readable sizes by default.
if command -v eza >/dev/null 2>&1; then
    alias ls='eza'
    alias l='eza -AlF --icons=always --group-directories-first'
    alias la='eza -AlF --icons=always --group-directories-first --total-size'
    alias lss='eza -AlF --icons=always --group-directories-first --total-size --sort=size --reverse'
fi

# tree [depth] [args...] -- eza's tree view; a leading number is the depth:
#   tree 3 /etc  ==  eza --tree --level=3 /etc
# tree1 .. tree9 are shorthands: tree3 /etc == tree 3 /etc. Same as Ubuntu.
# Shadows the brew `tree` binary interactively; `command tree` still reaches it.
# unalias first: an alias would be expanded inside the definition below, and
# would win over the function at call time.
# Without eza it falls back to the classic tree(1) (-L = depth).
unalias tree 2>/dev/null
tree() {
    local -a depth
    if [[ ${1-} == <-> ]]; then
        depth=($1)
        shift
    fi
    if command -v eza >/dev/null 2>&1; then
        eza --tree --icons=always ${depth:+--level=$depth[1]} "$@"
    else
        command tree -C ${depth:+-L} $depth "$@"
    fi
}
tree1() { tree 1 "$@"; }
tree2() { tree 2 "$@"; }
tree3() { tree 3 "$@"; }
tree4() { tree 4 "$@"; }
tree5() { tree 5 "$@"; }
tree6() { tree 6 "$@"; }
tree7() { tree 7 "$@"; }
tree8() { tree 8 "$@"; }
tree9() { tree 9 "$@"; }

# fin <pattern> -- recursive find from the CURRENT directory, hidden and
# git-ignored files included. Same as on Ubuntu and Windows: fd, falling back
# to find(1). The pattern is fd's: a case-smart regex, matched anywhere in the
# name. To search the whole disk, cd / first.
fin() {
    if [[ $# -ne 1 ]]; then
        echo "Usage: fin <pattern>   (searches from the current directory)"
        return 1
    fi
    if command -v fd >/dev/null 2>&1; then
        fd --hidden --no-ignore -- "$1"
    else
        find . -iname "*$1*" 2>/dev/null
    fi
}

if command -v btop >/dev/null 2>&1; then
    alias top="btop"
    alias htop="btop"
fi

# tmux shortcuts
alias t="tmux"
alias tls="tmux ls"
ta() {
    local session
    session=$(tmux ls -F "#{session_name}" 2>/dev/null | head -n 1)
    if [ -z "$session" ]; then
        echo "No tmux sessions found"
    else
        tmux attach -t "$session"
    fi
}
# tk: inside tmux, kill the current session. Outside tmux the only target is
# the whole server, i.e. EVERY session -- so list them and ask first.
tk() {
    if [ -n "$TMUX" ]; then
        tmux kill-session -t "$(tmux display-message -p '#S')"
    else
        tmux ls 2>/dev/null || { echo "No tmux sessions found"; return 0; }
        local reply
        printf 'Kill ALL tmux sessions above? [y/N] '
        read -r reply
        if [[ $reply == [yY]* ]]; then
            tmux kill-server
        fi
    fi
}
tn() {
    tmux new -s "s$(date +%H%M%S)"
}

# sshp HOST -- ssh that brings the macros, keys and an "ssh HOST" prompt along
# for that one session; nothing is installed over there. Same arguments as ssh.
sshp() {
    local script=${XDG_CONFIG_HOME:-$HOME/.config}/cli_tweaks/remote/sshp
    if [[ ! -f $script ]]; then
        echo "sshp: $script is missing (run install.sh --configs)"
        return 1
    fi
    bash "$script" "$@"
}
compdef sshp=ssh        # Tab: the same hosts and options as ssh

# ---------------------------------------------------------------------------
# Prompt, smart cd, less
# ---------------------------------------------------------------------------
# Fallback prompt, used only when starship is not installed:
# username green, full current dir cyan.
PS1="%F{green}%n@%m%f:%F{cyan}%~%f %# "

# starship -- the same prompt as on Ubuntu and Windows (shared/starship.toml,
# deployed to ~/.config/starship.toml by --starship).
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init zsh)"
fi

# zoxide: `z <part of a path>` jumps to the best-matching folder you have
# visited, `zi` picks one with fzf. It learns through a chpwd hook, so the
# prompt (starship or not) does not matter.
if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi

# less (git log, git diff, man, `keys`) reads LETTERS, so on the Ukrainian
# layout "q" arrives as "й" and nothing happens. shared/lesskey binds each
# Cyrillic letter to the command of the Latin one on the same cap (d = в,
# q = й ...). Needs less >= 582: macOS 15 ships 581, which ignores this
# variable -- `brew install less` (part of macos/install.sh --packages).
if [[ -z ${LESSKEYIN-} && -f ${XDG_CONFIG_HOME:-$HOME/.config}/cli_tweaks/lesskey ]]; then
    export LESSKEYIN=${XDG_CONFIG_HOME:-$HOME/.config}/cli_tweaks/lesskey
fi


# ===========================================================================
# Startup banner + `keys` cheatsheet
# ===========================================================================
# A reminder of what this setup can do, because the macros are easy to forget.
#   cli_tweaks_banner   the cat + the most-used commands, once per new
#                       terminal (see the guard further down)
#   keys                every command and hotkey, via less. The text is
#                       macos/keys.txt, deployed to ~/.config/cli_tweaks/
#                       (keys --stay: less waits for q -- WezTerm's Ctrl+B ?)
# The zsh twin of the bash functions in Ubuntu24/configs/.bash_aliases; the
# look is the same. When a macro or hotkey changes, update macos/keys.txt
# (and the banner rows below if it is a headline one).
#
# Keys are written out the way they are printed on the keyboard (Ctrl+T,
# Alt+C, Cmd+V), arrows as ← ↑ → ↓. "Alt" is the Option ⌥ key.
#
# Colours are the Tokyo Night values, sent as truecolor when the terminal says
# it supports it ($COLORTERM -- WezTerm does, Terminal.app does not) and as
# the nearest 256-colour index otherwise.

# __cli_tweaks_fg <hex rrggbb> <256-colour fallback>  -- prints the escape
__cli_tweaks_fg() {
    if [[ ${COLORTERM-} == (truecolor|24bit) ]]; then
        printf '\e[38;2;%d;%d;%dm' 0x${1[1,2]} 0x${1[3,4]} 0x${1[5,6]}
    else
        printf '\e[38;5;%sm' $2
    fi
}

# __cli_tweaks_in_wezterm -- true in a WezTerm pane, not inside tmux there.
__cli_tweaks_in_wezterm() {
    [[ ${TERM_PROGRAM-} == WezTerm && -z ${TMUX-} ]]
}

# __cli_tweaks_pad <text> <width>  -- spaces that pad <text> to <width>.
# Not printf %-20s: ${#text} counts characters, so the arrows line up.
__cli_tweaks_pad() {
    local n=$(( $2 - ${#1} ))
    (( n > 0 )) && printf '%*s' $n ''
    return 0
}

# __cli_tweaks_colour_cmd <text> <cmd> <arg> <key> <sep>
# Prints the banner's command column with each word in its own colour, picked
# by what the word looks like -- so a new banner row needs no markup:
#   Ctrl+… Alt+… Shift+… Cmd+… F1 ← ↑ → ↓   a key         -> <key>
#   DIR TEXT CMD (all capitals)              an argument   -> <arg>
#   ·                                        a separator   -> <sep>
#   anything else                            a command     -> <cmd>
__cli_tweaks_colour_cmd() {
    emulate -L zsh
    local rest=$1 c_cmd=$2 c_arg=$3 c_key=$4 c_sep=$5 reset=$'\e[0m'
    local ws tok col
    local -a match mbegin mend
    while [[ $rest =~ '^([[:space:]]*)([^[:space:]]+)(.*)$' ]]; do
        ws=$match[1] tok=$match[2] rest=$match[3]
        if [[ $tok == '·' ]]; then
            col=$c_sep
        elif [[ $tok == (Ctrl|Alt|Shift|Cmd)+* || $tok == F<-> || $tok == [←↑→↓] ]]; then
            col=$c_key
        elif [[ $tok =~ '^[[:upper:]]+$' ]]; then
            col=$c_arg
        else
            col=$c_cmd
        fi
        printf '%s%s%s%s' "$ws" "$col" "$tok" "$reset"
    done
}

cli_tweaks_banner() {
    emulate -L zsh
    local cols=${COLUMNS:-80}

    local cat_c title_c cmd_c arg_c key_c sep_c desc_c name_c reset=$'\e[0m'
    cat_c=$(__cli_tweaks_fg bb9af7 141)     # magenta  the cat
    title_c=$(__cli_tweaks_fg ff9e64 215)   # orange   the title line
    cmd_c=$(__cli_tweaks_fg 7aa2f7 111)     # blue     commands
    arg_c=$(__cli_tweaks_fg 565f89 60)      # grey     ARGS you fill in
    key_c=$(__cli_tweaks_fg bb9af7 141)     # magenta  keys to press
    sep_c=$(__cli_tweaks_fg 565f89 60)      # grey     the · separators
    desc_c=$(__cli_tweaks_fg a9b1d6 146)    # soft fg  what it does
    name_c=$(__cli_tweaks_fg e0af68 179)    # yellow   the name, and the keys row

    # Too narrow for the cat (it needs 79 columns): one line, or nothing.
    if (( cols < 40 )); then
        return 0
    elif (( cols < 79 )); then
        printf '%s=^.^=%s %scli_tweaks%s %s· type%s %skeys%s %sfor every hotkey%s\n' \
            "$cat_c" "$reset" "$title_c" "$reset" "$desc_c" "$reset" \
            "$cmd_c" "$reset" "$desc_c" "$reset"
        return 0
    fi

    # ASCII cat by hjw (Hayley Jane Wakenshaw); her "hjw" signature in the
    # box was replaced by the owner's name, credited here instead.
    local -a art
    art=("${(@f)$(<<'CAT'
  ,-.       _,---._ __  / \
 /  )    .-'       `./ /   \
(  (   ,'            `/    /|
 \  `-"             \'\   / |
  `.              ,  \ \ /  |
   /`.          ,'-`----Y   |
  (            ;        |   '
  |  ,-.    ,-'  Andrii |  /
  |  | (   |    Pavliuk | /
  )  |  \  `.___________|/
  `--'   `--'
CAT
)}")

    # WezTerm has its tabs and splits on the keys; with tmux they are commands.
    local tabs_row=$'t  ta  tn  tk\ttmux · attach · new · kill'
    # Alt+Z (zoom) gets a row of its own there -- the owner's favourite.
    local -a zoom_row=()
    if __cli_tweaks_in_wezterm; then
        tabs_row=$'Alt+T  Alt+\\  Alt+-\ttab · split right · below'
        zoom_row=($'Alt+Z\tzoom this pane and back')
    fi

    # Right-hand column: rows 3.. are "command<TAB>what it does"; the last
    # one, below the cat, is `keys` -- in the name's yellow, so it reads as "and
    # here is where the full instructions continue" rather than one more item.
    local -a rows
    rows=(
        ''
        ''
        $'l  la  lss\tlist · +sizes · by size'
        $'tree3 DIR\ttree, 3 levels (tree1…9)'
        $'fin TEXT\tfind by name, from here'
        $'z PART\tjump to a visited folder'
        $'gs  gd  gl\tgit status · diff · log'
        "$tabs_row"
        "${zoom_row[@]}"
        $'Ctrl+T Ctrl+R Alt+C\tfzf: file · history · cd'
        $'↑  →  Alt+W\thistory · accept · copy'
        $'F1  ·  tldr CMD\texamples for a command'
        $'keys\tall commands & hotkeys'
    )

    local i line cmd desc
    for (( i = 1; i <= $#rows; i++ )); do
        line=${art[i]-}
        # Colour the name inside the box separately from the cat outline.
        line=${line//Andrii/${name_c}Andrii${cat_c}}
        line=${line//Pavliuk/${name_c}Pavliuk${cat_c}}
        printf '%s%s%s' "$cat_c" "$line" "$reset"
        if (( i == 1 )); then
            __cli_tweaks_pad "${art[i]}" 31
            printf '%scli_tweaks · github.com/kus-machine/cli_tweaks%s' "$title_c" "$reset"
        elif [[ -n ${rows[i]-} ]]; then
            __cli_tweaks_pad "${art[i]-}" 31
            cmd=${rows[i]%%$'\t'*} desc=${rows[i]#*$'\t'}
            if (( i == $#rows )); then                # keys: one colour, all yellow
                printf '%s%s%s' "$name_c" "$cmd" "$reset"
                __cli_tweaks_pad "$cmd" 21
                printf '%s%s%s' "$name_c" "$desc" "$reset"
            else
                __cli_tweaks_colour_cmd "$cmd" "$cmd_c" "$arg_c" "$key_c" "$sep_c"
                __cli_tweaks_pad "$cmd" 21
                printf '%s%s%s' "$desc_c" "$desc" "$reset"
            fi
        fi
        printf '\n'
    done
}

# keys -- the full cheatsheet. Taller than a small window, so it goes through
# `less -FRX`: quits by itself when it fits on one screen (-F), keeps colours
# (-R) and leaves the text on screen afterwards (-X).
#
# The text file's format (the same as windows/keys.txt and Ubuntu's heredoc):
# "# Heading", blank lines, or "keys<TAB>description" -- an empty key
# ("<TAB>more text") continues the description on the next line.
# "@only tmux" / "@only wezterm" ... "@all": a block for one terminal.
keys() {
    emulate -L zsh
    local file=${XDG_CONFIG_HOME:-$HOME/.config}/cli_tweaks/keys.txt
    if [[ ! -r $file ]]; then
        print -u2 "keys: $file is missing (macos/install.sh --configs deploys it)"
        return 1
    fi
    local head_c key_c desc_c reset=$'\e[0m'
    local -a pager
    pager=(less -FRX)
    [[ ${1-} == --stay ]] && pager=(less -RX)
    local term=tmux want= line k d
    __cli_tweaks_in_wezterm && term=wezterm
    head_c=$(__cli_tweaks_fg 7aa2f7 111)
    key_c=$(__cli_tweaks_fg 73daca 79)
    desc_c=$(__cli_tweaks_fg a9b1d6 146)

    while IFS= read -r line; do
        if [[ $line == '@only '* ]]; then
            want=${line#@only }; continue
        elif [[ $line == @all ]]; then
            want=; continue
        elif [[ -n $want && $want != $term ]]; then
            continue
        fi
        if [[ $line == '# '* ]]; then
            printf '%s%s%s\n' "$head_c" "${line#'# '}" "$reset"
        elif [[ $line == *$'\t'* ]]; then
            k=${line%%$'\t'*} d=${line#*$'\t'}
            printf '  %s%s%s' "$key_c" "$k" "$reset"
            __cli_tweaks_pad "$k" 26
            printf '%s%s%s\n' "$desc_c" "$d" "$reset"
        else
            printf '%s\n' "$line"
        fi
    done < $file | $pager
}


# ---------------------------------------------------------------------------
# WezTerm: prompt / output marks (OSC 133)
# ---------------------------------------------------------------------------
# WezTerm's Ctrl+B y (copy the last command's output), Alt+PgUp / Alt+PgDn
# (jump between commands) and a 4× click (one command's whole output) need the
# shell to mark where each prompt and each command's output begins.
# 133;D = the previous command ended (with its exit code), 133;A = a prompt
# starts here, 133;C = the command's output starts here. Inside tmux,
# TERM_PROGRAM is tmux: no marks.
if [[ ${TERM_PROGRAM-} == WezTerm ]]; then
    autoload -Uz add-zsh-hook
    __cli_tweaks_osc133_precmd()  { printf '\e]133;D;%s\a\e]133;A\a' $? }
    __cli_tweaks_osc133_preexec() { printf '\e]133;C\a' }
    # precmd: put it FIRST, so $? is still the command's exit code.
    precmd_functions=(__cli_tweaks_osc133_precmd $precmd_functions)
    add-zsh-hook preexec __cli_tweaks_osc133_preexec
fi


# ---------------------------------------------------------------------------
# Machine-local additions  --  ~/.zshrc.local
# ---------------------------------------------------------------------------
# macos/install.sh --configs replaces this whole file, so anything appended to
# it by hand or by other installers (nvm, conda, cargo, Antigravity, ...) is
# lost on the next deploy. Put such lines in ~/.zshrc.local instead: it is
# never deployed, captured or removed by cli_tweaks, and it is sourced here,
# after everything above, so it can override any of it.
if [[ -f $HOME/.zshrc.local ]]; then
    source "$HOME/.zshrc.local"
fi


# ---------------------------------------------------------------------------
# Startup banner  (the cat + key macros; `keys` prints the full cheatsheet)
# ---------------------------------------------------------------------------
# Once per new TERMINAL, not once per shell:
#   * inside tmux, only in the very first pane of a new session -- not on
#     splits or new windows;
#   * outside tmux, only in a top-level shell (SHLVL 1), so typing `zsh`
#     inside zsh stays quiet. In WezTerm that is every new tab; its splits
#     come with CLI_TWEAKS_BANNER=0 (shared/wezterm.lua);
#   * never when output is not a terminal.
# After ~/.zshrc.local, so `CLI_TWEAKS_BANNER=0` there switches it off.
if [[ ${CLI_TWEAKS_BANNER-1} != 0 && -t 1 ]]; then
    if [[ -n ${TMUX-} ]]; then
        [[ $(tmux display -p -t "${TMUX_PANE-}" '#{session_windows}#{window_panes}' 2>/dev/null) == 11 ]] &&
            cli_tweaks_banner
    elif (( ${SHLVL:-1} <= 1 )); then
        cli_tweaks_banner
    fi
fi


# ---------------------------------------------------------------------------
# Syntax highlighting  --  MUST stay the last thing in this file
# ---------------------------------------------------------------------------
# zsh-syntax-highlighting wraps the ZLE widgets that exist when it is sourced;
# widgets created after it (fzf's, the history-search ones above) would not
# refresh the highlighting.
#
# Colours: the Tokyo Night palette of Ubuntu's ~/.blerc, kind for kind -- hue
# only, no bold / underline / background blocks. Change a colour there too.
# A terminal without truecolor (Terminal.app) gets the nearest of its 256
# colours through zsh/nearcolor; without that module zsh would send escapes
# such a terminal shows as random colours.
for __f in /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
           /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
    [[ -f $__f ]] && { source "$__f"; break; }
done
unset __f
if (( ${+ZSH_HIGHLIGHT_STYLES} )); then
    [[ ${COLORTERM-} == (truecolor|24bit) ]] || zmodload zsh/nearcolor 2>/dev/null
    ZSH_HIGHLIGHT_STYLES+=(
        # --- the command word ---
        command                 'fg=#7aa2f7'    # external command: git, ls, ...
        hashed-command          'fg=#7aa2f7'
        builtin                 'fg=#7dcfff'    # shell builtin: cd, echo, export
        function                'fg=#73daca'    # your functions (tree, fin, ta, ...)
        alias                   'fg=#73daca'    # your aliases   (l, la, gs, ...)
        global-alias            'fg=#73daca'
        suffix-alias            'fg=#565f89'
        reserved-word           'fg=#bb9af7'    # if, for, while, function
        precommand              'fg=#7dcfff'    # sudo, command, noglob
        autodirectory           'fg=#7aa2f7'    # bare path = implicit cd
        unknown-token           'fg=#f7768e'    # no such command
        # --- syntax ---
        default                 'none'          # plain arguments stay foreground
        single-quoted-argument  'fg=#9ece6a'    # 'string'
        double-quoted-argument  'fg=#9ece6a'    # "string"
        dollar-quoted-argument  'fg=#9ece6a'    # $'string'
        back-quoted-argument    'fg=#9ece6a'
        back-double-quoted-argument   'fg=#bb9af7'   # \" inside "..."
        back-dollar-quoted-argument   'fg=#bb9af7'   # \n inside $'...'
        dollar-double-quoted-argument 'fg=#e0af68'   # $var inside "..."
        assign                  'fg=#e0af68'    # VAR=value
        globbing                'fg=#e0af68'    # * ? [abc]
        history-expansion       'fg=#ff9e64'    # !!, !$
        commandseparator        'fg=#89ddff'    # | ; && ||
        redirection             'fg=#89ddff'    # > >> <
        comment                 'fg=#565f89'    # trailing comment
        single-hyphen-option    'fg=#7dcfff'    # -x
        double-hyphen-option    'fg=#7dcfff'    # --flag
        arithmetic-expansion    'fg=#7dcfff'    # $(( ... ))
        command-substitution-delimiter 'fg=#89ddff'  # $( )
        process-substitution-delimiter 'fg=#89ddff'  # <( )
        # --- words that name something on disk (no underline) ---
        path                    'none'
        path_prefix             'none'
    )
fi
