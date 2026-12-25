shader_type canvas_item;
uniform bool gallery = false;

// Fixed photographic grade matched to the approved dark-blue editorial artwork.
// Work on the color of this TextureRect only. Keep its alpha (including the badge shadow).
void fragment() {
	vec4 pixel = COLOR;
	vec3 blue = vec3(
		dot(pixel.rgb, vec3(0.2611, 0.4769, 0.1411)) - 0.0093,
		dot(pixel.rgb, vec3(0.2174, 0.5968, 0.1872)) + 0.0313,
		dot(pixel.rgb, vec3(0.2881, 0.5963, 0.3185)) + 0.0886
	);
	if (gallery) {
		// Caption contrast matches the vignette of the approved exhibition photograph.
		// Tint the set, never the independently rendered mesh in front of it.
		float top = 0.56 * (1.0 - clamp(UV.y / 0.13, 0.0, 1.0));
		float foot = 0.92 * clamp((UV.y - 0.78) / 0.22, 0.0, 1.0);
		blue = mix(blue, vec3(0.0314, 0.0784, 0.1490), top);
		blue = mix(blue, vec3(0.0627, 0.1216, 0.2000), foot);
	}
	COLOR = vec4(clamp(blue, 0.0, 1.0), pixel.a);
}
