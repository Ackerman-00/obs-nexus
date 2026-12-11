#!/usr/bin/env bash
# PikaOS compatibility: install our published DEBs on the PikaOS rebuilt stack.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
LIST="tools/probes.txt"
REPO="${PIKA_OBS_REPO:-Debian_Unstable}"
for arg in "$@"; do
  case "$arg" in
    --repo=*) REPO="${arg#--repo=}" ;;
    --artifact-dir=*) ARTIFACT_DIR="${arg#--artifact-dir=}" ;;
    -h|--help) echo "usage: $0 [listfile] [--repo=Debian_Unstable|Debian_Testing] [--artifact-dir=DIR]"; exit 0 ;;
    *) LIST="$arg" ;;
  esac
done
case "$REPO" in Debian_Unstable|Debian_Testing) ;; *) echo "unknown OBS repo $REPO" >&2; exit 2 ;; esac
[ -f "$LIST" ] || { echo "usage: $0 [listfile] [--repo=...]" >&2; exit 2; }
# --artifact-dir tests the exact OBS build output instead of the published index
ARTIFACT_DIR="${ARTIFACT_DIR:-}"
export ARTIFACT_DIR
OUTDIR="${PIKA_OUTDIR:-/tmp/opencode/pikaos}"
mkdir -p "$OUTDIR"
OUT="$OUTDIR/rows.txt"
: > "$OUT"

# native image is the real PikaOS stack; debian:sid+repo is the fallback
PIKA_IMAGE="${PIKA_IMAGE:-ghcr.io/pikaos-linux/pikaos-base:nestv3}"
USE_IMAGE=0
if [ "${PIKA_FORCE_SID:-0}" != 1 ] && timeout 120 docker manifest inspect "$PIKA_IMAGE" >/dev/null 2>&1; then
  USE_IMAGE=1
fi
export PIKA_IMAGE USE_IMAGE

probe_image() {
  PIKA_DEB="$1" PIKA_REPO="$2" timeout "${PIKA_TIMEOUT:-1500}" \
    docker run --rm --network host -i ${ARTIFACT_DIR:+-v "$ARTIFACT_DIR:/art:ro"} -e PIKA_DEB -e PIKA_REPO ${PIKA_DEB_FILE:+-e PIKA_DEB_FILE} "$PIKA_IMAGE" bash -s <<'EOS' 2>&1
set -u
export DEBIAN_FRONTEND=noninteractive
# ipv4-first: the runner has no global IPv6 route, AAAA answers hang
printf "precedence ::ffff:0:0/96  100\n" > /etc/gai.conf
grep -q '^ID=pika' /etc/os-release || { echo "HARNESS_PIKA_IMAGE_NOT_PIKA"; exit 2; }
apt-get -o Acquire::http::Timeout=40 update -qq >/tmp/u.log 2>&1 || { echo "HARNESS_BASE_INDEX_FAIL"; tail -2 /tmp/u.log; exit 2; }
apt-get install -y -qq ca-certificates curl gnupg >/dev/null 2>&1 || { echo "HARNESS_BASE_TOOLS_FAIL"; exit 2; }
install -d -m 0755 /etc/apt/keyrings
curl -fsSL "https://download.opensuse.org/repositories/home:ackerman/$PIKA_REPO/Release.key" \
  | gpg --dearmor -o /etc/apt/keyrings/obs-nexus.gpg >/tmp/k.log 2>&1 || { echo "HARNESS_OBS_KEY_FAIL"; tail -2 /tmp/k.log; exit 2; }
echo "deb [signed-by=/etc/apt/keyrings/obs-nexus.gpg] https://download.opensuse.org/repositories/home:ackerman/$PIKA_REPO/ /" > /etc/apt/sources.list.d/obs-nexus.list
apt-get -o Acquire::http::Timeout=60 update -qq >/tmp/u.log 2>&1 || { echo "HARNESS_OBS_INDEX_FAIL"; tail -2 /tmp/u.log; exit 2; }
if [ -n "${PIKA_DEB_FILE:-}" ]; then
  apt-get install -y -qq --no-install-recommends --allow-downgrades "/art/$PIKA_DEB_FILE" >/tmp/i.log 2>&1 || { echo "INSTALL_FAIL"; grep -m3 -E 'E:|Depends|nothing' /tmp/i.log; exit 1; }
else
  want=$(apt-cache madison "$PIKA_DEB" 2>/dev/null | awk '/download.opensuse.org/{print $3; exit}')
  [ -n "$want" ] || { echo "INDEX_MISSING $PIKA_DEB"; exit 3; }
  apt-get install -y -qq --no-install-recommends --allow-downgrades "$PIKA_DEB=$want" >/tmp/i.log 2>&1 || { echo "INSTALL_FAIL"; grep -m3 -E 'E:|Depends|nothing' /tmp/i.log; exit 1; }
fi
down=$(grep -ci downgrad /tmp/i.log || true)
dpkg -V "$PIKA_DEB" >/tmp/v.log 2>&1 || { echo "DPKG_V_FAIL"; head -3 /tmp/v.log; exit 1; }
miss=0
for f in $(dpkg -L "$PIKA_DEB" 2>/dev/null | grep -E '^/opt/|^/usr/bin/|^/usr/lib/' | head -40); do
  [ -f "$f" ] || continue
  case "$f" in *.so|*.so.[0-9]*) continue ;; esac
  [ "$(head -c4 "$f" | od -An -c | tr -d ' \n')" = "177ELF" ] || continue
  m=$(ldd "$f" 2>/dev/null | grep -c 'not found' || true)
  miss=$((miss + m))
done
held=$(dpkg -l | grep -cE '^(hi|hB)' || true)
sandbox=$(find /opt -maxdepth 4 -name chrome-sandbox -printf '%M' 2>/dev/null | head -1)
echo "INSTALL_OK downgrades=$down dpkg_v=clean ldd_missing=$miss held_broken=$held sandbox=${sandbox:-none}"
EOS
}

# ppa.pika-os.com answers a Bunny Shield JS challenge (HTTP 403) to non-browser
# clients; repo.pika-os.com serves the same flat suites and needs ca-certificates.
probe_sid() {
  PIKA_DEB="$1" PIKA_REPO="$2" timeout "${PIKA_TIMEOUT:-1500}" \
    docker run --rm --network host -i ${ARTIFACT_DIR:+-v "$ARTIFACT_DIR:/art:ro"} -e PIKA_DEB -e PIKA_REPO ${PIKA_DEB_FILE:+-e PIKA_DEB_FILE} debian:sid bash -s <<'EOS' 2>&1
set -u
export DEBIAN_FRONTEND=noninteractive
apt-get -o Acquire::http::Timeout=40 update -qq >/dev/null 2>&1 || { echo "HARNESS_BASE_INDEX_FAIL"; exit 2; }
apt-get install -y -qq ca-certificates curl gnupg >/dev/null 2>&1 || { echo "HARNESS_BASE_TOOLS_FAIL"; exit 2; }
printf 'deb [trusted=yes] https://repo.pika-os.com pika/nest ./\ndeb [trusted=yes] https://repo.pika-os.com pika/cockatiel ./\n' > /etc/apt/sources.list.d/pika.list
apt-get -o Acquire::http::Timeout=180 update -qq >/tmp/u.log 2>&1 || { echo "HARNESS_PIKA_INDEX_FAIL"; tail -2 /tmp/u.log; exit 2; }
apt-cache policy 2>/dev/null | grep -q 'repo.pika-os.com' || { echo "HARNESS_PIKA_INDEX_EMPTY"; exit 2; }
apt-get install -y -qq --allow-downgrades mesa-vulkan-drivers libavcodec61 libavformat61 >/tmp/p.log 2>&1 \
  || { echo "HARNESS_PIKA_STACK_FAIL"; tail -3 /tmp/p.log; exit 2; }
install -d -m 0755 /etc/apt/keyrings
curl -fsSL "https://download.opensuse.org/repositories/home:ackerman/$PIKA_REPO/Release.key" \
  | gpg --dearmor -o /etc/apt/keyrings/obs-nexus.gpg >/tmp/k.log 2>&1 || { echo "HARNESS_OBS_KEY_FAIL"; tail -2 /tmp/k.log; exit 2; }
echo "deb [signed-by=/etc/apt/keyrings/obs-nexus.gpg] https://download.opensuse.org/repositories/home:ackerman/$PIKA_REPO/ /" > /etc/apt/sources.list.d/obs-nexus.list
apt-get -o Acquire::http::Timeout=60 update -qq >/tmp/u.log 2>&1 || { echo "HARNESS_OBS_INDEX_FAIL"; tail -2 /tmp/u.log; exit 2; }
if [ -n "${PIKA_DEB_FILE:-}" ]; then
  apt-get install -y -qq --no-install-recommends --allow-downgrades "/art/$PIKA_DEB_FILE" >/tmp/i.log 2>&1 || { echo "INSTALL_FAIL"; grep -m3 -E 'E:|Depends|nothing' /tmp/i.log; exit 1; }
else
  want=$(apt-cache madison "$PIKA_DEB" 2>/dev/null | awk '/download.opensuse.org/{print $3; exit}')
  [ -n "$want" ] || { echo "INDEX_MISSING $PIKA_DEB"; exit 3; }
  apt-get install -y -qq --no-install-recommends --allow-downgrades "$PIKA_DEB=$want" >/tmp/i.log 2>&1 || { echo "INSTALL_FAIL"; grep -m3 -E 'E:|Depends|nothing' /tmp/i.log; exit 1; }
fi
down=$(grep -ci downgrad /tmp/i.log || true)
dpkg -V "$PIKA_DEB" >/tmp/v.log 2>&1 || { echo "DPKG_V_FAIL"; head -3 /tmp/v.log; exit 1; }
miss=0
for f in $(dpkg -L "$PIKA_DEB" 2>/dev/null | grep -E '^/opt/|^/usr/bin/|^/usr/lib/' | head -40); do
  [ -f "$f" ] || continue
  case "$f" in *.so|*.so.[0-9]*) continue ;; esac
  [ "$(head -c4 "$f" | od -An -c | tr -d ' \n')" = "177ELF" ] || continue
  m=$(ldd "$f" 2>/dev/null | grep -c 'not found' || true)
  miss=$((miss + m))
done
held=$(dpkg -l | grep -cE '^(hi|hB)' || true)
sandbox=$(find /opt -maxdepth 4 -name chrome-sandbox -printf '%M' 2>/dev/null | head -1)
echo "INSTALL_OK downgrades=$down dpkg_v=clean ldd_missing=$miss held_broken=$held sandbox=${sandbox:-none}"
EOS
}

probe() {
  if [ "${USE_IMAGE:-0}" = 1 ]; then
    probe_image "$@"
  else
    probe_sid "$@"
  fi
}

run_one() {
  local pkg="$1" repo="$2" out="$3" deb raw verdict detail
  deb="$pkg"
  [ -f "packages/$pkg/$pkg.dsc" ] && deb=$(awk '/^Binary:/{print $2; exit}' "packages/$pkg/$pkg.dsc")
  PIKA_DEB_FILE=""
  if [ -n "${ARTIFACT_DIR:-}" ]; then
    PIKA_DEB_FILE=$(ls -t "$ARTIFACT_DIR/$pkg"/*_amd64.deb "$ARTIFACT_DIR/$pkg"/*_all.deb 2>/dev/null | head -1 | xargs -r basename)
    [ -n "$PIKA_DEB_FILE" ] && PIKA_DEB_FILE="$pkg/$PIKA_DEB_FILE"
    [ -n "$PIKA_DEB_FILE" ] || { printf '| %s | pikaos (%s) | EXTERNAL | no artifact under %s/%s |\n' "$pkg" "$repo" "$ARTIFACT_DIR" "$pkg" >> "$out"; return; }
  fi
  export PIKA_DEB_FILE
  raw=$(probe "$deb" "$repo")
  if grep -q '^INSTALL_OK' <<< "$raw"; then
    verdict=PASS; detail=$(grep '^INSTALL_OK' <<< "$raw" | sed 's/^INSTALL_OK //')
  elif grep -qE '^HARNESS_|^INDEX_MISSING' <<< "$raw"; then
    verdict=EXTERNAL; detail=$(grep -m1 -E '^HARNESS_|^INDEX_MISSING' <<< "$raw")
  else
    verdict=FAIL; detail=$(grep -m1 -E '^INSTALL_FAIL|^DPKG_V_FAIL' <<< "$raw")
  fi
  printf '| %s | pikaos (%s) | %s | %s |\n' "$pkg" "$repo" "$verdict" "$detail" >> "$out"
}
export -f probe probe_image probe_sid run_one

names=$(grep -vE '^[[:space:]]*(#|$)' "$LIST" | cut -d'|' -f1)
printf '%s\n' "$names" | xargs -P "${PIKA_JOBS:-4}" -I{} bash -c 'run_one "$@"' _ {} "$REPO" "$OUT"
sort -t'|' -k2,2 "$OUT" -o "$OUT"
pass=$(grep -c '| PASS |' "$OUT" || true)
fail=$(grep -c '| FAIL |' "$OUT" || true)
ext=$(grep -c '| EXTERNAL |' "$OUT" || true)
echo "pikaos-compat: $pass PASS / $fail FAIL / $ext EXTERNAL of $(wc -l < "$OUT") packages (repo $REPO)"
[ "$fail" -eq 0 ]
