shader_type spatial;
render_mode cull_disabled;
uniform vec4 base_color : source_color;
uniform vec4 toast : source_color;
uniform float grain = 1.0;
uniform float matte = 0.6;
varying vec3 local;

float hash(vec3 p) {
	p=fract(p*vec3(.1031,.11369,.13787));
	p+=dot(p,p.yzx+19.19);
	return fract((p.x+p.y)*p.z);
}
float noise3(vec3 p) {
	vec3 i=floor(p);
	vec3 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),
		mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),
		mix(hash(i+vec3(0,1,1)),hash(i+1.0),f.x),f.y),f.z);
}
void vertex() {local=VERTEX;}
void fragment() {
	vec3 p=local*grain;
	float fleck=noise3(p*760.0);
	float crust=noise3(p*138.0)*.56+noise3(p*48.0)*.24+fleck*.2;
	ALBEDO=mix(base_color.rgb,toast.rgb,smoothstep(.22,.80,crust))*(.84+.24*fleck);
	ROUGHNESS=clamp(matte+.15*(fleck-.5),.18,.98);
	NORMAL=normalize(NORMAL+.075*vec3(dFdx(fleck),dFdy(fleck),0.0));
}
