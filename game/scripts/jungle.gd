extends Node3D
## Real 3D rigid bodies and pin joints. Screen-space pads own individual suckers.
const COUNT := 11
const SPACING := 0.23
const RADIUS := 0.17
const SPEED := 2.6
const HOST_NAMES := ["BUFFALO", "TOURIST", "JUNGLE GUIDE"]
var bodies: Array[RigidBody3D] = []
var endpoints := [0, COUNT - 1]
var latched: Array[bool] = [true, true]
var host_attachment: Array[int] = [-1, -1]
var meals: Array[float] = [0.0, 0.0, 0.0]
var fingers: Dictionary = {}
var stick: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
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
var elapsed := 0.0
var smoke := false

func _ready() -> void:
	smoke = "--smoke" in OS.get_cmdline_user_args()
	build_world()
	build_leech()
	build_hud()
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
	camera.fov = 54
	camera.far = 65
	add_child(camera)
	camera.position = Vector3(0, 7.6, 10)
	camera.look_at(Vector3(0, 0, -1.5))
	camera.current = true

func build_host(index: int) -> void:
	var host := StaticBody3D.new()
	host.name = "Host%d" % index
	host.set_meta("host", index)
	add_child(host)
	host.position = host_positions[index]
	var skin := Color("a97e56") if index == 0 else Color("e9b994")
	if index == 0:
		box(host, Vector3(0, 1.0, 0), Vector3(1.4, 0.8, 0.8), skin)
		ball(host, Vector3(0, 1.15, 0.55), Vector3(0.85, 0.7, 0.7), skin)
		for x in [-0.5, 0.5]:
			for z in [-0.25, 0.25]: box(host, Vector3(x, 0.35, z), Vector3(0.22, 0.7, 0.22), Color("6b5344"))
		for x in [-0.5, 0.5]:
			var horn := box(host, Vector3(x, 1.65, 0.55), Vector3(0.12, 0.55, 0.12), Color("eee0b5"))
			horn.rotation.z = -x
	else:
		for x in [-0.2, 0.2]:
			box(host, Vector3(x, 0.35, 0), Vector3(0.23, 0.7, 0.3), skin)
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
	meter.position = Vector3(0, 2.4 if index == 0 else 3.0, 0)
	meter.font_size = 40
	meter.pixel_size = 0.009
	meter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	meter.no_depth_test = true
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
		body.position = Vector3((i - 5) * SPACING, RADIUS + 0.02, 2.0)
		var sphere := SphereShape3D.new()
		sphere.radius = RADIUS
		var collision := CollisionShape3D.new()
		collision.shape = sphere
		body.add_child(collision)
		var is_end := i == 0 or i == COUNT - 1
		ball(body, Vector3.ZERO, Vector3.ONE * (0.43 if is_end else 0.35), Color("ed78ac") if is_end else Color("b94d82"))
		if is_end:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.15
			ring.outer_radius = 0.23
			mesh(body, ring, Vector3.ZERO, Color("f7d478"))
			body.freeze = true
		if i == COUNT - 1:
			for x in [-0.08, 0.08]:
				ball(body, Vector3(x, 0.14, -0.1), Vector3(0.10, 0.10, 0.10), Color.WHITE)
				ball(body, Vector3(x, 0.15, -0.145), Vector3.ONE * 0.045, Color("172c32"))
		bodies.append(body)
		if i > 0:
			var joint := PinJoint3D.new()
			add_child(joint)
			joint.position = (body.position + bodies[i - 1].position) * 0.5
			joint.node_a = joint.get_path_to(bodies[i - 1])
			joint.node_b = joint.get_path_to(body)
			joint.set_param(PinJoint3D.PARAM_BIAS, 0.6)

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
	var title := label_ui("LEECH, PLEASE.  /  THAILAND", 24)
	title.position = Vector2(32, 20)
	hud.add_child(title)
	score = label_ui("BREAKFAST  0 / 300", 22)
	score.position = Vector2(32, 53)
	hud.add_child(score)
	info = label_ui("Hold either pad. Slide to crawl. Release to latch.", 20)
	info.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	info.position = Vector2(390, 24)
	info.add_theme_font_size_override("font_size", 18)
	info.custom_minimum_size.x = 680
	info.clip_text = true
	hud.add_child(info)
	var pause := Button.new()
	pause.text = "Ⅱ  PAUSE"
	pause.position = Vector2(1100, 20)
	pause.size = Vector2(140, 48)
	pause.pressed.connect(func(): set_paused(true))
	hud.add_child(pause)
	for side in range(2):
		var pad := label_ui("◉  " + ("TAIL" if side == 0 else "HEAD") + "\nHOLD + SLIDE", 22)
		pad.position = Vector2(40 if side == 0 else 1000, 570)
		pad.size = Vector2(235, 115)
		pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.04, 0.11, 0.12, 0.78)
		bg.border_color = Color("f1b5d4")
		bg.set_border_width_all(2)
		bg.set_corner_radius_all(28)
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
	menu_text = label_ui("Two fingers. Two suckers. One dramatic breakfast.\n\nHold the left pad for your tail, right pad for your head.\nSlide toward a host. Release near it to latch and feed.\nLeave one end latched while moving the other.", 22)
	menu_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(menu_text)
	play_button = Button.new()
	play_button.text = "ENTER THE JUNGLE"
	play_button.custom_minimum_size.y = 55
	play_button.pressed.connect(func():
		if won: get_tree().reload_current_scene()
		else: set_paused(false))
	stack.add_child(play_button)
	var restart := Button.new()
	restart.text = "START FRESH"
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	stack.add_child(restart)

func set_paused(value: bool) -> void:
	if value:
		for side in range(2): release_end(side)
		fingers.clear()
		origins.clear()
	paused = value
	menu.visible = value
	if value and not won:
		play_button.text = "RESUME THE DRAMA"
	for i in range(COUNT): bodies[i].freeze = value or (i == 0 and latched[0]) or (i == COUNT - 1 and latched[1])

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(menu): set_paused(true)

func begin_finger(id: int, p: Vector2) -> void:
	if paused or p.y < 390: return
	var side := 0 if p.x < 640 else 1
	if fingers.values().has(side): return
	fingers[id] = side
	origins[id] = p
	stick[side] = Vector2.ZERO
	latched[side] = false
	host_attachment[side] = -1
	bodies[endpoints[side]].freeze = false
	pads[side].modulate = Color("ffd482")

func drag_finger(id: int, p: Vector2) -> void:
	if not fingers.has(id): return
	var side: int = fingers[id]
	stick[side] = ((p - origins[id]) / 75.0).limit_length(1.0)

func end_finger(id: int) -> void:
	if not fingers.has(id): return
	var side: int = fingers[id]
	fingers.erase(id)
	origins.erase(id)
	release_end(side)

func _input(event: InputEvent) -> void:
	# Canvas stretch maps InputEvent positions into the 1280×720 design coordinates.
	if event is InputEventScreenTouch:
		if event.pressed: begin_finger(event.index, event.position)
		else: end_finger(event.index)
	elif event is InputEventScreenDrag: drag_finger(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: begin_finger(-1, event.position)
		else: end_finger(-1)
	elif event is InputEventMouseMotion and fingers.has(-1): drag_finger(-1, event.position)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE: set_paused(not paused)
		if event.keycode == KEY_R: get_tree().reload_current_scene()

func release_end(side: int) -> void:
	stick[side] = Vector2.ZERO
	if bodies.is_empty(): return
	var body := bodies[endpoints[side]]
	var other := bodies[endpoints[1 - side]]
	# Query actual Godot collision surfaces, including the hosts' sides.
	var nearest := Vector3.ZERO
	var nearest_host := -1
	var best := 0.7
	var start := body.global_position
	for direction in [Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var query := PhysicsRayQueryParameters3D.create(start, start + direction * 0.8, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty(): continue
		var point: Vector3 = hit.position + hit.normal * (RADIUS + 0.02)
		var distance := point.distance_to(start)
		if (distance < best or (int(hit.collider.get_meta("host", -1)) >= 0 and distance < 0.45)) and point.distance_to(other.global_position) < 2.5:
			best = distance
			nearest = point
			nearest_host = int(hit.collider.get_meta("host", -1))
	if best < 0.7:
		body.global_position = nearest
		body.linear_velocity = Vector3.ZERO
		body.freeze = true
		latched[side] = true
		host_attachment[side] = nearest_host
		if nearest_host >= 0 and not smoke: Input.vibrate_handheld(30)
	else:
		latched[side] = false
		host_attachment[side] = -1
	pads[side].modulate = Color("f7d478") if latched[side] else Color.WHITE

func _physics_process(dt: float) -> void:
	if paused: return
	elapsed += dt
	for side in range(2):
		if not fingers.values().has(side): continue
		var body := bodies[endpoints[side]]
		var other := bodies[endpoints[1 - side]]
		var move := Vector3(stick[side].x, 0, stick[side].y)
		var separation := body.global_position - other.global_position
		if separation.length() > 2.25 and move.dot(separation) > 0: move = move.slide(separation.normalized())
		var desired := move * SPEED
		# A small lift clears ground friction while held. Gravity returns the sucker on release.
		desired.y = clampf((0.38 - body.position.y) * 12.0, -2.0, 2.0)
		body.linear_velocity = body.linear_velocity.lerp(desired, 1.0 - exp(-18.0 * dt))
	var midpoint := (bodies[0].global_position + bodies[-1].global_position) / 2.0
	var target_camera := midpoint + Vector3(0, 4.8, 6.2)
	camera.position = camera.position.lerp(target_camera, 1.0 - exp(-3.0 * dt))
	camera.look_at(midpoint + Vector3(0, 0, -1.2))
	for i in range(3):
		if host_attachment.has(i): meals[i] = minf(100.0, meals[i] + dt * 25.0)
		meters[i].text = "%s\n%d / 100" % [HOST_NAMES[i], meals[i]]
		if host_attachment.has(i) and meals[i] < 100:
			info.text = ["THE BUFFALO HAS FILED A COMPLAINT.", "ALL-INCLUSIVE NOW INCLUDES YOU.", "THIS WAS NOT IN THE GUIDEBOOK."][i]
	score.text = "BREAKFAST  %d / 300" % (meals[0] + meals[1] + meals[2])
	if meals.min() >= 100:
		won = true
		set_paused(true)
		menu_title.text = "A BLOODY GOOD BREAKFAST."
		menu_text.text = "All three hosts. One very satisfied ground leech."
		play_button.text = "PLAY AGAIN"

func run_smoke_checks() -> void:
	assert(bodies.size() == COUNT, "Missing physics bodies")
	assert(camera.current, "Missing 3D camera")
	var before := bodies[-1].global_position
	var head_touch := InputEventScreenTouch.new()
	head_touch.index = 10
	head_touch.pressed = true
	head_touch.position = Vector2(1100, 600)
	get_viewport().push_input(head_touch, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 10
	drag.position = Vector2(1175, 600)
	get_viewport().push_input(drag, true)
	var tail_touch := InputEventScreenTouch.new()
	tail_touch.index = 11
	tail_touch.pressed = true
	tail_touch.position = Vector2(120, 600)
	get_viewport().push_input(tail_touch, true)
	Input.flush_buffered_events()
	await get_tree().process_frame
	assert(fingers.size() == 2, "Two fingers must own different ends")
	assert(not bodies[-1].freeze and not bodies[0].freeze, "Controls must release sucker bodies")
	get_tree().create_timer(0.4).timeout.connect(func():
		assert(bodies[-1].global_position.distance_to(before) > 0.05, "Head did not move")
		end_finger(10)
		end_finger(11)
		assert(fingers.is_empty(), "Stuck finger ownership")
		bodies[0].global_position = Vector3(-5.4, 0.2, -2.8)
		bodies[-1].global_position = Vector3(-3.74, 0.2, -2.8)
		release_end(1)
		assert(host_attachment[1] == 0, "Host surface must latch to buffalo")
		_physics_process(0.1)
		assert(meals[0] > 0, "Latched host must award blood")
		set_paused(true)
		assert(paused and bodies[5].freeze, "Pause must freeze physics")
		print("PASS: 3D world, rigid bodies, two-finger input, movement, host attachment, feeding, release, pause")
		get_tree().quit())
