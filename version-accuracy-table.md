# Version Accuracy Table (100% of 34 packages, checked 2026-12-26)

| package | packaged version | upstream latest | status | evidence |
|---|---|---|---|---|
| bibata-cursor-theme | 2.0.7 | 2.0.7 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| cline-desktop | 0.0.52 | 0.0.52 | up-to-date | obs-api-check feeds 2026-12-26 (rechecked) + upstream Cline_0.0.52_amd64.deb |
| concat | 0.2.14 | v0.2.14 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| concat-unstable | 0.2.14+git20261226163812.049ccd0 | HEAD 049ccd0 | UPDATED | a6059a43 + d847a814 + 272b3f7e; 842761d0 and 646df25 verified 3/3 then HEAD 049ccd08 at 2026-12-26T16:38:12Z (CI-only .github/workflows nightly/release/build-app, no src/Cargo/build file change; latest tag still v0.2.14, Cargo.toml version 0.2.15); .dsc Debtransform-Tar concat-unstable-0.2.14+git20261226163812.049ccd0.tar.gz sha256 ac7c5f22...; OBS build succeeded all 3 targets (049ccd0 CI-only .github/workflows change); fresh-verify 3/3 PASS (installed_ver=0.2.14+git20261226163812.049ccd0 markers=0 stamp_bad=0 ldd_missing=0 smoke_rc=0) |
| faugus-launcher | 2.7.2 | 2.7.2 | up-to-date | GitHub release 2.7.2 published 2026-12-24T21:28:19Z; meson.build 2.7.2; carried from 2026-12-25 |
| fluxer | 2026.1221.210856 | 2026.1221.210856 | up-to-date | obs-api-check feeds 2026-12-26 (rechecked) (served RPM filename) |
| freebuff-desktop | 0.0.213 | 0.0.213 | up-to-date | release tag freebuff-desktop-v0.0.213; .deb internal Version 0.0.213; sha256 03399ee8... matches spec pin; carried from 2026-12-25 |
| ghostty | 1.4.0 | v1.4.0 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| hatter-icon-theme | 4.4 | V4.4 | up-to-date | release V4.4; sha256 fa4dc873... matches pin; python3/Pillow build deps fixed 49db77d4; carried from 2026-12-25 |
| helium-browser | 0.23.4.1 | 0.23.4.1 | up-to-date | GitHub release API 0.23.4.1 2026-12-23 |
| hermes-agent-desktop | 1.1.1+git20261224193034.4f19896 | v1.1.1 / 4f19896 | up-to-date | tag v1.1.1 dereferences to 4f19896 == pin; carried from 2026-12-25 |
| heroic-games-launcher | 2.22.4 | v2.22.4 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| hyperframes-desktop | 0.1.0.b2021 | 0.1.0+b2021 | UPDATED | a6059a43 + 70c77a35; upstream respun at 2026-12-26T16:27:26Z changing internal Version 0.1.0+b2014 -> 0.1.0+b2021; downloaded sha256 28090eec4722d2ac5af97fb7ec7d5a64a4b59f61570e4eeca62c36102caf30b4 matches spec pin; same 8 Depends; OBS all 3 targets succeeded; fresh-verify 3/3 PASS |
| koharu | 0.128.0 | 0.128.0 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| lazyvim-git | 16.1.0+git20261226071043.ee68b78 | HEAD ee68b78 | UPDATED | auto-update a6059a43; git ls-remote HEAD ee68b782f4fd == pin; OBS all 3 targets succeeded; fresh-verify 3/3 PASS |
| localsend | 1.19.1 | v1.19.1 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| mangowm | 0.19.22 | 0.19.22 | up-to-date | GitHub release 0.19.22; tar meson.build=0.19.22; carried from 2026-12-25 |
| matugen | 4.2.0 | v4.2.0 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| mixtapes | 2026.12.06.0+git20261206142259.9db3835 | HEAD 9db3835 | up-to-date | git ls-remote HEAD == pin 9db3835 |
| noctalia-greeter | 1.7.3+git20261226160643.6121839 | HEAD 6121839 | UPDATED | a4d0b6e8; git ls-remote HEAD 6121839c7b17 at 2026-12-26T16:06:43Z (fix(compositor): defer output reconfiguration during teardown #240, +18/-4 src/compositor/noctalia_compositor.c only, no meson.build change); tarball sha256 3650c09c... matches spec pin; OBS all 3 targets succeeded; fresh-verify 3/3 PASS (TW re-probe HARNESS - external Tumbleweed oss mirror repodata outage, see GAP) |
| obsidian | 1.16.2 | v1.16.2 | up-to-date | GitHub release API v1.16.2 published 2026-12-22T21:52:36Z; digest matches spec pin |
| omnirush-desktop | 4.3.1 | v4.3.1 | up-to-date | libXi dep fix 7bdf0f39; carried from 2026-12-25 |
| openchamber | 2.12.0 | v2.12.0 | up-to-date | GitHub release v2.12.0; .deb internal Version 2.12.0; sha256 f69fdbd9... matches spec pin; carried from 2026-12-25 |
| openclaw | 2026.12.21 | v2026.12.21 | UPDATED | auto-update a6059a43; release v2026.12.21 asset OpenClaw-2026.12.21-amd64.deb size 423551014; downloaded sha256 b2c0b1082d9f398982058b8bbea075032e92ac9bafd4fdc9ba4dbc113182e25e matches spec pin; internal Version 2026.12.21; same 6 Depends; OBS all 3 targets succeeded; fresh-verify 3/3 PASS; issue #53 |
| protonplus | 0.6.10 | v0.6.10 | up-to-date | obs-api-check upstream-versions + fetched meson.build |
| qoder | 0.6.12 | 0.6.12 | up-to-date | libcurl dep fix d9ea1ac1; carried from 2026-12-25 |
| rootapp | 1.0.0 | 1.0.0 | up-to-date | obs-api-check feeds 2026-12-26 (rechecked) + AppImage pin |
| scenefx | 0.5 | 0.5 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| stoat-desktop | 1.7.0 | v1.7.0 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| umbriel-git | 1.1.0+git20261226180938.4a3e792 | HEAD 4a3e792 | UPDATED | ed15d758 + 71da96ba + 9a694488 + 0cb06216 + fe318577 + a891ff86; git ls-remote HEAD 4a3e7925cd2c at 2026-12-26T18:38:31Z (a891ff86 clear displays before handing back to greetd, display-only; earlier view/CI-only bumps 2df5be7 dc9eae2 7cdb12e, no meson.build change); VERSION 1.1.0; .dsc Debtransform-Tar umbriel-4a3e792.tar.gz sha256 20939f23... matches upstream archive and Checksums-Sha256; start-umbriel-desktop symlink packaged; OBS all 3 targets succeeded; fresh-verify 3/3 PASS |
| vesktop | 1.7.3 | v1.7.3 | up-to-date | GitHub release API 1.7.3 2026-12-23 |
| whitesur-icon-theme | 2026.09.10 | 2026-09-10 | up-to-date | obs-api-check upstream-versions + hunt-obs 2026-12-26 (rechecked) |
| xdg-desktop-portal-umbriel-git | 1.1.0+git20261226142230.5cf67d4 | HEAD 5cf67d4 | UPDATED | 71da96ba; git ls-remote HEAD 5cf67d470ed7 at 2026-12-26T14:22:30Z (screenshot region capture #45); .dsc Debtransform-Tar xdg-desktop-portal-umbriel-5cf67d4.tar.gz sha256 610f0569f9050076fedab36e95c06e5ec1087bd1937417507ffc8deba101f378 matches upstream archive and Checksums-Sha256; meson.build adds output_selection_test only; OBS all 3 targets succeeded; fresh-verify 3/3 PASS |
| zen-browser | 1.28b | 1.28b | up-to-date | GitHub release 2026-12-23T22:45:41Z; application.ini Version=1.28b; carried from 2026-12-25 |
