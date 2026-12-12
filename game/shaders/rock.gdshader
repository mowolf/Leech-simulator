shader_type spatial;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 float n=fract(sin(dot(floor(p*35.0),vec3(12.9,78.2,45.1)))*43758.5);
 ALBEDO=mix(vec3(0.10,0.13,0.12),vec3(0.25,0.29,0.22),n);
 ROUGHNESS=0.4+n*0.25;
}
