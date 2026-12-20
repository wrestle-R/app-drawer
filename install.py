"""Install after the matching dots-hyprland clipboard integration. See README.md."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import tempfile

HERE = Path(__file__).resolve().parent


def install(folder, apply=False):
    services = folder.parent.parent.parent / "services"
    for name, methods in (("LauncherSearch", ("resultAt", "launchDesktopEntry")),
                          ("Cliphist", ("beginPicker", "closePicker"))):
        path = services / (name + ".qml")
        source = path.read_text() if path.is_file() else ""
        if (any(f"function {method}(" not in source for method in methods)
                or (name == "LauncherSearch" and "workingDirectory" not in source)):
            raise ValueError("Run the matching dots-hyprland "
                             "dots/.config/hypr/custom/clipboard/customizations.py install first")
    changes = []
    checks = json.loads((HERE / "compatible.json").read_text())
    for name, known in checks.items():
        target = folder / name
        if target.is_symlink():
            raise ValueError(f"Refusing symlink {target}")
        old = target.read_bytes() if target.exists() else None
        new = (HERE / name).read_bytes()
        if old == new:
            continue
        if (old is None and name != "AppDrawer.qml") or (old is not None and hashlib.sha256(old).hexdigest() not in known):
            raise ValueError(f"Review local changes in {target} before installing")
        changes.append((target, old, new))
    if apply and changes:
        with tempfile.TemporaryDirectory(dir=folder) as stage:
            done = []
            try:
                for target, old, new in changes:
                    if (target.read_bytes() if target.exists() else None) != old:
                        raise ValueError(f"Changed during installation: {target}")
                    temp = Path(stage) / target.name
                    temp.write_bytes(new)
                    os.replace(temp, target)
                    done.append((target, old))
            except Exception:
                for target, old in reversed(done):
                    if old is None:
                        target.unlink()
                    else:
                        target.write_bytes(old)
                raise
    return len(changes)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--folder", type=Path, default=Path.home() / ".config/quickshell/ii/modules/ii/overview")
    args = parser.parse_args()
    try:
        print(install(args.folder.resolve(), args.apply), "files changed" if args.apply else "files would change")
    except (ValueError, OSError) as error:
        parser.error(str(error))
