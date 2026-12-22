#!/bin/bash
# Installs or updates Visor from the latest GitHub release:
#   curl -fsSL https://raw.githubusercontent.com/apurvamukherjee/visor-macos/main/scripts/install.sh | bash
# Builds are self-signed, not notarized. Browsers mark a downloaded .dmg as quarantined and
# Gatekeeper then blocks the app; curl adds no quarantine flag, so Visor opens straight away.
set -euo pipefail

REPO="apurvamukherjee/visor-macos"
BUNDLE_ID="com.apurvamukherjee.visor"

fail() { echo "visor install: $*" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || fail "this installs the macOS app; Windows has Visor-Setup.exe on the releases page"
[ "$(uname -m)" = arm64 ] || fail "Visor needs a Mac with Apple silicon"
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || fail "Visor needs macOS 14 Sonoma or later"

tmp="$(mktemp -d)"
mnt="$tmp/mnt"
cleanup() {
    [ -d "$mnt" ] && hdiutil detach "$mnt" -quiet -force 2>/dev/null
    rm -rf "$tmp"
}
trap cleanup EXIT

curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" -o "$tmp/release.json" \
    || fail "could not reach GitHub"
tag="$(plutil -extract tag_name raw -o - "$tmp/release.json")"
count="$(plutil -extract assets raw -o - "$tmp/release.json")"
url="" digest=""
for ((i = 0; i < count; i++)); do
    if [ "$(plutil -extract "assets.$i.name" raw -o - "$tmp/release.json")" = Visor.dmg ]; then
        url="$(plutil -extract "assets.$i.browser_download_url" raw -o - "$tmp/release.json")"
        digest="$(plutil -extract "assets.$i.digest" raw -o - "$tmp/release.json" 2>/dev/null || true)"
    fi
done
[ -n "$url" ] || fail "release $tag has no Visor.dmg"
# GitHub records a sha256 for every release asset; without it the download can't be checked.
[[ "$digest" == sha256:* ]] || fail "release $tag has no checksum for Visor.dmg"

echo "Downloading Visor $tag…"
curl -fL --progress-bar "$url" -o "$tmp/Visor.dmg"
[ "sha256:$(shasum -a 256 "$tmp/Visor.dmg" | cut -d' ' -f1)" = "$digest" ] \
    || fail "Visor.dmg does not match its published checksum; nothing was installed"

mkdir "$mnt"
hdiutil attach "$tmp/Visor.dmg" -nobrowse -readonly -noautoopen -mountpoint "$mnt" -quiet
[ -d "$mnt/Visor.app" ] || fail "Visor.dmg has no Visor.app"

# Admins can write /Applications; a standard account gets ~/Applications instead of a sudo prompt.
dest="/Applications"
[ -w "$dest" ] || { dest="$HOME/Applications"; mkdir -p "$dest"; }
app="$dest/Visor.app"

if pgrep -xq Visor; then
    echo "Quitting the running Visor…"
    osascript -e "quit app id \"$BUNDLE_ID\"" >/dev/null 2>&1 || true
    for _ in $(seq 1 20); do pgrep -xq Visor || break; sleep 0.25; done
    pgrep -xq Visor && fail "Visor is still running; quit it from the menu bar and run this again"
fi

rm -rf "$app"
ditto "$mnt/Visor.app" "$app"
codesign --verify --deep --strict "$app" || fail "the installed Visor.app failed its signature check"

echo "Installed Visor $tag in $dest. Opening it…"
open "$app"
