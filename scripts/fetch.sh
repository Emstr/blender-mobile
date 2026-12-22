#!/usr/bin/env bash
# Get the pinned source, its data files and both library sets into $WORK/src.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$ROOT/work}
# shellcheck source=/dev/null
source "$ROOT/versions.env"
SRC=$WORK/src
mkdir -p "$WORK"

git lfs install --skip-repo
if [[ ! -d $SRC/.git ]]; then
  GIT_LFS_SKIP_SMUDGE=1 git clone --quiet --depth 1 --branch "$SOURCE_TAG" "$SOURCE_REPO" "$SRC"
fi
cd "$SRC"
[[ $(git rev-parse HEAD) == "$SOURCE_COMMIT" ]] || { echo "tag $SOURCE_TAG no longer points at $SOURCE_COMMIT" >&2; exit 1; }

echo "==> Data files"
DATA=(release/datafiles assets scripts release/darwin)
git lfs pull --include="$(IFS=,; echo "${DATA[*]}")" --exclude=""
if git grep -lI "^version https://git-lfs.github.com/spec" -- "${DATA[@]}"; then
  echo "the data files above were not downloaded" >&2; exit 1
fi

echo "==> macOS libraries (for the build's own tools)"
git -c submodule.lib/macos_arm64.update=checkout submodule update --init --checkout --depth 1 lib/macos_arm64
# The checkout holds the files; git's second copy only takes disk space.
rm -rf .git/modules/lib/macos_arm64/lfs .git/lfs

echo "==> iOS libraries"
if [[ ! -d lib/ios_arm64 ]]; then
  curl -fsSL --retry 4 -o "$WORK/libs.tar.xz" "$IOS_LIBS_URL"
  echo "$IOS_LIBS_SHA256  $WORK/libs.tar.xz" | shasum -a 256 -c -
  tar -xJf "$WORK/libs.tar.xz" -C lib
  rm "$WORK/libs.tar.xz"
fi
[[ -d lib/ios_arm64 ]] || { echo "the iOS library archive did not hold ios_arm64/" >&2; exit 1; }
# Two of the libraries' CMake files name folders on the computer that built them.
OLD=/Users/arshlevon/Developer/build_ios_5.3/deps_arm64/Release
{ grep -rlF "$OLD" lib/ios_arm64 --include='*.cmake' || true; } | while IFS= read -r f; do
  OLD=$OLD NEW=$SRC/lib/ios_arm64 perl -pi -e 's/\Q$ENV{OLD}\E/$ENV{NEW}/g' "$f"
done
if grep -rn "/Users/arshlevon" lib/ios_arm64 --include='*.cmake'; then
  echo "the library files above still name another computer" >&2; exit 1
fi

echo "==> Patches"
for p in "$ROOT"/patches/*.patch; do
  if git apply --reverse --check "$p" 2>/dev/null; then continue; fi
  git apply "$p"
done
