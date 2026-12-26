shader_type canvas_item;
render_mode unshaded;

// Work in logical pixels so the light stays behind the portrait at any width.
uniform vec2 extent;
uniform vec4 base : source_color = vec4(0.083, 0.095, 0.12, 1.0);
uniform float light_x;
uniform float intensity;

void fragment() {
	vec2 p = UV * extent;
	vec2 q = abs(p - extent * 0.5) - extent * 0.5 + 9.0;
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 9.0;
	float aa = max(fwidth(edge), 0.5);
	vec3 metal = COLOR.rgb;
	vec2 d = (p - vec2(light_x, 0.16 * extent.y)) / vec2(138.0, 115.0);
	float light = exp(-dot(d,d));
	float slant = p.x - light_x + p.y * 0.52;
	float detail = 1.0 - smoothstep(0.6, 1.3, length(mod(p, 6.0) - 3.0));
	float dots = detail * smoothstep(38.0, 98.0, abs(slant));
	float slash = smoothstep(42.0, 44.0, slant) - smoothstep(64.0, 66.0, slant);
	float shine = 0.035 + light * (0.32 + slash * 0.10 + dots * 0.21);
	vec3 ink = mix(base.rgb, metal, intensity * shine);
	float rim = smoothstep(-1.0-aa, -1.0, edge);
	ink = mix(ink, metal, rim * (0.18 + intensity * light * 0.48));
	COLOR = vec4(ink, 1.0 - smoothstep(-aa, 0.0, edge));
}
