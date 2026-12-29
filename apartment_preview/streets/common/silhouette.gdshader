shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec2 sunlight;
uniform vec4 feet;
uniform float daylight;
varying vec2 ground;
varying flat vec2 cast_dir;

void vertex() {
	ground = VERTEX.xz;
	vec3 ray = vec3(sunlight.x,0.,sunlight.y);
	cast_dir = vec2(dot(ray,normalize(MODEL_MATRIX[0].xyz)),dot(ray,normalize(MODEL_MATRIX[2].xyz)));
}

// A soft projection on the pavement, anchored to the two moving shoes.
// No additional street casters in the room's shadow atlas.
float limb(vec2 a,vec2 b,float radius) {
	vec2 line=b-a;
	float u=clamp(dot(ground-a,line)/max(dot(line,line),.00001),0.,1.);
	float dist=length(ground-a-line*u);
	return 1.-smoothstep(.15,1.35,dist/radius);
}

void fragment() {
	vec2 hips=cast_dir*.49;
	float legs=max(limb(feet.xy,hips,.114),limb(feet.zw,hips,.114));
	float coat=limb(hips,cast_dir*.82,.294);
	float head=limb(cast_dir*.82,cast_dir,.153);
	float contact=1.-smoothstep(.04,1.,length(ground*vec2(1.6,2.7)));
	ALBEDO=vec3(.009,.015,.029);
	ALPHA=.285*contact+.29*daylight*max(max(legs,coat),head);
}
