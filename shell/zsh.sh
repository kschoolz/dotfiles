# zsh settings. The machine's own ~/.zshrc sources this file with one line
# (makelink.sh adds it). The zsh twin of shell/bash.sh: same prompt, same
# shared settings.

[[ -o interactive ]] || return

# %x is the file being sourced; :A:h resolves it and takes its folder.
export DOTFILES=${${(%):-%x}:A:h:h}
. "$DOTFILES/shell/common.sh"

# Vi keys on the command line. zsh has its own line editor and does not read
# ~/.inputrc, so the readline settings in config_files/inputrc do nothing here.
bindkey -v
# Esc is also the first byte of the arrow keys, so zsh waits to see what
# follows: 0.4 s by default, which makes Esc feel stuck. 0.05 s (the unit is
# 1/100 s) is the same wait the inputrc gives readline.
KEYTIMEOUT=5

# The emacs keys worth having while typing. zsh's vi insert mode drops them:
# Ctrl-R only redraws the line, Ctrl-A and Ctrl-E type nothing useful.
bindkey '^R' history-incremental-search-backward
bindkey '^A' beginning-of-line
bindkey '^E' end-of-line
# As in vi itself, zsh's vi mode will not delete back past the point where
# insert mode was entered, so after Esc and i, Backspace and Ctrl-W stop dead
# in the middle of the line. These two have no such limit.
bindkey '^W' backward-kill-word
bindkey '^?' backward-delete-char
# k and j in command mode: with something already typed, walk only the history
# lines that start with the same word.
bindkey -M vicmd 'k' up-line-or-search
bindkey -M vicmd 'j' down-line-or-search

#---------------------------------------------------------------------
# Prompt: (host):(time):(directory), then (ins) or (cmd) and the $ on a line of its own
#---------------------------------------------------------------------
# The same as bash's. (ins)/(cmd) says which vi mode the line is in: zsh calls
# the function below when a line starts and whenever the mode changes, and it
# redraws the prompt. %{ %} marks a raw color code as zero-width, like \[ \].
vi_mode='(ins)'
function zle-line-init zle-keymap-select {
    if [[ $KEYMAP == vicmd ]]; then
        vi_mode=$'%{\e[01;33m%}(cmd)%{\e[01;37m%}'
    else
        vi_mode='(ins)'
    fi
    zle reset-prompt
}
zle -N zle-line-init
zle -N zle-keymap-select

# The time is taken once, when the prompt first appears. Written into PROMPT
# directly it would jump forward at every mode change, because each redraw
# works the prompt out again.
autoload -Uz add-zsh-hook
_dotfiles_prompt_time() { print -P -v prompt_time '%D{%F %T}' }
add-zsh-hook precmd _dotfiles_prompt_time

setopt prompt_subst
PROMPT=$'%B%F{cyan}(%m)%F{white}:%F{red}(${prompt_time})%F{magenta}:%F{yellow}(%~)%F{white}\n${vi_mode} %(!.#.$) %f%b'
PS2="->"

# Login shells only (a new terminal on the Mac, an ssh session on Linux)
[[ -o login ]] && print "Welcome back Mr.Schooley\n"

# This machine's own settings and anything private. Last, so it can override.
[ -r ~/.shellrc.local ] && . ~/.shellrc.local
