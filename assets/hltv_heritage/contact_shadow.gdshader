shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
void fragment() {
	float radius = length((UV - vec2(0.50,0.50)) * vec2(1.04,0.96));
	ALBEDO = vec3(0.012,0.010,0.014);
	ALPHA = 0.60 * (1.0 - smoothstep(0.28,0.50,radius));
}
