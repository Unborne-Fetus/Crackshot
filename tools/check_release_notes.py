#!/usr/bin/env python3
"""Fail early when the running game, packaged notes and Web title disagree."""
from pathlib import Path
import re
from package_windows import project_version


def validate(root: Path) -> None:
    version = project_version(root / "project.godot")
    notes = (root / "README.md").read_text(encoding="utf-8")
    sections = re.split(r"(?m)^## ", notes)
    matches = []
    for section in sections[1:]:
        heading, _, body = section.partition("\n")
        if heading.startswith("Field Test ") and heading.endswith(f" (v{version})"):
            matches.append(body.strip())
    if len(matches) != 1 or not matches[0]:
        raise ValueError(f"Expected exactly one nonempty Field Test entry for v{version}")
    shell = (root / "web/shell.html").read_text(encoding="utf-8")
    title = re.search(r"<title>([^<]+)</title>", shell)
    kicker = re.search(r'<div class="kicker">([^<]+)</div>', shell)
    if not title or not title[1].endswith(f"v{version}"):
        raise ValueError(f"Web title must end with v{version}")
    if not kicker or not kicker[1].endswith(f"v{version}"):
        raise ValueError(f"Web kicker must end with v{version}")
    print(f"CRACKSHOT RELEASE NOTES PASS: v{version}")


if __name__ == "__main__":
    validate(Path(__file__).resolve().parent.parent)
