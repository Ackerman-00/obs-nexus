%global debug_package %{nil}

Name:           whitesur-icon-theme
Version:        2026.09.10
Release:        1
Summary:        WhiteSur macOS-like icon theme
License:        GPL-3.0-or-later
Group:          System/GUI/Other
URL:            https://github.com/vinceliuice/WhiteSur-icon-theme
Source0:        https://github.com/vinceliuice/WhiteSur-icon-theme/archive/refs/tags/2026-09-10.tar.gz
# sha256:  406c9cd59705583f1754b0eaca96cc48bafda042b88ef143f16d8ae1820ecd95
Source1:        whitesur-icon-theme-rpmlintrc
BuildArch:      noarch
BuildRequires:  bash
BuildRequires:  coreutils
BuildRequires:  fdupes
BuildRequires:  findutils
BuildRequires:  sed
ExclusiveArch:  x86_64
Requires:       hicolor-icon-theme
Requires(post):   gtk3-tools
Requires(postun): gtk3-tools

%description
WhiteSur is a macOS-like icon theme for Linux desktops. This package ships the
upstream 2026-09-10 release with every color variant (default, light and dark
for the base theme plus the purple, pink, red, orange, yellow, green, grey
and nord color themes).

%prep
%setup -q -n WhiteSur-icon-theme-2026-09-10

%build
mkdir -p %{_builddir}/icon-cache-shim
printf '#!/bin/sh\nexit 0\n' > %{_builddir}/icon-cache-shim/gtk-update-icon-cache
chmod 755 %{_builddir}/icon-cache-shim/gtk-update-icon-cache

%install
install -d -m 0755 %{buildroot}%{_datadir}/icons
PATH="%{_builddir}/icon-cache-shim:$PATH" bash ./install.sh --dest %{buildroot}%{_datadir}/icons --theme all
find %{buildroot}%{_datadir}/icons -name icon-theme.cache -delete
%fdupes %{buildroot}%{_datadir}/icons
find %{buildroot} \( -path '*/resources/app-update.yml' -o -path '*/resources/package-type' \) -delete 2>/dev/null || true

%files
%license COPYING
%{_datadir}/icons/WhiteSur*

%post
gtk-update-icon-cache -q %{_datadir}/icons/WhiteSur 2>/dev/null || :
for t in %{_datadir}/icons/WhiteSur*; do gtk-update-icon-cache -q "$t" 2>/dev/null || :; done

%postun
gtk-update-icon-cache -q %{_datadir}/icons/WhiteSur 2>/dev/null || :
for t in %{_datadir}/icons/WhiteSur*; do gtk-update-icon-cache -q "$t" 2>/dev/null || :; done

%changelog
