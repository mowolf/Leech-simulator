shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
void fragment() {
 float rib=0.5+0.5*sin(UV.x*440.0);
 float back=0.5+0.5*sin(UV.y*6.2831853);
 ALBEDO=mix(vec3(0.18,0.045,0.09),vec3(0.48,0.13,0.23),back)*(0.91+rib*0.09);
 ROUGHNESS=0.2+rib*0.055;
 SPECULAR=0.8;
}
