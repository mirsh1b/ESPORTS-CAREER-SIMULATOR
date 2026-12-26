shader_type canvas_item;
render_mode unshaded;

// The three cases in case_art.webp share a dark, opaque backdrop.
// Keep the body opaque, including the black latches and the lower corners.
void fragment() {
	vec2 p = vec2(fract(UV.x * 3.0), UV.y) - vec2(.5);
	float top = max(-p.y - .30, -p.y + .27 * abs(p.x + .05) - .316);
	float base = max(p.y - .32, max(p.y - .175*p.x - .317, p.y + .40*p.x - .413));
	float side = abs(p.x) + .04 * p.y - .439;
	float outline = max(side, max(top, base));
	float body = 1.0 - smoothstep(-.022, .048, outline);
	float detail = smoothstep(.09,.24,max(max(COLOR.r,COLOR.g),COLOR.b));
	float edge = 1.0 - smoothstep(.448,.497,abs(p.x));
	COLOR.a *= max(body,detail) * edge;
}
