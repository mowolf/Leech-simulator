# Leech, Please.

A tiny ground leech. A Thai jungle. An unnecessarily dramatic breakfast.

Native landscape iPhone/iPad game starter for **iOS 27**, written in Swift with SwiftUI and **SpriteKit**. Original vector scenery and emoji placeholders keep the prototype asset-free. No third-party app dependencies, accounts, or networking. A local Swift package contains testable gameplay rules.

## Run

Requires macOS, Xcode with an iOS 27 SDK, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate
open LeechSimulator.xcodeproj
```

Choose the LeechSimulator scheme and a landscape iPhone simulator. For a physical device, select your development team in Signing & Capabilities and use a bundle identifier registered to that team. `project.yml` is the source of truth; generated Xcode projects are ignored. Apply durable settings there.

The deployment target stays 27.0, as requested. CI uses the same `xcode-27` runner label and version-based Xcode selection as Peaker. That runner must be available to this repository. The workflow tests the rules, builds the simulator app, and uploads main-branch builds to TestFlight when signing secrets are configured. See [TestFlight setup](docs/SIGNING.md).

## Play

Choose **Enter the jungle**. Touch either pink sucker (the head has eyes), drag it within the body's reach, and release near the ground or a host to latch. Yellow outlines indicate attached suckers; white indicates finger control. Each finger owns its sucker until release. Alternate fingers to inch along or release both to fall. Cancelled touches release their ownership too. Pause/resume and restart are available from the pause menu; backgrounding automatically pauses and clears finger ownership.

Latch either end onto the buffalo, tourist, and jungle guide. Ground attachments never award blood; each sucker records which host it is attached to. Host meters display progress. Each host supplies 100 breakfast points; all three complete the round. Tap after victory to restart. Targets are stationary in this first physics playground. Feeding is cartoon color and text, with no graphic injury.

## Why SpriteKit?

SpriteKit is Apple's native 2D engine, with built-in gravity, rigid bodies, collision masks, spring joints, fixed joints, and maximum-distance joints. Nine physics segments create the leech; spring and limit joints let it stretch without separating. Fixed joints model sucker attachment. SwiftUI hosts the scene. This fits a small tactile iOS game without the size and integration overhead of a cross-platform engine.

## Project map

- `LeechSimulator/JungleScene.swift`: jungle, segmented body, touch ownership, attachment, feeding and restart.
- `LeechSimulator/LeechSimulatorApp.swift`: SwiftUI entry point and SpriteKit host.
- `project.yml`: repeatable Xcode project configuration.
- `Packages/LeechCore`: attachment geometry and capped meal accounting with XCTest coverage.
- `.github/workflows/ios.yml`: Xcode 27 tests/build and conditional TestFlight upload.
- `scripts/`: Xcode selection and archive/upload scripts.
- `LeechSimulator/Assets.xcassets`: original opaque app icon.
- `docs/SIGNING.md`: later device distribution setup.

## Validation and next steps

This scaffold was created in Linux without Xcode or Swift. Local native compilation, simulator rendering, and two-finger play cannot run here. CI is the native validation source; see the latest Actions run for results. Shell syntax, YAML/asset structure, and the app icon are checked locally.

Run rules tests on a Swift-equipped machine:

```sh
swift test --package-path Packages/LeechCore
```

On a device, check: two simultaneous touches stay assigned to different ends; attached ends remain fixed; free ends obey gravity; joints stay connected; release latches only near surfaces; each host stops giving points at 100; all three finish the round; restart resets progress; landscape layout fits iPhone and iPad; interruption/cancelled touches leave no stuck input.

Next: tune reach, spring stiffness and touch feel on hardware; add crawling hosts, rain, sound, haptics, and dramatic camera moments; replace emoji with original character art; add audio/settings and broader accessibility before distribution. This is a playable starter, not an App Store-ready release.
