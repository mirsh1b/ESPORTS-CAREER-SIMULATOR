shader_type sky;

// Keep the expensive part in the static radiance map. It updates on a phase
// change, never on camera motion. All colours below are scene-linear.
uniform vec3 zenith : source_color = vec3(0.23,0.48,0.72);
uniform vec3 horizon : source_color = vec3(0.88,0.91,0.98);
uniform vec3 solar_axis = vec3(0.36,0.48,-0.8);
uniform bool evening = false;
uniform bool city = false;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x), f.y);
}

vec3 atmosphere(vec3 d) {
	vec3 edge = evening ? vec3(0.062,0.092,0.205) : horizon * (city ? 1.02 : 1.35);
	if (d.y < 0.0) {
		return edge * mix(1.0,0.16,smoothstep(0.0,0.38,-d.y));
	}
	float altitude = 1.0 - exp(-8.1 * d.y);
	vec3 sky = mix(edge, evening ? vec3(0.002,0.007,0.038) : zenith, altitude);
	float scatter = max(dot(d,solar_axis),0.0);
	vec2 p = d.xz * vec2(1.7,2.7) / (d.y+0.12);
	float cloud = 0.0;
	float weight = 0.54;
	for (int k = 0; k < 5; k++) {
		cloud += weight * value_noise(p);
		p = mat2(vec2(1.72,1.12),vec2(-1.12,1.72))*p + vec2(3.1,1.6);
		weight *= 0.49;
	}
	float cover = smoothstep(0.42,0.73,cloud) * smoothstep(0.0,0.2,d.y);
	vec3 vapour = evening ? vec3(0.024,0.04,0.085) : vec3(1.15,1.24,1.38);
	sky = mix(sky, vapour*(1.28-0.58*cloud),cover);
	if (!evening) {
		sky += vec3(1.0,0.78,0.52)*(0.31*pow(scatter,9.0)+3.6*pow(scatter,220.0));
	}
	return sky;
}

vec3 district(vec3 base, vec3 d) {
	// Periodic azimuth keeps the two distant building rows continuous.
	float a = atan(d.x,-d.z) / TAU + 0.5;
	for (int i = 0; i < 2; i++) {
		float x = a * (i == 0 ? 216.0 : 132.0);
		float key = hash(vec2(floor(x),float(i)+1.4));
		float roof = (i == 0 ? 0.035 : -0.024) + 0.071*key*key;
		float face = 1.0-smoothstep(roof-0.0015,roof,d.y);
		float side = step(0.7,fract(x));
		vec3 mass = evening ? vec3(0.011,0.025,0.061) : vec3(0.40,0.53,0.71);
		mass *= (0.73+0.4*key-0.26*side);
		if (evening) {
			vec2 cells = vec2(x*5.0,(roof-d.y)*119.0);
			vec2 uv = abs(fract(cells)-0.5);
			float lit = step(0.82,hash(floor(cells)));
			lit *= 1.0-smoothstep(0.12,0.38,max(uv.x,uv.y));
			mass += 0.52 * lit * mix(vec3(0.20,0.34,0.50),vec3(0.87,0.45,0.14),key);
		}
		base = mix(base,mass,face*(i==0 ? 0.48 : 0.76));
	}
	return base;
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = atmosphere(EYEDIR);
	} else {
		vec3 base = textureLod(RADIANCE,EYEDIR,0.0).rgb;
		if (city && EYEDIR.y < 0.12) {
			base = district(base,EYEDIR);
		}
		COLOR = base;
	}
}
