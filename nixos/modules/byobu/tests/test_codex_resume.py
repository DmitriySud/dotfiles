from pathlib import Path
import tempfile
import unittest

from codex_resume import resume_command


THREAD = "01234567-89ab-7abc-89ab-0123456789ab"


class CodexResumeTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name)

    def add_thread(self, thread):
        directory = self.home / "sessions/2026/12/18"
        directory.mkdir(parents=True, exist_ok=True)
        (directory / f"rollout-2026-12-18T10-00-00-{thread}.jsonl").touch()

    def test_full_id(self):
        self.assertEqual(resume_command(f"codex | {THREAD}", self.home), f"codex resume {THREAD}")

    def test_two_panes_in_one_project(self):
        for thread in (THREAD, "9" + THREAD[1:]):
            self.add_thread(thread)
        for thread in (THREAD, "9" + THREAD[1:]):
            title = f"⠹ project | codex | {thread[:29]}..."
            self.assertEqual(resume_command(title, self.home), f"codex resume {thread}")

    def test_missing_or_ambiguous_id_opens_picker(self):
        title = f"project | codex | {THREAD[:29]}..."
        self.assertEqual(resume_command(title, self.home), "codex resume")
        self.add_thread(THREAD)
        self.add_thread(THREAD[:-1] + "0")
        self.assertEqual(resume_command(title, self.home), "codex resume")

    def test_unrecognized_titles_are_never_used_as_commands(self):
        for title in ("", "project | codex", f"codex | {THREAD} && echo extra", f"other | {THREAD}"):
            self.assertEqual(resume_command(title, self.home), "codex resume")


if __name__ == "__main__":
    unittest.main()
