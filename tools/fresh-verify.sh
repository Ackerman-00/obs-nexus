#!/usr/bin/env bash
# Install the exact OBS-built artifact (not the published index head) in a clean container.
# Usage: tools/fresh-verify.sh <package> [package ...]
# Env: OBS_USER, OBS_PASS (OBS API), OUTDIR (default /tmp/opencode/fresh)
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
[ $# -ge 1 ] || { echo "usage: $0 <package> [package ...]" >&2; exit 2; }
: "${OBS_USER:?OBS_USER unset}"
: "${OBS_PASS:?OBS_PASS unset}"
OUT="${OUTDIR:-/tmp/opencode/fresh}"
mkdir -p "$OUT"

api() { curl -s -u "$OBS_USER:$OBS_PASS" "$@"; }

fetch_bin() { # repo pattern
  api "https://api.opensuse.org/build/home:ackerman/$1/x86_64/$pkg" \
    | grep -oE 'filename="[^"]+"' | sed 's/filename="//; s/"$//' \
    | grep -E "$2" | grep -vE 'src\.rpm|debuginfo|debugsource|dbgsym' | head -1
}

dl() { # repo file
  [ -f "$ART/$2" ] && return 0
  api -L -o "$ART/$2" "https://api.opensuse.org/build/home:ackerman/$1/x86_64/$pkg/$2"
}

# shared probe tail: version, integrity, update markers, self-update stamp, ldd, smoke
probe_tail() {
  cat <<'EOS'
    markers=$(find /opt /usr/share /usr/lib -maxdepth 6 \( -name app-update.yml -o -name package-type \) 2>/dev/null | wc -l); echo "markers=$markers"
    stamp_bad=0; for s in $(find /opt -maxdepth 6 -name install-stamp.json 2>/dev/null); do grep -q updateMechanism "$s" || continue; grep -qE 'updateMechanism"[[:space:]]*:[[:space:]]*"external"' "$s" && continue; echo "STAMP_SELF_UPDATE $s"; stamp_bad=$((stamp_bad+1)); done; echo "stamp_bad=$stamp_bad"
    ship=" "; for lib in $(listing | grep -E "\.so"); do ship="$ship $(basename $lib) "; done
    miss=0; for f in $(listing | grep -E "^/usr/bin/|^/opt/" | head -40); do [ -f "$f" ] && [ -x "$f" ] && head -c4 "$f" 2>/dev/null | grep -q ELF || continue; case "$f" in *.so|*.so.[0-9]*) fatal=0;; *) fatal=1;; esac; for need in $(ldd "$f" 2>/dev/null | grep "not found" | cut -d" " -f1); do case "$ship" in *" $need "*) continue;; esac; [ "$fatal" = 1 ] && miss=$((miss+1)); done; done; echo "ldd_missing=$miss"
    if [ -n "${SMOKE:-}" ]; then timeout 30 sh -c "$SMOKE" >/tmp/s.log 2>&1; echo "smoke_rc=$?"; head -2 /tmp/s.log; fi
EOS
}

rpm_script() {
  cat <<'EOS'
    set -u
    printf "precedence ::ffff:0:0/96  100\n" > /etc/gai.conf
    zypper --non-interactive --gpg-auto-import-keys addrepo --refresh https://download.opensuse.org/repositories/home:ackerman/openSUSE_Tumbleweed/ nexus >/tmp/r.log 2>&1 || { echo REPO_FAIL; exit 2; }
    ok=0; for i in 1 2 3 4 5; do zypper --non-interactive --gpg-auto-import-keys refresh nexus >/tmp/r.log 2>&1 && ok=1 && break; sleep 10; done
    [ "$ok" = 1 ] || { echo NEXUS_REFRESH_FAIL; tail -3 /tmp/r.log; exit 2; }
    zypper --non-interactive --gpg-auto-import-keys refresh >/tmp/d.log 2>&1 || true
    zypper --non-interactive install --no-recommends "/art/$ART_FILE" >/tmp/i.log 2>&1 || { echo INSTALL_FAIL; grep -E "Problem|nothing provides|not found|Error" /tmp/i.log | head -4; exit 1; }
    echo INSTALL_OK
    rpm -q --qf "%{VERSION}-%{RELEASE}\n" "$PKG" 2>/dev/null || echo NO_RPM
    rpm -V "$PKG" >/tmp/v.log 2>&1 || { echo RPM_V_FAIL; head -4 /tmp/v.log; }
    listing() { rpm -ql "$PKG" 2>/dev/null; }
EOS
  probe_tail
}

deb_script() {
  cat <<'EOS'
    set -u
    printf "precedence ::ffff:0:0/96  100\n" > /etc/gai.conf
    apt-get -o Acquire::Retries=3 update >/tmp/u.log 2>&1 || { echo BASE_INDEX_FAIL; exit 2; }
    apt-get -o Acquire::Retries=3 install -y -qq ca-certificates curl gnupg >/tmp/u.log 2>&1 || { echo BASE_TOOLS_FAIL; exit 2; }
    install -d -m 0755 /etc/apt/keyrings
    curl -fsSL --max-time 40 --retry 2 "https://download.opensuse.org/repositories/home:ackerman/$REPO/Release.key" -o /tmp/Release.key || { echo KEY_FETCH_FAIL; exit 2; }
    gpg --dearmor -o /etc/apt/keyrings/obs-nexus.gpg /tmp/Release.key >/dev/null 2>&1 || { echo KEY_DECODE_FAIL; exit 2; }
    echo "deb [signed-by=/etc/apt/keyrings/obs-nexus.gpg] https://download.opensuse.org/repositories/home:ackerman/$REPO/ /" > /etc/apt/sources.list.d/nexus.list
    ok=0; for i in 1 2 3 4 5; do apt-get -o Acquire::Retries=3 update >/tmp/u.log 2>&1 && ok=1 && break; sleep 10; done
    [ "$ok" = 1 ] || { echo OBS_INDEX_FAIL; tail -3 /tmp/u.log; exit 2; }
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "/art/$ART_FILE" >/tmp/i.log 2>&1 || { echo INSTALL_FAIL; grep -E "E:|Depends|not installable" /tmp/i.log | head -4; exit 1; }
    echo INSTALL_OK
    dpkg-query -W -f='${Version}\n' "$PKG" 2>/dev/null || echo NO_DEB
    dpkg -V "$PKG" >/tmp/v.log 2>&1 || { echo DPKG_V_FAIL; head -4 /tmp/v.log; }
    listing() { dpkg -L "$PKG" 2>/dev/null; }
EOS
  probe_tail
}

run_container() { # image script
  printf '%s\n' "$2" | docker run --rm -i --network host -v "$ART:/art:ro" \
    -e ART_FILE="$ART_FILE" -e PKG="$PKG_NAME" -e REPO="$REPO" -e SMOKE="$smoke" \
    "$1" bash -s 2>&1
}

run_pkg() {
  pkg="$1"
  row="$(grep -E "^$pkg\|" tools/probes.txt)"
  [ -n "$row" ] || { echo "| $pkg | - | - | - | - | UNKNOWN-PACKAGE |"; return; }
  smoke="$(printf '%s' "$row" | cut -d'|' -f4)"
  ART="$OUT/$pkg"; mkdir -p "$ART"

  rpmf=$(fetch_bin openSUSE_Tumbleweed '\.(x86_64|noarch)\.rpm$')
  debt=$(fetch_bin Debian_Testing '_(amd64|all)\.deb$')
  debs=$(fetch_bin Debian_Unstable '_(amd64|all)\.deb$')

  if [ -n "$rpmf" ] && dl openSUSE_Tumbleweed "$rpmf"; then
    out=$(ART_FILE="$rpmf" PKG_NAME="$pkg" REPO="" run_container registry.opensuse.org/opensuse/tumbleweed:latest "$(rpm_script)")
    printf '%s\n' "$out" > "$ART/tw.log"
    echo "TW $pkg -> $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-200)"
  else
    echo "TW $pkg -> MISSING-ARTIFACT"
  fi

  for tgt in testing sid; do
    repo=Debian_Testing; f="$debt"; img=debian:testing
    [ "$tgt" = sid ] && { repo=Debian_Unstable; f="$debs"; img=debian:sid; }
    [ -n "$f" ] || { echo "$tgt $pkg -> MISSING-ARTIFACT"; continue; }
    dl "$repo" "$f" || { echo "$tgt $pkg -> DL_FAIL"; continue; }
    deb_name="$(printf '%s' "$row" | cut -d'|' -f3)"; [ -n "$deb_name" ] || deb_name="$pkg"
    out=$(ART_FILE="$f" PKG_NAME="$deb_name" REPO="$repo" run_container "$img" "$(deb_script)")
    printf '%s\n' "$out" > "$ART/$tgt.log"
    echo "$tgt $pkg -> $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-200)"
  done
}

for p in "$@"; do run_pkg "$p" & done
wait
