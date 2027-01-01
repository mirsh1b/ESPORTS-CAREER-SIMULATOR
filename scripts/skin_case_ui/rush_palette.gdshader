shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint : source_color;

void fragment() {
	// Preserve the neutral metal and foam. Map the orange paint and hot LEDs separately.
	float warmth = max(0.0, COLOR.r - COLOR.b);
	float hot = smoothstep(.38,.93,COLOR.g) * smoothstep(.25,.65,warmth);
	COLOR.rgb = vec3(COLOR.b) + warmth * mix(tint.rgb, vec3(1.0), hot*.85);
}
