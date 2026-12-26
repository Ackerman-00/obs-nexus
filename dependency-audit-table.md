# Dependency Audit Table (34 packages, 100% coverage, 2026-12-26)

| package | upstream deps found | in spec | missing/added | extra/dropped | status | unproven |
|---|---|---|---|---|---|---|
| bibata-cursor-theme | data-only cursor theme (no ELF, no build deps) | n/a | none | none | deps-verified | 0 |
| cline-desktop | upstream .deb control + bundled app.asar ldd | yes | none | none | deps-verified | 0 |
| concat | upstream .rpm payload ldd + .desktop (ldd_missing=0) | yes | none | none | deps-verified | 0 |
| concat-unstable | src/Cargo.toml workspace + src/Cargo.lock at 049ccd0 (identical to 646df25: Cargo.toml version 0.2.15, Cargo.lock package name set unchanged; 049ccd0 touches only .github/workflows; vendored crates + ffmpeg 8.1 + skia sidecar rebuilt) vs packages/concat-unstable/concat-unstable.spec BuildRequires + debian.control Build-Depends; no missing | yes | none | none | deps-verified | 0 |
| faugus-launcher | upstream meson.build + Python imports at 2.7.2 (PIL, gi GTK4/Adw1/Manette0.2, requests, urllib3, vdf, psutil, icoextract/pefile) vs packages/faugus-launcher/faugus-launcher.spec Requires + debian.control; no missing | yes | none | none | deps-verified | 0 |
| fluxer | upstream RPM payload Requires + ELF ldd vs packages/fluxer/fluxer.spec Requires | yes | none | none | deps-verified | 0 |
| freebuff-desktop | upstream Freebuff-0.0.213-linux-amd64.deb control 9 Depends + payload 10 ELF NEEDED vs packages/freebuff-desktop/freebuff-desktop.spec Requires + debian.control; no missing | yes | none | none | deps-verified | 0 |
| ghostty | build.zig.zon + release tarball build deps | yes | none | none | deps-verified | 0 |
| hatter-icon-theme | upstream build.sh + mono.py at V4.4 requires python3 + Pillow (PIL) and static icon build fdupes/rsync; mapped in packages/hatter-icon-theme/hatter-icon-theme.spec BuildRequires (python3, python3-Pillow, fdupes, rsync) + debian.control/.dsc Build-Depends (python3, python3-pil, rsync); 20 Hatter dirs incl Hatter-mono built; no missing | yes | none | none | deps-verified | 0 |
| helium-browser | Chromium build config + payload ldd | yes | none | none | deps-verified | 0 |
| hermes-agent-desktop | upstream apps/desktop/package.json at 4f19896 (84 deps) + Electron ELF NEEDED vs packages/hermes-agent-desktop/hermes-agent-desktop.spec Requires + debian.control; gtk3-tools scriptlet Requires present; no missing | yes | none | none | deps-verified | 0 |
| heroic-games-launcher | upstream package.json + Electron payload ldd | yes | none | none | deps-verified | 0 |
| hyperframes-desktop | upstream HyperFrames-amd64.deb control 8 Depends at Version 0.1.0+b2021 (bubblewrap, libasound2t64 or libasound2, libatk-bridge2.0-0, libgbm1, libgtk-3-0, libnss3, libsecret-1-0, xdg-utils) + payload ELF NEEDED vs packages/hyperframes-desktop/hyperframes-desktop.spec Requires + debian.control; no missing | yes | none | none | deps-verified | 0 |
| koharu | upstream .deb control (libgtk-4-1, libgtk-3-0) + payload ldd vs packages/koharu/koharu.spec Requires | yes | none | none | deps-verified | 0 |
| lazyvim-git | Lua config tree, no ELF | n/a | none | none | deps-verified | 0 |
| localsend | upstream .deb control + Flutter payload ldd | yes | none | none | deps-verified | 0 |
| mangowm | upstream meson.build 0.19.22 (wlroots-0.20 >=0.20.0, scenefx-0.5 >=0.5.0, wayland-server >=1.23.1, libinput >=1.27.1, cjson/drm/pango/pixman/xcb/xkbcommon) vs packages/mangowm/mangowm.spec BuildRequires + mangowm.dsc Build-Depends; no missing | yes | none | none | deps-verified | 0 |
| matugen | Cargo.toml | yes | none | none | deps-verified | 0 |
| mixtapes | Cargo.toml at 9db3835 (gtk4 v4_18, libadwaita v1_8, gstreamer v1_24, webkit6 v2_44, sqlite3, rustls) | yes | none | none | deps-verified | 0 |
| noctalia-greeter | meson.build at 6121839 unchanged (commit touches src/compositor/noctalia_compositor.c only; wlroots-0.20, wayland, pango, librsvg, libinput, xkbcommon, toml++, nlohmann_json, libjxl/webp) | yes | none | none | deps-verified | 0 |
| obsidian | upstream AppImage ELF ldd/Requires + upstream .deb control at v1.16.2 (sha256 f864abc0...) vs packages/obsidian/obsidian.spec Requires | yes | none | none | deps-verified | 0 |
| omnirush-desktop | upstream package.json + payload; cua-driver NEEDED libXi.so.6 | yes | libXi runtime dependency added | none | deps-fixed | 0 |
| openchamber | upstream OpenChamber-2.12.0-linux-amd64.deb control 9 Depends at Version 2.12.0 + payload ELF ldd vs packages/openchamber/openchamber.spec Requires + debian.control | yes | none | none | deps-verified | 0 |
| openclaw | upstream OpenClaw-2026.12.21-amd64.deb control 6 Depends (gstreamer1.0-libav/plugins-good/plugins-bad, libayatana-appindicator3-1, libwebkit2gtk-4.1-0, libgtk-3-0) + payload ELF NEEDED vs packages/openclaw/openclaw.spec Requires + debian.control | yes | none | none | deps-verified | 0 |
| protonplus | meson.build 0.6.10 (sdl3 >=3.2.0) + Vala GTK4/libadwaita/libarchive/libsoup3/sqlite/yaml/json-glib vs spec BuildRequires | yes | none | none | deps-verified | 0 |
| qoder | upstream .deb control (libcurl4t64) + Electron payload ldd; proxy_tunnel.node NEEDED libcurl.so.4 | yes | libcurl runtime dependency added | none | deps-fixed | 0 |
| rootapp | AppImage .desktop + sq.version | yes | none | none | deps-verified | 0 |
| scenefx | meson.build (wlroots-0.20) - RPM only | yes | none | none | deps-verified | 0 |
| stoat-desktop | upstream package.json + Electron payload | yes | none | none | deps-verified | 0 |
| umbriel-git | upstream meson.build + umbrielfx/meson.build at 4a3e792 (view/CI-only bumps 2df5be7 dc9eae2 7cdb12e 4a3e792, no dependency() changes; 35 BuildRequires / 34 Build-Depends mapped: wlroots-0.20 >=0.20.1 <0.21, wayland-server >=1.24, wayland-protocols >=1.47, xkbcommon >=1.10, libinput >=1.29, libeis-1.0 >=1.3, pixman-1 >=0.43, libdrm >=2.4.129, libdisplay-info >=0.3; no dependency() changes across 5783a60 -> 2df5be7 -> dc9eae2 -> 7cdb12e; start-umbriel-desktop symlink packaged) vs packages/umbriel-git/umbriel-git.spec BuildRequires + umbriel-git.dsc Build-Depends; no missing | yes | none | none | deps-verified | 0 |
| vesktop | upstream RPM payload Requires + .deb control Depends + Electron payload ldd vs packages/vesktop/vesktop.spec Requires | yes | none | none | deps-verified | 0 |
| whitesur-icon-theme | data-only icon theme | n/a | none | none | deps-verified | 0 |
| xdg-desktop-portal-umbriel-git | meson.build at 5cf67d4 (sdbus-c++ >=2.0, libpipewire-0.3, wayland, libei-1.0 >=1.3, gtk4 >=4.12, toml++, nlohmann_json; adds output_selection_test using nlohmann_json_dep already mapped) | yes | none | none | deps-verified | 0 |
| zen-browser | upstream zen.linux-x86_64.tar.xz 1.28b (application.ini Version=1.28b BuildID 20261222114315) bundled libs + payload ELF NEEDED vs packages/zen-browser/zen-browser.spec Requires + debian.control | yes | none | none | deps-verified | 0 |
