#!/usr/bin/env python3
"""Every GSettings key used from the Vala sources must exist in the
schema, and the schema itself must parse."""

import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

KEY_PATTERNS = [
    re.compile(r"settings\.get_\w+\(\"([^\"]+)\"\)"),
    re.compile(r"settings\.bind\(\"([^\"]+)\""),
    re.compile(r"settings\.create_action\(\"([^\"]+)\"\)"),
    re.compile(r"settings\.changed\[\"([^\"]+)\"\]"),
]


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: check_gschema_keys.py <source_dir>", file=sys.stderr)
        return 2
    source_dir = Path(sys.argv[1]).resolve()

    schema_path = source_dir / "data" / "io.github.dprietob.planly.gschema.xml"
    root = ET.parse(schema_path).getroot()
    schema_keys = {key.get("name") for key in root.iter("key")}

    used_keys = set()
    for path in sorted(source_dir.glob("src/**/*.vala")):
        text = path.read_text(encoding="utf-8")
        for pattern in KEY_PATTERNS:
            used_keys.update(pattern.findall(text))

    missing = sorted(used_keys - schema_keys)
    if missing:
        print(
            "FAIL: GSettings keys used in code but missing from the schema: "
            + ", ".join(missing),
            file=sys.stderr,
        )
        return 1
    print(f"gschema covers all {len(used_keys)} key(s) used in code")
    return 0


if __name__ == "__main__":
    sys.exit(main())
