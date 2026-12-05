%global debug_package %{nil}
%global __requires_exclude_from ^/opt/koharu/.*$
%global __provides_exclude_from ^/opt/koharu/.*$
Name:           koharu
Version:        0.116.1
# sha256:  9bdce1b209c5f5ac25b82329d533013b36b86b77da435a54c1a0477a1a0de6ed
Release:        0
Summary:        Local-first ML-powered manga translator
License:        MIT OR Apache-2.0
Group:          Productivity/Graphics/Other
URL:            https://github.com/koharu-rs/koharu
Source0:        %{url}/releases/download/0.116.1/koharu_0.116.1_amd64.deb
Source1:        koharu-rpmlintrc
BuildRequires:  binutils
BuildRequires:  fdupes
BuildRequires:  hicolor-icon-theme
BuildRequires:  tar
Requires:       at-spi2-core
Requires:       libX11.so.6()(64bit)
Requires:       libXcomposite.so.1()(64bit)
Requires:       libXdamage.so.1()(64bit)
Requires:       libXext.so.6()(64bit)
Requires:       libXfixes.so.3()(64bit)
Requires:       libXrandr.so.2()(64bit)
Requires:       libasound.so.2()(64bit)
Requires:       libatk-1.0.so.0()(64bit)
Requires:       libatk-bridge-2.0.so.0()(64bit)
Requires:       libatspi.so.0()(64bit)
Requires:       libcairo.so.2()(64bit)
Requires:       libcrypto.so.3()(64bit)
Requires:       libcups.so.2()(64bit)
Requires:       libdbus-1.so.3()(64bit)
Requires:       libexpat.so.1()(64bit)
Requires:       libfontconfig.so.1()(64bit)
Requires:       libgbm.so.1()(64bit)
Requires:       libgcc_s.so.1()(64bit)
Requires:       libgdk_pixbuf-2.0.so.0()(64bit)
Requires:       libgio-2.0.so.0()(64bit)
Requires:       libglib-2.0.so.0()(64bit)
Requires:       libgobject-2.0.so.0()(64bit)
Requires:       libgraphene-1.0.so.0()(64bit)
Requires:       libgstbase-1.0.so.0()(64bit)
Requires:       libgstreamer-1.0.so.0()(64bit)
Requires:       libgtk-4.so.1()(64bit)
Requires:       libnspr4.so()(64bit)
Requires:       libnss3.so()(64bit)
Requires:       libnssutil3.so()(64bit)
Requires:       libpango-1.0.so.0()(64bit)
Requires:       libpipewire-0.3.so.0()(64bit)
Requires:       libpulse.so.0()(64bit)
Requires:       libsmime3.so()(64bit)
Requires:       libssl.so.3()(64bit)
Requires:       libstdc++.so.6()(64bit)
Requires:       libudev.so.1()(64bit)
Requires:       libxcb.so.1()(64bit)
Requires:       libxkbcommon.so.0()(64bit)
Requires:       xdg-utils
Recommends:     xdg-desktop-portal
Recommends:     xdg-desktop-portal-gtk
ExclusiveArch:  x86_64

%description
Koharu is a local-first, ML-powered manga translator (speech-bubble
detection, OCR, inpainting, LLM translation) as a desktop app.
This version natively extracts the upstream DEB payload.

%prep
%setup -q -c -T
ar x %{SOURCE0}
if [ -f data.tar.gz ]; then
  tar xzf data.tar.gz
else
  echo "ERROR: unexpected data.tar compression in upstream DEB" >&2
  exit 1
fi

%build

%install
test -d usr/share/Koharu || { echo "ERROR: upstream payload layout changed (usr/share/Koharu missing)" >&2; exit 1; }
install -d -m 0755 %{buildroot}/opt/koharu
cp -a usr/share/Koharu/. %{buildroot}/opt/koharu/
for lic in LICENSE-MIT LICENSE-APACHE; do
    src=$(find usr -name "$lic" -type f | head -1)
    [ -n "$src" ] || { echo "ERROR: $lic missing from upstream payload" >&2; exit 1; }
    install -m 0644 "$src" %{buildroot}/opt/koharu/
done
install -d -m 0755 %{buildroot}%{_prefix}/lib/Koharu/gstreamer-1.0
cp -a usr/lib/Koharu/gstreamer-1.0/. %{buildroot}%{_prefix}/lib/Koharu/gstreamer-1.0/
install -d -m 0755 %{buildroot}%{_bindir}
ln -s ../../opt/koharu/koharu %{buildroot}%{_bindir}/koharu
install -d -m 0755 %{buildroot}%{_datadir}/applications
install -m 0644 usr/share/applications/Koharu.desktop %{buildroot}%{_datadir}/applications/koharu.desktop
install -d -m 0755 %{buildroot}%{_datadir}/icons/hicolor
cp -a usr/share/icons/hicolor/. %{buildroot}%{_datadir}/icons/hicolor/
install -Dm644 usr/share/mime/packages/koharu.xml %{buildroot}%{_datadir}/mime/packages/koharu.xml
%fdupes %{buildroot}/opt/koharu
find %{buildroot} \( -path '*/resources/app-update.yml' -o -path '*/resources/package-type' \) -delete 2>/dev/null || true

%post
if command -v update-mime-database >/dev/null 2>&1; then update-mime-database %{_datadir}/mime >/dev/null 2>&1 || true; fi
if command -v update-desktop-database >/dev/null 2>&1; then update-desktop-database %{_datadir}/applications >/dev/null 2>&1 || true; fi

%files
%license /opt/koharu/LICENSE-MIT
%license /opt/koharu/LICENSE-APACHE
%{_bindir}/koharu
%{_datadir}/applications/koharu.desktop
%dir %{_datadir}/icons/hicolor
%dir %{_datadir}/icons/hicolor/*
%dir %{_datadir}/icons/hicolor/*/apps
%{_datadir}/icons/hicolor/*/apps/koharu.png
%{_datadir}/mime/packages/koharu.xml
%dir %{_prefix}/lib/Koharu
%dir %{_prefix}/lib/Koharu/gstreamer-1.0
%{_prefix}/lib/Koharu/gstreamer-1.0/libgsttauriasset.so
%attr(4755, root, root) %verify(not mode) /opt/koharu/chrome-sandbox
/opt/koharu/

%changelog
