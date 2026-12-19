#!/bin/bash
SELF_DIR=$(cd "$(dirname "$0")" && pwd) || exit 1
. "$SELF_DIR/../../tools/upstream-guard.sh"
cd "$SELF_DIR" || exit 1
curl() { command curl --connect-timeout 20 --max-time 900 "$@"; }
SPEC_FILE="omnirush-desktop.spec"
CHANGES_FILE="omnirush-desktop.changes"
PACKAGER="Ackerman-00"
PACKAGER_ADDR="Ackerman-00 <noreply@example.com>"
REPO="omnirush-ai/omnirush-gui"

gh_api() {
  local url="$1" out=""
  local -a auth=()
  [ -n "$GITHUB_TOKEN" ] && auth=(-H "Authorization: token $GITHUB_TOKEN")
  for _ in 1 2 3; do
    out=$(curl -s --retry 3 --connect-timeout 15 "${auth[@]}" "$url")
    printf '%s' "$out" | grep -q '"message": "API rate limit' || { printf '%s' "$out"; return 0; }
    sleep 5
  done
  printf '%s' "$out"
}

echo "Checking for OmniRush updates..."
LATEST=$(gh_api "https://api.github.com/repos/$REPO/releases/latest")
LATEST_TAG=$(printf '%s' "$LATEST" | grep -oP '"tag_name":\s*"\K[^"]+')
if [ -z "$LATEST_TAG" ] || [ "$LATEST_TAG" = "null" ]; then echo "Error fetching version."; exit 1; fi
LATEST_VERSION=$(echo "$LATEST_TAG" | sed 's/^v//;s@-@.@g')

CURRENT_VERSION=$(grep -E "^Version:" "$SPEC_FILE" | awk '{print $2}')
CACHED_DEB="omnirush-linux-amd64-${CURRENT_VERSION}.deb"
if [ "$CURRENT_VERSION" = "$LATEST_VERSION" ]; then
  if [ -f "$CACHED_DEB" ]; then
    CACHED_SHA=$(sha256sum "$CACHED_DEB" | awk '{print $1}')
    CURRENT_SHA=$(grep -E "^# sha256:" "$SPEC_FILE" | head -1 | awk '{print $3}')
    if [ -n "$CURRENT_SHA" ] && [ "$CACHED_SHA" != "$CURRENT_SHA" ]; then
      echo "Cached $CACHED_DEB sha256 ($CACHED_SHA) != spec pin ($CURRENT_SHA); re-downloading."
    else
      echo "Already up to date ($CURRENT_VERSION)."
      [ -f "omnirush-desktop-${CURRENT_VERSION}.tar.gz" ] || tar -czf "omnirush-desktop-${CURRENT_VERSION}.tar.gz" "$CACHED_DEB"
      exit 0
    fi
  else
    echo "Already up to date ($CURRENT_VERSION); ensuring source artifacts for OBS sync."
    ASSET_URL=$(gh_api "https://api.github.com/repos/$REPO/releases/tags/$LATEST_TAG" \
      | grep -oP '"browser_download_url":\s*"\K[^"]+omnirush-linux-amd64-[^"]+\.deb' | head -1)
    if [ -n "$ASSET_URL" ]; then
      HTTP2=$(curl -s -o /dev/null -w '%{http_code}' -L --max-time 30 "$ASSET_URL")
      if [ "$HTTP2" = "200" ]; then
        curl -fsSL --retry 3 --connect-timeout 30 "$ASSET_URL" -o "$CACHED_DEB"
        NEW_SHA2=$(sha256sum "$CACHED_DEB" | awk '{print $1}')
        CURRENT_SHA2=$(grep -E "^# sha256:" "$SPEC_FILE" | head -1 | awk '{print $3}')
        if [ -n "$CURRENT_SHA2" ] && [ "$NEW_SHA2" != "$CURRENT_SHA2" ]; then
          echo "Upstream respinned $CURRENT_VERSION (sha256 $CURRENT_SHA2 -> $NEW_SHA2); re-pinning with release bump."
          sed -i -E "s|^# sha256:.*|# sha256:  $NEW_SHA2|" "$SPEC_FILE"
          bump_release "$SPEC_FILE" "omnirush-desktop.dsc"
          D=$(date -R -u)
          printf 'omnirush-desktop (%s-1) unstable; urgency=medium\n\n  * Upstream respin %s (payload refreshed).\n\n -- %s <noreply@example.com>  %s\n\n' "$CURRENT_VERSION" "$CURRENT_VERSION" "$PACKAGER" "$D" > debian.changelog.new
          [ -f debian.changelog ] && cat debian.changelog >> debian.changelog.new
          mv debian.changelog.new debian.changelog
          C=$(LC_ALL=C date -u +"%a %b %d %T UTC %Y")
          NEWENTRY="-------------------------------------------------------------------\n$C - $PACKAGER_ADDR\n\n- version $CURRENT_VERSION-$(spec_release "$SPEC_FILE")\n- Upstream respin of omnirush-desktop v$CURRENT_VERSION\n\n"
          [ -f "$CHANGES_FILE" ] && printf "%b%s" "$NEWENTRY" "$(cat "$CHANGES_FILE")" > "$CHANGES_FILE" || printf "%b" "$NEWENTRY" > "$CHANGES_FILE"
        fi
      else
        echo "Asset HTTP $HTTP2; nothing to do."
      fi
    fi
    [ -f "omnirush-desktop-${CURRENT_VERSION}.tar.gz" ] || { [ -f "$CACHED_DEB" ] && tar -czf "omnirush-desktop-${CURRENT_VERSION}.tar.gz" "$CACHED_DEB"; }
    exit 0
  fi
fi

ASSET_URL=$(gh_api "https://api.github.com/repos/$REPO/releases/tags/$LATEST_TAG" \
  | grep -oP '"browser_download_url":\s*"\K[^"]+omnirush-linux-amd64-[^"]+\.deb' | head -1)
if [ -z "$ASSET_URL" ]; then echo "Asset not found."; exit 1; fi
if ! asset_http_ok "$ASSET_URL"; then echo "Asset HTTP $ASSET_HTTP_CODE; not bumping."; exit 0; fi

echo "Update $CURRENT_VERSION -> $LATEST_VERSION"
DEBNAME="omnirush-linux-amd64-${LATEST_VERSION}.deb"
curl -fsSL --retry 3 --connect-timeout 30 "$ASSET_URL" -o "$DEBNAME"
NEW_SHA=$(sha256sum "$DEBNAME" | awk '{print $1}')
sed -i -E "s/^Version:.*/Version:        $LATEST_VERSION/" "$SPEC_FILE"
sed -i -E "s|Source0:.*|Source0:        $ASSET_URL|" "$SPEC_FILE"
grep -q "^# sha256:" "$SPEC_FILE" || sed -i -E "/^Version:/a # sha256:  $NEW_SHA" "$SPEC_FILE"
sed -i -E "s|^# sha256:.*|# sha256:  $NEW_SHA|" "$SPEC_FILE"

DSC_FILE="omnirush-desktop.dsc"
sed -i -E "s/^Version: .*/Version: $LATEST_VERSION/" "$DSC_FILE"
sed -i -E "s|^Debtransform-Tar:.*|Debtransform-Tar: omnirush-desktop-$LATEST_VERSION.tar.gz|" "$DSC_FILE"
[ "$CURRENT_VERSION" = "$LATEST_VERSION" ] && bump_release "$SPEC_FILE" "$DSC_FILE"

tar -czf "omnirush-desktop-${LATEST_VERSION}.tar.gz" "$DEBNAME" 2>/dev/null
OLD=$(ls omnirush-desktop-*.tar.gz 2>/dev/null | grep -v "$LATEST_VERSION")
[ -n "$OLD" ] && rm -f $OLD

D=$(date -R -u)
printf 'omnirush-desktop (%s-1) unstable; urgency=medium\n\n  * New upstream release %s.\n\n -- %s <noreply@example.com>  %s\n\n' "$LATEST_VERSION" "$LATEST_VERSION" "$PACKAGER" "$D" > debian.changelog.new
[ -f debian.changelog ] && cat debian.changelog >> debian.changelog.new
mv debian.changelog.new debian.changelog

C=$(LC_ALL=C date -u +"%a %b %d %T UTC %Y")
NEWENTRY="-------------------------------------------------------------------\n$C - $PACKAGER_ADDR\n\n- version $LATEST_VERSION-$(spec_release "$SPEC_FILE")\n- Update omnirush-desktop to v$LATEST_VERSION\n\n"
[ -f "$CHANGES_FILE" ] && printf "%b%s" "$NEWENTRY" "$(cat $CHANGES_FILE)" > "$CHANGES_FILE" || printf "%b" "$NEWENTRY" > "$CHANGES_FILE"

echo "Successfully updated to $LATEST_VERSION."
