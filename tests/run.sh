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
#      A tmux inside it: F12 hands the keys and the mouse to the inner one
#      and takes them back, and the inner one's copy reaches the terminal.
#   I. vim reads vimrc without complaint and has the settings that make it
#      act like the shell and tmux (skipped where vim is missing).
#   J. tm for a session on another machine, with stand-ins for ssh and et
#      that follow a script: what they are asked, that a lost connection is
#      made again and a host never reached is not, when et is used, and the
#      window it gets inside a tmux.
#
# Written for the bash 3.2 that macOS ships: no arrays, no ${var,,}.
############################

set -eu

src=$(cd "$(dirname "$0")/.." && pwd -P)
# The PATH this was started with, for the sections that put stand-ins in
# front of it. Kept here because section F changes PATH inside $( ), after
# which the checker takes every later $PATH for a mistake.
path=$PATH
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

echo "J. tm on another machine"
new_home
stubs=$HOME/stubs
mkdir "$stubs" "$HOME/tmx"
# The stand-in for ssh. It writes down what it was given, one argument to a
# line, and does what the plan says for this call: "ok" gets in and ends well,
# "drop" gets in and loses the connection, "fail" never gets in, "stay" gets
# in and stays, a number gets in and ends with it. Getting in means running
# LocalCommand, as ssh does; 255 is how ssh ends when the connection did.
# One that stays ends with its terminal, as ssh does: when the tmux window
# it is in goes, so must it, and tm with it (checked below).
cat >"$stubs/ssh" <<'STANDIN'
#!/bin/sh
n=$(($(cat "$HOME/ssh.calls" 2>/dev/null || echo 0) + 1))
echo "$n" >"$HOME/ssh.calls"
for a in "$@"; do printf '%s\n' "$a"; done >"$HOME/ssh.args.$n"
got_in() { for a in "$@"; do case $a in LocalCommand=*) sh -c "${a#LocalCommand=}" ;; esac; done; }
step=$(sed -n "${n}p" "$HOME/ssh.plan")
case $step in
    ok) got_in "$@"; exit 0 ;;
    drop) got_in "$@"; exit 255 ;;
    stay) got_in "$@"; echo $$ >"$HOME/ssh.pid"; sleep 60 ;;
    fail | '') echo "ssh: (stand-in) could not connect" >&2; exit 255 ;;
    *) got_in "$@"; exit "$step" ;;
esac
STANDIN
# The stand-in for et: "ok" is a session that ends well, anything else an et
# that cannot reach its server.
cat >"$stubs/et" <<'STANDIN'
#!/bin/sh
for a in "$@"; do printf '%s\n' "$a"; done >"$HOME/et.args"
[ "$(cat "$HOME/et.plan")" = ok ] && exit 0
echo "Could not reach the ET server (stand-in)" >&2
exit 1
STANDIN
# And for tmux on the other machine, to see what the command sent there asks.
mkdir "$HOME/far"
cat >"$HOME/far/tmux" <<'STANDIN'
#!/bin/sh
for a in "$@"; do printf '%s\n' "$a"; done >"$HOME/far.args"
STANDIN
# Its login shell: a real one would read the system's profile, which on a
# Mac puts the real tmux back in front. This one only insists on -lc.
cat >"$HOME/far/shell" <<'STANDIN'
#!/bin/sh
[ "$1" = -lc ] || { echo "the far shell was not asked to be a login shell: $1" >&2; exit 1; }
shift
exec /bin/sh -c "$@"
STANDIN
chmod +x "$stubs/ssh" "$stubs/et" "$HOME/far/tmux" "$HOME/far/shell"
plan() {
    rm -f "$HOME"/ssh.calls "$HOME"/ssh.args.* "$HOME"/et.args
    printf '%s\n' "$@" >"$HOME/ssh.plan"
}
calls() { cat "$HOME/ssh.calls" 2>/dev/null || echo 0; }
# What the last ssh was to run on the other machine is a line for a shell
# there. Give it to one, with the stand-in tmux first on its PATH.
far_end() { PATH="$HOME/far:$path" SHELL="$HOME/far/shell" sh -c "$(tail -n 1 "$HOME/ssh.args.1")"; }
# No $TMUX (this may itself be run inside a tmux), and a socket folder of its
# own, so that nothing is asked of the tmux of whoever runs this.
et_hosts=""
tm() { env -u TMUX -u TM_WINDOW PATH="$stubs:$path" TMUX_TMPDIR="$HOME/tmx" TM_ET_HOSTS="$et_hosts" "$HOME/dotfiles/bin/tm" "$@"; }

plan fail
status=0; out=$(tm box: 2>&1) || status=$?
{ [ "$status" -eq 255 ] && [ "$(calls)" -eq 1 ]; } || fail "a host that was never reached: status $status after $(calls) tries: $out"
case $out in *"connecting again"*) fail "tm speaks of connecting again to a host it never reached" ;; esac
ok "a host that cannot be reached is an error, not something to try for ever"

plan drop fail drop 7
status=0; out=$(tm "box:it's here" 2>&1) || status=$?
{ [ "$status" -eq 7 ] && [ "$(calls)" -eq 4 ]; } || fail "a lost connection: status $status after $(calls) tries: $out"
[ "$(printf '%s\n' "$out" | grep -c 'connection to box is gone')" -eq 2 ] || fail "each loss should be told once: $out"
ok "a connection that is lost is made again, until the session itself ends"
{ grep -qx 'ServerAliveInterval=15' "$HOME/ssh.args.1" && grep -qx 'ControlPath=none' "$HOME/ssh.args.1" && grep -qx 'box' "$HOME/ssh.args.1"; } \
    || fail "ssh is not asked for keepalives, a connection of its own, or the host: $(cat "$HOME/ssh.args.1")"
if grep -q 'LogLevel=QUIET' "$HOME/ssh.args.1" || ! grep -qx 'LogLevel=QUIET' "$HOME/ssh.args.2"; then
    fail "ssh should speak on the first try and be quiet on the later ones"
fi
far_end
[ "$(tr '\n' '|' <"$HOME/far.args")" = "new-session|-A|-s|it's here|" ] || fail "the other machine's tmux is asked: $(tr '\n' '|' <"$HOME/far.args")"
ok "the other machine is asked for exactly that session, a quote and a space in its name included"

plan ok; tm box: >/dev/null 2>&1; far_end
[ "$(sed -n 4p "$HOME/far.args")" = main ] || fail "tm HOST: is not the session main"
plan ok; tm box:my.site >/dev/null 2>&1; far_end
[ "$(sed -n 4p "$HOME/far.args")" = my_site ] || fail "a dot in a session's name on another machine is not made _"
plan ok
status=0; tm :name >/dev/null 2>&1 || status=$?
{ [ "$status" -eq 2 ] && [ "$(calls)" -eq 0 ]; } || fail "tm :name should be refused"
ok "tm HOST: is main there; names are treated as on this machine"

# et for the hosts in TM_ET_HOSTS, ssh for the others.
et_hosts="other box"
plan ok; echo ok >"$HOME/et.plan"
tm box:work >/dev/null 2>&1 || fail "tm through et failed"
{ [ "$(calls)" -eq 0 ] && [ "$(tr '\n' '|' <"$HOME/et.args")" = "--command|tmux new-session -A -s 'work'|box|" ]; } \
    || fail "et was not used, or asked the wrong thing: $(cat "$HOME/et.args" 2>&1)"
plan ok
tm elsewhere: >/dev/null 2>&1
{ [ "$(calls)" -eq 1 ] && [ ! -e "$HOME/et.args" ]; } || fail "a host outside TM_ET_HOSTS should go by ssh"
ok "et for the hosts in TM_ET_HOSTS, ssh for every other"
plan ok; echo down >"$HOME/et.plan"
out=$(tm box: 2>&1) || fail "tm did not fall back to ssh: $out"
[ "$(calls)" -eq 1 ] || fail "after an et that cannot reach its server, ssh should be used"
case $out in *"using ssh"*) ;; *) fail "the fall back to ssh is not said: $out" ;; esac
ok "an et that cannot reach its server is followed by ssh"
et_hosts=""

# Tab: the hosts ssh knows by name, each with its colon; no patterns.
mkdir "$HOME/.ssh"
printf 'Host box *.example.com alpha\n    User me\nhost gamma\nHost *\n    ServerAliveInterval 60\n' >"$HOME/.ssh/config"
[ "$(tm --complete | tr '\n' ' ')" = "box: alpha: gamma: " ] || fail "tm --complete lists: $(tm --complete | tr '\n' ' ')"
ok "Tab offers the hosts of ~/.ssh/config"

# Inside a tmux: a window named NAME@HOST, and the same one when asked again.
if tmux_new_enough; then
    tmux_socket=$HOME/tmux.sock
    PATH="$stubs:$path" tmux -S "$tmux_socket" -f /dev/null new-session -d -s here -x 80 -y 24
    pane=$(t display-message -p -t here '#{pane_id}')
    inside() { env -u TM_WINDOW PATH="$stubs:$path" TMUX="$tmux_socket,0,0" TMUX_PANE="$pane" TM_ET_HOSTS="" "$HOME/dotfiles/bin/tm" "$@"; }
    plan stay stay
    inside box:work
    sleep 1
    inside box:work
    sleep 1
    [ "$(t list-windows -t here -F '#{window_name}' | grep -cx 'work@box')" -eq 1 ] || fail "inside tmux, tm HOST:NAME twice should leave one window work@box: $(t list-windows -t here)"
    [ "$(t display-message -p -t here '#{window_name}')" = work@box ] || fail "the window work@box is not the one shown"
    { [ "$(calls)" -eq 1 ] && grep -qx box "$HOME/ssh.args.1"; } || fail "the window should hold one connection to box"
    ok "inside tmux, a session on another machine gets one window, NAME@HOST"
    # Closing the window ends the connection: nothing goes on behind it.
    standin=$(cat "$HOME/ssh.pid")
    kill -0 "$standin" 2>/dev/null || fail "the stand-in ssh is not running in the window"
    t kill-window -t here:work@box
    gone=""
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        if kill -0 "$standin" 2>/dev/null; then sleep 0.5; else gone=yes; break; fi
    done
    [ -n "$gone" ] || { kill "$standin"; fail "closing the window left the connection running without a terminal"; }
    ok "closing that window ends tm and its connection"
    t kill-server
    tmux_socket=""
else
    echo "  tmux 3.2 or newer is not installed here: the window inside tmux is not checked"
fi

echo "All checks passed."
