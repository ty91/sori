#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
products="$root/build/macos/Build/Products/Release"
destination="/Applications/Sori.app"

xcodebuild -quiet \
  -project "$root/apps/macos/Sori.xcodeproj" \
  -scheme Sori \
  -configuration Release \
  -derivedDataPath "$root/build/macos" \
  -allowProvisioningUpdates \
  build

if pkill -x Sori; then
  while pgrep -x Sori >/dev/null; do sleep 0.1; done
fi
ditto "$products/Sori.app" "$destination.new"
rm -rf "$destination"
mv "$destination.new" "$destination"
open "$destination"
