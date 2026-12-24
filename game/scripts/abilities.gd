extends Node3D
## Auto-firing mutations. Levels live in progression.gd; this file is only their behaviour.
const Shapes = preload("res://scripts/shapes.gd")
var game
var clocks := {"spit": 0.6, "slime": 0.0, "whip": 1.0, "storm": 1.5, "brood": 0.0}
var shots: Array = []  # [position, velocity, life, pierce, damage]
var shot_batch: MultiMesh
var puddles: Array = []  # [position, radius, life]
var puddle_batch: MultiMesh
var puddle_tick := 0.0
var brood_batch: MultiMesh
var brood_angle := 0.0
var brood_offset := 0.0
var ring := MeshInstance3D.new()
var ring_life := 0.0
var ring_size := 1.0
var bolts: Array[MeshInstance3D] = []
var bolt_life := 0.0

func setup(world: Node3D) -> void:
	game = world
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("ff3b5c")
	red.emission_enabled = true
	red.emission = Color("ff2347")
	var blob := Shapes.combine([["ball", Shapes.at(Vector3.ZERO, Vector3(1, 1, 1.8)), Color.WHITE]])
	shot_batch = Shapes.batch(self, blob, 96, red)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 14
	disc.rings = 1
	puddle_batch = Shapes.batch(self, disc, 48, Shapes.unshaded(Color(0.55, 1.0, 0.2, 0.42)))
	var baby := StandardMaterial3D.new()
	baby.vertex_color_use_as_albedo = true
	baby.roughness = 0.2
	brood_batch = Shapes.batch(self, Shapes.combine([
		["ball", Shapes.at(Vector3.ZERO, Vector3(0.5, 0.4, 1.4)), Color("e0588f")],
		["ball", Shapes.at(Vector3(-0.14, 0.2, -0.5), Vector3.ONE * 0.22), Color.WHITE],
		["ball", Shapes.at(Vector3(0.14, 0.2, -0.5), Vector3.ONE * 0.22), Color.WHITE]]), 10, baby)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = Shapes.unshaded(Color(1, 0.75, 0.85, 0.7))
	ring.hide()
	add_child(ring)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.05
	beam.bottom_radius = 0.02
	beam.height = 6
	beam.radial_segments = 5
	for i in range(10):
		var bolt := MeshInstance3D.new()
		bolt.mesh = beam
		bolt.material_override = Shapes.unshaded(Color(0.8, 0.95, 1.0, 0.95))
		bolt.hide()
		add_child(bolt)
		bolts.append(bolt)

func level(key: String) -> int: return game.progress.mutation(key)

func ready(key: String, dt: float, period: float) -> bool:
	if level(key) < 1: return false
	clocks[key] -= dt
	if clocks[key] > 0: return false
	clocks[key] = period
	return true

func targets(from: Vector3, limit: float, amount: int) -> Array[Vector3]:
	var found: Array = []
	for pest in game.swarm.pests:
		if pest.kind == "worm": continue
		var distance: float = pest.at.distance_to(from)
		if distance < limit: found.append([distance, pest.at])
	for animal in game.fauna.animals:
		if not game.fauna.is_threat(animal) or game.leech.attached_host() == animal.body: continue
		var distance: float = animal.body.global_position.distance_to(from)
		if distance < limit: found.append([distance, animal.body.global_position + Vector3.UP * 0.12])
	found.sort_custom(func(a, b): return a[0] < b[0])
	var result: Array[Vector3] = []
	for i in range(mini(amount, found.size())): result.append(found[i][1])
	return result

func update(dt: float) -> void:
	var center: Vector3 = game.leech.center()
	var growth: float = game.leech.growth
	var view: float = game.view_scale
	var power: float = game.progress.damage_multiplier() * (1.0 + game.progress.tier() * 0.3)
	var rank := level("spit")
	if game.progress.evolved("spit"):
		if ready("spit", dt, 0.5):
			brood_offset += 0.2
			for i in range(12):
				if shots.size() < 96: shots.append([center + Vector3.UP * 0.03, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0 + brood_offset) * (2.8 + growth), 1.0, 4, 20.0 * power])
	elif ready("spit", dt, 0.85 if rank < 3 else 0.6):
		for at in targets(center, view * 2.1, [0, 1, 2, 2, 3, 5][rank]):
			if shots.size() < 64:
				var way := (at - center).normalized()
				shots.append([center + Vector3.UP * 0.03, way * (3.0 + growth), 1.1, 2 if rank == 5 else 0, (7.0 + rank * 2.0) * power])
	update_shots(dt, growth)
	rank = level("slime")
	if game.leech.moving and center.y < 0.3 and ready("slime", dt, 0.32):
		if puddles.size() >= 48: puddles.pop_front()
		puddles.append([Vector3(center.x, 0.02 + randf() * 0.01, center.z), (0.16 + growth * 0.16) * (1.0 + 0.18 * rank) * (1.5 if game.progress.evolved("slime") else 1.0), 2.6 + (1.8 if rank >= 4 else 0.0)])
	update_puddles(dt, rank, power)
	rank = level("whip")
	var cyclone: bool = game.progress.evolved("whip")
	if ready("whip", dt, 0.45 if cyclone else (1.9 if rank < 3 else 1.3)):
		ring_size = (0.42 + growth * 0.45) * (1.0 + rank * 0.12) * (1.35 if cyclone else 1.0)
		ring_life = 0.28
		if game.swarm.area(center, ring_size, (8.0 + rank * 3.0) * power * (2.0 if rank == 5 else 1.0), -1.1 if cyclone else 1.6) > 0: game.audio.play("lunge", -18.0, 1.5)
	ring_life = maxf(0, ring_life - dt)
	ring.visible = ring_life > 0
	if ring.visible:
		ring.global_position = center
		ring.scale = Vector3(1, 0.3, 1) * ring_size * (1.0 - ring_life / 0.28 * 0.8)
	update_brood(dt, center, growth, power)
	rank = level("storm")
	if ready("storm", dt, 2.4):
		var struck := targets(center, view * 2.4, 40)
		struck.shuffle()
		var number := mini(struck.size(), 10 if game.progress.evolved("storm") else [0, 1, 2, 2, 3, 5][rank])
		for i in range(number):
			bolts[i].global_position = struck[i] + Vector3.UP * 3
			bolts[i].show()
			game.swarm.area(struck[i], (0.28 + growth * 0.2) * (1.4 if rank >= 3 else 1.0), (16.0 + rank * 5.0) * power, 0.8)
		if number > 0:
			bolt_life = 0.13
			game.audio.play("zap", -15.0)
	bolt_life -= dt
	if bolt_life <= 0:
		for bolt in bolts: bolt.hide()

func update_shots(dt: float, growth: float) -> void:
	var size := 0.028 + growth * 0.022
	for i in range(shots.size() - 1, -1, -1):
		var shot: Array = shots[i]
		shot[0] += shot[1] * dt
		shot[2] -= dt
		var gone: bool = shot[2] <= 0
		for k in range(game.swarm.pests.size() - 1, -1, -1):
			if k >= game.swarm.pests.size(): continue
			var pest = game.swarm.pests[k]
			if pest.kind == "worm" or pest.at.distance_squared_to(shot[0]) > pow(pest.size * 0.6 + size, 2): continue
			game.swarm.hit(k, shot[4], shot[1].normalized() * 0.5)
			shot[3] -= 1
			if shot[3] < 0:
				gone = true
				break
		if not gone:
			for animal in game.fauna.animals:
				if game.fauna.is_threat(animal) and game.swarm.flat_distance(animal.body.global_position, shot[0]) < (0.75 if animal.spec.has("boss") else 0.3):
					game.fauna.strike_with_weapon(animal, shot[4])
					gone = true
					break
		if gone:
			shots[i] = shots[-1]
			shots.pop_back()
	shot_batch.visible_instance_count = shots.size()
	for i in range(shots.size()):
		var way: Vector3 = shots[i][1]
		shot_batch.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)).scaled(Vector3.ONE * size * 1.6), shots[i][0]))

func update_puddles(dt: float, rank: int, power: float) -> void:
	puddle_tick -= dt
	var burn := puddle_tick <= 0
	if burn: puddle_tick = 0.3
	for i in range(puddles.size() - 1, -1, -1):
		puddles[i][2] -= dt
		if puddles[i][2] <= 0: puddles.remove_at(i)
	if burn and not puddles.is_empty():
		var damage := (2.2 + rank * 0.9 + (2.0 if rank >= 3 else 0.0)) * power * (1.8 if game.progress.evolved("slime") else 1.0)
		if game.progress.evolved("slime"): game.heal(0.7)
		for k in range(game.swarm.pests.size() - 1, -1, -1):
			if k >= game.swarm.pests.size(): continue
			var pest = game.swarm.pests[k]
			if pest.spec.has("fly"): continue
			for puddle in puddles:
				if game.swarm.flat_distance(puddle[0], pest.at) < puddle[1]:
					game.swarm.hit(k, damage, Vector3.ZERO)
					break
	puddle_batch.visible_instance_count = puddles.size()
	for i in range(puddles.size()):
		var shrink := clampf(puddles[i][2] * 2.0, 0.05, 1.0)
		puddle_batch.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(puddles[i][1] * shrink, 1, puddles[i][1] * shrink)), puddles[i][0]))

func update_brood(dt: float, center: Vector3, growth: float, power: float) -> void:
	var rank := level("brood")
	var number: int = 10 if game.progress.evolved("brood") else [0, 2, 3, 3, 4, 6][rank]
	brood_batch.visible_instance_count = number
	if number == 0: return
	brood_angle += dt * (3.0 if rank < 3 else 4.6)
	clocks.brood -= dt
	var bite: bool = clocks.brood <= 0
	if bite: clocks.brood = 0.22
	var orbit := 0.34 + growth * 0.42
	var size := 0.09 + growth * 0.07
	for i in range(number):
		var angle := brood_angle + TAU * i / number
		var at := center + Vector3(cos(angle), 0, sin(angle)) * orbit * (1.55 if number == 10 and i % 2 == 1 else 1.0)
		at.y = maxf(center.y, 0.05) + sin(brood_angle * 2.0 + i) * 0.03
		brood_batch.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -angle + PI).scaled(Vector3.ONE * size), at))
		if bite: game.swarm.area(at, size * 0.8, (4.0 + rank * 1.4) * power, 0.7)
