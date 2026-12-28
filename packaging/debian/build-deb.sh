#!/bin/sh
# Builds a self-contained .deb from the current source tree using Meson's
# install step and dpkg-deb. Run from any directory:
#
#   packaging/debian/build-deb.sh
#
# The target distribution must provide Meson, Ninja, Vala, GTK >= 4.21.1,
# libadwaita >= 1.9, libepoxy, json-glib and zlib development files.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
VERSION=${VERSION:-$(sed -n "s/^[[:space:]]*version:[[:space:]]*'\([^']*\)'.*/\1/p" "$ROOT/meson.build" | head -n1)}
ARCH=${ARCH:-$(dpkg --print-architecture)}
BUILD_DIR=${BUILD_DIR:-"$ROOT/_build-deb"}
OUT_DIR=${OUT_DIR:-"$ROOT/_build-deb-dist"}
STAGE="$BUILD_DIR/deb-stage"
MAINTAINER=${MAINTAINER:-"Daniel Prieto <dprietob@protonmail.com>"}

if [ -z "$VERSION" ]; then
    echo "Could not read the project version from meson.build" >&2
    exit 1
fi

command -v meson >/dev/null 2>&1 || { echo "meson is required" >&2; exit 1; }
command -v ninja >/dev/null 2>&1 || { echo "ninja is required" >&2; exit 1; }
command -v dpkg-deb >/dev/null 2>&1 || { echo "dpkg-deb is required" >&2; exit 1; }

if [ ! -f "$BUILD_DIR/build.ninja" ]; then
    meson setup "$BUILD_DIR" "$ROOT" --prefix=/usr --buildtype=release
else
    meson setup --reconfigure "$BUILD_DIR" "$ROOT" --prefix=/usr --buildtype=release
fi

ninja -C "$BUILD_DIR"
meson test -C "$BUILD_DIR" --print-errorlogs
rm -rf "$STAGE"
DESTDIR="$STAGE" meson install -C "$BUILD_DIR" --no-rebuild

mkdir -p "$STAGE/DEBIAN" "$OUT_DIR"
cat > "$STAGE/DEBIAN/control" <<EOF
Package: planly
Version: $VERSION-1
Section: graphics
Priority: optional
Architecture: $ARCH
Maintainer: $MAINTAINER
Installed-Size: $(du -sk "$STAGE/usr" | cut -f1)
Depends: libgtk-4-1, libadwaita-1-0, libepoxy0, libjson-glib-1.0-0, zlib1g
Recommends: xdg-desktop-portal-gtk
Description: Floor plan editor for the GNOME desktop
 Planly is a simple and fast floor plan editor with 2D drawing and a
 real-time 3D view. It supports walls, doors, windows, columns, furniture,
 installation points and routes, procedural finishes, renovation cost
 estimates, solar lighting simulation and image or PDF export.
EOF

PACKAGE="$OUT_DIR/planly_${VERSION}-1_${ARCH}.deb"
dpkg-deb --build --root-owner-group "$STAGE" "$PACKAGE"
echo "Built $PACKAGE"
