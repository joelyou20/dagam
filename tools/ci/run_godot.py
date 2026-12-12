"""Run one isolated Godot check and reject runtime errors as well as process failures."""

import argparse
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
ERROR = re.compile(r"SCRIPT ERROR|ERROR:|Battle runtime:")


def run_checked(command, timeout, log, environment=None):
    """Bound the whole process tree; preserve output for failed CI checks."""
    process = subprocess.Popen(
        command,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
        env=environment,
        start_new_session=os.name != "nt",
    )
    timed_out = False
    try:
        output, _ = process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        if os.name == "nt":
            subprocess.run(
                ["taskkill", "/F", "/T", "/PID", str(process.pid)],
                capture_output=True,
                check=False,
            )
        else:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
        output, _ = process.communicate()
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_text(output, encoding="utf-8")
    print(output, end="", flush=True)
    if timed_out:
        print(f"Check exceeded {timeout}s; log: {log}", file=sys.stderr)
        return 124
    if process.returncode or ERROR.search(output):
        print(f"Godot check failed; log: {log}", file=sys.stderr)
        return process.returncode or 1
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--timeout", type=float, default=90)
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--log", type=Path)
    parser.add_argument("arguments", nargs=argparse.REMAINDER)
    options = parser.parse_args()
    if options.timeout <= 0:
        parser.error("--timeout must be positive")
    arguments = options.arguments
    if arguments[:1] == ["--"]:
        arguments = arguments[1:]
    profile = Path(tempfile.mkdtemp(prefix="dagam-test-"))
    environment = dict(os.environ, XDG_DATA_HOME=str(profile))
    if os.name == "nt":
        environment.update(APPDATA=str(profile), LOCALAPPDATA=str(profile))
    command = [options.engine, "--path", str(ROOT), "--audio-driver", "Dummy"]
    if options.render:
        command.extend(["--rendering-method", "gl_compatibility"])
        if sys.platform.startswith("linux") and not environment.get("DISPLAY"):
            if not shutil.which("xvfb-run"):
                parser.error("Rendered Linux checks require DISPLAY or xvfb-run")
            command = ["xvfb-run", "-a", *command]
    else:
        command.append("--headless")
    command.extend(arguments)
    log = options.log or profile / "check.log"
    return run_checked(command, options.timeout, log, environment)


if __name__ == "__main__":
    raise SystemExit(main())
