# shellcheck shell=sh
# bi: `brew install` that then rewrites the Brewfile, so the package list in
# this repo follows what is installed.
#
# Not loaded by default: on a Mac that is not mine it would write that machine's
# package list into the clone. The Mac whose packages the Brewfile records opts
# in with one line in its ~/.shellrc.local:
#     . "$DOTFILES/provisioning/brew-install.sh"
#
# No --describe: Homebrew now writes each package's description as a comment
# without being asked, and since version 7 it refuses the switch with an error,
# which left the Brewfile unwritten after every install.
bi() { brew install "$@" && brew bundle dump --force --file="$DOTFILES/Brewfile"; }
