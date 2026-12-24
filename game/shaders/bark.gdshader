shader_type spatial;
#include "res://shaders/cutaway.gdshaderinc"
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (cut_away(VERTEX, VIEW_MATRIX, FRAGCOORD.xy, 1.0)) discard;
	float grain = sin(p.x * 91.0 + sin(p.y * 4.0) * 2.0) * sin(p.z * 83.0 + p.y * 0.7);
	float moss = smoothstep(0.15, 0.85, sin(p.x * 2.7 + p.z * 1.9 + p.y * 1.3) * 0.4 + 0.6 - p.y * 0.12);
	ALBEDO = mix(vec3(0.17, 0.11, 0.07) * (0.8 + grain * 0.25), vec3(0.10, 0.24, 0.06), moss * 0.85);
	ROUGHNESS = 0.8;
}
