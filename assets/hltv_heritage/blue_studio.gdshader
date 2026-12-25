shader_type canvas_item;

// Fixed photographic grade matched to the approved dark-blue editorial artwork.
// Work on the color of this TextureRect only. Keep its alpha (including the badge shadow).
void fragment() {
	vec4 pixel = COLOR;
	vec3 blue = vec3(
		dot(pixel.rgb, vec3(0.2611, 0.4769, 0.1411)) - 0.0093,
		dot(pixel.rgb, vec3(0.2174, 0.5968, 0.1872)) + 0.0313,
		dot(pixel.rgb, vec3(0.2881, 0.5963, 0.3185)) + 0.0886
	);
	COLOR = vec4(clamp(blue, 0.0, 1.0), pixel.a);
}
