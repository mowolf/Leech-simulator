extends Node3D
## Run loop: owns the subsystems, health, captures, level-ups and the death scenes.
const Fauna = preload("res://scripts/fauna.gd")
const DEATHS := {"hornbill": 6.0, "swallowed": 2.6, "swarm": 1.6}
static var skip_title := false
var progress = preload("res://scripts/progression.gd").new()
var forest = preload("res://scripts/forest.gd").new()
var atmosphere = preload("res://scripts/atmosphere.gd").new()
var leech = preload("res://scripts/leech.gd").new()
var fauna = Fauna.new()
var swarm = preload("res://scripts/swarm.gd").new()
var bird = preload("res://scripts/bird.gd").new()
var pickups = preload("res://scripts/pickups.gd").new()
var abilities = preload("res://scripts/abilities.gd").new()
var director = preload("res://scripts/director.gd").new()
var audio = preload("res://scripts/audio.gd").new()
var ui = preload("res://scripts/ui.gd").new()
var camera := Camera3D.new()
var rng := RandomNumberGenerator.new()
var smoke := false
var testing := false
var running := false
var paused := true
var feeding := false
var elapsed := 0.0
var health := 80.0
var invulnerable := 0.0
var danger := 0.0
var view_scale := 1.0
var shake := 0.0
# Golden mushroom rampage: huge, invulnerable, and everything is edible.
var mega := 0.0
var mega_size := 1.0
var mega_kills := 0
var combo := 0
var best_combo := 0
var combo_time := 0.0
var escapes := 0
var golds := 0
var won := false
var chests := 0
# Capture: a hunter Animal or the bird holds the leech until enough taps land.
var captor = null
var struggle := 0.0
var struggle_needed := 5.0
var capture_time := 0.0
var capture_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var dying := false
var death_kind := "swarm"
var death_reason := ""
var death_time := 0.0
var death_length := 1.6
var last_tier := 0

func _ready() -> void:
	var arguments := OS.get_cmdline_user_args()
	smoke = "--smoke" in arguments
	testing = smoke or "--test" in arguments
	rng.randomize()
	progress.initialize(not testing)
	health = progress.max_health()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(ui)
	for node in [forest, atmosphere, leech, fauna, swarm, pickups, bird, abilities, audio]: add_child(node)
	ui.setup(self)
	for part in [audio, forest, atmosphere, leech, fauna, swarm, pickups, bird, abilities, director]: part.setup(self)
	camera.fov = 58
	camera.near = 0.03
	camera.far = 70
	add_child(camera)
	view_scale = wanted_view()
	place_camera(1.0)
	camera.make_current()
	if testing:
		var tester = load("res://tests/%s.gd" % ("smoke" if smoke else "bot")).new()
		add_child(tester)
		tester.begin(self)
	elif skip_title:
		skip_title = false
		start_run()
	else: ui.show_title()

func start_run() -> void:
	progress.start_run()
	leech.recolor()
	health = progress.max_health()
	running = true
	resume()
	ui.banner("SWALLOW WORMS. BITE SNAILS. GROW!")

func resume() -> void:
	ui.close()
	set_paused(false)

func pause_menu() -> void:
	if not running or paused or dying: return
	set_paused(true)
	ui.show_pause()

func set_paused(value: bool) -> void:
	paused = value
	leech.drop_fingers()
	for spray in swarm.splashes: spray.speed_scale = 0.0 if value else 1.0
	atmosphere.rain.speed_scale = 0.0 if value and running else 1.0

func restart() -> void:
	skip_title = true
	get_tree().reload_current_scene()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and running and not testing:
		# iOS may kill a suspended app, so carried-over progress is banked right away.
		progress.bank(elapsed)
		pause_menu()

func buzz(milliseconds: int) -> void:
	if not testing: Input.vibrate_handheld(milliseconds)

# --- Input -------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if paused: return
	if event is InputEventScreenTouch:
		if event.pressed: press(event.index, event.position)
		else: leech.end_finger(event.index)
	elif event is InputEventScreenDrag: leech.drag_finger(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: press(-1, event.position)
		else: leech.end_finger(-1)
	elif event is InputEventMouseMotion: leech.drag_finger(-1, event.position)

func press(id: int, p: Vector2) -> void:
	if ui.pause_button.get_global_rect().has_point(p): return
	if dying:
		# The long bird scene can be skipped once its joke has landed.
		if death_time > 1.2: death_time = maxf(death_time, death_length - 0.05)
	elif captor != null: fight_back()
	else: leech.begin_finger(id, p)

# --- Simulation --------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if paused: return
	if dying:
		update_death(dt)
		return
	elapsed += dt
	invulnerable = maxf(0, invulnerable - dt)
	health = minf(progress.max_health(), health + progress.mutation("regrow") * dt)
	update_streaks(dt)
	leech.update(dt)
	if captor != null: update_capture(dt)
	fauna.update(dt)
	swarm.update(dt)
	pickups.update(dt)
	abilities.update(dt)
	bird.update(dt)
	director.update(dt)
	if not running: return  # Won or ended during this tick.
	atmosphere.update(dt)
	var crowd := clampf((swarm.pests.size() - 30) / 80.0, 0, 0.8)
	danger = 1.0 if fauna.hunting or bird.hunting() or captor != null or director.boss != null else crowd
	place_camera(1.0 - exp(-7.0 * dt))
	ui.update_hud(dt)
	if captor != null or dying: return
	if chests > 0: open_chest()
	elif progress.pending > 0: level_up()

## Longer streaks burn faster, so a big combo needs nonstop hunting.
func combo_window() -> float: return maxf(0.55, 1.5 - combo * 0.005)

func update_streaks(dt: float) -> void:
	combo_time -= dt
	if combo_time <= 0: combo = 0
	var before := mega
	mega = maxf(0, mega - dt)
	if before > 0 and mega <= 0: ui.banner("BACK TO NORMAL. RUN!")
	var size := move_toward(mega_size, 1.75 if mega > 0.6 else 1.0, dt * 2.2)
	if size != mega_size:
		mega_size = size
		leech.grow()
	leech.skin_mesh.material_override.set_shader_parameter("gold", clampf(mega * 2.0, 0, 1) * (0.7 + 0.3 * sin(elapsed * 14.0)))
	if mega > 0: invulnerable = maxf(invulnerable, 0.3)
	if elapsed >= 480: feat("endless")

func go_mega() -> void:
	mega = 7.0
	mega_kills = 0
	health = progress.max_health()
	ui.banner("MEGA LEECH! EAT EVERYTHING!", Color("ffd84d"))
	audio.play("tier", -2.0, 1.25)
	shake = 1.0
	buzz(120)

func pest_eaten(pest) -> void:
	progress.kills += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	combo_time = combo_window()
	if combo >= 60: feat("combo")
	if combo >= 200: feat("bigcombo")
	if combo % 50 == 0:
		ui.banner("%d COMBO!" % combo, Color("ff9ad0"))
		audio.play("levelup", -7.0, 1.0 + minf(combo, 300) * 0.002)
	if mega > 0:
		mega_kills += 1
		if mega_kills >= 40: feat("mega")
	if pest.elite: pickups.drop("chest", pest.at)
	if pest.kind == "gold":
		golds += 1
		progress.bonus_dna += 5
		ui.toast("+5 DNA!")
		audio.play("levelup", -8.0, 1.3)
		if golds >= 4: feat("gold")

## Kill streaks sweeten every drop, up to +30%.
func combo_bonus() -> float: return 1.0 + minf(combo, 100) * 0.003

func feat(key: String) -> void:
	if not running or not progress.earn(key): return
	var text := "FEAT: %s  +%d DNA" % [str(progress.FEATS[key].name).to_upper(), progress.FEATS[key].dna]
	for breed in progress.BREEDS:
		if progress.BREEDS[breed].feat == key: text += "\n%s UNLOCKED!" % str(progress.BREEDS[breed].name).to_upper()
	ui.announce_feat(text)
	audio.play("tier", -6.0, 1.15)

func open_chest() -> void:
	chests -= 1
	set_paused(true)
	var number := 3 if rng.randf() < 0.06 else (2 if rng.randf() < 0.2 else 1)
	var cards: Array = []
	for i in range(number):
		var key: String = progress.treasure(rng)
		if key == "": break
		cards.append(progress.card(key))
		take(key, false)
	if cards.is_empty():
		progress.bonus_dna += 10
		cards.append({"icon": "dna", "name": "Pure DNA", "text": "+10 DNA", "tag": "JACKPOT", "hint": "", "style": "evolution"})
	audio.play("tier", -4.0, 1.1)
	ui.show_treasure(cards)

func take(key: String, from_level: bool) -> void:
	progress.mutate(key, from_level)
	if key == "hide": heal(40)
	if key.begins_with("evo_"):
		feat("evolve")
		ui.banner("%s!" % str(progress.card(key).name).to_upper(), Color("ffd84d"))

func wanted_view() -> float: return 0.48 + leech.growth * 1.0

func place_camera(blend: float) -> void:
	view_scale = lerpf(view_scale, wanted_view(), minf(1.0, blend * 0.3))
	var focus: Vector3 = leech.center()
	shake = maxf(0, shake - 0.05)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.03 * view_scale
	camera.position = camera.position.lerp(focus + Vector3(0, 1.0, 1.12) * view_scale, blend) + jitter
	camera.rotation = Vector3(-0.70, 0, 0)

func level_up() -> void:
	set_paused(true)
	audio.play("levelup", -6.0)
	var options: Array[String] = progress.offer(rng)
	for key in options:
		if key.begins_with("evo_"): audio.play("tier", -4.0)
	if options.is_empty():
		progress.pending = 0
		heal(40)
		resume()
	else: ui.show_mutations(options)

func choose_mutation(key: String) -> void:
	take(key, true)
	invulnerable = maxf(invulnerable, 0.6)
	if progress.pending > 0: level_up()
	else: resume()

func gain(amount: float) -> void:
	progress.add_blood(amount * combo_bonus())
	leech.grow()
	if progress.tier() > last_tier:
		last_tier = progress.tier()
		if last_tier == 5: feat("apex")
		heal(progress.max_health() * 0.35)
		ui.banner("%s! NOW ON THE MENU: %s" % [progress.TIER_NAMES[last_tier], fauna.Species.MENU[last_tier]])
		audio.play("tier", -4.0)
		buzz(60)
		swarm.area(leech.center(), 0.8 + leech.growth, 20.0, 2.5, false)

func heal(amount: float) -> void: health = minf(progress.max_health(), health + amount)

func lunge_damage() -> float: return (9.0 + progress.tier() * 9.0) * progress.damage_multiplier()

func hurt(amount: float, source: String) -> void:
	if not running or invulnerable > 0 or dying or captor != null or amount <= 0: return
	invulnerable = 0.16
	health -= amount * (1.0 + elapsed / 260.0 + maxf(0, elapsed - 300) / 90.0)
	ui.hit_flash = minf(1.0, ui.hit_flash + 0.45)
	shake = maxf(shake, 0.4)
	audio.play("hurt", -9.0)
	buzz(25)
	if health <= 0: die("swarm", "Nibbled to nothing by %s." % source.to_lower())

func fauna_drained(animal) -> void:
	if captor == animal: escape(0.0)
	swarm.burst(animal.body.global_position, minf(animal.capacity, 3000) * 0.35, clampi(int(animal.capacity / 12.0), 3, 24))
	swarm.splash(animal.body.global_position + Vector3.UP * 0.2)
	audio.play("chomp", -4.0, 0.6)
	shake = 0.6
	if animal.kind in ["tourist", "guide"]: feat("human")
	elif animal.kind in ["frog", "king"]: feat(animal.kind)
	if not animal.spec.has("boss"): return
	pickups.drop("chest", animal.body.global_position)
	if animal.spec.has("final") and not won:
		won = true
		progress.wins += 1
		progress.bonus_dna += 100
		feat("win")
		finish(true, "Old Mudjaw is a handbag now. The swamp belongs to you.")
	else:
		progress.bonus_dna += 25
		ui.banner("%s IS DRAINED! +25 DNA" % animal.spec.name, Color("a8ff7a"))
		audio.play("tier", -3.0)

# --- Being swallowed ---------------------------------------------------------
func captor_name() -> String: return "HORNBILL" if captor == bird else str(captor.spec.name)

func captured(by) -> void:
	if captor != null or dying: return
	captor = by
	struggle = 0
	capture_time = 0
	struggle_needed = float(by.taps if by == bird else by.spec.taps)
	leech.drop_fingers()
	for side in range(2):
		leech.unlatch(side)
		capture_from[side] = leech.ends[side].global_position
	shake = 1.0
	buzz(120)
	audio.play("hurt", -3.0, 0.7)
	ui.banner("%s HAS YOU!" % captor_name(), Color("ff6a4d"))

func fight_back() -> void:
	struggle += 1
	shake = 0.5
	buzz(12)
	audio.play("latch", -7.0, 0.8 + struggle * 0.08)
	if struggle >= struggle_needed: escape()

func escape(damage: float = 12.0) -> void:
	var from: Vector3 = leech.center()
	var away: Vector3 = from - (bird.model.global_position if captor == bird else captor.body.global_position)
	away.y = 0
	if captor != bird and captor.state != Fauna.State.DRAINED: fauna.enter(captor, Fauna.State.RECOVER)
	captor = null
	leech.launch((away.normalized() if away.length() > 0.05 else Vector3.BACK) * (1.8 + leech.growth), Vector3.UP * 1.6)
	leech.cooldown = 0
	invulnerable = 1.4
	escapes += 1
	if escapes >= 3: feat("escapes")
	health = maxf(1.0, health - damage)
	ui.banner("SPAT OUT!", Color("a8ff7a"))
	audio.play("lunge", -5.0, 0.8)

func jaws() -> Vector3: return bird.beak() if captor == bird else fauna.mouth(captor)

func update_capture(dt: float) -> void:
	capture_time += dt
	var limit := 2.6
	if captor == bird:
		bird.brain.go(bird.Brain.State.STRIKE)
		bird.brain.clock = 0.12
	var mouth := jaws()
	var pull := clampf(capture_time / limit, 0, 1) * (1.0 - struggle / struggle_needed * 0.6)
	var wriggle: Vector3 = Vector3(sin(capture_time * 31.0), 0, cos(capture_time * 27.0)) * 0.05 * leech.growth
	leech.ends[1].global_position = capture_from[1].lerp(mouth, clampf(capture_time * 6.0, 0, 1))
	leech.ends[0].global_position = capture_from[0].lerp(mouth, pull) + wriggle
	if capture_time < limit: return
	if progress.revives > 0:
		progress.revives -= 1
		escape(0.0)
		health = maxf(health, progress.max_health() * 0.6)
		ui.banner("TOO CHEWY! SECOND HELPING USED", GOLD_TEXT)
	else: die("hornbill" if captor == bird else "swallowed", "Swallowed whole by a %s." % captor_name().to_lower() if captor == bird or not captor.spec.has("boss") else "Swallowed whole by Old Mudjaw.")

const GOLD_TEXT := Color("ffd05c")

func die(kind: String, reason: String) -> void:
	if dying or not running: return
	if kind == "swarm" and progress.revives > 0:
		progress.revives -= 1
		health = progress.max_health() * 0.6
		invulnerable = 2.0
		swarm.area(leech.center(), 1.2 + leech.growth, 60.0, 3.0, false)
		ui.banner("NOT DONE YET! SECOND HELPING USED", GOLD_TEXT)
		return
	health = 0
	dying = true
	feeding = false
	death_kind = kind
	death_reason = reason
	death_time = 0
	death_length = DEATHS[kind]
	leech.drop_fingers()
	for side in range(2): capture_from[side] = leech.ends[side].global_position
	audio.play("defeat", -5.0)
	ui.update_hud(0.0)
	ui.struggle_box.hide()

func update_death(dt: float) -> void:
	death_time += dt
	elapsed += dt * 0.0001
	var focus := capture_from[0]
	var shrink := 1.0
	if death_kind == "hornbill":
		# 0-1.6s pecks, 1.6-3.8s lift and stretch, 3.8-5s swallow, then a satisfied hold.
		var base := Vector3(capture_from[0].x, 0, capture_from[0].z)
		var hover := Vector3(0, 0.16 * bird.size, 0)
		if death_time < 1.6: hover.y += absf(sin(death_time * TAU / 0.8)) * 0.22 * bird.size
		elif death_time < 3.8: hover += Vector3(0, death_time - 1.6, 0) * 0.32 * leech.growth * 1.6
		else: hover += Vector3(0, 0.704 * leech.growth * 1.6, 0)
		bird.model.global_position = base + hover + Vector3(0, 0, 0.42 * bird.size)
		bird.model.rotation = Vector3(-0.5 if death_time < 1.6 else 0.35, 0, 0)
		for i in range(2): bird.wings[i].rotation.z = sin(death_time * 19.0) * 0.6 * (1 if i == 0 else -1)
		var beak: Vector3 = bird.beak()
		leech.ends[1].global_position = beak
		leech.ends[0].global_position = capture_from[0].lerp(beak, clampf((death_time - 3.0) / 1.8, 0, 1))
		shrink = 1.0 - clampf((death_time - 3.8) / 1.2, 0, 1)
		focus = base.lerp(beak, 0.6)
		if fmod(death_time, 0.8) < dt and death_time < 1.7:
			swarm.splash(base + Vector3.UP * 0.05)
			audio.play("chomp", -6.0, 0.8)
	elif death_kind == "swallowed":
		var mouth := jaws()
		var gulp := clampf(death_time / 1.1, 0, 1)
		for side in range(2): leech.ends[side].global_position = capture_from[side].lerp(mouth, gulp)
		shrink = 1.0 - gulp
		captor.visual.scale = Vector3.ONE * (1.0 + 0.16 * sin(clampf((death_time - 0.9) / 0.6, 0, 1) * PI))
		if death_time - dt < 1.1 and death_time >= 1.1: audio.play("frog", -3.0, 0.6)
		focus = captor.body.global_position
	else: shrink = 1.0 - clampf(death_time / 1.2, 0, 1) * 0.8
	leech.pose(shrink)
	leech.skin_mesh.visible = shrink > 0.02
	for end in leech.ends: end.visible = shrink > 0.02
	var close := 0.62 if death_kind != "swarm" else 0.8
	camera.position = camera.position.lerp(focus + Vector3(0, 0.95, 1.12) * view_scale * close, 1.0 - exp(-3.0 * dt))
	if death_time >= death_length: finish(false, death_reason)

## Victory is a choice: go home rich, or stay for bigger bosses.
func keep_feasting() -> void:
	running = true
	invulnerable = 2.0
	health = progress.max_health()
	resume()
	ui.banner("ENDLESS HUNGER. HOW LONG CAN YOU LAST?", Color("ff9ad0"))

func finish(victory: bool, reason: String) -> void:
	if not running: return
	running = false
	dying = false
	captor = null
	set_paused(true)
	var before_dna: int = progress.dna - progress.banked_dna
	var before_level: int = progress.level
	if victory: audio.play("tier", -3.0)
	progress.bank(elapsed)
	ui.show_results(victory, reason, progress.dna - before_dna, progress.level - before_level)
