shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform int surface = 0;
varying vec3 site;
varying vec3 up;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = mix(pow((base + 0.055) / 1.055, vec3(2.4)), base / 12.92, lessThanEqual(base,vec3(0.04045)));
	}
	vec2 uv = abs(up.y) > 0.68 ? site.xz : (abs(up.x) > 0.74 ? site.zy : site.xy);
	if (surface == 2) uv *= vec2(0.5,2.75);
	float w = texture(grain, uv * 0.195).r;
	float p = texture(grain, uv * 1.056).r;
	float g = texture(grain, uv * 4.438).r;
	float fleck = 1.0 - smoothstep(0.12,0.27,p*0.65+w*0.35);
	float lint = smoothstep(0.69,0.87,w+0.32*g-0.24*p);
	vec3 dusty = mix(base * (0.674+0.38*w+0.222*p+0.081*g-fleck*0.25),vec3(0.59,0.531,0.409),lint*0.276);
	float low = (1.0-smoothstep(0.025,0.36+0.148*w,site.y))*(1.0-max(up.y,0.0));
	dusty *= 1.0-0.307*low;
	if (site.y < 0.025 && up.y>0.94) {
		vec2 stones = site.xz*vec2(0.78,1.08);
		stones.x += mod(floor(stones.y),2.0)*0.5;
		vec2 edge = abs(fract(stones)-0.5);
		float joint = smoothstep(0.491,0.5,max(edge.x,edge.y))*(1.0-smoothstep(6.7,22.0,length(VERTEX)));
		dusty *= 0.836+0.117*w-0.265*joint;
	}
	ALBEDO = dusty;
	ROUGHNESS = surface==1 ? 0.51 : 0.85;
	METALLIC = surface==1 ? 0.157 : 0.0;
	SPECULAR = surface==1 ? 0.31 : 0.177;
}
