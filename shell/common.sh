# shellcheck shell=sh
# Settings shared by bash and zsh on every machine.
#
# The line above makes the checker read this file as plain sh, which is what
# keeps bash-only or zsh-only syntax out of it.
#
# Sourced by shell/bash.sh and shell/zsh.sh, which set $DOTFILES first. Nothing
# here may be bash-only or zsh-only, and nothing may depend on which machine
# this is: differences are decided by what the machine has (uname, which ls),
# and one machine's own settings go in ~/.shellrc.local, outside the repo.

#---------------------------------------------------------------------
# Environment Variables
#---------------------------------------------------------------------
# Emacs? Screw that noise
export EDITOR=vim
export VISUAL="$EDITOR"

# less is less
export PAGER=less

#---------------------------------------------------------------------
# macOS
#---------------------------------------------------------------------
if [ "$(uname -s)" = Darwin ]; then
    # GNU coreutils ahead of the BSD tools when Homebrew has them. The two
    # folders are Homebrew's fixed locations (Apple silicon, Intel); testing
    # them is instant, where `brew --prefix` costs a noticeable pause per shell.
    for d in /opt/homebrew/opt/coreutils/libexec/gnubin /usr/local/opt/coreutils/libexec/gnubin; do
        [ -d "$d" ] && PATH="$d:$PATH"
    done
    unset d
    # Homebrew's own bin folder is deliberately not added here. Its installer
    # puts `eval "$(brew shellenv)"` in ~/.zprofile, which sets it ahead of the
    # system folders on either chip. The line that used to prepend
    # /usr/local/bin dates from Intel Macs, where that was Homebrew; on Apple
    # silicon Homebrew is /opt/homebrew, and the line put whatever other
    # installers left in /usr/local/bin in front of it.
fi

#---------------------------------------------------------------------
# Colors
#---------------------------------------------------------------------
# Make sure LS colors are set for dark/black background: directories in bold
# cyan, and everything else as GNU ls colors it (links bold cyan, programs
# bold green), so that a color means the same on the Mac as on Linux. GNU ls
# (Linux, or coreutils on the Mac) and BSD ls (stock macOS) take different
# flags and different color variables, so ask the ls we actually have.
# Only GNU ls answers --version. Accepting --color proves nothing: the ls of
# current macOS accepts it as well, yet still reads LSCOLORS rather than
# LS_COLORS, and with --color=auto it stays plain unless the terminal happens
# to set COLORTERM. `command` looks past an ls alias that the machine's own rc
# file may have made before sourcing this one.
if command ls --version >/dev/null 2>&1; then
    command -v dircolors >/dev/null 2>&1 && eval "$(dircolors -b)"
    export LS_COLORS="${LS_COLORS:+$LS_COLORS:}di=01;36"
    alias ls='ls --color=auto'
else
    export CLICOLOR=1
    # GNU's default colors in BSD's notation, one pair of letters per kind of
    # file: folder, link, socket, pipe, program, block device, character
    # device, setuid, setgid, and the two kinds of folder anyone may write to.
    export LSCOLORS=GxGxFxdaCxDaDahbadacec
    # The same once more in GNU's notation. BSD ls does not read it, but tab
    # completion in bash and zsh and `tree` do, and would otherwise color
    # their lists differently from ls.
    export LS_COLORS='di=01;36:ln=01;36:so=01;35:pi=40;33:ex=01;32:bd=40;33;01:cd=40;33;01:su=37;41:sg=30;43:tw=30;42:ow=34;42'
    # -G alone. The -C this alias used to carry forces columns into a pipe as
    # well as onto the screen, so `ls | wc -l` counted rows of names.
    alias ls='ls -G'
fi

# fzf (Ctrl-R, Ctrl-T, zi) draws its list in the terminal's own 16 colors
# instead of a fixed set of its own, so it follows the terminal's palette like
# everything else here: the line under the cursor on dark grey in bright
# white, the letters that matched in yellow, the prompt and pointer in the
# bright cyan of the shell prompt. In front of whatever the machine has set
# itself, because fzf lets the later option win. The test keeps a shell
# started from a shell from adding it twice.
case ${FZF_DEFAULT_OPTS:-} in
    *--color=16*) ;;
    *) export FZF_DEFAULT_OPTS="--color=16,fg+:15,bg+:8,hl:3,hl+:11,prompt:14,pointer:14,info:7,marker:10,spinner:14,header:12${FZF_DEFAULT_OPTS:+ $FZF_DEFAULT_OPTS}" ;;
esac
#---------------------------------------------------------------------
# Aliases
#---------------------------------------------------------------------
alias bk="cd .."
# Both go through the ls alias above, so they are colored the same way.
alias ll='ls -la'
alias l.='ls -d .*'     # hidden files only
# Extended regular expressions by default. `grep -E` is what `egrep` was;
# GNU grep now calls the egrep command obsolete.
alias grep="grep -E --color=auto"
alias tree='tree -C'
[ "$(uname -s)" = Linux ] && alias network-restart="sudo systemctl restart NetworkManager"

#---------------------------------------------------------------------
# Functions
#---------------------------------------------------------------------
# _dotfiles_git_info sets _dp_git for the prompt: "(branch)" inside a git repo,
# "(branch*)" when tracked files have uncommitted changes, empty elsewhere.
# bash.sh and zsh.sh call it before each prompt, so it is one git process and
# no other: `git status` in its machine-readable form reports the branch and
# the changes together. Untracked files are not looked for; in a big folder
# that is the slow part, and a new file is not yet a change to anything.
#
# On a Mac without Apple's developer tools, /usr/bin/git is a stub that opens
# an "install the tools?" window every time it runs, which here would be at
# every prompt. So the check is skipped there until the tools exist.
_dp_git_ok=
if command -v git >/dev/null 2>&1; then
    if [ "$(uname -s)" != Darwin ] || [ "$(command -v git)" != /usr/bin/git ] || xcode-select -p >/dev/null 2>&1; then
        _dp_git_ok=1
    fi
fi
_dotfiles_git_info() {
    _dp_git=
    [ -n "$_dp_git_ok" ] || return 0
    # GIT_OPTIONAL_LOCKS=0: only look, so a prompt never holds the repo's lock
    # while a real git command in another window wants it.
    _dp_out=$(GIT_OPTIONAL_LOCKS=0 git status --porcelain=v2 --branch --untracked-files=no 2>/dev/null) || return 0
    _dp_dirty=
    _dp_oid=
    while IFS= read -r _dp_line; do
        case $_dp_line in
            "# branch.oid "*)  _dp_oid=${_dp_line#"# branch.oid "} ;;
            "# branch.head "*) _dp_git=${_dp_line#"# branch.head "} ;;
            "#"*) ;;
            ?*) _dp_dirty='*' ;;
        esac
    done <<EOF
$_dp_out
EOF
    # No branch checked out (a rebase, a tag): show the commit's first 7 characters.
    if [ "$_dp_git" = "(detached)" ]; then
        _dp_git=${_dp_oid%"${_dp_oid#???????}"}
    fi
    _dp_git="($_dp_git$_dp_dirty)"
    unset _dp_out _dp_line _dp_oid _dp_dirty
}

# tm enters a tmux session, starting it first if there is none by that name:
# one session for each project, left running and come back to.
#   tm         the session of the project I am in. Its name is the folder of
#              the git repository around me, or the current folder outside
#              one; in the home folder it is "main", the session the iTerm2
#              profile "dotfiles tmux" opens. A new one starts at that folder.
#   tm NAME    the session NAME; a new one starts in the current folder.
# Inside tmux it moves this terminal over to that session (what prefix s does
# from a list): tmux refuses to attach within itself, and a tmux inside a tmux
# on one machine is no use anyway.
#
# The body is in ( ), a subshell, so its variables are gone when it ends;
# this file is plain sh, which has no "local".
tm() (
    case $#,${1:-} in
        0,) ;;
        1,-* | 1,) echo "usage: tm [NAME]" >&2; return 2 ;;
        1,*) ;;
        *) echo "usage: tm [NAME]" >&2; return 2 ;;
    esac
    command -v tmux >/dev/null 2>&1 || { echo "tm: tmux is not installed" >&2; return 127; }
    dir=$PWD
    if [ $# -eq 1 ]; then
        name=$1
    else
        # _dp_git_ok: see above; git may be the stub that opens a window.
        if [ -n "$_dp_git_ok" ] && top=$(git rev-parse --show-toplevel 2>/dev/null) && [ -n "$top" ]; then
            dir=$top
        fi
        case $dir in
            "$HOME") name=main ;;
            /) name=root ;;
            *) name=${dir##*/} ;;
        esac
    fi
    # tmux turns "." and ":" in a new session's name into "_", since both mean
    # something where a session is named later. Done here as well, or
    # "my.site" would be started as "my_site" and never found again.
    name=$(printf '%s' "$name" | tr '.:' '__')
    # "=" in front: this name exactly. Without it tmux also takes a session
    # whose name only starts with these letters.
    if ! tmux has-session -t "=$name" 2>/dev/null; then
        tmux new-session -d -s "$name" -c "$dir" || return
    fi
    if [ -n "${TMUX:-}" ]; then
        tmux switch-client -t "=$name"
    else
        tmux attach-session -t "=$name"
    fi
)

#---------------------------------------------------------------------
# Other
#---------------------------------------------------------------------
# Ctrl-S and Ctrl-Q belong to the programs, not to the terminal. Left alone,
# the terminal reads Ctrl-S as "stop the output": pressed by habit in vim, or
# by accident, it freezes the window until someone thinks of Ctrl-Q. Only
# when there is a terminal to set (not inside a pipe).
if [ -t 0 ]; then
    stty -ixon 2>/dev/null
fi
