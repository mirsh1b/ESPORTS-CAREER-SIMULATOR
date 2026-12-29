shader_type spatial;
render_mode unshaded, cull_back;

// The curved screen is a strip mesh with continuous UVs. Draw at native
// resolution so the fine contour lines stay sharp on every display.
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	vec3 sky = mix(vec3(.016,.038,.127), vec3(.047,.018,.116), p.x);
	vec3 rgb = sky;
	for (int j=0; j<5; j++) {
		float k = float(j);
		float y = .68 - k*.104 + .148*sin(p.x*5.25+k*.73) - .08*cos(8.*p.x-k*.43);
		float d = p.y-y;
		vec3 hue = mix(vec3(.016,.81,1.),vec3(.62,.092,1.),smoothstep(.0,1.3,p.x+.107*k));
		float stripe = .16+.25*pow(.5+.5*cos(d*128.),6.);
		rgb = mix(rgb,sky*.42+hue*stripe*exp(7.*min(d,0.)),1.-smoothstep(-.003,.003,d));
		rgb += hue*(.69*exp(-abs(d)*95.)+.12*exp(-abs(d)*16.));
	}
	ALBEDO=rgb;
}
