#!/usr/bin/env bash
# Turn the built app into an unsigned .ipa, which the installer signs with your Apple ID.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$ROOT/work}
OUT=${OUT:-$WORK/out}
BUNDLE_ID=${BUNDLE_ID:-org.example.blendermobile}
BUILD_NUMBER=${BUILD_NUMBER:-1}
NAME=${NAME:-blender-mobile}
TOOLS=$WORK/src/release/ios/tools
mkdir -p "$OUT"

python3 "$TOOLS/package_testflight.py" "$WORK/build/bin/Release/Blender.app" "$WORK/app.xcarchive" \
  --bundle-id "$BUNDLE_ID" --build "$BUILD_NUMBER" --sign - --iphone
APP=$WORK/app.xcarchive/Products/Applications/Blender.app
zsh "$TOOLS/package_ipa.sh" "$APP" "$OUT/$NAME.ipa"
(cd "$OUT" && shasum -a 256 "$NAME.ipa" | tee "$NAME.ipa.sha256")
