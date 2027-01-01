shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D hide : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool suede = false;
varying vec2 position_mm;

void vertex() {
	position_mm = VERTEX.xy * 1000.;
}

void fragment() {
	vec3 micro = texture(hide, UV*1.35).rgb;
	vec3 fold = texture(hide, UV*.25+vec2(.31,.18)).rgb;
	float nap = texture(hide, UV*.064).b;
	vec3 dye = pow((COLOR.rgb+.055)/1.055,vec3(2.4));
	vec2 slope = (micro.rg-.5)*.49+(fold.rg-.5)*.12;
	float light_panel = smoothstep(.44,.8,COLOR.r);
	float grazing = 1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	float scatter = pow(grazing,3.);
	float texture_mask = 1.+(micro.b-.5)*.28+(fold.b-.5)*.08;
	if (suede) {
		texture_mask += (nap-.5)*.21;
		slope *= .81;
		// Staggered vents in the lumbar insert, filtered before they
		// become smaller than a pixel in the apartment view.
		vec2 cell = position_mm / vec2(4.2, 3.6);
		float pixel = max(fwidth(cell.x), fwidth(cell.y));
		cell.x += .5 * mod(floor(cell.y), 2.);
		vec2 delta = fract(cell) - .5;
		float vent = (1.-smoothstep(.10,.24,length(delta))) * COLOR.a;
		vent *= 1.-smoothstep(.23,.54,pixel);
		texture_mask *= 1.-.82*vent;
		slope -= delta*vent*1.6;
	}
	ALBEDO = dye*texture_mask;
	NORMAL_MAP = vec3(.5+.5*slope,1.);
	ROUGHNESS = clamp((suede ? .78 : .49)+.09*(.5-micro.b)+.04*light_panel,.38,.89);
	SPECULAR = suede ? .245 : .36;
	RIM = suede ? .42 : .21;
	RIM_TINT = .65;
	// Soft diffuse return on dark side panels, without washing out ivory piping.
	vec3 return_light = vec3(.53,.58,.76)*(suede ? .032 : .019);
	EMISSION = (1.-.86*light_panel)*return_light*(.15+scatter)*texture_mask;
}
