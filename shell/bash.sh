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
# Prompt: (host):(time):(directory), then the $ on a line of its own
#---------------------------------------------------------------------
# The same on every machine. Every color code sits inside \[ \] so bash leaves
# it out of the prompt's width; one unbalanced bracket makes long command lines
# wrap over themselves. The (ins)/(cmd) marker in front of the $ is not here:
# readline draws it at the start of the last line (config_files/inputrc,
# show-mode-in-prompt), which is why the $ sets its own color after the \n.
PS1='\[\e[01;36m\](\h)\[\e[01;37m\]:\[\e[01;31m\](\D{%F %T})\[\e[01;35m\]:\[\e[01;33m\](\w)\n\[\e[01;37m\]\$ \[\e[00m\]'
PS2="->"

# Login shells only (a new terminal on the Mac, an ssh session on Linux)
shopt -q login_shell && echo -e "Welcome back Mr.Schooley\n"

# This machine's own settings and anything private. Last, so it can override.
# shellcheck source=/dev/null
[ -r ~/.shellrc.local ] && . ~/.shellrc.local
