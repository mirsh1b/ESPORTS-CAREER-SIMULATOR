shader_type spatial;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 p = vec2(local.x+local.y,local.z)*202.;
	float a = mod(floor(p.x) + floor(p.y),4.);
	float f = fract(a<2.?p.x:p.y);
	float weave = sin(f*3.14159);
	float strength = 1.-smoothstep(.32,1.1,length(fwidth(p)));
	ALBEDO = vec3(.048,.05,.058)*mix(1.,.31+weave*(a<2.?1.6:.6),strength);
	METALLIC=.28;
	ROUGHNESS=.42;
}
