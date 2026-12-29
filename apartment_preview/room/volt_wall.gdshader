shader_type spatial;
render_mode cull_back;
uniform float circuit = 0.0;

void fragment() {
	vec2 p = (UV - vec2(.5, 1.)) * vec2(1.84, -2.48);
	float x = p.x - (p.y-1.42)*1.24;
	float u = fract((x+.0875)/.175);
	float bevel = smoothstep(.0,.032,u)*(1.-smoothstep(.97,1.,u));
	float v = .027 + .059*pow(1.-u,2.);
	float grain = fract(52.982 * fract(dot(floor(p*860.),vec2(.067,.00584))));
	float ao = smoothstep(.60,.84,p.y)*(.75+.25*smoothstep(.03,.16,abs(p.x)));
	float feet = smoothstep(.0,.14,p.y);
	float section = .24+.76*smoothstep(.713,.763,p.y);
	float facet = .38+.62*bevel;
	ALBEDO = vec3(v,v,v*1.06) * facet * section * (.9+.18*grain) * feet;
	ROUGHNESS = .65;
	float dist = abs(u-.12);
	float channel = (1.-smoothstep(.060,.080,dist))*step(-.26,x)*step(x,.26);
	float wash = exp(-5.*dist)*step(-.26,x)*step(x,.26);
	float spill = exp(-5.*abs(x)) * (.5+.5*bevel);
	float backlight = exp(-length((p-vec2(0.,1.05))*vec2(3.2,5.)));
	float led = 1.95*channel+.27*wash+.036*spill+.12*backlight;
	led *= smoothstep(.79,.94,p.y) * (1.-smoothstep(.75,.80,abs(p.x)));
	EMISSION = vec3(.52,1.,.0003)*led*(1.+.085*sin(TIME*1.35+x*9.))*circuit + vec3(.005,.006,.008)*facet*ao;
}
