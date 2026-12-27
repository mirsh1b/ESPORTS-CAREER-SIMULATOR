shader_type canvas_item;
render_mode unshaded;

uniform vec2 extent;
uniform vec4 base : source_color = vec4(0.083, 0.095, 0.12, 1.0);
uniform float light_x;
uniform float intensity;
uniform bool banner;

void fragment() {
	vec2 p = UV * extent;
	vec2 q = abs(p - extent * 0.5) - extent * 0.5 + 9.0;
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 9.0;
	float aa = max(fwidth(edge), 0.5);
	vec3 metal = COLOR.rgb;

	// Anchor the light and angled metallic bands to the portrait.
	float center = banner ? extent.x - light_x : light_x;
	vec2 d = p - vec2(center, extent.y * 0.30);
	vec2 lamp = d / vec2(108.0, 105.0);
	float light = exp(-dot(lamp, lamp));
	float u = (banner ? -d.x : d.x) + 0.52 * d.y;
	float facet = smoothstep(-1.0, 0.5, u + 63.0) - smoothstep(-30.0, 9.0, u);
	float grooves = smoothstep(0.7, 1.0, cos(u * 1.2)) * smoothstep(45.0, 90.0, u);
	float foil = (0.25 + 0.16 * facet + 0.15 * grooves) * light;
	vec3 ink = mix(base.rgb, metal, intensity * (0.024 + foil));
	float rim = smoothstep(-1.0-aa, -1.0, edge);
	float glint = exp(-abs(d.x) / 88.0) * (1.0 - smoothstep(0.0, 2.5, p.y));
	ink = mix(ink, metal, rim * (0.12 + intensity * light * 0.36) + glint * 0.55);
	if (banner) {
		ink = mix(ink, base.rgb, smoothstep(0.68, 1.0, UV.y));
	}
	COLOR = vec4(ink, 1.0 - smoothstep(-aa, 0.0, edge));
}
