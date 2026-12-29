shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform bool fleet = false;
uniform float nose = 2.2;
uniform float span = .62;
uniform float brightness = 0.;
uniform float brake = 0.;
varying flat float upright;
varying vec2 lamp;
varying vec3 local;
varying vec3 world;

void vertex() {
	upright = abs(NORMAL.z);
	lamp = vec2(nose,span);
	if (fleet) {
		lamp = INSTANCE_CUSTOM.xy;
		VERTEX.x += sign(VERTEX.x)*(lamp.x-nose);
		if (upright>.5) {
			VERTEX.z = sign(VERTEX.z)*lamp.y;
			float height = VERTEX.x>0. ? INSTANCE_CUSTOM.z : INSTANCE_CUSTOM.w;
			VERTEX.y = height-(UV.y-.5);
		}
	}
	local = VERTEX;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Each small upright quad is centred on a lamp. Keep its radius in
	// metres when viewed from above, even on a side-facing car.
	if (upright > .5) {
		vec2 corner = (UV-.5)*vec2(1.,-1.);
		vec3 anchor = world - mat3(MODEL_MATRIX)*vec3(corner,0.);
		world = anchor + mat3(INV_VIEW_MATRIX)*vec3(corner,0.)*1.72;
		POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	} else {
		POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	}
}

void fragment() {
	bool tail = local.x<0.;
	vec3 hue = tail ? vec3(1.,.026,.004) : vec3(.64,.83,1.);
	float lum;
	if (upright>.5) {
		vec2 q = UV*2.-1.;
		float r = dot(q,q);
		float facing = dot(normalize(CAMERA_POSITION_WORLD-world),normalize(MODEL_MATRIX[0].xyz));
		float visibility = smoothstep(-.36,.68,tail ? -facing : facing);
		lum = (.24*exp(-4.9*r)+.65*exp(-28.*r)+3.5*exp(-145.*r))*(.36+.84*visibility);
	} else {
		float x = max(0.,abs(local.x)-lamp.x);
		float z = abs(local.z)-lamp.y;
		float road = fract(sin(dot(floor(world.xz*vec2(37.,95.)),vec2(43.1,13.2)))*1847.);
		float spread = .23+.19*x;
		float beam = exp(-1.6*z*z/(spread*spread));
		float length_m = tail ? 2.36 : 6.1;
		float falloff = (1.-smoothstep(.0,length_m,x))*smoothstep(-.2,.22,abs(local.x)-lamp.x);
		lum = falloff*(beam*.32+.082*exp(-.51*local.z*local.z))*(.69+.37*road);
		lum += .27*exp(-x*1.46-abs(z)*3.)*falloff;
		if (tail) lum *= .54;
	}
	ALBEDO = hue;
	ALPHA = lum*(brightness+(tail ? brake*.71 : 0.));
}
