#!/usr/bin/env bash
# Install-test the published packages on all three OBS targets.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
LIST="${1:-tools/probes.txt}"
JOBS="${2:-4}"
[ -f "$LIST" ] || { echo "usage: $0 <listfile> [jobs]" >&2; exit 2; }
case "$JOBS" in ''|*[!0-9]*|0) echo "usage: $0 <listfile> [jobs]" >&2; exit 2 ;; esac
OUTDIR="${TD_OUTDIR:-/tmp/opencode/install-sweep}"
mkdir -p "$OUTDIR"
FINAL="$OUTDIR/rows.txt"
TMO="${TD_TIMEOUT:-900}"
# a second concurrent sweep must not wipe the first sweep's verified rows
RUNROWS="$OUTDIR/.rows.$$"
: > "$RUNROWS"
merge_rows() {
  python3 - "$FINAL" "$RUNROWS" <<'PY'
import sys
final, new = sys.argv[1], sys.argv[2]
rows = {}
for path in (final, new):
    try:
        for ln in open(path, encoding="utf-8", errors="replace"):
            c = [x.strip() for x in ln.strip().strip("|").split("|")]
            if len(c) >= 3:
                rows[(c[0], c[1])] = c[2]
    except OSError:
        pass
with open(final, "w", encoding="utf-8") as fh:
    for (pkg, tgt), v in rows.items():
        fh.write(f"| {pkg} | {tgt} | {v} |\n")
PY
  rm -f "$RUNROWS"
}
trap merge_rows EXIT
OUT="$RUNROWS"

tw_probe() {
  local img="$1" name="$2" smoke="$3" expect="$4"
  # host net: the docker bridge cannot complete TLS to the OBS CDN on this runner
  timeout "$TMO" docker run --rm --network host "$img" bash -lc '
    set -u
    # ipv4-first: the runner has no global IPv6 route, AAAA answers hang
    printf "precedence ::ffff:0:0/96  100\n" > /etc/gai.conf
    zypper --non-interactive --gpg-auto-import-keys addrepo --refresh https://download.opensuse.org/tumbleweed/repo/oss/ oss-mirror >/dev/null 2>&1 && zypper --non-interactive removerepo repo-oss repo-non-oss repo-update repo-openh264 >/dev/null 2>&1 || true
    ok=0
    for attempt in 1 2 3; do
      zypper --non-interactive --gpg-auto-import-keys addrepo --refresh https://download.opensuse.org/repositories/home:ackerman/openSUSE_Tumbleweed/ nexus >/tmp/r.log 2>&1 && ok=1 && break
      zypper --non-interactive removerepo nexus >/dev/null 2>&1
      sleep 3
    done
    [ "$ok" = 1 ] || { echo HARNESS_REPO_ADD_FAIL; tail -3 /tmp/r.log; exit 2; }
    ok=0
    for attempt in 1 2 3 4 5; do
      zypper --non-interactive --gpg-auto-import-keys refresh nexus >/tmp/r.log 2>&1 && ok=1 && break
      sleep 10
    done
    [ "$ok" = 1 ] || { echo HARNESS_NEXUS_REFRESH_FAIL; tail -3 /tmp/r.log; exit 2; }
    if ! zypper --non-interactive --gpg-auto-import-keys refresh >/tmp/r.log 2>&1; then
      zypper --non-interactive removerepo repo-oss repo-update repo-non-oss repo-openh264 >/dev/null 2>&1
      zypper --non-interactive removerepo oss-mirror >/dev/null 2>&1 || true
      zypper --non-interactive --gpg-auto-import-keys addrepo --refresh https://download.opensuse.org/tumbleweed/repo/oss/ oss-mirror >/tmp/l.log 2>&1 || { echo HARNESS_DISTRO_MIRROR_FAIL; tail -3 /tmp/l.log; exit 2; }
      zypper --non-interactive --gpg-auto-import-keys refresh >/tmp/r.log 2>&1 || true
      echo "distro_repo=official-mirror"
    else
      echo "distro_repo=published"
    fi
    zypper --non-interactive install --no-recommends "'"$name"'" >/tmp/i.log 2>&1 || { echo INSTALL_FAIL; grep -E "Problem|nothing provides|not found|not available|Error|Could not|Failed to" /tmp/i.log | head -4; exit 1; }
    echo INSTALL_OK
    echo "installed_ver=$(rpm -q --qf "%{VERSION}" "'"$name"'" 2>/dev/null)"
    rpm -V "'"$name"'" >/tmp/v.log 2>&1 || { echo RPM_V_FAIL; head -4 /tmp/v.log; }
    markers=$(find /opt /usr/share /usr/lib -maxdepth 6 \( -name app-update.yml -o -name package-type \) 2>/dev/null | wc -l)
    echo "markers=$markers"
    stamp_bad=0
    for s in $(find /opt -maxdepth 6 -name install-stamp.json 2>/dev/null); do
      grep -q "updateMechanism" "$s" || continue
      grep -qE "updateMechanism\"[[:space:]]*:[[:space:]]*\"external\"" "$s" && continue
      echo "STAMP_SELF_UPDATE $s"; stamp_bad=$((stamp_bad + 1))
    done
    echo "stamp_bad=$stamp_bad"
    ship=" "
    for lib in $(rpm -ql "'"$name"'" 2>/dev/null | grep -E "\.so"); do ship="$ship $(basename $lib) "; done
    miss=0
    for f in $(rpm -ql "'"$name"'" 2>/dev/null | grep -E "^/usr/bin/|^/opt/" | head -40); do
      [ -f "$f" ] && [ -x "$f" ] && head -c4 "$f" 2>/dev/null | grep -q ELF || continue
      case "$f" in
        *.so|*.so.[0-9]*) fatal=0 ;;
        *) fatal=1 ;;
      esac
      for need in $(ldd "$f" 2>/dev/null | grep "not found" | cut -d" " -f1); do
        case "$ship" in *" $need "*) continue ;; esac
        if [ "$fatal" = 1 ]; then miss=$((miss + 1)); echo "REAL_MISS $need <- $f"; else echo "OPT_MISS $need <- $f"; fi
      done
    done
    echo "ldd_missing=$miss"
    if [ -n "'"$smoke"'" ]; then
      timeout 30 sh -c "'"$smoke"'" >/tmp/s.log 2>&1; echo "smoke_rc=$?"; head -2 /tmp/s.log
    fi
  ' 2>&1
}

deb_probe() {
  local img="$1" repo="$2" name="$3" smoke="$4" expect="$5"
  # host net: the docker bridge cannot complete TLS to the OBS CDN on this runner
  timeout "$TMO" docker run --rm --network host "$img" bash -lc '
    set -u
    # ipv4-first: the runner has no global IPv6 route, AAAA answers hang
    printf "precedence ::ffff:0:0/96  100\n" > /etc/gai.conf
    ok=0
    for attempt in 1 2 3 4 5 6; do
      apt-get -o Acquire::http::Timeout=25 -o Acquire::https::Timeout=25 -o Acquire::Retries=2 update >/tmp/u.log 2>&1 || true
      if grep -qiE "failed to fetch|unable to connect|connection timed out|temporary failure|network is unreachable|unable to parse|parse error|corrupt file" /tmp/u.log; then sleep 4; continue; fi
      ok=1; break
    done
    [ "$ok" = 1 ] || { echo HARNESS_BASE_INDEX_FAIL; tail -3 /tmp/u.log; exit 2; }
    apt-get -o Acquire::http::Timeout=25 -o Acquire::https::Timeout=25 -o Acquire::Retries=2 install -y -qq ca-certificates curl gnupg >/tmp/u.log 2>&1 || { echo HARNESS_BASE_TOOLS_FAIL; tail -3 /tmp/u.log; exit 2; }
    # base image glibc lags the current repo transition
    DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::http::Timeout=25 -o Acquire::https::Timeout=25 -o Acquire::Retries=2 install -y -qq --no-install-recommends libc6 libgcc-s1 libstdc++6 >/tmp/u.log 2>&1 || { echo HARNESS_BASE_RUNTIME_FAIL; tail -3 /tmp/u.log; exit 2; }
    install -d -m 0755 /etc/apt/keyrings
    curl -fsSL --max-time 40 --retry 2 https://download.opensuse.org/repositories/home:ackerman/'"$repo"'/Release.key -o /tmp/Release.key || { echo HARNESS_KEY_FETCH_FAIL; exit 2; }
    gpg --dearmor -o /etc/apt/keyrings/obs-nexus.gpg /tmp/Release.key >/dev/null 2>&1 || { echo HARNESS_KEY_DECODE_FAIL; exit 2; }
    echo "deb [signed-by=/etc/apt/keyrings/obs-nexus.gpg] https://download.opensuse.org/repositories/home:ackerman/'"$repo"'/ /" > /etc/apt/sources.list.d/obs-nexus.list
    ok=0
    for attempt in 1 2 3 4 5 6; do
      apt-get -o Acquire::http::Timeout=25 -o Acquire::https::Timeout=25 -o Acquire::Retries=2 update >/tmp/u.log 2>&1 || true
      if grep -qiE "failed to fetch|unable to connect|connection timed out|temporary failure|network is unreachable|unable to parse|parse error|corrupt file" /tmp/u.log; then sleep 4; continue; fi
      ok=1; break
    done
    [ "$ok" = 1 ] || { echo HARNESS_OBS_INDEX_FAIL; tail -3 /tmp/u.log; exit 2; }
    apt-cache policy "'"$name"'" 2>/dev/null | grep -qE "Candidate: [0-9]" || { echo INDEX_MISSING "'"$name"'"; apt-cache policy "'"$name"'" 2>&1 | head -2; exit 3; }
    if ! DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::http::Timeout=25 -o Acquire::https::Timeout=25 -o Acquire::Retries=2 install -y --no-install-recommends "'"$name"'" >/tmp/i.log 2>&1; then
      echo INSTALL_FAIL
      grep -E "E:|unable to locate" /tmp/i.log | head -4
      # a declared dep the distro archive itself cannot install is external, not our FAIL
      apt-cache show "'"$name"'" 2>/dev/null | sed -n "s/^Depends: //p" | head -1 | tr "," "\n" > /tmp/deps.txt
      while IFS= read -r grp; do
        [ -n "$grp" ] || continue
        alt_ok=0
        for alt in $(printf "%s" "$grp" | tr "|" " "); do
          alt=$(printf "%s" "$alt" | sed "s/(.*//; s/ //g")
          [ -n "$alt" ] || continue
          if apt-get -s install -y --no-install-recommends "$alt" >/tmp/sim.log 2>&1; then alt_ok=1; break; fi
        done
        if [ "$alt_ok" = 0 ]; then
          echo "EXTERNAL_DEP $grp"
          grep -E "^E:|conflicting assignments|none of the choices" /tmp/sim.log | head -3
          break
        fi
      done < /tmp/deps.txt
      exit 1
    fi
    echo INSTALL_OK
    echo "installed_ver=$(dpkg-query -W "'"$name"'" 2>/dev/null | cut -f2 | sed "s/^[0-9]*://")"
    dpkg -V "'"$name"'" >/tmp/v.log 2>&1 || { echo DPKG_V_FAIL; head -4 /tmp/v.log; }
    markers=$(find /opt /usr/share /usr/lib -maxdepth 6 \( -name app-update.yml -o -name package-type \) 2>/dev/null | wc -l)
    echo "markers=$markers"
    stamp_bad=0
    for s in $(find /opt -maxdepth 6 -name install-stamp.json 2>/dev/null); do
      grep -q "updateMechanism" "$s" || continue
      grep -qE "updateMechanism\"[[:space:]]*:[[:space:]]*\"external\"" "$s" && continue
      echo "STAMP_SELF_UPDATE $s"; stamp_bad=$((stamp_bad + 1))
    done
    echo "stamp_bad=$stamp_bad"
    ship=" "
    for lib in $(dpkg -L "'"$name"'" 2>/dev/null | grep -E "\.so"); do ship="$ship $(basename $lib) "; done
    miss=0
    for f in $(dpkg -L "'"$name"'" 2>/dev/null | grep -E "^/usr/bin/|^/opt/" | head -40); do
      [ -f "$f" ] && [ -x "$f" ] && head -c4 "$f" 2>/dev/null | grep -q ELF || continue
      case "$f" in
        *.so|*.so.[0-9]*) fatal=0 ;;
        *) fatal=1 ;;
      esac
      for need in $(ldd "$f" 2>/dev/null | grep "not found" | cut -d" " -f1); do
        case "$ship" in *" $need "*) continue ;; esac
        if [ "$fatal" = 1 ]; then miss=$((miss + 1)); echo "REAL_MISS $need <- $f"; else echo "OPT_MISS $need <- $f"; fi
      done
    done
    echo "ldd_missing=$miss"
    if [ -n "'"$smoke"'" ]; then
      timeout 30 sh -c "'"$smoke"'" >/tmp/s.log 2>&1; echo "smoke_rc=$?"; head -2 /tmp/s.log
    fi
  ' 2>&1
}

# an index/CDN flake is a harness verdict, never a package verdict
verdict_of() {
  local out="$1" mark="$2" smoke="$3" expect="${4:-}"
  # grep -q reads input by here-string; pipes hit pipefail SIGPIPE
  if grep -q '^INDEX_MISSING' <<< "$out"; then echo FAIL; return; fi
  if grep -q '^HARNESS_' <<< "$out"; then echo HARNESS; return; fi
  if grep -q '^EXTERNAL_DEP ' <<< "$out"; then echo EXTERNAL; return; fi
  if ! grep -qE 'INSTALL_OK|INSTALL_FAIL' <<< "$out"; then echo HARNESS; return; fi
  if grep -qiE 'unable to locate|unable to fetch|could not connect|connection timed out|failed to fetch|failed to retrieve|download failed|temporary failure|network is unreachable|curl: \(|timed out|error trying to read|failed to connect|could not resolve host|unable to parse|parse error|corrupt file|HTTP/2 stream|trying next mirror' <<< "$out"; then echo HARNESS; return; fi
  if grep -q INSTALL_OK <<< "$out" \
     && grep -q 'markers=0' <<< "$out" \
     && grep -q 'stamp_bad=0' <<< "$out" \
     && grep -q 'ldd_missing=0' <<< "$out" \
     && ! grep -q "$mark" <<< "$out" \
     && { [ -z "$smoke" ] || grep -q 'smoke_rc=0' <<< "$out"; }; then
    # a PASS names the version that was installed; a stale index is BEHIND, not a pass
    if [ -n "$expect" ]; then
      local iv
      iv=$(installed_of "$out")
      [ -n "$iv" ] || { echo FAIL; return; }
      python3 tools/hunt-obs.py --version-match "$iv" "$expect" >/dev/null 2>&1 || { echo BEHIND; return; }
    fi
    echo PASS; return
  fi
  echo FAIL
}

installed_of() {
  awk '/^installed_ver=/{sub(/^installed_ver=/,""); print; exit}' <<< "$1"
}

flaked() {
  grep -q '^HARNESS_' <<< "$1" && return 0
  grep -qiE 'unable to locate|unable to fetch|could not connect|connection timed out|failed to fetch|failed to retrieve|download failed|temporary failure|network is unreachable|curl: \(|timed out|error trying to read|failed to connect|could not resolve host|unable to parse|parse error|corrupt file|HTTP/2 stream|trying next mirror' <<< "$1" && return 0
  return 1
}

one() {
  local row="$1" pkg dnf_name deb_name smoke dsc
  IFS='|' read -r pkg dnf_name deb_name smoke <<< "$row"
  [ -n "$pkg" ] || return 0
  [ -n "$dnf_name" ] || dnf_name="$pkg"
  dsc=$(ls "packages/$pkg"/*.dsc 2>/dev/null | head -1)
  if [ -z "$deb_name" ] && [ -n "$dsc" ]; then
    deb_name=$(awk '/^Binary:/{print $2; exit}' "$dsc")
  fi
  [ -n "$deb_name" ] || deb_name="$pkg"
  local tw='registry.opensuse.org/opensuse/tumbleweed:latest'
  local debt='debian:testing' debs='debian:sid'
  local tw_out deb_out try tw_exp deb_exp
  read -r tw_exp deb_exp <<< "$(python3 tools/hunt-obs.py --recipe-version "$pkg" 2>/dev/null)"
  tw_out=$(tw_probe "$tw" "$dnf_name" "$smoke" "$tw_exp")
  [ -n "$tw_exp" ] || tw_out="$tw_out
HARNESS_MISSING_RECIPE_VERSION"
  for try in 2 3; do
    flaked "$tw_out" || break
    sleep $((try * 5))
    tw_out=$(tw_probe "$tw" "$dnf_name" "$smoke" "$tw_exp")
  done
  local tw_verdict
  tw_verdict=$(verdict_of "$tw_out" RPM_V_FAIL "$smoke" "$tw_exp")
  printf '%s\n' "$tw_out" > "$OUTDIR/$pkg-tumbleweed.log"
  printf 'expected_ver=%s\n' "$tw_exp" >> "$OUTDIR/$pkg-tumbleweed.log"
  if [ -z "$dsc" ]; then
    printf '| %s | tumbleweed | %s |\n' "$pkg" "$tw_verdict" >> "$OUT"
    echo "=== $pkg tumbleweed=$tw_verdict deb=n/a-no-dsc"
    return 0
  fi
  for tgt_name in testing sid; do
    local img="$debt"; [ "$tgt_name" = sid ] && img="$debs"
    local repo="Debian_Testing"; [ "$tgt_name" = sid ] && repo="Debian_Unstable"
    deb_out=$(deb_probe "$img" "$repo" "$deb_name" "$smoke" "$deb_exp")
    [ -n "$deb_exp" ] || deb_out="$deb_out
HARNESS_MISSING_RECIPE_VERSION"
    for try in 2 3; do
      flaked "$deb_out" || break
      sleep $((try * 5))
      deb_out=$(deb_probe "$img" "$repo" "$deb_name" "$smoke" "$deb_exp")
    done
    local dv
    dv=$(verdict_of "$deb_out" DPKG_V_FAIL "$smoke" "$deb_exp")
    printf '%s\n' "$deb_out" > "$OUTDIR/$pkg-$tgt_name.log"
    printf 'expected_ver=%s\n' "$deb_exp" >> "$OUTDIR/$pkg-$tgt_name.log"
    printf '| %s | %s | %s |\n' "$pkg" "$tgt_name" "$dv" >> "$OUT"
  done
  printf '| %s | tumbleweed | %s |\n' "$pkg" "$tw_verdict" >> "$OUT"
  echo "=== $pkg tumbleweed=$tw_verdict"
}

export -f one tw_probe deb_probe verdict_of installed_of flaked
export OUT OUTDIR TMO
n=0
while IFS= read -r row; do
  [ -z "$row" ] && continue
  case "$row" in \#*) continue ;; esac
  one "$row" &
  n=$((n + 1))
  if [ $((n % JOBS)) -eq 0 ]; then wait; fi
done < "$LIST"
wait
merge_rows
echo "rows: $FINAL"
cat "$FINAL"
