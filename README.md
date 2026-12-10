# Leech, Please. — Godot 3D

A ground leech, a Thai jungle, and a wildly overdramatic breakfast. The game now runs in **Godot 4.7.2**, replacing the SwiftUI/SpriteKit prototype.

## Run the game

Open `game/project.godot` in Godot **4.7.2**, then press Play. No asset downloads or plugins are needed. Procedural 3D meshes create the jungle, buffalo, tourist, guide, and leech.

```sh
godot --path game --editor --import --quit
godot --path game
```

## Controls

Choose **Enter the jungle**. Hold the lower-left thumb zone to release/control the tail, or the lower-right zone for the head. Slide away from the initial finger position to steer in that direction; keep holding to continue movement. Release to latch onto a nearby ground or host collision surface. Alternate ends to inch forward, or use both fingers to move both ends freely. Yellow indicates a latched sucker.

The input uses Godot screen-touch IDs directly. Each finger retains its endpoint even if it crosses the center line. Large thumb zones avoid tapping tiny moving body parts. Mouse dragging controls one endpoint for desktop testing. Escape pauses; R restarts. App backgrounding clears touch ownership and pauses.

Feed on all three hosts to complete breakfast. Each host supplies up to 100 points. Only a sucker explicitly attached to the host awards blood.

## Engine and physics

- True 3D perspective camera with smooth follow, directional lighting, shadows, modeled hosts and jungle scenery.
- Eleven `RigidBody3D` segments, ten `PinJoint3D` joints, collision shapes, continuous collision detection, and Godot gravity.
- Latched suckers freeze to surfaces; released suckers follow smoothly filtered thumbstick velocity with a small ground-clearance lift. Physics runs at 120 Hz with interpolation.
- Native iOS uses Godot's Mobile renderer and Metal. Desktop uses the Compatibility renderer to support software-rendered Cloud previews.
- Scene: `game/jungle.tscn`; world, controls and physics: `game/scripts/jungle.gd`.

## Test

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game -- --smoke
```

The smoke test injects two screen-touch events through Godot's viewport, verifies separate endpoint ownership and movement, releases the fingers, latches onto a real host collision body, checks feeding, and verifies paused physics. It exits nonzero on timeout/failure. This ran successfully on Linux with Godot 4.7.2. Rendered 3D gameplay was also inspected locally. Device feel, thermal performance, and iOS export require native/device validation.

## iOS / TestFlight

The app remains iOS 27, landscape and full screen on iPhone/iPad. CI uses the `xcode-27` runner from Peaker, downloads matching Godot editor/export templates, exports a native Xcode project, builds for generic iOS, and conditionally archives/signs/uploads on `main`. The native Swift prototype and XcodeGen configuration are removed; edit the Godot project instead. Generated Xcode output is ignored.

See [signing setup](docs/SIGNING.md). Existing secret names and bundle ID remain valid. The Godot migration must complete its own native CI validation before claiming TestFlight availability.

## Current scope

This is the first playable 3D engine build: static stylized hosts, one jungle clearing, feeding, pause/restart, and two-finger controls. Further art, animation, audio, crawling host behavior, accessibility, and on-device control tuning remain. Godot is MIT licensed; attribution is bundled in `game/assets/GODOT_LICENSE.txt`.
