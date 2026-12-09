# Leech, Please.

A tiny ground leech. A Thai jungle. An unnecessarily dramatic breakfast.

Native landscape iPhone/iPad game starter for **iOS 27**, written in Swift with SwiftUI and **SpriteKit**. Original vector scenery and emoji placeholders keep the prototype asset-free. No dependencies in the app, accounts, networking, or signing credentials.

## Run

Requires macOS, Xcode with an iOS 27 SDK, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate
open LeechSimulator.xcodeproj
```

Choose the LeechSimulator scheme and a landscape iPhone simulator. For a physical device, select your development team in Signing & Capabilities and use a bundle identifier registered to that team. `project.yml` is the source of truth; generated Xcode projects are ignored. Apply durable settings there.

The deployment target is intentionally 27.0, as requested. This starter does not assume an iOS 27 SDK is installed on GitHub-hosted runners: CI checks the SDK first and explains the requirement if the runner is older. Select a compatible runner/Xcode when available. No iOS 27-specific APIs are required by the current gameplay.

## Play

Touch either pink sucker (the head has eyes), drag it within the body's reach, and release near the ground or a host to latch. Yellow outlines indicate attached suckers; white indicates finger control. Each finger owns its sucker until release. Alternate fingers to inch along or release both to fall. Cancelled touches release their ownership too.

Latch either end onto the buffalo, tourist, and jungle guide. Each host supplies 100 breakfast points; all three complete the round. Tap after victory to restart. Targets are stationary in this first physics playground. Feeding is cartoon color and text, with no graphic injury.

## Why SpriteKit?

SpriteKit is Apple's native 2D engine, with built-in gravity, rigid bodies, collision masks, spring joints, fixed joints, and maximum-distance joints. Nine physics segments create the leech; spring and limit joints let it stretch without separating. Fixed joints model sucker attachment. SwiftUI hosts the scene. This fits a small tactile iOS game without the size and integration overhead of a cross-platform engine.

## Project map

- `LeechSimulator/JungleScene.swift`: jungle, segmented body, touch ownership, attachment, feeding and restart.
- `LeechSimulator/LeechSimulatorApp.swift`: SwiftUI entry point and SpriteKit host.
- `project.yml`: repeatable Xcode project configuration.
- `.github/workflows/ios.yml`: unsigned simulator build on macOS; no signing secrets needed.
- `docs/SIGNING.md`: later device distribution setup.

## Validation and next steps

This scaffold was created in Linux without Xcode or Swift. Native compilation, simulator rendering, and two-finger play have **not** been verified here. CI performs the first native build once a runner with the required SDK is available.

On a device, check: two simultaneous touches stay assigned to different ends; attached ends remain fixed; free ends obey gravity; joints stay connected; release latches only near surfaces; each host stops giving points at 100; all three finish the round; restart resets progress; landscape layout fits iPhone and iPad; interruption/cancelled touches leave no stuck input.

Next: tune reach, spring stiffness and touch feel on hardware; add crawling hosts, rain, sound, haptics, and dramatic camera moments; replace emoji with original character art; add an app icon and accessibility/settings before distribution. This is a playable starter, not an App Store-ready release.
