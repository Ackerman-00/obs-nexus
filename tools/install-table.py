#!/usr/bin/env python3
"""Turn install-sweep rows into the relay install-test table, FAIL cells intact."""
import argparse
import glob
import os
import re
import sys
import tempfile

TARGETS = ("tumbleweed", "testing", "sid")
COLS = {
    "tumbleweed": "zypper install test (TW)",
    "testing": "deb install test (Testing)",
    "sid": "deb install test (Sid)",
}


def parse_rows(text):
    rows = {}
    for line in text.splitlines():
        line = line.strip()
        if not line.startswith("|"):
            continue
        cells = [c.strip() for c in line.strip("|").split("|")]
        if len(cells) != 3:
            continue
        pkg, target, verdict = cells
        if pkg == "package" or target not in TARGETS:
            continue
        if verdict not in ("PASS", "FAIL", "BEHIND", "HARNESS", "EXTERNAL"):
            continue
        rows.setdefault(pkg, {})[target] = verdict
    return rows


def log_facts(path):
    """markers/stamp_bad/ldd_missing/smoke_rc as observed by the probe."""
    facts = {}
    try:
        text = open(path, encoding="utf-8", errors="replace").read()
    except OSError:
        return facts
    for key in ("markers", "stamp_bad", "ldd_missing", "smoke_rc"):
        m = re.search(r"^%s=(\d+)$" % key, text, re.M)
        if m:
            facts[key] = int(m.group(1))
    return facts


def status_of(verdicts, facts, has_dsc=True):
    vals = list(verdicts.values())
    if "BEHIND" in vals:
        return "broken-(published-index-behind)"
    if "FAIL" in vals:
        return "broken-(install)"
    if "EXTERNAL" in vals:
        return "external-(distro-dep)"
    if "HARNESS" in vals:
        return "harness-flake-not-a-package-verdict"
    if facts.get("smoke_rc", 0) != 0:
        return "broken-(smoke)"
    if facts.get("ldd_missing", 0) != 0:
        return "broken-(ldd)"
    if not has_dsc and vals and all(v == "PASS" for v in vals):
        return "rpm-only"
    if len(vals) == len(TARGETS):
        return "installable"
    return "installable-partial"


def table(rows, logdir):
    out = ["| package | OBS build | zypper install test (TW) | deb install test (Testing) | deb install test (Sid) | smoke test | status |",
           "| --- | --- | --- | --- | --- | --- | --- |"]
    counts = {"PASS": 0, "FAIL": 0, "BEHIND": 0, "HARNESS": 0, "EXTERNAL": 0}
    for pkg in sorted(rows):
        v = rows[pkg]
        for val in v.values():
            counts[val] = counts.get(val, 0) + 1
        facts = log_facts(os.path.join(logdir, pkg + "-tumbleweed.log"))
        if not facts:
            smoke = "not-run"
        elif "smoke_rc" not in facts:
            smoke = "skipped-(files-only)"
        else:
            smoke = "PASS" if facts["smoke_rc"] == 0 else "FAIL"
        cells = [v.get(t, "not-run") for t in TARGETS]
        cells = ["broken-(behind)" if c == "BEHIND" else c for c in cells]
        has_dsc = os.path.exists(os.path.join(pkg, pkg + ".dsc")) or os.path.exists(os.path.join("packages", pkg, pkg + ".dsc"))
        if not has_dsc:
            cells[1] = cells[2] = "n/a"
        out.append("| %s | succeeded | %s | %s | %s | %s | %s |"
                   % (pkg, cells[0], cells[1], cells[2], smoke,
                      status_of(v, facts, has_dsc)))
    return out, counts


def selftest():
    ok = True
    sample = "| alpha | tumbleweed | PASS |\n| alpha | testing | PASS |\n| alpha | sid | FAIL |\n"
    rows = parse_rows(sample)
    t, counts = table(rows, "/nonexistent")
    if counts["FAIL"] != 1 or "broken-(install)" not in t[-1]:
        print("FAIL: FAIL cell not propagated"); ok = False
    rows2 = parse_rows("| beta | tumbleweed | PASS |\n| beta | testing | HARNESS |\n")
    t2, _ = table(rows2, "/nonexistent")
    if "harness-flake-not-a-package-verdict" not in t2[-1]:
        print("FAIL: HARNESS not surfaced"); ok = False
    if "not-run" not in t2[-1]:
        print("FAIL: missing target not marked"); ok = False
    rowsb = parse_rows("| delta | tumbleweed | PASS |\n| delta | testing | BEHIND |\n| delta | sid | BEHIND |\n")
    with tempfile.TemporaryDirectory() as btmp:
        os.makedirs(os.path.join(btmp, "delta"), exist_ok=True)
        open(os.path.join(btmp, "delta", "delta.dsc"), "w").close()
        cwd = os.getcwd()
        os.chdir(btmp)
        try:
            tb, cb = table(rowsb, btmp)
        finally:
            os.chdir(cwd)
    if cb["BEHIND"] != 2 or tb[-1].count("broken-(behind)") != 2 or "broken-(published-index-behind)" not in tb[-1]:
        print("FAIL: BEHIND stale index not surfaced as broken"); ok = False
    rows3 = parse_rows("| gamma | tumbleweed | PASS |\n| gamma | testing | PASS |\n| gamma | sid | EXTERNAL |\n")
    with tempfile.TemporaryDirectory() as gtmp:
        os.makedirs(os.path.join(gtmp, "gamma"), exist_ok=True)
        open(os.path.join(gtmp, "gamma", "gamma.dsc"), "w").close()
        cwd = os.getcwd()
        os.chdir(gtmp)
        try:
            t3, c3 = table(rows3, gtmp)
        finally:
            os.chdir(cwd)
    if "| EXTERNAL |" not in t3[-1] or "external-(distro-dep)" not in t3[-1] or c3["EXTERNAL"] != 1:
        print("FAIL: EXTERNAL cell not surfaced"); ok = False
    if status_of({"sid": "EXTERNAL"}, {}) == status_of({"sid": "FAIL"}, {}):
        print("FAIL: EXTERNAL and FAIL collapse to one status"); ok = False
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "table.md")
        write_table(path, rows, tmp)
        text = open(path, encoding="utf-8").read()
        if not text.startswith("# Install-Test Matrix (1 packages") or "| alpha | succeeded |" not in text:
            print("FAIL: --write output incomplete"); ok = False
        relay = os.path.join(tmp, "relay.md")
        with open(relay, "w", encoding="utf-8") as fh:
            fh.write("run_id: 1\n\n## Install-test table\n\nold row\n\n## Next\n\ntail\n")
        splice_relay(relay, rows, tmp)
        splice_relay(relay, rows, tmp)
        rtext = open(relay, encoding="utf-8").read()
        if rtext.count("| alpha | succeeded |") != 1 or "## Next" not in rtext or "old row" in rtext:
            print("FAIL: relay splice not idempotent or lost trailing section"); ok = False
        relay2 = os.path.join(tmp, "relay2.md")
        with open(relay2, "w", encoding="utf-8") as fh:
            fh.write("run_id: 2\n\n## Notes\n\nbody\n")
        splice_relay(relay2, rows, tmp)
        if "| alpha | succeeded |" not in open(relay2, encoding="utf-8").read():
            print("FAIL: relay table not appended when heading is absent"); ok = False
    print("install-table selftest:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


def write_table(path, rows, logdir):
    lines, _ = table(rows, logdir)
    body = "\n".join(lines) + "\n"
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("# Install-Test Matrix (%d packages, 3 targets)\n\n" % len(rows))
        fh.write(body)


RELAY_HEADING = "## Install-test table"


def splice_relay(path, rows, logdir):
    """Replace or append the relay install-test section; the verifier reads the relay."""
    lines, _ = table(rows, logdir)
    block = [RELAY_HEADING, ""] + lines + [""]
    try:
        text = open(path, encoding="utf-8", errors="replace").read()
    except OSError:
        text = ""
    out, inside, placed = [], False, False
    for line in text.splitlines():
        if line.strip() == RELAY_HEADING:
            if not placed:
                out.extend(block)
                placed = True
            inside = True
            continue
        if inside and line.startswith("## "):
            inside = False
        if not inside:
            out.append(line)
    if not placed:
        out.extend(block)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(out).rstrip() + "\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rows", default="/tmp/opencode/install-sweep/rows.txt")
    ap.add_argument("--logs", default="/tmp/opencode/install-sweep")
    ap.add_argument("--write", default="", help="write the markdown table to this path")
    ap.add_argument("--relay", default="", help="splice the table into this relay file")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    if not os.path.exists(args.rows):
        print("no rows file:", args.rows, file=sys.stderr)
        return 2
    rows = parse_rows(open(args.rows, encoding="utf-8", errors="replace").read())
    if args.write:
        write_table(args.write, rows, args.logs)
    if args.relay:
        splice_relay(args.relay, rows, args.logs)
    lines, counts = table(rows, args.logs)
    print("\n".join(lines))
    print("install-table: %d packages, %d PASS, %d FAIL, %d BEHIND, %d HARNESS, %d EXTERNAL"
          % (len(rows), counts["PASS"], counts["FAIL"], counts["BEHIND"],
             counts["HARNESS"], counts["EXTERNAL"]))
    return 1 if (counts["FAIL"] or counts["BEHIND"]) else 0


if __name__ == "__main__":
    sys.exit(main())
