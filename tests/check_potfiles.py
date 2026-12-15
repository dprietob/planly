#!/usr/bin/env python3
"""Translation completeness checks.

1. Every source file carrying translatable strings (``_()`` in .vala,
   ``translatable="yes"`` in .ui, and the i18n desktop/metainfo inputs)
   must be listed in po/POTFILES, and every POTFILES entry must exist.
   This is what makes future files fail the test suite until they are
   registered for extraction.
2. The generated po/<project>.pot must be up to date: the planly-pot
   ninja target is re-run and the result compared (ignoring the
   creation date header). The original file is restored on failure so
   the working tree stays clean.
"""

import re
import subprocess
import sys
from pathlib import Path


def expected_potfiles(source_dir: Path) -> set:
    expected = set()
    vala_string = re.compile(r"(?<![A-Za-z0-9_])_\s*\(")
    for path in sorted(source_dir.glob("src/**/*.vala")):
        if vala_string.search(path.read_text(encoding="utf-8")):
            expected.add(str(path.relative_to(source_dir)))
    for path in sorted(source_dir.glob("src/**/*.ui")) + sorted(source_dir.glob("data/**/*.ui")):
        if 'translatable="yes"' in path.read_text(encoding="utf-8"):
            expected.add(str(path.relative_to(source_dir)))
    for pattern in ("data/*.desktop.in", "data/*.metainfo.xml.in"):
        for path in sorted(source_dir.glob(pattern)):
            expected.add(str(path.relative_to(source_dir)))
    return expected


def strip_pot_date(text: str) -> str:
    lines = [
        line for line in text.splitlines()
        if not line.startswith('"POT-Creation-Date:')
    ]
    return "\n".join(lines)


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: check_potfiles.py <source_dir> <build_dir>", file=sys.stderr)
        return 2
    source_dir = Path(sys.argv[1]).resolve()
    build_dir = Path(sys.argv[2]).resolve()

    potfiles_path = source_dir / "po" / "POTFILES"
    listed = {
        line.strip()
        for line in potfiles_path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.startswith("#")
    }
    expected = expected_potfiles(source_dir)

    failures = []
    missing = sorted(expected - listed)
    if missing:
        failures.append(
            "files with translatable strings missing from po/POTFILES: "
            + ", ".join(missing)
        )
    stale = sorted(
        entry for entry in listed
        if not (source_dir / entry).exists()
    )
    if stale:
        failures.append("po/POTFILES entries that do not exist: " + ", ".join(stale))

    pot_path = source_dir / "po" / "planly.pot"
    if pot_path.exists():
        original = pot_path.read_text(encoding="utf-8")
        result = subprocess.run(
            ["ninja", "-C", str(build_dir), "planly-pot"],
            capture_output=True, text=True,
        )
        if result.returncode != 0:
            failures.append(
                "ninja planly-pot failed:\n" + result.stdout + result.stderr
            )
        else:
            updated = pot_path.read_text(encoding="utf-8")
            if strip_pot_date(original) != strip_pot_date(updated):
                failures.append(
                    "po/planly.pot is out of date; run: ninja -C _build planly-pot"
                )
                pot_path.write_text(original, encoding="utf-8")

    if failures:
        for failure in failures:
            print("FAIL: " + failure, file=sys.stderr)
        return 1
    print("POTFILES and planly.pot are up to date")
    return 0


if __name__ == "__main__":
    sys.exit(main())
