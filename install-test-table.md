# Install-Test Matrix (34 packages, 3 targets, 2026-12-31)

Fresh this run (2026-12-31): the four auto-updated packages (hyperframes-desktop, openclaw, qoder, umbriel-git) and mangowm 0.19.24 (upstream freshness fix f9f08164) were installed from exact OBS artifacts in clean Tumbleweed/Testing/Sid containers (`tools/fresh-verify.sh`) with 15/15 PASS and re-tested from the published indexes via `tools/install-sweep.sh`; desktop entries audited 5/5 bad=0 and PikaOS compatibility checked (6/6 native slice plus 5/5 exact-artifact changed packages). Unchanged packages carry their last verified install rows.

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

Note: Testing and Sid cells for hyperframes-desktop, openclaw, qoder and umbriel-git (auto-update bd9f77c9) and mangowm 0.19.24 (fix f9f08164, refreshed after its mid-run bump superseded initial BEHIND rows) are PASS from exact-OBS-artifact fresh-verify in clean Tumbleweed/Debian_Testing/Debian_Unstable containers (15/15 PASS, markers=0 stamp_bad=0 ldd_missing=0 smoke_rc=0) and from the published-index install-sweep re-test; all 34 packages cover 3 targets (scenefx RPM-only).
