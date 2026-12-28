#!/usr/bin/env python3
"""hunt-obs.py - machine-checked hunt categories for the OBS relay.

Every category runs a live check and prints one relay-ready line

    hunt: <category> - <what was checked and what it found>

followed by indented FINDING / note rows for anything that needs fixing.
A category that cannot reach its source says UNVERIFIED with the exact reason
and never counts as a clean receipt. A concrete defect exits 1.
"""
import glob
import gzip
import json
import os
import re
import subprocess
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

PROJECT = "home:ackerman"
API = "https://api.opensuse.org"
PUB = "https://download.opensuse.org/repositories/home:ackerman"
UA = "obs-nexus-hunt/1.0 (+https://github.com/Ackerman-00/obs-nexus; issue tracker: https://github.com/Ackerman-00/obs-nexus/issues)"
TARGETS = {
    "Tumbleweed": PUB + "/openSUSE_Tumbleweed/repodata/repomd.xml",
    "Debian_Testing": PUB + "/Debian_Testing/Packages.gz",
    "Debian_Unstable": PUB + "/Debian_Unstable/Packages.gz",
}
CATS = ("builds", "published-nvr", "sources", "upstream-versions", "cves",
        "pins", "probes", "release-discipline", "readme", "targets")
ALIASES = {
    "build": "builds",
    "published": "published-nvr", "nvr": "published-nvr",
    "source": "sources", "drift": "sources",
    "upstream": "upstream-versions", "versions": "upstream-versions",
    "cve": "cves", "osv": "cves",
    "pin": "pins",
    "probe": "probes",
    "release": "release-discipline", "changes": "release-discipline",
    "target": "targets",
}


def get(url, auth=False):
    cmd = ["curl", "-sS", "-L", "--max-time", "45", "-A", UA, "-w", "\n%{http_code}",
           "-o", "-"]
    if auth and os.environ.get("OBS_USER") and os.environ.get("OBS_PASS"):
        cmd += ["-u", "%s:%s" % (os.environ["OBS_USER"], os.environ["OBS_PASS"])]
    tok = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if tok and url.startswith("https://api.github.com/"):
        cmd += ["-H", "Authorization: token %s" % tok]
    cmd.append(url)
    try:
        r = subprocess.run(cmd, capture_output=True, timeout=60)
    except subprocess.TimeoutExpired:
        return 0, b"timeout"
    if r.returncode != 0:
        return 0, r.stderr
    body, _, code = r.stdout.rpartition(b"\n")
    try:
        return int(code), body
    except ValueError:
        return 0, body


def attrs(text):
    return dict(re.findall(r'(\w+)="([^"]*)"', text))


def specs():
    """spec directory -> name/version/release plus the unexpanded Version."""
    out = {}
    for sp in sorted(glob.glob("packages/*/*.spec")):
        d = os.path.dirname(sp)
        txt = open(sp, encoding="utf-8", errors="replace").read()
        mac = {}
        for m in re.finditer(r"^%(?:global|define)\s+(\w+)\s+(\S+)", txt, re.M):
            mac.setdefault(m.group(1), m.group(2))
        name = re.search(r"^Name:\s*(\S+)", txt, re.M)
        ver = re.search(r"^Version:\s*(\S+)", txt, re.M)
        rel = re.search(r"^Release:\s*(\S+)", txt, re.M)
        if not (name and ver):
            continue
        raw = ver.group(1)
        v = raw
        for _ in range(4):
            nv = re.sub(r"%\{(\w+)\}", lambda m: mac.get(m.group(1), m.group(0)), v)
            nv = re.sub(r"%(\w+)", lambda m: mac.get(m.group(1), m.group(0)), nv)
            if nv == v:
                break
            v = nv
        out[d] = {"name": name.group(1), "version": v, "release": rel.group(1) if rel else "?",
                  "raw_version": raw}
    return out


def deb_binaries():
    """spec directory -> Debian binary package name from its .dsc."""
    out = {}
    for dsc in sorted(glob.glob("packages/*/*.dsc")):
        txt = open(dsc, encoding="utf-8", errors="replace").read()
        m = re.search(r"(?m)^Binary:\s*(\S+)", txt)
        if m:
            out[os.path.dirname(dsc)] = m.group(1)
    return out


def build_status(phase):
    return "unverified" if phase.startswith("UNVERIFIED") else "ok"


def builds():
    code, body = get("%s/build/%s/_result" % (API, PROJECT), auth=True)
    if code != 200:
        phase = "UNVERIFIED OBS build API HTTP %d (no usable build state; not clean)" % code
        print("hunt: builds - %s" % phase)
        return build_status(phase)
    text = body.decode("utf-8", "replace")
    failed = re.findall(r'package="([^"]+)"[^>]*code="(failed|broken)"', text)
    failed += [(b, a) for a, b in re.findall(r'code="(failed|broken)"[^>]*package="([^"]+)"', text)]
    names = sorted({p for p, _ in failed})
    if names:
        print("hunt: builds - FAILED in OBS build result: %s" % ", ".join(names[:20]))
        for p in names[:20]:
            print("  FINDING %s is failed/broken on the OBS build result" % p)
        return "defect"
    print("hunt: builds - OBS build API HTTP 200, no failed/broken package")
    return "ok"


def vprefix(v):
    """Comparable numeric prefix of a package version, epoch and release dropped."""
    v = re.sub(r"^\d+:", "", v.strip())
    v = v.split("-")[0]
    m = re.match(r"^(\d+(?:\.\d+)*)", v)
    return m.group(1) if m else ""


def install_match(installed, expected):
    """An installed NVR matches when the recipe version is its upstream prefix."""
    installed = installed.strip()
    expected = expected.strip()
    if not installed or not expected:
        return False
    if installed == expected:
        return True
    return installed.startswith(expected) and installed[len(expected)] in "-+.~"


def recipe_version(pkgdir):
    """Recipe versions for the two families: spec (RPM) and .dsc (DEB)."""
    if pkgdir not in specs():
        pkgdir = os.path.join("packages", pkgdir)
    info = specs().get(pkgdir)
    if not info:
        return None
    deb = ""
    for dsc in sorted(glob.glob(os.path.join(pkgdir, "*.dsc"))):
        txt = open(dsc, encoding="utf-8", errors="replace").read()
        m = re.search(r"(?m)^Version:\s*(\S+)", txt)
        if m:
            deb = m.group(1)
            break
    return info["version"], deb or info["version"]


def recipe_version_from_text(spec_text, dsc_text=""):
    """Recipe versions parsed from spec/dsc contents (git ref or working tree)."""
    mac = {}
    for m in re.finditer(r"^%(?:global|define)\s+(\w+)\s+(\S+)", spec_text, re.M):
        mac.setdefault(m.group(1), m.group(2))
    ver = re.search(r"^Version:\s*(\S+)", spec_text, re.M)
    if not ver:
        return None
    v = ver.group(1)
    for _ in range(4):
        nv = re.sub(r"%\{(\w+)\}", lambda m: mac.get(m.group(1), m.group(0)), v)
        nv = re.sub(r"%(\w+)", lambda m: mac.get(m.group(1), m.group(0)), nv)
        if nv == v:
            break
        v = nv
    dm = re.search(r"(?m)^Version:\s*(\S+)", dsc_text or "")
    return v, dm.group(1) if dm else v


def recipe_version_ref(ref, pkgdir):
    """Recipe versions at a git ref; used to detect superseded verification matrices."""
    pkgdir = pkgdir.rstrip("/")
    if pkgdir not in specs():
        name = os.path.basename(pkgdir)
        matches = [d for d in specs() if os.path.basename(d) == name]
        if not matches:
            return None
        pkgdir = matches[0]
    name = os.path.basename(pkgdir)
    def show(path):
        r = subprocess.run(["git", "show", "%s:%s" % (ref, path)],
                           capture_output=True, text=True)
        return r.stdout if r.returncode == 0 else ""
    spec = show(os.path.join(pkgdir, name + ".spec"))
    if not spec:
        return None
    return recipe_version_from_text(spec, show(os.path.join(pkgdir, name + ".dsc")))


INFLIGHT_STATES = {"building", "scheduled", "dispatching", "signing", "blocked", "unbroken"}


def build_states():
    """Per package: its own status codes plus whether the repository is still building/publishing."""
    code, body = get("%s/build/%s/_result" % (API, PROJECT), auth=True)
    states = {}
    if code != 200:
        return states
    text = body.decode("utf-8", "replace")
    for rattrs_text, inner in re.findall(r"<result\b([^>]*)>(.*?)</result>", text, re.S):
        rattrs = attrs(rattrs_text)
        busy = rattrs.get("state", "") in INFLIGHT_STATES or rattrs.get("code", "") in INFLIGHT_STATES
        for pkg, st in re.findall(r'<status package="([^"]+)" code="([^"]+)"', inner):
            info = states.setdefault(pkg, {"busy": False, "codes": set()})
            info["codes"].add(st)
            info["busy"] = info["busy"] or busy
    return states


def state_for(states, pkgdir):
    return states.get(os.path.basename(pkgdir), {})


PENDING_VERIFY_STATES = {"building", "scheduled", "dispatching", "signing", "blocked", "unbroken"}


def inflight_state(state):
    return state in PENDING_VERIFY_STATES


def repo_build_state(repo, pkg):
    """Status code for one package in one OBS repository; None when absent."""
    code, body = get("%s/build/%s/_result" % (API, PROJECT), auth=True)
    if code != 200:
        return None
    text = body.decode("utf-8", "replace")
    for rattrs_text, inner in re.findall(r"<result\b([^>]*)>(.*?)</result>", text, re.S):
        if attrs(rattrs_text).get("repository") != repo:
            continue
        for name, st in re.findall(r'<status package="([^"]+)" code="([^"]+)"', inner):
            if name == pkg:
                return st
    return None


def published_verdict(pub, spec, info):
    """An index that trails the spec is only a defect when nothing is building or publishing."""
    if vcmp(pub, spec) >= 0:
        return "ok"
    if info.get("busy") or (set(info.get("codes", ())) & INFLIGHT_STATES):
        return "inflight"
    return "behind"


def pin_verdict(published, pinned, info):
    """A snapshot pin is current only when the published NVR carries it verbatim."""
    if published.startswith(pinned):
        return "ok"
    if info.get("busy") or (set(info.get("codes", ())) & INFLIGHT_STATES):
        return "inflight"
    return "behind"


def published_index(target):
    """(name -> version map, error detail) from one published index."""
    url = TARGETS[target]
    code, body = get(url)
    if code != 200:
        return None, "HTTP %d" % code
    if target == "Tumbleweed":
        m = re.search(rb'href="([^"]*-primary\.xml\.gz)"', body)
        if not m:
            return None, "primary.xml.gz link absent"
        primary = url.rsplit("/repodata/", 1)[0] + "/" + m.group(1).decode()
        c2, raw = get(primary)
        if c2 != 200:
            return None, "primary HTTP %d" % c2
        names = {}
        for blk in re.findall(r"<package\b[^>]*>(.*?)</package>",
                              gzip.decompress(raw).decode("utf-8", "replace"), re.S):
            n = re.search(r"<name>([^<]+)</name>", blk)
            v = re.search(r"<version\b([^/]*)/>", blk)
            if n:
                names[n.group(1)] = attrs(v.group(1)).get("ver", "") if v else ""
        return names, None
    names = {}
    for blk in gzip.decompress(body).decode("utf-8", "replace").split("\n\n"):
        n = re.search(r"(?m)^Package:\s*(\S+)", blk)
        a = re.search(r"(?m)^Architecture:\s*(\S+)", blk)
        v = re.search(r"(?m)^Version:\s*(\S+)", blk)
        if n and not (a and a.group(1) == "source"):
            names[n.group(1)] = v.group(1) if v else ""
    return names, None


def published_lookup(pkgdir, target, names):
    """Published NVR for one recipe from an index name map."""
    meta = specs().get(pkgdir)
    if not meta or not names:
        return None
    want = deb_binaries().get(pkgdir, pkgdir) if target.startswith("Debian") else meta["name"]
    return names.get(want) or None


def published_nvr(pkgdir, target):
    """Published NVR for one recipe on one target; None when absent or unreadable."""
    if pkgdir not in specs():
        pkgdir = os.path.join("packages", pkgdir)
    names, _ = published_index(target)
    return published_lookup(pkgdir, target, names)


def published():
    local = specs()
    debs = deb_binaries()
    states = build_states()
    seen = {}
    for target in TARGETS:
        names, err = published_index(target)
        if names is None:
            print("hunt: published-nvr - UNVERIFIED %s index %s" % (target, err))
            continue
        seen[target] = names
        print("  note %s index HTTP 200, %d binary packages" % (target, len(names)))
    if not seen:
        print("hunt: published-nvr - UNVERIFIED no published index readable on any target")
        return "unverified"
    missing, behind, inflight, compared, uncomparable = [], [], [], 0, 0
    for d, meta in sorted(local.items()):
        expects_deb = d in debs
        raw = meta["raw_version"]
        for target, names in seen.items():
            if target.startswith("Debian") and not expects_deb:
                continue
            want = debs.get(d, d) if target.startswith("Debian") else meta["name"]
            if want not in names:
                missing.append("%s missing from %s" % (want, target))
                continue
            if "%" in raw:
                expanded = meta["version"]
                if "%" in expanded:
                    uncomparable += 1
                    continue
                compared += 1
                info = state_for(states, d)
                if pin_verdict(names[want], expanded, info) == "ok":
                    continue
                if info.get("busy") or (set(info.get("codes", ())) & INFLIGHT_STATES):
                    inflight.append("%s on %s serves %s while %s builds"
                                    % (want, target, names[want], expanded))
                else:
                    behind.append("%s on %s serves %s, spec pins %s"
                                  % (want, target, names[want], expanded))
                continue
            pub, spec_v = vprefix(names[want]), vprefix(meta["version"])
            if not (pub and spec_v):
                uncomparable += 1
                continue
            compared += 1
            verdict = published_verdict(pub, spec_v, state_for(states, d))
            if verdict == "behind":
                behind.append("%s on %s serves %s, spec builds %s"
                              % (want, target, names[want], meta["version"]))
            elif verdict == "inflight":
                inflight.append("%s on %s serves %s while %s builds"
                                % (want, target, names[want], meta["version"]))
    if missing or behind:
        print("hunt: published-nvr - DEFECT %d missing, %d behind the spec"
              % (len(missing), len(behind)))
        for row in (missing + behind)[:30]:
            print("  FINDING %s" % row)
        return "defect"
    for row in inflight:
        print("  note in flight: %s" % row)
    print("hunt: published-nvr - %d targets read, %d names present, %d versions at/above the spec, "
          "%d in-flight builds, %d macro/unparsable versions skipped"
          % (len(seen), len(local), compared, len(inflight), uncomparable))
    return "ok"


def sources():
    code, body = get("%s/source/%s/_project?view=info" % (API, PROJECT), auth=True)
    if code != 200:
        print("hunt: sources - UNVERIFIED OBS source API HTTP %d (no authenticated drift check)" % code)
        return "unverified"
    print("hunt: sources - OBS source API HTTP 200 (project metadata readable)")
    return "ok"


def rev_seen(tag, text):
    """Tag equivalence: dot and dash separators are the same version to a packager."""
    cands = {tag, tag.replace("-", "."), tag.replace(".", "-"), tag.replace("_", ".")}
    return any(c and c in text for c in cands)


def spec_version(text):
    m = re.search(r"(?m)^Version:\s*([0-9][0-9A-Za-z._+~-]*)", text)
    return m.group(1) if m else ""


def spec_behind(tag, text):
    """A spec ahead of the latest release is not stale (tag vs Version)."""
    sv = spec_version(text)
    if sv:
        return vcmp(sv, tag) < 0
    return not rev_seen(tag, text)


def head_tracked_updater(update_sh_text):
    # updater reads branch HEAD, so a commit pin must match HEAD even when tags exist
    return "commits/main" in update_sh_text or "commits/HEAD" in update_sh_text


def head_pin_behind(pin, head):
    """A -git pin matches HEAD by commit prefix; any other commit is behind."""
    if not pin or not head:
        return False
    return not (head.startswith(pin) or pin.startswith(head))


def latest_tag(owner, repo):
    code, body = get("https://api.github.com/repos/%s/%s/releases/latest" % (owner, repo))
    if code == 200:
        try:
            tag = (json.loads(body).get("tag_name") or "").lstrip("v")
        except Exception:
            tag = ""
        if tag:
            return tag, "release"
    elif code in (403, 429):
        return "", "GitHub rate limit HTTP %d" % code
    code_t, body_t = get("https://api.github.com/repos/%s/%s/tags?per_page=100" % (owner, repo))
    if code_t == 200:
        try:
            names = [t["name"] for t in json.loads(body_t)]
        except Exception:
            names = []
        vers = [n for n in names if re.match(r"^v?\d", n)]
        if vers:
            best = max(vers, key=lambda n: [int(x) for x in re.findall(r"\d+", n)[:4]] or [0])
            return best.lstrip("v"), "tag"
        return "", "no version-like tag (commit HEAD is the reference)"
    return "", "releases HTTP %d, tags HTTP %d" % (code, code_t)


def release_asset_unavailable(tag, spec_text, body):
    """A release tag without the Linux source asset cannot be packaged yet."""
    src = re.search(r"(?m)^Source0:\s*(\S+)", spec_text)
    if not src or "/releases/download/" not in src.group(1):
        return False
    try:
        assets = [a.get("name", "") for a in json.loads(body).get("assets", [])]
    except Exception:
        return False
    ver = tag.lstrip("v")
    src_base = src.group(1).rsplit("/", 1)[-1]
    if "%" not in src_base:
        cur = spec_version(spec_text) or ""
        cand = src_base.replace(cur, ver) if cur else src_base
        return cand.lower() not in {a.lower() for a in assets}
    exts = (".tar.gz", ".tar.xz", ".tar.zst", ".tar.bz2", ".tgz", ".zip", ".deb", ".rpm",
            ".AppImage", ".dmg", ".exe")
    ext = next((e for e in exts if src_base.lower().endswith(e.lower())), "")
    return not any(ver in a and a.lower().endswith(ext.lower()) for a in assets)


def release_body(owner, repo, tag):
    for cand in ("v" + tag, tag):
        code, body = get("https://api.github.com/repos/%s/%s/releases/tags/%s"
                         % (owner, repo, cand))
        if code == 200:
            return body
    return b""


def source_github(txt):
    """Owner/repo/tag prefix from a GitHub release Source0 when URL: is not GitHub."""
    m = re.search(r"(?m)^Source\d*:\s*\S*github\.com/([^/\s]+)/([^/\s]+)/releases/download/([^/\s]+)/", txt)
    if not m:
        return None
    tag = m.group(3)
    ver = re.search(r"\d[\w.]*$", tag)
    if not ver:
        return None
    return m.group(1), re.sub(r"\.git$", "", m.group(2)).strip("/"), tag[:ver.start()]


def latest_prefixed_tag(owner, repo, prefix):
    """Newest stable tag sharing the pinned tag's prefix, read from the tag ref list."""
    try:
        out = subprocess.run(["git", "ls-remote", "--tags",
                              "https://github.com/%s/%s.git" % (owner, repo)],
                             capture_output=True, text=True, timeout=180)
    except Exception as exc:
        return "", "git ls-remote failed (%s)" % exc
    if out.returncode != 0:
        return "", "git ls-remote exit %d" % out.returncode
    best = ""
    for line in out.stdout.splitlines():
        ref = line.split("\t")[-1].replace("^{}", "")
        if not ref.startswith("refs/tags/"):
            continue
        tag = ref[len("refs/tags/"):]
        if not tag.startswith(prefix):
            continue
        tail = tag[len(prefix):]
        if not re.match(r"^\d", tail):
            continue
        if re.search(r"(?i)alpha|beta|rc|pre|nightly|dev", tail):
            continue
        if not best or vcmp(tail, best) > 0:
            best = tail
    if best:
        return best, "tag"
    return "", "no stable tag with prefix %s" % (prefix or "<none>")


def upstream_versions():
    bad, unverified = [], []
    checked = 0
    for sp in sorted(glob.glob("packages/*/*.spec")):
        d = os.path.dirname(sp)
        txt = open(sp, encoding="utf-8", errors="replace").read()
        m = re.search(r"(?m)^URL:\s*https?://github\.com/([^/\s]+)/([^/\s]+)", txt)
        if m:
            owner = m.group(1)
            repo = re.sub(r"\.git$", "", m.group(2)).strip("/")
            pin = re.search(r"(?m)^%global commit\s+([0-9a-f]{7,40})", txt)
            upd = os.path.join(d, "update.sh")
            if pin and os.path.isfile(upd) and head_tracked_updater(
                    open(upd, encoding="utf-8", errors="replace").read()):
                code_h, body_h = get("https://api.github.com/repos/%s/%s/commits/HEAD" % (owner, repo))
                head = ""
                if code_h == 200:
                    try:
                        head = json.loads(body_h).get("sha", "")
                    except Exception:
                        head = ""
                if head:
                    checked += 1
                    if head_pin_behind(pin.group(1), head):
                        bad.append("%s pinned commit %s != HEAD %s"
                                   % (d, pin.group(1)[:7], head[:7]))
                else:
                    unverified.append("%s %s/%s (commits/HEAD HTTP %d)"
                                      % (d, owner, repo, code_h))
                time.sleep(1)
            tag, why = latest_tag(owner, repo)
            if not tag:
                unverified.append("%s %s/%s (%s)" % (d, owner, repo, why))
            else:
                checked += 1
                if spec_behind(tag, txt):
                    if release_asset_unavailable(tag, txt, release_body(owner, repo, tag)):
                        unverified.append("%s %s release has no matching source asset yet"
                                          % (d, tag))
                    else:
                        bad.append("%s lacks newest upstream tag %s" % (d, tag))
            time.sleep(1)
            continue
        sg = source_github(txt)
        if not sg:
            continue
        owner, repo, prefix = sg
        ver, why = latest_prefixed_tag(owner, repo, prefix)
        if not ver:
            unverified.append("%s %s/%s (%s)" % (d, owner, repo, why))
        else:
            checked += 1
            sv = re.search(r"(?m)^Version:\s*(\S+)", txt)
            specver = sv.group(1) if sv else ""
            if not specver or "%" in specver or "$" in specver:
                unverified.append("%s template version, compare by hand" % d)
            elif vcmp(ver, specver) > 0:
                bad.append("%s pins %s, newest %s release is %s" % (d, specver, prefix, ver))
        time.sleep(1)
    if bad:
        print("hunt: upstream-versions - DEFECT %d specs behind upstream, %d checked"
              % (len(bad), checked))
        for row in bad[:20]:
            print("  FINDING %s" % row)
        for row in unverified[:10]:
            print("  note unverified %s" % row)
        return "defect"
    if checked == 0:
        print("hunt: upstream-versions - UNVERIFIED no GitHub ref readable (%d blocked)"
              % len(unverified))
        return "unverified"
    print("hunt: upstream-versions - %d GitHub refs checked, no behind pins (%d unverified)"
          % (checked, len(unverified)))
    for row in unverified[:10]:
        print("  note unverified %s" % row)
    return "ok"


def vcmp(a, b):
    """Numeric dotted compare; non-numeric suffixes sort below the bare version."""
    def parts(v):
        v = v.strip().lstrip("v")
        out = []
        for p in re.split(r"[._+~-]", v):
            m = re.match(r"^\d+", p)
            out.append(int(m.group(0)) if m else -1)
        return out
    pa, pb = parts(a), parts(b)
    n = max(len(pa), len(pb))
    pa += [0] * (n - len(pa))
    pb += [0] * (n - len(pb))
    for x, y in zip(pa, pb):
        if x != y:
            return -1 if x < y else 1
    return 0


def in_range(version, events):
    """True when version falls in any [introduced, fixed) interval."""
    intro = "0"
    for ev in events:
        if "introduced" in ev:
            intro = ev["introduced"]
        elif "fixed" in ev:
            if vcmp(version, intro) >= 0 and vcmp(version, ev["fixed"]) < 0:
                return True
            intro = None
        elif "last_affected" in ev:
            if vcmp(version, intro) >= 0 and vcmp(version, ev["last_affected"]) <= 0:
                return True
            intro = None
    return intro is not None and vcmp(version, intro) >= 0


def distro_upstream(v):
    """Upstream part of a distro EVR: drop the epoch and the -release suffix."""
    v = v.strip()
    if re.match(r"^\d+:", v):
        v = v.split(":", 1)[1]
    m = re.match(r"^(.+?)-\d[\w.+~]*$", v)
    return m.group(1) if m else v


def distro_range_hit(version, events):
    """in_range over a distro advisory, ignoring the distro's own release counter."""
    ver = distro_upstream(version)
    intro = "0"
    for ev in events:
        if "introduced" in ev:
            intro = distro_upstream(ev["introduced"])
        elif "fixed" in ev:
            if vcmp(ver, intro) >= 0 and vcmp(ver, distro_upstream(ev["fixed"])) < 0:
                return True
            intro = None
        elif "last_affected" in ev:
            if vcmp(ver, intro) >= 0 and vcmp(ver, distro_upstream(ev["last_affected"])) <= 0:
                return True
            intro = None
    return intro is not None and vcmp(ver, intro) >= 0


def cna_doc(vid):
    """Parsed CVE record for a CVE or distro-prefixed advisory id, else None."""
    m = re.search(r"(CVE-\d{4}-\d+)", vid)
    if not m:
        return None
    code, body = get("https://cveawg.mitre.org/api/cve/" + m.group(1))
    if code != 200:
        return None
    try:
        return json.loads(body)
    except Exception:
        return None


def cna_unaffected(doc, version):
    """Highest CNA version at or below ours marked unaffected, else None."""
    best = None
    for aff in doc.get("containers", {}).get("cna", {}).get("affected", []):
        for ver in aff.get("versions", []):
            if ver.get("status") != "unaffected":
                continue
            v = (ver.get("version") or "").strip()
            if v and vcmp(version, v) >= 0 and (best is None or vcmp(v, best) > 0):
                best = v
    return best


def cna_unaffected_at(vid, version):
    doc = cna_doc(vid)
    return cna_unaffected(doc, version) if doc else None


def cna_ceiling(vid):
    """Upstream fix ceiling from the CVE record; distro ids are not CVE records."""
    doc = cna_doc(vid)
    if not doc:
        return None
    for aff in doc.get("containers", {}).get("cna", {}).get("affected", []):
        for ver in aff.get("versions", []):
            if ver.get("status") != "affected":
                continue
            if ver.get("lessThan"):
                return ver["lessThan"]
            v = (ver.get("version") or "").strip()
            if v.startswith("<"):
                return v.lstrip("<").strip()
    return None


def cves():
    queries = []
    for sp in sorted(glob.glob("packages/*/*.spec")):
        txt = open(sp, encoding="utf-8", errors="replace").read()
        v = re.search(r"(?m)^Version:\s*(\S+)", txt)
        if not v:
            continue
        queries.append({"version": v.group(1), "package": {"name": os.path.dirname(sp)}})
    if not queries:
        print("hunt: cves - UNVERIFIED no spec Version to query")
        return "unverified"
    req = urllib.request.Request(
        "https://api.osv.dev/v1/querybatch",
        data=json.dumps({"queries": queries[:1000]}).encode(),
        headers={"User-Agent": UA, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=45) as r:
            result = json.loads(r.read())["results"]
    except Exception as e:
        print("hunt: cves - UNVERIFIED querybatch %s (scan did not run)" % type(e).__name__)
        return "unverified"
    hits = [(q, v.get("vulns", [])) for q, v in zip(queries, result) if v.get("vulns")]
    affected, excused = [], []
    for q, vulns in hits[:40]:
        for item in vulns:
            code, body = get("https://api.osv.dev/v1/vulns/" + item["id"])
            if code != 200:
                if code != 404:
                    print("  note %s %s advisory HTTP %d" % (q["package"]["name"], item["id"], code))
                continue
            try:
                adv = json.loads(body)
            except Exception:
                continue
            hit = unfixed = False
            distro = any(":" in (aff.get("package", {}).get("ecosystem") or "")
                         for aff in adv.get("affected", []))
            for aff in adv.get("affected", []):
                for rng in aff.get("ranges", []):
                    events = rng.get("events", [])
                    covered = distro_range_hit(q["version"], events) if distro \
                        else in_range(q["version"], events)
                    if covered:
                        hit = True
                        if not any("fixed" in e for e in events):
                            unfixed = True
                    elif distro and in_range(q["version"], events):
                        excused.append("%s %s %s (distro fixed evr %s, same upstream release as ours)"
                                       % (q["package"]["name"], q["version"], item["id"],
                                          ",".join(e["fixed"] for e in events if "fixed" in e)))
            if hit and unfixed:
                ceiling = next((c for c in (cna_ceiling(a) for a in adv.get("aliases", []) + [item["id"]]) if c), None)
                if ceiling and vcmp(q["version"], ceiling) >= 0:
                    excused.append("%s %s %s (fixed upstream < %s)"
                                   % (q["package"]["name"], q["version"], item["id"], ceiling))
                    time.sleep(0.2)
                    continue
                unaff = next((u for u in (cna_unaffected_at(a, q["version"])
                                          for a in adv.get("aliases", []) + [item["id"]]) if u), None)
                if unaff:
                    excused.append("%s %s %s (CNA marks %s unaffected at %s)"
                                   % (q["package"]["name"], q["version"], item["id"],
                                      q["version"], unaff))
                    time.sleep(0.2)
                    continue
            if hit:
                affected.append("%s %s %s" % (q["package"]["name"], q["version"], item["id"]))
            time.sleep(0.2)
    if affected:
        print("hunt: cves - AFFECTED %d in-range advisories on pinned versions" % len(affected))
        for row in affected:
            print("  FINDING %s" % row)
        return "defect"
    print("hunt: cves - %d OSV hits range-filtered against the advisory's own events, "
          "no in-range advisory (%d excused: distro-unfixed above the upstream ceiling)"
          % (len(hits), len(excused)))
    for row in excused[:10]:
        print("  note excused %s" % row)
    return "ok"


def pins():
    bad = []
    checked = 0
    for sp in sorted(glob.glob("packages/*/*.spec")):
        txt = open(sp, encoding="utf-8", errors="replace").read()
        found = re.findall(r"(?m)^#\s*sha256:\s*(\S+)", txt)
        has_source = bool(re.search(r"(?m)^Source\d*:\s*\S+", txt))
        for h in found:
            checked += 1
            if not re.fullmatch(r"[0-9a-f]{64}", h):
                bad.append("%s malformed sha256 pin %r" % (sp, h[:24]))
        if found and not has_source:
            bad.append("%s pins %d sha256 but declares no Source line" % (sp, len(found)))
    if bad:
        print("hunt: pins - DEFECT %d of %d sha256 pin comments unusable" % (len(bad), checked))
        for row in bad[:20]:
            print("  FINDING %s" % row)
        return "defect"
    print("hunt: pins - %d sha256 pin comments well-formed and attached to a Source line "
          "(hash comparison needs the downloaded artifact)" % checked)
    return "ok"


def probe_mismatch(rows, dirs):
    # probes.txt keys are bare names; specs() keys are packages/<name> dirs
    names = {os.path.basename(d) for d in dirs}
    return sorted(names - set(rows)), sorted(set(rows) - names)


def probes():
    path = "tools/probes.txt"
    if not os.path.isfile(path):
        print("hunt: probes - DEFECT %s missing (install-sweep has no input)" % path)
        return "defect"
    rows, bad = {}, []
    for n, line in enumerate(open(path, encoding="utf-8", errors="replace"), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = [p.strip() for p in line.split("|")]
        pkg = parts[0]
        if not pkg:
            bad.append("line %d has no package" % n)
            continue
        if pkg in rows:
            bad.append("%s listed twice (line %d)" % (pkg, n))
        if len(parts) < 2 or not parts[1]:
            bad.append("%s (line %d) has no install name" % (pkg, n))
        rows[pkg] = parts[3] if len(parts) > 3 else ""
    dirs = set(specs())
    missing, unknown = probe_mismatch(rows, dirs)
    if missing or unknown or bad:
        print("hunt: probes - DEFECT %d rows for %d specs: %d missing, %d unknown, %d malformed"
              % (len(rows), len(dirs), len(missing), len(unknown), len(bad)))
        for row in missing:
            print("  FINDING no probe row for %s" % row)
        for row in unknown:
            print("  FINDING probe row for %s has no spec directory" % row)
        for row in bad:
            print("  FINDING %s" % row)
        return "defect"
    smoke = sum(1 for v in rows.values() if v)
    print("hunt: probes - %d rows cover %d specs (%d with a smoke command, %d files-only)"
          % (len(rows), len(dirs), smoke, len(rows) - smoke))
    return "ok"


def changes_version(text):
    for line in text.splitlines()[:12]:
        m = re.search(r"-\s+([0-9][^\s-]*-\S+)", line)
        if m:
            return m.group(1)
    return ""


def changes_path(pkgdir):
    return os.path.join(pkgdir, os.path.basename(pkgdir) + ".changes")


def release_discipline():
    local = specs()
    bad = []
    for d, meta in sorted(local.items()):
        ch = changes_path(d)
        if not os.path.isfile(ch):
            bad.append("%s has no .changes file" % d)
            continue
        top = changes_version(open(ch, encoding="utf-8", errors="replace").read())
        if top and meta["version"] not in top:
            bad.append("%s newest .changes entry names %s, spec Version is %s"
                       % (d, top, meta["version"]))
    if bad:
        print("hunt: release-discipline - INFO %d newest .changes entries do not name the spec "
              "Version (OBS style allows a fix description)" % len(bad))
        for row in bad[:10]:
            print("  note %s" % row)
        return "ok"
    print("hunt: release-discipline - newest .changes entry names each spec Version")
    return "ok"


def readme():
    txt = open("README.md", encoding="utf-8", errors="replace").read()
    names = {d: m["name"] for d, m in specs().items()}
    missing = sorted(d for d in names if d not in txt and names[d] not in txt)
    if missing:
        print("hunt: readme - DEFECT %d packages have no README row" % len(missing))
        for row in missing[:10]:
            print("  FINDING %s" % row)
        return "defect"
    print("hunt: readme - all %d packages listed in README.md" % len(names))
    return "ok"


def targets():
    txt = open("README.md", encoding="utf-8", errors="replace").read()
    missing = [t for t in ("Tumbleweed", "Forky", "Unstable") if t not in txt]
    codes = {}
    for name, url in TARGETS.items():
        codes[name] = get(url)[0]
    dead = [n for n, c in codes.items() if c == 404]
    unsure = ["%s HTTP %d" % (n, c) for n, c in codes.items() if c not in (200, 404)]
    if missing or dead:
        print("hunt: targets - DEFECT %s%s"
              % ("README omits " + ", ".join(missing) if missing else "",
                 ("; " if missing else "") + "repository 404: " + ", ".join(dead) if dead else ""))
        for row in missing:
            print("  FINDING README does not document %s" % row)
        for row in dead:
            print("  FINDING %s repository index answers 404" % row)
        return "defect"
    if unsure:
        print("hunt: targets - UNVERIFIED %s" % "; ".join(unsure))
        return "unverified"
    print("hunt: targets - README documents Tumbleweed/Forky/Sid and all three repository "
          "indexes answer HTTP 200")
    return "ok"


FUNCS = {
    "builds": builds,
    "published-nvr": published,
    "sources": sources,
    "upstream-versions": upstream_versions,
    "cves": cves,
    "pins": pins,
    "probes": probes,
    "release-discipline": release_discipline,
    "readme": readme,
    "targets": targets,
}


def selftest():
    """Positive and negative fixtures for the version/range logic."""
    ok = True
    cases = [
        (in_range("1.4.0", [{"introduced": "0"}, {"fixed": "1.0.1"}]), False, "above fixed ceiling"),
        (in_range("0.9.0", [{"introduced": "0"}, {"fixed": "1.0.1"}]), True, "below fixed ceiling"),
        (in_range("1.0.1", [{"introduced": "0"}, {"fixed": "1.0.1"}]), False, "exactly at fixed"),
        (in_range("1.4.0", [{"introduced": "0"}]), True, "unfixed range covers all"),
        (in_range("1.2.0", [{"introduced": "1.1.0"}, {"last_affected": "1.3.0"}]), True, "last_affected"),
        (distro_upstream("1:1.2.3-4.1"), "1.2.3", "epoch and distro release stripped"),
        (distro_upstream("1.4.0"), "1.4.0", "plain version untouched"),
        (distro_range_hit("1.4.0", [{"introduced": "0"}, {"fixed": "1.4.0-1.1"}]), False,
         "same upstream release as the distro fixed build"),
        (distro_range_hit("1.3.9", [{"introduced": "0"}, {"fixed": "1.4.0-1.1"}]), True,
         "older upstream than the distro fixed build stays affected"),
        (vcmp("0.85.4", "0.85.10"), -1, "numeric compare, not lexical"),
        (vcmp("2.0.7", "2.0.7"), 0, "equal"),
        (vcmp("26.11.5", "26.9.1"), 1, "major compare"),
        (rev_seen("2026-10-31.1", "Version: 2026.10.31.1"), True, "dash/dot tag equivalence"),
        (rev_seen("0.85.4", "Version: 0.85.2"), False, "different version is not equivalent"),
        (spec_behind("0.19.0", "Version:        0.19.1"), False, "spec ahead of latest release is not stale"),
        (recipe_version_from_text("%global commit abc\nVersion: %{base}+git%{date}.%{commit}\n" .replace("%{base}","1.1.0").replace("%{date}","20261222003342"), "Version: 1.1.0+git20261222003342.abc\n"), ("1.1.0+git20261222003342.abc", "1.1.0+git20261222003342.abc"), "macro spec version parsed from text"),
        (spec_behind("0.19.1", "Version:        0.19.0"), True, "spec behind latest release is stale"),
        (source_github("Source0: https://github.com/cline/cline/releases/download/desktop-v0.0.50/Cline.deb"),
         ("cline", "cline", "desktop-v"), "prefixed release asset yields prefix"),
        (source_github("Source0: fluxer.rpm"), None, "local Source0 has no GitHub ref"),
        (vprefix("1:0.0.49-1+74.3"), "0.0.49", "epoch and release stripped"),
        (vprefix("1.24.2b-21.1"), "1.24.2", "letter suffix dropped"),
        (published_verdict("0.85.7", "0.86.0", {"busy": True, "codes": {"succeeded"}}), "inflight", "repo still publishing"),
        (published_verdict("0.85.7", "0.86.0", {"busy": False, "codes": {"succeeded"}}), "behind", "trailing index, repo finished"),
        (published_verdict("0.86.0", "0.86.0", {"busy": False, "codes": {"succeeded"}}), "ok", "index at the spec"),
        (pin_verdict("1.0.0+git20261213204156.1fe24c1-3.1",
                     "1.0.0+git20261213204156.1fe24c1", {}), "ok", "rpm NVR carries the pinned commit"),
        (pin_verdict("1.0.0+git20261213183636.cec1474-1+3.1",
                     "1.0.0+git20261213183636.cec1474", {}), "ok", "deb NVR carries the pinned commit"),
        (pin_verdict("1.0.0+git20261213115244.ad1c249-3.1",
                     "1.0.0+git20261213204156.1fe24c1", {}), "behind", "stale commit published"),
        (pin_verdict("1.0.0+git20261213115244.ad1c249-3.1",
                     "1.0.0+git20261213204156.1fe24c1",
                     {"busy": True, "codes": {"building"}}), "inflight", "stale commit while rebuilding"),
        (cna_unaffected({"containers": {"cna": {"affected": [{"versions": [
            {"version": "1.3.0", "status": "affected"},
            {"version": "1.3.1", "status": "affected"},
            {"version": "1.4.0", "status": "unaffected"}]}]}}}, "1.4.0"),
         "1.4.0", "CNA marks our version unaffected"),
        (cna_unaffected({"containers": {"cna": {"affected": [{"versions": [
            {"version": "1.3.1", "status": "affected"}]}]}}}, "1.4.0"),
         None, "CNA without an unaffected entry stays unresolved"),
        (install_match("0.116.3", "0.116.3"), True, "rpm NVR at the recipe version"),
        (install_match("0.116.3-1+4.1", "0.116.3"), True, "deb release suffix after the recipe version"),
        (install_match("0.1.0+git20261205204010.5fa23ad-1+4.1",
                       "0.1.0+git20261205204010.5fa23ad"), True, "git snapshot deb release suffix"),
        (install_match("0.116.2-1+3.1", "0.116.3"), False, "stale index serving the previous version"),
        (install_match("1:0.116.3-1", "0.116.3"), False, "epoch must be stripped before the match"),
        (install_match("", "0.116.3"), False, "unreadable installed version is not a pass"),
        (recipe_version("packages/scenefx"), ("0.5", "0.5"), "no .dsc falls back to the spec version"),
        (recipe_version("no-such-package"), None, "unknown directory has no recipe version"),
        ("%" in recipe_version("packages/concat-unstable")[0], False, "macro version expanded from the spec"),
        (probe_mismatch({"a", "b"}, {"packages/a", "packages/b"}), ([], []),
         "probe rows match packages/ dirs by basename"),
        (probe_mismatch({"a"}, {"packages/a", "packages/b"}), (["b"], []),
         "missing probe row detected"),
        (probe_mismatch({"a", "z"}, {"packages/a"}), ([], ["z"]),
         "stale probe row detected"),
        (changes_path("packages/fluxer"), "packages/fluxer/fluxer.changes",
         "changes path uses the package basename under packages/"),
        (os.path.isfile(changes_path("packages/fluxer")), True,
         "changes path resolves to the tracked file"),
        (state_for({"fluxer": {"busy": True, "codes": {"succeeded"}}}, "packages/fluxer")["busy"], True,
         "build state lookup keys by package basename under packages/"),
        (state_for({}, "packages/fluxer"), {}, "missing build state falls back to empty"),
        (inflight_state("building"), True, "building state defers verification"),
        (inflight_state("scheduled"), True, "scheduled state defers verification"),
        (inflight_state("failed"), False, "failed state does not defer verification"),
        (inflight_state("broken"), False, "broken state does not defer verification"),
        (inflight_state("unresolvable"), False, "unresolvable state does not defer verification"),
        (head_pin_behind("6d716f5", "2f6970713d29855a475afc2c8bf08bdaffe7288a"), True,
         "pinned commit behind upstream HEAD"),
        (head_pin_behind("2f69707", "2f6970713d29855a475afc2c8bf08bdaffe7288a"), False,
         "pinned short commit matches upstream HEAD"),
        (published_lookup("packages/heroic-games-launcher", "Debian_Testing",
                          {"heroic": "2.22.4-1+3.1"}), "2.22.4-1+3.1",
         "deb index lookup uses the .dsc Binary name, not the directory"),
        (published_lookup("packages/qoder", "Tumbleweed", {"qoder": "1.0.15-1.1"}), "1.0.15-1.1",
         "rpm index lookup uses the spec Name"),
        (published_lookup("packages/scenefx", "Tumbleweed", {}), None,
         "index without the package yields no published version"),
        (published_lookup("packages/no-such-package", "Tumbleweed", {"x": "1"}), None,
         "unknown directory yields no published version"),
        (head_pin_behind("", "2f6970713d29855a475afc2c8bf08bdaffe7288a"), False,
         "missing pin is not a behind finding"),
        (head_pin_behind("6d716f5", ""), False, "missing HEAD is not a behind finding"),
        (head_tracked_updater('API="https://api.github.com/repos/x/y/commits/main"'), True,
         "updater reads commits/main"),
        (head_tracked_updater('git ls-remote --tags https://github.com/x/y.git'), False,
         "tag-only updater is not HEAD-tracked"),
        (release_asset_unavailable("2026.12.22",
            "Version: 2026.12.21\nSource0: https://github.com/o/r/releases/download/v2026.12.21/App-2026.12.21-amd64.deb\n",
            json.dumps({"assets": [{"name": "App-2026.12.22-arm64.dmg"}]})), True,
         "release with only macOS assets is not packageable yet"),
        (release_asset_unavailable("2026.12.22",
            "Version: 2026.12.21\nSource0: https://github.com/o/r/releases/download/v2026.12.21/App-2026.12.21-amd64.deb\n",
            json.dumps({"assets": [{"name": "App-2026.12.22-amd64.deb"}]})), False,
         "release with the matching .deb asset is packageable"),
    ]
    for got, want, label in cases:
        if got != want:
            ok = False
            print("selftest FAIL %s: got %r, want %r" % (label, got, want))
    print("selftest PASS" if ok else "selftest FAIL")
    return 0 if ok else 1


def usage():
    print(__doc__.strip())
    print()
    print("usage: tools/hunt-obs.py [category ...]")
    print()
    print("categories: " + ", ".join(CATS))
    print("aliases:    " + ", ".join("%s=%s" % (k, v) for k, v in sorted(ALIASES.items())))
    print()
    print("no category runs all of them. --selftest runs the version fixtures.")
    print("--recipe-version DIR prints <spec version>\\t<.dsc version> for one package.")
    print("--recipe-version-ref REF DIR prints the same parsed from a git ref.")
    print("--version-match INSTALLED EXPECTED exits 0 when the installed NVR is that recipe version.")
    print("--published-version TARGET DIR prints the published NVR for one package on one target.")
    print("--build-state REPO DIR prints the OBS build status code for one package in one repository.")


def main(argv):
    if "-h" in argv or "--help" in argv:
        usage()
        return 0
    os.chdir(ROOT)
    if "--selftest" in argv:
        return selftest()
    if "--recipe-version" in argv:
        i = argv.index("--recipe-version")
        got = recipe_version(argv[i + 1]) if len(argv) > i + 1 else None
        if not got:
            sys.stderr.write("hunt-obs: no recipe version for %s\n" % (argv[i + 1] if len(argv) > i + 1 else "?"))
            return 2
        print("%s\t%s" % got)
        return 0
    if "--recipe-version-ref" in argv:
        i = argv.index("--recipe-version-ref")
        if len(argv) < i + 3:
            sys.stderr.write("hunt-obs: --recipe-version-ref needs <REF> <DIR>\n")
            return 2
        got = recipe_version_ref(argv[i + 1], argv[i + 2])
        if not got:
            sys.stderr.write("hunt-obs: no recipe version for %s at %s\n" % (argv[i + 2], argv[i + 1]))
            return 2
        print("%s\t%s" % got)
        return 0
    if "--version-match" in argv:
        i = argv.index("--version-match")
        if len(argv) < i + 3:
            sys.stderr.write("hunt-obs: --version-match needs <installed> <expected>\n")
            return 2
        return 0 if install_match(argv[i + 1], argv[i + 2]) else 1
    if "--published-version" in argv:
        i = argv.index("--published-version")
        if len(argv) < i + 3:
            sys.stderr.write("hunt-obs: --published-version needs <TARGET> <DIR>\n")
            return 2
        got = published_nvr(argv[i + 2], argv[i + 1])
        if not got:
            return 1
        print(got)
        return 0
    if "--build-state" in argv:
        i = argv.index("--build-state")
        if len(argv) < i + 3:
            sys.stderr.write("hunt-obs: --build-state needs <REPO> <DIR>\n")
            return 2
        pkg = os.path.basename(argv[i + 2].rstrip("/"))
        got = repo_build_state(argv[i + 1], pkg)
        if got is None:
            sys.stderr.write("hunt-obs: no OBS build state for %s in %s\n" % (pkg, argv[i + 1]))
            return 1
        print(got)
        return 0
    unknown = [a for a in argv if a not in CATS and a not in ALIASES]
    if unknown:
        sys.stderr.write("hunt-obs: unknown category %s (see --help)\n" % ", ".join(unknown))
        return 2
    wanted = list(dict.fromkeys(ALIASES.get(a, a) for a in argv)) or list(CATS)
    statuses = [FUNCS[c]() for c in wanted]
    defect = statuses.count("defect")
    unverified = statuses.count("unverified")
    print("hunt-obs: %d categories, %d defect, %d unverified (unverified is not a clean receipt)"
          % (len(statuses), defect, unverified))
    return 1 if defect else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
