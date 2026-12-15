# dotfiles

My terminal environment (shell, vi keys, vim, tmux), kept in one place so a new
machine feels like home after a clone and one command.

Began from http://blog.smalleycreative.com/tutorials/using-git-and-github-to-manage-your-dotfiles/ w/ modifications.

## What is here

| Path | What it is | How it reaches the machine |
|---|---|---|
| `config_files/inputrc`, `editrc`, `vimrc`, `tmux.conf`, `gitignore_global` | Files that are wholly mine | Symlinked to `~/.<name>` |
| `config_files/gitconfig` | Git settings for every machine | An `[include]` added at the top of the machine's own `~/.gitconfig` |
| `shell/common.sh` | Editor, pager, colors, aliases; shared by bash and zsh | Sourced by the two files below |
| `shell/bash.sh`, `shell/zsh.sh` | Prompt, vi keys and other per-shell settings | One line added to the machine's own `~/.bashrc` / `~/.zshrc` |
| `makelink.sh` | Makes the links and adds the lines | Run by hand |
| `provisioning/` | macOS only: Homebrew package list, system defaults | Run by hand |
| `tests/`, `.github/workflows/check.yml` | Checks of the install script and of real bash and zsh sessions | Run by GitHub on every push, on Ubuntu and macOS |

## What it gives a terminal

- **Vi keys on the command line**, in bash and zsh. `(ins)` or `(cmd)` in front
  of the `$` and the cursor's shape (thin bar, block) show the mode.
- **One prompt everywhere:** `(host):(date time):(folder):(git branch) [exit code]`,
  then the `$` on its own line. The branch appears inside a git repo, with a
  `*` when tracked files have uncommitted changes; the exit code only after a
  command that failed.
- **History:** 100,000 commands, each with its date (`history`), written as it
  happens so closing a window loses nothing. A command typed after a leading
  space is not recorded. bash keeps it in `~/.bash_history_long` (see
  `shell/bash.sh` for why not `~/.bash_history`).
- **Tab completion** that ignores case, lists the candidates at the first Tab
  and colors them. In zsh the full completion system is on: git subcommands
  and branches, options, ssh hosts.
- **Up and Down** (and `k`/`j` after Esc) walk only the history lines that
  begin with what is already typed.
- **Ctrl-A, Ctrl-E, Ctrl-L** work while typing, although vi mode is on.
- **Vi keys in macOS's own `python3` and `sqlite3`**, through `~/.editrc`.
- **Git:** a pull that cannot fast-forward stops instead of merging; the first
  push of a branch sets its upstream; new repos start on `main`; deleted
  remote branches are pruned; diffs show moved lines; conflicts show the
  original text; the diff is shown while writing a commit message;
  `.DS_Store` and vim swap files are ignored everywhere; `git st`, `git lg`,
  `git last`, `git unstage`.
- **Where `fzf` is installed:** Ctrl-R searches the history in a filterable
  list, Ctrl-T picks a file.
- **Where `zoxide` is installed:** `z part-of-a-name` jumps to a folder visited
  before; `zi` picks from a list.
- **Aliases:** `ll`, `l.` (hidden files), `bk` (up one folder), `grep` with
  extended regular expressions, colored `ls` and `tree`.

The machine's own `~/.bashrc`, `~/.zshrc` and `~/.gitconfig` are never
replaced, only given one line (git: two), because the system's copies carry
history, completion, the name and email for commits, and whatever installers
have added. In `~/.gitconfig` the include sits at the top, so anything the
machine sets itself wins over the shared file.

## New computer

```sh
cd
git clone https://github.com/kschoolz/dotfiles.git    # or git@github.com:kschoolz/dotfiles.git with an SSH key on GitHub
~/dotfiles/makelink.sh
```

`makelink.sh -n` shows what it would do without doing it. Running it again is
harmless. Any file it replaces is moved to `~/.dotfiles-backup/<time>/`.

To take it off a machine again: `~/dotfiles/makelink.sh -u`. It removes the
links and the lines the install added and nothing else, and says what is left
(the clone, `~/.shellrc.local`, the backups).

## Settings for one machine only

Put them in `~/.shellrc.local`. Both shells source it last, so it can override
anything here. It is also the place for anything private: this repo is public.

## On a machine that is not mine (an employer's laptop, a server)

The same clone and the same command, with these rules:

- **Read only.** Clone over plain HTTPS and never log in to my GitHub account
  there. Without a login nothing can be pushed, so nothing of the employer's
  can reach this public repo by accident. A change thought of there is typed
  again at home.
- **Everything about the employer stays outside the clone,** in
  `~/.shellrc.local`. If it deserves version control, that is the employer's
  git, not this repo.
- **Read before pulling:** `git fetch`, then `git log -p ..origin/master`, then
  `git merge`, and only a commit with a green check. Nothing here pulls by
  itself or downloads anything when a shell starts, and it should stay so.
- **Provisioning is not for these machines:** the Brewfile, `bi` and
  `macos-defaults.sh` describe my own Mac.
- **Leaving:** `makelink.sh -u`.
- **No GitHub access:** copy the folder over; `makelink.sh` does not need git.
- **Shared accounts, production, short-lived hosts:** install nothing; type
  `set -o vi`.
- The employer's rules come first. Ask before the first clone.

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
