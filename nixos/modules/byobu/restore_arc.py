"""Reopen registered Arc working copies before tmux creates their panes."""

import json
import subprocess
import sys
from pathlib import Path


def restore_mounts(snapshot, home):
    roots = set()
    for line in snapshot.read_text().splitlines():
        fields = line.split("\t")
        if len(fields) < 8 or fields[0] != "pane":
            continue
        directory = Path(fields[7].removeprefix(":").replace(r"\ ", " "))
        if ".." in directory.parts or not directory.is_relative_to(home):
            continue
        parts = directory.relative_to(home).parts
        if parts[:1] == ("arcadia",):
            roots.add(home / "arcadia")
        elif len(parts) >= 2 and parts[0] == "arcadia-wt":
            roots.add(home / parts[0] / parts[1])

    if not roots:
        return

    # Never create a checkout from a stale path or change its branch.
    registered = subprocess.check_output(["arc", "mount", "--list", "--json"], timeout=15)
    for entry in json.loads(registered):
        root = Path(entry["mount"])
        if root in roots and entry["mount_state"] == "unmounted":
            if entry.get("problems"):
                raise RuntimeError(f"Arc working copy unavailable at {root}")
            subprocess.run(["arc", "mount", str(root)], check=True, timeout=60)


if __name__ == "__main__":
    restore_mounts(Path(sys.argv[1]), Path.home())
