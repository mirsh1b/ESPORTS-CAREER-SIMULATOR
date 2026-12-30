shader_type spatial;
render_mode cull_back, unshaded;
uniform float circuit = 0.0;
void fragment() {
	// Frosted silicone. The LED die is behind the lens, not the whole casing.
	vec3 tint = mix(vec3(.19,.46,.95),vec3(.64,.22,.93),smoothstep(-.24,.23,COLOR.r-COLOR.g));
	float facing = clamp(dot(NORMAL,VIEW),0.,1.);
	ALBEDO = mix(vec3(.044,.045,.054),tint * (.61 + .22*facing),circuit);
	EMISSION = tint*.20*circuit;
}
