extends RefCounted
## Smooth, volume-preserving tube: a short leech is thick, a stretched leech thin.
const REST_LENGTH := 0.55
const BASE_RADIUS := 0.06
const RINGS := 21
const SIDES := 10
var radius := BASE_RADIUS
var growth := 1.0
var mesh := ArrayMesh.new()
var indices := PackedInt32Array()
var uvs := PackedVector2Array()

func _init() -> void:
	# Topology never changes, so only positions and normals are rebuilt each frame.
	for i in range(RINGS):
		for j in range(SIDES + 1): uvs.append(Vector2(float(i) / (RINGS - 1), float(j) / SIDES))
	for i in range(RINGS - 1):
		for j in range(SIDES):
			var k := i * (SIDES + 1) + j
			indices.append_array(PackedInt32Array([k, k + SIDES + 1, k + 1, k + 1, k + SIDES + 1, k + SIDES + 2]))

func thickness(length_value: float) -> float:
	return clampf(BASE_RADIUS * growth * sqrt(REST_LENGTH * growth / maxf(length_value, 0.12 * growth)), 0.038 * growth, 0.09 * growth)

func build(a: Vector3, b: Vector3, fullness: float = 1.0, curl_scale: float = 1.0) -> ArrayMesh:
	var span := a.distance_to(b)
	var arch := clampf((REST_LENGTH * growth - span) * 0.27, 0.005 * growth, 0.10 * growth) * curl_scale
	var centerline := PackedVector3Array()
	var length_value := 0.0
	for i in range(RINGS):
		var u := float(i) / (RINGS - 1)
		centerline.append(a.lerp(b, u) + Vector3.UP * sin(u * PI) * arch)
		if i > 0: length_value += centerline[i].distance_to(centerline[i - 1])
	radius = thickness(length_value) * fullness
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in range(RINGS):
		var tangent := (centerline[mini(i + 1, RINGS - 1)] - centerline[maxi(i - 1, 0)]).normalized()
		if tangent.length_squared() < 0.1: tangent = Vector3.RIGHT
		var reference := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.94 else Vector3.FORWARD
		var lateral := tangent.cross(reference).normalized()
		var up := lateral.cross(tangent).normalized()
		var girth := radius * (0.65 + 0.35 * sin(PI * float(i) / (RINGS - 1)))
		for j in range(SIDES + 1):
			var angle := TAU * float(j) / SIDES
			var across := lateral * cos(angle)
			var rise := up * sin(angle)
			# Broad, slightly flattened tongue-like body, rather than a chain of balls.
			vertices.append(centerline[i] + girth * (across * 1.12 + rise * 0.78))
			normals.append(across + rise)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
