shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform bool pedestrian = false;
void fragment() {
	vec2 p = abs(UV*2.-1.);
	float edge = length(max(p-vec2(.55,.45),vec2(0.))*vec2(2.12,1.58));
	ALBEDO = vec3(.004,.008,.017);
	if (pedestrian) edge = length(p);
	ALPHA = (pedestrian ? .49 : .92)*(1.-smoothstep(.06,1.,edge));
}
