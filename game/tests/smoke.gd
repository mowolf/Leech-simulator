extends Node
## Rules check, run by CI: godot --headless --path game -- --smoke
const Shapes = preload("res://scripts/shapes.gd")
const Species = preload("res://scripts/species.gd")
var game
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("FAILED: " + message)

func begin(world: Node3D) -> void:
	game = world
	get_tree().create_timer(40.0, true, false, true).timeout.connect(func():
		push_error("Smoke test timed out")
		get_tree().quit(1))
	run()

## Runs the whole simulation without randomness from the director.
func step(seconds: float, whole_game: bool = false) -> void:
	for i in range(int(round(seconds * 60))):
		await get_tree().physics_frame
		if whole_game: game._physics_process(1.0 / 60.0)
		else: game.leech.update(1.0 / 60.0)

func clear_animals() -> void:
	while not game.fauna.animals.is_empty(): game.fauna.remove(0)
	game.swarm.pests.clear()
	game.swarm.drops.clear()

func home() -> void:
	game.leech.drop_fingers()
	game.leech.stun = 0
	game.leech.cooldown = 0
	game.leech.airborne = 0
	for side in range(2):
		game.leech.ends[side].global_position = Vector3((side - 0.5) * 0.5 * game.leech.growth, game.leech.sucker(), 0)
		game.leech.release_end(side)

func run() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var leech = game.leech
	var progress = game.progress
	var wide: float = game.ui.size.x
	# --- Progression
	var probe = load("res://scripts/progression.gd").new()
	probe.persistent = false
	probe.start_run()
	check(is_equal_approx(probe.scale_value(), 0.4), "every run starts tiny")
	probe.add_blood(400)
	check(probe.pending > 2 and probe.tier() == 2 and probe.scale_value() > 0.7, "blood gives levels and size")
	probe.bank(60)
	var dna: int = probe.dna
	probe.bank(60)
	check(dna > 0 and probe.dna == dna and is_equal_approx(probe.xp, 400), "banking twice must not pay twice")
	probe.start_run()
	check(probe.run_blood == 0 and probe.dna == dna and probe.level > 1, "bloodline survives a new run")
	probe.dna = 20
	check(probe.purchase("skin") and probe.dna == 0 and not probe.purchase("skin"), "DNA buys upgrades once")
	check(probe.max_health() > 90, "upgrades and bloodline raise health")
	check(probe.offer(game.rng).size() == 3, "level-ups offer three mutations")
	# Save round trip, and migration of the first release's profile. The real save is put back.
	var path: String = probe.SAVE_PATH
	var kept := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	var had := FileAccess.file_exists(path)
	probe.persistent = true
	probe.dna = 77
	probe.save_profile()
	var loaded = load("res://scripts/progression.gd").new()
	loaded.initialize(true)
	check(loaded.dna == 77 and loaded.upgrades.skin == 1 and loaded.level == probe.level, "profile survives restart")
	var old := ConfigFile.new()
	old.set_value("leech", "xp", 130.0)
	old.set_value("leech", "level", 4)
	old.set_value("leech", "points", 2)
	old.set_value("upgrades", "grip", 3)
	old.save(path)
	var migrated = load("res://scripts/progression.gd").new()
	migrated.initialize(true)
	check(migrated.level == 4 and migrated.dna == 40 and migrated.upgrades.grip == 3, "old saves keep level, points and ranks")
	if had:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(kept)
		file.close()
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# --- World
	check(game.forest.plant_count > 60000, "dense undergrowth")
	check(game.forest.solid_count > 200, "trees, rocks and logs are solid")
	check(Species.ANIMALS.size() + Species.PESTS.size() + 1 >= 20, "at least twenty species")
	for kind in Species.ANIMALS: check(not Species.model(kind).contacts.is_empty() and Species.model(kind).height > 0, kind + " has a body")
	# --- Controls
	game.running = true
	clear_animals()
	home()
	check(leech.latched[0] and leech.latched[1], "leech starts planted")
	var anchor: Vector3 = leech.ends[0].global_position
	leech.begin_finger(1, Vector2(wide * 0.75, 600))
	leech.drag_finger(1, Vector2(wide * 0.75 + 5, 600))
	check(leech.latched[1], "a resting thumb does not detach")
	leech.drag_finger(1, Vector2(wide * 0.75 + 60, 570))
	await step(0.3)
	check(leech.ends[0].global_position.is_equal_approx(anchor), "short drag keeps the other sucker planted")
	check(leech.ends[1].global_position.x > anchor.x + 0.2, "head follows the thumb")
	leech.drag_finger(1, Vector2(wide * 0.75 + 200, 600))
	await step(1.5)
	check(leech.center().x > 0.9, "holding far slithers continuously, got %.2f" % leech.center().x)
	check(leech.ends[0].global_position.distance_to(leech.ends[1].global_position) <= leech.reach() + 0.01, "reach limit holds")
	leech.end_finger(1)
	await step(0.6)
	check(leech.latched[0] and leech.latched[1], "both ends settle and stick")
	home()
	check(leech.lunge(Vector3.RIGHT), "lunge starts")
	check(not leech.lunge(Vector3.RIGHT), "lunge has a cooldown")
	await step(0.9)
	check(leech.center().x > 0.6 and leech.latched[0], "lunge travels and lands, got %.2f" % leech.center().x)
	check(leech.skin.thickness(0.2) > leech.skin.thickness(1.0), "stretching thins the body")
	# --- Feeding
	home()
	var snail = game.fauna.spawn("snail", leech.ends[1].global_position + Vector3(0.09, -0.01, 0))
	snail.body.rotation = Vector3.ZERO
	await step(0.05)
	leech.ends[1].global_position = snail.body.global_position + Vector3(-0.045 - leech.sucker() - 0.004, 0.035, 0)
	leech.release_end(1)
	check(leech.attached_host() == snail.body, "sucker sticks to a snail")
	var before: float = progress.run_blood
	for i in range(120):
		await get_tree().physics_frame
		game.fauna.update(1.0 / 60.0)
	var pig = game.fauna.spawn("pig", Vector3(0.9, 0, 0))
	await step(0.05)
	leech.ends[1].global_position = pig.body.global_position + Vector3(0, 0.5, 0)
	leech.latch(1, {"point": pig.body.global_position + Vector3(-0.3, 0.4, 0), "body": pig.body, "normal": Vector3.LEFT, "feedable": true, "zone": ""})
	for i in range(90):
		pig.body.position.x += 0.004
		await step(0.0167)
	check(leech.ends[0].global_position.distance_to(leech.ends[1].global_position) <= leech.reach() + 0.05, "the tail follows a walking host, gap %.2f of %.2f, on host %s %s" % [leech.ends[0].global_position.distance_to(leech.ends[1].global_position), leech.reach(), leech.on_animal(0), leech.on_animal(1)])
	check(progress.run_blood > before + 10 and leech.growth > 0.4, "feeding grants blood and growth")
	check(snail.state == game.fauna.State.DRAINED and not game.swarm.drops.is_empty(), "a drained animal bursts into blood")
	# --- Food chain
	clear_animals()
	home()
	progress.pending = 0
	var frog = game.fauna.spawn("frog", Vector3(0, 0, -0.9))
	check(not game.fauna.can_feed(frog) and game.fauna.is_threat(frog), "frogs hunt specks")
	for i in range(240):
		await get_tree().physics_frame
		game.fauna.update(1.0 / 60.0)
		if game.captor != null: break
	check(game.captor == frog, "a frog catches a leech that does not dodge")
	for i in range(int(game.struggle_needed)): game.press(5, Vector2(300, 500))
	check(game.captor == null and game.invulnerable > 0, "tapping breaks free")
	game.captured(frog)
	game.fauna.drain(frog, 999, false)
	check(game.captor == null and frog.state == game.fauna.State.DRAINED, "killing the hunter that holds you frees you")
	clear_animals()
	home()
	game.invulnerable = 0
	frog = game.fauna.spawn("frog", Vector3(0, 0, -0.9))
	for i in range(240):
		await get_tree().physics_frame
		game.fauna.update(1.0 / 60.0)
		leech.update(1.0 / 60.0)
		if frog.state == game.fauna.State.WINDUP and frog.clock > 0.45: leech.lunge(Vector3.RIGHT)
		if frog.state == game.fauna.State.RECOVER: break
	check(game.captor == null and frog.state == game.fauna.State.RECOVER, "a sideways lunge dodges the tongue")
	progress.run_blood = 1100
	leech.grow()
	check(game.fauna.can_feed(frog) and not game.fauna.is_threat(frog), "a grown leech eats frogs")
	# --- Leech socks
	clear_animals()
	home()
	progress.run_blood = 2600
	leech.grow()
	var guide = game.fauna.spawn("guide", Vector3(3, 0, 0))
	guide.body.rotation = Vector3.ZERO
	await step(0.05)
	leech.ends[1].global_position = Vector3(3.2 + 0.11 + leech.sucker() + 0.005, 0.6, 0)
	leech.release_end(1)
	check(leech.attached_host() == guide.body and not leech.feedable[1], "leech socks block bites")
	leech.ends[1].global_position = Vector3(3.2 + 0.115 + leech.sucker() + 0.005, 1.14, 0)
	leech.release_end(1)
	check(leech.feedable[1], "bare knee above the sock can be bitten")
	guide.awareness = 1.0
	game.fauna.notice(guide, 0.01, true)
	check(leech.attached_host() == null and leech.stun > 0, "humans flick off leeches they notice")
	# --- Bird
	var brain = load("res://scripts/bird_brain.gd").new()
	brain.begin()
	var struck := false
	for i in range(300): struck = brain.advance(1.0 / 60.0, true) or struck
	check(struck, "the bird strikes a moving leech")
	brain.begin()
	struck = false
	for i in range(300): struck = brain.advance(1.0 / 60.0, false) or struck
	check(not struck, "freezing makes the bird lose interest")
	# --- Swarm and weapons
	clear_animals()
	home()
	game.invulnerable = 0
	game.health = 50
	game.swarm.spawn("ant", leech.center())
	game.swarm.update(1.0 / 60.0)
	check(game.health < 50, "ants bite")
	var kills: int = progress.kills
	for key in progress.MUTATIONS: progress.mutations[key] = 5
	for i in range(60): game.swarm.spawn("ant", leech.center() + Vector3.RIGHT.rotated(Vector3.UP, i) * 1.2)
	for i in range(240):
		game.elapsed += 1.0 / 60.0
		game.abilities.update(1.0 / 60.0)
		game.swarm.update(1.0 / 60.0)
	check(progress.kills > kills + 30, "maxed mutations clear a crowd")
	# --- Evolutions, treasure, power-ups
	probe.persistent = false
	probe.start_run()
	probe.mutations = {"spit": 5}
	check(not probe.evolution_ready("spit"), "an evolution needs its partner")
	probe.mutations.magnet = 1
	check(probe.offer(game.rng)[0] == "evo_spit" and probe.treasure(game.rng) == "evo_spit", "a ready evolution is always offered")
	probe.mutate("evo_spit")
	check(probe.evolved("spit") and not "evo_spit" in probe.offer(game.rng), "a weapon evolves once")
	for key in progress.EVOLUTIONS: progress.mutations["evo_" + key] = 1
	for i in range(60): game.swarm.spawn("beetle", leech.center() + Vector3.RIGHT.rotated(Vector3.UP, i) * 0.9)
	for i in range(120):
		game.abilities.update(1.0 / 60.0)
		game.swarm.update(1.0 / 60.0)
	check(game.swarm.pests.size() < 15, "evolved weapons shred beetles")
	game.swarm.pests.clear()
	game.running = true
	game.swarm.spawn("ant", Vector3(5, 0, 5), true)
	game.swarm.hit(0, 9999, Vector3.ZERO)
	check(game.pickups.items.size() == 1 and game.pickups.items[0][0] == "chest", "elites drop treasure")
	game.pickups.collect("chest", Vector3.ZERO)
	game.open_chest()
	check(game.paused and game.ui.screen == "treasure", "treasure opens")
	for item in buttons(game.ui.overlay): item.pressed.emit()
	check(not game.paused, "treasure resumes play")
	for i in range(20): game.swarm.spawn("bomber", Vector3(5 + i * 0.3, 0, 5))
	game.swarm.hit(0, 9999, Vector3.ZERO)
	for i in range(30): game.swarm.explode()
	check(game.swarm.pests.size() < 5, "bomb bugs chain")
	game.swarm.pests.clear()
	progress.run_blood = 0
	game.mega_size = 1.0
	leech.grow()
	var tiger = game.fauna.spawn("tiger", Vector3(3, 0, 3))
	check(game.fauna.is_threat(tiger), "a tiger hunts a speck")
	game.go_mega()
	for i in range(40): game.update_streaks(1.0 / 60.0)
	check(not game.fauna.is_threat(tiger) and leech.growth > 0.6 and game.invulnerable > 0, "mega leech fears nothing")
	for i in range(480): game.update_streaks(1.0 / 60.0)
	check(is_equal_approx(leech.growth, 0.4) and game.fauna.is_threat(tiger), "mega wears off")
	check(progress.feats.has("evolve") == false and progress.earn("evolve") and not progress.earn("evolve"), "feats pay once")
	check(not progress.unlocked("brood"), "breeds start locked")
	progress.earn("king")
	check(progress.unlocked("brood"), "feats unlock breeds")
	# --- Menus through the real buttons
	clear_animals()
	progress.mutations = {"spit": 1}
	progress.pending = 1
	game.running = true
	game.set_paused(false)
	game.health = 50
	game.level_up()
	check(game.paused and game.ui.screen == "mutations", "level-up pauses and offers cards")
	var cards := buttons(game.ui.overlay)
	check(cards.size() == 3, "three cards")
	for card in cards: check(card.custom_minimum_size.y >= 400, "cards are large touch targets")
	cards[0].pressed.emit()
	check(not game.paused and progress.pending == 0, "choosing a card resumes")
	for screen in ["show_title", "show_pause", "show_breeds", "show_feats"]:
		game.ui.call(screen)
		for item in buttons(game.ui.overlay): check(item.custom_minimum_size.y >= 88, screen + " buttons are at least 88 units high")
	progress.dna = 500
	game.ui.show_shop(game.ui.show_title)
	check(buttons(game.ui.overlay).size() == progress.META.size() + 1, "shop lists every upgrade")
	buttons(game.ui.overlay)[1].pressed.emit()
	check(progress.upgrades.skin == 1, "shop button buys")
	# --- Death scene and results
	game.ui.close()
	home()
	game.set_paused(false)
	game.captor = null
	game.captured(game.bird)
	game.capture_time = 99
	progress.revives = 0
	game.update_capture(0.01)
	check(game.dying and game.death_kind == "hornbill", "no taps means being eaten")
	game.ui.update_hud(0.0)
	check(not game.ui.struggle_box.visible, "tap prompt leaves with the last chance")
	for i in range(350): game.update_death(1.0 / 60.0)
	check(game.dying, "bird scene still lasts six seconds")
	for i in range(20): game.update_death(1.0 / 60.0)
	check(not game.dying and game.paused and game.ui.screen == "results", "results follow")
	# --- Winning pays once and can continue
	game.running = true
	game.won = false
	progress.banked_dna = 0
	progress.bonus_dna = 0
	var croc = game.fauna.spawn("croc", Vector3(4, 0, 4))
	game.fauna.drain(croc, 99999, true)
	check(game.won and game.ui.screen == "results", "draining Mudjaw wins")
	var rich: int = progress.dna
	game.keep_feasting()
	check(game.running and not game.paused, "endless mode continues")
	game.finish(false, "done")
	check(progress.dna == rich, "the same run never pays twice")
	print("%s: %d checks, %d failed" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	get_tree().quit(1 if failures else 0)

func buttons(root: Node) -> Array:
	return root.find_children("*", "Button", true, false)
