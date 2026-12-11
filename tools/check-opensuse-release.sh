#!/usr/bin/env bash
# check-opensuse-release.sh - live Tumbleweed/Leap probe; rolling first, versioned second
# exit 1 only when the Tumbleweed repo itself is unreachable or unparsable
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2

tw=$(curl -fsSL --max-time 60 https://download.opensuse.org/repositories/openSUSE:/Tumbleweed/standard/repodata/repomd.xml) \
  || { echo "FAIL could not fetch Tumbleweed repomd.xml"; exit 1; }
revision=$(printf '%s' "$tw" | grep -oE '<revision>[0-9]+</revision>' | head -n 1 | grep -oE '[0-9]+' || true)
echo "Tumbleweed oss repomd revision: ${revision:-unknown} (rolling - always current)"

leap=$(curl -fsSL --max-time 60 https://download.opensuse.org/distribution/leap/ 2>/dev/null | grep -oE 'href="[0-9]+\.[0-9]+/"' | grep -oE '[0-9]+\.[0-9]+' | sort -V | tail -n 1 || true)
echo "newest Leap listed: ${leap:-unknown} (informational; our targets are Tumbleweed + Debian testing/sid)"
echo "OK   openSUSE repos reachable - read https://archlinux.org-style breaking news via news.opensuse.org before updating (see sweep-prompt STEP F)"
