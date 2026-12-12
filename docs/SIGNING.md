# TestFlight setup

The workflow follows [Peaker's Xcode 27 setup](https://github.com/mowolf/peaker/blob/master/.github/workflows/ios.yml): `xcode-27` runners, an unsigned archive, and App Store Connect API authentication for cloud-managed distribution signing. No P12 certificate is required by this path. The Godot game retains an iOS 27 minimum. The workflow downloads Godot 4.7.2 and matching iOS templates, exports `build/ios/LeechSimulator.xcodeproj`, and then builds/archives that project. XcodeGen is no longer used.

## One-time setup

1. Make an `xcode-27` runner available to this repository, as for Peaker. The label is used literally; it must resolve to a runner with Xcode 27 and the iOS 27 SDK. The selection script checks actual Xcode versions rather than assuming an application filename.
2. Register an explicit App ID for `com.mowolf.leech-simulator` in the Apple Developer portal and create the corresponding iOS app record in App Store Connect. Alternatively set the GitHub Actions repository variable `IOS_BUNDLE_ID` to your registered identifier. Set the same identifier locally for device builds.
3. Add these **repository or accessible organization secrets** under GitHub Settings → Secrets and variables → Actions. Secrets on UV/Peaker are not automatically available to another repository.

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | Apple Developer team ID |
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | API issuer ID |
| `APP_STORE_CONNECT_PRIVATE_KEY` | Raw `.p8` contents or base64-encoded `.p8` |

Use a key/account with access to this app and permission for cloud-managed distribution signing (the Admin role used by the reference workflow). Cloud-managed signing must be enabled/available for the team. If Apple cannot provision/sign automatically, the export step reports the failure; the workflow does not create development certificates on each run.

## What runs

- Pull requests: Godot multitouch/physics/feeding smoke test and unsigned iOS device build; no upload.
- Pushes to `main`: Godot smoke test/native iOS build, then archive/sign/upload when all four secrets are present.
- Actions → iOS → Run workflow on `main`: the TestFlight checkbox controls upload.
- Missing signing secrets: build still runs, upload reports that it was skipped.
- Build numbers use `github.run_number`. A re-run keeps the same build number; if Apple already accepted that build, start a new workflow run instead.

The private key is written to a mode-restricted temporary directory and removed by an EXIT trap even when archive/export fails. Key material is never committed. The game uses no special entitlements or app extensions, so it needs none of Peaker's HealthKit entitlement handling. Godot's generated Xcode project supplies its engine libraries. Keep editor and export templates at the exact same version.

After upload, wait for Apple processing, complete any required TestFlight beta metadata, and assign testers in App Store Connect. Upload success does not mean Apple has completed processing or approved external testing.

The TestFlight archive/sign/upload step now runs on the same runner after the native build, avoiding the separate-runner queue cancellation seen in build 10. Only trusted main-branch pushes or explicitly enabled main-branch manual runs expose signing secrets to that step.
