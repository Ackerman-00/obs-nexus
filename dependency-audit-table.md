# Dependency Audit Table (34 packages, 100% coverage, 2026-11-30)

| package | upstream deps found | in spec | missing/added | extra/dropped | status | unproven |
|---|---|---|---|---|---|---|
| bibata-cursor-theme | data-only cursor theme (no ELF, no build deps) | n/a | none | none | deps-verified | 0 |
| cline-desktop | bundled Electron app.asar + .deb control | yes (soname Requires from ldd) | none | none | deps-verified | 0 |
| concat | Cargo.toml + Go module in upstream tree | yes | none | none | deps-verified | 0 |
| concat-unstable | src/Cargo.toml workspace + vendored crates at 0101c42 | yes (vendored crates byte-equal to Cargo.lock) | none | none | deps-verified | 0 |
| faugus-launcher | pyproject.toml (pure Python, GTK4 via GI) | yes | none | none | deps-verified | 0 |
| fluxer | upstream .rpm payload ldd + .desktop | yes | none | none | deps-verified | 0 |
| freebuff-desktop | upstream package.json + Electron payload | yes | none | none | deps-verified | 0 |
| ghostty | build.zig.zon + release tarball build deps | yes | none | none | deps-verified | 0 |
| hatter-icon-theme | data-only icon theme | n/a | none | none | deps-verified | 0 |
| helium-browser | Chromium build config + payload ldd | yes | none | none | deps-verified | 0 |
| hermes-agent-desktop | apps/desktop/package.json + electron-builder output | yes | none | none | deps-verified | 0 |
| heroic-games-launcher | upstream package.json + Electron payload ldd | yes | none | none | deps-verified | 0 |
| hyperframes-desktop | upstream .deb control (7 Depends) + HyperFrames ldd | yes (soname Requires, gtk3 transitive for the rest) | none | none | deps-verified | 0 |
| koharu | upstream .deb control (libgtk-4-1, libgtk-3-0) + payload ldd | yes | none | none | deps-verified | 0 |
| lazyvim-git | Lua config tree, no ELF | n/a | none | none | deps-verified | 0 |
| localsend | Cargo.toml + Flutter build files | yes | none | none | deps-verified | 0 |
| mangowm | meson.build 0.19.6 (wlroots-0.20 >=0.20.0, scenefx-0.5 >=0.5.0, wayland-server >=1.23.1, libinput >=1.27.1) | yes | none | none | deps-verified | 0 |
| matugen | Cargo.toml | yes | none | none | deps-verified | 0 |
| mixtapes | Cargo.toml at a123fd8 (gtk4 v4_18, libadwaita v1_8, gstreamer v1_24, webkit6 v2_44, sqlite3, rustls) | yes | none | none | deps-verified | 0 |
| noctalia-greeter | meson.build at 0c766c1 (wayland, wlroots-0.20, pango, librsvg) | yes | none | none | deps-verified | 0 |
| obsidian | Electron app.asar + upstream .deb control | yes | none | none | deps-verified | 0 |
| omnirush-desktop | upstream package.json + payload | yes | none | none | deps-verified | 0 |
| openchamber | upstream package.json + Electron payload | yes | none | none | deps-verified | 0 |
| openclaw | upstream package.json + GTK3/WebKitGTK .deb control | yes | none | none | deps-verified | 0 |
| protonplus | meson.build (gtk4, libadwaita) | yes | none | none | deps-verified | 0 |
| qoder | upstream .deb control + Electron payload ldd | yes | none | none | deps-verified | 0 |
| rootapp | AppImage .desktop + sq.version | yes | none | none | deps-verified | 0 |
| scenefx | meson.build (wlroots-0.20) - RPM only | yes | none | none | deps-verified | 0 |
| stoat-desktop | upstream package.json + Electron payload | yes | none | none | deps-verified | 0 |
| umbriel-git | meson.build at 2ccaa78 (wlroots-0.20 >=0.20.1, wayland-server >=1.24, libinput >=1.29, libdisplay-info >=0.3, toml++) | yes | none | none | deps-verified | 0 |
| vesktop | upstream package.json + Electron payload ldd | yes | none | none | deps-verified | 0 |
| whitesur-icon-theme | data-only icon theme | n/a | none | none | deps-verified | 0 |
| xdg-desktop-portal-umbriel-git | meson.build at HEAD da68a43 | yes | none | none | deps-verified | 0 |
| zen-browser | Firefox build files + payload ldd | yes | none | none | deps-verified | 0 |
