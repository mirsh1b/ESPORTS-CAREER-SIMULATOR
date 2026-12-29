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

uniform sampler2D cirrus : source_color, filter_linear_mipmap, repeat_disable;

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
		// Project onto the hemisphere. Blend out before the poles and
		// rear seam, including for the cubemap seen in the window glass.
		vec2 uv = vec2(.5+atan(d.x,-d.z)*.46, 1.-asin(clamp(h,0.,1.))*1.13);
		vec3 plate = texture(cirrus,uv).rgb;
		float weight = smoothstep(.01,.1,h)*(1.-smoothstep(.38,.50,abs(uv.x-.5)))*smoothstep(.0,.13,uv.y);
		float density = smoothstep(.013,.43,plate.r);
		vec3 daylight = plate*vec3(1.37,1.66,1.89) + vec3(.032,.075,.132);
		vec3 afterglow = plate*vec3(2.1,.7,.47)+vec3(.025,.037,.14);
		afterglow += horizon*exp(-h*4.8)*.89;
		daylight = mix(daylight,afterglow,warmth);
		vec3 moonlight = plate*vec3(.157,.187,.246)+vec3(.004,.012,.042);
		moonlight += vec3(.27,.076,.064)*exp(-h*7.8);
		if (midnight) moonlight *= vec3(.18,.24,.43);
		vec3 vapour = mix(daylight,moonlight,night);
		base = mix(base,vapour,weight*.92);
		base += glow*(.23+.6*density)*exp(-r*6.8);
		vec2 stars = d.xy*167.0;
		float sparkle = smoothstep(.976,1.0,hash(floor(stars)));
		base += night*sparkle*(1.0-smoothstep(.02,.245,length(fract(stars)-.5)))*smoothstep(.13,.5,h);
		float disc = 1.0-smoothstep(.012,.0135,r/(1.+.47*warmth));
		base += glow*(.73*exp(-28.*r)+.06*exp(-85.*abs(r-.066))*night);
		float maria = noise(d.xy*226.)*.25+noise(d.xy*95.)*.6;
		base += disc*(1.-night*.46*maria)*mix(vec3(6.,4.,2.),vec3(1.36,1.87,2.4),night);
	}
	COLOR = mix(mix(vec3(.21,.26,.33),vec3(.013,.023,.052),night),base,smoothstep(-.17,.03,d.y));
}
