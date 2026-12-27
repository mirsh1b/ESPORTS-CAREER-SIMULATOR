shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float drift;
uniform float night;
varying float offset;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float noise(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void vertex() {
	// All vertices of a plume have the same depth in the roof batch.
	offset = VERTEX.z;
}

void fragment() {
	float t = drift*.38+offset;
	float h = 1.-UV.y;
	float center = .25+.48*h*h+.058*h*sin(8.*h-t);
	vec2 p = vec2(UV.x*6.-t*.56,h*4.-t);
	float vapor = noise(p)*.65 + noise(p*2.7)*.25 + noise(p*6.)*.1;
	float x = (UV.x-center+(.46-vapor)*.22*h)/(.042+.23*h);
	float body = exp(-x*x*1.6)*(1.-smoothstep(.04,1.,h));
	ALBEDO = mix(vec3(1.,.945,.84),vec3(.29,.34,.51),night);
	ALPHA = body*(.18+.58*vapor)*smoothstep(.0,.027,h);
}
