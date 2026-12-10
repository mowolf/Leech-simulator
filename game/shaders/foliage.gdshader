shader_type spatial;
render_mode cull_disabled;
uniform vec4 leaf_color: source_color = vec4(0.1,0.3,0.15,1.0);
varying float height;
void vertex(){
 height=UV.y;
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX.x+=sin(TIME*1.8+world.x*1.2+world.z)*0.055*UV.y;
 VERTEX.z+=sin(TIME*1.1+world.z*0.9)*0.035*UV.y;
}
void fragment(){
 float vein=pow(1.0-abs(UV.x-0.5)*2.0,12.0);
 ALBEDO=leaf_color.rgb*mix(0.5,1.25,height)+vec3(0.02,0.045,0.008)*vein;
 ROUGHNESS=0.42;
 SPECULAR=0.55;
 BACKLIGHT=leaf_color.rgb*0.18;
}
