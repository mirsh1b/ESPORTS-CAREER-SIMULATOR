shader_type spatial;
render_mode cull_back;
uniform float circuit = 0.0;

void fragment() {
	vec2 p = (UV - vec2(.5, 1.)) * vec2(1.84, -2.22);
	float x = p.x - (p.y-1.42)*1.24;
	float u = fract((x+.0875)/.175);
	float bevel = smoothstep(.0,.032,u)*(1.-smoothstep(.97,1.,u));
	float v = .023 + .068*pow(1.-u,2.);
	ALBEDO = vec3(v,v,v*1.04)*(.34+.66*bevel);
	ROUGHNESS = .65;
	float dist = abs(u-.12);
	float channel = (1.-smoothstep(.060,.080,dist))*step(-.26,x)*step(x,.26);
	float wash = exp(-7.*dist)*step(-.26,x)*step(x,.26);
	EMISSION = vec3(.56,1.,.0004) * (1.28*channel+.155*wash) * circuit;
}
