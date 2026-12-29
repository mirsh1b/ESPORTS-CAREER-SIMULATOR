shader_type sky;

// The sky is static within each phase, so the reflection cubemap can be cached.
uniform float night = 0.0;
uniform float azimuth = 0.0;
uniform float twilight = 0.0;
uniform bool midnight = false;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031, .1030, .0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}

float clouds(vec2 p) {
	float n = 0.0;
	float weight = .55;
	for (int i=0; i<6; i++) {
		n += weight * noise(p);
		p = mat2(vec2(1.71,1.19),vec2(-1.19,1.71))*p+17.9;
		weight *= .49;
	}
	return n;
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(0.0,d.y);
	float warmth = abs(twilight);
	float height = mix(.416,.316,warmth);
	vec3 sun = normalize(vec3(azimuth, height, -1.0));
	float r = length(d-sun);
	float haze = exp(-4.4*h);
	vec3 day = mix(vec3(.016,.14,.48),vec3(.96,1.13,1.39),haze);
	vec3 horizon = twilight < 0. ? vec3(1.22,.55,.49) : vec3(1.72,.35,.075);
	vec3 twilight_sky = mix(horizon,vec3(.041,.032,.198),smoothstep(.06,.52,h));
	day = mix(day,twilight_sky,warmth);
	vec3 dusk = mix(vec3(.004,.012,.057),vec3(.44,.133,.103),exp(-6.3*h));
	dusk += vec3(.056,.055,.194)*exp(-8.0*abs(h-.23));
	if (midnight) dusk = mix(vec3(.084,.102,.23),vec3(.002,.005,.028),smoothstep(.0,.42,h));
	vec3 base = mix(day,dusk,night);
	vec3 glow = mix(vec3(1.52,.68,.26),vec3(.103,.158,.31),night);
	glow = mix(glow,twilight < 0. ? vec3(1.06,.53,.44) : vec3(1.87,.42,.048),warmth);
	if (midnight) glow *= .36;
	base += glow*(exp(-r*4.8)+.53*exp(-r*16.0));
	if (d.y>0.0) {
		vec2 p = d.xz/(h+.09)*vec2(1.6,2.4);
		float layer = clouds(p+vec2(9.7,3.8));
		float veil = clouds(p*vec2(.71,2.87)+82.1);
		// Striated high cirrus behind the heavier low cloud deck.
		float density = layer*.73+veil*.27;
		float cover = smoothstep(.414,.63,density)*smoothstep(.0,.13,h);
		float edge = smoothstep(.38,.47,density)*(1.-smoothstep(.47,.58,density));
		float feather = smoothstep(.47,.72,veil);
		base += feather*mix(vec3(.24,.23,.21),vec3(.027,.018,.042),night)*smoothstep(.06,.35,h);
		base += glow*exp(-abs(h-.194)*12.)*.32*warmth;
		vec3 rim = mix(vec3(1.77,1.39,1.08),vec3(.20,.124,.19),night);
		vec3 shade = mix(vec3(.22,.33,.51),vec3(.021,.027,.077),night);
		rim = mix(rim,horizon*vec3(.87,.86,1.32),warmth);
		shade = mix(shade,vec3(.084,.041,.139),warmth);
		if (midnight) {
			rim *= .18;
			shade *= .32;
		}
		vec3 vapor = mix(rim,shade,smoothstep(.43,.75,layer+.18*h));
		vapor += glow*.67*exp(-r*3.75);
		vapor += edge * (glow + rim*.5) * (.28+1.23*exp(-r*4.2));
		vapor *= .84+.3*veil;
		vec2 stars = d.xy*167.0;
		float sparkle = smoothstep(.976,1.0,hash(floor(stars)));
		base += night*sparkle*(1.0-smoothstep(.02,.245,length(fract(stars)-.5)))*smoothstep(.13,.5,h);
		float disc = 1.0-smoothstep(.023,.025,r/(1.+.33*warmth));
		base += glow*(.73*exp(-28.*r)+.06*exp(-85.*abs(r-.066))*night);
		float maria = noise(d.xy*226.)*.25+noise(d.xy*95.)*.6;
		base += disc*(1.-night*.46*maria)*mix(vec3(6.,4.,2.),vec3(1.36,1.87,2.4),night);
		base = mix(base,vapor,cover*.88);
		base += glow*.085*veil;
	}
	COLOR = mix(mix(vec3(.21,.26,.33),vec3(.013,.023,.052),night),base,smoothstep(-.17,.03,d.y));
}
