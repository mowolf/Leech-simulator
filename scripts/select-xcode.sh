#!/bin/bash
set -euo pipefail
xcode=$(for app in /Applications/Xcode*.app; do
  version=$(defaults read "$app/Contents/Info" CFBundleShortVersionString 2>/dev/null) || continue
  if [[ "$version" == 27.* || "$version" == 27 ]]; then printf '%s %s\n' "$version" "$app"; fi
 done | sort -V | tail -1 | cut -d' ' -f2-)
if [[ -z "$xcode" ]]; then
  echo '::error::Xcode 27 is required. Configure an xcode-27 runner with Xcode 27 installed.'
  exit 1
fi
sudo xcode-select -s "$xcode/Contents/Developer"
xcodebuild -version
sdk=$(xcrun --sdk iphoneos --show-sdk-version)
[[ "${sdk%%.*}" -ge 27 ]] || { echo '::error::iOS 27 SDK missing'; exit 1; }
