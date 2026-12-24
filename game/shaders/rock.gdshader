shader_type spatial;
#include "res://shaders/cutaway.gdshaderinc"
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 if(cut_away(VERTEX,VIEW_MATRIX,FRAGCOORD.xy,1.0)) discard;
 float n=fract(sin(dot(floor(p*120.0),vec3(12.9,78.2,45.1)))*43758.5);
 float patches=0.5+0.5*sin(p.x*7.0+sin(p.z*9.0)*1.5)*sin(p.z*6.0+p.y*11.0);
 ALBEDO=mix(vec3(0.17,0.18,0.16),vec3(0.11,0.20,0.07),patches)*(0.9+n*0.2);
 ROUGHNESS=0.4+n*0.25;
}
