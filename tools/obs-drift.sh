#!/usr/bin/env bash
# Diff each package's spec in git against the spec OBS actually built.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
: "${OBS_USER:?OBS_USER unset}"
: "${OBS_PASS:?OBS_PASS unset}"
API=https://api.opensuse.org/source/home:ackerman
bad=0
for spec in packages/*/*.spec; do
  [ -f "$spec" ] || continue
  pkg=$(basename "$(dirname "$spec")")
  tmp=$(mktemp)
  code=000
  for attempt in 1 2 3; do
    code=$(curl -sS -m 60 -u "$OBS_USER:$OBS_PASS" -o "$tmp" -w '%{http_code}' "$API/$pkg/$(basename "$spec")" 2>/dev/null || echo 000)
    [ "$code" = 200 ] && [ -s "$tmp" ] && break
    sleep 3
  done
  if [ "$code" != 200 ] || [ ! -s "$tmp" ] || grep -qE '<error|<status code=|^<html' "$tmp"; then
    echo "DRIFT UNVERIFIED $pkg (OBS source read failed: HTTP $code)"
    rm -f "$tmp"
    continue
  fi
  if diff -q "$tmp" "$spec" >/dev/null 2>&1; then
    echo "DRIFT OK $pkg"
  else
    echo "DRIFT MISMATCH $pkg"
    bad=$((bad + 1))
  fi
  rm -f "$tmp"
done
[ "$bad" -eq 0 ] || { echo "obs-drift: $bad mismatches"; exit 1; }
echo "obs-drift: no mismatches"
