#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
ffmpeg -v error -f lavfi -i color=c=black:s=64x64:r=12:d=1 \
    -f lavfi -i sine=frequency=440:duration=1 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest "$tmp/muxed.mp4"
ffmpeg -v error -i "$tmp/muxed.mp4" -an -c copy "$tmp/video-only.mp4"
ffmpeg -v error -i "$tmp/muxed.mp4" -vn -c copy "$tmp/audio-only.m4a"
printf 'not a media file' > "$tmp/corrupt.mp4"
touch "$tmp/empty.mp4"
if [[ "${1:-}" == "--fixtures-only" ]]; then
    [[ "$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$tmp/muxed.mp4" | paste -sd ',' -)" == 'video,audio' ]]
    [[ "$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$tmp/video-only.mp4")" == 'video' ]]
    [[ "$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$tmp/audio-only.m4a")" == 'audio' ]]
    ! ffprobe -v quiet "$tmp/corrupt.mp4"
    ! ffprobe -v quiet "$tmp/empty.mp4"
    ! test -e "$tmp/missing.mp4"
    printf '6 media fixtures verified\n'
    exit 0
fi
xcrun clang -fobjc-arc -Wno-deprecated-declarations -I Sources -framework Foundation \
    -framework AVFoundation -framework CoreMedia Sources/UYTLocalMedia.m Tests/UYTLocalMediaTest.m \
    -o "$tmp/local-media-test"
"$tmp/local-media-test" "$tmp"
