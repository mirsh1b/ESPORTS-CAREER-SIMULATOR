shader_type spatial;
render_mode cull_disabled;
uniform float circuit = 0.0;
varying vec2 wall;
void vertex() {
	wall=vec2(1.075-VERTEX.z,VERTEX.y);
}
void fragment(){
	// The panel relief is geometry. Bake the two grazing LED washes in desk
	// coordinates to keep their falloff identical in every apartment.
	vec2 p = wall-vec2(0.,1.02);
	vec2 r=(p+vec2(.335,0.))*vec2(2.4,2.1);
	vec2 b=(p-vec2(.372,.034))*vec2(2.0,1.9);
	vec3 wash=vec3(1.,.002,.069)*exp(-dot(r,r))*1.36
		+vec3(.017,.018,1.)*exp(-dot(b,b))*1.54;
	wash+=vec3(.235,.035,.78)*exp(-abs(p.y+.276)*8.);
	wash+=vec3(.25,.002,.025)*exp(-length((p+vec2(.82,.88))*2.5));
	wash+=vec3(.048,.019,.24)*exp(-length((p-vec2(.44,-.774))*1.6));
	ALBEDO=mix(vec3(.39,.385,.43),vec3(.036,.024,.069),circuit);
	EMISSION=wash*COLOR.r*circuit;
	ROUGHNESS=.88;
}
