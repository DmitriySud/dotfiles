import json
from pathlib import Path
import subprocess
import unittest
from unittest import mock

from restore_arc import restore_mounts


HOME = Path("/home/test")


def snapshot(*paths):
    rows = [f"pane\t1\t1\t1\t:*\t1\ttitle\t:{HOME}/{path}\t1\tcodex\t:codex resume" for path in paths]
    return mock.Mock(read_text=mock.Mock(return_value="\n".join(rows)))


class RestoreArcTest(unittest.TestCase):
    @mock.patch("restore_arc.subprocess.check_output")
    def test_no_mounts_for_worktree_parent_and_unrelated_paths(self, listing):
        restore_mounts(snapshot("arcadia-wt", "repos/dotfiles", "arcadia-wt/../other"), HOME)
        listing.assert_not_called()

    @mock.patch("restore_arc.subprocess.run")
    @mock.patch("restore_arc.subprocess.check_output")
    def test_mount_only_needed_registered_copies_once(self, listing, run):
        listing.return_value = json.dumps([
            {"mount": "/home/test/arcadia", "mount_state": "unmounted"},
            {"mount": "/home/test/arcadia-wt/task", "mount_state": "unmounted"},
            {"mount": "/home/test/arcadia-wt/task2", "mount_state": "unmounted"},
            {"mount": "/home/test/arcadia-wt/live", "mount_state": "mounted"},
        ])
        restore_mounts(snapshot("arcadia/a", "arcadia/b", "arcadia-wt/task/src", "arcadia-wt/live", "arcadia-wt/gone"), HOME)
        self.assertEqual([call.args[0] for call in run.call_args_list], [
            ["arc", "mount", "/home/test/arcadia"],
            ["arc", "mount", "/home/test/arcadia-wt/task"],
        ])

    @mock.patch("restore_arc.subprocess.run", side_effect=subprocess.CalledProcessError(1, "arc"))
    @mock.patch("restore_arc.subprocess.check_output")
    def test_mount_failure_stops_restore(self, listing, run):
        listing.return_value = json.dumps([{"mount": "/home/test/arcadia", "mount_state": "unmounted"}])
        with self.assertRaises(subprocess.CalledProcessError):
            restore_mounts(snapshot("arcadia/src"), HOME)


if __name__ == "__main__":
    unittest.main()
