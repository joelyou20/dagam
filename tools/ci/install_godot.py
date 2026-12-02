"""Install the pinned Godot release for CI's host platform and publish GODOT_BIN."""

import os
from pathlib import Path
import platform
import sys
import tempfile
import urllib.request
import zipfile

VERSION = "4.6.3"


def distribution(system):
    if system == "Windows":
        return "win64.exe", f"Godot_v{VERSION}-stable_win64_console.exe"
    if system == "Darwin":
        return "macos.universal", "Godot.app/Contents/MacOS/Godot"
    if system == "Linux":
        return "linux.x86_64", f"Godot_v{VERSION}-stable_linux.x86_64"
    raise ValueError(f"Unsupported CI platform: {system}")


def main():
    archive_name, executable = distribution(platform.system())
    folder = Path(tempfile.mkdtemp(prefix="dagam-godot-"))
    archive = folder / "godot.zip"
    url = (
        "https://github.com/godotengine/godot/releases/download/"
        f"{VERSION}-stable/Godot_v{VERSION}-stable_{archive_name}.zip"
    )
    urllib.request.urlretrieve(url, archive)
    with zipfile.ZipFile(archive) as bundle:
        bundle.extractall(folder)
    binary = (folder / executable).resolve()
    if not binary.is_file():
        raise FileNotFoundError(binary)
    binary.chmod(binary.stat().st_mode | 0o111)
    print(binary)
    if os.environ.get("GITHUB_ENV"):
        with Path(os.environ["GITHUB_ENV"]).open("a", encoding="utf-8") as environment:
            environment.write(f"GODOT_BIN={binary}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
