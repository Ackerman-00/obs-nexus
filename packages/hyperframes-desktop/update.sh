#!/bin/bash
cd "$(dirname "$0")" || exit 1
. ../../tools/upstream-guard.sh
curl() { command curl --connect-timeout 20 --max-time 900 "$@"; }
SPEC_FILE="hyperframes-desktop.spec"
CHANGES_FILE="hyperframes-desktop.changes"
PACKAGER="Ackerman-00"
PACKAGER_ADDR="Ackerman-00 <noreply@example.com>"
UPSTREAM_URL="https://static.heygen.ai/hyperframes-oss/desktop/HyperFrames-amd64.deb"

echo "Checking for HyperFrames desktop updates..."
curl -fsSL -I --max-time 30 "$UPSTREAM_URL" >/dev/null 2>&1 || { echo "Upstream unavailable."; exit 1; }
tmpd=$(mktemp -d); trap 'rm -rf "$tmpd"' EXIT
curl -fsSL --retry 3 --connect-timeout 30 "$UPSTREAM_URL" -o "$tmpd/up.deb"
NEW_VERSION=$(dpkg-deb -f "$tmpd/up.deb" Version | tr '+' '.')
NEW_SHA=$(sha256sum "$tmpd/up.deb" | awk '{print $1}')

if [ -z "$NEW_VERSION" ]; then echo "Could not read version."; exit 1; fi

CURRENT_VERSION=$(grep -E "^Version:" "$SPEC_FILE" | awk '{print $2}')
CURRENT_SHA=$(grep -E "^# sha256:" "$SPEC_FILE" | head -1 | awk '{print $3}')

if [ "$CURRENT_VERSION" = "$NEW_VERSION" ]; then
  if [ -z "$CURRENT_SHA" ] || [ "$NEW_SHA" = "$CURRENT_SHA" ]; then
    echo "Already up to date ($CURRENT_VERSION)."
    if [ ! -f "hyperframes-desktop.deb" ]; then cp "$tmpd/up.deb" "hyperframes-desktop.deb"; fi
    [ -f "hyperframes-desktop-${CURRENT_VERSION}.tar.gz" ] \
      || tar -czf "hyperframes-desktop-${CURRENT_VERSION}.tar.gz" "hyperframes-desktop.deb"
    exit 0
  fi
  echo "Upstream respinned $CURRENT_VERSION (sha256 $CURRENT_SHA -> $NEW_SHA); re-pinning with release bump."
  cp "$tmpd/up.deb" "hyperframes-desktop.deb"
  sed -i -E "s|^# sha256:.*|# sha256:  $NEW_SHA|" "$SPEC_FILE"
  tar -czf "hyperframes-desktop-${CURRENT_VERSION}.tar.gz" "hyperframes-desktop.deb"
  bump_release "$SPEC_FILE" "hyperframes-desktop.dsc"
  D=$(date -R -u)
  printf 'hyperframes-desktop (%s-1) unstable; urgency=medium\n\n  * Upstream respin %s (payload refreshed).\n\n -- %s <noreply@example.com>  %s\n\n' "$CURRENT_VERSION" "$CURRENT_VERSION" "$PACKAGER" "$D" > debian.changelog.new
  [ -f debian.changelog ] && cat debian.changelog >> debian.changelog.new
  mv debian.changelog.new debian.changelog
  C=$(LC_ALL=C date -u +"%a %b %d %T UTC %Y")
  NEWENTRY="-------------------------------------------------------------------\n$C - $PACKAGER_ADDR\n\n- version $CURRENT_VERSION-$(spec_release "$SPEC_FILE")\n- Upstream respin of hyperframes-desktop $CURRENT_VERSION (payload + Debtransform tarball refreshed)\n\n"
  [ -f "$CHANGES_FILE" ] && printf "%b%s" "$NEWENTRY" "$(cat $CHANGES_FILE)" > "$CHANGES_FILE" || printf "%b" "$NEWENTRY" > "$CHANGES_FILE"
  echo "Respinned $CURRENT_VERSION."
  exit 0
fi

if ! python3 - "$CURRENT_VERSION" "$NEW_VERSION" <<'PY'
import re, sys
def key(v):
    return [int(x) for x in re.findall(r"\d+", v)]
sys.exit(0 if key(sys.argv[2]) > key(sys.argv[1]) else 1)
PY
then
    echo "Feed serves $NEW_VERSION, not newer than packaged $CURRENT_VERSION; holding (no downgrade)."
    exit 0
fi

echo "Update $CURRENT_VERSION -> $NEW_VERSION"
cp "$tmpd/up.deb" "hyperframes-desktop.deb"
sed -i -E "s/^Version:.*/Version:        $NEW_VERSION/" "$SPEC_FILE"
grep -q "^# sha256:" "$SPEC_FILE" || sed -i -E "/^Version:/a # sha256:  $NEW_SHA" "$SPEC_FILE"
sed -i -E "s/^# sha256:.*/# sha256:  $NEW_SHA/" "$SPEC_FILE"

DSC_FILE="hyperframes-desktop.dsc"
sed -i -E "s/^Version: .*/Version: $NEW_VERSION/" "$DSC_FILE"
sed -i -E "s|^Debtransform-Tar:.*|Debtransform-Tar: hyperframes-desktop-$NEW_VERSION.tar.gz|" "$DSC_FILE"
tar -czf "hyperframes-desktop-${NEW_VERSION}.tar.gz" "hyperframes-desktop.deb" 2>/dev/null
OLD=$(ls hyperframes-desktop-*.tar.gz 2>/dev/null | grep -v "$NEW_VERSION")
[ -n "$OLD" ] && rm -f $OLD

D=$(date -R -u)
printf 'hyperframes-desktop (%s-1) unstable; urgency=medium\n\n  * New upstream release %s.\n\n -- %s <noreply@example.com>  %s\n\n' "$NEW_VERSION" "$NEW_VERSION" "$PACKAGER" "$D" > debian.changelog.new
[ -f debian.changelog ] && cat debian.changelog >> debian.changelog.new
mv debian.changelog.new debian.changelog

C=$(LC_ALL=C date -u +"%a %b %d %T UTC %Y")
NEWENTRY="-------------------------------------------------------------------\n$C - $PACKAGER_ADDR\n\n- version $NEW_VERSION-$(spec_release "$SPEC_FILE")\n- Update hyperframes-desktop to $NEW_VERSION\n\n"
[ -f "$CHANGES_FILE" ] && printf "%b%s" "$NEWENTRY" "$(cat $CHANGES_FILE)" > "$CHANGES_FILE" || printf "%b" "$NEWENTRY" > "$CHANGES_FILE"

echo "Successfully updated to $NEW_VERSION."
