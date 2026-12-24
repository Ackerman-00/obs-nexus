#!/usr/bin/env bash
# check-fresh-install.sh - static invariants for a sudden fresh-container build
# Pure bash + python3, no docker/OBS creds: the three-target battle test is docker-sweep.py
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
FAIL=0
fail() { echo "FAIL $1"; FAIL=1; }
ok() { echo "OK   $1"; }

echo "== packages present under packages/ =="
n=$(ls packages/*/*.spec 2>/dev/null | wc -l)
[ "$n" -gt 0 ] && ok "$n specs under packages/" || fail "no packages/*/*.spec found"

echo "== docker refs float (distro/latest tags only, never pinned) =="
if grep -rnE "(opensuse/tumbleweed|debian|archlinux|nixos/nix|nixpkgs/nix[a-z-]*):[0-9]|@sha256:" .github/workflows/ AGENTS.md tools/*.sh tools/*.py 2>/dev/null | grep -vE "tools/(check-workflows|check-fresh-install)\.sh" | grep -v "tools/sweep-prompt.md"; then
  fail "pinned docker image ref found - use a floating latest/distro tag"
else
  ok "no pinned docker refs"
fi

echo "== opencode model pins are live =="
python3 - <<'PY' || FAIL=1
import json, re, sys
rank = set()
for line in open("tools/model-rank.txt"):
    line = line.split("#", 1)[0].strip()
    if line:
        rank.add(line)
cfg = json.load(open("opencode.json"))
found = {}
def add(mid, where):
    if mid:
        found.setdefault(mid, []).append(where)
add(cfg.get("model", "").removeprefix("opencode/"), "opencode.json model")
for name, a in (cfg.get("agents") or {}).items():
    add((a.get("model") or "").removeprefix("opencode/"), f"opencode.json agents.{name}")
for mid in ((cfg.get("providers") or {}).get("opencode") or {}).get("models") or {}:
    add(mid, "opencode.json providers.opencode.models")
for path in (".github/workflows/opencode-schedule.yml", ".github/workflows/opencode.yml"):
    for m in re.finditer(r"opencode/([a-z0-9._-]+)", open(path).read()):
        if m.group(1) in rank:
            add(m.group(1), path)
bad = {k: v for k, v in found.items() if k not in rank}
for k, where in bad.items():
    print(f"FAIL model '{k}' not in tools/model-rank.txt (retired/vetoed?): {sorted(set(where))}")
print(f"OK   {len(found)} model ids pinned, all live" if not bad else f"FAIL {len(bad)} stale model id(s)")
sys.exit(1 if bad else 0)
PY

echo "== comment policy (short labels, no multi-line blocks) =="
python3 - <<'PY' || FAIL=1
import glob, sys
bad = []
files = [f for pat in ("packages/*/*.spec", "tools/*.sh") for f in glob.glob(pat)]
for f in sorted(set(files)):
    run = []
    for i, l in enumerate(open(f, errors="ignore").read().splitlines() + [""], 1):
        s = l.strip()
        if s.startswith("#") and not s.startswith("#!"):
            run.append(i)
        else:
            if len(run) > 2:
                bad.append(f"{f}:{run[0]} ({len(run)} lines)")
            run = []
for b in bad:
    print("FAIL comment block over 2 lines:", b)
print("OK   no comment block over 2 lines in specs/tools" if not bad else f"FAIL {len(bad)} comment block(s) - trim to a one-line label")
sys.exit(1 if bad else 0)
PY

echo "== model-rank benchmark re-read freshness =="
python3 - <<'PY' || FAIL=1
import datetime, re, sys
dates = [datetime.date.fromisoformat(d) for d in re.findall(r"re-read (\d{4}-\d{2}-\d{2})", open("tools/model-rank.txt").read())]
if not dates:
    print("FAIL no dated leader re-read line in tools/model-rank.txt")
    sys.exit(1)
age = (datetime.date.today() - max(dates)).days
if age > 45:
    print(f"FAIL newest model re-read is {age}d old (>45d) - websearch live benchmarks and re-rank")
    sys.exit(1)
print(f"OK   model re-read {max(dates)} ({age}d old)")
PY

echo "== skills parity =="
bash tools/check-skills.sh || FAIL=1

echo "== no bare pkg-dir paths (packages/ restructure guard) =="
python3 - <<'PY' || FAIL=1
import glob, re, sys
pats = [r'"\$pkg/\$pkg\.(spec|dsc)"', r'ls "\$pkg"/', r'for pkg_dir in \*/', r'for rules in \*/debian\.rules', r'(?<!\.\./)\.\./tools/upstream-guard\.sh']
bad = []
for f in sorted(glob.glob("tools/*.sh") + glob.glob("tools/*.py") + glob.glob(".github/workflows/*.yml") + glob.glob("packages/*/update.sh")):
    for i, l in enumerate(open(f, errors="ignore"), 1):
        if any(re.search(p, l) for p in pats):
            bad.append(f"{f}:{i}: {l.strip()}")
        if f.startswith(".github/") and re.search(r'split\("/"\)\[0\]', l):
            bad.append(f"{f}:{i}: {l.strip()}")
for b in bad:
    print("FAIL bare pkg-dir path:", b)
print("OK   no bare pkg-dir paths in tools/workflows/updaters" if not bad else "FAIL bare pkg-dir path(s)")
sys.exit(1 if bad else 0)
PY

echo "== update.sh sourced paths resolve =="
python3 - <<'PY' || FAIL=1
import glob, os, re, sys
bad = []
for f in sorted(glob.glob("packages/*/update.sh")):
    pkg = os.path.dirname(f)
    for m in re.finditer(r'(?:\.\s+|source\s+)"?((?:\.\./)+[A-Za-z0-9_./-]+)', open(f, errors="ignore").read()):
        if not os.path.exists(os.path.normpath(os.path.join(pkg, m.group(1)))):
            bad.append(f"{f}: {m.group(1)}")
for b in bad:
    print("FAIL unresolved sourced path:", b)
print(f"OK   {len(glob.glob('packages/*/update.sh'))} update.sh sourced paths resolve" if not bad else "FAIL unresolved sourced path(s)")
sys.exit(1 if bad else 0)
PY

echo "== update.sh literal /tmp paths =="
python3 - <<'PY' || FAIL=1
import glob, re, sys
bad = []
for f in sorted(glob.glob("packages/*/update.sh")):
    for i, l in enumerate(open(f, errors="ignore"), 1):
        if re.search(r'/tmp/[A-Za-z0-9._${}-]', l):
            bad.append(f"{f}:{i}: {l.strip()}")
for b in bad:
    print("FAIL fixed /tmp path in updater:", b)
print("OK   no fixed /tmp paths in updaters" if not bad else "FAIL fixed /tmp path(s)")
sys.exit(1 if bad else 0)
PY

echo "== pipefail grep -q guard =="
python3 - <<'PY' || FAIL=1
import glob, re, sys
bad = []
for f in sorted(glob.glob("tools/*.sh")):
    txt = open(f, errors="ignore").read()
    if "pipefail" not in txt:
        continue
    for i, l in enumerate(txt.splitlines(), 1):
        if re.search(r'\b(printf|echo)\b[^#\n]*\|\s*grep\b[^\n]*-[A-Za-z]*q', l):
            bad.append(f"{f}:{i}: {l.strip()}")
for b in bad:
    print("FAIL pipefail grep -q pipeline can SIGPIPE:", b)
print("OK   no pipefail grep -q pipelines in tools" if not bad else "FAIL pipefail grep -q pipeline(s)")
sys.exit(1 if bad else 0)
PY

echo "== deb harnesses use armored repo key without gnupg =="
python3 - <<'PY' || FAIL=1
import sys
files = [".github/workflows/verify-install.yml", "tools/fresh-verify.sh",
         "tools/install-sweep.sh", "tools/pikaos-compat.sh", "tools/desktop-audit.sh",
         "README.md"]
bad = []
for f in files:
    txt = open(f, errors="ignore").read()
    for i, l in enumerate(txt.splitlines(), 1):
        if "gnupg" in l or "gpg --dearmor" in l or "obs-nexus.gpg" in l:
            bad.append(f"{f}:{i}: {l.strip()}")
    if "-signed-by=/etc/apt/keyrings/obs-nexus.asc" not in txt and "signed-by=/etc/apt/keyrings/obs-nexus.asc" not in txt:
        bad.append(f"{f}: no signed-by armored key reference")
for b in bad:
    print("FAIL deb key harness:", b)
print("OK   deb harnesses install without gnupg (gnupg/dirmngr sid transition safe)" if not bad else "FAIL deb key harness(es)")
sys.exit(1 if bad else 0)
PY

echo "== teardown sweep resolves updater URLs and OSV EVR =="
python3 - <<'PY' || FAIL=1
import importlib.util, pathlib, re, sys
spec = importlib.util.spec_from_file_location("ts", "tools/teardown-sweep.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
bad = []
if m.pkg_update_sh("fluxer") != pathlib.Path("packages/fluxer/update.sh"):
    bad.append("pkg_update_sh misses packages/<pkg>/update.sh from repo root")
fluxer_sh = pathlib.Path("packages/fluxer/update.sh").read_text(errors="ignore")
m_url = re.search(r'^API_URL="([^"]+)"', fluxer_sh, re.M)
if not m_url or m.channel_url_for_pkg("fluxer") != m_url.group(1):
    bad.append("channel_url_for_pkg missed fluxer updater API_URL")
resolved = m.resolve_opensuse_urls("fluxer", "x", [(None, "fluxer.rpm", "sha")])
if not resolved or resolved[0][0] != (m_url.group(1) if m_url else "?"):
    bad.append("resolve_opensuse_urls did not resolve bare fluxer.rpm via update.sh")
gspec = pathlib.Path("packages/ghostty/ghostty.spec").read_text(errors="ignore")
gv = re.search(r"^Version:\s*(\S+)", gspec, re.M)
gr = re.search(r"^Release:\s*(\d+)\s*$", gspec, re.M)
if gv and gr and m.osv_evr("ghostty", gv.group(1)) != "%s-%s.1" % (gv.group(1), gr.group(1)):
    bad.append("osv_evr does not append OBS .1 to spec Release")
for b in bad:
    print("FAIL teardown sweep:", b)
print("OK   teardown sweep resolves bare Source0 via update.sh and OSV EVR includes Release" if not bad else "FAIL teardown sweep guards")
sys.exit(1 if bad else 0)
PY

echo "== deb probes refresh base runtime =="
python3 - <<'PY' || FAIL=1
import re, sys
bad = []
for f in ("tools/install-sweep.sh", "tools/fresh-verify.sh"):
    txt = open(f, errors="ignore").read()
    if not re.search(r'apt-get[^\n]*install[^\n]*libc6', txt):
        bad.append(f"{f}: deb probe does not upgrade base libc6")
for b in bad:
    print("FAIL base runtime refresh missing:", b)
print("OK   deb probes upgrade base libc6 to current repo" if not bad else "FAIL base runtime refresh missing")
sys.exit(1 if bad else 0)
PY

if [ "$FAIL" -ne 0 ]; then
  echo "FRESH-INSTALL CHECK FAILED"
  exit 1
fi
echo "FRESH-INSTALL CHECK PASSED"
