#!/bin/bash
set -u
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT" || exit 1
[ $# -ge 1 ] || { echo "usage: $0 <pkg> [pkg ...]" >&2; exit 2; }
: "${OBS_USER:?OBS_USER unset}"
: "${OBS_PASS:?OBS_PASS unset}"
API=https://api.opensuse.org/source/home:ackerman
fail=0
PLAN="${OBS_SYNC_PLAN:-0}"
for pkg in "$@"; do
  echo "=== SYNC $pkg ==="
  [ -d "packages/$pkg" ] || { echo "  no such dir"; fail=1; continue; }
  remote=$(curl -s -u "$OBS_USER:$OBS_PASS" "$API/$pkg" | grep -oE '<entry name="[^"]+"' | sed 's/.*name="//;s/"$//' | grep -v '^_')
  referenced=$(python3 tools/recipe-artifacts.py "packages/$pkg" | tr "\n" " ")
  export REFERENCED_ARTIFACTS="$referenced"
  uploaded=""
  for f in "packages/$pkg"/*; do
    [ -f "$f" ] || continue
    bn=$(basename "$f")
    [ "$bn" = "update.sh" ] && continue
    case "$bn" in
      *.tar.gz|*.tar.xz|*.tar.bz2|*.tar.zst|*.tgz|*.AppImage|*.appimage|*.deb|*.rpm|*.zip)
        case " $referenced " in
          *" $bn "*) ;;
          *) echo "  SKIP unreferenced $bn"; continue ;;
        esac
      ;;
    esac
    uploaded="$uploaded $bn"
    if [ "$PLAN" = 1 ]; then echo "  PLAN PUT $bn"; continue; fi
    code=$(curl -s -o /dev/null -w '%{http_code}' -u "$OBS_USER:$OBS_PASS" -T "$f" "$API/$pkg/$bn")
    echo "  PUT $bn -> HTTP $code"
    [ "$code" = "200" ] || fail=1
  done
  if [ "$PLAN" = 1 ]; then
    echo "  PLAN receipt $(echo $uploaded | wc -w) files"
    continue
  fi
  if [ -n "${uploaded// /}" ]; then
    receipt=$(python3 tools/obs-receipt.py --only "$uploaded" "packages/$pkg")
    rc=$?
    echo "$receipt" | sed 's/^/  /'
    [ "$rc" = 0 ] || fail=1
  fi
  # debtransform orig tarball: gitignored, must exist on OBS for the DEB targets
  for dsc in "packages/$pkg"/*.dsc; do
    [ -f "$dsc" ] || continue
    tar=$(grep -E '^Debtransform-Tar:[[:space:]]*' "$dsc" | awk '{print $2}')
    [ -n "$tar" ] || continue
    if [ -f "packages/$pkg/$tar" ]; then
      case " $remote " in *" $tar "*) ;; *)
        code=$(curl -s -o /dev/null -w '%{http_code}' -u "$OBS_USER:$OBS_PASS" -T "packages/$pkg/$tar" "$API/$pkg/$tar")
        echo "  PUT orig $tar -> HTTP $code"
        [ "$code" = "200" ] || fail=1
      ;; esac
    fi
  done
  # superseded source artifacts: unreferenced remote name whose stem a kept artifact owns
  export REMOTE_ARTIFACTS="$remote"
  verdicts=$(python3 - "packages/$pkg" <<'PY'
import os, re, sys
pkg = sys.argv[1]
ART = ('.tar.gz', '.tar.xz', '.tar.bz2', '.tar.zst', '.tgz', '.appimage', '.deb', '.rpm', '.zip')
keep = set(os.environ.get('REFERENCED_ARTIFACTS', '').split())
def stem(n):
    for e in ART:
        if n.lower().endswith(e):
            n = n[:-len(e)]
            break
    n = re.sub(r'[0-9a-f]{7,40}', '', n, flags=re.I)
    n = re.sub(r'\d+(?:[._+~-][0-9A-Za-z]+)*', '', n)
    return re.sub(r'[-_.+]+', '-', n).strip('-').lower()
for f in os.environ.get('REMOTE_ARTIFACTS', '').split():
    if f in keep or os.path.isfile(pkg + '/' + f):
        continue
    twin = next((k for k in sorted(keep) if stem(k) == stem(f)), None)
    print(('DELETE ' + f + ' superseded-by-' + twin) if twin else ('KEEP ' + f))
PY
)
  while read -r action name reason; do
    case "$action" in
      DELETE)
        code=$(curl -s -o /dev/null -w '%{http_code}' -u "$OBS_USER:$OBS_PASS" -X DELETE "$API/$pkg/$name")
        echo "  DELETE superseded $name ($reason) -> HTTP $code"
        [ "$code" = "200" ] || fail=1
      ;;
      KEEP) echo "  keep remote artifact $name" ;;
    esac
  done <<< "$verdicts"
  for f in $remote; do
    [ -f "packages/$pkg/$f" ] && continue
    case "$f" in
      *.spec|*.changes|*.dsc|debian.*|_service|*.rpmlintrc|*.desktop|*.patch|*.py) ;;
      *) continue ;;
    esac
    code=$(curl -s -o /dev/null -w '%{http_code}' -u "$OBS_USER:$OBS_PASS" -X DELETE "$API/$pkg/$f")
    echo "  DELETE stale $f -> HTTP $code"
    [ "$code" = "200" ] || fail=1
  done
  if [ -f "packages/$pkg/_service" ]; then
    code=$(curl -s -o /dev/null -w '%{http_code}' -u "$OBS_USER:$OBS_PASS" -X POST "$API/$pkg?cmd=runservice")
    echo "  runservice -> HTTP $code"
    [ "$code" = "200" ] || fail=1
  fi
  code=$(curl -s -o /dev/null -w '%{http_code}' -u "$OBS_USER:$OBS_PASS" -X POST "$API/$pkg?cmd=rebuild")
  echo "  rebuild -> HTTP $code"
  [ "$code" = "200" ] || fail=1
done
exit $fail
