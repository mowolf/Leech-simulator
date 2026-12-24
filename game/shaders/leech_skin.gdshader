shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
void fragment() {
 float rib=0.5+0.5*sin(UV.x*120.0);
 float back=0.5+0.5*sin(UV.y*6.2831853);
 ALBEDO=mix(vec3(0.42,0.07,0.17),vec3(0.95,0.30,0.45),back)*(0.80+rib*0.20);
 ROUGHNESS=0.2+rib*0.055;
 SPECULAR=0.7;
 EMISSION=vec3(0.16,0.02,0.05);
}
