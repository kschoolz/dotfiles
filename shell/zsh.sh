# zsh settings. The machine's own ~/.zshrc sources this file with one line
# (makelink.sh adds it). The zsh twin of shell/bash.sh: same prompt, same
# shared settings.

[[ -o interactive ]] || return

# %x is the file being sourced; :A:h resolves it and takes its folder.
export DOTFILES=${${(%):-%x}:A:h:h}
. "$DOTFILES/shell/common.sh"

# Vi keys on the command line. zsh has its own line editor and does not read
# ~/.inputrc, so the readline setting in config_files/inputrc does nothing here.
bindkey -v

#---------------------------------------------------------------------
# Prompt: (host):(time):(directory), then the $ on a line of its own
#---------------------------------------------------------------------
# %{ %} marks a raw color code as zero-width, like \[ \] in bash. The Linux
# host color is written raw because zsh's own name for bright blue depends on
# the terminal claiming 256 colors.
if [ "$(uname -s)" = Darwin ]; then
    PROMPT=$'%B%F{cyan}(%m)%F{white}:%F{red}(%D{%F %T})%F{magenta}:%F{yellow}(%~)%F{white}\n%(!.#.$) %f%b'
else
    PROMPT=$'%{\e[0;94m%}(%m)%B%F{white}:%F{red}(%D{%I:%M %p})%F{magenta}:%F{yellow}(%~)%F{white}\n%(!.#.$) %f%b'
fi
PS2="->"

# Login shells only (a new terminal on the Mac, an ssh session on Linux)
[[ -o login ]] && print "Welcome back Mr.Schooley\n"

# This machine's own settings and anything private. Last, so it can override.
[ -r ~/.shellrc.local ] && . ~/.shellrc.local
