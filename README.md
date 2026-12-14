<img src="data/icons/hicolor/256x256/apps/io.github.dprietob.planly.png?raw=true" width="128" alt="Planly icon">

# Planly

A simple and fast floor plan editor for the GNOME desktop.

Planly lets you draw walls on a canvas at real-world scale (200 px = 1 m)
and see lengths, angles and areas in pixels and meters as you draw.

- Draw walls click by click, open or closed, with straight segments or
  cubic Bézier curves
- Hold **Shift** while drawing to snap to the 8 cardinal directions
  (0°, 45°, 90° …)
- Architectural dimension lines and vertex angles painted on the canvas
- Select shapes to move, resize and rotate them; double-click to edit
  their vertices and Bézier handles
- Zoom with buttons, Ctrl+wheel or Ctrl + / − / 0, with light, dark or
  system appearance

Planly is work in progress: project files (save/open/export) and the
remaining tools (column, bulb, outlet, door, window, faucet, furniture)
are not implemented yet.

## Made for GNOME

Planly is built with GTK 4 and libadwaita to feel right at home on the
GNOME desktop, following the GNOME Human Interface Guidelines and
respecting the system style.

## Your data stays on your device

Planly keeps everything local: there is no online account and nothing
leaves your computer. Application preferences such as the theme and
window state are stored with GSettings, and the drawing palette can be
edited in `~/.config/planly/colors.conf`.

## Developing and Building

The easiest way to build and run Planly is with [GNOME Builder]: open the
project and press Run.

To build the Flatpak from the command line:

```shell
flatpak install flathub org.gnome.Platform//50 org.gnome.Sdk//50
flatpak-builder --user --install --force-clean build-flatpak io.github.dprietob.planly.yaml
flatpak run io.github.dprietob.planly
```

Or build natively with Meson and Ninja:

```shell
meson setup _build
ninja -C _build
./_build/planly
```

Run the test suite (unit tests plus desktop/metainfo, translation and
GSettings validation) with:

```shell
meson test -C _build
```

Dependencies: Vala, GTK 4 (>= 4.21.1), libadwaita (>= 1.9), Meson, Ninja
and gettext. On Fedora:

```shell
sudo dnf install vala vala-devel gtk4-devel libadwaita-devel meson ninja-build gettext-devel
```

On Debian/Ubuntu:

```shell
sudo apt install valac libvala-dev libgtk-4-dev libadwaita-1-dev meson ninja-build gettext
```

### Project structure

```
planly/
├── meson.build
├── meson_options.txt
├── io.github.dprietob.planly.yaml    # Flatpak manifest
├── data/                             # desktop, metainfo, gschema, .ui, icons
├── po/                               # translations (POTFILES)
├── tests/                            # unit tests + data/i18n checks
└── src/
    ├── Main.vala                     # Application entry point
    ├── Window.vala                   # shell: composition root and wiring
    └── modules/Canvas/
        ├── models/                   # Shape, Wall, Vertex, enums
        ├── validators/               # WallStoreValidator
        ├── actions/                  # one action per canvas operation
        ├── controllers/              # CanvasController (owns the shape store)
        ├── services/                 # DrawingMath, ColorTheme
        └── ui/                       # Scene, ToolBar, WallRenderer
```

When adding a translatable string to a new file, add the file to
`po/POTFILES` and refresh the catalog with `ninja -C _build planly-pot`;
the test suite checks both.

[GNOME Builder]: https://apps.gnome.org/Builder/
