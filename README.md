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
| `bin/tm` | `tm`: this terminal into a named tmux session, here or on another machine | Run through a function in `shell/common.sh`; nothing is added to the PATH |
| `config_files/iterm2-profile.json` | macOS only: two iTerm2 profiles, "dotfiles" and "dotfiles tmux" | Copied into iTerm2's `DynamicProfiles` folder |
| `makelink.sh` | Makes the links, adds the lines, copies the profile | Run by hand |
| `CHEATSHEET.md` | The keys and commands all of this gives, most used first | Read on GitHub or in the clone |
| `provisioning/` | macOS only: Homebrew package list, system defaults | Run by hand |
| `tests/`, `.github/workflows/check.yml` | Checks of the install script and of real bash and zsh sessions | Run by GitHub on every push, on Ubuntu and macOS |

## What it gives a terminal

The keys and commands to use it are in [CHEATSHEET.md](CHEATSHEET.md).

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

## One set of rules for every tool

The terminal, tmux, the shell and vim each have their own defaults for the
same things. Here they are set to agree, and a change to one of them should
keep it so:

| Rule | iTerm2 | tmux | bash and zsh | vim |
|---|---|---|---|---|
| A dark background | Tango Dark | a dark grey status line | prompt and `ls` colors chosen for it | `background=dark` |
| The same color for the same thing | | machine name in bold cyan | machine name in bold cyan; `ls` colors alike on macOS and Linux; fzf in the terminal's 16 colors | |
| vi keys | | copy mode, command line | command line | |
| `Esc` acts at once | sends it at once | waits 10 ms | waits 50 ms | waits 50 ms |
| The cursor shows the mode: thin bar typing, block otherwise | draws it | passes it on | sets it | sets it |
| The mouse belongs to the program; Option-drag (Shift on Linux) gives it to the terminal | | wheel, click, drag | | wheel, click, drag |
| The wheel scrolls what is under it | | history, or arrow keys to `less` and `man` | | its own buffer |
| 100,000 lines kept | scrollback | per pane | history | |
| New panes, tabs and windows start in the current folder | tabs and splits | windows and panes | | |
| A copy reaches the system clipboard | selection | `y`, drag | | `y`, `d` (where vim is built with clipboard support) |
| `Ctrl-S` goes to the program | | | `stty -ixon` | |

Known seams, left as they are on purpose:

- `Ctrl-A` is tmux's prefix and the shell's "start of line"; inside tmux the
  second is `Ctrl-A Ctrl-A`.
- Two tmuxes, one inside the other over ssh, both want `Ctrl-A`. The outer
  one has it until `F12` puts it to sleep.
- The greeting of a login shell is not printed inside tmux, where every pane
  is one.
- Panes are moved between with `Ctrl-A h j k l`, vim's own windows with
  `Ctrl-W h j k l`: two sets, because the single-key schemes for both take
  `Ctrl-L` and `Ctrl-K` away from the shell.

## tmux as the window manager

One terminal window, and tmux makes the windows and panes inside it; the
session survives a closed window or a dropped ssh connection. `tmux.conf`
gives the reason for every line; in short (needs tmux 3.2 or newer):

| Keys | What they do |
|---|---|
| `Ctrl-A` | The prefix, before every key below. `Ctrl-A Ctrl-A` sends a real Ctrl-A (start of line), and reaches a tmux running inside this one over ssh. |
| `F12` (no prefix) | With a tmux inside this one: put this one to sleep, so that every key and the mouse go to the inner one; again to wake it. The status line says which. |
| `\|` and `-` | Split into left/right or top/bottom, in the current folder |
| `c` | New window, in the current folder |
| `h` `j` `k` `l` | Go to the pane on the left, below, above, right |
| `H` `J` `K` `L` | Resize the pane; may be repeated without the prefix |
| `1`...`9`, `Tab` | Go to window 1...9; back to the window before |
| `[`, then `v`, `y` | Copy mode with vi keys: `v` selects, `Ctrl-V` a block, `y` copies |
| `d` | Detach: tmux keeps running, `tmux attach` returns to it |
| `r` | Read `tmux.conf` again |

- **`tm`:** this terminal into a named session, starting it if there is
  none; the same command starts it, returns to it and switches to it. `tm`
  is the session of the project it is typed in (named after the git
  repository, or the folder), `tm NAME` any other, with Tab listing them.
  Typed inside tmux it switches sessions instead of nesting.
- **`tm HOST:NAME`:** the same on another machine, by any name ssh knows.
  The session lives in that machine's tmux, so the connection is something
  to throw away: `tm` asks ssh for keepalives, notices a lost connection
  within 45 s and makes it again until it works, and tmux draws everything
  as it was. A host that never answered is an error, not a loop. For hosts
  named in `$TM_ET_HOSTS` (set in `~/.shellrc.local`) it uses
  [Eternal Terminal](https://eternalterminal.dev/), which keeps one
  connection alive through sleep and a change of network, and falls back to
  ssh while `et` cannot reach its server. Needs only tmux on the other
  machine; for `et`, its server too (port 2022).
- **Not in `tm`, on purpose:** layouts, restoring sessions after a reboot,
  starting tmux at login, and anything about hosts, which are ssh's.
- **Mouse:** the wheel scrolls a pane's history, a click picks a pane or
  window, a drag on a border resizes. To select text with the terminal
  instead of tmux, hold Option (iTerm2) or Shift (Linux terminals).
- **Copying:** on a Mac a copy lands in the system clipboard. From a tmux on
  a remote machine it travels through the terminal, which iTerm2 permits when
  Settings > General > Selection > "Applications in terminal may access
  clipboard" is on; a tmux around that one passes it on (`set-clipboard on`).
- **The same on every machine:** 100,000 lines of history per pane, windows
  numbered from 1, Esc passed on at once (vi mode), 24-bit color, a quiet
  status line with the machine's name on the right.

## The iTerm2 profiles (macOS)

`makelink.sh` adds two profiles to iTerm2 (Settings > Profiles):

- **dotfiles**: the settings in the table below.
- **dotfiles tmux**: the same, but a window opens straight into the tmux
  session `main`, starting it if needed. Every window with this profile shows
  that one session; closing the window or detaching leaves tmux running.
  Where tmux is not installed it opens a plain shell.

Neither is made the default and no other iTerm2 setting is changed; to use
one for every new window, select it there and choose Other Actions > Set as
Default. JSON has no comments, so the reasons are here:

| Setting | Value | Why |
|---|---|---|
| Colors | Tango Dark, the same in macOS light and dark mode | The prompt and the `ls` colors in `shell/` are written for a dark background: bold white text cannot be read on white. Tango is also the palette of Ubuntu's terminal, so a color means the same on every machine. |
| Font | Menlo 16 | Ships with macOS, so nothing to install; iTerm2's own default (Monaco 12) is small on a laptop screen. |
| Window | 120 x 36 | Room for a side-by-side diff or two tmux panes; 80 x 25 is the default. |
| `TERM` | `xterm-256color` | What vim, tmux and the remote machines expect. |
| Left Option | sends Esc+ | Makes it the Alt key of terminal programs (Alt-Enter, tmux and vim bindings). |
| Right Option | unchanged | Still types é, ü, – and the like. |
| Scrollback | 100,000 lines | Enough to find anything; not unlimited, so a runaway command cannot fill the memory. |
| Bell | no sound | The tab still shows a bell mark. |
| Starting folder | home for a new window; the current folder for a new tab or split | A split or tab is nearly always for the work at hand. |

Whatever the file does not set, iTerm2 takes from that Mac's default profile.
The file is copied, not linked, because iTerm2 stops noticing changes to a
linked file once git has replaced it (`makelink.sh` has the details); so after
a pull that changes the profile, run `./makelink.sh` again. iTerm2 picks the
new copy up within a second, without a restart.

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

On the other machines: `git pull`, and `./makelink.sh` if a file was added or
the iTerm2 profile changed.

## Checks

`tests/run.sh` tries everything in throwaway home folders and never touches the
real one: the install on a new machine and on an old-layout machine, then a
real bash and zsh session (prompt, vi keys, aliases), then the iTerm2 profiles
(sound, nothing private in them, copied on macOS only) and `tmux.conf` in a
real tmux, the mouse wheel and a tmux inside a tmux included, `vimrc` in vim,
and `tm`, for other machines with stand-ins for ssh and et. GitHub runs it on every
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
