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

# iOS cannot save compiled Python inside the app, so without these every launch compiles it again.
# The files carry no dates to check, because unpacking and signing the app change them.
PY=$WORK/src/lib/macos_arm64/python/bin/python3.13
"$PY" -m compileall -q -f -j 0 --invalidation-mode unchecked-hash -s "$APP" "$APP/Assets" ||
  echo "(the files above are not compiled)"
py=$(find "$APP/Assets" -name '*.py' | wc -l) pyc=$(find "$APP/Assets" -name '*.cpython-313.pyc' | wc -l)
echo "compiled Python: $((pyc)) of $((py)) files"
(( pyc * 10 > py * 9 )) || { echo "too few Python files compiled" >&2; exit 1; }

zsh "$TOOLS/package_ipa.sh" "$APP" "$OUT/$NAME.ipa"
(cd "$OUT" && shasum -a 256 "$NAME.ipa" | tee "$NAME.ipa.sha256")
