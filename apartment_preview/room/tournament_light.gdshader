shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float circuit = 0.0;
void fragment(){
	ALBEDO=mix(vec3(.024,.022,.03),COLOR.rgb,circuit);
	EMISSION=COLOR.rgb*circuit*.68;
}
