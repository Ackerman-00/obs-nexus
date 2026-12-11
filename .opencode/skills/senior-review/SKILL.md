---
name: senior-review
description: Peak-quality, no-slop engineering rules for every change in this repo - smallest correct diff, no invented dependencies, short-label comments, self-review before commit. Use on every change, before every commit.
---

# Senior review, no slop

## Before writing

- Read the spec and its neighbours. Match the existing structure.
- Never invent a dependency, option or service name. Confirm it exists: payload evidence (DT_NEEDED, strings) plus the live distro index (Tumbleweed OSS `primary.xml`, Debian `Packages.gz`) or the AUR - see `pkgbuild-style`'s method adapted by `linux-packaging`.

## The change

- Smallest diff that fixes the root cause. One concern per commit.
- No feature nobody asked for. No wrapper with one caller. No dead code. No TODO.
- Names say what the code does. That is the documentation.
- Comments: short `#topic` labels only - one line naming a constraint the spec cannot show (version floor, WHY of a pin, license/SPDX proof, harness gotcha like the macro-in-comment trap). No narratives, dated logs, banners, restated code, commented-out code or essays.
- Sorted dependency lists. `ExclusiveArch: x86_64` where the payload is x86_64-only.

## Self-review before commit

1. `git diff` and read it as a stranger. Cut everything that is not needed.
2. `bash tools/check-workflows.sh`, `bash tools/check-fresh-install.sh`, `bash tools/spec-lint.sh` clean; fleet-invariants and hunt-obs self-tests pass.
3. Does the change do exactly what the commit message says, nothing more?
4. Did I leave any comment, debug line, commented-out code or unused variable? Remove it.
5. Is a secret, token or private path in the diff? Remove it.

## Commit

`type(scope): what and why`, imperative, under 72 characters. Package bumps: `chore: <name> <old> -> <new>`.
