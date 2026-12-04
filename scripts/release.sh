#!/usr/bin/env bash
# Builds Sumline (Release) and packages dist/Sumline-<version>.zip.
#
# Without credentials: an ad-hoc signed build. Gatekeeper blocks the first launch; users allow it in
# System Settings > Privacy & Security > Open Anyway (or run `xattr -dr com.apple.quarantine Sumline.app`).
#
# Maintainers with a Developer ID certificate can sign, notarize and staple:
#   xcrun notarytool store-credentials sumline-notary   # once; prompts for Apple ID / app-specific password
#   DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" NOTARY_PROFILE=sumline-notary scripts/release.sh
set -euo pipefail
cd "$(dirname "$0")/.."

project=(-project Sumline.xcodeproj -scheme Sumline -configuration Release)
version=$(xcodebuild "${project[@]}" -showBuildSettings | awk -F' = ' '/ MARKETING_VERSION /{print $2; exit}')
zip="dist/Sumline-$version.zip"
rm -rf build dist
mkdir -p dist

if [[ -n "${DEVELOPER_ID:-}" ]]; then
  team=$(sed -E 's/.*\(([A-Z0-9]+)\)$/\1/' <<<"$DEVELOPER_ID")
  xcodebuild "${project[@]}" -archivePath build/Sumline.xcarchive archive \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$DEVELOPER_ID" DEVELOPMENT_TEAM="$team" OTHER_CODE_SIGN_FLAGS=--timestamp
  app=build/Sumline.xcarchive/Products/Applications/Sumline.app
else
  xcodebuild "${project[@]}" -derivedDataPath build build \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
  app=build/Build/Products/Release/Sumline.app
fi

codesign --verify --deep --strict "$app"
# No resource forks or xattrs: AppleDouble ._ files break the signature when unzipped with `unzip`.
ditto -c -k --norsrc --noextattr --keepParent "$app" "$zip"

if [[ -n "${DEVELOPER_ID:-}" && -n "${NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "$zip" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$app"
  rm "$zip"
  ditto -c -k --norsrc --noextattr --keepParent "$app" "$zip"   # re-zip so the download carries the stapled ticket
  spctl --assess --type execute --verbose "$app"
fi

echo "Created $zip"
