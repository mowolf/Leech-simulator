extends Node3D
## Direct two-finger 3D manipulation with sticky contacts and elastic skin.
const COUNT := 11
const SPACING := 0.055
const RADIUS := 0.037
const MAX_SPAN := 1.1
const LEECH_SCALE := 0.22
const HOST_NAMES := ["BUFFALO", "TOURIST", "JUNGLE GUIDE"]
var bodies: Array[RigidBody3D] = []
var hosts: Array[AnimatableBody3D] = []
var host_local: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var active_end := -1
var drag_targets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var drag_starts: Dictionary = {}
var finger_positions: Dictionary = {}
var fall_velocity: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var contact_normals: Array[Vector3] = [Vector3.UP, Vector3.UP]
var skin = preload("res://scripts/elastic_skin.gd").new()
var skin_mesh: MeshInstance3D
var current_radius := RADIUS
var moving := false
var dying := false
var kill_time := 0.0
var killer: Node3D
var kill_center := Vector3.ZERO
var kill_start_a := Vector3.ZERO
var kill_start_b := Vector3.ZERO
var kill_blood_emitted := false
var blood_clock := 0.0
var blood_marks: Array[Node3D] = []
var gore_enabled := true
var sound_enabled := true
var slurp: AudioStreamPlayer
var latch_sound: AudioStreamPlayer
var endpoints := [0, COUNT - 1]
var latched: Array[bool] = [true, true]
var host_attachment: Array[int] = [-1, -1]
var meals: Array[float] = [0.0, 0.0, 0.0]
var fingers: Dictionary = {}
var origins: Dictionary = {}
var host_positions: Array[Vector3] = [Vector3(-2.8, 0, -2.8), Vector3(0.5, 0, -4.8), Vector3(4.2, 0, -2.0)]
var camera: Camera3D
var hud: Control
var info: Label
var score: Label
var meters: Array[Label3D] = []
var pads: Array[Label] = []
var menu: PanelContainer
var menu_title: Label
var menu_text: Label
var play_button: Button
var paused := true
var won := false
var lost := false
var atmosphere: Node3D
var elapsed := 0.0
var smoke := false

func _ready() -> void:
	smoke = "--smoke" in OS.get_cmdline_user_args()
	build_world()
	build_leech()
	build_hud()
	build_audio()
	atmosphere = preload("res://scripts/atmosphere.gd").new()
	add_child(atmosphere)
	atmosphere.setup(self)
	if smoke:
		set_paused(false)
		get_tree().create_timer(3.0).timeout.connect(run_smoke_checks)
		get_tree().create_timer(12.0).timeout.connect(func():
			push_error("Smoke test timed out")
			get_tree().quit(1))

func material(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func mesh(parent: Node3D, shape: Mesh, position: Vector3, color: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = shape
	n.material_override = material(color)
	parent.add_child(n)
	n.position = position
	return n

func ball(parent: Node3D, position: Vector3, scale_value: Vector3, color: Color) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var n := mesh(parent, sphere, position, color)
	n.scale = scale_value
	return n

func box(parent: Node3D, position: Vector3, size_value: Vector3, color: Color) -> MeshInstance3D:
	var cube := BoxMesh.new()
	cube.size = size_value
	return mesh(parent, cube, position, color)

func collider(parent: Node3D, size_value: Vector3, offset: Vector3 = Vector3.ZERO) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size_value
	collision.shape = shape
	parent.add_child(collision)
	collision.position = offset

func build_world() -> void:
	var env := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("183b3a")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("afc8b5")
	settings.ambient_light_energy = 0.4
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = settings
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -28, 0)
	sun.light_color = Color("ffdfab")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	add_child(sun)
	var floor_body := StaticBody3D.new()
	add_child(floor_body)
	box(floor_body, Vector3(0, -0.18, 0), Vector3(32, 0.35, 32), Color("3d5940"))
	collider(floor_body, Vector3(32, 0.35, 32), Vector3(0, -0.18, 0))
	# Raised stones and scattered leaves provide perspective and scale.
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(90):
		var p := Vector3(rng.randf_range(-13, 13), 0.02, rng.randf_range(-13, 8))
		var leaf := ball(self, p, Vector3(0.35, 0.025, 0.16), Color("708348") if i % 2 else Color("947044"))
		leaf.rotation.y = rng.randf_range(0, TAU)
	for i in range(34):
		var p := Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-14, 6))
		if absf(p.x) < 7.0 and p.z > -7: continue
		var height := rng.randf_range(4.5, 7.5)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.12
		trunk.bottom_radius = 0.28
		trunk.height = height
		mesh(self, trunk, p + Vector3(0, height / 2, 0), Color("4e5441"))
		for j in range(5):
			var frond := ball(self, p + Vector3(0, height, 0), Vector3(3.6, 0.24, 0.9), Color("245b40"))
			frond.rotation = Vector3(0.2, j * TAU / 5.0, 0.22)
	for i in range(3): build_host(i)
	camera = Camera3D.new()
	camera.fov = 68
	camera.near = 0.012
	camera.far = 65
	add_child(camera)
	camera.position = Vector3(0, 0.42, 2.95)
	camera.look_at(Vector3(0, 0.16, 1.45))
	camera.current = true

func build_host(index: int) -> void:
	var host := AnimatableBody3D.new()
	host.sync_to_physics = false
	host.name = "Host%d" % index
	host.set_meta("host", index)
	add_child(host)
	host.position = host_positions[index]
	hosts.append(host)
	var skin := Color("a97e56") if index == 0 else Color("e9b994")
	if index == 0:
		box(host, Vector3(0, 1.0, 0), Vector3(1.4, 0.8, 0.8), skin)
		ball(host, Vector3(0, 1.15, 0.55), Vector3(0.85, 0.7, 0.7), skin)
		for x in [-0.5, 0.5]:
			for z in [-0.25, 0.25]:
				var leg := box(host, Vector3(x, 0.35, z), Vector3(0.22, 0.7, 0.22), Color("6b5344"))
				leg.set_meta("leg_phase", x * z * 12.0)
		for x in [-0.5, 0.5]:
			var horn := box(host, Vector3(x, 1.65, 0.55), Vector3(0.12, 0.55, 0.12), Color("eee0b5"))
			horn.rotation.z = -x
	else:
		for x in [-0.2, 0.2]:
			var leg := box(host, Vector3(x, 0.35, 0), Vector3(0.23, 0.7, 0.3), skin)
			leg.set_meta("leg_phase", x * 8.0)
			box(host, Vector3(x, 0.12, 0.08), Vector3(0.28, 0.24, 0.48), Color("41473c"))
		box(host, Vector3(0, 0.9, 0), Vector3(0.75, 0.4, 0.45), Color("345d53"))
		box(host, Vector3(0, 1.45, 0), Vector3(0.8, 0.8, 0.48), Color("eb974e") if index == 1 else Color("729661"))
		ball(host, Vector3(0, 2.12, 0), Vector3(0.6, 0.68, 0.6), skin)
		if index == 2:
			box(host, Vector3(0, 2.48, 0), Vector3(1.0, 0.1, 0.8), Color("bea76c"))
			box(host, Vector3(0, 2.57, 0), Vector3(0.52, 0.25, 0.5), Color("bea76c"))
		else:
			box(host, Vector3(0, 1.45, -0.36), Vector3(0.65, 0.8, 0.35), Color("ca6653"))
	var eye_y := 1.25 if index == 0 else 2.17
	for x in [-0.15, 0.15]:
		ball(host, Vector3(x, eye_y, 0.36 if index == 0 else 0.28), Vector3(0.12, 0.14, 0.08), Color.WHITE)
	# A generous invisible collision silhouette makes tiny legs easy to latch onto.
	collider(host, Vector3(1.5, 1.6, 1.0) if index == 0 else Vector3(0.85, 2.5, 0.6), Vector3(0, 0.8 if index == 0 else 1.25, 0))
	var meter := Label3D.new()
	meter.text = HOST_NAMES[index] + "\n0 / 100"
	meter.position = Vector3(0, 0.35, 0)
	meter.font_size = 40
	meter.pixel_size = 0.0025
	meter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	meter.no_depth_test = false
	meter.visible = false
	host.add_child(meter)
	meters.append(meter)

func build_leech() -> void:
	for i in range(COUNT):
		var body := RigidBody3D.new()
		body.name = "Segment%d" % i
		body.mass = 0.12
		body.collision_layer = 2
		body.collision_mask = 1
		body.linear_damp = 3.0
		body.angular_damp = 5.0
		body.continuous_cd = true
		add_child(body)
		body.position = Vector3((i - 5) * SPACING, RADIUS + 0.003, 2.0)
		body.freeze = true
		body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		var sphere := SphereShape3D.new()
		sphere.radius = RADIUS
		var collision := CollisionShape3D.new()
		collision.shape = sphere
		body.add_child(collision)
		var is_end := i == 0 or i == COUNT - 1
		var body_visual := Node3D.new()
		body.add_child(body_visual)
		body_visual.name = "Visual"
		body_visual.scale = Vector3.ONE * LEECH_SCALE
		body_visual.visible = is_end
		ball(body_visual, Vector3.ZERO, Vector3(0.34,0.22,0.34) if is_end else Vector3.ONE*0.35, Color("ed78ac") if is_end else Color("b94d82"))
		if is_end:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.15
			ring.outer_radius = 0.23
			mesh(body_visual, ring, Vector3(0,-0.10,0), Color("f7d478"))
		if i == COUNT - 1:
			for x in [-0.08, 0.08]:
				ball(body_visual, Vector3(x, 0.14, -0.1), Vector3(0.10, 0.10, 0.10), Color.WHITE)
				ball(body_visual, Vector3(x, 0.15, -0.145), Vector3.ONE * 0.045, Color("172c32"))
		bodies.append(body)

	skin_mesh = MeshInstance3D.new()
	skin_mesh.name = "ElasticLeechSkin"
	var skin_material := ShaderMaterial.new()
	skin_material.shader = load("res://shaders/leech_skin.gdshader")
	skin_mesh.material_override = skin_material
	add_child(skin_mesh)
	pose_body()

func label_ui(text_value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hud)
	var title := label_ui("LEECH, PLEASE.", 20)
	title.position = Vector2(32, 20)
	hud.add_child(title)
	score = label_ui("BREAKFAST  0 / 300", 18)
	score.position = Vector2(32, 53)
	hud.add_child(score)
	info = label_ui("Drag an end. Stretch. Touch. Stick.", 20)
	info.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	info.position = Vector2(390, 24)
	info.add_theme_font_size_override("font_size", 18)
	info.custom_minimum_size.x = 680
	info.clip_text = true
	hud.add_child(info)
	for side in range(2):
		var pad := label_ui(("TAIL" if side == 0 else "HEAD") + "  •  DRAG TO PLACE\nDRAG HIGHER TO LIFT • RELEASE TO STICK", 17)
		pad.position = Vector2(16 if side == 0 else 656, 370)
		pad.size = Vector2(608, 334)
		pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pad.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.04, 0.11, 0.12, 0.09)
		bg.border_color = Color(0.9,0.7,0.8,0.22)
		bg.set_border_width_all(1)
		bg.set_corner_radius_all(26)
		pad.add_theme_stylebox_override("normal", bg)
		hud.add_child(pad)
		pads.append(pad)
	menu = PanelContainer.new()
	menu.position = Vector2(290, 170)
	menu.size = Vector2(700, 350)
	hud.add_child(menu)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 22)
	menu.add_child(stack)
	menu_title = label_ui("TINY LEECH. ENORMOUS DESTINY.", 30)
	menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(menu_title)
	menu_text = label_ui("Two fingers. Two suckers. One dramatic breakfast.\n\nLeft finger aims the tail; right finger aims the head.\nHold and aim: one sucker stays planted as the other steps.\nUse both fingers to alternate automatically. Release to feed.", 22)
	menu_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(menu_text)
	play_button = Button.new()
	play_button.text = "ENTER THE JUNGLE"
	play_button.custom_minimum_size.y = 55
	play_button.pressed.connect(func():
		if won or lost: get_tree().reload_current_scene()
		else: set_paused(false))
	stack.add_child(play_button)

func build_audio() -> void:
	slurp = AudioStreamPlayer.new()
	slurp.stream = load("res://assets/suction.wav")
	slurp.volume_db = -12
	add_child(slurp)
	latch_sound = AudioStreamPlayer.new()
	latch_sound.stream = load("res://assets/latch.wav")
	latch_sound.volume_db = -17
	add_child(latch_sound)

func play_latch() -> void:
	if sound_enabled and not smoke:
		latch_sound.pitch_scale = randf_range(0.9, 1.15)
		latch_sound.play()

func emit_blood(point: Vector3, host: Node3D) -> void:
	if not gore_enabled: return
	var spray := CPUParticles3D.new()
	spray.amount = 14
	spray.lifetime = 0.5
	spray.one_shot = true
	spray.explosiveness = 0.9
	spray.direction = Vector3(0, 1, 0)
	spray.spread = 65
	spray.initial_velocity_min = 0.15
	spray.initial_velocity_max = 0.55
	spray.gravity = Vector3(0, -2.0, 0)
	spray.scale_amount_min = 0.005
	spray.scale_amount_max = 0.015
	var drop := SphereMesh.new()
	drop.radius = 1.0
	drop.height = 2.0
	drop.material = material(Color("870c26"), 0.25)
	spray.mesh = drop
	add_child(spray)
	spray.global_position = point
	spray.emitting = true
	get_tree().create_timer(0.8).timeout.connect(spray.queue_free)
	# A wet wound follows its moving host; small clots add a stylized torn edge.
	var wound := Node3D.new()
	host.add_child(wound)
	wound.global_position = point
	for i in range(3):
		ball(wound, Vector3(randf_range(-0.025, 0.025), 0, randf_range(-0.025, 0.025)),
			Vector3(0.035, 0.016, 0.035), Color("650c20"))
	blood_marks.append(wound)
	var pool := ball(self, Vector3(point.x, 0.003, point.z), Vector3(0.12, 0.006, 0.09), Color("760c23"))
	blood_marks.append(pool)
	while blood_marks.size() > 48:
		var old: Node3D = blood_marks.pop_front()
		if is_instance_valid(old): old.queue_free()

func set_paused(value: bool) -> void:
	if value:
		active_end = -1
		fingers.clear()
		origins.clear()
		drag_starts.clear()
		finger_positions.clear()
		for side in range(2): release_end(side)
	paused = value
	menu.visible = value
	if value and not won and not lost: play_button.text = "RESUME THE DRAMA"
	for body in bodies: body.freeze = true
	if is_instance_valid(slurp): slurp.stop()
	if is_instance_valid(latch_sound): latch_sound.stop()
	for child in get_children():
		if child is CPUParticles3D: child.speed_scale = 0.0 if value else 1.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(menu): set_paused(true)

func begin_finger(id: int, p: Vector2) -> void:
	if paused or dying or p.y < 150: return
	var side := 0 if p.x < 640 else 1
	if fingers.values().has(side): return
	fingers[id] = side
	origins[id] = p
	finger_positions[id] = p
	drag_starts[id] = bodies[endpoints[side]].global_position
	drag_targets[side] = bodies[endpoints[side]].global_position
	latched[side] = false
	host_attachment[side] = -1
	fall_velocity[side] = Vector3.ZERO
	pads[side].modulate = Color("ffd482")

func drag_finger(id: int, p: Vector2) -> void:
	if not fingers.has(id) or dying: return
	var side: int = fingers[id]
	# A position target, never a velocity joystick: a stationary finger holds the end still.
	var delta: Vector2 = p - origins[id]
	var right := camera.global_basis.x
	right.y = 0
	right = right.normalized()
	var forward := -camera.global_basis.z
	forward.y = 0
	forward = forward.normalized()
	var target: Vector3 = drag_starts[id] + right*delta.x*0.0025 + forward*(-delta.y)*0.0025
	# The upper reach of the area lifts into the air; downward dragging lowers the end.
	target.y += maxf(0.0, -delta.y-70.0)*0.003 + minf(0.0,-delta.y)*0.002
	target.y = maxf(RADIUS-0.002, target.y)
	drag_targets[side] = target
	finger_positions[id] = p

func end_finger(id: int) -> void:
	if not fingers.has(id): return
	var side: int = fingers[id]
	fingers.erase(id)
	origins.erase(id)
	drag_starts.erase(id)
	finger_positions.erase(id)
	release_end(side)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed: begin_finger(event.index, event.position)
		else: end_finger(event.index)
	elif event is InputEventScreenDrag: drag_finger(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: begin_finger(-1, event.position)
		else: end_finger(-1)
	elif event is InputEventMouseMotion and fingers.has(-1): drag_finger(-1, event.position)

func surface_at(start: Vector3, max_distance: float = 0.014) -> Dictionary:
	var result: Dictionary = {}
	var best := max_distance
	for direction in [Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var query := PhysicsRayQueryParameters3D.create(start, start + direction * (max_distance + RADIUS), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty(): continue
		var point: Vector3 = hit.position + hit.normal * (RADIUS + 0.003)
		var distance := point.distance_to(start)
		var is_host := int(hit.collider.get_meta("host", -1)) >= 0
		if distance < best or (is_host and distance < max_distance):
			best = distance
			result = {"point": point, "host": int(hit.collider.get_meta("host", -1)), "collider": hit.collider, "normal": hit.normal}
	return result

func latch(side: int, hit: Dictionary) -> void:
	if hit.is_empty():
		latched[side] = false
		host_attachment[side] = -1
		return
	var body := bodies[endpoints[side]]
	body.global_position = hit.point
	body.linear_velocity = Vector3.ZERO
	body.freeze = true
	latched[side] = true
	host_attachment[side] = hit.host
	if hit.has("normal"):
		contact_normals[side] = hit.normal
		body.get_node("Visual").quaternion = Quaternion(Vector3.UP,contact_normals[side].normalized())
	if hit.host >= 0:
		host_local[side] = hosts[hit.host].to_local(hit.point)
		if not smoke: Input.vibrate_handheld(20)
	play_latch()
	pads[side].modulate = Color("f7d478")

func release_end(side: int) -> void:
	if bodies.is_empty(): return
	# Only contact sticks. A released end in midair falls until it actually touches something.
	latch(side, surface_at(bodies[endpoints[side]].global_position))
	fall_velocity[side] = Vector3.ZERO
	if not latched[side]: pads[side].modulate = Color.WHITE

func update_hosts(dt: float) -> void:
	for i in range(hosts.size()):
		# Slow wandering makes the giant hosts catchable; stops all movement on pause.
		var phase := elapsed * (0.32 + i * 0.035) + i * 1.7
		var offset := Vector3(sin(phase) * 0.42, 0, sin(phase * 0.7) * 0.3)
		var old := hosts[i].position
		hosts[i].position = host_positions[i] + offset
		var velocity := (hosts[i].position - old) / maxf(dt, 0.001)
		for child in hosts[i].get_children():
			if child.has_meta("leg_phase"):
				child.rotation.x = sin(elapsed * 5.0 + float(child.get_meta("leg_phase"))) * minf(velocity.length(), 0.25) * 1.5
	for side in range(2):
		if latched[side] and host_attachment[side] >= 0:
			bodies[endpoints[side]].global_position = hosts[host_attachment[side]].to_global(host_local[side])

func swept_contact(start: Vector3, target: Vector3) -> Dictionary:
	if start.distance_to(target) < 0.00001: return {}
	var query := PhysicsRayQueryParameters3D.create(start, target, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return {}
	return {"point": hit.position + hit.normal*(RADIUS+0.003),
		"host": int(hit.collider.get_meta("host",-1)), "collider": hit.collider, "normal": hit.normal}

func update_crawl(dt: float) -> void:
	moving = false
	active_end = -1
	var starts: Array[Vector3] = [bodies[0].global_position, bodies[-1].global_position]
	var proposed: Array[Vector3] = starts.duplicate()
	for side in range(2):
		if fingers.values().has(side):
			proposed[side] = starts[side].lerp(drag_targets[side],1.0-exp(-24.0*dt))
		elif not latched[side]:
			fall_velocity[side].y -= 9.8*dt
			proposed[side] += fall_velocity[side]*dt
	# Symmetric reach constraints prevent finger order from moving a planted sucker.
	var separation := proposed[1]-proposed[0]
	if separation.length() > MAX_SPAN:
		var excess := separation.normalized()*(separation.length()-MAX_SPAN)
		if latched[0]: proposed[1] -= excess
		elif latched[1]: proposed[0] += excess
		else:
			proposed[0] += excess*0.5
			proposed[1] -= excess*0.5
	for side in range(2):
		if latched[side]: continue
		var contact := swept_contact(starts[side],proposed[side])
		var p: Vector3 = contact.point if not contact.is_empty() else proposed[side]
		p.y = maxf(p.y,RADIUS-0.002)
		bodies[endpoints[side]].global_position = p
		if p.distance_to(starts[side]) > 0.00015:
			moving = true
			active_end = side
		if not fingers.values().has(side):
			if contact.is_empty(): contact = surface_at(p)
			if not contact.is_empty(): latch(side,contact)
	pose_body()

func pose_body(skin_scale: float = 1.0) -> void:
	var fullness := 1.0 + (meals[0]+meals[1]+meals[2])/1100.0
	skin_mesh.mesh = skin.build(bodies[0].global_position,bodies[-1].global_position,fullness*skin_scale,skin_scale)
	current_radius = skin.radius
	for i in range(1,COUNT-1):
		var index := int(round(float(i)*(skin.RINGS-1)/(COUNT-1)))
		bodies[i].global_position = skin.centerline[index]

func _physics_process(dt: float) -> void:
	if paused: return
	if dying:
		update_kill(dt)
		return
	elapsed += dt
	update_hosts(dt)
	update_crawl(dt)
	var midpoint := (bodies[0].global_position + bodies[-1].global_position) / 2.0
	var target_camera := midpoint + Vector3(0, 0.38, 0.85)
	var camera_ray := PhysicsRayQueryParameters3D.create(midpoint + Vector3.UP * 0.08, target_camera, 1)
	var camera_hit := get_world_3d().direct_space_state.intersect_ray(camera_ray)
	if not camera_hit.is_empty(): target_camera = camera_hit.position + camera_hit.normal * 0.06
	camera.position = camera.position.lerp(target_camera, 1.0 - exp(-6.0 * dt))
	camera.look_at(midpoint + Vector3(0, 0.13, -0.45))
	var feeding := false
	blood_clock += dt
	for i in range(3):
		if host_attachment.has(i) and meals[i] < 100:
			feeding = true
			meals[i] = minf(100.0, meals[i] + dt * 25.0)
			info.text = ["THE BUFFALO HAS FILED A COMPLAINT.", "ALL-INCLUSIVE NOW INCLUDES YOU.", "THIS WAS NOT IN THE GUIDEBOOK."][i]
			if blood_clock > 0.28:
				for side in range(2):
					if host_attachment[side] == i: emit_blood(bodies[endpoints[side]].global_position, hosts[i])
		meters[i].text = "%s\n%d / 100" % [HOST_NAMES[i], meals[i]]
		var distance_to_host := Vector2(midpoint.x-hosts[i].position.x,midpoint.z-hosts[i].position.z).length()
		meters[i].visible = distance_to_host<1.6
	if blood_clock > 0.28: blood_clock = 0
	if feeding and sound_enabled and not smoke:
		if not slurp.playing: slurp.play()
	else: slurp.stop()
	score.text = "BREAKFAST  %d / 300" % (meals[0] + meals[1] + meals[2])
	if meals.min() >= 100:
		won = true
		set_paused(true)
		menu_title.text = "A BLOODY GOOD BREAKFAST."
		menu_text.text = "All three hosts. One very satisfied ground leech."
		play_button.text = "PLAY AGAIN"

func lose_to_bird(bird: Node3D = null) -> void:
	if dying or lost or won: return
	dying = true
	kill_time = 0
	killer = bird if is_instance_valid(bird) else atmosphere.birds[0]
	kill_start_a = bodies[0].global_position
	kill_start_b = bodies[-1].global_position
	kill_center = (kill_start_a+kill_start_b)*0.5
	fingers.clear()
	origins.clear()
	drag_starts.clear()
	finger_positions.clear()
	host_attachment = [-1,-1]
	slurp.stop()
	menu.hide()
	for pad in pads: pad.hide()
	info.text = "THE FOREST HAS OTHER PLANS."

func update_kill(dt: float) -> void:
	kill_time += dt
	# 0–1.6s: two pecks. 1.6–3.8s: lift/stretch. 3.8–5s: swallow. 5–6s: hold.
	var bird_position := kill_center + Vector3(0,0.18,0.04)
	if kill_time < 1.6:
		bird_position.y += absf(sin(kill_time*TAU/0.8))*0.22
	elif kill_time < 3.8:
		bird_position += Vector3(0,(kill_time-1.6)*0.28,-(kill_time-1.6)*0.08)
	else:
		bird_position += Vector3(0,0.62+(kill_time-3.8)*0.08,-0.18)
	killer.global_position = bird_position
	killer.rotation = Vector3(0,PI,0)
	killer.get_node("LeftWing").rotation.z = sin(kill_time*19)*0.6
	killer.get_node("RightWing").rotation.z = -sin(kill_time*19)*0.6
	var beak := bird_position + Vector3(0,0.04,0.22)
	var pull := clampf((kill_time-1.2)/2.0,0,1)
	bodies[0].global_position = kill_start_a.lerp(beak,clampf((kill_time-3.0)/1.8,0,1))
	bodies[-1].global_position = kill_start_b.lerp(beak,pull)
	var shrink := 1.0-clampf((kill_time-3.8)/1.2,0,1)
	pose_body(maxf(shrink,0.01))
	if kill_time>3.8:
		skin_mesh.visible = shrink>0.02
		for body in bodies: body.get_node("Visual").scale = Vector3.ONE*LEECH_SCALE*shrink
	if kill_time>0.65 and not kill_blood_emitted:
		kill_blood_emitted = true
		emit_blood(kill_center,killer)
		play_latch()
	var focus := kill_center.lerp(beak,clampf((kill_time-1.6)/2.2,0,1))
	camera.position = camera.position.lerp(focus+Vector3(0.15,0.24,0.85),1.0-exp(-3.0*dt))
	camera.look_at(focus+Vector3.UP*0.08)
	if kill_time >= 6.0:
		dying = false
		lost = true
		set_paused(true)
		menu_title.text = "GAME OVER — A VERY SHORT DOCUMENTARY."
		menu_text.text = "The bird enjoyed its breakfast. You were the breakfast.\n\nStay still when a bird watches.\nDrag your suckers carefully. Release on contact to anchor."
		play_button.text = "TRY AGAIN — BE LESS DELICIOUS"

func run_smoke_checks() -> void:
	assert(bodies.size() == COUNT)
	var planted := bodies[0].global_position
	begin_finger(10,Vector2(1000,620))
	drag_finger(10,Vector2(1120,420))
	for i in range(45): update_crawl(1.0/120.0)
	assert(bodies[0].global_position.is_equal_approx(planted),"Planted sucker must not slide")
	assert(bodies[-1].global_position.y>0.2,"Dragging up must lift into the air")
	var held := bodies[-1].global_position
	for i in range(60): update_crawl(1.0/120.0)
	assert(held.distance_to(bodies[-1].global_position)<0.003,"A stationary finger must hold a position, not keep walking")
	end_finger(10)
	assert(not latched[1],"Releasing midair must not attach remotely")
	for i in range(120): update_crawl(1.0/120.0)
	assert(latched[1],"Released end must fall and stick on contact")
	assert(bodies[0].global_position.is_equal_approx(planted))
	var thin := skin.thickness(1.0)
	var thick := skin.thickness(0.2)
	assert(thick>thin*1.6,"Short body must be thick, stretched body thin")
	begin_finger(11,Vector2(200,620))
	begin_finger(12,Vector2(1000,620))
	drag_finger(11,Vector2(0,620))
	drag_finger(12,Vector2(1280,620))
	for i in range(30): update_crawl(1.0/120.0)
	assert(bodies[0].global_position.distance_to(bodies[-1].global_position)<=MAX_SPAN+0.001)
	end_finger(11)
	end_finger(12)
	var host := hosts[0]
	bodies[0].global_position = host.global_position+Vector3(-1.1,RADIUS,0)
	bodies[-1].global_position = host.global_position+Vector3(-0.79,RADIUS,0)
	release_end(1)
	assert(host_attachment[1]==0,"Releasing against a host must attach to that host")
	var attached_local := host_local[1]
	elapsed += 0.5
	update_hosts(0.1)
	assert(bodies[-1].global_position.is_equal_approx(host.to_global(attached_local)),"Sticky sucker must follow its moving host")
	lose_to_bird()
	assert(dying and not lost and not menu.visible,"Death must begin as a visible scene")
	update_kill(2.0)
	assert(dying and not lost,"Do not show game over immediately")
	update_kill(2.0)
	assert(dying and not menu.visible,"Show the lift and swallow before game over")
	update_kill(2.1)
	assert(lost and paused and menu.visible,"Game over follows the six-second kill")
	print("PASS: direct drag, 3D lift, sticky anchor, air release/gravity, elastic thickness, reach, six-second bird kill")
	get_tree().quit()
