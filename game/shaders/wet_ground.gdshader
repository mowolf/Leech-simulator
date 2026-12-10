shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 world_position;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
 vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){ world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
 vec2 p=world_position.xz;
 float grain=noise(p*36.0);
 float damp=noise(p*1.4)*0.65+noise(p*4.0)*0.35;
 float puddle=smoothstep(0.63,0.76,damp);
 ALBEDO=mix(mix(vec3(0.075,0.105,0.062),vec3(0.19,0.15,0.088),grain),vec3(0.035,0.075,0.07),puddle);
 ROUGHNESS=mix(0.85,0.12,puddle);
 SPECULAR=0.7;
 METALLIC=0.0;
}
