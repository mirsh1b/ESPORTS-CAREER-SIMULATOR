shader_type spatial;
render_mode cull_back;
uniform float circuit = 0.0;

void fragment() {
	vec2 p = (UV - vec2(.5, 1.)) * vec2(1.84, -2.48);
	float grain = fract(52.982 * fract(dot(floor(p*860.),vec2(.067,.00584))));
	ALBEDO = vec3(.68,.655,.705) * (.96+.06*grain) * (.67+.33*smoothstep(.0,.32,p.y));
	ROUGHNESS = .87;
	vec3 rgb = mix(vec3(.09,.42,1.),vec3(.75,.085,1.),smoothstep(-.78,.57,p.x));
	float edge = 1.-smoothstep(.79,.92,abs(p.x));
	float gap = abs(p.y-.762);
	float base = abs(p.y-.084);
	float led = .48*exp(-gap*13.) + 1.6*exp(-gap*136.);
	led += .23*exp(-base*6.)+.78*exp(-base*62.);
	led += .39*exp(-length((p-vec2(-.045,1.12))*vec2(2.6,5.)));
	float shelf = max(0.,1.534-p.y);
	float wash = step(p.y,1.534)*exp(-shelf*13.)*(1.-smoothstep(.48,.62,abs(p.x+.34)));
	EMISSION = (rgb*led + vec3(1.,.75,.59)*.66*wash)*circuit*edge;
}
