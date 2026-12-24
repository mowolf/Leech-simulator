extends Node3D
## Up to 170 pests, their blood drops and splashes. No nodes or physics bodies per pest.
const Shapes = preload("res://scripts/shapes.gd")
const Species = preload("res://scripts/species.gd")
const LIMIT := 170
const DROP_LIMIT := 220

class Pest extends RefCounted:
	var kind: String
	var spec: Dictionary
	var at := Vector3.ZERO
	var hp := 1.0
	var bite := 0.0
	var flash := 0.0
	var phase := 0.0
	var push := Vector3.ZERO
	var yaw := 0.0
	var size := 0.07
	var elite := false

var game
var pests: Array[Pest] = []
var batches := {}
var drops: Array = []  # [position, value, velocity, pulled]
var drop_batch: MultiMesh
var splashes: Array[CPUParticles3D] = []
var splash_index := 0
var health_scale := 1.0
var blasts: Array = []  # Explosions queue up, so chains never edit the list mid-loop.

func setup(world: Node3D) -> void:
	game = world
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.4
	material.rim_enabled = true
	material.rim = 0.6
	for kind in Species.PESTS: batches[kind] = Shapes.batch(self, Species.pest_mesh(kind), LIMIT, material, true)
	var blood := StandardMaterial3D.new()
	blood.albedo_color = Color("ff1f45")
	blood.emission_enabled = true
	blood.emission = Color("c4082c")
	blood.emission_energy_multiplier = 1.1
	blood.roughness = 0.1
	drop_batch = Shapes.batch(self, Shapes.combine([["ball", Shapes.at(Vector3.ZERO, Vector3(1, 1.25, 1)), Color.WHITE]]), DROP_LIMIT, blood)
	for i in range(6):
		var spray := CPUParticles3D.new()
		spray.emitting = false
		spray.amount = 10
		spray.lifetime = 0.45
		spray.one_shot = true
		spray.explosiveness = 1.0
		spray.local_coords = false
		spray.direction = Vector3.UP
		spray.spread = 70
		spray.initial_velocity_min = 0.4
		spray.initial_velocity_max = 1.3
		spray.gravity = Vector3(0, -5.0, 0)
		spray.scale_amount_min = 0.010
		spray.scale_amount_max = 0.028
		var drop := SphereMesh.new()
		drop.radial_segments = 6
		drop.rings = 3
		drop.material = blood
		spray.mesh = drop
		add_child(spray)
		splashes.append(spray)

func splash(where: Vector3, _amount: int = 10) -> void:
	var spray := splashes[splash_index]
	splash_index = (splash_index + 1) % splashes.size()
	spray.global_position = where
	spray.restart()

func spawn(kind: String, where: Vector3, elite: bool = false) -> void:
	if pests.size() >= LIMIT: return
	var pest := Pest.new()
	pest.kind = kind
	pest.spec = Species.PESTS[kind]
	pest.hp = float(pest.spec.hp) * (health_scale if kind != "worm" else 1.0)
	pest.phase = randf() * TAU
	pest.size = float(pest.spec.size) * randf_range(0.9, 1.2)
	pest.at = Vector3(clampf(where.x, -39, 39), float(pest.spec.get("fly", 0.0)), clampf(where.z, -39, 39))
	if elite:
		pest.elite = true
		pest.hp *= 9.0
		pest.size *= 2.3
	pests.append(pest)

func update(dt: float) -> void:
	var leech = game.leech
	var center: Vector3 = leech.center()
	var far: float = game.view_scale * 5.0 + 4.0
	var total := pests.size()
	for i in range(total - 1, -1, -1):
		if i >= pests.size(): continue  # A size-up shockwave may have cleared several.
		var pest := pests[i]
		var spec := pest.spec
		var fly := float(spec.get("fly", 0.0))
		var to := center - pest.at
		var height := to.y
		to.y = 0
		var distance := to.length()
		if distance > far:
			# Outrun pests loop back in ahead of the leech instead of being wasted.
			pest.at = Vector3(center.x, pest.at.y, center.z) + leech.facing.rotated(Vector3.UP, randf_range(-1.2, 1.2)) * game.view_scale * 3.2
			continue
		var direction := to / maxf(distance, 0.001)
		pest.phase += dt * 9.0
		if pest.kind == "worm": direction = Vector3(sin(pest.phase * 0.07), 0, cos(pest.phase * 0.05))
		elif spec.has("flees"): direction = (-direction + Vector3(-direction.z, 0, direction.x) * sin(pest.phase * 0.2)).normalized() if distance < 1.8 else Vector3(sin(pest.phase * 0.05), 0, cos(pest.phase * 0.05))
		elif fly > 0: direction = (direction + Vector3(-direction.z, 0, direction.x) * sin(pest.phase * 0.35) * 0.9).normalized()
		pest.at += (direction * float(spec.speed) + pest.push) * dt
		pest.push *= exp(-6.0 * dt)
		if fly > 0: pest.at.y = lerpf(pest.at.y, maxf(fly, center.y) + sin(pest.phase) * 0.03, 1.0 - exp(-3.0 * dt))
		# Cheap crowd separation: a few random neighbours per tick are plenty.
		for n in range(3):
			var other := pests[randi() % pests.size()]
			if other == pest: continue
			var gap := pest.at - other.at
			gap.y = 0
			var room := (pest.size + other.size) * 0.62
			var span := gap.length()
			if span < room and span > 0.0001: pest.at += gap / span * (room - span) * 0.5
		pest.yaw = lerp_angle(pest.yaw, atan2(-direction.x, -direction.z), 1.0 - exp(-10.0 * dt))
		pest.bite = maxf(0, pest.bite - dt)
		pest.flash = maxf(0, pest.flash - dt * 6.0)
		if distance > 1.4 * maxf(1.0, game.view_scale): continue
		var touch: float = leech.distance_to(pest.at)
		var near: float = pest.size * 0.6 + leech.body_radius()
		if pest.kind == "worm":
			if touch < near + 0.05: hit(i, 99.0, Vector3.ZERO)
		elif (leech.lunging() or game.mega > 0) and touch < near + 0.04 * leech.growth + 0.02 and pest.bite <= 0:
			# Lunging bites through the crowd without taking damage.
			pest.bite = 0.35
			if hit(i, game.lunge_damage() * (4.0 if game.mega > 0 else 1.0), direction * -1.2) and game.mega <= 0:
				# A lunge that kills is ready again at once: chain through the crowd.
				leech.cooldown = minf(leech.cooldown, 0.06)
		elif touch < near and pest.bite <= 0 and absf(height) < 0.35 + fly:
			pest.bite = 0.7
			game.hurt(float(spec.damage) * (1.8 if pest.elite else 1.0), str(spec.name))
	explode()
	draw_pests()
	update_drops(dt, center)

func draw_pests() -> void:
	var counts := {}
	for kind in batches: counts[kind] = 0
	for pest in pests:
		var batch: MultiMesh = batches[pest.kind]
		var index: int = counts[pest.kind]
		counts[pest.kind] = index + 1
		var wobble := sin(pest.phase * 1.6) * 0.12
		var basis := Basis(Vector3.UP, pest.yaw + wobble).scaled(Vector3.ONE * pest.size * (1.0 + pest.flash * 0.25))
		batch.set_instance_transform(index, Transform3D(basis, pest.at))
		batch.set_instance_color(index, (Color(2.4, 1.9, 0.5) if pest.elite else Color.WHITE).lerp(Color(4, 4, 4), pest.flash))
	for kind in batches: batches[kind].visible_instance_count = counts[kind]

## Returns true when the pest dies. Removal swaps with the last entry, so iterate backwards.
func hit(index: int, damage: float, push: Vector3) -> bool:
	var pest := pests[index]
	pest.hp -= damage
	pest.flash = 1.0
	pest.push += push * (0.3 if pest.elite else 1.0)
	game.ui.number(pest.at, damage, pest.elite)
	if pest.hp > 0: return false
	pests[index] = pests[-1]
	pests.pop_back()
	if pest.kind == "worm": game.gain(float(pest.spec.blood))
	else: drop(pest.at, float(pest.spec.blood))
	if pest.spec.has("blast"): blasts.append([pest.at, float(pest.spec.blast)])
	game.pest_eaten(pest)
	game.audio.play("chomp", -15.0, clampf(1.5 - pest.size * 3.0, 0.7, 1.4))
	splash(pest.at)
	return true

func explode() -> void:
	for n in range(6):
		if blasts.is_empty(): return
		var blast: Array = blasts.pop_front()
		game.pickups.flare(blast[0], blast[1], Color(1, 0.55, 0.15, 0.8))
		area(blast[0], blast[1], 30.0 + game.elapsed * 0.25, 1.4)
		game.audio.play("zap", -9.0, 0.5)
		game.shake = maxf(game.shake, 0.35)

func area(where: Vector3, radius: float, damage: float, push: float = 0.0, hurts_animals: bool = true) -> int:
	var struck := 0
	for i in range(pests.size() - 1, -1, -1):
		if i >= pests.size(): continue
		var gap := pests[i].at - where
		gap.y *= 0.4
		if gap.length() > radius + pests[i].size * 0.5: continue
		struck += 1
		hit(i, damage, Vector3(gap.x, 0, gap.z).normalized() * push)
	if hurts_animals:
		for animal in game.fauna.animals:
			if game.fauna.is_threat(animal) and flat_distance(animal.body.global_position, where) < radius + 0.25: game.fauna.strike_with_weapon(animal, damage)
	return struck

func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func drop(where: Vector3, value: float) -> void:
	if drops.size() >= DROP_LIMIT:
		drops[randi() % drops.size()][1] += value
		return
	drops.append([Vector3(where.x, 0.05, where.z), value, false])

func burst(where: Vector3, total: float, pieces: int) -> void:
	for i in range(pieces): drop(where + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), total / pieces)

func update_drops(dt: float, center: Vector3) -> void:
	var range_now: float = (0.38 + game.leech.growth * 0.45) * game.progress.pickup_multiplier()
	for i in range(drops.size() - 1, -1, -1):
		var item: Array = drops[i]
		var gap: Vector3 = center - item[0]
		var distance := gap.length()
		if distance < range_now: item[2] = true
		if item[2]: item[0] += gap / maxf(distance, 0.001) * minf(distance, (2.6 + game.leech.growth * 3.0) * dt)
		if distance < 0.09 + game.leech.growth * 0.1:
			game.gain(item[1])
			game.audio.play("pickup", -19.0, randf_range(0.9, 1.3))
			drops[i] = drops[-1]
			drops.pop_back()
	drop_batch.visible_instance_count = drops.size()
	var pulse: float = 1.0 + sin(game.elapsed * 7.0) * 0.12
	for i in range(drops.size()):
		var item: Array = drops[i]
		var size: float = (0.026 + minf(0.05, float(item[1]) * 0.0022)) * pulse * (0.8 + game.view_scale * 0.25)
		drop_batch.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), item[0]))
