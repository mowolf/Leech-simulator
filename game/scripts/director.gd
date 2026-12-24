extends RefCounted
## Paces a run: denser waves, new species, hunters, birds, hordes, and a boss at five minutes.
const Species = preload("res://scripts/species.gd")
## Bosses by time. After the last one, they repeat every two minutes with more blood.
const BOSSES := [[150.0, "king"], [300.0, "croc"], [420.0, "dread"]]
var game
var rng := RandomNumberGenerator.new()
var pest_clock := 0.5
var animal_clock := 0.0
var next_horde := 55.0
var horde_count := 0
var met := {}
var boss = null
var bosses_sent := 0
var elite_clock := 40.0
var gold_clock := 26.0
var gift_clock := 18.0

func setup(world: Node3D) -> void:
	game = world
	rng.randomize()
	# A few easy meals in sight make the first ten seconds productive.
	for i in range(3): game.fauna.spawn("snail", ring(rng.randf_range(0.9, 1.6)))
	for i in range(8): game.swarm.spawn("worm", ring(rng.randf_range(0.5, 1.8)))
	game.fauna.spawn("gecko", ring(2.2))

func ring(radius: float) -> Vector3:
	var angle := rng.randf() * TAU
	var p: Vector3 = game.leech.center() + Vector3(cos(angle), 0, sin(angle)) * radius
	# Reflect rather than clamp, so nothing piles up on the map edge.
	if absf(p.x) > 38: p.x = game.leech.center().x - cos(angle) * radius
	if absf(p.z) > 38: p.z = game.leech.center().z - sin(angle) * radius
	return Vector3(p.x, 0, p.z)

func meet(kind: String, text: String, color: Color) -> void:
	if met.has(kind): return
	met[kind] = true
	game.ui.banner(text, color)

func update(dt: float) -> void:
	var t: float = game.elapsed
	game.swarm.health_scale = (1.0 + pow(t / 95.0, 1.65)) * pow(1.35, maxf(0, t - 300) / 60.0)
	pest_clock -= dt
	if pest_clock <= 0:
		pest_clock = maxf(0.28, 0.95 - t * 0.0026)
		for i in range(1 + int(t / 75.0)): game.swarm.spawn(pick_pest(t), ring(game.view_scale * rng.randf_range(2.0, 2.7)))
	if t > next_horde:
		next_horde += 50.0
		horde_count += 1
		var pool: Array[String] = []
		for kind in Species.PESTS:
			if not kind in ["worm", "gold", "bomber"] and t >= float(Species.PESTS[kind].from): pool.append(kind)
		var kind := pool[mini(horde_count - 1, pool.size() - 1)]
		var number := 16 + horde_count * 3
		for i in range(number):
			var angle := TAU * i / number
			game.swarm.spawn(kind, game.leech.center() + Vector3(cos(angle), 0, sin(angle)) * game.view_scale * 2.1)
		game.ui.banner("HORDE: %s!" % Species.PESTS[kind].name, Color("ff8a4d"))
	animal_clock -= dt
	if animal_clock <= 0:
		animal_clock = 0.9
		stock_forest(t)
	elite_clock -= dt
	if elite_clock <= 0:
		elite_clock = 44.0
		game.swarm.spawn(pick_pest(t, true), ring(game.view_scale * 2.2), true)
		game.ui.banner("GOLDEN ELITE! IT CARRIES TREASURE", Color("ffd84d"))
	gold_clock -= dt
	if gold_clock <= 0:
		gold_clock = rng.randf_range(26.0, 38.0)
		game.swarm.spawn("gold", ring(game.view_scale * 1.5))
		game.ui.toast("GOLDEN BEETLE! CATCH IT FOR DNA")
	gift_clock -= dt
	if gift_clock <= 0:
		gift_clock = rng.randf_range(17.0, 25.0)
		game.pickups.gift(ring(game.view_scale * rng.randf_range(1.3, 1.9)))
	if boss != null and boss.state == game.fauna.State.DRAINED: boss = null
	if boss == null and t >= next_boss_time(): send_boss()

func next_boss_time() -> float:
	if bosses_sent < BOSSES.size(): return BOSSES[bosses_sent][0]
	return float(BOSSES[-1][0]) + 120.0 * (bosses_sent - BOSSES.size() + 1)

func send_boss() -> void:
	var kind: String = BOSSES[bosses_sent][1] if bosses_sent < BOSSES.size() else ["king", "croc", "dread"][bosses_sent % 3]
	boss = game.fauna.spawn(kind, ring(3.0 + game.view_scale))
	var laps := bosses_sent - BOSSES.size() + 1
	if laps > 0: boss.capacity = 9000.0 * pow(1.45, laps)
	bosses_sent += 1
	game.ui.banner("%s HAS WOKEN. DRAIN IT!" % boss.spec.name, Color("ff5a4d"))
	game.audio.play("roar", -3.0, 0.8)

func pick_pest(t: float, tough: bool = false) -> String:
	var total := 0.0
	var options := []
	for kind in Species.PESTS:
		var spec: Dictionary = Species.PESTS[kind]
		var age := t - float(spec.from)
		if age < 0 or float(spec.weight) <= 0 or (tough and (kind == "worm" or spec.has("blast"))): continue
		# Newer species dominate; old ones fade but never vanish.
		var weight := float(spec.weight) * (1.0 if kind == "worm" else clampf(age / 12.0, 0.3, 1.0) * maxf(0.15, 1.0 - age / 200.0))
		total += weight
		options.append([kind, weight])
	var roll := rng.randf() * total
	for option in options:
		roll -= option[1]
		if roll <= 0:
			if option[0] != "worm" and option[0] != "ant": meet(option[0], "NEW PEST: %s" % Species.PESTS[option[0]].name, Color("ffcf6b"))
			return option[0]
	return "ant"

func stock_forest(t: float) -> void:
	var tier: int = game.progress.tier()
	var hunters := 0
	var food := 0
	for animal in game.fauna.animals:
		if game.fauna.is_threat(animal): hunters += 1
		elif game.fauna.can_feed(animal): food += 1
	var where := ring(game.view_scale * rng.randf_range(2.6, 3.6) + 0.8)
	# Always one hunter from further up the food chain, more as the run goes on.
	var wanted := 0 if t < 14 else mini(3, 1 + int(t / 110.0))
	if hunters < wanted:
		var options: Array[String] = []
		for kind in ["frog", "snake", "tiger"]:
			if int(Species.ANIMALS[kind].tier) > tier: options.append(kind)
		var ready_kinds := options.filter(func(kind): return t >= {"frog": 14.0, "snake": 80.0, "tiger": 170.0}[kind])
		if not ready_kinds.is_empty():
			var kind: String = ready_kinds[rng.randi_range(0, ready_kinds.size() - 1)]
			game.fauna.spawn(kind, where)
			meet(kind, "%s! IT SWALLOWS LEECHES YOUR SIZE" % Species.ANIMALS[kind].name, Color("ff6a4d"))
			return
	if game.fauna.animals.size() >= 14: return
	var pool: Array[String] = []
	for kind in Species.ANIMALS:
		var spec: Dictionary = Species.ANIMALS[kind]
		var gap := int(spec.tier) - tier
		if spec.has("boss") or gap > 1 or (gap > 0 and (food < 5 or spec.has("hunts"))): continue
		# Prefer meals of the current tier; much smaller animals stop showing up.
		for i in range([4, 5, 2, 1, 0, 0][-gap] if gap <= 0 else 1): pool.append(kind)
	if not pool.is_empty(): game.fauna.spawn(pool[rng.randi_range(0, pool.size() - 1)], where)
