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
# cyan. GNU ls (Linux, or coreutils on the Mac) and BSD ls (stock macOS) take
# different flags and different color variables, so ask the ls we actually have.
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
    export LSCOLORS=gxBxhxDxfxhxhxhxhxcxcx
    # -G alone. The -C this alias used to carry forces columns into a pipe as
    # well as onto the screen, so `ls | wc -l` counted rows of names.
    alias ls='ls -G'
fi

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
alias tree='tree -CR'
[ "$(uname -s)" = Linux ] && alias network-restart="sudo systemctl restart NetworkManager"

#---------------------------------------------------------------------
# Functions
#---------------------------------------------------------------------

#---------------------------------------------------------------------
# Other
#---------------------------------------------------------------------
