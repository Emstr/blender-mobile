#!/bin/bash
# Try the port's icon, simpler forms of it, and a plain picture with Apple's icon compiler.
cd "$(dirname "$0")" || exit 1
try() { # name, target, file
  local out; out=$(mktemp -d); mkdir "$out/app"
  perl -e 'alarm 120; exec @ARGV' xcrun actool "$3" --compile "$out/app" --output-format human-readable-text \
    --errors --warnings --app-icon SHARiT --output-partial-info-plist "$out/p.plist" --platform iphoneos \
    --minimum-deployment-target "$2" --target-device iphone --target-device ipad --development-region en >"$out/log" 2>&1
  local rc=$?
  echo "## $1 (iOS $2): exit $rc, files: $(cd "$out/app" && find . -type f | tr '\n' ' ')"
  grep -E "error|exception|warning|nil" "$out/log" | head -4 | cut -c1-300
  [ -f "$out/app/Assets.car" ] && plutil -p "$out/p.plist" | head -30
}
variant() { mkdir -p "v/$1"; cp -R SHARiT.icon "v/$1/"; python3 - "v/$1/SHARiT.icon/icon.json" "$1" <<'P'
import json,sys
p,k=sys.argv[1:]; d=json.load(open(p)); g=d["groups"][0]; l=g["layers"][0]
def gradient():
  for f in d["fill-specializations"]: f["value"]={"automatic-gradient":f["value"]["linear-gradient"][1]}
def looks():
  for o in (d,l): o["fill-specializations"]=o["fill-specializations"][:1]
def effects():
  for n in ("lighting","specular","blur-material","shadow","translucency"): g.pop(n,None)
if k in("gradient","all"): gradient()
if k in("looks","all"): looks()
if k in("effects","all"): effects()
if k=="lighting": g.pop("lighting")
json.dump(d,open(p,"w"))
P
try "$1" 16.00 "v/$1/SHARiT.icon"; }
xcrun simctl list runtimes; system_profiler SPDisplaysDataType | grep -iE "chipset|metal"
try original 16.00 SHARiT.icon
try original 26.0 SHARiT.icon
for k in gradient looks effects lighting all; do variant $k; done
try picture 16.00 SHARiT.xcassets
for x in /Applications/Xcode_26*.app; do [ -L "$x" ] || { echo "$x"; DEVELOPER_DIR=$x/Contents/Developer try original 16.00 SHARiT.icon; }; done
