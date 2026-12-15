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
# zsh's line editor has its own switch for Ctrl-S and Ctrl-Q as "stop" and
# "go on", apart from the terminal's (common.sh turns that one off).
unsetopt flow_control
bindkey '^R' history-incremental-search-backward
bindkey '^A' beginning-of-line
bindkey '^E' end-of-line
# As in vi itself, zsh's vi mode will not delete back past the point where
# insert mode was entered, so after Esc and i, Backspace and Ctrl-W stop dead
# in the middle of the line. These two have no such limit.
bindkey '^W' backward-kill-word
bindkey '^?' backward-delete-char
# Up and Down, and k and j after Esc: with something already typed, walk only
# the history lines that begin with it; on an empty line, all of them. The
# same as the inputrc gives bash. Terminals send an arrow key in one of two
# forms, hence each twice.
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
for _dp_map in viins vicmd; do
    bindkey -M $_dp_map '^[[A' up-line-or-beginning-search
    bindkey -M $_dp_map '^[OA' up-line-or-beginning-search
    bindkey -M $_dp_map '^[[B' down-line-or-beginning-search
    bindkey -M $_dp_map '^[OB' down-line-or-beginning-search
done
unset _dp_map
bindkey -M vicmd 'k' up-line-or-beginning-search
bindkey -M vicmd 'j' down-line-or-beginning-search

#---------------------------------------------------------------------
# Tab completion
#---------------------------------------------------------------------
# zsh's full completion system: Tab knows git's subcommands and branches, a
# command's options, ssh hosts. macOS does not switch it on; Debian and Ubuntu
# do in their system zshrc, and then compdef exists and this is skipped.
# -i: when a completion folder is writable by other users, leave its files
# out and carry on. Without it zsh stops every new shell with a question,
# which is what Homebrew's folders provoke on many Macs.
if (( ! $+functions[compdef] )); then
    autoload -Uz compinit
    compinit -i
fi
# tm (bin/tm): Tab offers the sessions that exist here, and the hosts of
# ~/.ssh/config with their colon. -S '': no space after a pick, a session's
# name may follow the colon.
_tm() {
    local -a choices
    choices=(${(f)"$("$DOTFILES/bin/tm" --complete)"})
    compadd -S '' -a choices
}
compdef _tm tm
# As the inputrc does for bash: ignore upper and lower case, color the list.
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors ${(s.:.)${LS_COLORS:-di=01;36}}

#---------------------------------------------------------------------
# History: long, dated, and written as it happens (the twin of bash.sh's)
#---------------------------------------------------------------------
# macOS sets HISTFILE in /etc/zshrc; Debian and Ubuntu set none, and zsh then
# saves no history at all.
HISTFILE=${HISTFILE:-$HOME/.zsh_history}
HISTSIZE=100000
SAVEHIST=100000
setopt extended_history          # store when each command ran
setopt hist_ignore_dups          # not a line that repeats the one before it
setopt hist_ignore_space         # not a line that starts with a space
# Each command is written when it finishes, so a closed window loses nothing.
# Not share_history: Up-arrow stays this window's own history.
setopt inc_append_history_time
# zsh's `history` hides the dates it stores; -i shows them. As always in zsh,
# `history` is the last 16, `history 1` everything, `history -50` the last 50.
alias history='fc -il'

#---------------------------------------------------------------------
# Tools, where they are installed (see bash.sh for what they do)
#---------------------------------------------------------------------
if (( $+commands[zoxide] )); then
    eval "$(zoxide init zsh)"
fi
# After the bindkey lines above, so that fzf's Ctrl-R replaces the plain one
# when fzf is installed and the plain one remains when it is not.
if (( $+commands[fzf] )); then
    FZF_ALT_C_COMMAND=           # no Alt-C: it is Esc then c, see bash.sh
    if _dp_fzf=$(fzf --zsh 2>/dev/null) && [[ -n $_dp_fzf ]]; then
        eval "$_dp_fzf"
    elif [[ -r /usr/share/doc/fzf/examples/key-bindings.zsh ]]; then
        . /usr/share/doc/fzf/examples/key-bindings.zsh
    fi
    unset _dp_fzf
    bindkey -M viins -r '\ec' 2>/dev/null
    bindkey -M vicmd -r '\ec' 2>/dev/null
fi

#---------------------------------------------------------------------
# Prompt: (host):(time):(directory):(git branch) [exit code], then (ins) or
# (cmd) and the $ on a line of its own
#---------------------------------------------------------------------
# The same as bash's. (ins)/(cmd) says which vi mode the line is in: zsh calls
# the function below when a line starts and whenever the mode changes, and it
# redraws the prompt. %{ %} marks a raw color code as zero-width, like \[ \].
# The cursor says the same thing a second way: a thin bar while typing, a
# block after Esc.
vi_mode='(ins)'
function zle-line-init zle-keymap-select {
    if [[ $KEYMAP == vicmd ]]; then
        vi_mode=$'%{\e[01;33m%}(cmd)%{\e[01;37m%}'
        print -n '\e[2 q'
    else
        vi_mode='(ins)'
        print -n '\e[6 q'
    fi
    zle reset-prompt
}
zle -N zle-line-init
zle -N zle-keymap-select

autoload -Uz add-zsh-hook
# Before each prompt. The time is taken here, once: written into PROMPT
# directly it would jump forward at every mode change, because each redraw
# works the prompt out again. The git branch comes from common.sh; a % in a
# branch name is doubled, because zsh reads % in prompt text as a command.
_dotfiles_precmd() {
    print -P -v prompt_time '%D{%F %T}'
    _dotfiles_git_info
    _dp_git=${_dp_git//\%/%%}
}
add-zsh-hook precmd _dotfiles_precmd
# Before each command runs: hand the cursor back as the terminal's own, so
# that vim, less or ssh do not start out with the thin bar.
_dotfiles_preexec() { print -n '\e[0 q' }
add-zsh-hook preexec _dotfiles_preexec

# %(?..X) shows X only when the last command failed; %? is its exit code.
setopt prompt_subst
PROMPT=$'%B%F{cyan}(%m)%F{white}:%F{red}(${prompt_time})%F{magenta}:%F{yellow}(%~)%F{white}${_dp_git:+:}%F{green}${_dp_git}%F{red}%(?.. [%?])%F{white}\n${vi_mode} %(!.#.$) %f%b'
PS2="->"

# Login shells only (a new terminal on the Mac, an ssh session on Linux), and
# not inside tmux: there every new pane and window is a login shell as well,
# and a greeting at each split is noise.
[[ -o login && -z ${TMUX:-} ]] && print "Welcome back Mr.Schooley\n"

# This machine's own settings and anything private. Last, so it can override.
# if/fi so that a missing file does not leave exit code 1 for the first prompt.
if [ -r ~/.shellrc.local ]; then
    . ~/.shellrc.local
fi
