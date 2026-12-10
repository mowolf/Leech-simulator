shader_type canvas_item;
render_mode unshaded;
uniform float danger = 0.0;
void fragment(){
 vec2 p=UV*2.0-1.0;
 float edge=smoothstep(0.3,1.25,length(p*vec2(0.8,1.0)));
 vec3 color=mix(vec3(0.015,0.035,0.035),vec3(0.24,0.025,0.018),danger);
 COLOR=vec4(color,edge*(0.5+danger*0.18));
}
