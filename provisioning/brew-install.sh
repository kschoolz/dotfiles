# shellcheck shell=sh
# bi: `brew install` that then rewrites the Brewfile, so the package list in
# this repo follows what is installed.
#
# Not loaded by default: on a Mac that is not mine it would write that machine's
# package list into the clone. The Mac whose packages the Brewfile records opts
# in with one line in its ~/.shellrc.local:
#     . "$DOTFILES/provisioning/brew-install.sh"
bi() { brew install "$@" && brew bundle dump --force --describe --file="$DOTFILES/Brewfile"; }
