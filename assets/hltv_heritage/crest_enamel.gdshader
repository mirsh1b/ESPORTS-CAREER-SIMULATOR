shader_type canvas_item;
// The live crest is still the supplied transparent mark. Relief is purely cosmetic.
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * 1.4;
	float edge = texture(TEXTURE, UV + px).a - texture(TEXTURE, UV - px).a;
	float highlight = 0.08 * (1.0 - UV.y) + 0.09 * edge;
	vec3 metal = mix(base.rgb, vec3(dot(base.rgb, vec3(.299,.587,.114))), .20);
	COLOR = vec4(clamp(metal * .90 + highlight, 0.0, 1.0), base.a);
}
