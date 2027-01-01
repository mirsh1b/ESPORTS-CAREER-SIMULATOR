shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint : source_color;
uniform bool banner = false;
uniform float center = 0.5;
uniform float radius = 12.0;

// Fixed-size halftone and diagonal accents, with a soft pool of light behind the product.
void fragment() {
	vec2 size = 1.0 / max(fwidth(UV), vec2(.0001));
	vec2 p = (UV - vec2(center,.50)) * vec2(banner ? 3.65 : 1.25, 1.12);
	float halo = exp(-dot(p,p) * 4.8);
	float beam = p.x + p.y * .38;
	float facets = step(.06,beam) - step(.32,beam) + step(-.46,beam) - step(-.42,beam);
	float line = 1.0 - smoothstep(.001,.008,abs(beam - .36));
	vec2 halftone = fract(UV * size / 7.0) - .5;
	float dots = 1.0 - smoothstep(.055,.19,length(halftone));
	float falloff = exp(-p.x*p.x*2.7);
	float pattern = (.055 * facets + .095 * line + .095 * dots * smoothstep(.1,.45,abs(p.x)));
	if (banner) pattern *= 1.0 - smoothstep(.28,.65,abs(p.x));
	float glow = (.43 * halo + .095 * falloff + pattern) * (banner ? 1.0 : .86);
	vec2 edge = abs(UV - .5) * size - .5 * size + radius;
	float mask = 1.0 - smoothstep(radius-1.0,radius,length(max(edge,vec2(0))));
	if (!banner) mask *= 1.0 - smoothstep(.66,1.0,UV.y);
	COLOR = vec4(tint.rgb,glow*mask*COLOR.a);
}
