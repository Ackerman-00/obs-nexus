# Install-Test Matrix (34 packages, 3 targets, 2026-12-31)

Fresh this run (2026-12-31): six updated packages (auto-update bd9f77c9: hyperframes-desktop, openclaw, qoder, umbriel-git; upstream freshness fixes: mangowm 0.19.24 f9f08164, umbriel-git 6b79925 then 89aa49b 04199423/6861a428, xdg-desktop-portal-umbriel-git 623b755 04199423) were installed from exact OBS artifacts in clean Tumbleweed/Testing/Sid containers (`tools/fresh-verify.sh`) with 18/18 PASS and re-tested from the published indexes via `tools/install-sweep.sh` (100 rows; mid-run BEHIND rows for mangowm/portal superseded by post-publish exact-artifact PASS). Desktop entries audited bad=0 for all changed packages that ship one (portal ships no .desktop) and PikaOS compatibility checked: 6/6 changed packages via exact artifacts plus 6/6 native-base slice (cline-desktop first attempt hit transient HARNESS_BASE_INDEX_FAIL and passed on rerun). Unchanged packages carry their last verified install rows.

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

Note: Testing and Sid cells for hyperframes-desktop, openclaw, qoder, umbriel-git 89aa49b, xdg-desktop-portal-umbriel-git 623b755 and mangowm 0.19.24 are PASS from exact-OBS-artifact fresh-verify in clean Tumbleweed/Debian_Testing/Debian_Unstable containers (18/18 PASS, markers=0 stamp_bad=0 ldd_missing=0 smoke_rc=0) and from published-index install-sweep re-tests; mid-run install-sweep BEHIND rows for mangowm/portal/umbriel superseded by post-publish exact-artifact verification; all 34 packages cover 3 targets (scenefx RPM-only).
