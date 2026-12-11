#!/usr/bin/env python3
"""Verify that OBS holds the exact bytes this repo uploaded. Stdlib only."""
import hashlib
import os
import subprocess
import sys
import xml.etree.ElementTree as ET

API = "https://api.opensuse.org/source/home:ackerman"
UA = "obs-nexus-receipt/1.0 (+https://github.com/Ackerman-00/obs-nexus; issue tracker: https://github.com/Ackerman-00/obs-nexus/issues)"


def fetch(pkg):
    cmd = ["curl", "-sS", "--max-time", "60", "-A", UA, "-w", "\n%{http_code}",
           "-u", f"{os.environ.get('OBS_USER','')}:{os.environ.get('OBS_PASS','')}",
           f"{API}/{pkg}?cmd=getsourcedetails"]
    r = subprocess.run(cmd, capture_output=True, text=True)
    body, _, code = r.stdout.rpartition("\n")
    try:
        return int(code), body
    except ValueError:
        return 0, body


def local_md5(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def compare(pkg, remote, local):
    """remote maps name -> (md5, size); local maps name -> (md5, size)."""
    bad = []
    for name, (lmd5, lsize) in sorted(local.items()):
        if name not in remote:
            bad.append(f"missing-on-obs {name}")
            continue
        rmd5, rsize = remote[name]
        if lmd5 != rmd5 or lsize != rsize:
            bad.append(f"md5-mismatch {name} local={lmd5}/{lsize} obs={rmd5}/{rsize}")
    return bad


def local_files(pkg):
    out = {}
    for name in sorted(os.listdir(pkg)):
        if name == "update.sh":
            continue
        path = os.path.join(pkg, name)
        if not os.path.isfile(path):
            continue
        out[name] = (local_md5(path), os.path.getsize(path))
    return out


def parse(body):
    root = ET.fromstring(body)
    remote = {}
    for e in root.findall("entry"):
        name = e.get("name", "")
        if name:
            remote[name] = (e.get("md5", ""), int(e.get("size", "0") or 0))
    return remote


def check(pkg, only=None):
    code, body = fetch(os.path.basename(os.path.normpath(pkg)))
    if code == 401:
        print(f"obs-receipt: {pkg} UNVERIFIED HTTP 401 (no credentials)")
        return 2
    if code != 200:
        print(f"obs-receipt: {pkg} UNVERIFIED HTTP {code}")
        return 2
    try:
        remote = parse(body)
    except ET.ParseError:
        print(f"obs-receipt: {pkg} UNVERIFIED unparsable source list")
        return 2
    local = local_files(pkg)
    if only is not None:
        local = {k: v for k, v in local.items() if k in only}
    bad = compare(pkg, remote, local)
    if bad:
        for b in bad:
            print(f"obs-receipt: {pkg} DEFECT {b}")
        return 1
    print(f"obs-receipt: {pkg} PASS {len(local)} files md5+size match OBS")
    return 0


def selftest():
    remote = {"a": ("aaa", 3), "b": ("bbb", 4)}
    good = {"a": ("aaa", 3), "b": ("bbb", 4)}
    bad = {"a": ("aaa", 3), "b": ("ccc", 4)}
    missing = {"a": ("aaa", 3), "c": ("ccc", 5)}
    ok = not compare("x", remote, good)
    neg1 = bool(compare("x", remote, bad))
    neg2 = bool(compare("x", remote, missing))
    print(f"selftest: positive={'PASS' if ok else 'FAIL'} md5-negative={neg1} missing-negative={neg2}")
    return 0 if ok and neg1 and neg2 else 1


def main():
    raw = sys.argv[1:]
    if raw == ["--selftest"]:
        return selftest()
    only = None
    pkgs = []
    i = 0
    while i < len(raw):
        if raw[i] == "--only" and i + 1 < len(raw):
            only = set(raw[i + 1].split())
            i += 2
            continue
        pkgs.append(raw[i])
        i += 1
    if not pkgs:
        print("usage: obs-receipt.py <pkg> [pkg ...] [--only 'a b'] | --selftest", file=sys.stderr)
        return 2
    rc = 0
    for pkg in pkgs:
        if not os.path.isdir(pkg):
            print(f"obs-receipt: {pkg} DEFECT no such directory")
            rc = 1
            continue
        r = check(pkg, only)
        if r == 1:
            rc = 1
        elif r == 2 and rc == 0:
            rc = 2
    return rc


if __name__ == "__main__":
    sys.exit(main())
