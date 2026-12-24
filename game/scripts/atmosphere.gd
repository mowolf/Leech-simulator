extends Node3D
## Light, fog, rain and the danger vignette.
var game
var rain := CPUParticles3D.new()
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var vignette: ShaderMaterial
var flash := 0.0
var previous_flash := 0.0

func setup(world: Node3D) -> void:
	game = world
	var holder := WorldEnvironment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("2b5a4c")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("a9d6c0")
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.15
	environment.fog_enabled = true
	environment.fog_light_color = Color("35695a")
	environment.fog_density = 0.05
	holder.environment = environment
	add_child(holder)
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_color = Color("ffe9bd")
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 11.0
	sun.shadow_bias = 0.04
	add_child(sun)
	rain.amount = 260
	rain.lifetime = 0.7
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(4, 0.2, 4)
	rain.direction = Vector3(-0.12, -1, 0.06)
	rain.spread = 3
	rain.initial_velocity_min = 5
	rain.initial_velocity_max = 7
	var streak := BoxMesh.new()
	streak.size = Vector3(0.004, 0.13, 0.004)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.75, 0.92, 0.95, 0.28)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = material
	rain.mesh = streak
	add_child(rain)

func update(dt: float) -> void:
	rain.global_position = game.leech.center() + Vector3.UP * 3.0
	# Rare warm sheet lightning: a slow swell, never a strobe.
	flash = maxf(0, flash - dt)
	if game.elapsed - previous_flash > 26.0:
		previous_flash = game.elapsed
		flash = 0.65
	sun.light_energy = 1.35 + flash * 0.6
	environment.fog_density = 0.05 / (0.55 + game.view_scale * 0.4)
	sun.directional_shadow_max_distance = 6.0 + game.view_scale * 5.0
