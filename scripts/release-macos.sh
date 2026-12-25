#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$root/build/release"
output="$work/output"
derived="$work/derived"
version="$(sed -n 's/^MARKETING_VERSION = //p' "$root/apps/macos/Config.xcconfig")"
identity="Developer ID Application"
team="$(sed -n 's/^DEVELOPMENT_TEAM = //p' "$root/apps/macos/Config.xcconfig")"

: "${NOTARY_KEY_PATH:?}" "${NOTARY_KEY_ID:?}" "${NOTARY_ISSUER_ID:?}" "${SPARKLE_PRIVATE_KEY:?}"

rm -rf "$work"
mkdir -p "$output" "$work/image"

xcodebuild -quiet \
  -project "$root/apps/macos/Sori.xcodeproj" \
  -scheme Sori \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$derived" \
  -archivePath "$work/Sori.xcarchive" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="$identity" \
  DEVELOPMENT_TEAM="$team" \
  archive

cat > "$work/export.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>developer-id</string>
	<key>signingStyle</key>
	<string>manual</string>
	<key>signingCertificate</key>
	<string>$identity</string>
	<key>teamID</key>
	<string>$team</string>
</dict>
</plist>
PLIST

xcodebuild -quiet \
  -exportArchive \
  -archivePath "$work/Sori.xcarchive" \
  -exportOptionsPlist "$work/export.plist" \
  -exportPath "$work/image"
find "$work/image" -mindepth 1 -maxdepth 1 ! -name Sori.app -exec rm -rf {} +
codesign --verify --deep --strict "$work/image/Sori.app"
ln -s /Applications "$work/image/Applications"

image="$output/Sori-$version.dmg"
hdiutil create -quiet -volname Sori -srcfolder "$work/image" -format ULFO "$image"
codesign --sign "$identity" --timestamp "$image"
xcrun notarytool submit "$image" \
  --key "$NOTARY_KEY_PATH" \
  --key-id "$NOTARY_KEY_ID" \
  --issuer "$NOTARY_ISSUER_ID" \
  --wait --timeout 30m
xcrun stapler staple "$image"
spctl --assess --type open --context context:primary-signature "$image"

"$derived/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast" \
  --ed-key-file - \
  --download-url-prefix "https://github.com/ty91/sori/releases/download/v$version/" \
  --link "https://github.com/ty91/sori" \
  "$output" <<< "$SPARKLE_PRIVATE_KEY"
grep -q 'sparkle:edSignature=' "$output/appcast.xml"
