#!/bin/bash
# Called only by the trusted main-branch TestFlight job after secret validation.
set -euo pipefail
: "${APPLE_TEAM_ID:?}" "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_PRIVATE_KEY:?}" "${RUNNER_TEMP:?}" "${BUILD_NUMBER:?}" "${BUNDLE_ID:?}"
key_dir=$(mktemp -d "$RUNNER_TEMP/leech-key.XXXXXX")
trap 'rm -rf "$key_dir"' EXIT
key="$key_dir/AuthKey.p8"
umask 077
if [[ "$ASC_PRIVATE_KEY" == *'BEGIN PRIVATE KEY'* ]]; then
  printf '%s\n' "$ASC_PRIVATE_KEY" > "$key"
else
  printf '%s' "$ASC_PRIVATE_KEY" | base64 --decode > "$key"
fi
openssl pkey -in "$key" -noout >/dev/null
archive="$RUNNER_TEMP/LeechSimulator.xcarchive"
xcodebuild archive -project build/ios/LeechSimulator.xcodeproj -scheme LeechSimulator \
  -configuration Release -destination 'generic/platform=iOS' -archivePath "$archive" \
  DEVELOPMENT_TEAM="$APPLE_TEAM_ID" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" CODE_SIGNING_ALLOWED=NO
# Generate the plist with a real serializer; team identifiers cannot alter its structure.
export EXPORT_OPTIONS_PATH="$RUNNER_TEMP/LeechExportOptions.plist"
python3 - <<'PY'
import os, plistlib
with open(os.environ['EXPORT_OPTIONS_PATH'], 'wb') as f:
    plistlib.dump(dict(method='app-store-connect', destination='upload',
                      teamID=os.environ['APPLE_TEAM_ID'], signingStyle='automatic',
                      uploadSymbols=True, manageAppVersionAndBuildNumber=False), f)
PY
xcodebuild -exportArchive -archivePath "$archive" \
  -exportOptionsPlist "$EXPORT_OPTIONS_PATH" -exportPath "$RUNNER_TEMP/leech-export" \
  -allowProvisioningUpdates -authenticationKeyPath "$key" \
  -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
printf 'Uploaded build %s of `%s`. TestFlight availability follows Apple processing.\n' "$BUILD_NUMBER" "$BUNDLE_ID" >> "$GITHUB_STEP_SUMMARY"
