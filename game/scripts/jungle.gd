extends Node3D
## Direct two-finger 3D manipulation with sticky contacts and elastic skin.
const COUNT := 11
const SPACING := 0.055
const RADIUS := 0.037
const MAX_SPAN := 1.1
const LEECH_SCALE := 0.22
const HOST_NAMES := ["BUFFALO", "TOURIST", "JUNGLE GUIDE", "TREE FROG", "RAIN FROG", "BULLFROG", "GECKO", "FOREST LIZARD", "WILD PIG", "POND FROG", "MOSS GECKO", "WILD PIG", "BULLFROG", "WATER BUFFALO"]
const HOST_CAPACITIES := [120.0,100.0,140.0,24.0,24.0,24.0,18.0,18.0,65.0,24.0,18.0,65.0,32.0,140.0]
const HOST_KINDS := ["buffalo","tourist","guide","frog","frog","frog","lizard","lizard","pig","frog","lizard","pig","frog","buffalo"]
var progress = preload("res://scripts/progression.gd").new()
var ecology = preload("res://scripts/host_ecology.gd").new()
var expansion = preload("res://scripts/world_expansion.gd").new()
var growth := 0.4
var feedable_attachment: Array[bool] = [false,false]
var surface_owner: Array[Node3D] = [null,null]
var surface_local: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var stun_time := 0.0
var upgrade_panel: PanelContainer
var upgrading := false
var upgrade_label: Label
var upgrades_opened_at := -100.0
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
var meals: Array[float] = [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]
var fingers: Dictionary = {}
var origins: Dictionary = {}
var host_positions: Array[Vector3] = [Vector3(-2.8, 0, -2.8), Vector3(0.5, 0, -4.8), Vector3(4.2, 0, -2.0),Vector3(0.5,0,1.0),Vector3(-0.7,0,0.3),Vector3(1.2,0,-0.8),Vector3(-1.6,0,-1.2),Vector3(2.3,0,0.7),Vector3(-4,0,-6),Vector3(-13,0,-14),Vector3(12,0,-10),Vector3(-20,0,-19),Vector3(17,0,12),Vector3(24,0,-24)]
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
	progress.initialize(not smoke)
	growth = progress.scale_value()
	ecology.game = self
	build_world()
	build_leech()
	var start_center := (bodies[0].global_position+bodies[-1].global_position)*0.5
	camera.position=start_center+Vector3(0,0.38,0.85)*maxf(growth,0.5)
	camera.look_at(start_center+Vector3(0,0.13,-0.45)*maxf(growth,0.5))
	build_hud()
	build_audio()
	atmosphere = preload("res://scripts/atmosphere.gd").new()
	add_child(atmosphere)
	atmosphere.setup(self)
	expansion.setup(self)
	build_upgrades()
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
	box(floor_body, Vector3(0, -0.18, 0), Vector3(80, 0.35, 80), Color("3d5940"))
	collider(floor_body, Vector3(80, 0.35, 80), Vector3(0, -0.18, 0))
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
	for i in range(HOST_NAMES.size()): build_host(i)
	camera = Camera3D.new()
	camera.fov = 68
	camera.near = 0.012
	camera.far = 65
	add_child(camera)
	camera.position = Vector3(0, 0.42, 2.95)
	camera.look_at(Vector3(0, 0.16, 1.45))
	camera.current = true

func build_host(index: int) -> void:
	ecology.build(index)

func sucker_radius() -> float:
	return RADIUS*growth

func max_reach() -> float:
	return MAX_SPAN*growth*progress.grip_multiplier()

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
		body.position = Vector3((i - 5) * SPACING*growth, sucker_radius() - 0.002, 2.0)
		body.freeze = true
		body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		var sphere := SphereShape3D.new()
		sphere.radius = sucker_radius()
		var collision := CollisionShape3D.new()
		collision.shape = sphere
		body.add_child(collision)
		var is_end := i == 0 or i == COUNT - 1
		var body_visual := Node3D.new()
		body.add_child(body_visual)
		body_visual.name = "Visual"
		body_visual.scale = Vector3.ONE * LEECH_SCALE*growth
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
		progress.save_profile()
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
	if paused or dying or stun_time>0 or p.y < 150: return
	var side := 0 if p.x < 640 else 1
	if fingers.values().has(side): return
	fingers[id] = side
	origins[id] = p
	finger_positions[id] = p
	drag_starts[id] = bodies[endpoints[side]].global_position
	drag_targets[side] = bodies[endpoints[side]].global_position
	latched[side] = false
	host_attachment[side] = -1
	surface_owner[side] = null
	feedable_attachment[side] = false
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
	var target: Vector3 = drag_starts[id] + right*delta.x*0.0025*growth + forward*(-delta.y)*0.0025*growth
	# The upper reach of the area lifts into the air; downward dragging lowers the end.
	target.y += maxf(0.0, -delta.y-70.0)*0.003*growth + minf(0.0,-delta.y)*0.002*growth
	target.y = maxf(sucker_radius()-0.002, target.y)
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

func surface_at(start: Vector3, max_distance: float = -1.0) -> Dictionary:
	if max_distance<0: max_distance=maxf(0.004,0.014*growth)
	var result: Dictionary = {}
	var best := max_distance
	for direction in [Vector3.DOWN,Vector3.UP,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var query := PhysicsRayQueryParameters3D.create(start, start + direction * (max_distance + sucker_radius()), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty(): continue
		var point: Vector3 = hit.position + hit.normal * (sucker_radius() + 0.003)
		var distance := point.distance_to(start)
		var is_host := int(hit.collider.get_meta("host", -1)) >= 0
		if distance < best or (is_host and distance < max_distance):
			best = distance
			result = contact_data(hit)
			result.point = point
	return result

func contact_data(hit: Dictionary) -> Dictionary:
	var collider_body: CollisionObject3D = hit.collider
	var owner_id := collider_body.shape_find_owner(int(hit.shape))
	var shape_node = collider_body.shape_owner_get_owner(owner_id)
	var can_feed := bool(shape_node.get_meta("feedable",true))
	return {"point": hit.position+hit.normal*(sucker_radius()+0.003),
		"host": int(collider_body.get_meta("host",-1)),"collider": collider_body,
		"normal": hit.normal,"feedable":can_feed,"zone":str(shape_node.get_meta("zone","surface"))}

func latch(side: int, hit: Dictionary) -> void:
	if hit.is_empty():
		latched[side] = false
		host_attachment[side] = -1
		surface_owner[side] = null
		feedable_attachment[side] = false
		return
	var body := bodies[endpoints[side]]
	body.global_position = hit.point
	body.linear_velocity = Vector3.ZERO
	body.freeze = true
	latched[side] = true
	host_attachment[side] = hit.host
	feedable_attachment[side] = bool(hit.get("feedable",true))
	surface_owner[side] = hit.collider
	surface_local[side] = hit.collider.to_local(hit.point)
	if hit.host==2 and not feedable_attachment[side]: info.text = "LEECH SOCK • CLIMB ABOVE THE CUFF"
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
		var offset := Vector3(sin(phase)*0.42,0,sin(phase*0.7)*0.3)
		if HOST_KINDS[i]=="frog": offset = Vector3(sin(phase)*0.10,maxf(0,sin(elapsed*1.6+i))*0.08,cos(phase)*0.10)
		elif HOST_KINDS[i]=="lizard": offset *= 0.6
		var old := hosts[i].position
		hosts[i].position = host_positions[i] + offset
		var velocity := (hosts[i].position - old) / maxf(dt, 0.001)
		for child in hosts[i].get_children():
			if child.has_meta("leg_phase"):
				child.rotation.x = sin(elapsed * 5.0 + float(child.get_meta("leg_phase"))) * minf(velocity.length(), 0.25) * 1.5
	for side in range(2):
		if latched[side] and is_instance_valid(surface_owner[side]):
			bodies[endpoints[side]].global_position = surface_owner[side].to_global(surface_local[side])

func swept_contact(start: Vector3, target: Vector3) -> Dictionary:
	if start.distance_to(target) < 0.00001: return {}
	var query := PhysicsRayQueryParameters3D.create(start, target, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return {}
	return contact_data(hit)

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
	if separation.length() > max_reach():
		var excess := separation.normalized()*(separation.length()-max_reach())
		if latched[0]: proposed[1] -= excess
		elif latched[1]: proposed[0] += excess
		else:
			proposed[0] += excess*0.5
			proposed[1] -= excess*0.5
	for side in range(2):
		if latched[side]: continue
		var contact := swept_contact(starts[side],proposed[side])
		var p: Vector3 = contact.point if not contact.is_empty() else proposed[side]
		p.y = maxf(p.y,sucker_radius()-0.002)
		p.x = clampf(p.x,-38,38)
		p.z = clampf(p.z,-38,38)
		bodies[endpoints[side]].global_position = p
		if p.distance_to(starts[side]) > 0.00015:
			moving = true
			active_end = side
		if not fingers.values().has(side):
			if contact.is_empty(): contact = surface_at(p)
			if not contact.is_empty() and stun_time<=0: latch(side,contact)
	pose_body()

func pose_body(skin_scale: float = 1.0) -> void:
	var fullness := 1.0
	skin.growth = growth
	for side in range(2): bodies[endpoints[side]].get_node("Visual").scale = Vector3.ONE*LEECH_SCALE*growth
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
	stun_time = maxf(0,stun_time-dt)
	update_hosts(dt)
	update_crawl(dt)
	var midpoint := (bodies[0].global_position + bodies[-1].global_position) / 2.0
	var target_camera := midpoint + Vector3(0,0.38,0.85)*maxf(growth,0.5)
	var camera_ray := PhysicsRayQueryParameters3D.create(midpoint + Vector3.UP * 0.08, target_camera, 1)
	var camera_hit := get_world_3d().direct_space_state.intersect_ray(camera_ray)
	if not camera_hit.is_empty(): target_camera = camera_hit.position + camera_hit.normal * 0.06
	camera.position = camera.position.lerp(target_camera, 1.0 - exp(-6.0 * dt))
	camera.look_at(midpoint + Vector3(0,0.13,-0.45)*maxf(growth,0.5))
	var feeding := false
	blood_clock += dt
	for i in range(hosts.size()):
		var feeding_this_host := false
		for side in range(2):
			if host_attachment[side]==i and ecology.feed_allowed(i,side): feeding_this_host=true
		if feeding_this_host and meals[i]<HOST_CAPACITIES[i]:
			feeding = true
			var amount := minf(HOST_CAPACITIES[i]-meals[i],dt*6.0*progress.feed_multiplier())
			meals[i] += amount
			progress.add_blood(amount)
			apply_growth()
			info.text = "FEEDING ON %s • +%d XP" % [HOST_NAMES[i],progress.xp]
			if blood_clock>0.28:
				for side in range(2):
					if host_attachment[side]==i and ecology.feed_allowed(i,side): emit_blood(bodies[endpoints[side]].global_position,hosts[i])
		elif host_attachment.has(i) and meals[i]<HOST_CAPACITIES[i]:
			info.text = "LEECH SOCK BLOCKED • CLIMB ABOVE THE CUFF" if i==2 else "CLOTHING / TOUGH SKIN • FIND EXPOSED SKIN OR GROW ON SMALLER ANIMALS"
		meters[i].text = "%s\n%d / %d" % [HOST_NAMES[i],meals[i],HOST_CAPACITIES[i]]
		meters[i].visible = Vector2(midpoint.x-hosts[i].position.x,midpoint.z-hosts[i].position.z).length()<1.6
	if blood_clock>0.28: blood_clock=0
	if feeding and sound_enabled and not smoke:
		if not slurp.playing: slurp.play()
	else: slurp.stop()
	ecology.update(dt)
	score.text = "BLOOD %d • SIZE %.1f× • LEVEL %d • XP %d / %d" % [progress.run_blood,growth,progress.level,progress.xp,progress.threshold()]
	if progress.points>0:
		upgrade_label.text = "%d UPGRADE POINTS • REST TO EVOLVE" % progress.points
		if fingers.is_empty() and not moving and stun_time<=0 and not atmosphere.threat.visible and elapsed-upgrades_opened_at>2.0: open_upgrades()
	else: upgrade_label.text = ""
	var complete := true
	for i in range(meals.size()):
		if meals[i]<HOST_CAPACITIES[i]: complete=false
	if complete and not won:
		won=true
		progress.save_profile()
		set_paused(true)
		menu_title.text = "FROM FOREST SPECK TO JUNGLE MENACE."
		menu_text.text = "Every host in the rainforest has contributed. Your evolution will be remembered."
		play_button.text = "ANOTHER MONSOON"

func apply_growth() -> void:
	var previous_radius := sucker_radius()
	growth = progress.scale_value()
	var change := sucker_radius()-previous_radius
	for side in range(2):
		var body := bodies[endpoints[side]]
		if latched[side]:
			body.global_position += contact_normals[side]*change
			if is_instance_valid(surface_owner[side]): surface_local[side]=surface_owner[side].to_local(body.global_position)
			if host_attachment[side]>=0: host_local[side]=hosts[host_attachment[side]].to_local(body.global_position)
		(body.get_child(0) as CollisionShape3D).shape.radius=sucker_radius()

func throw_off(host_index: int) -> void:
	var outward:=Vector3.ZERO
	for side in range(2):
		if host_attachment[side]==host_index: outward+=contact_normals[side]
	if outward.length_squared()<0.1: outward=Vector3(0,0,1)
	outward=outward.normalized()
	var launch:=outward*1.1+Vector3.UP*1.7
	fingers.clear()
	origins.clear()
	drag_starts.clear()
	finger_positions.clear()
	for side in range(2):
		latched[side]=false
		host_attachment[side]=-1
		surface_owner[side]=null
		feedable_attachment[side]=false
		fall_velocity[side]=launch
	stun_time=0.6
	hosts[host_index].set_meta("throw_flash",0.6)
	info.text = "SPOTTED! %s FLICKED YOU OFF." % HOST_NAMES[host_index]

func build_upgrades() -> void:
	upgrade_label=label_ui("",18)
	upgrade_label.position=Vector2(32,104)
	hud.add_child(upgrade_label)
	upgrade_panel=PanelContainer.new()
	upgrade_panel.position=Vector2(270,170)
	upgrade_panel.size=Vector2(740,370)
	hud.add_child(upgrade_panel)
	upgrade_panel.hide()

func open_upgrades() -> void:
	if smoke or upgrading or dying: return
	var available := false
	for key in progress.upgrades:
		if int(progress.upgrades[key])<5: available=true
	if not available:
		upgrade_label.text="FULLY EVOLVED"
		return
	upgrading=true
	upgrade_panel.show()
	upgrades_opened_at=elapsed
	set_paused(true)
	menu.hide()
	for child in upgrade_panel.get_children(): child.queue_free()
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",16)
	upgrade_panel.add_child(stack)
	stack.add_child(label_ui("EVOLUTION • CHOOSE AN UPGRADE",27))
	for key in ["grip","digestion","stealth"]:
		var button:=Button.new()
		var descriptions={"grip":"STICKY SUCKERS • +12% elastic reach", "digestion":"HUNGRY GUT • +20% feeding speed", "stealth":"QUIET SKIN • people notice you more slowly"}
		button.text="%s  [%d / 5]" % [descriptions[key],progress.upgrades[key]]
		button.custom_minimum_size.y=60
		button.disabled=int(progress.upgrades[key])>=5
		button.pressed.connect(func():
			if progress.purchase(key):
				upgrade_panel.hide()
				upgrading=false
				set_paused(false))
		stack.add_child(button)


func lose_to_bird(bird: Node3D = null) -> void:
	if dying or lost or won: return
	progress.save_profile()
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
		for body in bodies: body.get_node("Visual").scale = Vector3.ONE*LEECH_SCALE*growth*shrink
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
	assert(hosts.size()==14,"All host species must spawn")
	assert(is_equal_approx(growth,0.4),"Every run starts tiny")
	assert(expansion.climbable_count>100,"Vegetation and trees need real collision surfaces")
	var probe = preload("res://scripts/progression.gd").new()
	probe.initialize(false)
	probe.add_blood(24)
	assert(probe.level==2 and probe.points==1,"Blood should award XP and an evolution point")
	assert(probe.purchase("stealth") and probe.notice_multiplier()<1)
	assert(not probe.purchase("grip"),"Upgrades cannot be bought without points")
	assert(probe.scale_value()>0.4,"Blood must grow the leech")
	var anchor:=bodies[0].global_position
	begin_finger(10,Vector2(1000,620))
	drag_finger(10,Vector2(1060,400))
	for i in range(60): update_crawl(1.0/120.0)
	assert(bodies[0].global_position.is_equal_approx(anchor),"Anchor must stay planted")
	assert(bodies[-1].global_position.y>0.09,"Tiny leech must still lift into 3D")
	end_finger(10)
	for i in range(100): update_crawl(1.0/120.0)
	assert(latched[1],"End must land and stick")
	# Frog body: actual ellipsoid surface, accessible from the starting size.
	var frog:=hosts[3]
	bodies[-1].global_position=frog.global_position+Vector3(-0.15-sucker_radius()-0.003,0.1,0)
	release_end(1)
	assert(host_attachment[1]==3 and ecology.feed_allowed(3,1),"Frog must be feedable when tiny")
	_physics_process(0.3)
	assert(progress.run_blood>0 and progress.xp>0 and growth>0.4,"Feeding must grant blood, XP and growth")
	# Large map includes a fallen log whose surface can be latched.
	var query:=PhysicsRayQueryParameters3D.create(Vector3(-6,1,-4),Vector3(-6,0.1,-4),1)
	var log_hit:=get_world_3d().direct_space_state.intersect_ray(query)
	assert(not log_hit.is_empty() and log_hit.collider.get_meta("climbable",false),"Log must be climbable")
	progress.run_blood=72
	apply_growth()
	var guide:=hosts[2]
	bodies[-1].global_position=guide.global_position+Vector3(0.315+sucker_radius()+0.003,0.63,0)
	release_end(1)
	assert(host_attachment[1]==2 and not feedable_attachment[1],"Guide sock must be a protected climbable surface")
	assert(not ecology.feed_allowed(2,1),"Sock must block feeding")
	bodies[-1].global_position=guide.global_position+Vector3(0.315+sucker_radius()+0.003,1.13,0)
	release_end(1)
	assert(feedable_attachment[1] and ecology.feed_allowed(2,1),"Exposed skin above cuff must allow feeding")
	var local_point:=surface_local[1]
	elapsed+=0.5
	update_hosts(0.1)
	assert(bodies[-1].global_position.is_equal_approx(guide.to_global(local_point)),"Climbing must ride moving humans")
	# Exercise the real upgrade panel and purchase callback without touching a saved profile.
	progress.points=1
	smoke=false
	open_upgrades()
	assert(upgrading and paused and upgrade_panel.visible,"Level-up should present a choice")
	var upgrade_button:=upgrade_panel.get_child(0).get_child(1) as Button
	upgrade_button.pressed.emit()
	assert(not upgrading and not paused and int(progress.upgrades.grip)==1,"Upgrade choice must apply and resume")
	smoke=true
	ecology.awareness[2]=0.99
	ecology.update(1.0)
	assert(not host_attachment.has(2) and stun_time>0 and fall_velocity[1].y>0,"Noticed humans must throw the leech")
	var thrown_from:=bodies[-1].global_position
	update_crawl(0.1)
	assert(thrown_from.distance_to(bodies[-1].global_position)>0.03,"Throw-off must create real displacement")
	assert(skin.thickness(0.2)>skin.thickness(1.0),"Elastic body must stay elastic while growing")
	lose_to_bird()
	assert(dying and not lost)
	update_kill(2)
	assert(dying and not menu.visible)
	update_kill(4.1)
	assert(lost and paused and menu.visible)
	print("PASS: tiny start, 14 hosts, climbing, frog feeding, growth, XP/upgrades, guide socks, exposed skin, human throw-off, bird death")
	get_tree().quit()
