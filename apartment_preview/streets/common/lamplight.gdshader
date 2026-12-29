shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float intensity = 1.0;
uniform bool wet = false;
uniform bool bulb = false;

void fragment() {
	vec2 p = UV*2.-1.;
	float r = dot(p,p);
	float light = (.42*exp(-4.6*r)+.65*exp(-29.*r))*(1.-smoothstep(.58,1.,r));
	if (!bulb && !wet) {
		float grain = fract(52.982*fract(dot(floor(UV*vec2(117.,143.)),vec2(.06711,.00584))));
		light *= .82+.29*grain;
	}
	if (wet) {
		// Broken streaks across the wet wheel tracks.
		float ripples = fract(sin(floor(UV.y*81.)*37.81)*147.68);
		float shift = .21*(ripples-.5);
		float grain = fract(52.982*fract(dot(floor(UV*vec2(107.,223.)),vec2(.06711,.00584))));
		light *= (.1+2.55*ripples*exp(-abs(p.x+shift)*5.7))*(.36+1.26*grain);
	}
	ALBEDO = vec3(1.,.46,.13)*intensity;
	if (bulb) {
		ALBEDO = vec3(1.,.58,.22)*(.32+4.5*exp(-r*36.));
	}
	ALPHA = light;
}
