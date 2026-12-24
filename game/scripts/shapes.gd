extends RefCounted
## Bakes many coloured primitives into one vertex-coloured mesh, so an animal is one draw call.
static var ball_arrays: Array = []
static var box_arrays: Array = []
static var tube_arrays: Array = []
static var pebble_arrays: Array = []

static func source(kind: String) -> Array:
	if ball_arrays.is_empty():
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 12
		sphere.rings = 6
		ball_arrays = sphere.get_mesh_arrays()
		# Cheap version for scenery that appears hundreds of times.
		sphere.radial_segments = 7
		sphere.rings = 3
		pebble_arrays = sphere.get_mesh_arrays()
		box_arrays = BoxMesh.new().get_mesh_arrays()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.5
		tube.bottom_radius = 0.5
		tube.height = 1.0
		tube.radial_segments = 8
		tube.rings = 1
		tube_arrays = tube.get_mesh_arrays()
	if kind == "pebble": return pebble_arrays
	return ball_arrays if kind == "ball" else (box_arrays if kind == "box" else tube_arrays)

static func at(position: Vector3, size: Vector3, euler: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(euler) * Basis.from_scale(size), position)

## Each part is [kind, Transform3D, Color].
static func combine(parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part in parts:
		var arrays := source(part[0])
		var place: Transform3D = part[1]
		var normal_basis := place.basis.inverse().transposed()
		var base := vertices.size()
		vertices.append_array(place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		for normal in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((normal_basis * (normal as Vector3)).normalized())
			colors.append((part[2] as Color).srgb_to_linear())
		for index in arrays[Mesh.ARRAY_INDEX]: indices.append(base + int(index))
	return commit(vertices, normals, colors, PackedVector2Array(), indices)

static func commit(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR] = colors
	if not uvs.is_empty(): arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func ellipsoid(size: Vector3) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	for ring in range(1, 6):
		for i in range(10):
			var a := PI * ring / 6.0
			var b := TAU * i / 10.0
			points.append(Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * 0.5 * size)
	points.append(Vector3.UP * 0.5 * size.y)
	points.append(Vector3.DOWN * 0.5 * size.y)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape

static func unshaded(color: Color, overlay: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = overlay
	return material

static func batch(parent: Node3D, mesh: Mesh, count: int, material: Material, colored: bool = false) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = colored
	multi.mesh = mesh
	multi.instance_count = count
	multi.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-50, -2, -50), Vector3(100, 14, 100))
	parent.add_child(node)
	return multi
