shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
void fragment() {
	vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float grazing = pow(1. - abs(dot(VIEW, NORMAL)), 3.);
	float edge = min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float bevel = 1. - smoothstep(.001,.008,edge);
	float streak = UV.x + .46*UV.y + .16*r.x;
	float soft = smoothstep(.04,.44,streak)*(1.-smoothstep(.44,.49,streak));
	float thin = 1. - smoothstep(.002,.014,abs(streak-.514));
	ALBEDO = mix(vec3(.016,.022,.032),vec3(.62,.76,.87),clamp(.19*soft+.14*thin+bevel*.55+grazing,0.,1.));
	// Polished clear glass with a cool, thicker edge and a soft reflection.
	ALBEDO += vec3(.16,.29,.34)*bevel;
	ALPHA = .048 + .089*soft + .043*thin + .26*bevel + .32*grazing;
}
