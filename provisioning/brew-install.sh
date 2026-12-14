# shellcheck shell=sh
# bi: `brew install` that then rewrites the Brewfile, so the package list in
# this repo follows what is installed. Sourced by shell/common.sh on a Mac.
bi() { brew install "$@" && brew bundle dump --force --describe --file="$DOTFILES/Brewfile"; }
