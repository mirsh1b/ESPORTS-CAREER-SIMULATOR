shader_type canvas_item;
render_mode unshaded;

// A static grain pass over the decorative art only, never the text or controls.
// No time input, animation or post-process viewport.
float grain(vec2 xy) {
	return fract(52.982 * fract(dot(xy, vec2(.06711056,.00583715)))) - .5;
}

void fragment() {
	// Remap the original warm vector art to cobalt shadows, mint floodlights
	// and almost-white highlights. Keep the text column free of bright details.
	vec3 source = texture(TEXTURE, UV).rgb;
	float light = dot(source, vec3(.51,.36,.13));
	vec3 ink = vec3(.035,.055,.098);
	vec3 art = mix(vec3(.016,.03,.063),vec3(.16,.38,.84),smoothstep(.045,.6,light));
	art = mix(art,vec3(.23,.96,.8),smoothstep(.55,.78,light));
	art = mix(art,vec3(.94,1.,1.),smoothstep(.77,1.,light));
	float slope = UV.x + UV.y*.095;
	float fade = smoothstep(.346,.60,slope);
	float band = step(.485,slope) - step(.506,slope);
	ink += vec3(.013,.029,.048) * smoothstep(.1,.45,UV.x);
	art += grain(FRAGCOORD.xy) * (.012 + .05 * light);
	art *= (1.0 - .28 * smoothstep(.8,1.08,UV.x));
	COLOR = vec4(mix(ink, art, fade) + band*vec3(.006,.026,.045), 1.0);
}

