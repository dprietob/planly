#!/usr/bin/env python3
"""Every language listed in po/LINGUAS must have a .po file, and every
.po file must pass msgfmt --check (syntax and format-string checks).
This covers present and future translations alike."""

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: check_translations.py <source_dir>", file=sys.stderr)
        return 2
    source_dir = Path(sys.argv[1]).resolve()
    po_dir = source_dir / "po"

    msgfmt = shutil.which("msgfmt")
    if msgfmt is None:
        print("FAIL: msgfmt not found (gettext is required)", file=sys.stderr)
        return 1

    failures = []

    linguas_path = po_dir / "LINGUAS"
    languages = [
        line.strip()
        for line in linguas_path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.startswith("#")
    ]
    for language in languages:
        if not (po_dir / f"{language}.po").exists():
            failures.append(f"po/{language}.po is listed in LINGUAS but missing")

    for po_path in sorted(po_dir.glob("*.po")):
        with tempfile.NamedTemporaryFile(suffix=".mo", delete=False) as tmp:
            tmp_path = tmp.name
        result = subprocess.run(
            [msgfmt, "--check", "--statistics", "-o", tmp_path, str(po_path)],
            capture_output=True, text=True,
        )
        Path(tmp_path).unlink(missing_ok=True)
        if result.returncode != 0:
            failures.append(
                f"{po_path.name} failed msgfmt --check:\n"
                + result.stdout + result.stderr
            )

    if failures:
        for failure in failures:
            print("FAIL: " + failure, file=sys.stderr)
        return 1
    print(f"translations OK ({len(languages)} language(s) in LINGUAS)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
