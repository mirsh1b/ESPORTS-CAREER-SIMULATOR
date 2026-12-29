shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D city : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 pigment : source_color;
uniform bool stripes = false;
uniform bool glass = false;
uniform float dusk = 0.0;
varying vec3 world;
varying vec3 panel;

void vertex() {
	panel = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// Only the pressed body shell carries UV in metres. Painted trim uses 0..1.
	float line = abs(abs(UV.y)-.099);
	float aa = max(.001,fwidth(line)*.6);
	float graphite = (stripes && UV.x>1.18) ? 1.-smoothstep(.059-aa,.059+aa,line) : 0.;
	vec3 coat = mix(pigment,vec3(.008,.013,.022),graphite);
	vec3 n = normalize(NORMAL);
	if (dot(n, VIEW) < 0.) n = -n;
	NORMAL = n;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	// A shallow convex reflection over the windscreen, side panes and bonnet.
	vec3 bend = vec3(panel.x*.046, panel.y*.22-.2, panel.z*.084);
	ray = normalize(ray + mat3(MODEL_MATRIX)*bend*(glass ? 1. : .45));
	// A moving reflection of the opposite block. Derivatives stay continuous
	// at the angular seam and the horizon dissolves into the winter sky.
	vec2 uv = vec2(atan(ray.x,ray.z+.00001)*.63662, .83-ray.y*1.16) + world.xy*vec2(.042,.083);
	vec3 windows = textureLod(city, uv, glass ? 1.64 : 2.8).rgb;
	vec3 overcast = mix(vec3(.48,.62,.76),vec3(.11,.23,.42),max(ray.y,0.));
	float skyline = .52+.08*sin(uv.x*13.)+.04*cos(uv.x*39.);
	vec3 env = mix(windows*.85,overcast,smoothstep(skyline-.055,skyline+.055,ray.y));
	// Soft streak of open sky reflected between the winter buildings.
	float sky = exp(-abs(ray.y-.64+.09*ray.x)*13.);
	env += vec3(.6,.79,1.)*sky;
	env *= mix(vec3(1.),vec3(.19,.24,.39),dusk)*smoothstep(-.4,.11,ray.y);
	float fresnel = pow(1.-clamp(dot(n,VIEW),0.,1.),4.);
	float elevation = (mat3(INV_VIEW_MATRIX)*n).y;
	float shade = mix(.36,1.,smoothstep(.15,.91,panel.y));
	ALBEDO = coat*shade*(.79+.21*elevation);
	METALLIC = glass ? .18 : .38;
	ROUGHNESS = glass ? .15 : .235;
	SPECULAR = .26;
	// Warm pools from the lamp row slide along the doors and roof as the
	// vehicle passes. The distant row is reflected in the side glazing.
	float street = -world.z;
	float interval = street > 46. ? 18. : (street > 24. ? 7.9 : 12.);
	float offset = street > 46. ? (street > 59. ? 3.95 : 6.95) : (street > 24. ? 4.85 : 9.37);
	float nearest = mod(world.x-offset+.5*interval,interval)-.5*interval;
	vec3 gold = vec3(1.,.51,.19)*dusk;
	float fill = exp(-nearest*nearest*.064);
	float stripe = exp(-abs(nearest-4.1*ray.x)*2.1)*smoothstep(-.1,.45,ray.y);
	EMISSION = gold*(coat*(.047+.45*fill)+(.022+.24*stripe)*max(0.,elevation+.15));
	float edge = smoothstep(.18,.83,elevation);
	EMISSION += env*((glass ? .18 : .087)+.52*fresnel);
	EMISSION += gold*stripe*(.065+.085*edge);
	if (!glass) {
		// Clear lacquer over a darker base coat along the sills.
		EMISSION += coat*env*(.16+.42*edge);
		EMISSION += vec3(.53,.71,.95)*(.105+.17*dusk)*exp(-abs(elevation-.37)*9.)*shade;
	}
}
