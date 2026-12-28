#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
FAIL=0

echo "== YAML parse =="
python3 - <<'PY' || FAIL=1
import glob, sys, yaml
for f in sorted(glob.glob(".github/workflows/*.yml")):
    try:
        yaml.safe_load(open(f))
        print(f"OK   {f}")
    except Exception as e:
        print(f"FAIL {f}: {e}")
        sys.exit(1)
PY

echo "== actionlint =="
AL_VERSION=1.7.12
AL_SHA256=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
al=$(command -v actionlint 2>/dev/null)
[ -n "$al" ] || { [ -x /tmp/opencode/actionlint ] && al=/tmp/opencode/actionlint; }
if [ -z "$al" ]; then
  mkdir -p /tmp/opencode
  url="https://github.com/rhysd/actionlint/releases/download/v${AL_VERSION}/actionlint_${AL_VERSION}_linux_amd64.tar.gz"
  if curl -fsSL --max-time 60 "$url" -o /tmp/opencode/actionlint.tgz \
    && echo "$AL_SHA256  /tmp/opencode/actionlint.tgz" | sha256sum -c --status \
    && tar -xzf /tmp/opencode/actionlint.tgz -C /tmp/opencode actionlint; then
    al=/tmp/opencode/actionlint
  fi
fi
if [ -n "$al" ]; then
  "$al" -shellcheck= -no-color .github/workflows/*.yml && echo "OK   actionlint clean" || FAIL=1
else
  echo "FAIL actionlint unavailable and its download failed - cannot prove workflow validity"
  FAIL=1
fi

echo "== prompt sync =="
python3 - <<'PY' || FAIL=1
import pathlib, sys, yaml
doc = yaml.safe_load(open(".github/workflows/opencode-schedule.yml"))
prompt = None
for step in doc["jobs"]["opencode"]["steps"]:
    env = step.get("env") or {}
    if "PROMPT" in env:
        prompt = env["PROMPT"]
standalone = pathlib.Path("tools/sweep-prompt.md").read_text()
if prompt is None:
    print("FAIL: no PROMPT found in opencode-schedule.yml")
    sys.exit(1)
if prompt.strip() != standalone.strip():
    print("FAIL: embedded PROMPT differs from tools/sweep-prompt.md - sync them")
    sys.exit(1)
print("OK   embedded PROMPT == tools/sweep-prompt.md")
PY

echo "== history depth =="
python3 - <<'PY' || FAIL=1
import sys, yaml

def deep_history(doc):
    for job in (doc.get("jobs") or {}).values():
        for step in job.get("steps") or []:
            if str(step.get("uses", "")).startswith("actions/checkout"):
                if int((step.get("with") or {}).get("fetch-depth", 1)) == 0:
                    return True
    return False

fixture_ok = {"jobs": {"a": {"steps": [{"uses": "actions/checkout@v7.0.1", "with": {"fetch-depth": 0}}]}}}
fixture_bad = {"jobs": {"a": {"steps": [{"uses": "actions/checkout@v7.0.1"}]}}}
if not deep_history(fixture_ok) or deep_history(fixture_bad):
    print("FAIL history-depth detector self-test")
    sys.exit(1)

bad = [f for f in (".github/workflows/opencode-schedule.yml", ".github/workflows/opencode.yml")
       if not deep_history(yaml.safe_load(open(f)))]
if bad:
    print(f"FAIL {', '.join(bad)}: agent checkout needs fetch-depth: 0 (git log is the no-churn guard)")
    sys.exit(1)
print("OK   agent checkouts carry full history (fetch-depth: 0)")
PY

echo "== permission scopes =="
python3 tools/workflow-valid.py .github/workflows/*.yml || FAIL=1

echo "== commit identity =="
python3 - <<'PY' || FAIL=1
import glob, re, sys
allowed = {"name": "opencode-agent[bot]",
           "email": "41898282+opencode-agent[bot]@users.noreply.github.com"}
pat = re.compile(r"git config\s+(?:--global\s+)?user\.(name|email)\s+(?:\"([^\"]*)\"|'([^']*)'|(\S+))")
bad = []
for f in sorted(glob.glob(".github/workflows/*.yml")):
    for i, line in enumerate(open(f), 1):
        m = pat.search(line)
        if not m:
            continue
        val = next(g for g in m.groups()[1:] if g is not None)
        if val != allowed[m.group(1)]:
            bad.append(f"{f}:{i} {m.group(1)}={val}")
if bad:
    print("FAIL non-canonical commit identity: " + "; ".join(bad))
    sys.exit(1)
print("OK   workflow git identities use opencode-agent[bot]")
PY

echo "== keyless opencode auth =="
# No stored credential to expire: a stale OPENCODE_AUTH_JSON hard-fails every
# free model with "Reconnect OpenCode Console to continue" (fedora-nexus, 2026-12-09).
if grep -rnE 'secrets\.OPENCODE_AUTH_JSON|opencode auth import' .github/workflows/; then
  echo "FAIL workflows must run keyless - no OPENCODE_AUTH_JSON import"
  FAIL=1
else
  echo "OK   no opencode credential import"
fi

echo "== docker refs float (latest/distro tags only, never pinned) =="
if grep -rnE "(archlinux|opensuse/tumbleweed|debian|nixos/nix|nixpkgs/nix[a-z-]*):[0-9]|@sha256:" .github/workflows/ AGENTS.md tools/*.sh 2>/dev/null | grep -vE "tools/(check-workflows|check-fresh-install)\.sh"; then
  echo "FAIL pinned docker image ref found - use a floating latest/distro tag"
  FAIL=1
else
  echo "OK   no pinned docker refs"
fi

echo "== verify-install superseded refresh =="
python3 - <<'PY' || FAIL=1
import sys
s = open(".github/workflows/verify-install.yml").read()
blocks = s.split("for wait in $(seq 1 240); do")
if len(blocks) != 3:
    print(f"FAIL expected 2 wait loops in verify-install.yml, got {len(blocks) - 1}")
    sys.exit(1)
for i, b in enumerate(blocks[1:], 1):
    if "git fetch" not in b[:600]:
        print(f"FAIL wait loop {i} does not refresh origin/main inside the loop - superseded runs hang")
        sys.exit(1)
if s.count("--build-state") != 2:
    print(f"FAIL verify-install wait steps must defer in-flight OBS builds via --build-state, got {s.count('--build-state')}")
    sys.exit(1)
if "secrets.OBS_USER" not in s or "secrets.OBS_PASS" not in s:
    print("FAIL verify-install wait steps need OBS credentials to read build state")
    sys.exit(1)
print("OK   both wait loops refresh origin/main and defer in-flight OBS builds")
PY

echo "== gate-verifier drift =="
python3 tools/contract-drift.py || FAIL=1

echo "== argv size guard =="
python3 tools/argv-guard.py || FAIL=1

echo "== evidence contract self-test =="
bash tools/test-verifier.sh || FAIL=1

echo "== fleet invariant self-test =="
python3 tools/fleet-invariants.py --self-test || FAIL=1

echo "== hunt-obs self-test =="
python3 tools/hunt-obs.py --selftest || FAIL=1

echo "== distro collision self-test =="
python3 tools/distro-collision-check.py --self-test || FAIL=1

echo "== teardown sweep self-test =="
python3 tools/teardown-sweep.py --selftest || FAIL=1

if [ "$FAIL" -ne 0 ]; then
  echo "WORKFLOW VALIDATION FAILED - do not push"
  exit 1
fi
echo "WORKFLOW VALIDATION PASSED"
