#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
out="${1:-$PWD/simulator-results}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp -R "$root/Tests/SimulatorHarness/." "$work/"
mkdir -p "$work/Shared" "$work/Fixtures"
cp "$root/Sources/UYTDownloadsDB.xm" "$work/Shared/UYTDownloadsDB.mm"
cp "$root/Sources/"{UYTDownloadsDB.h,UYTLocalMedia.h,UYTLocalMedia.m,UYTLog.h,UYTPlaybackArtwork.h,UYTPlaybackArtwork.m} "$work/Shared/"
ffmpeg -v error -f lavfi -i color=c=blue:s=128x72:r=24:d=7 \
  -f lavfi -i sine=frequency=440:duration=7 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest "$work/Fixtures/fixture.mp4"
[[ "$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$work/Fixtures/fixture.mp4" | paste -sd ',' -)" == 'video,audio' ]]
if [[ "${SIMULATOR_FIXTURE_ONLY:-0}" == 1 ]]; then
  echo 'Synthetic H.264/AAC MP4 verified'
  exit 0
fi
cd "$work"
xcodegen generate --spec project.yml
xcrun simctl list devices available --json > "$out/simulators.json"
simulator="$(python3 - "$out/simulators.json" <<'PY'
import json,re,sys
devices=json.load(open(sys.argv[1]))["devices"]
ios=sorted((r for r in devices if ".iOS-" in r),key=lambda r: tuple(map(int,re.findall(r"\d+",r.split(".iOS-")[1]))),reverse=True)
for runtime in ios:
    phones=[d for d in devices[runtime] if d["isAvailable"] and d["name"].startswith("iPhone")]
    if phones:
        print(phones[0]["udid"])
        break
else:
    raise SystemExit("No iOS iPhone simulator found")
PY
)"
xcrun simctl boot "$simulator" || xcrun simctl list devices booted | grep -F "$simulator"
xcrun simctl bootstatus "$simulator" -b
xcodebuild test -project DumsTubeSimulatorHarness.xcodeproj -scheme PlaybackHarness \
  -destination "id=$simulator" -parallel-testing-enabled NO \
  -resultBundlePath "$out/PlaybackHarness.xcresult" | tee "$out/xcodebuild.log"
