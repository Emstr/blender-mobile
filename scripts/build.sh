#!/usr/bin/env bash
# Configure and compile. Exit code 75 means "out of time, run again to carry on".
#   CPU             oldest Apple chip the app must run on (default apple-m1)
#   THINLTO         1 = optimise across the whole program when linking
#   PGO             a merged .profdata, or GENERATE (see README)
#   BUILD_MINUTES   stop after this long, keeping the compiler cache
#   USE_CCACHE      1 = keep a compiler cache (cloud builds; changes ccache's settings)
#   TEAM, BUNDLE_ID sign with this Apple team; without TEAM the app is left unsigned
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$ROOT/work}
CPU=${CPU:-apple-m1}
THINLTO=${THINLTO:-0}
PGO=${PGO:-}
BUILD_MINUTES=${BUILD_MINUTES:-0}
USE_CCACHE=${USE_CCACHE:-0}
TEAM=${TEAM:-}
BUILD=$WORK/build
cache_stats() { if [[ $USE_CCACHE == 1 ]]; then ccache --show-stats; fi; }

if [[ $USE_CCACHE == 1 ]]; then
  # Set in ccache's own file: the tools build runs with an empty environment.
  ccache --set-config=max_size="${CCACHE_LIMIT:-4500M}"
  ccache --set-config=compression_level=5
  ccache --set-config=base_dir="$WORK"
  ccache --set-config=sloppiness=pch_defines,time_macros,include_file_mtime,include_file_ctime,modules
  ccache --zero-stats >/dev/null
fi

# Precompiled headers are off with the cache because they defeat the cache between machines.
cmake -S "$WORK/src" -B "$BUILD" -G Xcode \
  -DCMAKE_BUILD_TYPE=Release \
  -DAPPLE_TARGET_DEVICE=ios \
  -DAPPLE_IOS_CPU="$CPU" \
  -DWITH_IOS_THINLTO="$([[ $THINLTO == 1 ]] && echo ON || echo OFF)" \
  -DAPPLE_IOS_PGO="$PGO" \
  -DWITH_COMPILER_CCACHE="$([[ $USE_CCACHE == 1 ]] && echo ON || echo OFF)" \
  -DWITH_COMPILER_PRECOMPILED_HEADERS="$([[ $USE_CCACHE == 1 ]] && echo OFF || echo ON)" \
  -DWITH_GTESTS=OFF

if [[ -n $TEAM ]]; then
  SIGN=(-allowProvisioningUpdates -allowProvisioningDeviceRegistration
    "DEVELOPMENT_TEAM=$TEAM" "PRODUCT_BUNDLE_IDENTIFIER=${BUNDLE_ID:?set BUNDLE_ID with TEAM}"
    CODE_SIGN_STYLE=Automatic "CODE_SIGN_IDENTITY=Apple Development")
else
  SIGN=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=)
fi

LOG=$WORK/xcodebuild.log
xcodebuild -project "$BUILD/Blender.xcodeproj" -target install \
  -configuration Release -sdk iphoneos \
  -jobs "${JOBS:-$(sysctl -n hw.ncpu)}" \
  "${SIGN[@]}" \
  COMPILER_INDEX_STORE_ENABLE=NO CLANG_ENABLE_EXPLICIT_MODULES=NO \
  GCC_GENERATE_DEBUGGING_SYMBOLS=NO \
  -PBXBuildsContinueAfterErrors=YES \
  build >"$LOG" 2>&1 &
pid=$!

start=$SECONDS
while kill -0 "$pid" 2>/dev/null; do
  sleep 60
  mins=$(( (SECONDS - start) / 60 ))
  if (( mins % 10 == 0 )); then
    echo "$mins min, $(grep -cE '^(CompileC|SwiftCompile)' "$LOG" || true) files, $(df -h "$WORK" | awk 'NR==2{print $4}') free"
  fi
  if (( BUILD_MINUTES > 0 && mins >= BUILD_MINUTES )); then
    echo "Out of time after $mins min; the cache keeps what was compiled."
    kill -INT "$pid"; wait "$pid" || true
    cache_stats
    exit 75
  fi
done

rc=0; wait "$pid" || rc=$?
cache_stats
if (( rc != 0 )); then
  echo "==> Build failed. Errors:"
  grep -nE "(error:|Undefined symbols|ld: |CMake Error|Killed)" "$LOG" | head -60 || true
  tail -40 "$LOG"
  exit 1
fi
APP=$BUILD/bin/Release/Blender.app
[[ -x $APP/Blender ]] || { echo "no app at $APP" >&2; exit 1; }
