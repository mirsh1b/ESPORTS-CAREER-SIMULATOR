shader_type spatial;
render_mode unshaded, fog_disabled;

// A portrait wallpaper. The horizon stays fixed while the reflected light ripples.
float hash1(float x) { return fract(sin(x * 114.17 + 13.41) * 7231.41); }
float noise1(float x) {
	return mix(hash1(floor(x)), hash1(floor(x)+1.0), smoothstep(0.0,1.0,fract(x)));
}
float peaks(float x) {
	return noise1(x)*0.116 + noise1(x*3.0)*0.05 + noise1(x*9.0)*0.019 + noise1(x*36.0)*0.008;
}
void fragment() {
	vec2 p = UV;
	float lake = max(0.0, p.y - 0.635);
	float ripple = sin(p.y*498.0+TIME*1.1 + 4.0*noise1(p.x*7.0))*0.009
		+ (noise1(p.y*305.0-TIME*0.68)-0.5)*0.04;
	p.y -= lake * 2.0;
	p.x += ripple * smoothstep(0.,0.055,lake)*3.;
	vec3 sky = mix(vec3(0.024,0.072,0.22),vec3(0.016,0.69,0.9),smoothstep(.0,.45,p.y));
	sky = mix(sky,vec3(1.,.61,.38),smoothstep(.38,.575,p.y));
	float sun = length((p - vec2(.64,.462))*vec2(.5625,1.0));
	sky += vec3(.54,.24,.1)*exp(-sun*12.);
	sky = mix(sky,vec3(1.0,.95,.77),1.-smoothstep(.065,.067,sun));
	float far = .615-peaks(p.x*4.6+51.);
	float mid = .656-peaks(p.x*3.0+82.)-.09*abs(p.x-.62);
	float near = .72-peaks(p.x*2.7+16.)-.21*abs(p.x-.5);
	if(p.y>far) sky=vec3(.19,.36,.60)+vec3(.19,.095,.075)*smoothstep(.25,.68,p.x);
	if(p.y>mid) sky=vec3(.065,.195,.38)+vec3(.09,.11,.14)*smoothstep(.53,.65,p.y);
	if(p.y>near) sky=vec3(.027,.096,.18);
	if(lake>0.){
		sky=mix(sky*vec3(.52,.75,.88),vec3(.008,.08,.19),smoothstep(.0,.38,lake));
		sky+=vec3(.55,.36,.18)*smoothstep(.008,.02,ripple)*exp(-abs(p.x-.64)*11.)*(1.-smoothstep(.0,.34,lake));
	}
	float bank=.78+.18*sin(2.95*UV.x)-.08*noise1(42.*UV.x)-.036*noise1(115.*UV.x);
	if(UV.y>bank) sky=vec3(.012,.036,.088);
	ALBEDO=sky;
}
