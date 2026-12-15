#!/bin/bash
############################
# tests/run.sh
# Checks that this repo does what it promises, without touching the real home
# folder: every case gets a new empty $HOME with a copy of the repo in it.
# Run it by hand before a push (`tests/run.sh`); GitHub runs it on every push,
# on Ubuntu and on macOS (.github/workflows/check.yml).
#
# What it covers:
#   A. makelink.sh on a new machine: the dry run changes nothing, the real run
#      links and adds the source line, a second run changes nothing.
#   B. makelink.sh on a machine still on the pre-2026-12 layout.
#   C. Real interactive bash and zsh sessions (tests/shell_session.py),
#      tm included, against a tmux of its own.
#   D. A non-interactive shell that reads ~/.bashrc stays silent and gets no
#      aliases, so scripts, scp and rsync are unaffected.
#   E. makelink.sh -u takes off exactly what the install added.
#   F. bi writes the Brewfile with the Homebrew this machine has (skipped
#      where there is no Homebrew).
#   G. The iTerm2 profiles: the file is sound and holds nothing private; on
#      macOS makelink.sh copies it into iTerm2's folder and -u takes it out
#      again; on Linux, and on a Mac without iTerm2, nothing is touched.
#   H. tmux reads tmux.conf without complaint and ends up with the settings
#      it promises, and the mouse wheel does the right thing in less, in vim
#      and at a prompt (skipped where tmux is missing or older than 3.2).
#   I. vim reads vimrc without complaint and has the settings that make it
#      act like the shell and tmux (skipped where vim is missing).
#
# Written for the bash 3.2 that macOS ships: no arrays, no ${var,,}.
############################

set -eu

src=$(cd "$(dirname "$0")/.." && pwd -P)
homes=""
tmux_socket=""

fail() { echo "FAIL: $*" >&2; exit 1; }
ok()   { echo "  ok: $*"; }

# A new empty home with the repo copied to ~/dotfiles. pwd -P because macOS
# hands out temp folders through a symlink (/var -> /private/var).
new_home() {
    HOME=$(cd "$(mktemp -d)" && pwd -P)
    export HOME
    homes="$homes $HOME"
    mkdir "$HOME/dotfiles"
    (cd "$src" && tar -cf - --exclude .git .) | tar -xf - -C "$HOME/dotfiles"
    cd "$HOME"
}
cleanup() {
    # The tmux server of section H, should a check have failed while it ran.
    [ -z "$tmux_socket" ] || tmux -S "$tmux_socket" kill-server 2>/dev/null || true
    for h in $homes; do rm -rf "$h"; done
}
trap cleanup EXIT

# Everything makelink.sh may touch, as one checksum: names in the home folder,
# where the links point, and the rc files' contents.
state() {
    (
        cd "$HOME"
        find . -mindepth 1 -maxdepth 1 ! -name dotfiles | sort
        for l in .inputrc .editrc .vimrc .tmux.conf .gitignore_global; do readlink "$l" 2>/dev/null || echo "no $l"; done
        cat .bashrc .zshrc .bash_profile .gitconfig 2>/dev/null || true
        ls -A1 dotfiles
    ) | cksum
}
linked() { [ "$(readlink "$HOME/.$1")" = "$HOME/dotfiles/config_files/$1" ] || fail ".$1 is not linked into the repo"; }

echo "A. A new machine"
new_home
# Like Ubuntu's: it sets a small history limit before our line is reached.
printf '%s\n' '# the system bashrc' 'SYSTEM_BASHRC=kept' 'HISTSIZE=1000' 'HISTFILESIZE=2000' > .bashrc
# Also like Ubuntu's: a login bash reads ~/.profile, which passes on to ~/.bashrc.
# shellcheck disable=SC2016  # the $ are for the shell that reads .profile
printf '%s\n' '# the system profile' '[ -n "$BASH_VERSION" ] && [ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"' > .profile
i=1; while [ "$i" -le 30 ]; do echo "echo old $i"; i=$((i + 1)); done > .bash_history
before=$(state)
./dotfiles/makelink.sh -n >/dev/null
[ "$(state)" = "$before" ] || fail "the dry run changed something"
ok "the dry run changes nothing"
./dotfiles/makelink.sh >/dev/null
linked inputrc; linked editrc; linked vimrc; linked tmux.conf; linked gitignore_global
ok "inputrc, editrc, vimrc, tmux.conf and gitignore_global are linked"
# No ~/.gitconfig existed, so one was made that only includes the shared file.
[ "$(git config --global --includes --get pull.ff)" = only ] || fail "git does not see the shared pull.ff through ~/.gitconfig"
[ "$(git config --global --includes --get alias.st)" = "status --short --branch" ] || fail "git does not see the shared aliases"
ok "git reads the shared settings through an include in ~/.gitconfig"
grep -q 'SYSTEM_BASHRC=kept' .bashrc || fail "the machine's own .bashrc lost its contents"
[ "$(grep -c 'shell/bash.sh' .bashrc)" = 1 ] || fail ".bashrc should have exactly one source line"
ok "the machine's .bashrc is kept and gains one line"
[ ! -e .bash_profile ] || fail ".bash_profile was created although .profile exists"
[ ! -e .dotfiles-backup ] || fail "a backup was made although nothing was replaced"
after=$(state)
./dotfiles/makelink.sh >/dev/null
[ "$(state)" = "$after" ] || fail "a second run changed something"
ok "a second run changes nothing"

echo "C. Interactive shells (in the home from A)"
echo 'export LOCAL_MARK=yes' > .shellrc.local
python3 "$src/tests/shell_session.py" bash
if command -v zsh >/dev/null 2>&1; then
    [ "$(grep -c 'shell/zsh.sh' .zshrc)" = 1 ] || fail ".zshrc should have exactly one source line"
    python3 "$src/tests/shell_session.py" zsh
else
    echo "  zsh is not installed here: skipped"
fi

# libedit reads ~/.editrc, not ~/.inputrc. On macOS Apple's sqlite3 and python3
# are built on it; elsewhere they use readline and there is nothing to check.
if [ "$(uname -s)" = Darwin ]; then
    python3 "$src/tests/shell_session.py" editrc
else
    echo "  ~/.editrc: no libedit programs to try here (macOS only): skipped"
fi

echo "D. A non-interactive shell"
out=$(bash -c '. ~/.bashrc; alias | wc -l' 2>&1 | tr -d ' ')
[ "$out" = 0 ] || fail "a non-interactive shell printed something or got aliases: $out"
ok "silent, no aliases"

echo "B. A machine on the old layout"
new_home
ln -s "$HOME/dotfiles/config_files/bashrc" .bashrc          # dangling: the file is gone from the repo
ln -s "$HOME/dotfiles/config_files/bash_profile" .bash_profile
ln -s "$HOME/dotfiles/config_files/dir_colors" .dir_colors
ln -s /somewhere/else/tmux.conf .tmux.conf
echo '" my old vimrc' > .vimrc
echo 'export FROM_PRIVATE=yes' > dotfiles/bashrc.private
./dotfiles/makelink.sh >/dev/null
[ ! -L .bashrc ] || fail "the old .bashrc link is still there"
[ -f .bashrc ] || fail "no new .bashrc was created"
[ ! -L .bash_profile ] || fail "the old .bash_profile link is still there"
grep -q 'bashrc' .bash_profile || fail ".bash_profile should be a small file that reads .bashrc"
[ ! -L .dir_colors ] || fail "the old .dir_colors link is still there"
ok "old links to bashrc, bash_profile and dir_colors are gone; small rc files take their place"
linked vimrc; linked tmux.conf
grep -q 'my old vimrc' .dotfiles-backup/*/.vimrc || fail "the replaced .vimrc was not backed up"
ok "a real .vimrc is backed up before it is replaced"
grep -q 'FROM_PRIVATE=yes' .shellrc.local || fail "bashrc.private was not moved to ~/.shellrc.local"
[ ! -e dotfiles/bashrc.private ] || fail "bashrc.private is still inside the repo"
ok "bashrc.private moved out of the repo to ~/.shellrc.local"

echo "E. Undo (makelink.sh -u)"
# The old-layout home from B is the harder case: the install created .bashrc
# and .bash_profile itself there, so undo must remove them again.
installed=$(state)
./dotfiles/makelink.sh -n -u >/dev/null
[ "$(state)" = "$installed" ] || fail "the dry run of the undo changed something"
ok "the dry run of the undo changes nothing"
rm .tmux.conf; echo '# my own tmux file' > .tmux.conf     # no longer ours: must survive
./dotfiles/makelink.sh -u >/dev/null
[ ! -L .vimrc ] || fail ".vimrc link was not removed"
[ ! -L .inputrc ] || fail ".inputrc link was not removed"
grep -q 'my own tmux file' .tmux.conf || fail "a .tmux.conf that is not our link was touched"
[ ! -e .bashrc ] || fail "the .bashrc the install had created was not removed"
[ ! -e .bash_profile ] || fail "the .bash_profile the install had created was not removed"
[ ! -e .zshrc ] || fail "the .zshrc the install had created was not removed"
[ ! -e .gitconfig ] || fail "the .gitconfig the install had created was not removed"
[ -e .shellrc.local ] || fail "undo removed ~/.shellrc.local"
[ -d dotfiles ] || fail "undo removed the clone"
[ -d .dotfiles-backup ] || fail "undo removed the backups"
ok "links and created rc files are gone; a foreign .tmux.conf, the local file, the clone and the backups stay"

new_home
printf '%s\n' '# the system bashrc' 'SYSTEM_BASHRC=kept' > .bashrc
printf '%s\n' '# the system profile' > .profile
cp .bashrc bashrc.before
# A machine with its own git settings: they must win over the shared ones.
printf '[user]\n\tname = Test Person\n[pull]\n\tff = false\n' > .gitconfig
cp .gitconfig gitconfig.before
./dotfiles/makelink.sh >/dev/null
[ "$(head -1 .gitconfig | cut -c1-9)" = "[include]" ] || fail "the include is not at the top of ~/.gitconfig"
[ "$(git config --global --includes --get user.name)" = "Test Person" ] || fail "the machine's own git name was lost"
[ "$(git config --global --includes --get pull.ff)" = false ] || fail "the machine's own pull.ff did not override the shared one"
[ "$(git config --global --includes --get fetch.prune)" = true ] || fail "the shared git settings are not read"
ok "an existing ~/.gitconfig keeps its settings, which override the shared ones"
./dotfiles/makelink.sh -u >/dev/null
cmp -s .bashrc bashrc.before || fail "after install and undo the system .bashrc differs from before"
cmp -s .gitconfig gitconfig.before || fail "after install and undo ~/.gitconfig differs from before"
ok "a system .bashrc and ~/.gitconfig are byte-for-byte as before after install and undo"
gone=$(state)
./dotfiles/makelink.sh -u >/dev/null
[ "$(state)" = "$gone" ] || fail "a second undo changed something"
ok "a second undo changes nothing"

echo "F. bi (brew install, then rewrite the Brewfile)"
if command -v brew >/dev/null 2>&1; then
    # Homebrew changes its options between versions (7 made --describe an
    # error), and bi is the one place here that depends on them. So run bi's
    # real `brew bundle dump` against the real Homebrew, behind a stand-in
    # brew that turns `install` into nothing and passes everything else on.
    new_home
    rm -f dotfiles/Brewfile
    REAL_BREW=$(command -v brew)
    export REAL_BREW
    mkdir bin
    cat > bin/brew <<'STAND_IN'
#!/bin/sh
[ "$1" = install ] && exit 0
exec "$REAL_BREW" "$@"
STAND_IN
    chmod +x bin/brew
    out=$(
        PATH=$HOME/bin:$PATH
        DOTFILES=$HOME/dotfiles
        export HOMEBREW_NO_AUTO_UPDATE=1      # a check should not update Homebrew
        . "$DOTFILES/provisioning/brew-install.sh"
        bi a-package-that-is-not-installed 2>&1
    ) || fail "bi failed: $out"
    [ -s dotfiles/Brewfile ] || fail "bi ran but wrote no Brewfile"
    ok "bi writes \$DOTFILES/Brewfile"
else
    echo "  Homebrew is not installed here: skipped"
fi

echo "G. The iTerm2 profiles"
# The file itself, on every system: iTerm2 shows an error window for a profile
# it cannot read, and this repo is public, so check both things here instead
# of finding out on the Mac or on GitHub.
python3 - "$src/config_files/iterm2-profile.json" <<'CHECK' || fail "config_files/iterm2-profile.json is not a sound, public-safe profile"
import json, sys
profiles = json.load(open(sys.argv[1]))["Profiles"]
assert profiles, "no profile in the file"
for key in ("Name", "Guid"):
    values = [p.get(key) for p in profiles]
    assert all(values) and len(set(values)) == len(values), "every profile needs its own %s" % key
# A profile that names a parent must find it in this file, or iTerm2 falls
# back to the Mac's default profile and says so in an error window.
names = [p["Name"] for p in profiles]
for p in profiles:
    assert p.get("Dynamic Profile Parent Name", names[0]) in names, "unknown parent in %s" % p["Name"]
# Keys that hold folder paths, commands, typed text or host names.
private = ("Working Directory", "Command", "Initial Text", "Badge Text", "Triggers",
           "Bound Hosts", "Log Directory", "Background Image Location",
           "Semantic History", "Smart Selection Rules", "SSH Config",
           "AWDS Window Directory", "AWDS Tab Directory", "AWDS Pane Directory")
# The one command that is meant to be here: start in tmux, in the session
# every window shares. Anything else in that key must be looked at by a person.
tmux_command = "/bin/zsh -lc 'tmux new-session -A -s main || exec $SHELL -l'"
for p in profiles:
    found = [k for k in private if k in p and not (k == "Command" and p[k] == tmux_command)]
    assert not found, "%s: keys that may hold private text: %s" % (p["Name"], found)
    text = json.dumps(p)
    assert "/Users/" not in text and "/home/" not in text, "%s: a home folder path" % p["Name"]
CHECK
ok "the file is valid JSON; each profile has a name and holds no private keys or paths"

new_home
profile_copy="Library/Application Support/iTerm2/DynamicProfiles/dotfiles.json"
./dotfiles/makelink.sh >/dev/null
[ ! -e Library ] || fail "makelink.sh made ~/Library although iTerm2 was never started here"
ok "without iTerm2's folder nothing is created"
./dotfiles/makelink.sh -u >/dev/null
# What iTerm2 leaves behind once it has been started. On Linux the folder is
# only a stand-in, to show that the step looks at the system and not just at
# the folder.
mkdir -p "Library/Application Support/iTerm2/DynamicProfiles"
echo '{"Profiles": []}' > "Library/Application Support/iTerm2/DynamicProfiles/someone-elses.json"
iterm_state() { (cd "$HOME" && find Library .dotfiles-backup 2>/dev/null | sort; cat "$profile_copy" 2>/dev/null || true) | cksum; }
before=$(iterm_state)
./dotfiles/makelink.sh -n >/dev/null
[ "$(iterm_state)" = "$before" ] || fail "the dry run changed something in iTerm2's folder"
./dotfiles/makelink.sh >/dev/null
if [ "$(uname -s)" = Darwin ]; then
    [ ! -L "$profile_copy" ] || fail "the iTerm2 profile is a link; it has to be a copy"
    cmp -s dotfiles/config_files/iterm2-profile.json "$profile_copy" || fail "the iTerm2 profile was not copied"
    [ ! -e .dotfiles-backup ] || fail "a backup was made although nothing was replaced"
    ok "the dry run changes nothing; the real run copies the profile into DynamicProfiles"
    after=$(iterm_state)
    ./dotfiles/makelink.sh >/dev/null
    [ "$(iterm_state)" = "$after" ] || fail "a second run changed something in iTerm2's folder"
    ok "a second run changes nothing"
    # After a pull that changed the profile, the copy in iTerm2's folder is the old one.
    echo '{"Profiles": [], "old": true}' > "$profile_copy"
    ./dotfiles/makelink.sh >/dev/null
    cmp -s dotfiles/config_files/iterm2-profile.json "$profile_copy" || fail "an out-of-date copy was not replaced"
    grep -q '"old"' .dotfiles-backup/*/dotfiles.json || fail "the replaced copy was not backed up"
    ok "an out-of-date copy is backed up and replaced"
    installed=$(iterm_state)
    ./dotfiles/makelink.sh -n -u >/dev/null
    [ "$(iterm_state)" = "$installed" ] || fail "the dry run of the undo changed something in iTerm2's folder"
    ./dotfiles/makelink.sh -u >/dev/null
    [ ! -e "$profile_copy" ] || fail "undo left the iTerm2 profile in place"
    [ -e "Library/Application Support/iTerm2/DynamicProfiles/someone-elses.json" ] || fail "undo removed a profile that is not ours"
    ok "undo removes our profile and leaves another one in the folder alone"
    ./dotfiles/makelink.sh >/dev/null
    echo '{"Profiles": [], "edited": true}' > "$profile_copy"
    ./dotfiles/makelink.sh -u >/dev/null
    grep -q '"edited"' "$profile_copy" || fail "undo removed a copy that differs from the repo's file"
    ok "undo leaves a copy that was changed since the install"
else
    [ "$(iterm_state)" = "$before" ] || fail "makelink.sh touched an iTerm2 folder on a system that is not macOS"
    ok "not macOS: the step is skipped, the folder is untouched"
fi

echo "H. tmux.conf"
# tmux reports a mistake in its config inside the first window, where nobody
# reading a log would see it. So start a server on a socket of its own with no
# config, then have it read ours: read that way, a mistake is an error here.
tmux_new_enough() {
    command -v tmux >/dev/null 2>&1 || return 1
    # "tmux 3.4", "tmux 3.8a", "tmux next-3.5": keep the digits and the dot.
    tmux -V | sed 's/[^0-9.]//g' | awk -F. '{ exit !($1 > 3 || ($1 == 3 && $2 >= 2)) }'
}
if tmux_new_enough; then
    new_home
    tmux_socket=$HOME/tmux.sock
    t() { tmux -S "$tmux_socket" "$@"; }
    t -f /dev/null new-session -d -s check -x 80 -y 24
    out=$(t source-file "$HOME/dotfiles/config_files/tmux.conf" 2>&1) || fail "tmux refuses tmux.conf: $out"
    [ -z "$out" ] || fail "tmux complains about tmux.conf: $out"
    ok "$(tmux -V) reads tmux.conf without complaint"
    [ "$(t show-options -gv prefix)" = C-a ] || fail "the prefix is not Ctrl-A"
    [ "$(t show-options -gv mouse)" = on ] || fail "the mouse is not on"
    [ "$(t show-options -gv base-index)" = 1 ] || fail "windows do not count from 1"
    [ "$(t show-options -gv history-limit)" = 100000 ] || fail "the history limit is not 100000"
    [ "$(t show-options -gwv mode-keys)" = vi ] || fail "copy mode is not in vi keys"
    t list-keys -T copy-mode-vi | grep -q ' y .*copy-pipe-and-cancel' || fail "y does not copy in copy mode"
    ok "prefix Ctrl-A, mouse, numbering from 1, long history and vi copy keys are set"
    # A split made with prefix | starts in the folder of the pane it came from.
    # No keyboard is attached to this server, so: check what the key is bound
    # to, then run that same command and look where the new pane is.
    bound=$(t list-keys -T prefix | grep ' | ' || true)
    case $bound in
        *'split-window -h -c "#{pane_current_path}"'*) ;;
        *) fail "prefix | does not split into the current folder: $bound" ;;
    esac
    mkdir "$HOME/somewhere"
    t new-window -t check -c "$HOME/somewhere" 'sleep 30'
    sleep 1
    t split-window -h -c '#{pane_current_path}' -t check 'sleep 30'
    sleep 1
    [ "$(t list-panes -t check -F '#{pane_current_path}' | sort -u)" = "$HOME/somewhere" ] || fail "a split did not start in the folder of its pane"
    ok "a split starts in the folder of the pane it was made from"
    t kill-server
    # The wheel needs a tmux with a terminal attached: shell_session.py plays
    # the terminal, on the same socket so that a failure is cleaned up here.
    python3 "$src/tests/shell_session.py" tmux "$tmux_socket"
    tmux_socket=""
else
    echo "  tmux 3.2 or newer is not installed here: skipped"
fi

echo "I. vimrc"
if command -v vim >/dev/null 2>&1; then
    new_home
    # -es: no screen, commands only. cquit ends vim with a failure; v:errmsg
    # holds the last error, so a line of the vimrc that this vim rejects
    # shows up here. A vim built without the mouse or without the clipboard
    # (Debian's vim-tiny; most vims on servers) is excused from having it on.
    vim -N -u "$HOME/dotfiles/config_files/vimrc" -es \
        -c 'if v:errmsg != "" || !&ttimeout || &ttimeoutlen != 50 || &t_SI !~ "6 q" || (has("mouse") && &mouse !=# "a") || (has("clipboard") && &clipboard !~ "unnamed") | cquit | endif' \
        -c 'qa!' </dev/null || fail "vim rejects a line of vimrc, or lacks the short Esc wait, the cursor shapes, the mouse or the clipboard"
    ok "vim reads vimrc; Esc waits 50 ms, the cursor shows the mode, the mouse and the clipboard are on"
else
    echo "  vim is not installed here: skipped"
fi

echo "All checks passed."
