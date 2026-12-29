shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 local;
varying vec3 dye;
varying float textile;

void vertex() {
	local = VERTEX;
	dye = pow(max(COLOR.rgb,vec3(0.)),vec3(1.79));
	textile = COLOR.a;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (dot(n,VIEW)<0.) n=-n;
	NORMAL=n;
	// Small irregular folds follow each moving sleeve and trouser leg.
	// Filter the weave away at normal apartment viewing distances.
	float fade = 1.-smoothstep(.002,.012,length(fwidth(local)));
	float fold = sin(local.y*77.+local.x*19.+sin(local.z*31.+local.y*12.)*1.6);
	float rib = sin(690.*(local.x+.66*local.z)+27.*fold);
	float weft = sin(748.*local.y-7.*fold);
	float facing = clamp(dot(n,VIEW),0.,1.);
	float nap = pow(1.-facing,3.);
	float grain = .043*fold+.063*fade*(rib*.5+weft*.25+rib*weft);
	ALBEDO = dye*(1.+grain*textile);
	ROUGHNESS = mix(.55,.88,textile);
	SPECULAR = mix(.22,.13,textile);
	RIM = .22*textile;
	RIM_TINT = .58;
	EMISSION = dye*(.064+nap*.067*textile);
}
