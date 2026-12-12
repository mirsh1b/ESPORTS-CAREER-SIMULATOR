shader_type canvas_item;
render_mode unshaded;

// A static grain pass over the decorative art only, never the text or controls.
// No time input, animation or post-process viewport.
float grain(vec2 xy) {
	return fract(52.982 * fract(dot(xy, vec2(.06711056,.00583715)))) - .5;
}

void fragment() {
	vec3 art = texture(TEXTURE, UV).rgb;
	vec3 ink = vec3(.0431,.051,.071);
	float fade = smoothstep(.29,.49,UV.x);
	float lights = smoothstep(.075,.35,art.r);
	art += grain(FRAGCOORD.xy) * (.009 + .058 * lights);
	art *= (1.0 - .28 * smoothstep(.8,1.08,UV.x));
	COLOR = vec4(mix(ink, art, fade), 1.0);
}

