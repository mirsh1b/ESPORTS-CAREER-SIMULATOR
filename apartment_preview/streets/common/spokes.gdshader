shader_type spatial;
uniform vec2 hub;
uniform vec3 metal : source_color = vec3(.72,.76,.81);

void vertex() {
	// Wheel travel follows the actual lane displacement in either direction.
	// Only the spokes rotate. Brakes are fixed to the suspension.
	float distance_m = MODEL_MATRIX[3].x*sign(MODEL_MATRIX[0].x);
	float a = -distance_m/hub.y;
	mat2 roll = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
	vec2 centre = vec2(sign(VERTEX.x)*hub.x,hub.y);
	VERTEX.xy = centre + roll*(VERTEX.xy-centre);
	NORMAL.xy = roll*NORMAL.xy;
}

void fragment() {
	ALBEDO = metal;
	EMISSION = vec3(.09,.12,.17)*pow(1.-abs(dot(NORMAL,VIEW)),3.);
	METALLIC = .55;
	ROUGHNESS = .25;
}
