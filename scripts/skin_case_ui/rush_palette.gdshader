shader_type canvas_item;

// The red mask stores light intensity above the neutral metal highlights.
uniform vec4 tint : source_color;
void fragment() {
	COLOR.rgb = vec3(COLOR.g) + max(COLOR.r - COLOR.g, 0.0) * tint.rgb;
}
