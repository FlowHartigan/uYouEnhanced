#!/usr/bin/env bash
set -euo pipefail
source_dir="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:?result directory required}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp -R "$source_dir/Simulator/." "$work/"
mkdir -p "$work/Logo" "$work/Resources"
cp "${HARTZTUBE_REFERENCE_LOGO:-$source_dir/HomeLogo.m}" "$work/Logo/HomeLogo.m"
cp "$source_dir/LogoMatch.h" "$work/Logo/"
python3 - "$work/Resources/youtube_logo.png" <<'PY'
import struct,sys,zlib
def chunk(kind, data):
    return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data))
w,h=96,24
header=struct.pack('>IIBBBBB',w,h,8,2,0,0,0)
pixels=(bytes(1)+bytes((190,0,0))*w)*h
with open(sys.argv[1],'wb') as f:
    f.write(bytes.fromhex('89504e470d0a1a0a')+chunk(b'IHDR',header)+chunk(b'IDAT',zlib.compress(pixels))+chunk(b'IEND',b''))
PY
cd "$work"
xcodegen generate --spec project.yml
xcrun simctl list devices available --json > "$out/simulators.json"
id="$(python3 - "$out/simulators.json" <<'PY'
import json,re,sys
devices=json.load(open(sys.argv[1]))['devices']
order=lambda s:tuple(map(int,re.findall(r'\d+',s.split('.iOS-')[1])))
for runtime in sorted((r for r in devices if '.iOS-' in r),key=order,reverse=True):
    match=next((d for d in devices[runtime] if d['isAvailable'] and d['name'].startswith('iPhone')),None)
    if match:
        print(match['udid'])
        break
else:
    raise SystemExit('No available iPhone simulator')
PY
)"
xcrun simctl boot "$id" || xcrun simctl list devices booted | grep -F "$id"
xcrun simctl bootstatus "$id" -b
extra=()
if [[ -n "${HARTZTUBE_TEST_ONLY:-}" ]]; then
    extra+=("-only-testing:$HARTZTUBE_TEST_ONLY")
fi
xcodebuild test -project WordmarkHarness.xcodeproj -scheme WordmarkHarness \
  -destination "id=$id" -parallel-testing-enabled NO \
  ${extra[@]+"${extra[@]}"} -resultBundlePath "$out/WordmarkHarness.xcresult" | tee "$out/xcodebuild.log"

