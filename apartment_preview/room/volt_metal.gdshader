shader_type spatial;
// Narrow, view-dependent highlights from the trophy cabinet's diffusers.
// The dark bands between the tall lights keep curved metal readable at room scale.
void fragment() {
	vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float a = atan(r.x, r.z);
	float blur = min(.3, length(fwidth(r)) * .42);
	float row = abs(sin(a * 2.5 + .21));
	float soft = 1. - smoothstep(.02, .54 + blur, row);
	float strip = 1. - smoothstep(.035, .12 + blur, row);
	float horizon = 1. - smoothstep(.02, .15 + blur, abs(r.y - .26));
	vec3 tint = pow(COLOR.rgb,vec3(1.48));
	ALBEDO = tint * .74;
	METALLIC = .86;
	ROUGHNESS = .205;
	EMISSION = tint * (.021 + (.29 * soft + .55 * strip) * (.58 + .42*r.y) + .17 * horizon)
		+ vec3(1.,.87,.57) * strip * .037;
}
