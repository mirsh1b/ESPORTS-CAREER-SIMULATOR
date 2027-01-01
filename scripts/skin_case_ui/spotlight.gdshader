shader_type canvas_item;

uniform vec4 tint : source_color;
void fragment() {
	vec2 p = UV - vec2(0.5, 0.55);
	float halo = pow(max(0.0, 1.0 - length(p * vec2(1.7, 1.45))), 2.0);
	float stripe = smoothstep(0.91, 0.99, fract((UV.x + UV.y * 0.28) * 18.0));
	float fade = smoothstep(0.0, 0.20, UV.y) * smoothstep(0.0, 0.20, 1.0 - UV.y);
	COLOR = vec4(tint.rgb, (0.32 * halo + 0.05 * stripe) * fade);
}
