import contextlib
import io
from pathlib import Path
import tempfile
import unittest
from check_release_notes import validate


class ReleaseNotesTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "web").mkdir()
        self.project = self.root / "project.godot"
        self.notes = self.root / "README.md"
        self.shell = self.root / "web/shell.html"
        self.project.write_text('config/version="0.309.0"\n', encoding="utf-8")
        self.valid_notes = "# Crackshot\n\n## Field Test 309 (v0.309.0)\n\n- New fixture.\n"
        self.valid_shell = '<title>Crackshot · Field Test 309 · v0.309.0</title>\n<div class="kicker">ORIGINAL PROTOTYPE / FIELD TEST 309 / v0.309.0</div>'
        self.notes.write_text(self.valid_notes, encoding="utf-8")
        self.shell.write_text(self.valid_shell, encoding="utf-8")

    def test_valid(self):
        with contextlib.redirect_stdout(io.StringIO()):
            validate(self.root)

    def test_invalid_notes(self):
        for notes in ("# No notes\n", self.valid_notes * 2,
                      self.valid_notes.replace("- New fixture.", ""),
                      self.valid_notes.replace("Field Test 309", "Field Test 308"),
                      self.valid_notes.replace("v0.309.0", "v0.308.0")):
            with self.subTest(notes=notes):
                self.notes.write_text(notes, encoding="utf-8")
                with self.assertRaises(ValueError):
                    validate(self.root)

    def test_invalid_shell(self):
        for shell in ("", self.valid_shell.replace("Field Test 309", "Field Test 308"),
                      self.valid_shell.replace("FIELD TEST 309", "FIELD TEST 308"),
                      self.valid_shell.replace("v0.309.0", "v0.308.0", 1),
                      self.valid_shell.replace("/ v0.309.0", "/ v0.308.0")):
            with self.subTest(shell=shell):
                self.shell.write_text(shell, encoding="utf-8")
                with self.assertRaises(ValueError):
                    validate(self.root)


if __name__ == "__main__":
    unittest.main()
