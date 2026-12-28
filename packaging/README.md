# Packaging Planly

Planly is built with Meson and installs the executable, desktop entry,
AppStream metadata, icons, translated message catalogs and GSettings schema
under the chosen prefix (normally `/usr`).

All packaging paths require the runtime build dependencies: Vala, Meson,
Ninja, gettext, `gtk4 >= 4.21.1`, `libadwaita >= 1.9`, `libepoxy`,
`json-glib` and `zlib`.

## Debian and Ubuntu

`packaging/debian/build-deb.sh` configures a release build, runs the test
suite, installs into a staging tree and creates a `.deb` with `dpkg-deb`:

```shell
packaging/debian/build-deb.sh
sudo apt install ./_build-deb-dist/planly_1.0.0-1_amd64.deb
```

The resulting package installs `/usr/bin/planly`, the desktop entry,
AppStream metadata, icons, the GSettings schema and translations. Build on
the oldest distribution you intend to support, since GTK 4.21 and
libadwaita 1.9 are recent releases.

## Fedora

The spec at `packaging/fedora/planly.spec` follows Fedora's Meson macros
(`%meson`, `%meson_build`, `%meson_test`, `%meson_install`). Install the build
dependencies and build from a clean Git archive:

```shell
sudo dnf builddep packaging/fedora/planly.spec
packaging/fedora/build-rpm.sh
sudo dnf install ./_build-rpm-dist/planly-1.0.0-1.*.rpm
```

`build-rpm.sh` reads the version from `meson.build` and writes binary and
source RPMs to `_build-rpm-dist/`. To build with `fedpkg` or `rpmbuild`
directly, place the generated source archive and spec in the usual rpmbuild
`SOURCES` and `SPECS` directories.

## Flatpak

The Flathub-style manifest lives at the repository root as
`io.github.dprietob.planly.yaml` and uses the GNOME 50 runtime:

```shell
flatpak install flathub org.gnome.Platform//50 org.gnome.Sdk//50
flatpak-builder --user --install --force-clean build-flatpak \
    io.github.dprietob.planly.yaml
flatpak run io.github.dprietob.planly
```

The manifest has only Wayland/fallback X11, IPC and DRI access; projects,
the global asset library and settings stay on the device.

## AppImage and macOS

These targets are documented limitations for the v1 release:

- **AppImage** is not produced yet. GTK 4.21 and libadwaita 1.9 must be
  bundled together with libepoxy, OpenGL/EGL loaders, GSettings schemas,
  GResource data and compiled translations. A future recipe should run
  `linuxdeploy` over a staged `meson install` tree and set
  `GSETTINGS_SCHEMA_DIR` and `XDG_DATA_DIRS` in the AppRun wrapper. Until
  then, use the `.deb`, `.rpm`, Flatpak or a native Meson build.
- **macOS** has no official bundle. The application is developed and tested
  on Linux with GTK 4, libadwaita, libepoxy and an OpenGL 3.3 Core context.
  A source build with Homebrew's GTK/libadwaita stack is best-effort only:
  the `/proc/self/exe` lookup used to find build-tree resources falls back
  to the configured install prefix, and the 3D viewport requires a working
  desktop OpenGL 3.3 driver. Packaging, signing and native menus are out of
  scope for v1.
