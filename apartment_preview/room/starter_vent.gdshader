shader_type spatial;

// A stamped steel sheet over a recessed diffuser. Filter the perforations
// to their mean coverage once the projected holes become subpixel.
uniform float circuit = 0.0;

void fragment() {
	vec2 pitch = UV * vec2(89.0, 16.0);
	vec2 footprint = fwidth(pitch);
	pitch.x += mod(floor(pitch.y), 2.0) * 0.5;
	vec2 cell = fract(pitch) - .5;
	float r = length(cell);
	float blur = clamp(max(footprint.x, footprint.y) * .46, .025, .32);
	float holes = 1.0 - smoothstep(.33 - blur, .33 + blur, r);
	float lod = smoothstep(.3, 1.0, max(footprint.x, footprint.y));
	holes = mix(holes, .342, lod);
	float edge = (1.0 - lod) * smoothstep(.29, .35, r) * (1.0 - smoothstep(.35, .43, r));
	float strip = 1.0 - smoothstep(.04, .52, abs(UV.y - .48));
	float light = .12 + .76 * exp(-pow(abs(UV.x-.17)*5.5, 2.)) + .43 * exp(-pow(abs(UV.x-.71)*6.,2.));
	float falloff = smoothstep(.0, .12, UV.x) * (1.0 - smoothstep(.86, 1., UV.x));
	ALBEDO = vec3(.022, .024, .031) * (1.0 - .88 * holes + edge * (1.0 + cell.y));
	METALLIC = .52;
	ROUGHNESS = .47;
	EMISSION = circuit * vec3(.085, .003, .001) * (.29 + .67 * holes) * strip * falloff * light;
}
