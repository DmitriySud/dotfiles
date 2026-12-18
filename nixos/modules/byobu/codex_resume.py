"""Print the command tmux-resurrect should save for a foreground Codex pane."""

import os
import re
import sys
from pathlib import Path


UUID_START = r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-"
UUID = re.compile(UUID_START + r"[0-9a-f]{12}")
# The thread-id title item may be shortened to 32 columns (29 + "...").
TITLE = re.compile(r"(?:^| \| )codex \| (" + UUID_START + r"(?:[0-9a-f]{12}|[0-9a-f]{5}\.\.\.))$")


def resume_command(title, codex_home):
    match = TITLE.search(title)
    if match:
        thread = match[1]
        if UUID.fullmatch(thread):
            return f"codex resume {thread}"

        prefix = thread.removesuffix("...")
        # Match only filenames. Multiple chats in the same directory are common.
        ids = {
            path.stem[-36:]
            for path in (codex_home / "sessions").glob(f"*/*/*/rollout-*-{prefix}*.jsonl")
            if UUID.fullmatch(path.stem[-36:]) and path.stem[-36:].startswith(prefix)
        }
        if len(ids) == 1:
            return f"codex resume {ids.pop()}"
    return "codex resume"


if __name__ == "__main__":
    print(resume_command(sys.argv[1], Path(os.getenv("CODEX_HOME") or Path.home() / ".codex")))
