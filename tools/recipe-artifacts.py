#!/usr/bin/env python3
"""List the artifact filenames a package recipe actually references. Stdlib only."""
import glob
import os
import re
import sys
import tempfile

ART = (".tar.gz", ".tar.xz", ".tar.bz2", ".tar.zst", ".tgz", ".appimage", ".deb", ".rpm", ".zip")


def is_artifact(name):
    return name.lower().endswith(ART)


def macros(text):
    m = {}
    for hit in re.finditer(r"^%(?:global|define)\s+(\w+)\s+(\S+)", text, re.M):
        m.setdefault(hit.group(1), hit.group(2))
    for key, pat in (("name", r"^Name:\s*(\S+)"), ("version", r"^Version:\s*(\S+)")):
        hit = re.search(pat, text, re.M)
        if hit:
            m.setdefault(key, hit.group(1))
    return m


def expand(value, mac):
    cur = os.path.basename(value.split("?")[0])
    for _ in range(5):
        new = re.sub(r"%\{(\w+)\}", lambda mm: mac.get(mm.group(1), mm.group(0)), cur)
        if new == cur:
            break
        cur = new
    return cur


def referenced(pkg):
    keep = set()
    for dsc in glob.glob(os.path.join(pkg, "*.dsc")):
        hit = re.search(r"^Debtransform-Tar:\s*(\S+)", open(dsc, errors="replace").read(), re.M)
        if hit and is_artifact(hit.group(1)):
            keep.add(hit.group(1))
    for svc in glob.glob(os.path.join(pkg, "_service")):
        text = open(svc, errors="replace").read()
        for hit in re.finditer(r'<param\s+name="filename">\s*([^<]+?)\s*</param>', text):
            if is_artifact(hit.group(1)):
                keep.add(hit.group(1))
    for spec in glob.glob(os.path.join(pkg, "*.spec")):
        text = open(spec, errors="replace").read()
        mac = macros(text)
        for hit in re.finditer(r"^Source\d*:\s*(\S+)", text, re.M):
            name = expand(hit.group(1), mac)
            if "%" not in name and is_artifact(name):
                keep.add(name)
    return keep


def selftest():
    with tempfile.TemporaryDirectory() as tmp:
        pkg = os.path.join(tmp, "demo")
        os.makedirs(pkg)
        open(os.path.join(pkg, "demo.spec"), "w").write(
            "%global srcver 1.2.3\nName: demo\nVersion: %{srcver}\n"
            "Source0: https://example.invalid/demo-%{srcver}.tar.gz\nSource1: helper.bin\n")
        open(os.path.join(pkg, "demo.dsc"), "w").write(
            "Format: 3.0 (quilt)\nDebtransform-Tar: demo-debian-1.2.3.tar.gz\n")
        open(os.path.join(pkg, "_service"), "w").write(
            '<services><service name="download_files"><param name="filename">vendor.tar.zst</param></service></services>\n')
        got = referenced(pkg)
        want = {"demo-1.2.3.tar.gz", "demo-debian-1.2.3.tar.gz", "vendor.tar.zst"}
        ok = got == want
        print(f"selftest: referenced={'PASS' if ok else 'FAIL'} got={sorted(got)}")
        return 0 if ok else 1


def main():
    args = sys.argv[1:]
    if args == ["--selftest"]:
        return selftest()
    if not args:
        print("usage: recipe-artifacts.py <pkg> [...] | --selftest", file=sys.stderr)
        return 2
    rc = 0
    for pkg in args:
        if not os.path.isdir(pkg):
            print(f"recipe-artifacts: {pkg} no such directory", file=sys.stderr)
            rc = 1
            continue
        for name in sorted(referenced(pkg)):
            print(name)
    return rc


if __name__ == "__main__":
    sys.exit(main())
