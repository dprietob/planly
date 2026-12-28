Name:           planly
Version:        1.0.0
Release:        1%{?dist}
Summary:        Floor plan editor for the GNOME desktop

License:        GPL-3.0-or-later
URL:            https://github.com/dprietob/planly
Source0:        %{url}/archive/refs/tags/v%{version}.tar.gz

BuildRequires:  meson >= 0.62
BuildRequires:  ninja-build
BuildRequires:  vala
BuildRequires:  gtk4-devel >= 4.21.1
BuildRequires:  libadwaita-devel >= 1.9
BuildRequires:  libepoxy-devel
BuildRequires:  json-glib-devel
BuildRequires:  zlib-devel
BuildRequires:  gettext
BuildRequires:  desktop-file-utils
BuildRequires:  libappstream-glib

Requires:       gtk4
Requires:       libadwaita
Requires:       libepoxy
Requires:       json-glib
Requires:       zlib

%description
Planly is a simple and fast floor plan editor with 2D drawing and a
real-time 3D view. It supports walls, doors, windows, columns, furniture,
installation points and routes, procedural finishes, renovation cost
estimates, solar lighting simulation and image or PDF export.

%prep
%autosetup -n planly-%{version}

%build
%meson

%check
%meson_test

%install
%meson_install

%files
%{_bindir}/planly
%{_datadir}/applications/io.github.dprietob.planly.desktop
%{_datadir}/metainfo/io.github.dprietob.planly.metainfo.xml
%{_datadir}/glib-2.0/schemas/io.github.dprietob.planly.gschema.xml
%{_datadir}/icons/hicolor/*/apps/io.github.dprietob.planly.*
%{_datadir}/locale/*/LC_MESSAGES/planly.mo

%changelog
* Mon Dec 28 2026 Daniel Prieto <dprietob@protonmail.com> - 1.0.0-1
- Initial package.
