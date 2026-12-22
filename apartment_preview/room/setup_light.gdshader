shader_type spatial;
render_mode unshaded, cull_back;
uniform float circuit = 0.0;
varying vec3 location;

void vertex() {
	location = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// A single continuous wave across all powered strips, including the moving chair.
	float phase = dot(location, vec3(2.4, 3.6, -2.9)) + TIME * 0.88;
	vec3 rgb = 0.51 + 0.49 * cos(vec3(phase) + vec3(0.,2.094,4.189));
	rgb = mix(rgb*rgb,vec3(0.01,0.02,0.17),0.11);
	ALBEDO = mix(vec3(0.035), rgb, circuit);
	EMISSION = rgb * 1.6 * circuit;
}
