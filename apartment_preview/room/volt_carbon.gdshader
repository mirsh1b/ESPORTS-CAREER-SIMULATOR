shader_type spatial;
// Pearl laminate over the carbon core. The rear strip reflects off the satin top.
uniform float circuit = 0.0;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	ALBEDO=vec3(.85,.846,.88);
	ROUGHNESS=.34;
	SPECULAR=.46;
	float depth = max(0.,local.x-.04);
	vec3 rgb = mix(vec3(.15,.43,1.),vec3(.74,.16,1.),smoothstep(.28,1.86,2.15-local.z));
	EMISSION=rgb*(.33*exp(-depth*6.)+.035)*circuit;
}
