shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float circuit = 0.0;
varying float position;
void vertex() {
	position = VERTEX.z * .57 + VERTEX.y * .38 + VERTEX.x * .31;
}
void fragment() {
	// Slow continuous sweep. Vertex colours set the palette at each end.
	float t = .5 + .5 * sin(position * 5.2 + TIME * 1.18);
	vec3 rgb = mix(COLOR.rgb, COLOR.gbr, .26 * t);
	ALBEDO = mix(vec3(.016), rgb, circuit);
	EMISSION = rgb * (1.55 + t * 1.04) * circuit;
}
