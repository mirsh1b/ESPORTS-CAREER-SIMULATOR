shader_type spatial;
render_mode unshaded, cull_disabled;

// UV units are structural bays and storeys. Source rectangles stay inside
// one cell of the atlas even on a cropped or mirrored balcony.
uniform sampler2D facade : source_color, filter_linear_mipmap, repeat_disable;
uniform bool brick = false;
uniform float dusk = 0.0;
uniform bool late = false;
uniform bool dawn = false;
uniform bool limestone = false;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

float hash(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

void fragment() {
	vec2 cell = floor(UV);
	vec2 local = fract(UV);
	float room = hash(cell+(limestone ? 28. : 17.));
	vec2 grid = vec2(brick ? 7. : 10.,5.);
	vec2 atlas = mod(cell,grid);
	if (brick) {
		// Choose a different room behind each bay. Keep masonry continuous.
		atlas.x = floor(hash(cell+vec2(34.,limestone ? 1. : 11.))*7.);
		atlas.y = floor(room*5.);
	}
	vec2 atlas_uv = (atlas+local)/grid;
	if (brick) atlas_uv.y = atlas_uv.y*.938;
	vec2 step_uv = vec2(1.,brick ? .938 : 1.)/grid;
	vec3 ink = textureGrad(facade,atlas_uv,dFdx(UV)*step_uv,dFdy(UV)*step_uv).rgb;
	vec2 edge = abs(local-.5);
	float frame = 1.-smoothstep(.30,.39,edge.x);
	frame *= 1.-smoothstep(brick ? .34 : .22,brick ? .43 : .33,edge.y);
	float light = smoothstep(.015,.21,ink.r-ink.b)*frame;
	if (brick) {
		light = smoothstep(.009,.106,ink.r-ink.b)*frame;
		light *= smoothstep(.012,.065,ink.g);
	}
	float tint = dot(ink,vec3(.245,.68,.075));
	if (limestone) {
		float joint = 1.-smoothstep(.0,.032,min(local.x,1.-local.x));
		vec3 render = vec3(.97,.976,.93)*(.15+tint*1.58)*(.98-.29*joint);
		float wall = max(smoothstep(.355,.39,edge.x),smoothstep(.426,.468,edge.y));
		ink = mix(ink,render,wall);
	}
	float sun = 4.*dusk*(1.-dusk);
	vec3 sun_cast = dawn ? vec3(1.35,.86,.81) : vec3(1.94,.84,.42);
	vec3 illumination = mix(vec3(1.43,1.52,1.74),vec3(.048,.081,.162),dusk);
	illumination += sun*sun_cast*.54;
	if (brick) illumination *= 1.14+.52*dusk;
	if (limestone) illumination *= vec3(.93,1.,1.04);
	if (late) illumination *= .5;
	// Cold specular shoulder on the glass, dark sill reveals and shadow
	// at the base of the building. Reflections follow the viewer.
	vec3 dir = normalize(CAMERA_POSITION_WORLD-world);
	float reflection = smoothstep(.06,.36,-dir.y)*frame;
	vec3 sheen = mix(vec3(.092,.17,.27),vec3(.014,.025,.054),dusk);
	sheen += sun*sun_cast*.066;
	float floor_fill = .56+.44*smoothstep(-18.,6.,world.y);
	float occupied = late ? step(.63,room) : 1.;
	float tungsten = light*occupied*(.18+(brick ? 2.98 : 1.85)*dusk);
	if (brick) tungsten *= .4+.81*room;
	vec3 lit = ink*illumination*floor_fill + reflection*sheen;
	vec3 lamp = mix(vec3(1.36,.91,.67),vec3(.69,1.,1.38),smoothstep(.76,.97,room));
	lit += ink*lamp*tungsten;
	// Soft spill from the street onto the lower storeys.
	float pool = exp(-.24*abs(world.y+4.))*pow(.5+.5*cos(world.x*.61),4.);
	lit += ink*vec3(.44,.218,.088)*dusk*pool;
	ALBEDO = lit;
}
