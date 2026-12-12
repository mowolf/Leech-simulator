extends RefCounted
var game
var climbable_count := 0

func climbable(visual: MeshInstance3D) -> void:
	if visual.mesh == null or visual.name == "ElasticLeechSkin": return
	var body := StaticBody3D.new()
	body.name = "ClimbSurface"
	body.set_meta("climbable",true)
	visual.add_child(body)
	var collision := CollisionShape3D.new()
	collision.shape = visual.mesh.create_convex_shape()
	body.add_child(collision)
	climbable_count += 1

func setup(world: Node3D) -> void:
	game = world
	var bark := ShaderMaterial.new()
	bark.shader = load("res://shaders/bark.gdshader")
	for child in game.get_children():
		if child is MeshInstance3D and child != game.skin_mesh:
			climbable(child)
			if child.mesh is CylinderMesh: child.material_override = bark
	for child in game.atmosphere.get_children():
		if child is MeshInstance3D:
			climbable(child)
			if child.mesh is CylinderMesh or child.mesh is BoxMesh: child.material_override = bark
	var rng := RandomNumberGenerator.new()
	rng.seed = 1101
	var rock_material := ShaderMaterial.new()
	rock_material.shader = load("res://shaders/rock.gdshader")
	for i in range(60):
		var p := Vector3(rng.randf_range(-32,32),0.05,rng.randf_range(-34,30))
		if p.distance_to(Vector3(0,0,2))<1.5: p.x+=3
		var rock: MeshInstance3D = game.ball(game,p,Vector3(rng.randf_range(0.25,0.8),rng.randf_range(0.12,0.5),rng.randf_range(0.3,1)),Color.GRAY)
		rock.material_override = rock_material
		climbable(rock)
	for i in range(5):
		var log_shape := CylinderMesh.new()
		log_shape.top_radius = 0.18
		log_shape.bottom_radius = 0.23
		log_shape.height = 3.2
		var log_mesh: MeshInstance3D = game.mesh(game,log_shape,Vector3(-6+i*3.1,0.2,-4-i*5),Color("5a4934"))
		log_mesh.rotation.z = PI/2
		log_mesh.material_override = bark
		climbable(log_mesh)
	# Shallow frog pools, stepping stones and distant clearings give the larger map landmarks.
	for point in [Vector3(-2,0.001,1),Vector3(-13,0.001,-14),Vector3(17,0.001,12)]:
		var pool: MeshInstance3D = game.ball(game,point,Vector3(3.2,0.012,2.1),Color("244c43"))
		var water := StandardMaterial3D.new()
		water.albedo_color = Color("21483f")
		water.roughness = 0.12
		water.metallic = 0.15
		pool.material_override = water
