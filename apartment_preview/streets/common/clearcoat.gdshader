shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D city : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 pigment : source_color;
uniform bool glass = false;
uniform float dusk = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (dot(n, VIEW) < 0.) n = -n;
	NORMAL = n;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	// A moving reflection of the opposite block. Derivatives stay continuous
	// at the angular seam and the horizon dissolves into the winter sky.
	vec2 uv = vec2(atan(ray.x,ray.z)*.65, .71-ray.y*1.35) + world.xy*.029;
	vec3 windows = textureLod(city, uv, glass ? 1.65 : 3.15).rgb;
	vec3 overcast = mix(vec3(.48,.62,.76),vec3(.11,.23,.42),max(ray.y,0.));
	vec3 env = mix(windows*.68,overcast,smoothstep(.35,.47,ray.y));
	env *= mix(vec3(1.),vec3(.19,.24,.39),dusk)*smoothstep(-.4,.11,ray.y);
	float fresnel = pow(1.-clamp(dot(n,VIEW),0.,1.),4.);
	float elevation = (mat3(INV_VIEW_MATRIX)*n).y;
	ALBEDO = pigment*(.78+.22*elevation);
	METALLIC = glass ? .18 : .38;
	ROUGHNESS = glass ? .24 : .31;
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
	EMISSION = gold*(pigment*(.047+.45*fill)+(.022+.24*stripe)*max(0.,elevation+.15));
	EMISSION += env*((glass ? .29 : .064)+.37*fresnel);
}
