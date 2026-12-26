shader_type canvas_item;
render_mode unshaded;

void fragment() {
	// Feather the edges of square account photos against the podium lighting.
	float x = smoothstep(0.0, 0.33, min(UV.x, 1.0 - UV.x));
	float y = smoothstep(0.0, 0.06, UV.y) * smoothstep(0.0, 0.15, 1.0 - UV.y);
	vec2 d = (UV - vec2(0.5, 0.48)) / vec2(0.54, 0.66);
	COLOR.a *= x * y * (1.0 - smoothstep(0.55, 1.0, dot(d, d)));
}
