extends Node
## Plays the game by itself for balance and performance checks:
## godot --headless --fixed-fps 60 --path game -- --test [--until=120] [--show=title|shop|...] [--blood=300]
var game
var until := 330.0
var show := ""
var clock := 0.0
var tap := 0.0
var report := 0.0
var worst := 0
var god := false
var skill := 1.0
var endless := false
var log_text := ""
var tiers := {}
var shots := ""
var every := 20
var frames := 0
var last_frame := 60
var tick_total := 0.0
var ticks := 0

func begin(world: Node3D) -> void:
	game = world
	var blood := 0.0
	var start := 0.0
	for argument in OS.get_cmdline_user_args():
		var pair := argument.split("=")
		match pair[0]:
			"--until": until = float(pair[1])
			"--show": show = pair[1]
			"--blood": blood = float(pair[1])
			"--start": start = float(pair[1])
			"--shots": shots = pair[1]
			"--every": every = int(pair[1])
			"--frames": last_frame = int(pair[1])
			"--endless": endless = true
			"--breed": game.progress.breed = pair[1]
			"--god": god = true
			"--skill": skill = float(pair[1])
			"--meta": for key in game.progress.META: game.progress.upgrades[key] = mini(int(pair[1]), game.progress.META[key].max)
	game.progress.dna = 135
	if show == "breeds" or show == "feats":
		game.progress.feats = {"frog": true, "king": true, "combo": true}
		game.ui.call("show_" + show)
		return
	if show in ["title", "shop"]:
		if show == "title": game.ui.show_title()
		else: game.ui.show_shop(game.ui.show_title)
		return
	game.start_run()
	game.elapsed = start
	game.director.next_horde = maxf(55, start + 8)
	if blood > 0:
		game.gain(blood)
		game.progress.pending = 0
	if show == "pause": game.pause_menu()
	if show == "mutations":
		game.progress.pending = 1
		game.progress.run_level = 2
		game.level_up()
	if show == "treasure":
		game.progress.mutations = {"spit": 5, "magnet": 1, "whip": 2}
		game.open_chest()
	if show == "mega":
		show = "play"
		game.go_mega()
	if show == "results": game.finish(false, "Swallowed whole by a bullfrog.")

## Screenshots at the real window size: --shots=/some/dir --every=20 --frames=60
func _process(_dt: float) -> void:
	if shots == "": return
	frames += 1
	if frames % every == 0:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%03d.jpg" % [shots, frames], 0.9)
	if frames > last_frame:
		print("RENDER draws=%d objects=%d triangles=%d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		get_tree().quit()

func _physics_process(dt: float) -> void:
	if show != "" and show != "play": return
	if not game.running and game.won and endless:
		log_text += " won@%d" % game.elapsed
		endless = false
		game.keep_feasting()
		return
	if not game.running:
		log_text += " evo=%s golds=%d combo=%d feats=%s" % [game.progress.mutations.keys().filter(func(key): return key.begins_with("evo_")), game.golds, game.best_combo, game.progress.feats.keys()]
		print("END tick_ms=%.2f worst_us=%d " % [tick_total / maxi(ticks, 1), worst], "t=%.0f tier=%d lv=%d kills=%d blood=%d dna=%d tiers=%s reason=%s%s" % [game.elapsed, game.progress.tier(), game.progress.run_level, game.progress.kills, game.progress.run_blood, game.progress.run_dna(game.elapsed), tiers, game.death_reason, log_text])
		get_tree().quit()
		return
	if game.elapsed >= until:
		print("STOP tick_ms=%.2f " % (tick_total / maxi(ticks, 1)), "t=%.0f tier=%d lv=%d hp=%d blood=%d pests=%d worst_tick_us=%d tiers=%s" % [game.elapsed, game.progress.tier(), game.progress.run_level, game.health, game.progress.run_blood, game.swarm.pests.size(), worst, tiers])
		get_tree().quit()
		return
	if god: game.health = game.progress.max_health()
	var tick := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	tick_total += tick
	ticks += 1
	worst = maxi(worst, int(tick * 1000)) if game.elapsed > 5 else 0
	if game.ui.screen == "treasure":
		log_text += " chest@%d" % game.elapsed
		game.resume()
		return
	if game.ui.screen == "mutations":
		var options: Array = game.ui.overlay.find_children("*", "Button", true, false)
		options[randi() % options.size()].pressed.emit()
		return
	if not tiers.has(game.progress.tier()): tiers[game.progress.tier()] = int(game.elapsed)
	tap -= dt
	if game.captor != null and tap <= 0:
		tap = 0.22 / skill
		game.press(9, Vector2(200, 500))
	clock -= dt
	if clock > 0 or game.captor != null or game.dying: return
	clock = 0.16 / skill
	steer()

## Moves like a decent player: dodge strikes, chase food, avoid the crowd, stay on a meal.
func steer() -> void:
	var leech = game.leech
	var at: Vector3 = leech.center()
	for animal in game.fauna.animals:
		if animal.state == game.fauna.State.WINDUP and animal.clock > 0.25 and at.distance_to(animal.body.global_position) < 3.0:
			leech.lunge(Vector3(-animal.aim.z, 0, animal.aim.x))
			return
	if game.bird.brain.state == game.bird.Brain.State.LOCK:
		leech.lunge(Vector3(randf() - 0.5, 0, randf() - 0.5))
		return
	if game.feeding and game.health > 20: return
	var want := Vector3.ZERO
	var best := 0.0
	for animal in game.fauna.animals:
		var gap: Vector3 = animal.body.global_position - at
		gap.y = 0
		var distance := gap.length() + 0.05
		if game.fauna.is_threat(animal) and not animal.spec.has("boss"): want -= gap / distance * 2.0 / distance
		elif game.fauna.can_feed(animal) and float(animal.spec.blood) / distance > best:
			best = float(animal.spec.blood) / distance
			want = want * 0.3 + gap / distance * 4.0
	for item in game.pickups.items:
		var gap: Vector3 = item[1].global_position - at
		if gap.length() < 5: want += gap.normalized() * 3.0
	for item in game.swarm.drops:
		var gap: Vector3 = item[0] - at
		if gap.length() < 1.6: want += gap / (gap.length_squared() + 0.05) * 0.25
	for pest in game.swarm.pests:
		var gap: Vector3 = pest.at - at
		gap.y = 0
		var distance := gap.length() + 0.1
		if distance < 1.3: want -= gap / distance * 0.35 / distance * (-1.0 if pest.kind == "worm" else 1.0)
	want -= at * 0.01
	if want.length() < 0.05: want = Vector3(randf() - 0.5, 0, randf() - 0.5)
	leech.lunge(want)
