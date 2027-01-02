# Install-Test Matrix (34 packages, 3 targets, 2027-01-02)

Fresh this run (2027-01-02): OBS auto-update fb828a20 changed hermes-agent-desktop (1.1.2+git20261228012724.d877855 -> 1.1.3+git20270101174509.2973aca), hyperframes-desktop (0.1.0.b2124 -> 0.1.0.b2133), openclaw (2026.12.26 -> 2026.12.27), umbriel-git (89aa49b -> cae3d86) and xdg-desktop-portal-umbriel-git (623b755 -> 5b7b7b2). All five were verified against live upstream pins/checksums and exact OBS artifacts (fresh-verify 15/15 PASS in clean Tumbleweed/Testing/Sid containers, PikaOS 5/5 PASS, desktop-audit bad=0 on the four GUI packages; xdg-desktop-portal-umbriel-git is a portal backend shipping no .desktop entry) and installed from the published indexes in clean containers via `tools/install-sweep.sh` (100 rows: 100 PASS, 0 non-PASS, RC=0) after a fresh 34-package teardown sweep (RC=0, 76 OK / 12 SOURCE-OK) and 34/34 obs-drift OK. Priority seven re-checked live against upstream (all equal spec). Unchanged packages carry the same verified install rows and build state.

| package | OBS build | zypper install test (TW) | deb install test (Testing) | deb install test (Sid) | smoke test | status |
| --- | --- | --- | --- | --- | --- | --- |
| bibata-cursor-theme | succeeded | PASS | PASS | PASS | skipped-(files-only) | installable |
| cline-desktop | succeeded | PASS | PASS | PASS | PASS | installable |
| concat | succeeded | PASS | PASS | PASS | PASS | installable |
| concat-unstable | succeeded | PASS | PASS | PASS | PASS | installable |
| faugus-launcher | succeeded | PASS | PASS | PASS | PASS | installable |
| fluxer | succeeded | PASS | PASS | PASS | PASS | installable |
| freebuff-desktop | succeeded | PASS | PASS | PASS | PASS | installable |
| ghostty | succeeded | PASS | PASS | PASS | PASS | installable |
| hatter-icon-theme | succeeded | PASS | PASS | PASS | skipped-(files-only) | installable |
| helium-browser | succeeded | PASS | PASS | PASS | PASS | installable |
| hermes-agent-desktop | succeeded | PASS | PASS | PASS | PASS | installable |
| heroic-games-launcher | succeeded | PASS | PASS | PASS | PASS | installable |
| hyperframes-desktop | succeeded | PASS | PASS | PASS | PASS | installable |
| koharu | succeeded | PASS | PASS | PASS | PASS | installable |
| lazyvim-git | succeeded | PASS | PASS | PASS | skipped-(files-only) | installable |
| localsend | succeeded | PASS | PASS | PASS | PASS | installable |
| mangowm | succeeded | PASS | PASS | PASS | PASS | installable |
| matugen | succeeded | PASS | PASS | PASS | PASS | installable |
| mixtapes | succeeded | PASS | PASS | PASS | PASS | installable |
| noctalia-greeter | succeeded | PASS | PASS | PASS | PASS | installable |
| obsidian | succeeded | PASS | PASS | PASS | PASS | installable |
| omnirush-desktop | succeeded | PASS | PASS | PASS | PASS | installable |
| openchamber | succeeded | PASS | PASS | PASS | PASS | installable |
| openclaw | succeeded | PASS | PASS | PASS | PASS | installable |
| protonplus | succeeded | PASS | PASS | PASS | PASS | installable |
| qoder | succeeded | PASS | PASS | PASS | PASS | installable |
| rootapp | succeeded | PASS | PASS | PASS | PASS | installable |
| scenefx | succeeded | PASS | n/a | n/a | skipped-(files-only) | rpm-only |
| stoat-desktop | succeeded | PASS | PASS | PASS | PASS | installable |
| umbriel-git | succeeded | PASS | PASS | PASS | PASS | installable |
| vesktop | succeeded | PASS | PASS | PASS | PASS | installable |
| whitesur-icon-theme | succeeded | PASS | PASS | PASS | skipped-(files-only) | installable |
| xdg-desktop-portal-umbriel-git | succeeded | PASS | PASS | PASS | PASS | installable |
| zen-browser | succeeded | PASS | PASS | PASS | PASS | installable |

Note: 2027-01-02 published-index install-sweep covered 100 rows across all 34 packages and 3 targets (100 PASS); scenefx remains RPM-only; changed-package exact-OBS-artifact fresh-verify 15/15 PASS in clean Tumbleweed/Testing/Sid containers (markers=0 stamp_bad=0 ldd_missing=0 smoke_rc=0); PikaOS compatibility 5/5 PASS on the native PikaOS base stack (downgrades=0 dpkg_v=clean ldd_missing=0 held_broken=0).
