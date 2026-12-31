shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Dark ABS, translucent legends and red spill at the bottom of the switches.
// Anisotropic filtering keeps the legends readable at glancing angles.
uniform sampler2D legends : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float circuit = 0.0;

void fragment() {
	vec3 ink = texture(legends, UV).rgb;
	float mask = smoothstep(0.095, 0.46, ink.g);
	// Replacement WASD caps have a smoother, oxblood finish.
	float changed = step(.12, COLOR.r - COLOR.g);
	vec3 shell = mix(vec3(0.014, 0.016, 0.023), vec3(.24,.018,.019), changed);
	vec3 legend = mix(vec3(0.48, 0.46, 0.43), vec3(0.24, 0.023, 0.02), circuit);
	ALBEDO = mix(shell, legend, mask);
	ROUGHNESS = mix(.68, .43, changed);
	SPECULAR = 0.24;
	EMISSION = circuit * mask * vec3(1.0, 0.045, 0.018);
}
