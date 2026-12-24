# Leech, Please. — Godot 3D

A fast 3D survival game about a very small leech in a very crowded Thai jungle. Eat bugs, level up, bite bigger animals, avoid being swallowed, and carry your bloodline into the next run. Built in **Godot 4.7.2** with procedural meshes and synthesized audio: no asset downloads or plugins.

## Run the game

Open `game/project.godot` in Godot **4.7.2** and press Play, or:

```sh
godot --path game --editor --import --quit
godot --path game
```

## Controls

The left half of the screen holds the tail, the right half the head. Either thumb can do everything:

- **Flick** to lunge. The whole body springs that way, biting through pests without taking damage.
- **Drag** to place one sucker while the other stays planted. **Keep holding** past full stretch and the leech slithers on, climbing bark, stone and animals.
- **Touch exposed skin** to latch and feed. Feeding is automatic; flick to leave.
- **Tap repeatedly** when something has you in its mouth.

A mouse works the same way on desktop. The pause button is top right; backgrounding pauses and saves.

## A run

Runs last about five minutes and end with a boss. Weapons fire by themselves; you steer.

| Size | On the menu | Hunts you |
| --- | --- | --- |
| Speck | Worms, snails | Bullfrog, pit viper, tiger |
| Nibbler | Geckos, jungle rats | Bullfrog, pit viper, tiger |
| Bloodsucker | **Bullfrogs**, turtles | Pit viper, tiger |
| Swamp Terror | **Pit vipers**, macaques, wild pigs | Tiger |
| Jungle Menace | Tourists, guides | Tiger |
| Apex Leech | **Tigers**, water buffalo | Old Mudjaw |

- **Pests** join in waves: fire ants, mosquitoes (0:40), armoured beetles (1:20), centipedes (2:15), huntsman spiders (3:10), giant hornets (4:00), with a horde every 50 seconds.
- **Hunters** show a red strip before striking. Its direction locks halfway through, so lunge sideways. If caught, tap free within 2.6 seconds or be swallowed.
- **The hornbill** arrives from 1:10. Its shadow follows you, locks red, then strikes. Dodge the red circle, or stay completely still early on and it loses interest.
- **People and macaques** notice and flick you off. The guide's leech socks block bites below the knee.
- **Old Mudjaw**, a crocodile, wakes at 5:00. Drain him to win.

Each level offers three of eleven mutations (five weapons, six passives, five ranks each).

## What carries over

All blood drunk feeds the permanent **bloodline level** (+2 health and +2% damage each). Runs also pay **DNA** for eight permanent upgrades under EVOLVE. Progress is banked on death, victory, ending a run and backgrounding, in `user://leech_profile.cfg`. Saves from the first release keep their level and upgrade ranks, and unspent points become DNA. There are no purchases or network accounts.

## Code map

| File in `game/scripts` | Owns |
| --- | --- |
| `jungle.gd` | Run loop, health, captures, death scenes, camera |
| `leech.gd`, `elastic_skin.gd` | Thumb input, suckers, lunging, body mesh |
| `species.gd` | Every animal and pest: stats, unlocks, models |
| `fauna.gd` | Animal AI, hunting, feeding |
| `swarm.gd` | Pests and blood drops |
| `abilities.gd` | Weapons |
| `director.gd` | Wave timing, spawns, boss |
| `progression.gd` | Levels, mutations, upgrades, saving: **most balance numbers** |
| `forest.gd`, `atmosphere.gd`, `bird.gd`, `bird_brain.gd` | World, weather, hornbill |
| `ui.gd`, `icon.gd`, `audio.gd` | Menus and HUD, drawn icons, layered music |

`scripts/generate-music.py` writes the score (three synchronized layers that fade with danger) and arcade effects; `scripts/generate-audio.py` writes the older foley and rain.

### Performance notes

Undergrowth is a handful of shared MultiMesh tiles with short view distances. Pests are MultiMesh instances without nodes or physics bodies. Each animal is one baked mesh plus limbs. Leaves between camera and leech dither away and nearby leaves flatten. Physics runs at 60 Hz.

## Test

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game -- --smoke                       # rules check, used by CI
godot --headless --fixed-fps 60 --path game -- --test         # a bot plays a full run and prints balance
godot --path game -- --test --skill=0.4 --meta=2 --start=200  # watch a weaker bot, with upgrades, from 3:20
```

The bot also takes `--until`, `--blood`, `--god`, `--show=title|shop|pause|mutations|results` and `--shots=DIR`. It never touches the saved profile.

## iOS / TestFlight

The app remains iOS 27, landscape and full screen on iPhone/iPad. CI uses the `xcode-27` runner from Peaker, downloads matching Godot editor/export templates, exports a native Xcode project, builds for generic iOS, and conditionally archives/signs/uploads on `main`. The native Swift prototype and XcodeGen configuration are removed; edit the Godot project instead. Generated Xcode output is ignored.

See [signing setup](docs/SIGNING.md). Existing secret names and bundle ID remain valid. The Godot migration must complete its own native CI validation before claiming TestFlight availability.

Godot is MIT licensed; attribution is bundled in `game/assets/GODOT_LICENSE.txt`.
