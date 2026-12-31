shader_type spatial;
render_mode cull_back;
uniform float circuit = 0.0;
uniform float shelf = 1.0;

// Local metres from the floor. Integrate the long diffusers on their receiving
// wall only. A narrow bright contact fades into a much wider, dimmer penumbra.
float spill(float distance_m, float radius) {
	float t = distance_m / radius;
	return 1.0 / (1.0 + t*t);
}
void fragment() {
	vec2 p = (UV - vec2(.5, 1.)) * vec2(1.84, -2.48);
	float grain = fract(52.982 * fract(dot(floor(p*860.),vec2(.067,.00584))));
	ALBEDO = vec3(.55,.54,.56) * (.974+.04*grain) * (.68+.32*smoothstep(.0,.32,p.y));
	ROUGHNESS = .83;
	vec3 rgb = mix(vec3(.067,.32,.94),vec3(.62,.085,.91),smoothstep(-.78,.57,p.x));
	float ends = 1.-smoothstep(.75,.876,abs(p.x));
	float rear = max(p.y-.758,0.);
	float base = max(p.y-.082,0.);
	float edge = (.34*spill(rear,.011)+.14*spill(rear,.10))*smoothstep(.747,.759,p.y);
	edge += (.19*spill(base,.013)+.097*spill(base,.109))*smoothstep(.073,.083,p.y);
	edge += .049*spill(p.y-.631,.22)*(1.-smoothstep(.67,.72,p.y));
	float halo=length(p-vec2(0.,1.134))-.343;
	edge+=1.36*spill(halo,.021)+.31*spill(halo,.082);
	ALBEDO*=1.-.52*spill(halo,.042);
	float left = 1.-smoothstep(.445,.567,abs(p.x+.316));
	float right = 1.-smoothstep(.225,.335,abs(p.x-.575));
	float led = left*(.135*spill(p.y-1.517,.083) + .048*spill(p.y-1.55,.235));
	led += .14*right*spill(p.y-2.104,.102);
	EMISSION = rgb*edge*circuit*ends + vec3(1.,.72,.51)*led*shelf;
}
