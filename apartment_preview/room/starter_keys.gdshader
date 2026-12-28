shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Dark ABS, translucent legends and red spill at the bottom of the switches.
// Anisotropic filtering keeps the legends readable at glancing angles.
uniform sampler2D legends : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float circuit = 0.0;

void fragment() {
	vec3 ink = texture(legends, UV).rgb;
	float mask = smoothstep(0.095, 0.46, ink.g);
	vec3 black = vec3(0.014, 0.016, 0.023);
	vec3 legend = mix(vec3(0.48, 0.46, 0.43), vec3(0.24, 0.023, 0.02), circuit);
	ALBEDO = mix(black, legend, mask);
	ROUGHNESS = 0.68;
	SPECULAR = 0.24;
	EMISSION = circuit * mask * vec3(1.0, 0.045, 0.018);
}
