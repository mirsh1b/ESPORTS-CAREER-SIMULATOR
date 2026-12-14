shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Shared grain tile and opaque vertex batches. Alpha is a *finish tag*,
// never written to ALPHA. No extra light, transparency or depth passes.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 paver_scale = vec2(0.78, 1.08);
uniform int surface = 0; // lime, metal, timber, skyline, market fittings
varying vec3 site;
varying vec3 up;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = MODEL_NORMAL_MATRIX * NORMAL;
}

// Staggered flagstones. Derivatives are taken before floor/fract so that
// alternating rows don't shimmer when the orbit crosses a joint.
vec3 paving(vec3 stone, vec2 grid, vec2 footprint, float range_fade, float wear) {
	vec2 tile = grid + vec2(mod(floor(grid.y), 2.0) * 0.5, 0.0);
	vec2 index_uv = fract(floor(tile) * vec2(0.1031, 0.1297));
	index_uv += vec2(dot(index_uv, index_uv.yx + vec2(19.19)));
	float dye = fract((index_uv.x + index_uv.y) * index_uv.x) - 0.5;
	vec2 face = fract(tile) - 0.5;
	vec2 dist = vec2(0.5) - abs(face);
	vec2 aa = max(footprint * 0.6, vec2(0.0005));
	vec2 width = vec2(0.0048 + 0.0031 * wear);
	vec2 joint = (vec2(1.0) - smoothstep(width - aa, width + aa, dist)) * min(vec2(1.0), width / aa);
	vec2 lip = vec2(1.0) - smoothstep(vec2(0.004), vec2(0.023) + aa, dist);
	float edge = dot(lip * sign(face), vec2(-0.049, 0.062));
	float seam = max(joint.x, joint.y);
	vec3 slab = stone * (vec3(0.885) + dye * vec3(0.065, 0.083, 0.115));
	return slab * (1.0 + range_fade * (edge * (1.0 - seam) - 0.26 * seam));
}

void fragment() {
	vec2 uv = abs(up.y) > 0.68 ? site.xz : (abs(up.x) > 0.74 ? site.zy : site.xy);
	vec2 domain = uv;
	if (surface == 2) {
		// Posts and door planks stand upright; horizontal rails are tagged.
		domain = (COLOR.a < 0.7 || abs(up.y) > 0.68 ? uv : uv.yx) * vec2(0.31, 3.27);
	} else if (surface == 1) {
		domain *= vec2(0.62, 1.85);
	} else if (surface == 4 && COLOR.a > 0.68 && COLOR.a < 0.82) {
		domain *= vec2(0.88, 3.42);
	}
	float wash = texture(grain, uv * 0.102).r;
	float tooth = texture(grain, domain * 0.814).r;
	float fine = texture(grain, domain * 3.925).r;
	float pits = 1.0 - smoothstep(0.118, 0.284, tooth * 0.56 + fine * 0.44);
	float rise = (1.0 - smoothstep(0.022, 0.345 + 0.19 * wash, site.y)) * (1.0 - max(up.y, 0.0));
	vec3 tint = COLOR.rgb;
	float lit = 0.0;
	ROUGHNESS = 0.86;
	METALLIC = 0.0;
	SPECULAR = 0.17;

	if (surface == 0) {
		vec2 stones = site.xz * paver_scale;
		vec2 footprint = fwidth(stones);
		float y_width = max(fwidth(site.y), 0.001);
		float range_fade = 1.0 - smoothstep(8.0, 23.0, length(VERTEX));
		// Leave a quieter midtone behind silhouettes. Coarse, pale mineral
		// blooms and fine pores replace the old near-black blotches.
		tint *= 0.877 + 0.137 * wash + 0.073 * tooth + 0.034 * fine - 0.10 * pits;
		if (site.y < 0.002 && up.y > 0.94) {
			tint = paving(tint, stones, footprint, range_fade, tooth);
		} else {
			float bloom = smoothstep(0.65, 0.87, wash * 0.62 + tooth * 0.38);
			tint = mix(tint, vec3(0.913, 0.831, 0.702), bloom * 0.17);
			if (COLOR.a < 0.7) {
				// Glazed inlay on the existing spring course of each arch.
				float line = 1.0 - smoothstep(0.025 - y_width, 0.025 + y_width, abs(site.y - 1.931));
				line *= min(1.0, 0.042 / y_width);
				tint = mix(tint, vec3(0.161, 0.399, 0.412), line * 0.90);
				ROUGHNESS = 0.86 - 0.39 * line;
			}
		}
	} else if (surface == 1) {
		// Thin satin lacquer, cooler worn steel showing through the chips.
		tint *= 0.914 + wash * 0.086 + tooth * 0.051 + fine * 0.029;
		tint = mix(tint, vec3(0.424, 0.472, 0.491), pits * 0.51);
		ROUGHNESS = 0.355 + wash * 0.17 + pits * 0.185;
		METALLIC = 0.17 + 0.26 * pits;
		SPECULAR = 0.365;
	} else if (surface == 2) {
		// Elongated dark pores and golden earlywood on the same board.
		float fibre = smoothstep(0.34, 0.69, tooth * 0.73 + fine * 0.27);
		tint *= 0.804 + 0.174 * wash + 0.126 * fibre + 0.072 * fine - 0.106 * pits;
		tint *= vec3(1.02, 0.983, 0.93);
		ROUGHNESS = 0.80 - 0.125 * fibre;
		SPECULAR = 0.214;
	} else if (surface == 3) {
		// Let distant rooftops recede behind the stronger foreground dyes.
		tint = mix(tint * (0.881 + 0.117 * wash), vec3(0.68, 0.754, 0.774), 0.126);
	} else {
		tint *= 0.931 + 0.07 * wash + 0.05 * tooth + 0.022 * fine;
		if (COLOR.a < 0.42) {
			lit = 0.56 - 0.82 * COLOR.a;
			tint *= 0.874;
			ROUGHNESS = 0.33;
		} else if (COLOR.a < 0.63) {
			METALLIC = 0.47;
			ROUGHNESS = 0.33 + wash * 0.145;
			SPECULAR = 0.41;
		} else if (COLOR.a < 0.82) {
			tint *= 0.893 + tooth * 0.091 + fine * 0.124;
			ROUGHNESS = 0.94;
		}
	}
	tint *= vec3(1.0) - vec3(0.243, 0.252, 0.227) * rise;
	if (!OUTPUT_IS_SRGB) {
		tint = mix(pow((tint + 0.055) / 1.055, vec3(2.4)), tint / 12.92, lessThanEqual(tint, vec3(0.04045)));
	}
	ALBEDO = tint;
	EMISSION = tint * lit;
}
