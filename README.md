# Leech, Please. — Godot 3D

A ground leech, a Thai jungle, and a wildly overdramatic breakfast. The game now runs in **Godot 4.7.2**, replacing the SwiftUI/SpriteKit prototype.

## Run the game

Open `game/project.godot` in Godot **4.7.2**, then press Play. No asset downloads or plugins are needed. Procedural 3D meshes create the jungle, buffalo, tourist, guide, and leech.

```sh
godot --path game --editor --import --quit
godot --path game
```

## Controls

Choose **Enter the jungle**. Hold the lower-left thumb zone to release/control the tail, or the lower-right zone for the head. Aim away from the initial finger position to request a stroke. One sucker remains planted while the other reaches, with a visible belly arch during contraction. Hold both pads to alternate head and tail automatically. Release the pads to rest and feed. A stroke finishes by attaching to the collision surface; there is no continuous sliding velocity. Yellow indicates a latched sucker.

The input uses Godot screen-touch IDs directly. Each finger retains its endpoint even if it crosses the center line. Large thumb zones avoid tapping tiny moving body parts. Mouse dragging controls one endpoint for desktop testing. Escape pauses; R restarts. App backgrounding clears touch ownership and pauses.

Feed on all three hosts to complete breakfast. Each host supplies up to 100 points. Only a sucker explicitly attached to the host awards blood.

## Engine and physics

- True 3D perspective camera with smooth follow, directional lighting, shadows, modeled hosts and jungle scenery.
- Eleven small collision bodies form the leech. An alternating kinematic stride solver keeps one sucker planted, eases the free end through an arc, and poses the intermediate segments into a contraction arch. Godot collision queries place the sucker onto real ground/host surfaces.
- Leech size is about one quarter of the original, and a close, low follow camera brings the action down to the forest floor. The camera checks for obstruction by hosts. Physics updates run at 120 Hz with interpolation.
- Hosts wander with animated leg movement. Attached suckers store host-local coordinates and ride along with their host.
- Feeding creates blood droplets, small fleshy wound clots, and bounded ground pools. Wounds follow the host. Wet suction sounds play while feeding; attachment has its own pop. **Blood** and **Sound** toggles are in the HUD. Samples are original deterministic synthesis; regenerate with `python3 scripts/generate-audio.py`.
- Native iOS uses Godot's Mobile renderer and Metal. Desktop uses the Compatibility renderer to support software-rendered Cloud previews.
- Scene: `game/jungle.tscn`; world, controls and physics: `game/scripts/jungle.gd`.

## Test

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game -- --smoke
```

The smoke test checks a stationary planted sucker, a raised belly, end-of-stroke latching, repeated alternating strides with two held pads, moving-host transport, feeding, blood emission, loaded audio samples, and pause behavior. It exits nonzero on timeout/failure. This ran successfully on Linux with Godot 4.7.2. Rendered 3D gameplay was also inspected locally. Device feel, thermal performance, and iOS export require native/device validation.

## iOS / TestFlight

The app remains iOS 27, landscape and full screen on iPhone/iPad. CI uses the `xcode-27` runner from Peaker, downloads matching Godot editor/export templates, exports a native Xcode project, builds for generic iOS, and conditionally archives/signs/uploads on `main`. The native Swift prototype and XcodeGen configuration are removed; edit the Godot project instead. Generated Xcode output is ignored.

See [signing setup](docs/SIGNING.md). Existing secret names and bundle ID remain valid. The Godot migration must complete its own native CI validation before claiming TestFlight availability.

## Current scope

This is the first playable 3D engine build: wandering stylized hosts, one jungle clearing, anchored crawling, blood effects and suction audio, feeding, pause/restart, and two-finger controls. Further art polish, broader accessibility, and on-device gait/camera tuning remain. Godot is MIT licensed; attribution is bundled in `game/assets/GODOT_LICENSE.txt`.

## Monsoon atmosphere and predators

The clearing now has wet procedural mud shading, cool canopy light and warm rim light, distance mist, rain particles, a soft vignette, rare sheet lightning, and a rain sound bed. Instanced wind-bent foliage, fern/banana rosettes, buttress-root trees, layered crowns and hanging vines frame the forest floor. Materials and lighting retain the original stylized characters.

Two hunting birds patrol overhead. Crawling in detection range starts an amber **BIRD WATCHING** warning and threat meter. Continuing for 1.8 seconds triggers a visible dive; continuing through the 1.25-second swoop lets the bird eat you. **Release BOTH pads and stay still:** 0.65 seconds of stillness makes the bird retreat, including during a dive. Merely riding a host, feeding, camera movement, and weather never count as player movement. The first six seconds are safe. Defeat opens a retry screen; pause freezes predator logic and stops ambience.

`game/scripts/atmosphere.gd` owns weather, vegetation, styling, audio and bird presentation. `game/scripts/bird_brain.gd` contains deterministic detection/attack/retreat logic. `game/shaders/` contains ground, foliage and vignette shading. The smoke test covers attraction, stillness escape, dive cancellation and defeat as well as the existing crawl/feeding checks. Rain and bird sounds are original synthesized samples generated by `scripts/generate-audio.py`.

The desktop Compatibility renderer and iOS Mobile/Metal renderer share these effects; the design avoids volumetric fog, SSAO, and expensive screen-space effects. A headless smoke test verifies logic/resource loading; final appearance and performance still need rendered/device review.
