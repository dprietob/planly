<img src="data/icons/hicolor/256x256/apps/io.github.dprietob.planly.png?raw=true" width="128" alt="Planly icon">

# Planly

Planly is a simple, fast floor plan editor for the GNOME desktop, built with
Vala, GTK 4 and libadwaita. It combines a precise 2D plan editor with a
real-time OpenGL 3.3 3D view and high-quality photo renders, so amateur
renovators can draw a home and estimate its space and renovation cost.

## Features

- **2D drawing**: walls snapped to the grid and 8 cardinal directions,
  movable walls and vertices, editable thickness, length, angle and height,
  doors, windows and columns, plus architectural labels and dimension lines.
- **3D view**: real-time OpenGL 3.3 rendering with a free orbit camera,
  skirting boards, crown moulding, procedural floor/wall finishes, solar
  orientation and a time-of-day sunlight simulation, and supersampled PNG/JPEG
  rendering. Click solids to select them, drag furniture, openings, columns
  and installation points directly in 3D, hold Shift while dragging furniture
  to rotate it, and hold Ctrl while dragging furniture, openings or columns to
  resize them. The shared tool palette and inspector place or fine-tune items
  without leaving the 3D view.
- **Installations**: electrical, network, plumbing and drainage points and
  routes with mounting surfaces, warnings and per-point/route pricing. Routes
  being drawn preview their conduit live in both 2D and 3D.
- **Furniture**: plain 2D shapes extruded into simple 3D solids or imported
  OBJ/MTL models. Furniture that extends beyond a room is highlighted in red
  in both views with the overhang shown in the configured units. Wall-mounted
  items require a wall, and obstacles covering openings or fittings are
  reported.
- **Custom assets**: import 3D models for furniture, sockets, switches,
  faucets, windows and doors, and import custom floor, wall, skirting and
  crown finishes. Imported assets are installed in a global library shared
  by all projects and embedded in `.planly` files when used, so opening a
  project on another device restores them automatically.
- **Cost estimate**: editable prices for furniture, imported models, finishes,
  installation points and routes, totaled live in the inspector.
- **Export**: 2D plan export to JPG or PDF with scale and orientation, plus
  3D photo render export to PNG or JPEG.
- **Desktop integration**: metric or imperial units, light/dark/system
  appearance, keyboard shortcuts, About dialog and GSettings preferences.

## Project files and the asset library

Projects are saved as `.planly` files: ZIP archives containing a versioned
`manifest.json` and one entry per embedded custom asset under `assets/`.
Saves are atomic. The global asset library lives at
`$XDG_DATA_HOME/io.github.dprietob.planly/library/` (usually
`~/.local/share/io.github.dprietob.planly/library/`), and opening a project
installs any missing asset into that library.

Custom finishes are small JSON descriptors:

```json
{
  "format": "planly-finish",
  "format_version": 1,
  "name": "Terracotta tiles",
  "category": "floor",
  "pattern": "tiles",
  "color": "#b5532f",
  "price_per_unit": 18.5
}
```

Models are selected as Wavefront `.obj` files; Planly bundles the referenced
`.mtl` files and stores the geometry as a self-describing `planly-model`
asset. Models can be imported from the main menu (**Library**) or from the
relevant inspector group.

## Developing and building

The easiest way to build and run Planly is with [GNOME Builder]: open the
project and press Run. Natively:

```shell
meson setup _build
ninja -C _build
./_build/planly
```

Run the full test suite (unit tests plus desktop, AppStream, translation and
GSettings validation):

```shell
meson test -C _build --print-errorlogs
```

Dependencies: Vala, Meson, Ninja, gettext, GTK 4 (>= 4.21.1), libadwaita
(>= 1.9), libepoxy, json-glib and zlib.

On Fedora:

```shell
sudo dnf install vala vala-devel gtk4-devel libadwaita-devel libepoxy-devel \
    json-glib-devel zlib-devel meson ninja-build gettext-devel
```

On Debian/Ubuntu:

```shell
sudo apt install valac libvala-dev libgtk-4-dev libadwaita-1-dev libepoxy-dev \
    libjson-glib-dev zlib1g-dev meson ninja-build gettext
```

When adding a translatable string to a new source file, add it to
`po/POTFILES`, update the catalog with `ninja -C _build planly-pot`, and
keep `po/es.po` in sync; the test suite checks both.

## Packaging and platforms

See [packaging/README.md](packaging/README.md) for Debian/Ubuntu `.deb`
building, Fedora RPM building, the Flatpak manifest and the documented
limitations for AppImage and macOS.

Quick links:

- Debian/Ubuntu: `packaging/debian/build-deb.sh`
- Fedora: `packaging/fedora/planly.spec` and `packaging/fedora/build-rpm.sh`
- Flatpak: `io.github.dprietob.planly.yaml`

## Made for GNOME

Planly follows the GNOME Human Interface Guidelines and respects the system
style. Your data stays on your device: there is no account and nothing
leaves your computer. Projects, imported assets and preferences are stored
locally.

## Project structure

```
planly/
├── meson.build
├── meson_options.txt
├── io.github.dprietob.planly.yaml    # Flatpak manifest
├── data/                             # desktop, metainfo, gschema, .ui, icons, models
├── po/                               # translations and POTFILES
├── packaging/                        # Debian/Fedora packaging notes and scripts
├── tests/                            # unit tests and data/i18n validation
└── src/
    ├── Main.vala                     # application entry point and actions
    ├── Window.vala                   # window shell, menus, dialogs and wiring
    └── modules/
        ├── Domain/                   # walls, openings, furniture, finishes, costs
        ├── Editor/                   # controller, camera, inspector, exporters
        ├── Rendering3D/              # OpenGL scene, solar light, photo export
        ├── AssetImport/              # OBJ/MTL parser
        ├── Geometry/                 # vectors, matrices, meshes, boxes
        └── Project/                  # ZIP project format and asset library
```

[GNOME Builder]: https://apps.gnome.org/Builder/
