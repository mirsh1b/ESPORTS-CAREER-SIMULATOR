shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Linear data. RG stores signed grain slopes, B stores the height of the
// embossed grain. Raised islands become smoother than the little valleys.
uniform sampler2D hide : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

float scuff(vec3 p, vec3 center, vec3 radius) {
	vec3 v = (p-center)/radius;
	return max(0.,1.-dot(v,v));
}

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
	// Abrasion strips the vinyl at the shoulder seams and front edge.
	vec3 p = local_point;
	float rub = max(scuff(p,vec3(-.193,.892,.155),vec3(.045,.087,.076)),
		scuff(p,vec3(.214,.948,.157),vec3(.038,.052,.054)));
	rub = max(rub,scuff(p,vec3(-.117,.455,-.207),vec3(.092,.044,.035)));
	rub = max(rub,scuff(p,vec3(.184,.493,-.145),vec3(.029,.049,.074)));
	rub = max(rub,scuff(p,vec3(.079,1.191,.264),vec3(.049,.016,.045)));
	float chip = rub + (micro.b-.5)*.8 + (folds.b-.5)*1.1 + (worn-.5)*.74;
	float backing = smoothstep(.85,1.02,chip) * smoothstep(.05,.46,rub);
	ALBEDO = mix(ALBEDO,vec3(.26,.193,.137)*(.4+micro.b),backing);
	ALBEDO += vec3(.034,.026,.023)*rub;
	ROUGHNESS = mix(ROUGHNESS,.93,backing);
	SPECULAR = mix(.32, .245, dye);
}
