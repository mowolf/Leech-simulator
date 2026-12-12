extends Node3D
const BirdBrain = preload("res://scripts/bird_brain.gd")
var game
var birds: Array[Node3D] = []
var brains: Array[RefCounted] = []
var dive_starts: Array[Vector3] = []
var warnings: Label
var threat: ProgressBar
var vignette: ShaderMaterial
var rain: CPUParticles3D
var rain_audio: AudioStreamPlayer
var bird_audio: AudioStreamPlayer
var sky_light: DirectionalLight3D
var flash_time := 0.0
var previous_flash := -100.0

func setup(world: Node3D) -> void:
	game = world
	name = "MonsoonRainforest"
	configure_lighting()
	plant_forest()
	build_weather()
	build_birds()
	build_overlay()
	build_ambience()

func configure_lighting() -> void:
	for child in game.get_children():
		if child is WorldEnvironment:
			var env: Environment = child.environment
			env.background_color = Color("102326")
			env.ambient_light_color = Color("698d87")
			env.ambient_light_energy = 0.55
			env.fog_enabled = true
			env.fog_light_color = Color("244e4a")
			env.fog_light_energy = 0.65
			env.fog_density = 0.045
			env.tonemap_exposure = 1.05
		if child is DirectionalLight3D:
			sky_light = child
			sky_light.light_color = Color("9cc7ca")
			sky_light.light_energy = 0.75
			sky_light.rotation_degrees = Vector3(-38, -35, 0)
			sky_light.directional_shadow_max_distance = 28.0
			sky_light.shadow_bias = 0.04
		# The first mesh of the floor is its visible mud surface.
		if child is StaticBody3D and not child is AnimatableBody3D:
			for surface in child.get_children():
				if surface is MeshInstance3D:
					var mat := ShaderMaterial.new()
					mat.shader = load("res://shaders/wet_ground.gdshader")
					surface.material_override = mat
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-22, 155, 0)
	rim.light_color = Color("f0c889")
	rim.light_energy = 0.65
	add_child(rim)
	# A gentle warm fill keeps the tiny protagonist readable in dense shade.
	var glow := OmniLight3D.new()
	glow.name = "LeechFill"
	glow.light_color = Color("ffd7b2")
	glow.light_energy = 0.22
	glow.omni_range = 1.5
	add_child(glow)
	for body in game.bodies:
		for visual in body.get_node("Visual").get_children():
			if visual is MeshInstance3D and visual.material_override is StandardMaterial3D:
				visual.material_override.roughness = 0.24

func leaf_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertices := [Vector3(0,0,0), Vector3(-0.23,0.32,0.02), Vector3(0,0.8,-0.12),
		Vector3(0,0,0), Vector3(0,0.8,-0.12), Vector3(0.23,0.32,0.02)]
	var coords := [Vector2(0.5,0),Vector2(0,0.45),Vector2(0.5,1),Vector2(0.5,0),Vector2(0.5,1),Vector2(1,0.45)]
	for i in range(vertices.size()):
		tool.set_uv(coords[i])
		tool.add_vertex(vertices[i])
	tool.generate_normals()
	return tool.commit()

func plant_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var leaf := leaf_mesh()
	var leaves_material := ShaderMaterial.new()
	leaves_material.shader = load("res://shaders/foliage.gdshader")
	# Shared mesh batches keep the dense understory cheap on iPhone.
	var batch := MultiMeshInstance3D.new()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = leaf
	instances.instance_count = 2600
	batch.multimesh = instances
	batch.material_override = leaves_material
	batch.visibility_range_end = 20.0
	add_child(batch)
	for i in range(2600):
		var p := Vector3(rng.randf_range(-36,36), 0.0, rng.randf_range(-36,32))
		# Keep the spawn patch and main approach readable while framing the path.
		if absf(p.x) < 0.9 and p.z > -1.0 and p.z < 3.0: p.x += 1.8
		var size_value := rng.randf_range(0.18,0.75)
		var basis := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*size_value)
		instances.set_instance_transform(i,Transform3D(basis,p))
	# Fern rosettes and banana plants, including foreground framing foliage.
	for i in range(70):
		var center := Vector3(rng.randf_range(-32,32),0,rng.randf_range(-34,30))
		if absf(center.x)<1 and center.z>0: center.x += 2
		for j in range(7):
			var fern := MeshInstance3D.new()
			fern.mesh = leaf
			fern.material_override = leaves_material
			add_child(fern)
			fern.position = center
			fern.rotation = Vector3(0.6, j*TAU/7.0,0)
			fern.scale = Vector3(0.6,0.6,0.6) if i%3 else Vector3(1.3,1.7,1.3)
	# Buttress-root trees and hanging vines break up the old uniform palm silhouettes.
	for i in range(65):
		var p := Vector3(rng.randf_range(-35,35),0,rng.randf_range(-36,32))
		if absf(p.x)<5 and p.z>-7: p.x += 6 if p.x>=0 else -6
		var height := rng.randf_range(5,8)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.12
		trunk.bottom_radius = 0.38
		trunk.height = height
		game.mesh(self,trunk,p+Vector3.UP*height/2.0,Color("303c30"))
		for j in range(4):
			var root: MeshInstance3D = game.box(self,p+Vector3.UP*0.15,Vector3(0.13,0.3,1.4),Color("303c30"))
			root.rotation.y = j*PI/2.0
			var crown: MeshInstance3D = game.ball(self,p+Vector3(0,height,0),Vector3(3.5,1.5,3.0),Color("143c2c"))
			crown.position.x += sin(j*1.6)*1.0
		var vine := CylinderMesh.new()
		vine.top_radius = 0.025
		vine.bottom_radius = 0.015
		vine.height = height*0.8
		game.mesh(self,vine,p+Vector3(0.8,height*0.6,0.3),Color("42613b"))

func build_weather() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 420
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(3.5,0.2,3.5)
	rain.direction = Vector3(-0.12,-1,0.06)
	rain.spread = 3
	rain.initial_velocity_min = 5
	rain.initial_velocity_max = 7
	rain.gravity = Vector3(0,-2,0)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.004,0.12,0.004)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55,0.78,0.8,0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = mat
	rain.mesh = streak
	add_child(rain)
	rain.emitting = true

func build_birds() -> void:
	for i in range(2):
		var bird := Node3D.new()
		bird.name = "HungryBird%d" % i
		add_child(bird)
		bird.position = Vector3(i*2-1,2.2,-0.5)
		game.ball(bird,Vector3.ZERO,Vector3(0.16,0.14,0.28),Color("26322d"))
		game.ball(bird,Vector3(0,0.07,-0.14),Vector3(0.12,0.12,0.12),Color("233d38"))
		var beak: MeshInstance3D = game.box(bird,Vector3(0,0.05,-0.23),Vector3(0.04,0.035,0.12),Color("d4aa5a"))
		beak.rotation.x = -0.12
		for side in [-1,1]:
			var wing := Node3D.new()
			wing.name = "LeftWing" if side<0 else "RightWing"
			bird.add_child(wing)
			game.ball(wing,Vector3(side*0.17,0,0),Vector3(0.35,0.035,0.18),Color("476459"))
			game.ball(bird,Vector3(side*0.045,0.085,-0.18),Vector3.ONE*0.024,Color("f5cf66"))
		birds.append(bird)
		brains.append(BirdBrain.new())
		dive_starts.append(Vector3.ZERO)

func build_overlay() -> void:
	var theme := Theme.new()
	theme.default_font_size = 18
	theme.set_color("font_color", "Button", Color("e5e7cf"))
	theme.set_color("font_hover_color", "Button", Color("ffe4a6"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("19312b")
	normal.border_color = Color("6b8061")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	theme.set_stylebox("normal", "Button", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("314b3a")
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", hover)
	game.hud.theme = theme
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette = ShaderMaterial.new()
	vignette.shader = load("res://shaders/vignette.gdshader")
	shade.material = vignette
	game.hud.add_child(shade)
	game.hud.move_child(shade,0)
	warnings = game.label_ui("MONSOON • KEEP LOW. KEEP QUIET.",20)
	warnings.position = Vector2(370,74)
	warnings.size = Vector2(560,32)
	warnings.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warnings.modulate = Color("8bbab1")
	game.hud.add_child(warnings)
	threat = ProgressBar.new()
	threat.position = Vector2(430,109)
	threat.size = Vector2(440,7)
	threat.show_percentage = false
	threat.max_value = 3.0
	threat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	threat.visible = false
	game.hud.add_child(threat)
	var menu_style := StyleBoxFlat.new()
	menu_style.bg_color = Color(0.025,0.07,0.065,0.95)
	menu_style.border_color = Color("9a8752")
	menu_style.set_border_width_all(1)
	menu_style.set_corner_radius_all(18)
	menu_style.content_margin_left = 24
	menu_style.content_margin_right = 24
	menu_style.content_margin_top = 20
	menu_style.content_margin_bottom = 20
	game.menu.add_theme_stylebox_override("panel",menu_style)
	game.menu_title.text = "SMALL APPETITE. VERY LARGE CONSEQUENCES."
	game.menu_title.add_theme_font_size_override("font_size",25)
	game.menu_text.text = "Monsoon season. Every leaf hides a giant.\n\nStart tiny: feed on frogs and lizards to grow.\nDrag higher to climb plants, bark and animal skin.\nGuide socks block bites; people flick off noticed leeches."

func build_ambience() -> void:
	rain_audio = AudioStreamPlayer.new()
	var stream := load("res://assets/rain.wav") as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length()*stream.mix_rate)
	rain_audio.stream = stream
	rain_audio.volume_db = -25
	add_child(rain_audio)
	bird_audio = AudioStreamPlayer.new()
	bird_audio.stream = load("res://assets/bird.wav")
	bird_audio.volume_db = -14
	add_child(bird_audio)

func _physics_process(dt: float) -> void:
	if game == null: return
	if game.paused:
		rain.speed_scale = 0
		rain_audio.stop()
		bird_audio.stop()
		return
	rain.speed_scale = 1
	var center: Vector3 = (game.bodies[0].global_position + game.bodies[-1].global_position)*0.5
	rain.position = center+Vector3.UP*3.5
	get_node("LeechFill").position = center+Vector3.UP*0.4
	if game.sound_enabled and not game.smoke:
		if not rain_audio.playing: rain_audio.play()
	else:
		rain_audio.stop()
		bird_audio.stop()
	# Rare warm sheet-lightning, no rapid strobing or camera shake.
	flash_time = maxf(0,flash_time-dt)
	if game.elapsed-previous_flash>24.0:
		previous_flash = game.elapsed
		flash_time = 0.65
	sky_light.light_energy = 0.75 + flash_time*0.5
	if game.dying:
		warnings.text = "THE FOREST HAS OTHER PLANS."
		vignette.set_shader_parameter("danger",1.0)
		return
	update_birds(dt,center)

func update_birds(dt: float, center: Vector3) -> void:
	var highest_attention := 0.0
	var hunting := false
	var diving := false
	var moving: bool = game.moving
	for i in range(birds.size()):
		var bird := birds[i]
		var brain: RefCounted = brains[i]
		var phase: float = game.elapsed*0.45 + i*PI
		var patrol := Vector3(sin(phase)*2.5,1.8+sin(phase*0.7)*0.35,cos(phase)*2.5+0.5)
		var distance := Vector2(center.x-patrol.x,center.z-patrol.z).length()
		var before: int = brain.state
		var eaten: bool = brain.advance(dt,moving,distance<3.5 and game.elapsed>6.0)
		if brain.state == BirdBrain.State.WATCHING or brain.state == BirdBrain.State.DIVING:
			hunting = true
			highest_attention = maxf(highest_attention,brain.attention)
		if before != brain.state and brain.state == BirdBrain.State.WATCHING:
			if game.sound_enabled and not game.smoke: bird_audio.play()
		if brain.state == BirdBrain.State.DIVING:
			diving = true
			if before != brain.state: dive_starts[i] = bird.position
			var t: float = clampf(brain.dive_time/1.25,0,1)
			bird.position = dive_starts[i].lerp(center+Vector3.UP*0.03,t*t)
		elif brain.state == BirdBrain.State.RETREAT:
			bird.position = bird.position.lerp(patrol+Vector3.UP*1.5,1.0-exp(-dt*3))
		else:
			bird.position = bird.position.lerp(patrol,1.0-exp(-dt*2))
		var look := center if brain.state == BirdBrain.State.DIVING else Vector3(cos(phase),0,-sin(phase))+bird.position
		if bird.position.distance_to(look)>0.01: bird.look_at(look)
		bird.get_node("LeftWing").rotation.z = sin(game.elapsed*16)*0.55
		bird.get_node("RightWing").rotation.z = -sin(game.elapsed*16)*0.55
		if eaten:
			game.lose_to_bird(bird)
			return
	threat.visible = hunting
	threat.value = highest_attention
	vignette.set_shader_parameter("danger",minf(highest_attention/3.0,1))
	if diving:
		warnings.text = "INCOMING BEAK! RELEASE BOTH PADS. FREEZE!"
		warnings.modulate = Color("ff805c")
	elif hunting:
		warnings.text = "BIRD WATCHING • STOP MOVING TO DISAPPEAR"
		warnings.modulate = Color("f3cd78")
	else:
		warnings.text = "MONSOON • STILL LEECHES ARE BORING LEECHES."
		warnings.modulate = Color("8bbab1")
