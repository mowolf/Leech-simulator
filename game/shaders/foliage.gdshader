shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/cutaway.gdshaderinc"
varying float tint;
// UV.y is height along the leaf (0 root, 1 tip). COLOR is the leaf colour.
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	tint = fract(sin(dot(root.xz, vec2(12.98, 78.23))) * 43758.5);
	float bend = UV.y * UV.y;
	world.x += sin(TIME * 1.7 + root.x * 1.3 + root.z) * 0.035 * bend;
	world.z += sin(TIME * 1.2 + root.z * 0.9) * 0.025 * bend;
	// The jungle parts around the leech: leaves lean outward and flatten.
	vec2 away = world.xz - leech_pos.xz;
	float reach = 0.28 + leech_size * 0.75;
	float push = (1.0 - smoothstep(reach * 0.25, reach, length(away))) * smoothstep(0.0, 0.05, world.y);
	world.xz += normalize(away + vec2(0.0001)) * push * 0.14 * UV.y;
	world.y *= 1.0 - push * 0.72;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}
void fragment() {
	if (cut_away(VERTEX, VIEW_MATRIX, FRAGCOORD.xy, 1.0)) discard;
	float vein = pow(1.0 - abs(UV.x - 0.5) * 2.0, 14.0);
	vec3 leaf = COLOR.rgb * mix(0.22, 0.85, UV.y) * mix(0.6, 1.1, tint);
	// Muted greens keep pink leech, red blood and bright pests readable.
	float grey = dot(leaf, vec3(0.3, 0.59, 0.11));
	bool green = COLOR.g > COLOR.r && COLOR.g > COLOR.b;
	ALBEDO = (green ? mix(vec3(grey) * vec3(0.75, 1.0, 0.8), leaf, 0.72) : leaf * 1.2) + vec3(0.03, 0.05, 0.015) * vein * UV.y;
	ROUGHNESS = 0.6;
	BACKLIGHT = COLOR.rgb * 0.12;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.55));
}
