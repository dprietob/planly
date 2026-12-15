#!/usr/bin/env python3
"""Metainfo coherence checks that appstreamcli alone does not cover:
the component id, the newest <release> version matching the Meson
project version, screenshots carrying an actual image, and the
desktop entry icon/exec matching the application id."""

import sys
import xml.etree.ElementTree as ET
from pathlib import Path

APP_ID = "io.github.dprietob.planly"


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: check_metainfo.py <source_dir> <version>", file=sys.stderr)
        return 2
    source_dir = Path(sys.argv[1]).resolve()
    project_version = sys.argv[2]

    failures = []

    metainfo_path = source_dir / "data" / f"{APP_ID}.metainfo.xml.in"
    root = ET.parse(metainfo_path).getroot()

    component_id = root.findtext("id")
    if component_id != APP_ID:
        failures.append(f"metainfo id is {component_id!r}, expected {APP_ID!r}")

    releases = root.findall("./releases/release")
    if not releases:
        failures.append("metainfo has no <release> entries")
    elif releases[0].get("version") != project_version:
        failures.append(
            f"newest metainfo release is {releases[0].get('version')!r}, "
            f"but the Meson project version is {project_version!r}"
        )

    for screenshot in root.findall("./screenshots/screenshot"):
        image = screenshot.find("image")
        image_url = ""
        if image is not None:
            image_url = (image.text or "").strip() or image.get("url", "").strip()
        if not image_url:
            failures.append("a <screenshot> has no <image> URL")

    desktop_path = source_dir / "data" / f"{APP_ID}.desktop.in"
    desktop = desktop_path.read_text(encoding="utf-8")
    if f"Icon={APP_ID}" not in desktop:
        failures.append(f"desktop entry Icon is not {APP_ID}")
    if "Exec=planly" not in desktop:
        failures.append("desktop entry Exec is not planly")

    if failures:
        for failure in failures:
            print("FAIL: " + failure, file=sys.stderr)
        return 1
    print("metainfo is coherent with the project version and desktop entry")
    return 0


if __name__ == "__main__":
    sys.exit(main())
