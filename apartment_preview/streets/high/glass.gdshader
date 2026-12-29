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
	// A second, reflected street on the opposite side of the glass.
	// Its skyline moves with the player's eye, while offices stay fixed.
	vec2 mirrored = world_ray.xy / (.64 + abs(world_ray.z)) * vec2(10.,7.);
	mirrored.x += (pane-.5)*.043;
	float column = floor(mirrored.x);
	float tower = noise2(vec2(column,19.));
	float roof = .19 + tower*1.63;
	float shade = 1.-smoothstep(roof-.016,roof+.016,mirrored.y);
	vec2 reflected = mirrored*vec2(14.,21.);
	float lights = noise2(floor(reflected));
	vec2 footprint = abs(fract(reflected)-.5);
	float dot_light = (1.-smoothstep(.085,.29,max(footprint.x,footprint.y)));
	dot_light *= 1.-smoothstep(.25,.85,max(fwidth(reflected.x),fwidth(reflected.y)));
	glass *= mix(vec3(.74,1.,1.16),vec3(1.15,.88,.79),COLOR.r);
	glass *= 1.-.42*shade;
	glass += night*shade*dot_light*step(.65,lights)*vec3(.052,.073,.11);
	// A strip of colour follows the curved curtain wall at dusk.
	vec3 neon = mix(vec3(.018,.36,.95),vec3(.92,.088,.21),COLOR.r);
	glass += neon*night*(.23+.46*COLOR.b)*exp(-21.*abs(mirrored.x+1.48));
	glass += night*neon*.075*(1.-horizon);
	float lit = step(.67+floor_tone*.13,suite)*step(.12,pane);
	float blind = step(.1+.45*noise2(cell.yx),local.y);
	float strip = 1.0-smoothstep(.04,.115,abs(local.y-.79));
	float frame = smoothstep(.015,.085,min(local.x,1.-local.x))*smoothstep(.05,.13,min(local.y,1.-local.y));
	float detail = clamp(1.35-max(fwidth(UV.x),fwidth(UV.y)),.0,1.);
	float mullion = mix(.76,frame,detail);
	glass += lit*light*(.15+.85*night)*(.15+.85*pane)*(.26+.36*blind+.85*strip);
	glass *= .19+.81*mullion;
	glass += vec3(.08,.15,.23)*(1.-smoothstep(.01,.045,local.y))*(1.-.72*night);
	float bulkhead = 1.-smoothstep(.055,.105,local.y);
	float atrium = step(.855,floor_tone)*smoothstep(.06,.13,local.y)*(1.-smoothstep(.16,.27,local.y));
	glass *= 1.-.51*bulkhead;
	glass += neon*night*atrium*(.25+.8*COLOR.b);
	glass *= .62+.38*smoothstep(.04,.53,COLOR.g);
	ALBEDO = glass;
}
