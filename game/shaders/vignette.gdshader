shader_type canvas_item;
render_mode unshaded;
uniform float danger = 0.0;
uniform float hit = 0.0;
void fragment(){
 vec2 p=UV*2.0-1.0;
 float edge=smoothstep(0.55,1.45,length(p*vec2(0.85,1.0)));
 float alarm=max(danger*(0.7+0.3*sin(TIME*7.0))*0.7,hit);
 COLOR=vec4(mix(vec3(0.01,0.04,0.03),vec3(0.75,0.03,0.02),alarm),edge*(0.4+alarm*0.45));
}
