shader_type canvas_item;
render_mode unshaded;

// A static studio light shared by all cards of the same grade.
uniform vec4 accent : source_color;
uniform float radius = 13.0;

void fragment() {
	vec2 uv = UV;
	vec2 pixel = max(fwidth(uv), vec2(0.00001));
	vec2 size = 1.0 / pixel;
	vec2 p = (uv - vec2(.50, .55)) * vec2(.93, 1.20);
	float light = exp(-dot(p,p) * 5.8);
	float beam = uv.x + uv.y * .48;
	float rim = exp(-abs(beam - .60) * 6.0);
	float stripe = smoothstep(.83, .84, beam) - smoothstep(.99, 1.0, beam);
	float edge = smoothstep(.15,.55,abs(uv.x - .50));
	vec2 dots = fract((uv - .5) * size / 6.0) - .5;
	float grain = (1.0 - smoothstep(.04, .20, length(dots))) * edge;
	vec3 rgb = vec3(.068,.081,.099) + vec3(.066,.077,.089) * (1.0-uv.y);
	rgb += mix(accent.rgb,vec3(.69,.75,.83),.25) * (.181 * light + .039 * rim);
	rgb += .012 * stripe + .064 * grain;
	// Dissolve the stage into the card body without tinting the text.
	float opacity = 1.0 - smoothstep(.70,1.0,uv.y);
	vec2 corner = abs(uv - .5) * size - .5 * size + radius;
	float mask = 1.0 - smoothstep(radius - 1.0, radius, length(max(corner,vec2(0.0))));
	COLOR = vec4(rgb, mask * opacity);
}
