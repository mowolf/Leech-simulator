extends RefCounted
## Smooth, volume-preserving tube: a short leech is thick, a stretched leech thin.
const REST_LENGTH := 0.55
const BASE_RADIUS := 0.037
const RINGS := 25
const SIDES := 12
var centerline: PackedVector3Array
var radius := BASE_RADIUS
var growth := 1.0

func thickness(length_value: float) -> float:
	return clampf(BASE_RADIUS*growth*sqrt(REST_LENGTH*growth/maxf(length_value,0.12*growth)),0.022*growth,0.065*growth)

func build(a: Vector3, b: Vector3, fullness: float = 1.0, curl_scale: float = 1.0) -> ArrayMesh:
	centerline = PackedVector3Array()
	var span := a.distance_to(b)
	var arch := clampf((REST_LENGTH*growth-span)*0.27,0.005*growth,0.10*growth)*curl_scale
	for i in range(RINGS):
		var u := float(i) / (RINGS - 1)
		centerline.append(a.lerp(b, u) + Vector3.UP * sin(u * PI) * arch)
	var length_value := 0.0
	for i in range(1, RINGS): length_value += centerline[i].distance_to(centerline[i-1])
	radius = thickness(length_value) * fullness
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(RINGS):
		var tangent := (centerline[mini(i+1,RINGS-1)] - centerline[maxi(i-1,0)]).normalized()
		if tangent.length_squared() < 0.1: tangent = Vector3.RIGHT
		var reference := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.94 else Vector3.FORWARD
		var lateral := tangent.cross(reference).normalized()
		var up := lateral.cross(tangent).normalized()
		var u := float(i)/(RINGS-1)
		var taper := 0.65 + 0.35 * sin(PI*u)
		for j in range(SIDES+1):
			var angle := TAU*float(j)/SIDES
			var normal := (lateral*cos(angle) + up*sin(angle)).normalized()
			# Broad, slightly flattened tongue-like body, rather than a chain of balls.
			vertices.append(centerline[i] + radius*taper*(lateral*cos(angle)*1.12 + up*sin(angle)*0.78))
			normals.append(normal)
			uvs.append(Vector2(u,float(j)/SIDES))
	for i in range(RINGS-1):
		for j in range(SIDES):
			var k := i*(SIDES+1)+j
			indices.append_array(PackedInt32Array([k,k+SIDES+1,k+1,k+1,k+SIDES+1,k+SIDES+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
