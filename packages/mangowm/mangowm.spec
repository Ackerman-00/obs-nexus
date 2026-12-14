%global mango_ver      0.19.15
%global wlroots_ver    0.20.2
%global scenefx_ver    0.5
Name:           mangowm
Version:        0.19.15
Release:        1
Summary:        Practical and powerful Wayland compositor (dwm-like, wlroots-based)
License:        GPL-3.0-or-later
Group:          System/GUI/Other
URL:            https://github.com/mangowm/mango
Source0:        mangowm-%{version}.tar.gz
BuildRequires:  fdupes
BuildRequires:  gcc-c++
BuildRequires:  meson >= 1.0.0
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  desktop-file-utils
BuildRequires:  systemd-rpm-macros
BuildRequires:  wayland-protocols-devel
BuildRequires:  pkgconfig(glesv2)
BuildRequires:  pkgconfig(libcjson)
BuildRequires:  pkgconfig(libdrm)
BuildRequires:  pkgconfig(libinput) >= 1.27.1
BuildRequires:  pkgconfig(libpcre2-8)
BuildRequires:  pkgconfig(pangocairo)
BuildRequires:  pkgconfig(pixman-1)
BuildRequires:  pkgconfig(wayland-client)
BuildRequires:  pkgconfig(wayland-server) >= 1.23.1
BuildRequires:  pkgconfig(xcb)
BuildRequires:  pkgconfig(xcb-icccm)
BuildRequires:  pkgconfig(xcb-randr)
BuildRequires:  pkgconfig(xkbcommon)
BuildRequires:  pkgconfig(wlroots-0.20) >= 0.20.0
BuildRequires:  pkgconfig(scenefx-0.5) >= 0.5.0
Provides:       wayland-compositor
Requires:       Mesa-dri
Requires:       Mesa-libEGL1
Requires:       hwdata
Requires:       xwayland
Recommends:     xdg-desktop-portal
Recommends:     xdg-desktop-portal-wlr
ExclusiveArch:  x86_64

%description
Mango is a fast, feature-rich Wayland compositor built on dwl,
wlroots and scenefx - scrollable tiling, animations, blur/shadow
effects, tags, scratchpad and IPC. Links the wlroots and scenefx
packages from this same repository.

%prep
%autosetup -n mango-%{version}

%build
%meson
%meson_build

%install
%meson_install
%fdupes %{buildroot}%{_prefix}


find %{buildroot} \( -path '*/resources/app-update.yml' -o -path '*/resources/package-type' \) -delete 2>/dev/null || true
%check
desktop-file-validate %{buildroot}%{_datadir}/wayland-sessions/mango.desktop || :

%files
%license LICENSE
%doc README.md
%{_bindir}/mango
%{_bindir}/mmsg
%{_bindir}/mangonag
%{_mandir}/man1/mmsg.1%{?ext_man}
%{_mandir}/man1/mangonag.1%{?ext_man}
%dir %{_datadir}/wayland-sessions
%{_datadir}/wayland-sessions/mango.desktop
%dir %{_datadir}/xdg-desktop-portal
%{_datadir}/xdg-desktop-portal/mango-portals.conf
%dir %{_sysconfdir}/mango
%config(noreplace) %{_sysconfdir}/mango/config.conf
%config(noreplace) %{_sysconfdir}/mango/config.toml
%{_userunitdir}/mango-session.target

%changelog
