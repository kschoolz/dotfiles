#!/usr/bin/env python3
"""Type into a real interactive shell and check what comes back.

Usage: shell_session.py bash|zsh|editrc
       shell_session.py tmux SOCKET

The settings in this repo only show themselves in an interactive shell on a
terminal: the prompt, the vi keys, the (ins)/(cmd) marker. So this starts the
shell on a pseudo-terminal, the way a terminal window does, sends keystrokes
and reads the screen. It expects $HOME to be a folder that tests/run.sh has
prepared (makelink.sh already run, ~/.shellrc.local setting LOCAL_MARK=yes).

Every wait is "until this text appears, or fail after a timeout", never a
fixed sleep, so a slow CI machine makes the test slower, not flaky.
"""
import fcntl
import os
import pty
import re
import select
import shutil
import struct
import subprocess
import sys
import termios
import time

# Color codes, cursor movement and carriage returns: noise for our purposes.
NOISE = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b[=>]|\r")
# Text that should never appear while a shell starts up.
STARTUP_ERRORS = re.compile(
    r"command not found|No such file or directory|syntax error|parse error|"
    r"bad option|unknown|not a valid|unmatched",
    re.IGNORECASE,
)
PATH_FRONT = "front-of-path"
# (host):(date time):(dir), then optionally :(git branch) and [exit code].
PROMPT = r"\(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\):\([^)\n]*\)(:\([^)\n]*\))?( \[\d+\])?\n(\((ins|cmd)\) )?[$#] "
# The last line of a prompt, to anchor what the first line ends with.
LAST = r"\n(\((ins|cmd)\) )?[$#] "


class Shell:
    def __init__(self, argv, extra_env=None):
        env = {
            "HOME": os.environ["HOME"],
            # A made-up folder in front, to see what the repo puts ahead of
            # the PATH it is given (the folder need not exist).
            "PATH": f'{os.environ["HOME"]}/{PATH_FRONT}:{os.environ["PATH"]}',
            "TERM": "xterm-256color",
            "LANG": "C.UTF-8",
            # macOS prints an advert for zsh when its old bash starts.
            "BASH_SILENCE_DEPRECATION_WARNING": "1",
            # Debian and Ubuntu's system-wide zshrc sets up completion, and on
            # GitHub's Ubuntu machines that stops with a question ("insecure
            # directories ... continue [y]?") because of how their folders are
            # owned. This is the switch that system file offers to skip it;
            # completion is not what these checks are about.
            "skip_global_compinit": "1",
        }
        env.update(extra_env or {})
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.chdir(env["HOME"])
            os.execvpe(argv[0], argv, env)
        self.screen = ""  # cleaned output since the last expect()
        self.raw = ""     # the same stretch with its color codes left in
        self.last_raw = ""

    def _read(self, timeout):
        if not select.select([self.fd], [], [], timeout)[0]:
            return False
        try:
            data = os.read(self.fd, 65536)
        except OSError:
            return False
        text = data.decode(errors="replace")
        self.raw += text
        self.screen += NOISE.sub("", text)
        return bool(data)

    def expect(self, pattern, what, timeout=15):
        """Wait for pattern; return everything seen up to and including it."""
        deadline = time.time() + timeout
        while True:
            if re.search(pattern, self.screen, re.MULTILINE):
                while self._read(0.2):  # let the rest of the redraw arrive
                    pass
                seen, self.screen = self.screen, ""
                self.last_raw, self.raw = self.raw, ""
                return seen
            if time.time() > deadline:
                sys.exit(f"FAIL: {what}\n  waited for: {pattern}\n  screen: {self.screen[-600:]!r}")
            self._read(0.05)

    def send(self, keys, pause=0.15):
        os.write(self.fd, keys.encode())
        time.sleep(pause)

    def run(self, command, marker):
        """Run a command and return its output. The marker is typed with a pair
        of quotes inside it so that only its output, not the echo of the typed
        line, matches."""
        self.send(f'{command}; echo {marker[0]}""{marker[1:]}\r')
        # Up to the next prompt, so that the following step starts from a
        # known place and never mistakes this prompt for its own.
        return self.expect(rf"^{marker}\n[\s\S]*?{PROMPT}", f"output of: {command}")

    def wait_exit(self, timeout=10):
        deadline = time.time() + timeout
        while time.time() < deadline:
            self._read(0.05)
            if os.waitpid(self.pid, os.WNOHANG)[0]:
                return
        sys.exit("FAIL: the shell did not exit")


def check(condition, what):
    if not condition:
        sys.exit(f"FAIL: {what}")
    print(f"  ok: {what}")


def main():
    name = sys.argv[1]
    home = os.environ["HOME"]
    if name == "editrc":
        return editrc()
    if name == "tmux":
        return tmux(sys.argv[2])

    # The (ins)/(cmd) marker in bash is drawn by readline 7 or newer, which
    # arrived with bash 4.4. macOS still ships bash 3.2, where the two inputrc
    # lines are silently ignored: vi keys work, the marker is absent.
    marker = True
    if name == "bash":
        version = subprocess.run(
            ["bash", "-c", "echo ${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}"],
            capture_output=True, text=True).stdout.strip()
        marker = tuple(int(x) for x in version.split(".")) >= (4, 4)
        print(f"  bash {version}: marker {'expected' if marker else 'not supported, skipped'}")

    sh = Shell([name, "-i"])
    start = sh.expect(PROMPT, "the prompt appears: (host):(date time):(dir), then $")
    check(not STARTUP_ERRORS.search(start), f"no error while {name} starts")
    check(not re.search(r"\[\d+\]\n", start), "the first prompt shows no exit code")
    if marker:
        check("(ins) " in start, "prompt shows (ins)")
        check("\x1b[6 q" in sh.last_raw, "the cursor is a thin bar while typing")

    # Vi keys: Esc must stay in command mode for more than one command.
    sh.send("echo one two")
    sh.send("\x1b", pause=0.3)
    if marker:
        sh.expect(r"\(cmd\)", "Esc switches the marker to (cmd)")
        print("  ok: Esc switches the marker to (cmd)")
        check("\x1b[2 q" in sh.last_raw, "the cursor is a block after Esc")
    for key in "bbiX":
        sh.send(key)
    sh.send("\r")
    sh.expect(r"^Xone two$", "Esc b b i X turns 'echo one two' into 'echo Xone two'")
    print("  ok: Esc b b i X edits the line (two commands after one Esc)")

    # Arrow keys still work while typing, despite the short Esc timeout.
    sh.send("echo ab\x1b[DZ\r")
    sh.expect(r"^aZb$", "Left arrow in insert mode")
    print("  ok: arrow keys work in insert mode")

    # Vi insert mode has no Ctrl-A of its own, in readline or in zsh; the
    # inputrc and shell/zsh.sh add it.
    sh.send("two\x01echo one \r")
    sh.expect(r"^one two$", "Ctrl-A goes to the start of the line in insert mode")
    print("  ok: Ctrl-A goes to the start of the line in insert mode")

    # Up with something typed finds the last line that began the same way,
    # not simply the last line (which here is `true`).
    sh.run("echo alpha-1", "ENDA")
    sh.run("true", "ENDB")
    sh.send("echo al\x1b[A\r")
    sh.expect(r"^alpha-1$", "Up searches the history by what is already typed")
    print("  ok: Up searches the history by what is already typed")
    sh.run("true", "ENDB2")

    # Tab completes whatever the case. (In zsh this also shows that the
    # completion system is on: its matcher does nothing without it.)
    sh.run(f"mkdir CaseDir-{name}", "ENDC")
    sh.send(f"cd casedir-{name[0]}\t", pause=0.6)
    sh.send("\r")
    out = sh.run("pwd", "ENDD")
    check(re.search(rf"/CaseDir-{name}$", out, re.MULTILINE), "Tab completes a name typed in the wrong case")
    sh.run("cd ~", "ENDD2")
    if name == "zsh":
        out = sh.run('print "comp=$+_comps[git]"', "ENDE")
        check("comp=1" in out, "zsh's completion system is on (it knows git)")

    # zsh's vi insert mode stops Backspace at the point where insert mode was
    # entered; shell/zsh.sh puts that right. (readline never had the limit.)
    if name == "zsh":
        sh.send("echo abX")
        sh.send("\x1b", pause=0.3)
        sh.send("a")
        sh.send("\x7fc\r")
        sh.expect(r"^abc$", "Backspace deletes text typed before the last Esc")
        print("  ok: Backspace deletes text typed before the last Esc")

    out = sh.run('alias grep ls ll; echo "E=$EDITOR L=$LOCAL_MARK D=$DOTFILES"', "END1")
    check("grep -E" in out, "grep is aliased to grep -E")
    check(re.search(r"ls='?ls (--color=auto|-G)'?$", out, re.MULTILINE), "ls is aliased with color for this system's ls")
    check("ll='ls -la'" in out, "ll is aliased to ls -la")
    check(f"E=vim L=yes D={home}/dotfiles" in out, "EDITOR, ~/.shellrc.local and DOTFILES are set")

    out = sh.run("ls -d / >/dev/null && echo LS-WORKS", "END2")
    check("LS-WORKS" in out, "the ls alias runs")

    # The alias must really color, with the color this repo chose, not merely
    # carry a color flag. The ls of macOS accepts GNU's --color=auto but then
    # ignores LS_COLORS, and stays plain unless the terminal sets COLORTERM
    # (this test terminal, like Terminal.app, does not). GNU ls writes bold
    # cyan as 01;36, BSD ls writes LSCOLORS' "G" as bold, then 36.
    sh.run("ls -d /usr", "END3")
    check(re.search(r"\x1b\[(01;36m|1m\x1b\[36m)/usr", sh.last_raw), "ls shows a directory in bold cyan on a terminal")
    # The same colors on every system: a program is bold green with either
    # ls. A file made here, because /bin/sh and its like are links on Linux.
    sh.run("touch a-program && chmod +x a-program && ls -d a-program", "END3b")
    check(re.search(r"\x1b\[(01;32m|1m\x1b\[32m)a-program", sh.last_raw), "ls shows a program in bold green on a terminal")

    # fzf is told to use the terminal's colors, once, however deep the shell.
    out = sh.run(f'{name} -ic \'echo "F=$FZF_DEFAULT_OPTS"\' 2>/dev/null', "END3d")
    check(len(re.findall(r"--color=16", out.split("F=")[-1])) == 1, "fzf uses the terminal's colors, set once even in a shell inside a shell")

    # Ctrl-S must reach the programs, not freeze the terminal.
    out = sh.run("stty -a", "END3c")
    check(re.search(r"(^|\s)-ixon\b", out), "Ctrl-S is not the terminal's stop key (stty -ixon)")

    out = sh.run("ls -d /usr /bin | wc -l", "END4")
    check(re.search(r"^\s*2\s*$", out, re.MULTILINE), "ls into a pipe gives one name per line")

    # On an Apple-silicon Mac /usr/local/bin is not Homebrew, and putting it
    # first hid Homebrew's programs behind other installers' leftovers.
    out = sh.run('echo "P=$PATH"', "END5")
    ahead = re.search(r"^P=(.*)$", out, re.MULTILINE).group(1).split(f"{home}/{PATH_FRONT}")[0]
    extra = [d for d in ahead.split(":") if d and not d.endswith("/gnubin")]
    check(not extra, "nothing but GNU coreutils is put ahead of the given PATH" + (": " + " ".join(extra) if extra else ""))

    # Prompt extras. The exit code of a failed command, and nothing after a
    # command that worked.
    sh.send("false\r")
    sh.expect(r" \[1\]" + LAST, "a failed command puts [1] on the next prompt")
    print("  ok: a failed command puts [1] on the next prompt")
    sh.send("true\r")
    sh.expect(r"\)" + LAST, "a command that worked clears it")
    print("  ok: a command that worked clears it")

    # The git branch, a * once a tracked file has changed, nothing outside.
    if shutil.which("git"):
        # One folder per shell: bash and zsh are tested in the same home.
        sh.send(f"mkdir repo-{name} && cd repo-{name} && git init -q -b trunk\r")
        sh.expect(rf"\(~/repo-{name}\):\(trunk\)" + LAST, "inside a git repo the prompt shows :(branch)")
        print("  ok: inside a git repo the prompt shows :(branch)")
        sh.send("echo x > f && git add f\r")
        sh.expect(r":\(trunk\*\)" + LAST, "an uncommitted change adds *")
        print("  ok: an uncommitted change adds *")
        sh.send("cd ~\r")
        sh.expect(r":\(~\)" + LAST, "outside a repo the branch is gone")
        print("  ok: outside a repo the branch is gone")

    # fzf, where installed: Ctrl-R is its history search in insert mode, and
    # Alt-C (Esc then c, which vi mode needs for itself) is not bound.
    # fzf can be installed without the setup our files load: it must either
    # print it itself (newer fzf) or ship it as Debian's package does. Some
    # container images strip that file along with all documentation.
    fzf_setup = shutil.which("fzf") and (
        subprocess.run(["fzf", f"--{name}"], capture_output=True).returncode == 0
        or os.path.exists(f"/usr/share/doc/fzf/examples/key-bindings.{name}"))
    if fzf_setup:
        if name == "bash":
            out = sh.run("bind -m vi-insert -X 2>/dev/null; bind -m vi-insert -s", "END6")
            # bash 4 and newer run fzf's function straight from the key. bash
            # 3.2 (macOS) cannot, so fzf binds Ctrl-R in insert mode to a short
            # detour through the emacs keys, and puts the real work there.
            direct = re.search(r'\\C-r".*fzf', out)
            detour = '"\\C-r": "\\C-z\\C-r\\C-z"' in out and re.search(
                r'\\C-r".*fzf', sh.run("bind -m emacs-standard -s", "END6b"))
            check(direct or detour, "Ctrl-R is fzf's history search")
            check('"\\ec"' not in out, "fzf's Alt-C is not bound")
        else:
            out = sh.run("bindkey -M viins '^R'; bindkey -M viins '^[c'", "END6")
            check(re.search(r'"\^R" fzf', out), "Ctrl-R is fzf's history search")
            check(re.search(r'"\^\[c" undefined-key', out), "fzf's Alt-C is not bound")
    else:
        print("  fzf, or its shell setup, is not installed here: skipped")

    # zoxide, where installed: z jumps to a folder visited before.
    if shutil.which("zoxide"):
        sh.run("cd /usr", "END7")
        sh.run("cd /", "END8")
        out = sh.run("z usr; pwd", "END9")
        check(re.search(r"^/usr$", out, re.MULTILINE), "z jumps to a folder visited before")
        sh.run("cd ~", "END10")
    else:
        print("  zoxide is not installed here: skipped")

    # History. A line that starts with a space must stay out of it.
    sh.send(" echo hidden-from-history\r")
    sh.expect(r"^hidden-from-history$", "a command typed after a space runs")
    sh.send("exit\r")
    sh.wait_exit()
    histfile = f"{home}/.bash_history_long" if name == "bash" else f"{home}/.zsh_history"
    with open(histfile, errors="replace") as f:
        history = f.read()
    check("echo Xone two" in history, "commands are saved to the history file")
    check("hidden-from-history" not in history, "a command typed after a space is not saved")
    dated = r"^#\d{10}$" if name == "bash" else r"^: \d{10}:\d+;"
    check(re.search(dated, history, re.MULTILINE), "the history file records when each command ran")

    if name == "bash":
        # tests/run.sh left 30 old lines in ~/.bash_history and a system
        # bashrc that, like Ubuntu's, sets HISTFILESIZE=2000.
        check("echo old 30" in history, "the first run starts from the existing ~/.bash_history")
        with open(histfile, "a") as f:
            f.writelines(f"echo filler {n}\n" for n in range(5000))
        again = Shell(["bash", "-i"])
        again.expect(PROMPT, "a second bash starts")
        again.send("exit\r")
        again.wait_exit()
        with open(histfile, errors="replace") as f:
            lines = sum(1 for _ in f)
        check(lines >= 5000, f"a long history survives the system bashrc's 2000-line limit ({lines} lines)")

    # A login shell (every terminal window on a Mac, an ssh session on Linux)
    # takes a different path through the system's files before it reaches ours.
    login = Shell([name, "-l"])
    start = login.expect(PROMPT, f"a login {name} reaches the prompt")
    check(not STARTUP_ERRORS.search(start), f"no error while a login {name} starts")
    check("Welcome back" in start, "a login shell prints the greeting")
    login.send("exit\r")
    login.wait_exit()

    # Inside tmux every new pane is a login shell too; no greeting at each.
    # $TMUX is how a shell knows it is in tmux; no tmux needs to run for this.
    pane = Shell([name, "-l"], {"TMUX": "/tmp/tmux-test/default,1,0"})
    start = pane.expect(PROMPT, f"a login {name} inside tmux reaches the prompt")
    check("Welcome back" not in start, "inside tmux a login shell does not repeat the greeting")
    pane.send("exit\r")
    pane.wait_exit()

    if shutil.which("tmux") and shutil.which("git"):
        tm_command(name, home)
    else:
        print("  tmux or git is not installed here: tm is not checked")

    print(f"  {name}: all checks passed")


def tm_command(name, home):
    """tm, typed at a real prompt, against a tmux of its own: TMUX_TMPDIR is
    where tmux keeps its socket, so the sessions of whoever runs this are
    neither seen nor touched. $SHELL makes the panes run the shell under
    test, which is what has tm in it."""
    env = {"TMUX_TMPDIR": f"{home}/tm-{name}", "SHELL": shutil.which(name)}
    os.makedirs(env["TMUX_TMPDIR"], exist_ok=True)

    def tmx(*args):
        return subprocess.run(["tmux", *args], capture_output=True, text=True,
                              env={**os.environ, **env}).stdout.strip()

    def wait_for(what, done, timeout=20):
        deadline = time.time() + timeout
        while not done():
            if time.time() > deadline:
                sys.exit(f"FAIL: {what}\n  sessions: {tmx('list-sessions')!r}\n  screen: {sh.screen[-400:]!r}")
            sh._read(0.1)

    def type_in_pane(session, command):
        # Wait for the pane's shell to be at its prompt, then type there.
        wait_for(f"the shell in session {session} reaches its prompt",
                 lambda: re.search(r"[$#] $", tmx("capture-pane", "-p", "-t", f"={session}:").rstrip("\n") + " "))
        tmx("send-keys", "-t", f"={session}:", command, "Enter")

    sh = Shell([name, "-i"], env)
    try:
        fcntl.ioctl(sh.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
        sh.expect(PROMPT, f"{name} starts for the tm checks")
        out = sh.run("tm one two; echo status=$?", "ENDT1")
        check("usage: tm" in out and "status=2" in out, "tm with two names explains itself and starts nothing")

        # No name: the project is the git repository, even from a folder
        # inside it, and a dot in its name is what tmux would make of it.
        # (mkdir -p: bash and zsh are checked in the same home, one after the other.)
        sh.run("git init -q proj/my.site && mkdir -p proj/my.site/sub && cd proj/my.site/sub", "ENDT2")
        sh.send("tm\r")
        wait_for("tm starts the project's session and attaches to it",
                 lambda: tmx("list-sessions", "-F", "#{session_name} #{session_attached}") == "my_site 1")
        # session_path: the folder the session was started with. Asked instead
        # of where the pane's shell is, which tmux reads from the process and
        # which is not yet settled in the first moment of a new session.
        where = tmx("display-message", "-p", "-t", "=my_site:", "#{session_path}")
        check(os.path.realpath(where) == os.path.realpath(f"{home}/proj/my.site"),
              f"a session named after the repository starts at its top folder (it is in {where!r})")
        check(True, "tm with no name enters the session of the git repository around it")

        # Inside tmux: move this terminal to the other session, no tmux in tmux.
        type_in_pane("my_site", "cd / && tm other")
        wait_for("tm NAME inside tmux switches this terminal to that session",
                 lambda: tmx("list-clients", "-F", "#{client_session}") == "other")
        check(tmx("display-message", "-p", "-t", "=other:", "#{session_path}") == "/",
              "a session with a name starts in the current folder")
        # The name exactly: "oth" is its own session, not a short way to "other".
        type_in_pane("other", "tm oth")
        wait_for("tm takes a name exactly, not as the start of another session's name",
                 lambda: tmx("list-clients", "-F", "#{client_session}") == "oth")
        # And back to one that exists: nothing new is started.
        type_in_pane("oth", "tm other")
        wait_for("tm goes back to a session that exists",
                 lambda: tmx("list-clients", "-F", "#{client_session}") == "other")
        check(sorted(tmx("list-sessions", "-F", "#{session_name}").split("\n")) == ["my_site", "oth", "other"],
              "tm starts a session only when there is none by that name")
        check(True, "inside tmux, tm switches sessions instead of starting a tmux in a tmux")

        tmx("detach-client", "-s", "=other")
        sh.expect(PROMPT, "after a detach the shell that ran tm is back at its prompt")
        sh.send("tm other\r")
        wait_for("tm NAME attaches to a running session again",
                 lambda: tmx("list-clients", "-F", "#{client_session}") == "other")
        check(True, "after a detach, tm NAME comes back to the same session")
    finally:
        tmx("kill-server")
    sh.expect(PROMPT, "the shell is back when the tmux server is gone")
    sh.send("exit\r")
    sh.wait_exit()


def tmux(socket):
    """The mouse wheel under tmux, which no option shows: it takes a tmux with
    a terminal attached, and wheel events arriving from that terminal. tmux
    runs on the socket tests/run.sh names (and cleans up after a failure);
    what a pane shows is read with capture-pane, not from the terminal."""
    home = os.environ["HOME"]
    repo = f"{home}/dotfiles/config_files"

    def tm(*args):
        return subprocess.run(["tmux", "-S", socket, *args], capture_output=True, text=True).stdout

    with open(f"{home}/long.txt", "w") as f:
        f.write("".join(f"line {n}\n" for n in range(1, 601)))
    client = Shell(["tmux", "-S", socket, "-f", f"{repo}/tmux.conf", "new-session", "-s", "mouse", "sleep 300"])
    fcntl.ioctl(client.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))

    def settle(seconds=0.3):
        end = time.time() + seconds
        while time.time() < end:
            client._read(0.05)

    def top():
        lines = [line for line in tm("capture-pane", "-p").split("\n") if line.strip()]
        return lines[0].strip() if lines else ""

    def window(command, shows):
        """Open a window running command and wait until its first line shows."""
        tm("new-window", "-t", "mouse", command)
        deadline = time.time() + 15
        while not re.search(shows, top()):
            if time.time() > deadline:
                sys.exit(f"FAIL: {command} did not come up in a tmux window\n  top line: {top()!r}")
            settle(0.1)
        settle()

    def wheel(down, notches=3):
        # What a terminal sends for one notch of the wheel over column 10,
        # row 10 (SGR mouse reporting): button 64 is up, 65 is down.
        for _ in range(notches):
            client.send(f"\x1b[<{65 if down else 64};10;10M", pause=0.05)
        settle()

    deadline = time.time() + 15
    while tm("display-message", "-p", "#{session_name}").strip() != "mouse":
        if time.time() > deadline:
            sys.exit("FAIL: tmux did not start with a terminal attached")
        settle(0.1)

    window(f"less {home}/long.txt", r"^line 1$")
    wheel(down=True)
    check(re.fullmatch(r"line ([2-9]|\d\d)", top()) and tm("display-message", "-p", "#{pane_in_mode}").strip() == "0",
          f"the wheel scrolls less itself, not tmux's history over it (top line now: {top()!r})")

    # Debian's small vim (vim-tiny) is built without the mouse.
    if shutil.which("vim") and "+mouse" in subprocess.run(["vim", "--version"], capture_output=True, text=True).stdout:
        window(f"vim -N -u {repo}/vimrc {home}/long.txt", r"line 1\b")
        wheel(down=True)
        check(tm("display-message", "-p", "#{mouse_any_flag}").strip() == "1" and not re.search(r"line 1\b", top()),
              f"vim takes the wheel itself and scrolls (top line now: {top()!r})")
    else:
        print("  no vim with mouse support here: its part is skipped")

    # Not a full-screen program: the wheel scrolls back through the pane.
    window(f"cat {home}/long.txt; sleep 300", r"^line \d+$")
    wheel(down=False, notches=1)
    check(tm("display-message", "-p", "#{pane_in_mode}").strip() == "1",
          "at a prompt the wheel scrolls back through the pane's history")

    # A tmux inside this one, as over ssh to another machine. It has a socket
    # of its own, and no $TMUX to tell it that it is inside one.
    inner_socket = socket + ".inner"

    def inner(*args):
        return subprocess.run(["tmux", "-S", inner_socket, *args], capture_output=True, text=True).stdout.strip()

    def windows(of):
        return len(of("list-windows").strip().split("\n"))

    def until(done, what):
        # A key typed at the terminal has taken effect when tmux says so, not
        # after a fixed wait: a loaded machine takes its time.
        deadline = time.time() + 10
        while not done():
            if time.time() > deadline:
                sys.exit(f"FAIL: {what}")
            settle(0.1)
        check(True, what)

    try:
        tm("new-window", "-t", "mouse", "env", "-u", "TMUX", "tmux", "-S", inner_socket, "-f", f"{repo}/tmux.conf",
           "new-session", "-s", "inner", f"cat {home}/long.txt; sleep 300")
        nested = tm("display-message", "-p", "#{window_id}").strip()
        deadline = time.time() + 15
        while inner("display-message", "-p", "-t", "inner", "#{session_name}") != "inner":
            if time.time() > deadline:
                sys.exit("FAIL: a tmux did not start inside the tmux")
            settle(0.1)
        settle()
        # A machine without pbcopy, as the other end of an ssh is: its copy
        # can only travel through the terminal, and nothing here may touch
        # the clipboard of whoever runs this.
        inner("set", "-s", "copy-command", "")
        outer_before, inner_before = windows(tm), windows(inner)
        client.send("\x01c")  # Ctrl-A c: a new window
        until(lambda: (windows(tm), windows(inner)) == (outer_before + 1, inner_before),
              "with a tmux inside, Ctrl-A is the outer one's")
        tm("select-window", "-t", nested)
        settle()
        client.send("\x1b[24~")  # F12
        # E: what the status line's left end comes to for this terminal.
        until(lambda: tm("display-message", "-p", "#{client_key_table}").strip() == "off"
              and tm("display-message", "-p", "#{E:status-left}").startswith("#[fg=yellow]asleep (F12 wakes)"),
              "F12 puts the outer tmux to sleep, and its status line says so")
        client.send("\x01c")
        until(lambda: (windows(tm), windows(inner)) == (outer_before + 1, inner_before + 1),
              "asleep, Ctrl-A reaches the tmux inside")
        inner("select-window", "-t", "inner:1")
        settle()
        wheel(down=False, notches=1)
        until(lambda: (tm("display-message", "-p", "#{pane_in_mode}").strip(), inner("display-message", "-p", "-t", "inner:1", "#{pane_in_mode}")) == ("0", "1"),
              "asleep, the mouse wheel reaches the tmux inside too")
        # A copy made in the inner tmux comes out at the terminal (OSC 52),
        # which is how it reaches the clipboard from another machine.
        client.raw = ""
        for step in ("begin-selection", "cursor-up", "copy-pipe-and-cancel"):
            inner("send-keys", "-t", "inner:1", "-X", step)
        until(lambda: "\x1b]52;" in client.raw, "a copy in the tmux inside is passed on to the terminal")
        client.send("\x1b[24~")
        until(lambda: tm("display-message", "-p", "#{client_key_table}").strip() == "root"
              and not tm("display-message", "-p", "#{E:status-left}").startswith("#[fg=yellow]asleep"),
              "F12 again wakes the outer tmux")
        client.send("\x01c")
        until(lambda: windows(tm) == outer_before + 2, "awake, Ctrl-A is the outer one's again")
    finally:
        inner("kill-server")

    tm("kill-server")
    client.wait_exit()


def editrc():
    """Vi keys in programs built on libedit (macOS's own sqlite3 and python3),
    which ~/.editrc switches on. Each types a line without its first letter,
    then Esc, 0 (start of line), i and the letter: in vi mode that repairs the
    line, otherwise the keys land in it and it fails."""
    # sqlite3's prompt was "sqlite> " up to 3.53; the 3.54 of macOS 27 names
    # the version and the database instead ("SQLite-3.54 in-memory-> ") and
    # draws a box around results, hence -list: the answer alone on a line, as
    # older versions print it anyway.
    for argv, prompt, line, first in (
        (["/usr/bin/sqlite3", "-list"], r"(sqlite|SQLite-[\d.]+ [^>\n]*-)> ", "elect 34;", "s"),
        (["/usr/bin/python3", "-q"], r">>> ", "rint(34)", "p"),
    ):
        if not os.path.exists(argv[0]):
            print(f"  {argv[0]} is not here: skipped")
            continue
        sh = Shell(argv)
        sh.expect(prompt, f"{argv[0]} starts")
        sh.send(line)
        sh.send("\x1b", pause=0.4)
        for key in "0i" + first:
            sh.send(key)
        sh.send("\r")
        sh.expect(r"^34$", f"vi keys work in {argv[0]} through ~/.editrc")
        print(f"  ok: vi keys work in {argv[0]} through ~/.editrc")
        os.kill(sh.pid, 15)


if __name__ == "__main__":
    main()
