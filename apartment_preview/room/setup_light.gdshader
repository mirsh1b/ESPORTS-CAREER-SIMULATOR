shader_type spatial;
render_mode unshaded, cull_back;
uniform float circuit = 0.0;
void fragment() {
	vec3 light = mix(vec3(.39,.66,1.),vec3(.87,.41,1.),smoothstep(.0,1.,COLOR.r-COLOR.g+.5));
	ALBEDO = mix(vec3(.045),light,circuit);
	EMISSION = light * 1.28 * circuit;
}
