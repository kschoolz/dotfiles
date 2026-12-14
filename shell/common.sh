# Settings shared by bash and zsh on every machine.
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
    export PATH="/usr/local/bin:$PATH"
    [ -d "$HOME/Library/Python/3.6/bin" ] && export PATH="$HOME/Library/Python/3.6/bin:$PATH"

    # Python's virtualenv and virtualenvwrapper, default python version python3
    if [ -r /usr/local/bin/virtualenvwrapper.sh ]; then
        export WORKON_HOME=$HOME/.virtualenvs
        export PROJECT_HOME=$HOME/Devel
        export VIRTUALENVWRAPPER_PYTHON=$(command -v python3)
        . /usr/local/bin/virtualenvwrapper.sh
    fi

    # bi: `brew install` that also rewrites $DOTFILES/Brewfile (see provisioning/)
    command -v brew >/dev/null 2>&1 && . "$DOTFILES/provisioning/brew-install.sh"
fi

#---------------------------------------------------------------------
# Colors
#---------------------------------------------------------------------
# Make sure LS colors are set for dark/black background: directories in bold
# cyan. GNU ls (Linux, or coreutils on the Mac) and BSD ls (stock macOS) take
# different flags and different color variables, so ask the ls we actually have.
if ls --color=auto -d / >/dev/null 2>&1; then
    command -v dircolors >/dev/null 2>&1 && eval "$(dircolors -b)"
    export LS_COLORS="${LS_COLORS:+$LS_COLORS:}di=01;36"
    alias ls='ls --color=auto'
else
    export CLICOLOR=1
    export LSCOLORS=gxBxhxDxfxhxhxhxhxcxcx
    alias ls='ls -GC'
fi

#---------------------------------------------------------------------
# Aliases
#---------------------------------------------------------------------
alias cj="checkjob"
alias bk="cd .."
# Extended regular expressions by default. `grep -E` is what `egrep` was;
# GNU grep now calls the egrep command obsolete.
alias grep="grep -E --color=auto"
alias tree='tree -CR'
[ "$(uname -s)" = Linux ] && alias network-restart="sudo systemctl restart NetworkManager"

#---------------------------------------------------------------------
# Functions
#---------------------------------------------------------------------

#---------------------------------------------------------------------
# Other
#---------------------------------------------------------------------
