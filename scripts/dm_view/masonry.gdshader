shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Shared grain tile and opaque vertex batches. Alpha is a *finish tag*,
// never written to ALPHA. No extra light, transparency or depth passes.
#include "res://scripts/finish_relief.gdshaderinc"
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 paver_scale = vec2(0.78, 1.08);
uniform vec3 mineral_tint = vec3(0.913, 0.831, 0.702);
uniform int surface = 0; // lime, metal, timber, skyline, market fittings
varying vec3 site;
varying vec3 up;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = MODEL_NORMAL_MATRIX * NORMAL;
}

// Staggered flagstones. Derivatives are taken before floor/fract so that
// alternating rows don't shimmer when the orbit crosses a joint.
vec3 paving(vec3 stone, vec2 grid, vec2 footprint, float range_fade, float wear, out float relief) {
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
	relief = 0.006 * (1.0 - max(lip.x,lip.y)) - 0.003 * seam;
	vec3 slab = stone * (vec3(0.885) + dye * vec3(0.065, 0.083, 0.115));
	return slab * (1.0 + range_fade * (edge * (1.0 - seam) - 0.26 * seam));
}

void fragment() {
	vec2 uv = abs(up.y) > 0.68 ? site.xz : (abs(up.x) > 0.74 ? site.zy : site.xy);
	vec2 domain = uv;
	if (surface == 2) {
		// Low tags pick cloth, mid tags horizontal timber, otherwise posts.
		domain = COLOR.a < 0.33 ? uv * vec2(1.41, 1.13) :
			(COLOR.a < 0.7 || abs(up.y) > 0.68 ? uv : uv.yx) * vec2(0.31, 3.27);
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
	float range_fade = 1.0 - smoothstep(7.0, 20.0, length(VERTEX));
	float height = (tooth - 0.5)*0.0045 + (fine - 0.5)*0.002 - pits*0.004;
	ROUGHNESS = 0.86;
	METALLIC = 0.0;
	SPECULAR = 0.17;

	if (surface == 0) {
		vec2 stones = site.xz * paver_scale;
		vec2 footprint = fwidth(stones);
		float y_width = max(fwidth(site.y), 0.001);
		// Leave a quieter midtone behind silhouettes. Coarse, pale mineral
		// blooms and fine pores replace the old near-black blotches.
		tint *= 0.877 + 0.137 * wash + 0.073 * tooth + 0.034 * fine - 0.10 * pits;
		// Dust's sloped paving carries a dedicated opaque finish tag.
		if ((site.y < 0.002 || (COLOR.a > 0.79 && COLOR.a < 0.85)) && up.y > 0.94) {
			float relief;
			tint = paving(tint, stones, footprint, range_fade, tooth, relief);
			height += relief;
			// Polished high spots share the existing grain samples.
			ROUGHNESS = 0.925 - 0.168 * smoothstep(0.39, 0.77, wash + 0.19 * tooth);
			SPECULAR = 0.219;
		} else {
			// Broken limewash reveals courses of clay brick on damp patches.
			vec2 course = uv * vec2(2.84,8.35);
			vec2 pixel = max(fwidth(course),vec2(0.001));
			course.x += 0.5*mod(floor(course.y),2.0);
			vec2 joint = abs(fract(course)-0.5);
			vec2 brick = 1.0-smoothstep(vec2(0.475,0.44)-pixel,vec2(0.475,0.44)+pixel,joint);
			float face = brick.x * brick.y;
			float damage = smoothstep(0.68,0.80,0.61*wash+0.29*tooth+0.10*fine+0.14*rise);
			damage *= (1.0-abs(up.y)) * range_fade;
			tint *= 1.0 + 0.24*(wash-0.5) + 0.12*(tooth-0.5);
			tint = mix(tint,tint*mix(vec3(0.67),vec3(0.96,0.76,0.63),face),damage);
			height -= damage * (0.008 + 0.006*(1.0-face));
			float bloom = smoothstep(0.65, 0.87, wash * 0.62 + tooth * 0.38);
			float bleach = smoothstep(2.63, 5.84, site.y) * 0.052;
			tint = mix(tint, mineral_tint, bloom * 0.17 + bleach);
			ROUGHNESS = 0.908 - 0.115 * tooth;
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
		if (COLOR.a < 0.32) {
			// Warm glass without point lights, transparency or a second pass.
			lit = 0.53 - 0.63 * COLOR.a;
			ROUGHNESS = 0.26;
			METALLIC = 0.035;
		} else if (COLOR.a < 0.62) {
			// Sky tint on windows and the shallow fountain.
			tint = mix(tint, vec3(0.75, 0.87, 0.93), 0.041 + 0.065 * wash);
			ROUGHNESS = 0.225 + 0.044 * fine;
			METALLIC = 0.06;
		}
	} else if (surface == 2) {
		vec2 weave_uv = uv * vec2(15.0, 17.0);
		vec2 weave_width = fwidth(weave_uv);
		if (COLOR.a < 0.33) {
			// Fade the woven threads before they become sub-pixel.
			vec2 yarn = abs(fract(weave_uv) * 2.0 - 1.0) - 0.5;
			vec2 resolved = vec2(1.0) - smoothstep(vec2(0.14), vec2(0.46), weave_width);
			tint *= 0.898 + 0.119 * tooth + 0.081 * fine + 0.082 * dot(yarn, resolved);
			ROUGHNESS = 0.961;
			SPECULAR = 0.126;
		} else {
			// Elongated dark pores and golden earlywood on the same board.
			float fibre = smoothstep(0.34, 0.69, tooth * 0.73 + fine * 0.27);
			tint *= 0.804 + 0.174 * wash + 0.126 * fibre + 0.072 * fine - 0.106 * pits;
			tint *= vec3(1.02, 0.983, 0.93);
			ROUGHNESS = 0.80 - 0.125 * fibre;
			SPECULAR = 0.214;
		}
	} else if (surface == 3) {
		// Let distant rooftops recede behind the stronger foreground dyes.
		float haze = 0.059 + 0.111 * smoothstep(14.0, 48.0, length(VERTEX));
		tint = mix(tint * (0.881 + 0.117 * wash), vec3(0.68, 0.754, 0.774), haze);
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
	if (surface == 1 || surface == 4) {
		height *= 0.13;
	}
	NORMAL = relief_normal(VERTEX,NORMAL,height,range_fade);
	tint *= vec3(1.0) - vec3(0.243, 0.252, 0.227) * rise;
	if (!OUTPUT_IS_SRGB) {
		tint = mix(pow((tint + 0.055) / 1.055, vec3(2.4)), tint / 12.92, lessThanEqual(tint, vec3(0.04045)));
	}
	ALBEDO = tint;
	EMISSION = tint * lit;
}
