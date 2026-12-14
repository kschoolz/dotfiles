# dotfiles

My terminal environment (shell, vi keys, vim, tmux), kept in one place so a new
machine feels like home after a clone and one command.

Began from http://blog.smalleycreative.com/tutorials/using-git-and-github-to-manage-your-dotfiles/ w/ modifications.

## What is here

| Path | What it is | How it reaches the machine |
|---|---|---|
| `config_files/inputrc`, `vimrc`, `tmux.conf` | Files that are wholly mine | Symlinked to `~/.<name>` |
| `shell/common.sh` | Editor, pager, colors, aliases; shared by bash and zsh | Sourced by the two files below |
| `shell/bash.sh`, `shell/zsh.sh` | Prompt, vi keys and other per-shell settings | One line added to the machine's own `~/.bashrc` / `~/.zshrc` |
| `makelink.sh` | Makes the links and adds the lines | Run by hand |
| `provisioning/` | macOS only: Homebrew package list, system defaults | Run by hand |
| `tests/`, `.github/workflows/check.yml` | Checks of the install script and of real bash and zsh sessions | Run by GitHub on every push, on Ubuntu and macOS |

The machine's own `~/.bashrc` and `~/.zshrc` are never replaced, only given one
line, because the system's copies carry history, completion and whatever
installers have added.

## New computer

```sh
cd
git clone https://github.com/kschoolz/dotfiles.git    # or git@github.com:kschoolz/dotfiles.git with an SSH key on GitHub
~/dotfiles/makelink.sh
```

`makelink.sh -n` shows what it would do without doing it. Running it again is
harmless. Any file it replaces is moved to `~/.dotfiles-backup/<time>/`.

## Settings for one machine only

Put them in `~/.shellrc.local`. Both shells source it last, so it can override
anything here. It is also the place for anything private: this repo is public.

## Changing things

Edit the files in `~/dotfiles` (the links mean `~/.vimrc` *is* `config_files/vimrc`), then:

```sh
cd ~/dotfiles
git pull
git add -p
git commit -m 'Changed vim colorscheme!'
git push
```

On the other machines: `git pull`, and `./makelink.sh` if a file was added.

## Checks

`tests/run.sh` tries everything in throwaway home folders and never touches the
real one: the install on a new machine and on an old-layout machine, then a
real bash and zsh session (prompt, vi keys, aliases). GitHub runs it on every
push on Ubuntu and macOS, together with `shellcheck`; a red mark on a commit
means do not pull it onto a machine yet.

## What does not belong here

This repo is public. No keys, tokens or passwords; no host names or addresses;
nothing about an employer. Those go in `~/.shellrc.local` on the machine they
concern.

## Moving a machine from the old layout (before 2026-12-13)

The history was rewritten on 2026-12-13, so a plain `git pull` will refuse.

```sh
cd ~/dotfiles
git fetch origin
git reset --hard origin/master    # untracked files such as bashrc.private are left alone
./makelink.sh
```

`makelink.sh` removes the old links to `bashrc`, `bash_profile` and
`dir_colors`, creates a small `~/.bashrc` (and `~/.bash_profile` where needed),
and moves `bashrc.private` to `~/.shellrc.local`. Two things from the old
`bash_profile` are not carried over because they were specific to one Mac; add
them to that Mac's `~/.shellrc.local` if still wanted:

```sh
# Google Cloud SDK: PATH and completion
[ -f ~/Downloads/google-cloud-sdk/path.bash.inc ] && . ~/Downloads/google-cloud-sdk/path.bash.inc
[ -f ~/Downloads/google-cloud-sdk/completion.bash.inc ] && . ~/Downloads/google-cloud-sdk/completion.bash.inc
```
