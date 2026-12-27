shader_type canvas_item;
render_mode unshaded;

// Original image dimensions may change when the player selects another map.
uniform vec2 bounds = vec2(1.0);
uniform float radius = 9.0;
uniform int treatment : hint_enum("Map", "Lobby", "Account", "Player", "Backdrop") = 0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 ratio = bounds * TEXTURE_PIXEL_SIZE;
	vec2 scale = ratio / max(ratio.x, ratio.y);
	vec2 uv = (UV - 0.5) * scale + 0.5;
	vec3 ink = vec3(0.103, 0.106, 0.121);
	vec3 photo = texture(TEXTURE, uv).rgb;
	vec3 result = photo;
	if (treatment == 0) {
		// Keep the focal point bright and the label readable on every map.
		result = mix(photo, vec3(0.032, 0.037, 0.048), smoothstep(0.24, 1.04, UV.y) * 0.97);
	} else if (treatment == 1) {
		float window = smoothstep(0.02, 0.42, UV.x) * (1.0 - smoothstep(0.46, 0.76, UV.x));
		result = mix(ink, photo, 0.035 + window * (0.65 - UV.y * 0.24));
	} else if (treatment == 2) {
		float light = smoothstep(0.02, 0.98, UV.x) * (1.0 - smoothstep(0.32, 1.0, UV.y));
		result = mix(ink, photo, light * 0.8);
	} else if (treatment == 3) {
		// A muted, enlarged crop follows the actual player portrait.
		vec2 crop = (uv - vec2(0.70, 0.52)) * 0.88 + 0.5;
		vec3 crest = texture(TEXTURE, clamp(crop, 0.02, 0.98)).rgb;
		float glow = 1.0 - smoothstep(0.02, 0.66, distance(UV, vec2(0.48, 0.20)));
		result = mix(vec3(0.073, 0.081, 0.097), crest, 0.16 * (1.0 - UV.y)) + vec3(0.034, 0.058, 0.078) * glow;
	} else {
		float vignette = smoothstep(0.08, 0.68, length(UV - vec2(0.5, 0.25)));
		result = mix(vec3(0.052, 0.055, 0.066), photo, (0.19 - 0.15 * vignette) * (1.0 - UV.y * 0.86));
	}
	vec2 q = abs(UV - 0.5) * bounds - bounds * 0.5 + radius;
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float coverage = 1.0 - smoothstep(-1.0, 0.0, edge);
	COLOR = vec4(result, coverage) * tint;
}
