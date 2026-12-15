# shellcheck shell=bash
# bash settings. The machine's own ~/.bashrc sources this file with one line
# (makelink.sh adds it); the repo never replaces ~/.bashrc, because the
# distribution's copy carries things worth keeping (history, completion).

# Interactive shells only: printing or aliasing in a shell that runs a script,
# scp or rsync can break it.
case $- in *i*) ;; *) return ;; esac

DOTFILES=$(cd "${BASH_SOURCE[0]%/*}/.." && pwd)
export DOTFILES
# shellcheck source=shell/common.sh
. "$DOTFILES/shell/common.sh"

# Force bash to check the terminal's row/column size after each command before prompt is displayed
# Sourced from http://hintsforums.macworld.com/archive/index.php/t-17068.html
shopt -s checkwinsize

#---------------------------------------------------------------------
# History: long, dated, and written as it happens
#---------------------------------------------------------------------
# A file of our own, not ~/.bash_history. Ubuntu's ~/.bashrc sets
# HISTFILESIZE=2000, and bash cuts the history file down the moment that
# variable is assigned, which is before this file is read. A larger number
# here comes too late: every new shell would already have trimmed the file to
# 2000 lines. Pointing HISTFILE elsewhere leaves the system's file to the
# system's limit and puts ours out of its reach. The first time, start from
# what is already there.
HISTFILE=~/.bash_history_long
[ -e "$HISTFILE" ] || cp -p ~/.bash_history "$HISTFILE" 2>/dev/null
HISTSIZE=100000
HISTFILESIZE=100000
HISTTIMEFORMAT='%F %T  '        # `history` shows when each command ran
# ignoreboth = no line that repeats the one before it, and no line that starts
# with a space: type a space first to keep a command (a password on the command
# line) out of the history.
HISTCONTROL=ignoreboth
shopt -s histappend             # add to the file, do not replace it
# Each command is written when it finishes (history -a in _dotfiles_prompt
# below), so a closed window or a crash loses nothing. Other open windows are
# not fed those lines: Up-arrow stays this window's own history.

#---------------------------------------------------------------------
# Tools, where they are installed
#---------------------------------------------------------------------
# zoxide: `z part-of-a-name` jumps to the folder it has seen most, `zi` picks
# from a list. Set up before the prompt below, which must run first.
if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init bash)"
fi

# tm (bin/tm): Tab offers the sessions that exist here, and the hosts of
# ~/.ssh/config with their colon. $2 is the word being typed. nospace: a
# session's name may follow the colon.
_tm() {
    local choice
    COMPREPLY=()
    while IFS= read -r choice; do
        case $choice in "$2"*) COMPREPLY+=("$choice") ;; esac
    done < <("$DOTFILES/bin/tm" --complete)
}
complete -o nospace -F _tm tm

# fzf: Ctrl-R searches the history in a filterable list, Ctrl-T picks a file
# and puts its name on the line. Newer fzf prints its own shell setup; Debian
# and Ubuntu's older package ships it as a file.
if command -v fzf >/dev/null 2>&1; then
    # fzf also wants Alt-C (cd into a picked folder). A terminal sends Alt-C as
    # Esc followed by c, which in vi mode is "leave insert mode, then change":
    # typed quickly it would open fzf. Empty means "do not bind it" to newer
    # fzf; the bind -r lines do the same for older ones.
    # shellcheck disable=SC2034  # read by fzf's own setup, evaluated below
    FZF_ALT_C_COMMAND=
    if _dp_fzf=$(fzf --bash 2>/dev/null) && [ -n "$_dp_fzf" ]; then
        eval "$_dp_fzf"
    elif [ -r /usr/share/doc/fzf/examples/key-bindings.bash ]; then
        # shellcheck source=/dev/null
        . /usr/share/doc/fzf/examples/key-bindings.bash
    fi
    unset _dp_fzf
    bind -m vi-insert -r '\ec' 2>/dev/null
    bind -m vi-command -r '\ec' 2>/dev/null
fi

#---------------------------------------------------------------------
# Prompt: (host):(time):(directory):(git branch) [exit code], then the $ on a
# line of its own
#---------------------------------------------------------------------
# The same on every machine. Every color code sits inside \[ \] so bash leaves
# it out of the prompt's width; one unbalanced bracket makes long command lines
# wrap over themselves. The (ins)/(cmd) marker in front of the $ is not here:
# readline draws it at the start of the last line (config_files/inputrc,
# show-mode-in-prompt), which is why the $ sets its own color after the \n.
#
# The git branch and the exit code change from prompt to prompt, so
# _dotfiles_prompt works them out and PS1 only names the variables. PS1 must
# name them, not contain their values: bash expands the prompt text again each
# time it is shown, and a branch called $(something) would be run.
_dotfiles_prompt() {
    _dp_status=$?               # first, before anything else overwrites it
    history -a
    if [ "$_dp_status" -eq 0 ]; then
        _dp_status=
    else
        _dp_status=" [$_dp_status]"
    fi
    _dotfiles_git_info
}
# In front of whatever the system or a tool already runs before each prompt,
# because only the first one sees the command's exit code. The test keeps a
# second `. ~/.bashrc` from adding it twice.
case ${PROMPT_COMMAND:-} in
    *_dotfiles_prompt*) ;;
    *) PROMPT_COMMAND="_dotfiles_prompt${PROMPT_COMMAND:+; $PROMPT_COMMAND}" ;;
esac
PS1='\[\e[01;36m\](\h)\[\e[01;37m\]:\[\e[01;31m\](\D{%F %T})\[\e[01;35m\]:\[\e[01;33m\](\w)\[\e[01;37m\]${_dp_git:+:}\[\e[01;32m\]${_dp_git}\[\e[01;31m\]${_dp_status}\n\[\e[01;37m\]\$ \[\e[00m\]'
PS2="->"
# The inputrc makes the cursor a thin bar while typing and a block after Esc.
# PS0 is printed after a command line is entered and before it runs; this
# hands the cursor back as the terminal's own, so that vim, less or ssh do not
# start out with the thin bar. (bash 4.4 or newer, as for the marker itself.)
PS0='\e[0 q'

# Login shells only (a new terminal on the Mac, an ssh session on Linux), and
# not inside tmux: there every new pane and window is a login shell as well,
# and a greeting at each split is noise.
shopt -q login_shell && [ -z "${TMUX:-}" ] && echo -e "Welcome back Mr.Schooley\n"

# This machine's own settings and anything private. Last, so it can override.
# Written as if/fi, not `[ -r ... ] && .`: as the last line of the file a failed
# test would leave exit code 1 behind, and the first prompt would show [1].
if [ -r ~/.shellrc.local ]; then
    # shellcheck source=/dev/null
    . ~/.shellrc.local
fi
