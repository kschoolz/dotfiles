# Cheatsheet

What these dotfiles put under my fingers. The first part is what gets used all
day; the sections after it go through each area in full. Only things this repo
sets up or relies on are listed, so every line here should work on a machine
where `makelink.sh` has run.

How keys are written: `Ctrl-A |` means press Ctrl-A, let go, then press `|`.
In tmux, Ctrl-A is the *prefix*: it comes before every tmux key.

## Every day

### On the command line (bash and zsh)

| Press or type | What happens |
|---|---|
| `Up` / `Down` | Earlier commands **that start with what is already typed**. Type `git` then `Up`: only git commands. |
| `Ctrl-R` | Search the whole history: type any part of a command, `Enter` puts it on the line. |
| `Ctrl-T` | Pick a file from a filterable list; its path lands on the line. |
| `Tab` | Complete. Upper and lower case do not matter; all candidates show at once. |
| `z proj` | Jump to the folder with `proj` in its name that I use most. `zi` picks from a list. |
| `Esc` | Leave typing mode for vi keys (`0` `$` `w` `b` `dd` `cw` ...). The prompt says `(cmd)`, the cursor turns into a block. `i` or `a` to type again. |
| `Ctrl-A` / `Ctrl-E` | Start / end of the line, without leaving typing mode. |
| `Ctrl-W` | Delete the word before the cursor. |
| `Ctrl-L` | Clear the screen. |
| the mouse wheel | Scrolls whatever is under it: a pane's history, `less`, `man`, vim. |
| a space, then the command | The command is not saved in the history. |
| `ll` &nbsp; `l.` &nbsp; `bk` | Long listing with hidden files; hidden files only; up one folder. |

### tmux (prefix: Ctrl-A)

| Press or type | What happens |
|---|---|
| `tm` | Enter this project's session, starting it if needed: named after the git repository I am in, or the folder. `tm NAME` for any other; Tab lists them. |
| `tm HOST:` | The same on another machine, by a name ssh knows: its session `main`, over ssh (`tm HOST:NAME` for any other). Comes back by itself after sleep or a lost network. |
| `Ctrl-A s` | Pick another session from a list, with a preview. No detaching needed. |
| `Ctrl-A \|` &nbsp; `Ctrl-A -` | Split into left and right; into top and bottom. Same folder as the pane I am in. |
| `Ctrl-A h` `j` `k` `l` | Go to the pane on the left, below, above, right. Or click it. |
| `Ctrl-A z` | Zoom this pane to the whole window; again to put it back. |
| `Ctrl-A c` | New window. `Ctrl-A 1`...`9` goes to a window, `Ctrl-A Tab` to the one I was in before. |
| `Ctrl-A [` | Scroll back and copy: move with vi keys, `v` to select, `y` to copy, `q` to leave. The mouse wheel does the scrolling too. |
| `Ctrl-A d` | Detach. Everything keeps running; `tm` comes back to it. |
| `Ctrl-A Ctrl-A` | A real Ctrl-A for the shell (start of line). |
| `Ctrl-A ?` | Every key tmux knows, with a description. `q` closes the list. |
| hold `Option`, drag | Select text with iTerm2 instead of tmux (Shift on Linux terminals). |

### Git

| Type | What happens |
|---|---|
| `git st` | Short status with the branch on top. |
| `git lg` | History as a one-line-per-commit graph. |
| `git last` | The last commit and the files it touched. |
| `git unstage FILE` | Take a file back out of the next commit; the changes stay. |
| the prompt's `(master*)` | The branch I am on; `*` means tracked files have uncommitted changes. |

---

## The prompt

```
(host):(2026-12-14 19:21:58):(~/dotfiles):(master*) [1]
(ins) $
```

| Part | Meaning |
|---|---|
| `(host)` | The machine. The first thing to check before a command that matters. |
| date and time | When this prompt appeared, so roughly when the command above it finished. |
| folder | Where I am. |
| `(branch*)` | Only inside a git repo. `*`: tracked files have uncommitted changes. Seven letters and digits instead of a name: no branch is checked out (a rebase, a tag). |
| `[1]` | Only after a command that failed: its exit code. |
| `(ins)` / `(cmd)` | Which vi mode the line is in. The cursor says it too: thin bar while typing, block after `Esc`. (Apple's old bash 3.2 shows neither; zsh, the Mac's default, does.) |

## The command line in detail

### Vi keys

The line is edited like a line in vim. Typing mode is where a new line starts.

| Key (after `Esc`) | What it does |
|---|---|
| `i` `a` `I` `A` | Back to typing: here, after the cursor, at the start, at the end. |
| `0` `$` `w` `b` `e` | Start of line, end of line, next word, word back, end of word. |
| `x` `dw` `dd` `D` | Delete a character, a word, the whole line, to the end of the line. |
| `cw` `cc` `C` | Change a word, the whole line, to the end of the line. |
| `u` | Undo. |
| `k` / `j` | Same as `Up` / `Down`: history lines that begin with what is typed. |
| `/text` `Enter` | Search the history for `text`; `n` for the next match. |

The keys that work *while typing*, so `Esc` is not needed for them: `Ctrl-A`,
`Ctrl-E`, `Ctrl-W`, `Ctrl-L`, `Ctrl-R`, `Ctrl-T`, `Up`, `Down`, `Tab`.

`Ctrl-S` does not freeze the terminal here, as it does by default; it reaches
the program. (If a terminal elsewhere ever freezes: `Ctrl-Q`.)

The same vi keys work in other programs that read a line: `python3`,
`sqlite3`, `psql`, `gdb` (through `~/.inputrc`, and on macOS `~/.editrc`).

### History

- 100,000 commands are kept, each with the time it ran, and each is written
  to disk when it finishes: closing a window loses nothing.
- Each window walks its own history with `Up`; a new window sees everything
  written so far.
- A command typed after a leading space is not recorded. Use it for anything
  with a password or token on the line.
- A line that repeats the one before it is recorded once.

| Type | What happens |
|---|---|
| `history` | bash: everything, with dates. zsh: the last 16, with dates. |
| `history 50` (bash) &nbsp; `history -50` (zsh) | The last 50. |
| `history 1` (zsh) | Everything. |
| `history 1 \| grep ssh` | Every `ssh` command I ever ran here, with its date (bash: `history \| grep ssh`). |

### Ctrl-R, Ctrl-T and `**` (fzf)

Where `fzf` is installed. Inside any fzf list: type to narrow it down, `Up` /
`Down` or `Ctrl-K` / `Ctrl-J` to move, `Enter` to take, `Esc` to give up.

| Press | What happens |
|---|---|
| `Ctrl-R` | The history as a list. The words typed may appear anywhere in the command, in any order. |
| `Ctrl-T` | Files below the current folder. `Tab` marks several; all marked paths land on the line. |
| `vim **` then `Tab` | The same picker, started from a half-typed command (current fzf only; Ubuntu's older package has just the two keys above). |
| `ssh **` then `Tab` | Pick a host from `~/.ssh/config` and known hosts. |
| `kill -9 **` then `Tab` | Pick a process. |

Without fzf, `Ctrl-R` is the shell's plain search: type, and `Ctrl-R` again
for the match before.

### Jumping between folders (zoxide)

Where `zoxide` is installed. It remembers every folder I `cd` or `z` into and
ranks them by how often and how recently.

| Type | What happens |
|---|---|
| `z dot` | Go to the best match for `dot`, from anywhere. |
| `z work api` | Best match with `work` and then `api` in its path. |
| `zi` &nbsp; `zi api` | Pick from the list of matches (uses fzf). |
| `z -` | The folder I was in before. |
| `z ..` &nbsp; `z some/path` | A real path works as with `cd`. |
| `zoxide query -l` | Everything it remembers, best first. |

A folder has to be visited once before `z` knows it.

### Tab completion

- Case does not matter: `cd doc` + `Tab` finds `Documents`.
- All candidates are listed at the first `Tab`, colored like `ls`.
- In zsh the full completion system is on: `git ch` + `Tab` offers
  subcommands, `git checkout ` + `Tab` branches, `ssh ` + `Tab` hosts, and
  `ls -` + `Tab` the options with a description.

### Aliases

| Alias | Is |
|---|---|
| `ll` | `ls -la` |
| `l.` | `ls -d .*`: hidden files only |
| `ls` | colored, the same on the Mac and on Linux: folders and links bold cyan, programs bold green |
| `bk` | `cd ..` |
| `grep` | `grep -E --color=auto`: extended regular expressions, matches colored |
| `tree` | `tree -C`: colored |
| `network-restart` | Linux only: restart NetworkManager |

With `-E`, the characters `|`, `+`, `?`, `(` and `)` are operators as they
stand, with no backslash in front: `grep 'error|warning' log`. `\grep` or
`command grep` runs the plain command without the alias.

### One machine's own settings

`~/.shellrc.local` is read last by both shells and is not in the repo. Host
names, tokens, an employer's settings and anything else that concerns one
machine go there.

## tmux in detail

One terminal window; tmux makes the windows (like tabs) and panes (splits)
inside it, and keeps them alive when the terminal closes or ssh drops.
Every key below comes after the prefix, `Ctrl-A`.

### Sessions

One session for each project, left running: its windows, folders and
history are there when I come back.

| Type or press | What happens |
|---|---|
| `tm` | The session of the project I am in. Named after the git repository around me (a new one starts at its top folder), or after the current folder; `main` in the home folder. Dots in a name become `_`. |
| `tm work` | The session `work`; a new one starts in the current folder. `tm` then Tab lists the sessions. |
| inside tmux | `tm` and `tm work` switch this terminal to that session; nothing is nested. |
| `tm HOST:` &nbsp; `tm HOST:work` | The session `main`, or `work`, on another machine. See below. |
| `tmux new -A -s main` | What `tm main` does, without `tm`: attach to `main`, or start it. The iTerm2 profile "dotfiles tmux" runs this. |
| `tmux ls` | The sessions that exist. |
| `tmux attach -t work` | Attach to one by name. |
| `d` | Detach; the session keeps running. |
| `s` | Pick a session from a list, with a preview. |
| `$` | Rename the session. |
| `tmux kill-session -t work` | End a session and everything in it. |

### Windows

| Press | What happens |
|---|---|
| `c` | New window, in the current folder. |
| `1`...`9` | Go to that window. They are numbered from 1, left to right in the status line. |
| `n` / `p` | Next / previous window. |
| `Tab` | The window I was in before. |
| `w` | Pick a window from a tree of all sessions. |
| `,` | Rename the window. |
| `&` | Close the window, after a yes. |

### Panes

| Press | What happens |
|---|---|
| `\|` / `-` | Split left-right / top-bottom, in the current folder. (`%` and `"` do the same.) |
| `h` `j` `k` `l` | Go left, down, up, right. |
| `H` `J` `K` `L` | Resize by 5 in that direction. Press again within half a second to repeat without the prefix. |
| `z` | Zoom the pane to the whole window and back. |
| `Space` | Cycle through the ready-made layouts (side by side, stacked, one big and the rest small...). |
| `{` / `}` | Swap this pane with the one before / after it. |
| `!` | Move this pane into a window of its own. |
| `q` | Show each pane's number; press a number to go there. |
| `x` | Close the pane, after a yes. `exit` or `Ctrl-D` in its shell does the same. |

### Scrolling back and copying

`[` enters copy mode; so does turning the mouse wheel. The keys are vim's.

| Key (in copy mode) | What it does |
|---|---|
| `k` `j` `Ctrl-U` `Ctrl-D` `g` `G` | Line up and down, half a page up and down, the very top, the bottom. |
| `/text` &nbsp; `?text` | Search down / up; `n` and `N` for the next and the one before. |
| `v` &nbsp; `V` &nbsp; `Ctrl-V` | Start selecting; whole lines; a block. |
| `y` or `Enter` | Copy and leave copy mode. |
| `q` | Leave without copying. |

`]` pastes what was copied; `=` picks from everything copied earlier. On the
Mac a copy is also in the system clipboard, so Cmd-V works. From a tmux on a
remote machine the copy travels through the terminal to the local clipboard;
iTerm2 allows that when Settings > General > Selection > "Applications in
terminal may access clipboard" is on.

### Mouse

Wheel: scroll what is under it. At a prompt that is the pane's history; in
`less`, `man`, `git log` or vim it is that program. Click: choose a pane, or
a window in the status line. Drag a border: resize. Drag over text: select and copy with tmux
(panes are respected). **Option-drag** (Shift-drag on Linux): select with the
terminal instead, straight across panes.

### Sessions on another machine

`tm HOST:NAME` is `tm NAME` on the machine `HOST`, any name ssh knows
(`~/.ssh/config`; Tab lists them). The session lives in that machine's tmux,
so it outlasts this one's sleep, network and terminal; only the connection is
from here.

| What happens | What `tm` does |
|---|---|
| The network drops, the laptop sleeps | Notices within 45 s, says so, and connects again every few seconds until it works. tmux there draws everything as it was. |
| `Ctrl-A d` (detach), or the session ends | Stops; back at the prompt here. |
| The host cannot be reached at the start | Shows ssh's error and stops: nothing is tried for ever. |
| Typed in a plain terminal tab | The tab becomes that machine's tmux: one tmux, one Ctrl-A. |
| Typed inside tmux here | A window `NAME@HOST` in this session, with that machine's tmux inside (below). Typed again, it goes to that window. Closing the window ends the connection, not the session there. |

Eternal Terminal instead of ssh, for the hosts that run its server: name
them in `~/.shellrc.local`, `export TM_ET_HOSTS="box1 box2"`. `et` keeps
one connection alive through sleep and a change of network, with no wait and
no reconnecting. While it cannot reach its server, `tm` says so and uses ssh.

### tmux inside tmux

A tmux here, ssh to another machine, tmux there: both listen to Ctrl-A, and
the outer one takes it.

| Press | What happens |
|---|---|
| `Ctrl-A Ctrl-A` | Passes one Ctrl-A on: `Ctrl-A Ctrl-A c` makes a window in the inner tmux. |
| `F12` | Puts the outer tmux to sleep: every key, and the mouse, goes to the inner one. The status line turns dark and starts with "asleep (F12 wakes)". On a MacBook's keyboard: `fn-F12`. |
| `F12` again | Wakes it. |

The status line's right end names the machine each tmux runs on. A copy made
in the inner tmux reaches this machine's clipboard through both.

### Other

| Press | What happens |
|---|---|
| `?` | All keys with descriptions. |
| `:` | tmux's command line, for anything without a key (`:swap-window -t 1`). Edited like the shell's: vi keys after `Esc`; `q` then closes it. |
| `r` | Read `~/.tmux.conf` again after changing it. |
| `t` | A big clock. Any key closes it. |

## iTerm2 (macOS)

`makelink.sh` adds two profiles, found in the Profiles menu and under
Settings > Profiles:

- **dotfiles**: dark colors (Tango Dark), Menlo 16, 120 x 36, a silent bell,
  100,000 lines of scrollback, and new tabs and splits in the current folder.
- **dotfiles tmux**: the same, opening straight into the tmux session `main`.

To make one the default: Settings > Profiles, select it, Other Actions > Set
as Default.

| Press | What happens |
|---|---|
| left `Option` + key | Alt + key for programs in the terminal. |
| right `Option` + key | Types the character: `Option-e e` is é, `Option-u u` is ü, `Option--` is –. |
| `Cmd-Enter` | Full screen and back: the natural state of a tmux window. |
| `Cmd-+` / `Cmd--` / `Cmd-0` | Bigger / smaller / normal text. |
| `Option`-drag | Select text with iTerm2 while tmux has the mouse. |

After a `git pull` that changes the profiles, run `./makelink.sh` again;
iTerm2 picks the new copy up at once.

## vim

What `vimrc` sets, not vim itself:

- **It acts like the shell and tmux.** `Esc` takes effect at once. The
  cursor is a thin bar while typing and a block otherwise, as at the prompt.
  The mouse works: the wheel scrolls, a click moves the cursor, a drag
  selects or resizes a split; Option-drag (Shift on Linux) selects with the
  terminal instead.
- **`y`, `d` and `p` use the system clipboard**, like `y` in tmux's copy
  mode: yank in vim, Cmd-V anywhere, and the other way round. Only where vim
  is built with clipboard support (the Mac's is; most servers' are not).
  `"_dd` deletes a line without putting it on the clipboard.

- **Line numbers are relative**, with the real number on the current line:
  the number beside a line is the count to type, `7j` or `d3k`.
- **Indent is 4 spaces**, never tabs; `>>` and `<<` snap to a multiple of 4.
- **Search** jumps as I type and ignores case; matches do not stay lit.
- **Long lines do not wrap**; text from column 100 on is shown on red.
- **Invisible characters show**: `$` at each line's end and `^I` for a tab,
  so stray tabs and trailing spaces are seen. `:set nolist` hides them for a
  moment, for copying with the mouse.
- **The status line** always shows the file's path, encoding, line endings,
  type, and column, line and percent.

vim is the `$EDITOR`, so git commit messages and `crontab -e` open in it.

## Git

Besides the four aliases at the top, `gitconfig` changes how git behaves:

| When | What happens | Then |
|---|---|---|
| `git pull` and both sides have new commits | It stops instead of making a merge commit. | `git pull --rebase` to put my commits on top, or `git merge` to merge on purpose. |
| First `git push` of a new branch | It just works; the upstream is set. | |
| `git commit` without `-m` | The diff being committed is shown below the message, to read while writing. | |
| A merge conflict | The markers have a middle part: the text both sides started from. | |
| `git diff` of moved code | Moved lines get their own colors instead of looking deleted and added. | |
| `git fetch` or `pull` | Branches deleted on the server disappear here too. | |
| `git init` | The first branch is `main`. | |

`.DS_Store` and vim's swap files are ignored in every repo. Name and email are
not in this repo: each machine's own `~/.gitconfig` has them, and whatever it
sets wins over the shared file.

## Homebrew (macOS)

| Type | What happens |
|---|---|
| `bi PACKAGE` | `brew install`, then rewrite the `Brewfile` so the repo's list follows. Only on the Mac that has the opt-in line in `~/.shellrc.local` (see `provisioning/README.md`). |
| `brew bundle install --file="$DOTFILES/Brewfile"` | Install everything on the list: a new Mac. |
| `brew bundle check --verbose --file="$DOTFILES/Brewfile"` | What is on the list but not installed. |
| `brew bundle cleanup --file="$DOTFILES/Brewfile"` | What is installed but not on the list. It only reports unless given `--force`. |

## Keeping the dotfiles

| Type | What happens |
|---|---|
| `cd "$DOTFILES"` | The clone, wherever it is on this machine. |
| `git pull && ./makelink.sh` | Bring a machine up to date. Running `makelink.sh` again is harmless. |
| `./makelink.sh -n` | Only say what would be done. |
| `./makelink.sh -u` | Take the dotfiles off this machine again. |
| `tests/run.sh` | Try everything in throwaway home folders; before every push. |

Edits to `~/.vimrc`, `~/.tmux.conf`, `~/.inputrc` and the other linked files
are edits to the repo: `git diff` shows them. A changed shell file takes
effect in a new terminal; a changed `tmux.conf` after `Ctrl-A r`.
