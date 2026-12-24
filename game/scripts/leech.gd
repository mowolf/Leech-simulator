extends Node3D
## Two directly dragged suckers. Drag to place, hold far to slither, flick to lunge.
const Shapes = preload("res://scripts/shapes.gd")
const RADIUS := 0.037
const MAX_SPAN := 1.1
const DRAG_GAIN := 0.0036
const PULL_START := 95.0
const FLICK_SPEED := 600.0
const FLICK_DISTANCE := 38.0
const LUNGE_COOLDOWN := 0.22
var game
var growth := 0.4
var ends: Array[Node3D] = []
var skin = preload("res://scripts/elastic_skin.gd").new()
var skin_mesh := MeshInstance3D.new()
# Per sucker: 0 = tail (left thumb), 1 = head (right thumb).
var latched: Array[bool] = [true, true]
var owners: Array[Node3D] = [null, null]
var owner_local: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var feedable: Array[bool] = [false, false]
var normals: Array[Vector3] = [Vector3.UP, Vector3.UP]
var fall: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var targets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var pull: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var recoil: Array[bool] = [false, false]
var recoil_time := 0.0
# finger id -> {side, origin, start, at, trail}
var fingers := {}
var moving := false
var airborne := 0.0
var cooldown := 0.0
var no_bite := 0.0
var stun := 0.0
var facing := Vector3.FORWARD
var glow := OmniLight3D.new()

func setup(world: Node3D) -> void:
	game = world
	growth = game.progress.scale_value()
	skin.growth = growth
	for side in range(2):
		var end := Node3D.new()
		add_child(end)
		end.position = Vector3((side - 0.5) * 0.5 * growth, sucker(), 0)
		var parts := [["ball", Shapes.at(Vector3.ZERO, Vector3(0.40, 0.26, 0.40)), Color("ff6fae")],
			["ball", Shapes.at(Vector3(0, -0.09, 0), Vector3(0.44, 0.10, 0.44)), Color("ffd36b")]]
		if side == 1:
			for x in [-0.11, 0.11]:
				parts.append(["ball", Shapes.at(Vector3(x, 0.17, -0.08), Vector3.ONE * 0.16), Color.WHITE])
				parts.append(["ball", Shapes.at(Vector3(x, 0.20, -0.14), Vector3.ONE * 0.085), Color("142028")])
		var visual := MeshInstance3D.new()
		visual.name = "Visual"
		visual.mesh = Shapes.combine(parts)
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.25
		visual.material_override = material
		end.add_child(visual)
		ends.append(end)
	var skin_material := ShaderMaterial.new()
	skin_material.shader = load("res://shaders/leech_skin.gdshader")
	skin_mesh.material_override = skin_material
	recolor()
	skin_mesh.mesh = skin.mesh
	add_child(skin_mesh)
	# A soft pool of light keeps the tiny protagonist readable in dense shade.
	glow.light_color = Color("ffd0c0")
	glow.light_energy = 0.55
	glow.omni_attenuation = 1.4
	glow.light_specular = 0.0
	add_child(glow)
	pose()

func sucker() -> float: return RADIUS * growth
func reach() -> float: return MAX_SPAN * growth * game.progress.grip_multiplier()
func center() -> Vector3: return (ends[0].global_position + ends[1].global_position) * 0.5
func body_radius() -> float: return skin.radius
func lunging() -> bool: return airborne > 0.0

func distance_to(p: Vector3) -> float:
	return Geometry3D.get_closest_point_to_segment(p, ends[0].global_position, ends[1].global_position).distance_to(p)

func attached_host() -> Node3D:
	for side in range(2):
		if latched[side] and is_instance_valid(owners[side]) and owners[side].has_meta("animal"): return owners[side]
	return null

# --- Input -------------------------------------------------------------------
func busy() -> bool: return stun > 0 or game.captor != null

func begin_finger(id: int, p: Vector2) -> void:
	if game.captor != null: return
	var side: int = 0 if p.x < game.ui.size.x * 0.5 else 1
	for finger in fingers.values():
		if finger.side == side: return
	fingers[id] = {"side": side, "origin": p, "start": ends[side].global_position, "at": p, "held": false, "trail": [[Time.get_ticks_msec(), p]]}

func drag_finger(id: int, p: Vector2) -> void:
	if not fingers.has(id): return
	var finger: Dictionary = fingers[id]
	finger.at = p
	finger.trail.append([Time.get_ticks_msec(), p])
	while finger.trail.size() > 12: finger.trail.pop_front()
	var side: int = finger.side
	var delta: Vector2 = p - finger.origin
	if not finger.held:
		# A resting thumb or tap never tears the leech off its meal.
		if delta.length() < 16.0 or busy() or lunging(): return
		finger.held = true
		finger.start = ends[side].global_position
		no_bite = 0.3
		unlatch(side)
	aim(finger)

func ground_direction(delta: Vector2) -> Vector3:
	return Vector3(delta.x, 0, delta.y)

func aim(finger: Dictionary) -> void:
	var side: int = finger.side
	var delta: Vector2 = finger.at - finger.origin
	var gain: float = DRAG_GAIN * growth
	targets[side] = finger.start + ground_direction(delta) * gain
	targets[side].y += clampf(-delta.y - 40.0, 0.0, 120.0) * 0.0012 * growth
	targets[side].y = maxf(sucker(), targets[side].y)
	# Past full stretch a held thumb keeps slithering: the tail pops free and follows.
	pull[side] = ground_direction(delta).normalized() if delta.length() > PULL_START else Vector3.ZERO

func end_finger(id: int) -> void:
	if not fingers.has(id): return
	var finger: Dictionary = fingers[id]
	fingers.erase(id)
	var side: int = finger.side
	pull[side] = Vector3.ZERO
	var now := Time.get_ticks_msec()
	var recent: Vector2 = finger.at
	var age := 1.0
	# Touches are stamped when a frame reads them, so a slow frame must not swallow a flick.
	var window := 90.0 + 2500.0 * get_process_delta_time()
	for sample in finger.trail:
		if now - int(sample[0]) <= window:
			recent = sample[1]
			age = maxf(0.012, (now - int(sample[0])) / 1000.0)
			break
	var swipe: Vector2 = finger.at - recent
	if swipe.length() > FLICK_DISTANCE and swipe.length() / age > FLICK_SPEED: lunge(ground_direction(swipe))
	elif finger.held and not lunging(): release_end(side)

func drop_fingers() -> void:
	fingers.clear()
	pull = [Vector3.ZERO, Vector3.ZERO]
	recoil = [false, false]

## The whole body springs forward; the leading sucker flies ahead so the leech visibly stretches.
func lunge(direction: Vector3) -> bool:
	direction.y = 0
	if cooldown > 0 or busy() or direction.length_squared() < 0.0001: return false
	direction = direction.normalized()
	facing = direction
	var lead := 1 if (ends[1].global_position - ends[0].global_position).dot(direction) >= 0 else 0
	var power: float = (1.7 + growth * 2.4) * game.progress.grip_multiplier()
	launch(direction * power, Vector3.UP * (1.25 + growth * 0.5), lead)
	airborne = 0.42
	cooldown = LUNGE_COOLDOWN + 0.25
	no_bite = 0.05
	game.audio.play("lunge", -13.0, 1.2 - growth * 0.25)
	return true

func launch(flat: Vector3, up: Vector3, lead: int = 1) -> void:
	drop_fingers()
	for side in range(2):
		unlatch(side)
		fall[side] = flat * (1.12 if side == lead else 0.92) + up
		ends[side].global_position.y += 0.02 * growth
	airborne = maxf(airborne, 0.12)

# --- Contact -----------------------------------------------------------------
func cast(from: Vector3, to: Vector3) -> Dictionary:
	if from.distance_squared_to(to) < 0.0000001: return {}
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	if hit.is_empty(): return {}
	var body: CollisionObject3D = hit.collider
	var shape: Object = body.shape_owner_get_owner(body.shape_find_owner(int(hit.shape)))
	return {"point": hit.position + hit.normal * (sucker() + 0.002), "body": body, "normal": hit.normal,
		"feedable": bool(shape.get_meta("feedable", false)), "zone": str(shape.get_meta("zone", "surface"))}

func surface_at(p: Vector3) -> Dictionary:
	var limit := sucker() + maxf(0.006, 0.02 * growth)
	var best := {}
	var nearest := INF
	for direction in [Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var hit := cast(p, p + direction * limit)
		if hit.is_empty(): continue
		var distance := p.distance_to(hit.point) - (1.0 if hit.body.has_meta("animal") else 0.0)
		if distance < nearest:
			nearest = distance
			best = hit
	return best

func latch(side: int, hit: Dictionary) -> void:
	if hit.is_empty():
		unlatch(side)
		return
	ends[side].global_position = hit.point
	latched[side] = true
	recoil[side] = false
	fall[side] = Vector3.ZERO
	owners[side] = hit.body
	owner_local[side] = hit.body.to_local(hit.point)
	feedable[side] = hit.feedable
	normals[side] = (hit.normal as Vector3).normalized()
	if hit.body.has_meta("animal"):
		game.fauna.touched(hit.body.get_meta("animal"), hit)
		game.audio.play("latch", -12.0)
		game.buzz(18)

func unlatch(side: int) -> void:
	latched[side] = false
	owners[side] = null
	feedable[side] = false
	fall[side] = Vector3.ZERO

func release_end(side: int) -> void:
	latch(side, surface_at(ends[side].global_position))

func let_go_of(host: Node3D) -> void:
	for side in range(2):
		if owners[side] == host: unlatch(side)

# --- Simulation --------------------------------------------------------------
func update(dt: float) -> void:
	stun = maxf(0, stun - dt)
	cooldown = maxf(0, cooldown - dt)
	no_bite = maxf(0, no_bite - dt)
	airborne = maxf(0, airborne - dt)
	if game.captor != null:
		moving = false
		pose()
		return
	for side in range(2):
		if latched[side] and is_instance_valid(owners[side]): ends[side].global_position = owners[side].to_global(owner_local[side])
	var from: Array[Vector3] = [ends[0].global_position, ends[1].global_position]
	var to: Array[Vector3] = [from[0], from[1]]
	var speed: float = (0.55 + growth * 1.15) * game.progress.grip_multiplier()
	var held := [false, false]
	for id in fingers:
		var finger: Dictionary = fingers[id]
		var side: int = finger.side
		if not finger.held or busy(): continue
		held[side] = true
		if pull[side] != Vector3.ZERO:
			facing = pull[side]
			finger.start += pull[side] * speed * dt
			var other := 1 - side
			if latched[other] and not held_side(other) and from[0].distance_to(from[1]) > reach() * 0.62:
				unlatch(other)
				recoil[other] = true
		aim(finger)
		# Never let the aim point run far ahead of a blocked sucker.
		var ahead := targets[side] - from[side]
		if ahead.length() > reach() * 0.7:
			var excess := ahead - ahead.limit_length(reach() * 0.7)
			excess.y = 0
			finger.start -= excess
			targets[side] -= excess
		to[side] = from[side].lerp(targets[side], 1.0 - exp(-20.0 * dt))
	recoil_time = maxf(0, recoil_time - dt)
	# Once one sucker bites, the free one lets go of the ground and climbs aboard.
	for side in range(2):
		var other := 1 - side
		var gap_now := from[0].distance_to(from[1])
		var torn := latched[0] and latched[1] and gap_now > reach() * 1.02
		# Two hosts walking apart: keep the better bite rather than overstretching.
		if torn and on_animal(other) and feedable[other] and not feedable[side]: continue
		if on_animal(side) and not held[other] and (torn or (not on_animal(other) and not recoil[other] and recoil_time <= 0 and gap_now > reach() * 0.4)):
			unlatch(other)
			recoil[other] = true
			recoil_time = 0.7
	for side in range(2):
		if held[side] or latched[side]: continue
		if recoil[side]:
			var lead := from[1 - side]
			to[side] = from[side].lerp(lead + ((from[side] - lead).normalized() if on_animal(1 - side) else -facing) * reach() * 0.18, 1.0 - exp(-13.0 * dt))
			if from[side].distance_to(lead) < reach() * 0.34 or (latched[1 - side] and recoil_time <= 0): recoil[side] = false
		else:
			fall[side].y -= 9.8 * dt
			to[side] += fall[side] * dt
	var gap := to[1] - to[0]
	if gap.length() > reach():
		var excess := gap.normalized() * (gap.length() - reach())
		if latched[0]: to[1] -= excess
		elif latched[1]: to[0] += excess
		else:
			to[0] += excess * 0.5
			to[1] -= excess * 0.5
	moving = false
	for side in range(2):
		if latched[side]: continue
		var hit := cast(from[side], to[side])
		var p := to[side]
		if not hit.is_empty():
			p = hit.point
			# Slithering into bark or stone climbs it.
			if held[side] and pull[side] != Vector3.ZERO and absf(hit.normal.y) < 0.75 and p.y < 2.6: p.y += speed * dt * 0.8
		p.y = maxf(p.y, sucker())
		p.x = clampf(p.x, -39, 39)
		p.z = clampf(p.z, -39, 39)
		ends[side].global_position = p
		if p.distance_to(from[side]) > 0.0002: moving = true
		if stun > 0 or airborne > 0.36: continue
		var biting: bool = not hit.is_empty() and hit.body.has_meta("animal") and no_bite <= 0
		if held[side]:
			if biting and hit.feedable and game.fauna.can_feed(hit.body.get_meta("animal")):
				latch(side, hit)
				drop_fingers()
		elif not recoil[side] or biting:
			if hit.is_empty(): hit = surface_at(p)
			if not hit.is_empty(): latch(side, hit)
	if latched[0] or latched[1]: airborne = 0.0
	RenderingServer.global_shader_parameter_set("leech_pos", center())
	RenderingServer.global_shader_parameter_set("leech_size", growth)
	pose()

func on_animal(side: int) -> bool:
	return latched[side] and is_instance_valid(owners[side]) and owners[side].has_meta("animal")

func held_side(side: int) -> bool:
	for finger in fingers.values():
		if finger.side == side and finger.held: return true
	return false

func pose(body_scale: float = 1.0) -> void:
	skin.growth = growth
	for side in range(2):
		var visual := ends[side].get_node("Visual") as Node3D
		var up := normals[side] if latched[side] else Vector3.UP
		visual.basis = Basis(Quaternion(Vector3.UP, up if up.y > -0.99 else Vector3(0.1, -1, 0).normalized())) * Basis(Vector3.UP, atan2(-facing.x, -facing.z)) * Basis.from_scale(Vector3.ONE * 0.26 * growth * maxf(body_scale, 0.01))
	glow.global_position = center() + Vector3.UP * (0.25 + growth * 0.35)
	glow.omni_range = 0.7 + growth * 1.1
	skin.build(ends[0].global_position, ends[1].global_position, maxf(body_scale, 0.01), body_scale)

func recolor() -> void:
	(skin_mesh.material_override as ShaderMaterial).set_shader_parameter("body", game.progress.BREEDS[game.progress.breed].color)

func grow() -> void:
	var before := sucker()
	growth = game.progress.scale_value() * game.mega_size
	for side in range(2):
		if not latched[side]: continue
		ends[side].global_position += normals[side] * (sucker() - before)
		if is_instance_valid(owners[side]): owner_local[side] = owners[side].to_local(ends[side].global_position)
