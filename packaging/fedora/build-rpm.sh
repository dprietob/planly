#!/bin/sh
# Builds RPMs from a clean archive of the current Git commit:
#
#   packaging/fedora/build-rpm.sh
#
# Fedora build dependencies can be installed with:
#   sudo dnf builddep packaging/fedora/planly.spec
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
VERSION=${VERSION:-$(sed -n "s/^[[:space:]]*version:[[:space:]]*'\([^']*\)'.*/\1/p" "$ROOT/meson.build" | head -n1)}
OUT_DIR=${OUT_DIR:-"$ROOT/_build-rpm-dist"}
TOP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/planly-rpmbuild-XXXXXX")
trap 'rm -rf "$TOP_DIR"' EXIT

if [ -z "$VERSION" ]; then
    echo "Could not read the project version from meson.build" >&2
    exit 1
fi
command -v rpmbuild >/dev/null 2>&1 || { echo "rpmbuild is required" >&2; exit 1; }

mkdir -p "$TOP_DIR/BUILD" "$TOP_DIR/BUILDROOT" "$TOP_DIR/RPMS" \
    "$TOP_DIR/SOURCES" "$TOP_DIR/SPECS" "$TOP_DIR/SRPMS"
git -C "$ROOT" archive --format=tar.gz \
    --prefix="planly-$VERSION/" \
    -o "$TOP_DIR/SOURCES/planly-$VERSION.tar.gz" HEAD
sed "s/^Version:.*/Version:        $VERSION/" \
    "$ROOT/packaging/fedora/planly.spec" > "$TOP_DIR/SPECS/planly.spec"

rpmbuild --define "_topdir $TOP_DIR" -ba "$TOP_DIR/SPECS/planly.spec"
mkdir -p "$OUT_DIR"
find "$TOP_DIR/RPMS" "$TOP_DIR/SRPMS" -type f -name '*.rpm' \
    -exec cp {} "$OUT_DIR/" \;
echo "Built RPMs in $OUT_DIR"
