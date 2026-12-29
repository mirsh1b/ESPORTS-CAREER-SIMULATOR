shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Linear data. RG stores signed grain slopes, B stores the height of the
// embossed grain. Raised islands become smoother than the little valleys.
uniform sampler2D hide : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 micro = texture(hide, UV * 1.18).rgb;
	vec3 folds = texture(hide, UV * .22 + vec2(.37, .1)).rgb;
	float worn = texture(hide, UV * .043 + vec2(.11,.65)).b;
	float dye = smoothstep(.34, .60, COLOR.r);
	vec3 base = pow(max((COLOR.rgb + vec3(.055)) / 1.055,vec3(.001)), vec3(2.4));
	vec2 grain = clamp((micro.rg - .5) * .95 + (folds.rg - .5) * .23,vec2(-.42),vec2(.42));
	NORMAL_MAP = vec3(.5 + .5 * grain, 1.);
	NORMAL_MAP_DEPTH = 1.;
	ALBEDO = base * clamp(.99 + (micro.b-.5)*.46 + (folds.b-.5)*.17 + (worn-.5)*.09,.52,1.42);
	ROUGHNESS = clamp(.505 + .06*dye + (.51-micro.b)*.20 + (.49-folds.b)*.09 + (.5-worn)*.075,.44,.72);
	SPECULAR = mix(.32, .245, dye);
}
