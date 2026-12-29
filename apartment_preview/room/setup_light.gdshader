shader_type spatial;
render_mode unshaded, cull_back;
uniform float circuit = 0.0;
void fragment() {
	vec3 lime = vec3(.57, 1., .0003);
	ALBEDO = mix(vec3(.026), lime, circuit);
	EMISSION = lime * 0.65 * circuit;
}
