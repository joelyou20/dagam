"""Check or format the maintained Hex/RPG-TCG code without rewriting legacy assets."""

import argparse
from pathlib import Path
import subprocess
import sys

from gd_spacing import format_readable
from ci.style_scope import maintained_gdscript

ROOT = Path(__file__).resolve().parents[1]


def run(*arguments):
    subprocess.run([sys.executable, *arguments], cwd=ROOT, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fix", action="store_true")
    arguments = parser.parse_args()
    check = [] if arguments.fix else ["--check"]
    files = maintained_gdscript()
    failures = []
    for path in sorted(files):
        source = path.read_text()
        formatted = format_readable(source)
        if formatted != source:
            if arguments.fix:
                path.write_text(formatted)
            else:
                failures.append(str(path.relative_to(ROOT)))
    if failures:
        parser.exit(1, "Spacing/formatting required:\n" + "\n".join(failures) + "\n")
    run("-m", "gdtoolkit.linter", *map(str, files))
    run("-m", "black", *check, "tools")


if __name__ == "__main__":
    main()
