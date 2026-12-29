shader_type spatial;
varying vec3 street;
void vertex() {
	street = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float grit(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment() {
	vec2 p = street.xz;
	float grain = grit(floor(p*17.));
	float track = abs(abs(p.x+8.66)-2.55);
	float rubber = 1.-smoothstep(.07,.38,abs(track-.81));
	float tunnel = smoothstep(-174.,-159.,p.y);
	float stone = mix(.056,.076,grain)*mix(.068,1.,tunnel);
	ALBEDO = vec3(.91,.935,1.04)*stone*(1.-rubber*.12);
	ROUGHNESS = .78-.27*rubber;
}
