extends Node3D
## Living animals: wandering prey, hunters that swallow small leeches, and the boss.
const Shapes = preload("res://scripts/shapes.gd")
const Species = preload("res://scripts/species.gd")
enum State { WANDER, STALK, WINDUP, STRIKE, RECOVER, DRAINED }

class Animal extends RefCounted:
	var kind: String
	var spec: Dictionary
	var body: AnimatableBody3D
	var visual: MeshInstance3D
	var limbs: Array = []
	var label: Label3D
	var meal := 0.0
	var capacity := 1.0
	var state: int = State.WANDER
	var clock := 0.0
	var turn_clock := 0.0
	var heading := Vector3.FORWARD
	var aim := Vector3.FORWARD
	var strike_from := Vector3.ZERO
	var awareness := 0.0
	var hurt := 0.0
	var speed_now := 0.0
	var phase := 0.0

var game
var animals: Array[Animal] = []
var warning := MeshInstance3D.new()
var tongue := MeshInstance3D.new()
var creature := ShaderMaterial.new()
var hunting := false
var blood_clock := 0.0

func setup(world: Node3D) -> void:
	game = world
	creature.shader = load("res://shaders/creature.gdshader")
	var strip := BoxMesh.new()
	strip.size = Vector3(1, 0.01, 1)
	warning.mesh = strip
	warning.material_override = Shapes.unshaded(Color(1, 0.12, 0.08, 0.4), true)
	warning.hide()
	add_child(warning)
	tongue.mesh = Shapes.combine([["tube", Shapes.at(Vector3(0, 0, -0.5), Vector3(0.06, 1, 0.06), Vector3(PI / 2, 0, 0)), Color("ff5d86")]])
	tongue.material_override = creature
	tongue.hide()
	add_child(tongue)

func spawn(kind: String, where: Vector3) -> Animal:
	var animal := Animal.new()
	var model: Dictionary = Species.model(kind)
	animal.kind = kind
	animal.spec = Species.ANIMALS[kind]
	animal.capacity = float(animal.spec.blood)
	animal.phase = randf() * TAU
	animal.heading = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	animal.body = AnimatableBody3D.new()
	animal.body.sync_to_physics = false
	animal.body.set_meta("animal", animal)
	add_child(animal.body)
	animal.body.global_position = where
	animal.visual = MeshInstance3D.new()
	animal.visual.mesh = model.mesh
	animal.visual.material_override = creature
	animal.body.add_child(animal.visual)
	for limb in model.limbs:
		var node := MeshInstance3D.new()
		node.mesh = limb.mesh
		node.material_override = creature
		node.position = limb.pivot
		animal.visual.add_child(node)
		animal.limbs.append([node, limb])
	for contact in model.contacts:
		var collision := CollisionShape3D.new()
		collision.shape = contact.shape
		collision.transform = contact.place
		collision.set_meta("feedable", contact.tough == "")
		collision.set_meta("zone", contact.tough)
		animal.body.add_child(collision)
	animal.label = Label3D.new()
	animal.label.font_size = 64
	animal.label.outline_size = 20
	animal.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	animal.label.no_depth_test = true
	animal.label.fixed_size = true
	animal.label.pixel_size = 0.00062
	animal.label.position.y = float(model.height) + 0.12
	animal.body.add_child(animal.label)
	animals.append(animal)
	return animal

func can_feed(animal: Animal) -> bool:
	return animal.state != State.DRAINED and (game.mega > 0 or game.progress.tier() >= int(animal.spec.tier))

func is_threat(animal: Animal) -> bool:
	return animal.spec.has("hunts") and animal.state != State.DRAINED and (animal.spec.has("boss") or not can_feed(animal))

func touched(animal: Animal, hit: Dictionary) -> void:
	if not hit.feedable: game.ui.toast("%s! FIND BARE SKIN" % str(hit.zone).to_upper())
	elif not can_feed(animal) and animal.state != State.DRAINED: game.ui.toast("SKIN TOO THICK! GROW TO %s" % game.progress.TIER_NAMES[int(animal.spec.tier)])

func update(dt: float) -> void:
	hunting = false
	var show_warning := false
	var center: Vector3 = game.leech.center()
	blood_clock += dt
	var spray := blood_clock > 0.22
	if spray: blood_clock = 0.0
	game.feeding = false
	for i in range(animals.size() - 1, -1, -1):
		var animal := animals[i]
		var body := animal.body
		var away := center - body.global_position
		away.y = 0
		var distance := away.length()
		animal.clock += dt
		animal.hurt = maxf(0, animal.hurt - dt * 5.0)
		if animal.state == State.DRAINED:
			animal.visual.scale = Vector3(1, maxf(0.12, 1.0 - animal.clock * 1.6), 1)
			if animal.clock > 1.6: remove(i)
			continue
		if distance > 22.0 and not animal.spec.has("boss") and game.captor != animal:
			remove(i)
			continue
		var ridden: bool = game.leech.attached_host() == body
		if ridden: feed(animal, dt, spray)
		if animal.state == State.DRAINED: continue
		if is_threat(animal): hunt(animal, dt, center, away, distance, ridden)
		else: wander(animal, dt, away, distance, ridden)
		if animal.spec.has("flicks"): notice(animal, dt, ridden)
		if animal.state == State.WINDUP and not show_warning:
			show_warning = true
			var length := float(animal.spec.range) * 1.1
			warning.scale = Vector3(float(animal.spec.width) * 2.0, 1, length)
			warning.global_position = Vector3(body.global_position.x, 0.03, body.global_position.z) + animal.aim * length * 0.5
			warning.rotation.y = atan2(-animal.aim.x, -animal.aim.z)
			(warning.material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.25 * absf(sin(animal.clock * 16.0))
		animate(animal, dt)
		var threat := is_threat(animal)
		# Only name what matters now: threats, a worthwhile meal, or the next rung up.
		var relevant: bool = threat or int(animal.spec.tier) >= game.progress.tier() - 1
		animal.label.visible = relevant and distance < 3.0 + game.view_scale * 1.5 and game.camera.unproject_position(animal.label.global_position).y > 185.0
		if animal.label.visible:
			animal.label.modulate = Color("ff6a4d") if threat else (Color("a8ff7a") if can_feed(animal) else Color("d6d0b8"))
			var text := str(animal.spec.name)
			if animal.meal > 0: text = "%s %d%%" % [text, 100.0 * (1.0 - animal.meal / animal.capacity)]
			elif threat: text = "! " + text + " !"
			if animal.label.text != text: animal.label.text = text
	warning.visible = show_warning

func wander(animal: Animal, dt: float, away: Vector3, distance: float, ridden: bool) -> void:
	animal.state = State.WANDER
	animal.turn_clock -= dt
	if animal.turn_clock <= 0:
		animal.turn_clock = randf_range(1.2, 3.5)
		animal.heading = animal.heading.rotated(Vector3.UP, randf_range(-1.2, 1.2))
		var home: Vector3 = -animal.body.global_position
		if home.length() > 30: animal.heading = Vector3(home.x, 0, home.z).normalized()
	var speed := float(animal.spec.speed) * 0.55
	# Prey bolts when bitten or when a big leech closes in.
	if ridden: speed = float(animal.spec.speed) * 0.9
	elif distance < 0.9 and can_feed(animal):
		speed = float(animal.spec.speed) * 0.8
		if distance > 0.05: animal.heading = animal.heading.slerp(-away.normalized(), clampf(dt * 3.0, 0, 1)).normalized() if animal.heading.dot(-away.normalized()) > -0.95 else -away.normalized()
	walk(animal, dt, animal.heading, speed)

func walk(animal: Animal, dt: float, direction: Vector3, speed: float) -> void:
	direction.y = 0
	if direction.length_squared() < 0.0001: return
	direction = direction.normalized()
	var body := animal.body
	var yaw := atan2(-direction.x, -direction.z)
	body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-7.0 * dt))
	var hop := 1.0
	if animal.spec.has("hop"):
		var beat := fmod(animal.phase + game.elapsed * 1.5, 1.0)
		hop = 2.0 if beat < 0.5 else 0.0
		body.global_position.y = sin(clampf(beat * 2.0, 0, 1) * PI) * 0.16
	animal.speed_now = speed * hop
	var next: Vector3 = body.global_position + direction * speed * hop * dt
	if absf(next.x) > 38 or absf(next.z) > 38: animal.heading = -animal.heading
	else: body.global_position = next

func hunt(animal: Animal, dt: float, center: Vector3, away: Vector3, distance: float, ridden: bool) -> void:
	var spec := animal.spec
	var toward := away.normalized() if distance > 0.01 else animal.aim
	var strike_range := float(spec.range)
	var safe: bool = game.captor != null or game.dying or game.invulnerable > 0 or center.y > 0.55 + strike_range * 0.15
	match animal.state:
		State.WANDER, State.DRAINED:
			if distance < float(spec.notice) * maxf(0.5, game.progress.notice_multiplier()) and not safe and not ridden: enter(animal, State.STALK)
			else:
				var before := animal.state
				wander(animal, dt, Vector3.ZERO, 99.0, ridden)
				animal.state = before
				if ridden and spec.has("boss") and animal.clock > 3.2: buck(animal)
		State.STALK:
			hunting = true
			if ridden:
				enter(animal, State.WANDER)
				return
			if safe or distance > float(spec.notice) * 1.6: enter(animal, State.WANDER)
			elif distance < strike_range * 0.85 and animal.clock > 0.35:
				animal.aim = toward
				enter(animal, State.WINDUP)
				game.audio.play(str(spec.sound), -8.0)
			else: walk(animal, dt, toward, float(spec.speed))
		State.WINDUP:
			hunting = true
			var windup := float(spec.windup) / sqrt(maxf(0.4, game.progress.notice_multiplier()))
			# The strike direction locks before it lands: a lunge out of the red strip dodges it.
			if animal.clock < windup * 0.5: animal.aim = animal.aim.lerp(toward, 1.0 - exp(-9.0 * dt)).normalized()
			animal.body.rotation.y = lerp_angle(animal.body.rotation.y, atan2(-animal.aim.x, -animal.aim.z), 1.0 - exp(-14.0 * dt))
			animal.speed_now = 0
			animal.body.global_position.y = 0
			if ridden: enter(animal, State.WANDER)
			elif animal.clock >= windup:
				animal.strike_from = animal.body.global_position
				enter(animal, State.STRIKE)
		State.STRIKE:
			hunting = true
			var t := clampf(animal.clock / float(spec.strike), 0, 1)
			var extent := strike_range * 1.1 * t
			if animal.spec.has("tongue"):
				tongue.show()
				tongue.global_position = animal.body.global_position + Vector3.UP * (0.14 if not spec.has("boss") else 0.42) + animal.aim * 0.2
				tongue.rotation = Vector3(0, atan2(-animal.aim.x, -animal.aim.z), 0)
				tongue.scale = Vector3(3 if spec.has("boss") else 1, 3 if spec.has("boss") else 1, maxf(0.01, extent - 0.2))
			else: animal.body.global_position = animal.strike_from + animal.aim * extent * 0.62
			var tip := animal.strike_from + animal.aim * extent
			var nearest := Geometry3D.get_closest_point_to_segment(Vector3(center.x, 0, center.z), animal.strike_from, tip)
			if not safe and center.y < 0.45 and Vector2(center.x - nearest.x, center.z - nearest.z).length() < float(spec.width) + game.leech.growth * 0.08:
				tongue.hide()
				enter(animal, State.RECOVER)
				game.captured(animal)
			elif animal.clock > float(spec.strike) + 0.08:
				tongue.hide()
				enter(animal, State.RECOVER)
		State.RECOVER:
			animal.speed_now = 0
			if ridden or animal.clock > (1.3 if spec.has("boss") else 2.2): enter(animal, State.WANDER)

func enter(animal: Animal, state: int) -> void:
	animal.state = state
	animal.clock = 0.0

func mouth(animal: Animal) -> Vector3:
	var model: Dictionary = Species.model(animal.kind)
	return animal.body.to_global(Vector3(0, minf(float(model.height) * 0.6, 0.8), -float(animal.spec.range) * (0.62 if animal.spec.has("boss") else 0.3)))

func feed(animal: Animal, dt: float, spray: bool) -> void:
	if not can_feed(animal): return
	var fed := false
	for side in range(2):
		if game.leech.latched[side] and game.leech.owners[side] == animal.body and game.leech.feedable[side]: fed = true
	if not fed: return
	game.feeding = true
	var rate: float = (16.0 + 15.0 * maxi(game.progress.tier(), 3 if game.mega > 0 else 0)) * game.progress.feed_multiplier()
	drain(animal, rate * dt, true)
	game.heal(rate * dt * 0.10)
	animal.hurt = maxf(animal.hurt, 0.35)
	if spray: game.swarm.splash(game.leech.center(), 5)

## Blood leaves an animal either through a feeding leech or as drops knocked loose by weapons.
func drain(animal: Animal, amount: float, swallowed: bool) -> void:
	if animal.state == State.DRAINED: return
	var taken := minf(amount, animal.capacity - animal.meal)
	animal.meal += taken
	if swallowed: game.gain(taken * (0.15 if animal.spec.has("boss") else 1.0))
	if animal.meal >= animal.capacity - 0.01:
		if animal.state == State.STRIKE: tongue.hide()
		enter(animal, State.DRAINED)
		animal.label.hide()
		game.leech.let_go_of(animal.body)
		game.fauna_drained(animal)

func strike_with_weapon(animal: Animal, damage: float) -> void:
	animal.hurt = 1.0
	drain(animal, damage * (1.0 if can_feed(animal) else 0.3), false)

## Humans, monkeys and the boss get rid of freeloaders.
func notice(animal: Animal, dt: float, ridden: bool) -> void:
	if ridden: animal.awareness += dt * float(animal.spec.flicks) * game.progress.notice_multiplier() * (1.6 if game.leech.moving else 1.0)
	else: animal.awareness = maxf(0, animal.awareness - dt * 0.2)
	if ridden and animal.awareness > 0.6: game.ui.toast("%s FEELS YOU…" % str(animal.spec.name))
	if animal.awareness >= 1.0 and ridden:
		animal.awareness = 0.3
		game.ui.toast("FLICKED OFF!")
		throw_rider(animal, 1.6)

func buck(animal: Animal) -> void:
	animal.clock = 0
	game.ui.toast("%s SHAKES YOU OFF!" % str(animal.spec.name))
	throw_rider(animal, 2.4)

func throw_rider(animal: Animal, power: float) -> void:
	var outward: Vector3 = game.leech.center() - animal.body.global_position
	outward.y = 0
	if outward.length_squared() < 0.01: outward = Vector3.BACK
	game.leech.launch(outward.normalized() * power, Vector3.UP * 1.7)
	game.leech.stun = 0.35
	game.invulnerable = maxf(game.invulnerable, 0.8)
	animal.body.set_meta("swat", 0.6)

func animate(animal: Animal, dt: float) -> void:
	var swat := maxf(0, float(animal.body.get_meta("swat", 0.0)) - dt)
	if swat > 0 or animal.body.has_meta("swat"): animal.body.set_meta("swat", swat)
	var stride := clampf(animal.speed_now * 1.6, 0, 0.7)
	for limb in animal.limbs:
		var node: MeshInstance3D = limb[0]
		if limb[1].jaw: node.rotation.x = 0.55 if animal.state == State.WINDUP else (0.25 if animal.state == State.STRIKE else 0.04)
		elif limb[1].arm: node.rotation = Vector3(sin(game.elapsed * 5.0 + node.position.x * 5.0) * stride, 0, sin(swat * 22.0) * 0.9)
		else: node.rotation.x = sin(game.elapsed * (6.0 + animal.speed_now * 5.0) + animal.phase) * float(limb[1].leg) * stride
	var squash := 1.0
	if animal.state == State.WINDUP: squash = 0.78 + 0.05 * sin(animal.clock * 40.0)
	animal.visual.scale = animal.visual.scale.lerp(Vector3(2.0 - squash, squash, 2.0 - squash) if squash < 1 else Vector3.ONE, 1.0 - exp(-14.0 * dt))
	animal.visual.set_instance_shader_parameter("hurt", animal.hurt * 0.4)

func remove(index: int) -> void:
	var animal := animals[index]
	game.leech.let_go_of(animal.body)
	if animal.state == State.STRIKE: tongue.hide()
	animal.body.queue_free()
	animals.remove_at(index)

func count(kind: String) -> int:
	var total := 0
	for animal in animals:
		if animal.kind == kind: total += 1
	return total
