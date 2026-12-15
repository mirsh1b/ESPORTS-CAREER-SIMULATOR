shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform int finish = 0;
varying vec3 world_pos;
varying float top;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

// Vertex paint and the artist's dust/haze swatches are all authored in sRGB.
vec3 paint_color(vec3 base) {
	if (!OUTPUT_IS_SRGB) {
		return mix(pow((base + 0.055) / 1.055, vec3(2.4)), base / 12.92, lessThanEqual(base, vec3(0.04045)));
	}
	return base;
}

void fragment() {
	vec3 base = paint_color(COLOR.rgb);
	if (finish == 0) {
		float dye = texture(grain, UV * vec2(0.83, 1.4)).r;
		float yarn = texture(grain, UV * vec2(2.9, 6.9)).r;
		float fold = (1.0 - smoothstep(0.021, 0.090, abs(fract(4.0 * UV.y + dye * 0.52) - 0.5)));
		ALBEDO = base * (0.59 + 0.45 * dye + 0.41 * yarn - 0.057 * fold);
		float seam = smoothstep(0.944, 0.984, abs(fract(2.0*UV.x) - 0.5)*2.0);
		ALBEDO *= 1.0 - 0.074 * seam;
		ROUGHNESS = 0.78;
		SPECULAR = 0.24;
	} else {
		vec2 domain = finish == 2 ? UV * vec2(0.45, 2.9) : UV;
		float weather = texture(grain, domain * 0.30).r;
		float cut = texture(grain, domain * 1.36).r;
		float porous = texture(grain, domain * 4.93).r;
		float patina = 0.702 + 0.33 * weather + 0.18 * cut + 0.085 * porous;
		float chip = 1.0 - smoothstep(0.14, 0.29, 0.63 * cut + 0.37 * porous);
		float dust = smoothstep(0.76, 0.87, weather - 0.14 + 0.28 * cut);
		ALBEDO = mix(base * (patina - chip * 0.27), paint_color(vec3(0.55,0.43,0.30)), dust * 0.5);
		float stain = (1.0 - smoothstep(0.0, 0.31 + weather * 0.20, world_pos.y)) * (1.0 - max(0.0,top));
		float depth = smoothstep(3.2, 15.0, -world_pos.z);
		float edge = smoothstep(2.4, 5.2, abs(world_pos.x));
		ALBEDO *= (1.0 - 0.34 * stain - 0.14 * edge);
		if (world_pos.y < 0.02 && top > 0.95) {
			float mottling = texture(grain, UV * 0.19).r;
			float band = smoothstep(0.4, 3.2, world_pos.z);
			ALBEDO *= (0.714 + 0.175 * mottling - 0.2 * band);
		}
		ALBEDO = mix(ALBEDO, paint_color(vec3(0.54,0.61,0.66)), depth * 0.37);
		ROUGHNESS = finish == 3 ? 0.44 + chip * 0.39 : 0.86;
		METALLIC = finish == 3 ? 0.12 : 0.0;
		SPECULAR = finish == 3 ? 0.39 : 0.17;
	}
}
