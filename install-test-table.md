# Install-Test Matrix (34 packages, 3 targets, 2027-01-01)

Fresh this run (2027-01-01): OBS auto-update e30eea97 changed hyperframes-desktop (0.1.0.b2102->0.1.0.b2124) and openclaw (2026.12.25->2026.12.26); both verified against live upstream sha256 and exact OBS artifacts (fresh-verify 6/6 PASS in clean Tumbleweed/Testing/Sid containers, PikaOS 2/2 PASS, desktop-audit bad=0) and installed from the published indexes in clean containers via `tools/install-sweep.sh` (100 rows: 100 PASS, 0 non-PASS, RC=0) after a fresh 34-package teardown sweep (RC=0, 75 OK / 12 SOURCE-OK / 1 SKIP-LIVE-UNVERIFIED openclaw v2026.12.27 asset-less partial release) and 34/34 obs-drift OK. Priority seven re-checked live against upstream (all equal spec). Unchanged packages carry the same verified install rows and build state.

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

Note: 2027-01-01 published-index install-sweep covered 100 rows across all 34 packages and 3 targets (100 PASS); scenefx remains RPM-only; priority seven also passed exact-OBS-artifact fresh-verify 21/21 PASS in clean Tumbleweed/Testing/Sid containers (markers=0 stamp_bad=0 ldd_missing=0 smoke_rc=0); no package changed this run.
