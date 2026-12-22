#!/usr/bin/env bash
# Build on your own Mac and install on a connected iPad or iPhone.
#   scripts/mac.sh check                 say what is missing; changes nothing
#   TEAM=ABCDE12345 scripts/mac.sh       build, sign and install
# Optional: DEVICE=<id>, BUNDLE_ID=<id>, CPU=<chip>, THINLTO=1
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export WORK=${WORK:-$ROOT/work}

ok=1
need() { echo "MISSING  $1"; ok=0; }
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || need "a Mac with Apple silicon"
if v=$(xcodebuild -version 2>/dev/null | head -1); then
  echo "found    $v (the port was built with 27.2)"
  xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1 || need "the iOS platform: Xcode > Settings > Components"
else
  need "Xcode from the App Store, opened once (if installed: sudo xcode-select -s /Applications/Xcode.app)"
fi
for t in cmake git-lfs; do
  if command -v "$t" >/dev/null; then echo "found    $t"; else need "$t (brew install $t)"; fi
done
free=$(df -g "$ROOT" 2>/dev/null | awk 'NR==2{print $4}')
echo "free     ${free:-?} GB"
if [[ ! -d $WORK/build && ${free:-0} -lt 60 ]]; then need "60 GB of free disk space"; fi
if [[ $ok == 0 ]]; then exit 1; fi
if [[ ${1:-} == check ]]; then echo "Ready to build."; exit 0; fi

: "${TEAM:?set TEAM to your Apple team ID}"
export TEAM
BUNDLE_ID=${BUNDLE_ID:-com.$(echo "$TEAM" | tr '[:upper:]' '[:lower:]').blendermobile}
export BUNDLE_ID

"$ROOT/scripts/fetch.sh"
caffeinate -i "$ROOT/scripts/build.sh"

# The build adds Blender's data after Xcode signs the app, so sign it all again.
APP=$WORK/build/bin/Release/Blender.app
ENT=$WORK/entitlements.plist
codesign -d --entitlements - --xml "$APP" >"$ENT"
find "$APP" -type f \( -name '*.so' -o -name '*.dylib' \) \
  -exec codesign -f -s "Apple Development" --timestamp=none {} \;
codesign -f -s "Apple Development" --timestamp=none --entitlements "$ENT" \
  --generate-entitlement-der "$APP"
codesign --verify --deep --strict "$APP"
echo "Built and signed: $APP"

if [[ -n ${DEVICE:-} ]]; then
  xcrun devicectl device install app --device "$DEVICE" "$APP"
else
  xcrun devicectl list devices
  echo "To install: xcrun devicectl device install app --device <identifier above> \"$APP\""
fi
