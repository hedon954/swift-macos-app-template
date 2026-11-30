"""Install a verified copy, keeping the previous bundle intact until the swap."""
import ctypes
import fcntl
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile


def bundle_id(app):
    with (app / "Contents/Info.plist").open("rb") as plist:
        return plistlib.load(plist)["CFBundleIdentifier"]


def install(source, directory):
    directory.mkdir(parents=True, exist_ok=True)
    target = directory / source.name
    with tempfile.TemporaryDirectory(prefix=".swift-upgrade-", dir=directory) as stage:
        candidate = Path(stage) / source.name
        subprocess.run(["ditto", source, candidate], check=True)
        subprocess.run(["codesign", "--verify", "--strict", "--deep", candidate], check=True)
        lock = os.open(directory, os.O_RDONLY)
        try:
            fcntl.flock(lock, fcntl.LOCK_EX)
            if target.is_symlink():
                sys.exit(f"Refusing to replace symbolic link {target}")
            if target.exists():
                if bundle_id(target) != bundle_id(candidate):
                    sys.exit(f"Another product already occupies {target}")
                subprocess.run(["swift", "scripts/quit-app.swift", target], check=True)
                # Darwin RENAME_SWAP atomically exchanges the two directories.
                libc = ctypes.CDLL(None, use_errno=True)
                if libc.renamex_np(os.fsencode(candidate), os.fsencode(target), 2) != 0:
                    error = ctypes.get_errno()
                    raise OSError(error, os.strerror(error), str(target))
            else:
                candidate.rename(target)
        finally:
            os.close(lock)
    print(f"Installed {target}")


if __name__ == "__main__":
    install(Path(sys.argv[1]), Path(sys.argv[2]).resolve())
