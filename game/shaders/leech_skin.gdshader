shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 body: source_color = vec4(0.95, 0.3, 0.45, 1.0);
uniform float gold = 0.0;
void fragment() {
 vec3 tone=mix(body.rgb,vec3(1.0,0.72,0.12),gold);
 float rib=0.5+0.5*sin(UV.x*120.0);
 float back=0.5+0.5*sin(UV.y*6.2831853);
 ALBEDO=mix(tone*0.3,tone,back)*(0.80+rib*0.20);
 ROUGHNESS=0.2+rib*0.055;
 SPECULAR=0.7;
 EMISSION=tone*(0.12+gold*0.5);
}
