#!/usr/bin/env bash
set -euo pipefail
out="${1:-DumsTubeLogo.dylib}"
src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
xcrun --sdk iphoneos clang -arch arm64 -miphoneos-version-min=13.0 \
  -fobjc-arc -Wall -Wextra -dynamiclib -framework UIKit -framework Foundation -framework CoreGraphics \
  -Wl,-install_name,@rpath/DumsTubeLogo.dylib "$src/HomeLogo.m" -o "$out"
[[ "$(xcrun lipo -archs "$out")" == arm64 ]]
xcrun otool -D "$out" | grep -Fx '@rpath/DumsTubeLogo.dylib'
