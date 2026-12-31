shader_type spatial;
// A two-colour screen print. Each ridge is a continuous piecewise linear
// silhouette, so no additional texture or random state is needed.
float hash(float n) {
	return fract(sin(n * 78.17) * 5174.31);
}
float ridge(float x) {
	return mix(hash(floor(x)),hash(floor(x)+1.),fract(x));
}
void fragment() {
	vec2 uv=UV;
	vec2 p=uv*vec2(2.234,1.);
	float aa=max(.0005,fwidth(p.y));
	float grain=fract(52.982*fract(dot(floor(p*620.),vec2(.067,.00584))));
	vec3 paper=vec3(.94,.77,.53);
	vec3 red=vec3(.75,.042,.024);
	vec3 ink=vec3(.009,.015,.029);
	float sun=1.-smoothstep(.335-aa,.335+aa,length(p-vec2(1.43,.433)));
	vec3 col=mix(paper,red,sun);
	float hills=.45-.26*ridge(p.x*3.)+.098*ridge(p.x*17.)+.035*ridge(p.x*76.);
	col=mix(col,vec3(.48,.16,.108),smoothstep(hills+.086-aa,hills+.086+aa,p.y));
	float peak=.241+abs(p.x-.847)*.81+.05*ridge(p.x*28.)+.017*ridge(p.x*117.);
	float slope=smoothstep(peak-aa,peak+aa,p.y);
	float snow=.52+.19*ridge((p.x+p.y*.63)*27.)+.08*ridge(p.x*85.);
	col=mix(col,mix(paper,ink,smoothstep(snow-.12,snow,p.y+.19*sign(p.x-.847))),slope);
	float near_ridge=.76-.21*ridge(4.*p.x+33.)+.09*ridge(p.x*13.)+.025*ridge(p.x*133.);
	col=mix(col,vec3(.122,.042,.053),smoothstep(near_ridge-aa,near_ridge+aa,p.y));
	float tree=floor(p.x*29.);
	float line=.80+.089*sin(4.5*p.x)+.143*hash(tree)+.18*abs(fract(p.x*29.)-.5);
	col=mix(col,ink,smoothstep(min(.924,line)-aa,min(.924,line)+aa,p.y));
	ALBEDO=col*(.91+.16*grain);
	ROUGHNESS=.94;
}
