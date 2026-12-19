#!/bin/bash
# #asset-guard: release assets 404 briefly after publication (CDN propagation).

# #nvr-bullet: the .changes entry must name the Release the spec will build
spec_release() {
    local spec="${1:-}" rel=""
    [ -n "$spec" ] && [ -f "$spec" ] || spec=$(ls ./*.spec 2>/dev/null | head -1)
    [ -n "$spec" ] && rel=$(sed -n 's/^Release:[[:space:]]*//p' "$spec" | head -1)
    printf '%s\n' "${rel:-0}"
}

# #release-floor: same-version artifact changes need a higher Release to publish
bump_release() {
    local spec="${1:-}" dsc="${2:-}" rel=""
    [ -n "$spec" ] && [ -f "$spec" ] || return 1
    rel=$(sed -n 's/^Release:[[:space:]]*//p' "$spec" | head -1)
    case "$rel" in ''|*[!0-9]*) rel=0 ;; esac
    sed -i -E "s/^Release:.*/Release:        $(( rel + 1 ))/" "$spec"
    if [ -n "$dsc" ] && [ -f "$dsc" ]; then
        rel=$(sed -n 's/^DEBTRANSFORM-RELEASE:[[:space:]]*//p' "$dsc" | head -1)
        case "$rel" in ''|*[!0-9]*) rel=0 ;; esac
        rel=$(( rel + 1 ))
        if grep -q '^DEBTRANSFORM-RELEASE:' "$dsc"; then
            sed -i -E "s/^DEBTRANSFORM-RELEASE:.*/DEBTRANSFORM-RELEASE: $rel/" "$dsc"
        else
            sed -i "/^Version:/a DEBTRANSFORM-RELEASE: $rel" "$dsc"
        fi
    fi
}

# #tag-asset: a tag can exist without a GitHub release (no downloadable asset).
pick_tag_with_asset() {
    local tags="$1" tpl="$2" t v url
    for t in $tags; do
        v="${t#v}"
        url=$(printf "$tpl" "$t" "$v")
        if asset_http_ok "$url" 1 0; then
            printf '%s\n' "$t"
            return 0
        fi
    done
    return 1
}

asset_http_ok() {
    local url="$1" attempts="${2:-4}" delay="${3:-5}" code=""
    local i=1
    while [ "$i" -le "$attempts" ]; do
        code=$(command curl -s -o /dev/null -w '%{http_code}' -L --max-time 60 "$url" 2>/dev/null)
        case "$code" in
            200|206) return 0 ;;
        esac
        [ "$i" -lt "$attempts" ] && sleep "$delay" && delay=$(( delay * 2 ))
        i=$(( i + 1 ))
    done
    ASSET_HTTP_CODE="$code"
    return 1
}
