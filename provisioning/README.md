# macOS provisioning

## Brew

Brew is the package manager I use for MacOS.  `Brewfile` at the top of this repo records the brew packages installed on a host to allow for them to be installed on a new system.

### Manually

```sh
cd "$DOTFILES"
brew bundle dump --describe --force # Write Brewfile based on what's installed
brew bundle install # install everything in brewfile
brew bundle check --verbose # show whats missing on system
brew bundle cleanup # show whats installed but missing from brewfile
```

### Automatically

`brew-install.sh` defines `bi`, a `brew install` that rewrites the Brewfile afterwards. On a Mac with brew the shell loads it at startup (`shell/common.sh`), and `$DOTFILES` is set there too.

```sh
bi ripgrep
```

Then, via cron or otherwise, update git repo for posterity.

## System defaults

`macos-defaults.sh` shortens the window and Dock animations. Run it once per machine: `sh provisioning/macos-defaults.sh`.
