# Leech, Please. — Godot 3D

A ground leech, a Thai jungle, and a wildly overdramatic breakfast. The game now runs in **Godot 4.7.2**, replacing the SwiftUI/SpriteKit prototype.

## Run the game

Open `game/project.godot` in Godot **4.7.2**, then press Play. No asset downloads or plugins are needed. Procedural 3D meshes create the jungle, buffalo, tourist, guide, and leech.

```sh
godot --path game --editor --import --quit
godot --path game
```

## Controls

There are only **two direct drag areas** during play: left for the tail, right for the head. Touch an area to pick up that sucker. Drag to place it; dragging higher lifts it into the air, and dragging downward lowers it. A stationary finger holds the endpoint in place. There is no joystick velocity or automatic stepping.

Release an end against a surface to stick. Releasing in midair leaves it free to fall and attach on contact; it does not attach to distant surfaces. A planted sucker stays fixed, including in the local coordinates of a moving host. Pull the other end outward to stretch the leech thin, or bring it close to contract into a thicker body. Simultaneous fingers retain separate endpoint ownership and share a symmetric maximum-reach constraint.

The initial/resume screen and game-over retry button are lifecycle controls; pause, sound, gore, restart and keyboard gameplay controls have been removed from the play HUD. Backgrounding releases finger ownership and pauses the game.

## Engine and physics

- Godot 4.7.2, native iOS Mobile/Metal and desktop Compatibility rendering.
- A continuous, slightly flattened mesh gives the leech a tongue-like body rather than a chain of visible spheres. Its radius varies inversely with the square root of centerline length, keeping approximate volume as it stretches and contracts.
- Endpoint position smoothing, gravity for released ends, Godot surface sweeps/contact queries and exact moving-host anchors implement the sticky manipulation model.
- `game/scripts/elastic_skin.gd` builds the elastic skin; `game/shaders/leech_skin.gdshader` adds wet shading and fine body ribbing.
- `game/scripts/jungle.gd` manages direct finger ownership, contacts, feeding, camera and the six-second bird death scene.

## Test

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game -- --smoke
```

The smoke test checks a planted anchor, direct lift, a stationary held target, midair release/gravity, attachment on contact, elastic thickness, symmetric maximum reach, moving-host anchors, and the six-second death/game-over timing. It exits nonzero on timeout/failure. This ran successfully on Linux with Godot 4.7.2. Rendered 3D gameplay was also inspected locally. Device feel, thermal performance, and iOS export require native/device validation.

## iOS / TestFlight

The app remains iOS 27, landscape and full screen on iPhone/iPad. CI uses the `xcode-27` runner from Peaker, downloads matching Godot editor/export templates, exports a native Xcode project, builds for generic iOS, and conditionally archives/signs/uploads on `main`. The native Swift prototype and XcodeGen configuration are removed; edit the Godot project instead. Generated Xcode output is ignored.

See [signing setup](docs/SIGNING.md). Existing secret names and bundle ID remain valid. The Godot migration must complete its own native CI validation before claiming TestFlight availability.

## Current scope

This is the first playable 3D engine build: wandering stylized hosts, one jungle clearing, direct elastic manipulation, blood effects and suction audio, feeding, pause/restart, and two-finger controls. Further art polish, broader accessibility, and on-device gait/camera tuning remain. Godot is MIT licensed; attribution is bundled in `game/assets/GODOT_LICENSE.txt`.

## Monsoon atmosphere and predators

The clearing now has wet procedural mud shading, cool canopy light and warm rim light, distance mist, rain particles, a soft vignette, rare sheet lightning, and a rain sound bed. Instanced wind-bent foliage, fern/banana rosettes, buttress-root trees, layered crowns and hanging vines frame the forest floor. Materials and lighting retain the original stylized characters.

Two hunting birds patrol overhead. Crawling in detection range starts an amber **BIRD WATCHING** warning and threat meter. Continuing for 1.8 seconds triggers a visible dive; continuing through the 1.25-second swoop lets the bird eat you. **Release BOTH pads and stay still:** 0.65 seconds of stillness makes the bird retreat, including during a dive. Merely riding a host, feeding, camera movement, and weather never count as player movement. The first six seconds are safe. Defeat opens a retry screen; pause freezes predator logic and stops ambience.

`game/scripts/atmosphere.gd` owns weather, vegetation, styling, audio and bird presentation. `game/scripts/bird_brain.gd` contains deterministic detection/attack/retreat logic. `game/shaders/` contains ground, foliage and vignette shading. The smoke test covers attraction, stillness escape, dive cancellation and defeat as well as the existing crawl/feeding checks. Rain and bird sounds are original synthesized samples generated by `scripts/generate-audio.py`.

The desktop Compatibility renderer and iOS Mobile/Metal renderer share these effects; the design avoids volumetric fog, SSAO, and expensive screen-space effects. A headless smoke test verifies logic/resource loading; final appearance and performance still need rendered/device review.

## Bird kill sequence

A successful attack now plays for **six seconds** before the game-over menu: two pecks, lifting/stretching the leech, swallowing, and a final close camera hold. Input and other bird attacks are disabled during the scene. The player can retry only once it finishes. Bird warnings and the stillness escape mechanic remain; a held but stationary endpoint does not count as crawling.

TestFlight signing/upload reuses the successful build runner, avoiding a second `xcode-27` queue allocation. The trusted-main-branch upload gate and existing secret names are unchanged.

## Expanded rainforest and evolution

The map is **80×80 metres** (6.25× the original ground area), with denser plants, mossy bark/stone shaders, frog pools, stepping rocks and fallen logs. Trees, vines, large plants, logs and rocks have collision surfaces that the suckers can attach to. Decorative instanced ground foliage remains visual. The two direct drag areas are unchanged: drag higher to climb, release against a surface to anchor.

There are **14 hosts** across the forest: two buffalo, a tourist, the guide, frogs, geckos/lizards and wild pigs. Actual body-part collision shapes replace the large host boxes. Exposed skin feeds; boots, clothing and horns do not. The guide wears high **leech socks** with a protected cuff: climb above it to exposed knee/arm/head skin before feeding. Moving hosts carry attached suckers.

Each run starts at **0.4× size**. Small frogs/lizards can be fed on immediately; larger hosts require growth before their skin can be pierced. Blood increases body length/thickness, sucker size, reach and camera distance gradually, up to 1.7×. Every unit of blood also earns XP. Level-ups award evolution points and offer a paused choice when you rest outside a bird warning:

- **Sticky Suckers**: +12% elastic reach per rank.
- **Hungry Gut**: +20% feeding speed per rank.
- **Quiet Skin**: slower human awareness per rank.

Each upgrade has five ranks. XP, levels, unspent points and upgrades save locally in `user://leech_profile.cfg` on upgrades, pause/backgrounding and defeat. A fresh run resets size/blood and host meals, while upgrades persist. There are no purchases or network accounts. The smoke test uses a nonpersistent profile.

Humans accumulate awareness while you are attached, faster if you move or grow large. A warning appears before they notice fully; once noticed, they flick you outward with a short airborne recovery. Detaching lets awareness fall. Stealth delays detection. A run's feast completes only after all 14 hosts are drained, allowing continued exploration and growth beyond the old three-host goal.

Implementation: `progression.gd` owns XP, growth, purchases and local saves; `host_ecology.gd` owns anatomy, protected surfaces, species and human awareness; `world_expansion.gd` installs climbable surfaces and landmarks. The smoke test checks tiny spawning, all species, real frog feeding, growth/XP/upgrades, log collision, sock protection, exposed-skin feeding, moving-host anchors and throw-off, plus the retained bird death sequence.
