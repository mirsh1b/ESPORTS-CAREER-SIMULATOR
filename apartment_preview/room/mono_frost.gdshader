shader_type spatial;
render_mode cull_disabled;
uniform float lamp=1.;
varying vec2 wall;
void vertex() {
	wall=vec2(1.075-VERTEX.z,VERTEX.y);
}
void fragment() {
	// Distances to the three aluminium rails, normalised by tile height.
	float d=min(UV.y, .5*(1.-UV.y)-abs(UV.x-.5));
	float lip=1.-smoothstep(.0,.053,d);
	float trace=1.-smoothstep(.004,.012+fwidth(d),abs(d-.073));
	vec3 dye=mix(vec3(.012,.65,1.),vec3(.56,.14,1.),smoothstep(-.46,.38,wall.x));
	float frost=smoothstep(1.38,1.78,wall.y+.091*sin(wall.x*12.));
	vec3 light=mix(dye,vec3(.87,.95,1.),.04+.48*frost);
	ALBEDO=mix(vec3(.58,.61,.66),vec3(.057),lamp)*(1.-.33*lip);
	EMISSION=lamp*(light*(.86+.74*lip)+vec3(.53)*trace);
	ROUGHNESS=.57;
}
