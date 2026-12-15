#!/bin/bash
############################
# makelink.sh
# Puts these dotfiles to work on this machine. Run it after a clone and after
# any pull that adds a file or changes the iTerm2 profile; running it again
# changes nothing that is already right.
#
#   ./makelink.sh        install
#   ./makelink.sh -n     only print what would be done (also with -u)
#   ./makelink.sh -u     undo: take the dotfiles off this machine again
#
# Three kinds of file, handled differently on purpose:
#
#  - Files that are wholly ours (inputrc, editrc, vimrc, tmux.conf,
#    gitignore_global) become symlinks from ~/.<name> into config_files/, so an
#    edit in either place is the same edit and `git diff` shows it.
#
#  - ~/.bashrc and ~/.zshrc stay the machine's own. The distribution's copy
#    carries history, completion and whatever installers have appended since,
#    so replacing it loses things. We add one line that sources shell/bash.sh
#    or shell/zsh.sh instead. ~/.gitconfig is treated the same way: it holds
#    the machine's name and email and is written by `git config --global`, so
#    it gets an [include] of config_files/gitconfig at its top.
#
#  - The iTerm2 profile (macOS, config_files/iterm2-profile.json) is copied
#    into iTerm2's DynamicProfiles folder, not linked. iTerm2 3.7.10 does read
#    a link there, but it watches the file the link pointed to when it first
#    looked: once git or an editor replaces that file with a new one, which
#    is how both write, later changes are never seen (tried 2026-12-14). A
#    real file in the folder is picked up at once, every time. The price:
#    run this script again after a pull that changes the profile.
#
# Anything this script displaces is moved to ~/.dotfiles-backup/<time>/, never
# deleted, and never into the repo: this repo is public, and a backed-up rc
# file can hold things that must not be committed by a careless `git add`.
#
# -u exists so that leaving is as easy as arriving, which matters most on a
# machine that is not ours (an employer's laptop, a server): it removes exactly
# what the install added, recognised by the links' targets, by the marker on
# the lines and, for the iTerm2 profile, by the copy still being identical to
# the repo's file, and nothing else. It does not restore backups or delete the
# clone; it says where they are.
############################

set -u

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)   # wherever the clone is
links="inputrc editrc vimrc tmux.conf gitignore_global"   # config_files/<name> -> ~/.<name>
backup=$HOME/.dotfiles-backup/$(date +%Y-%m-%d_%H%M%S)
marker="# dotfiles repo (line added by makelink.sh)"

# The iTerm2 profile and where iTerm2 looks for it. The support folder exists
# once iTerm2 has been started on this Mac; without it there is nothing to do.
iterm_dir="$HOME/Library/Application Support/iTerm2"
iterm_src=$repo/config_files/iterm2-profile.json
iterm_dst=$iterm_dir/DynamicProfiles/dotfiles.json

dry=0
undo=0
for arg in "$@"; do
    case $arg in
        -n) dry=1 ;;
        -u) undo=1 ;;
        *)  echo "usage: makelink.sh [-n] [-u]    -n: only print what would be done    -u: undo the install" >&2
            exit 2 ;;
    esac
done

say() { echo "$*"; }
run() { if [ "$dry" = 1 ]; then echo "    would run: $*"; else "$@"; fi; }

# The repo as the rc line should name it: $HOME/... when the clone is under the
# home folder, so the line survives a home folder that moves or is renamed.
case "$repo" in
    "$HOME"/*) repo_ref="\$HOME/${repo#"$HOME"/}" ;;
    *)         repo_ref=$repo ;;
esac

# True when $1 is a symlink whose target lies inside this repo, whether or not
# the target still exists. That is how the old layout's links (~/.bashrc,
# ~/.bash_profile, ~/.dir_colors -> config_files/...) are recognised after the
# files they pointed at were removed from the repo.
links_into_repo() {
    [ -L "$1" ] || return 1
    case "$(readlink "$1")" in
        "$repo"/*|"$HOME/dotfiles"/*) return 0 ;;
        *) return 1 ;;
    esac
}

set_aside() {   # move a file we are about to replace into the backup folder
    say "  keeping the old $1 in $backup/"
    run mkdir -p "$backup"
    run mv "$1" "$backup/"
}

# Undo (-u): remove what an install added, then stop.
remove_source_line() {   # $1 = rc file that may carry our marked line
    if [ ! -f "$1" ] || ! grep -qF "$marker" "$1"; then
        return 0
    fi
    say "Removing the dotfiles line from $1"
    [ "$dry" = 1 ] && return 0
    # $( ) also drops the blank line the install put in front of ours when it
    # was the end of the file. Written back with > so a linked rc file stays a
    # link and the file keeps its owner and mode.
    rest=$(grep -vF "$marker" "$1")
    if [ -z "$(printf '%s' "$rest" | tr -d '[:space:]')" ]; then
        say "  it held nothing else (the install had created it): removed"
        rm "$1"
    else
        printf '%s\n' "$rest" > "$1"
    fi
}
if [ "$undo" = 1 ]; then
    for name in $links; do
        dst=$HOME/.$name
        if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$repo/config_files/$name" ]; then
            say "Removing the link ~/.$name"
            run rm "$dst"
        elif [ -e "$dst" ] || [ -L "$dst" ]; then
            say "Leaving ~/.$name alone: it is not a link into this repo"
        fi
    done
    remove_source_line "$HOME/.bashrc"
    remove_source_line "$HOME/.zshrc"
    remove_source_line "$HOME/.bash_profile"
    remove_source_line "$HOME/.gitconfig"
    # The profile copy carries no marker (JSON has no comments), so it counts
    # as ours only while it is identical to the repo's file. An older or
    # edited copy stays: deleting it could lose someone's changes.
    if [ -L "$iterm_dst" ] && [ "$(readlink "$iterm_dst")" = "$iterm_src" ]; then
        say "Removing the link to the iTerm2 profile from DynamicProfiles"
        run rm "$iterm_dst"
    elif [ -f "$iterm_dst" ] && cmp -s "$iterm_src" "$iterm_dst"; then
        say "Removing the iTerm2 profile from DynamicProfiles"
        run rm "$iterm_dst"
    elif [ -e "$iterm_dst" ] || [ -L "$iterm_dst" ]; then
        say "Leaving $iterm_dst alone: it differs from the repo's copy"
    fi
    say "Done. Left in place, remove by hand if wanted:"
    say "  $repo  (the clone)"
    [ -e "$HOME/.shellrc.local" ] && say "  $HOME/.shellrc.local  (this machine's own settings)"
    [ -d "$HOME/.dotfiles-backup" ] && say "  $HOME/.dotfiles-backup/  (files the install replaced; copy back any you want)"
    exit 0
fi

# 1. Links left by the old layout, which linked whole rc files into the repo.
for name in bashrc bash_profile zshrc dir_colors; do
    if links_into_repo "$HOME/.$name"; then
        say "Removing old-layout link ~/.$name -> $(readlink "$HOME/.$name")"
        run rm "$HOME/.$name"
    fi
done

# 2. Symlinks for the files that are wholly ours.
for name in $links; do
    src=$repo/config_files/$name
    dst=$HOME/.$name
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
        say "Already linked: ~/.$name"
        continue
    fi
    say "Linking ~/.$name -> $src"
    if [ -L "$dst" ]; then
        say "  replacing a link that pointed to $(readlink "$dst")"
        run rm "$dst"
    elif [ -e "$dst" ]; then
        set_aside "$dst"
    fi
    run ln -s "$src" "$dst"
done

# 3. One line in the machine's own rc file. The file is created when missing
# (a Mac whose old ~/.bashrc was the link removed in step 1).
add_source_line() {   # $1 = rc file, $2 = file under shell/
    if [ -f "$1" ] && grep -qF "shell/$2" "$1"; then
        say "$1 already sources shell/$2"
        return
    fi
    say "Adding the shell/$2 line to $1"
    [ "$dry" = 1 ] && return
    printf '\n[ -r "%s/shell/%s" ] && . "%s/shell/%s"  %s\n' \
        "$repo_ref" "$2" "$repo_ref" "$2" "$marker" >> "$1"
}
add_source_line "$HOME/.bashrc" bash.sh
# zsh only where it is in use: installed, or already configured.
if command -v zsh >/dev/null 2>&1 || [ -e "$HOME/.zshrc" ]; then
    add_source_line "$HOME/.zshrc" zsh.sh
fi

# 3b. The shared git settings, as an [include] at the TOP of the machine's own
# ~/.gitconfig: git reads top to bottom and the later value wins, so whatever
# the machine sets below it overrides the shared file. Both lines carry the
# marker so that -u finds them. `~/` instead of $HOME because git, unlike the
# shell, expands only that.
# shellcheck disable=SC2088  # that ~ is for git to expand, not the shell
case "$repo" in
    "$HOME"/*) git_ref="~/${repo#"$HOME"/}" ;;
    *)         git_ref=$repo ;;
esac
if [ -f "$HOME/.gitconfig" ] && grep -qF "config_files/gitconfig" "$HOME/.gitconfig"; then
    say "$HOME/.gitconfig already includes config_files/gitconfig"
else
    say "Adding the include of config_files/gitconfig to the top of $HOME/.gitconfig"
    if [ "$dry" != 1 ]; then
        rest=
        [ -f "$HOME/.gitconfig" ] && rest=$(cat "$HOME/.gitconfig")
        {
            printf '[include]  %s\n' "$marker"
            printf '\tpath = %s/config_files/gitconfig  %s\n' "$git_ref" "$marker"
            [ -n "$rest" ] && printf '%s\n' "$rest"
        } > "$HOME/.gitconfig"
    fi
fi

# 4. A bash login shell (every terminal window on a Mac, an ssh session on
# Linux) reads ~/.bash_profile, ~/.bash_login or ~/.profile and not ~/.bashrc.
# Ubuntu's ~/.profile already passes on to ~/.bashrc; where none of the three
# exists, make the smallest one that does. Never when one exists: a new
# ~/.bash_profile would silently switch off an existing ~/.profile.
if [ ! -e "$HOME/.bash_profile" ] && [ ! -e "$HOME/.bash_login" ] && [ ! -e "$HOME/.profile" ]; then
    say "Creating ~/.bash_profile so login shells read ~/.bashrc"
    # One marked line and nothing else, so that -u can tell the file is ours.
    [ "$dry" = 1 ] || printf '[ -r ~/.bashrc ] && . ~/.bashrc  %s\n' "$marker" > "$HOME/.bash_profile"
fi

# 5. The private file used to sit inside the repo, one `git add .` from being
# published. It now lives in the home folder.
if [ -e "$repo/bashrc.private" ]; then
    if [ -e "$HOME/.shellrc.local" ]; then
        say "NOTE: $repo/bashrc.private is still here and ~/.shellrc.local exists too; merge them by hand."
    else
        say "Moving bashrc.private out of the repo to ~/.shellrc.local"
        run mv "$repo/bashrc.private" "$HOME/.shellrc.local"
    fi
fi

# 6. The iTerm2 profile, on a Mac where iTerm2 has been started. Copied, not
# linked: see the top of this file. Its profiles ("dotfiles", and "dotfiles
# tmux", which opens straight into tmux) arrive in iTerm2 beside the existing
# ones, within a second and without a restart; neither becomes the default
# and no other iTerm2 setting is touched. Whatever the file does
# not set, iTerm2 takes from that Mac's default profile.
if [ "$(uname -s)" = Darwin ] && [ -d "$iterm_dir" ]; then
    if [ ! -L "$iterm_dst" ] && [ -f "$iterm_dst" ] && cmp -s "$iterm_src" "$iterm_dst"; then
        say "Already up to date: the iTerm2 profile"
    else
        say "Copying the iTerm2 profile to $iterm_dst"
        if [ -L "$iterm_dst" ]; then
            say "  replacing a link that pointed to $(readlink "$iterm_dst")"
            run rm "$iterm_dst"
        elif [ -e "$iterm_dst" ]; then
            set_aside "$iterm_dst"
        fi
        run mkdir -p "$iterm_dir/DynamicProfiles"
        run cp "$iterm_src" "$iterm_dst"
    fi
fi

say "Done. Open a new terminal to see the result."
