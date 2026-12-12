shader_type spatial;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 float grain=sin(p.x*91.0+sin(p.y*4.0)*2.0)*sin(p.z*83.0+p.y*0.7);
 float moss=smoothstep(0.1,0.8,sin(p.x*2.7+p.z)*0.4+0.5-p.y*0.055);
 ALBEDO=mix(vec3(0.16,0.115,0.075)*(0.8+grain*0.22),vec3(0.09,0.20,0.075),moss*0.8);
 ROUGHNESS=0.78;
}
