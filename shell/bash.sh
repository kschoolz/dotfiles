# bash settings. The machine's own ~/.bashrc sources this file with one line
# (makelink.sh adds it); the repo never replaces ~/.bashrc, because the
# distribution's copy carries things worth keeping (history, completion).

# Interactive shells only: printing or aliasing in a shell that runs a script,
# scp or rsync can break it.
case $- in *i*) ;; *) return ;; esac

DOTFILES=$(cd "${BASH_SOURCE[0]%/*}/.." && pwd)
export DOTFILES
. "$DOTFILES/shell/common.sh"

# Force bash to check the terminal's row/column size after each command before prompt is displayed
# Sourced from http://hintsforums.macworld.com/archive/index.php/t-17068.html
shopt -s checkwinsize

#---------------------------------------------------------------------
# Prompt: (host):(time):(directory), then the $ on a line of its own
#---------------------------------------------------------------------
# Every color code sits inside \[ \] so bash leaves it out of the prompt's
# width; one unbalanced bracket makes long command lines wrap over themselves.
if [ "$(uname -s)" = Darwin ]; then
    PS1='\[\e[01;36m\](\h)\[\e[01;37m\]:\[\e[01;31m\](\D{%F %T})\[\e[01;35m\]:\[\e[01;33m\](\w)\[\e[01;37m\]\n\$ \[\e[00m\]'
else
    PS1='\[\e[0;94m\](\h)\[\e[01;37m\]:\[\e[01;31m\](\@)\[\e[01;35m\]:\[\e[01;33m\](\w)\[\e[01;37m\]\n\$ \[\e[00m\]'
fi
PS2="->"

# Login shells only (a new terminal on the Mac, an ssh session on Linux)
shopt -q login_shell && echo -e "Welcome back Mr.Schooley\n"

# This machine's own settings and anything private. Last, so it can override.
[ -r ~/.shellrc.local ] && . ~/.shellrc.local
