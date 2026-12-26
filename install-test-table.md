# Install-Test Matrix (34 packages, 3 targets, 2026-12-26)

Fresh this run (2026-12-26): the 7 packages changed by auto-update a6059a43 and this run's fixes/bumps - concat-unstable, hyperframes-desktop, lazyvim-git, noctalia-greeter, openclaw, umbriel-git, xdg-desktop-portal-umbriel-git - were installed from exact OBS artifacts in clean Tumbleweed/Testing/Sid containers (`tools/fresh-verify.sh`) and from the live indexes; PikaOS compat passed on exact OBS DEBs (hyperframes-desktop, lazyvim-git, openclaw, umbriel-git, xdg-desktop-portal-umbriel-git) and fleet-rotate rebuilt/installed with rpm -V + ldd + smoke. Unchanged packages carry their last verified install rows.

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
| mixtapes | succeeded | PASS | PASS | EXTERNAL | PASS | external-(distro-dep) |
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
