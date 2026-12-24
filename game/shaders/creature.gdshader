shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/cutaway.gdshaderinc"
instance uniform float hurt = 0.0;
uniform float cutaway = 1.0;
void fragment() {
	if (cut_away(VERTEX, VIEW_MATRIX, FRAGCOORD.xy, 0.65 * cutaway)) discard;
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.25, 0.2), hurt);
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = COLOR.rgb * rim * 0.45 + vec3(0.5, 0.05, 0.03) * hurt;
}
