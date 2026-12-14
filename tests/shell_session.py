#!/usr/bin/env python3
"""Type into a real interactive shell and check what comes back.

Usage: shell_session.py bash|zsh

The settings in this repo only show themselves in an interactive shell on a
terminal: the prompt, the vi keys, the (ins)/(cmd) marker. So this starts the
shell on a pseudo-terminal, the way a terminal window does, sends keystrokes
and reads the screen. It expects $HOME to be a folder that tests/run.sh has
prepared (makelink.sh already run, ~/.shellrc.local setting LOCAL_MARK=yes).

Every wait is "until this text appears, or fail after a timeout", never a
fixed sleep, so a slow CI machine makes the test slower, not flaky.
"""
import os
import pty
import re
import select
import subprocess
import sys
import time

# Color codes, cursor movement and carriage returns: noise for our purposes.
NOISE = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b[=>]|\r")
# Text that should never appear while a shell starts up.
STARTUP_ERRORS = re.compile(
    r"command not found|No such file or directory|syntax error|parse error|"
    r"bad option|unknown|not a valid|unmatched",
    re.IGNORECASE,
)
PROMPT = r"\(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\):\([^)\n]*\)\n(\((ins|cmd)\) )?[$#] "


class Shell:
    def __init__(self, argv):
        env = {
            "HOME": os.environ["HOME"],
            "PATH": os.environ["PATH"],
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
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.chdir(env["HOME"])
            os.execvpe(argv[0], argv, env)
        self.screen = ""  # cleaned output since the last expect()

    def _read(self, timeout):
        if not select.select([self.fd], [], [], timeout)[0]:
            return False
        try:
            data = os.read(self.fd, 65536)
        except OSError:
            return False
        self.screen += NOISE.sub("", data.decode(errors="replace"))
        return bool(data)

    def expect(self, pattern, what, timeout=15):
        """Wait for pattern; return everything seen up to and including it."""
        deadline = time.time() + timeout
        while True:
            if re.search(pattern, self.screen, re.MULTILINE):
                while self._read(0.2):  # let the rest of the redraw arrive
                    pass
                seen, self.screen = self.screen, ""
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
        return self.expect(rf"^{marker}$", f"output of: {command}")


def check(condition, what):
    if not condition:
        sys.exit(f"FAIL: {what}")
    print(f"  ok: {what}")


def main():
    name = sys.argv[1]
    home = os.environ["HOME"]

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
    if marker:
        check("(ins) " in start, "prompt shows (ins)")

    # Vi keys: Esc must stay in command mode for more than one command.
    sh.send("echo one two")
    sh.send("\x1b", pause=0.3)
    if marker:
        sh.expect(r"\(cmd\)", "Esc switches the marker to (cmd)")
        print("  ok: Esc switches the marker to (cmd)")
    for key in "bbiX":
        sh.send(key)
    sh.send("\r")
    sh.expect(r"^Xone two$", "Esc b b i X turns 'echo one two' into 'echo Xone two'")
    print("  ok: Esc b b i X edits the line (two commands after one Esc)")

    # Arrow keys still work while typing, despite the short Esc timeout.
    sh.send("echo ab\x1b[DZ\r")
    sh.expect(r"^aZb$", "Left arrow in insert mode")
    print("  ok: arrow keys work in insert mode")

    out = sh.run('alias grep ls; echo "E=$EDITOR L=$LOCAL_MARK D=$DOTFILES"', "END1")
    check("grep -E" in out, "grep is aliased to grep -E")
    check(re.search(r"ls='?ls (--color=auto|-GC)", out), "ls is aliased with color for this system's ls")
    check(f"E=vim L=yes D={home}/dotfiles" in out, "EDITOR, ~/.shellrc.local and DOTFILES are set")

    out = sh.run("ls -d / >/dev/null && echo LS-WORKS", "END2")
    check("LS-WORKS" in out, "the ls alias runs")

    sh.send("exit\r")
    print(f"  {name}: all checks passed")


if __name__ == "__main__":
    main()
