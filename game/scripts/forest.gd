extends Node3D
## Dense undergrowth from a few shared MultiMesh tiles, plus solid trees, rocks and logs to climb.
const Shapes = preload("res://scripts/shapes.gd")
const HALF := 40.0
const TILE := 5.0
const VARIANTS := 6
var game
var rng := RandomNumberGenerator.new()
var solid_count := 0
var plant_count := 0
var scenery := StaticBody3D.new()

func setup(world: Node3D) -> void:
	game = world
	name = "Forest"
	rng.seed = 2026
	scenery.set_meta("climbable", true)
	add_child(scenery)
	build_ground()
	build_undergrowth()
	build_trees()
	build_rocks_and_logs()

func shader(path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/%s.gdshader" % path)
	return material

func build_ground() -> void:
	var floor_body := StaticBody3D.new()
	add_child(floor_body)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (HALF * 2 + 40)
	var visual := MeshInstance3D.new()
	visual.mesh = plane
	visual.material_override = shader("wet_ground")
	floor_body.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = Vector3(HALF * 2 + 40, 2, HALF * 2 + 40)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = -1.0
	floor_body.add_child(collision)

## A plant is a set of curved, tapering leaves: [angle, lean, length, width, droop, colour].
func plant_mesh(leaves: Array, segments: int, fringe: bool = false) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for leaf in leaves:
		var outward := Vector3(cos(leaf[0]), 0, sin(leaf[0]))
		var side := Vector3(-outward.z, 0, outward.x)
		var base := vertices.size()
		for i in range(segments + 1):
			var u := float(i) / segments
			var center: Vector3 = outward * sin(leaf[1]) * leaf[2] * u + Vector3.UP * (cos(leaf[1]) * leaf[2] * u - leaf[4] * u * u)
			center.y = maxf(center.y, 0.005)
			var width: float = leaf[3] * (sin(PI * clampf(u * 0.86 + 0.14, 0, 1)) if segments > 1 else 1.0 - u)
			if fringe and i % 2 == 1: width *= 0.35
			for k in [-1.0, 1.0]:
				vertices.append(center + side * k * width * 0.5 + Vector3.UP * width * 0.12)
				normals.append((Vector3.UP + outward * 0.4 + side * k * 0.4).normalized())
				colors.append((leaf[5] as Color).srgb_to_linear())
				uvs.append(Vector2(0.5 + k * 0.5, u))
			if i > 0:
				var b := base + (i - 1) * 2
				indices.append_array([b, b + 1, b + 2])
				# Leaves end in a point, so the last segment needs only one triangle.
				if i < segments: indices.append_array([b + 1, b + 3, b + 2])
	return Shapes.commit(vertices, normals, colors, uvs, indices)

func rosette(count: int, lean: Vector2, length: Vector2, width: float, droop: float, color: Color) -> Array:
	var leaves := []
	for i in range(count):
		var size := rng.randf_range(length.x, length.y)
		leaves.append([TAU * i / count + rng.randf_range(-0.3, 0.3), rng.randf_range(lean.x, lean.y), size, width * size, droop * size, color.lightened(rng.randf_range(0, 0.16))])
	return leaves

func build_undergrowth() -> void:
	var foliage := shader("foliage")
	# name, mesh, plants per tile, scale range, visible distance
	var kinds := [
		[plant_mesh(rosette(9, Vector2(0.15, 0.8), Vector2(0.10, 0.22), 0.12, 0.25, Color("6cc043")), 2), 330, Vector2(0.6, 1.35), 11.0],
		[plant_mesh(rosette(6, Vector2(0.7, 1.2), Vector2(0.08, 0.13), 0.8, 0.2, Color("4aa84a")), 2), 220, Vector2(0.7, 1.6), 9.5],
		[plant_mesh(rosette(10, Vector2(0.55, 1.05), Vector2(0.4, 0.62), 0.26, 0.45, Color("3f9e45")), 6, true), 42, Vector2(0.45, 1.15), 13.0],
		[plant_mesh(rosette(7, Vector2(0.35, 0.85), Vector2(0.5, 0.85), 0.4, 0.4, Color("2f8f52")), 4), 17, Vector2(0.45, 1.15), 17.0],
		[plant_mesh(rosette(6, Vector2(0.3, 0.8), Vector2(0.45, 0.7), 0.5, 0.35, Color("86b83a")), 4), 9, Vector2(0.45, 1.1), 16.0],
		[plant_mesh(rosette(6, Vector2(0.25, 0.65), Vector2(1.3, 2.0), 0.3, 0.5, Color("4aa347")), 6), 1, Vector2(0.75, 1.2), 24.0],
		[plant_mesh(rosette(7, Vector2(0.5, 1.1), Vector2(0.09, 0.14), 0.5, 0.1, Color("f0609a")), 2), 6, Vector2(0.7, 1.4), 11.0],
		[plant_mesh(rosette(7, Vector2(0.5, 1.1), Vector2(0.08, 0.12), 0.5, 0.1, Color("ffb640")), 2), 5, Vector2(0.7, 1.4), 11.0],
		[plant_mesh(rosette(7, Vector2(0.4, 1.1), Vector2(0.08, 0.12), 0.5, 0.1, Color("a889ff")), 2), 4, Vector2(0.7, 1.4), 11.0],
	]
	var tiles := []
	for kind in kinds:
		var variants := []
		for v in range(VARIANTS):
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = kind[0]
			multi.instance_count = kind[1]
			for i in range(int(kind[1])):
				var size := rng.randf_range(kind[2].x, kind[2].y)
				var where := Vector3(rng.randf_range(-0.5, 0.5) * TILE, 0, rng.randf_range(-0.5, 0.5) * TILE)
				multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), where))
			variants.append(multi)
		tiles.append(variants)
	var side := int(ceil((HALF + 8.0) * 2 / TILE))
	for x in range(side):
		for z in range(side):
			for k in range(kinds.size()):
				var tile := MultiMeshInstance3D.new()
				tile.multimesh = tiles[k][rng.randi_range(0, VARIANTS - 1)]
				tile.material_override = foliage
				tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tile.visibility_range_end = float(kinds[k][3])
				tile.position = Vector3((x + 0.5) * TILE - side * TILE * 0.5, 0, (z + 0.5) * TILE - side * TILE * 0.5)
				tile.rotation.y = rng.randi_range(0, 3) * PI / 2
				add_child(tile)
				plant_count += int(kinds[k][1])

func solid(shape: Shape3D, place: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = place
	collision.set_meta("feedable", false)
	collision.set_meta("zone", "surface")
	scenery.add_child(collision)
	solid_count += 1

## Groups props into 16 m cells so off-screen and distant ones cost nothing.
func scatter(mesh: Mesh, places: Array, material: Material, sight: float = 0.0, shadows: bool = true) -> void:
	var cells := {}
	for place in places:
		var key := Vector2i(int(floor(place.origin.x / 16.0)), int(floor(place.origin.z / 16.0)))
		if not cells.has(key): cells[key] = []
		cells[key].append(place)
	for key in cells:
		var origin := Vector3(key.x * 16.0 + 8.0, 0, key.y * 16.0 + 8.0)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = cells[key].size()
		for i in range(cells[key].size()):
			var place: Transform3D = cells[key][i]
			place.origin -= origin
			multi.set_instance_transform(i, place)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = material
		node.position = origin
		node.visibility_range_end = sight
		if not shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

func open_spot(clearance: float) -> Vector3:
	var p := Vector3(rng.randf_range(-HALF, HALF), 0, rng.randf_range(-HALF, HALF))
	return p if p.length() > clearance else p.normalized() * clearance

func build_trees() -> void:
	var bark := shader("bark")
	for variant in range(3):
		var parts := []
		var radius := 0.16 + variant * 0.09
		parts.append(["tube", Shapes.at(Vector3(0, 4, 0), Vector3(radius * 2, 8, radius * 2)), Color.WHITE])
		for j in range(5):
			var angle := j * TAU / 5 + variant
			parts.append(["pebble", Shapes.at(Vector3(cos(angle), 0, sin(angle)) * radius * 1.6, Vector3(radius * 3.2, radius * 2.2, radius * 0.7), Vector3(0, -angle, -0.35)), Color.WHITE])
		for j in range(4):
			var angle := j * 1.7 + variant
			parts.append(["tube", Shapes.at(Vector3(cos(angle) * (radius + 0.25), 4.2, sin(angle) * (radius + 0.25)), Vector3(0.035, 7, 0.035), Vector3(0.05, 0, 0.06)), Color.WHITE])
		var places := []
		for i in range(48):
			var p := open_spot(3.0)
			if i > 32:  # A living wall hides the edge of the map.
				var angle := (i - 32 + variant / 3.0) * TAU / 16.0
				p = Vector3(cos(angle), 0, sin(angle)) * (HALF + 1.0) * 1.2
				p = p.clamp(Vector3.ONE * -HALF - Vector3.ONE, Vector3.ONE * HALF + Vector3.ONE)
			var place := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)
			places.append(place)
			var shape := CylinderShape3D.new()
			shape.radius = radius
			shape.height = 8
			solid(shape, place.translated(Vector3.UP * 4))
		scatter(Shapes.combine(parts), places, bark)

func build_rocks_and_logs() -> void:
	var boulder := Shapes.combine([
		["pebble", Shapes.at(Vector3(0, 0.12, 0), Vector3(0.7, 0.5, 0.6)), Color.WHITE],
		["pebble", Shapes.at(Vector3(0.3, 0.05, 0.12), Vector3(0.4, 0.28, 0.42)), Color.WHITE]])
	var places := []
	for i in range(110):
		var size := rng.randf_range(0.35, 1.5)
		var place := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), open_spot(1.6))
		places.append(place.scaled_local(Vector3.ONE * size))
		solid(Shapes.ellipsoid(Vector3(0.7, 0.5, 0.6) * size), place.translated_local(Vector3(0, 0.12, 0) * size))
	scatter(boulder, places, shader("rock"))
	var log_mesh := Shapes.combine([
		["tube", Shapes.at(Vector3.ZERO, Vector3(0.44, 3.2, 0.44), Vector3(0, 0, PI / 2)), Color.WHITE],
		["tube", Shapes.at(Vector3(0.5, 0.25, 0), Vector3(0.1, 0.5, 0.1), Vector3(0.3, 0, 0.5)), Color.WHITE]])
	places = []
	for i in range(26):
		var place := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), open_spot(4.0) + Vector3.UP * 0.16)
		places.append(place)
		var shape := CylinderShape3D.new()
		shape.radius = 0.22
		shape.height = 3.2
		solid(shape, place * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO))
	scatter(log_mesh, places, shader("bark"))
	# Mushrooms are pure decoration and light up the understory.
	var cap := Shapes.combine([
		["tube", Shapes.at(Vector3(0, 0.05, 0), Vector3(0.03, 0.1, 0.03)), Color("e8dcc0")],
		["pebble", Shapes.at(Vector3(0, 0.1, 0), Vector3(0.14, 0.07, 0.14)), Color("d8492f")],
		["pebble", Shapes.at(Vector3(0.03, 0.125, 0.03), Vector3(0.03, 0.015, 0.03)), Color("fff2d8")],
		["pebble", Shapes.at(Vector3(-0.035, 0.12, 0.01), Vector3(0.025, 0.015, 0.025)), Color("fff2d8")]])
	places = []
	for i in range(420):
		places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.6)), open_spot(0.8)))
	scatter(cap, places, shader("creature"), 20.0, false)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("1f4d49")
	water.roughness = 0.08
	water.metallic = 0.2
	var pool := CylinderMesh.new()
	pool.top_radius = 1.0
	pool.bottom_radius = 1.0
	pool.height = 0.012
	places = []
	for i in range(14):
		places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.8, 2.2), 1, rng.randf_range(0.7, 1.5))), open_spot(3.0)))
	scatter(pool, places, water, 0.0, false)
