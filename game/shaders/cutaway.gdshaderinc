// Dithers away anything standing between the camera and the leech, so dense jungle never hides play.
global uniform vec3 leech_pos;
global uniform float leech_size;
bool cut_away(vec3 view_position, mat4 view, vec2 pixel, float strength) {
	vec3 leech = (view * vec4(leech_pos, 1.0)).xyz;
	float in_front = smoothstep(-0.2, 0.12, (view_position.z - leech.z) / leech_size);
	float offset = length(view_position.xy / -view_position.z - leech.xy / -leech.z);
	float near_eye = 1.0 - smoothstep(0.25, 0.7, -view_position.z / (0.6 + leech_size));
	float cut = max(in_front * (1.0 - smoothstep(0.08, 0.34, offset)) * strength, near_eye);
	float noise = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	return cut > noise + 0.02;
}
