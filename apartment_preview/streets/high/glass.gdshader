shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float night : hint_range(0.0,1.0) = 1.0;

float noise2(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031,0.1030,0.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	vec2 cell = floor(UV);
	vec2 local = fract(UV);
	float suite = noise2(vec2(floor(cell.x/3.0),cell.y));
	float pane = noise2(cell);
	float floor_tone = noise2(vec2(32.,cell.y));
	float reflection = pow(abs(dot(normalize(NORMAL),VIEW)),3.);
	float wave = sin(0.5*UV.x+sin(0.14*UV.y)+UV.y*0.067);
	vec3 sky = mix(vec3(.036,.103,.188),vec3(.21,.41,.62),reflection);
	vec3 dusk = mix(vec3(.002,.009,.021),vec3(.019,.059,.115),reflection);
	vec3 glass = mix(sky,dusk,night) * (0.53+0.26*wave+0.30*pane+0.16*floor_tone);
	vec3 light = mix(vec3(.47,.80,1.),vec3(1.,.66,.25),smoothstep(.31,.67,noise2(cell.yx*.035+floor(cell.x/5.))));
	// A cool skyline and a broken band of low sun on the office glass.
	vec3 world_ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float horizon = smoothstep(-.21,.26,world_ray.y+.026*wave);
	float glint = pow(max(0.,dot(world_ray,normalize(vec3(-.54,.23,1.)))),15.);
	glass *= .58+.64*horizon;
	glass += (1.-night)*glint*vec3(.66,.36,.19)*(.69+.31*pane);
	float sunset = 4.*night*(1.-night);
	glass += sunset*vec3(1.13,.263,.071)*(.26+glint)*(.56+.38*wave)*(.64+.36*pane);
	glass += sunset*vec3(.39,.085,.023)*exp(-9.*abs(world_ray.y-.18));
	float lit = step(.67+floor_tone*.13,suite)*step(.12,pane);
	float blind = step(.1+.45*noise2(cell.yx),local.y);
	float strip = 1.0-smoothstep(.04,.115,abs(local.y-.79));
	float frame = smoothstep(.015,.085,min(local.x,1.-local.x))*smoothstep(.05,.13,min(local.y,1.-local.y));
	float detail = clamp(1.35-max(fwidth(UV.x),fwidth(UV.y)),.0,1.);
	float mullion = mix(.76,frame,detail);
	glass += lit*light*(.15+.85*night)*(.15+.85*pane)*(.26+.36*blind+.85*strip);
	glass *= .19+.81*mullion;
	glass += vec3(.08,.15,.23)*(1.-smoothstep(.01,.045,local.y))*(1.-.72*night);
	ALBEDO = glass;
}
