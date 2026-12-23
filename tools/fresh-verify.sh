#!/usr/bin/env bash
# Install the exact OBS-built artifact (not the published index head) in a clean container.
# Usage: tools/fresh-verify.sh <pkg> [...] | --selftest; Env: OBS_USER, OBS_PASS, OUTDIR
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
[ $# -ge 1 ] || { echo "usage: $0 <package> [package ...] | --selftest" >&2; exit 2; }
SELFTEST=0
[ "$1" = "--selftest" ] && { SELFTEST=1; set --; }
[ "$SELFTEST" = 1 ] || : "${OBS_USER:?OBS_USER unset}"
[ "$SELFTEST" = 1 ] || : "${OBS_PASS:?OBS_PASS unset}"
OUT="${OUTDIR:-/tmp/opencode/fresh}"
mkdir -p "$OUT"

api() { curl -s -u "$OBS_USER:$OBS_PASS" "$@"; }

fetch_bin() { # repo pattern
  api "https://api.opensuse.org/build/home:ackerman/$1/x86_64/$pkg" \
    | grep -oE 'filename="[^"]+"' | sed 's/filename="//; s/"$//' \
    | grep -E "$2" | grep -vE 'src\.rpm|debuginfo|debugsource|dbgsym' | head -1
}

artifact_ok() { # file - reject an OBS error body saved as an artifact
  [ -s "$1" ] || return 1
  head -c 4096 "$1" | grep -qa '<status code=' && return 1
  return 0
}

verdict_of() { # container output
  case "$1" in
    *INSTALL_OK*)
      local inst
      inst="$(printf '%s' "$1" | sed -n 's/^installed_ver=//p' | head -1)"
      if [ -n "${EXPECT_VER:-}" ] && [ -n "$inst" ] && [ "$inst" != "$EXPECT_VER" ]; then echo STALE; return; fi
      case "$1" in
        *markers=[1-9]*|*stamp_bad=[1-9]*|*ldd_missing=[1-9]*|*smoke_rc=[1-9]*|*RPM_V_FAIL*|*DPKG_V_FAIL*) echo FAIL;;
        *) echo PASS;;
      esac;;
    *) echo HARNESS;;
  esac
}

expect_ver() { # expanded spec VERSION, epoch stripped
  rpmspec -q --qf '%{VERSION}\n' "$1" 2>/dev/null | head -1 | sed -E 's/^[0-9]+://'
}

state_in_xml() { # repo -> this package's own status code (_result XML on stdin)
  python3 -c 'import sys,xml.etree.ElementTree as ET
repo=sys.argv[1]
root=ET.parse(sys.stdin).getroot()
for res in root.findall("result"):
    if res.get("repository") != repo:
        continue
    for st in res.findall("status"):
        print(st.get("code","")); raise SystemExit
print("")' "$1"
}

repo_state() {
  api "https://api.opensuse.org/build/home:ackerman/_result?view=status&package=$pkg" \
    | state_in_xml "$1"
}

get_artifact() { # repo pattern - a build can flip its binary list mid-run, so re-list per retry
  local repo="$1" pat="$2" i f
  for i in 1 2 3 4; do
    f="$(fetch_bin "$repo" "$pat")"
    if [ -n "$f" ] && [ -f "$ART/$f" ] && artifact_ok "$ART/$f"; then ART_FILE="$f"; return 0; fi
    if [ -n "$f" ]; then
      rm -f "$ART/$f"
      api -L -o "$ART/$f.part" "https://api.opensuse.org/build/home:ackerman/$repo/x86_64/$pkg/$f"
      if artifact_ok "$ART/$f.part"; then mv "$ART/$f.part" "$ART/$f"; ART_FILE="$f"; return 0; fi
      rm -f "$ART/$f.part"
    fi
    sleep 10
  done
  return 1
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
    zypper --non-interactive --gpg-auto-import-keys addrepo --refresh https://download.opensuse.org/tumbleweed/repo/oss/ oss-mirror >/dev/null 2>&1 && zypper --non-interactive removerepo repo-oss repo-non-oss repo-update repo-openh264 >/dev/null 2>&1 || true
    zypper --non-interactive --gpg-auto-import-keys addrepo --refresh https://download.opensuse.org/repositories/home:ackerman/openSUSE_Tumbleweed/ nexus >/tmp/r.log 2>&1 || { echo REPO_FAIL; exit 2; }
    ok=0; for i in 1 2 3 4 5; do zypper --non-interactive --gpg-auto-import-keys refresh nexus >/tmp/r.log 2>&1 && ok=1 && break; sleep 10; done
    [ "$ok" = 1 ] || { echo NEXUS_REFRESH_FAIL; tail -3 /tmp/r.log; exit 2; }
    if ! zypper --non-interactive --gpg-auto-import-keys refresh >/tmp/d.log 2>&1; then
      zypper --non-interactive removerepo repo-oss repo-update repo-non-oss repo-openh264 >/dev/null 2>&1
      zypper --non-interactive removerepo oss-mirror >/dev/null 2>&1 || true
      zypper --non-interactive --gpg-auto-import-keys addrepo --refresh https://download.opensuse.org/tumbleweed/repo/oss/ oss-mirror >/tmp/d.log 2>&1 || { echo DISTRO_MIRROR_FAIL; tail -3 /tmp/d.log; exit 2; }
      zypper --non-interactive --gpg-auto-import-keys refresh >/tmp/d.log 2>&1 || true
      echo "distro_repo=official-mirror"
    fi
    zypper --non-interactive install --no-recommends "/art/$ART_FILE" >/tmp/i.log 2>&1 || { echo INSTALL_FAIL; grep -E "Problem|nothing provides|not found|Error" /tmp/i.log | head -4; exit 1; }
    echo INSTALL_OK
    echo "installed_ver=$(rpm -q --qf "%{VERSION}" "$PKG" 2>/dev/null || echo NO_RPM)"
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
    # base image glibc lags the current repo transition
    DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 install -y -qq --no-install-recommends libc6 libgcc-s1 libstdc++6 >/tmp/u.log 2>&1 || { echo BASE_RUNTIME_FAIL; exit 2; }
    install -d -m 0755 /etc/apt/keyrings
    curl -fsSL --max-time 40 --retry 2 "https://download.opensuse.org/repositories/home:ackerman/$REPO/Release.key" -o /tmp/Release.key || { echo KEY_FETCH_FAIL; exit 2; }
    gpg --dearmor -o /etc/apt/keyrings/obs-nexus.gpg /tmp/Release.key >/dev/null 2>&1 || { echo KEY_DECODE_FAIL; exit 2; }
    echo "deb [signed-by=/etc/apt/keyrings/obs-nexus.gpg] https://download.opensuse.org/repositories/home:ackerman/$REPO/ /" > /etc/apt/sources.list.d/nexus.list
    ok=0; for i in 1 2 3 4 5; do apt-get -o Acquire::Retries=3 update >/tmp/u.log 2>&1 && ok=1 && break; sleep 10; done
    [ "$ok" = 1 ] || { echo OBS_INDEX_FAIL; tail -3 /tmp/u.log; exit 2; }
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "/art/$ART_FILE" >/tmp/i.log 2>&1 || { echo INSTALL_FAIL; grep -E "E:|Depends|not installable" /tmp/i.log | head -4; exit 1; }
    echo INSTALL_OK
    echo "installed_ver=$(dpkg-query -W -f='${Version}' "$PKG" 2>/dev/null | sed -E 's/^[0-9]+://; s/-[^-]*$//' || echo NO_DEB)"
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

if [ "$SELFTEST" = 1 ]; then
  fails=0
  check() { local got; got=$(verdict_of "$2"); [ "$got" = "$1" ] || { echo "FAIL: expected $1 got $got"; fails=1; }; }
  check PASS "$(printf 'INSTALL_OK\n2026.12.2-3.1\nmarkers=0\nstamp_bad=0\nldd_missing=0\nsmoke_rc=0\n')"
  check PASS "$(printf 'INSTALL_OK\nmarkers=0\nstamp_bad=0\nldd_missing=0\n')"
  EXPECT_VER=2026.12.2
  check PASS "$(printf 'INSTALL_OK\ninstalled_ver=2026.12.2\nmarkers=0\nstamp_bad=0\nldd_missing=0\n')"
  check STALE "$(printf 'INSTALL_OK\ninstalled_ver=2026.12.1\nmarkers=0\nstamp_bad=0\nldd_missing=0\n')"
  EXPECT_VER=
  check FAIL "$(printf 'INSTALL_OK\nmarkers=1\nstamp_bad=0\nldd_missing=0\nsmoke_rc=0\n')"
  check FAIL "$(printf 'INSTALL_OK\nmarkers=0\nstamp_bad=2\nldd_missing=0\n')"
  check FAIL "$(printf 'INSTALL_OK\nmarkers=0\nstamp_bad=0\nldd_missing=3\n')"
  check FAIL "$(printf 'INSTALL_OK\nmarkers=0\nstamp_bad=0\nldd_missing=0\nsmoke_rc=134\n')"
  check FAIL "$(printf 'INSTALL_OK\nRPM_V_FAIL\nmarkers=0\n')"
  check HARNESS "$(printf 'INSTALL_FAIL\nE: Depends\n')"
  check HARNESS "$(printf 'REPO_FAIL\n')"
  tmp=$(mktemp -d)
  printf 'PASS' > "$tmp/a"
  printf '<status code="404">\n  <summary>No such file</summary>\n</status>\n' > "$tmp/b"
  artifact_ok "$tmp/a" || { echo "FAIL: real artifact rejected"; fails=1; }
  artifact_ok "$tmp/b" && { echo "FAIL: OBS error body accepted as artifact"; fails=1; }
  rm -rf "$tmp"
  # repo-level code=building must not mask this package's own succeeded status
  xml='<resultlist><result repository="Debian_Unstable" arch="x86_64" code="building"><status package="p" code="succeeded"/></result><result repository="Debian_Testing" arch="x86_64" code="published"><status package="p" code="failed"/></result></resultlist>'
  got=$(printf '%s' "$xml" | state_in_xml Debian_Unstable)
  [ "$got" = succeeded ] || { echo "FAIL: repo_state read result-level code ($got)"; fails=1; }
  got=$(printf '%s' "$xml" | state_in_xml Debian_Testing)
  [ "$got" = failed ] || { echo "FAIL: repo_state missed the package status ($got)"; fails=1; }
  echo "fresh-verify selftest: $([ "$fails" = 0 ] && echo PASS || echo FAIL)"
  exit "$fails"
fi

run_pkg() {
  pkg="$1"
  row="$(grep -E "^$pkg\|" tools/probes.txt)"
  [ -n "$row" ] || { echo "| $pkg | - | - | - | - | UNKNOWN-PACKAGE |"; return; }
  smoke="$(printf '%s' "$row" | cut -d'|' -f4)"
  EXPECT_VER="$(expect_ver "packages/$pkg/$pkg.spec")"
  ART="$OUT/$pkg"; mkdir -p "$ART"
  : > "$ART/rows.txt"

  if [ -z "$EXPECT_VER" ]; then
    for tgt in tumbleweed testing sid; do echo "| $pkg | $tgt | HARNESS |" >> "$ART/rows.txt"; done
    echo "$pkg -> HARNESS (cannot expand spec Version; refusing to verify an unknown artifact)"
    return
  fi

  st="$(repo_state openSUSE_Tumbleweed)"
  if [ "$st" = building ] || [ "$st" = failed ] || [ "$st" = broken ] || [ "$st" = unresolvable ]; then
    echo "| $pkg | tumbleweed | HARNESS |" >> "$ART/rows.txt"
    echo "TW $pkg -> HARNESS build=$st (no fresh artifact yet)"
  elif get_artifact openSUSE_Tumbleweed '\.(x86_64|noarch)\.rpm$'; then
    out=$(ART_FILE="$ART_FILE" PKG_NAME="$pkg" REPO="" run_container registry.opensuse.org/opensuse/tumbleweed:latest "$(rpm_script)")
    printf '%s\n' "$out" > "$ART/tw.log"
    cp "$ART/tw.log" "$OUT/$pkg-tumbleweed.log"
    echo "| $pkg | tumbleweed | $(verdict_of "$out") |" >> "$ART/rows.txt"
    echo "TW $pkg -> $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-200)"
  else
    echo "| $pkg | tumbleweed | HARNESS |" >> "$ART/rows.txt"
    echo "TW $pkg -> HARNESS-DL (no valid artifact listed after 4 tries)"
  fi

  for tgt in testing sid; do
    repo=Debian_Testing; pat='_(amd64|all)\.deb$'; img=debian:testing
    [ "$tgt" = sid ] && { repo=Debian_Unstable; img=debian:sid; }
    st="$(repo_state "$repo")"
    if [ "$st" = building ] || [ "$st" = failed ] || [ "$st" = broken ] || [ "$st" = unresolvable ]; then
      echo "| $pkg | $tgt | HARNESS |" >> "$ART/rows.txt"
      echo "$tgt $pkg -> HARNESS build=$st (no fresh artifact yet)"
      continue
    fi
    if ! get_artifact "$repo" "$pat"; then
      echo "| $pkg | $tgt | HARNESS |" >> "$ART/rows.txt"
      echo "$tgt $pkg -> HARNESS-DL (no valid artifact listed after 4 tries)"
      continue
    fi
    f="$ART_FILE"
    deb_name="$(printf '%s' "$row" | cut -d'|' -f3)"; [ -n "$deb_name" ] || deb_name="$pkg"
    out=$(ART_FILE="$f" PKG_NAME="$deb_name" REPO="$repo" run_container "$img" "$(deb_script)")
    printf '%s\n' "$out" > "$ART/$tgt.log"
    cp "$ART/$tgt.log" "$OUT/$pkg-$tgt.log"
    echo "| $pkg | $tgt | $(verdict_of "$out") |" >> "$ART/rows.txt"
    echo "$tgt $pkg -> $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-200)"
  done
}

for p in "$@"; do run_pkg "$p" & done
wait
for p in "$@"; do cat "$OUT/$p/rows.txt" 2>/dev/null; done | sort > "$OUT/rows.txt"
echo "rows: $OUT/rows.txt"

