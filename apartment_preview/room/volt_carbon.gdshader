shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float circuit = 0.0;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 p=local.xz;
	float grain=fract(52.982*fract(dot(floor(p*1340.),vec2(.067,.00584))));
	float rear=clamp((p.x-.04)/.18,0.,1.);
	float fresnel=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
	ALBEDO=vec3(.69,.696,.73)*(.991+.017*grain);
	ROUGHNESS=.315+.065*grain;
	SPECULAR=.38;
	CLEARCOAT=.19;
	CLEARCOAT_ROUGHNESS=.39;
	// Only the satin surface close to the hidden rear channel picks up its tint.
	vec3 rgb=mix(vec3(.12,.34,.86),vec3(.64,.17,.89),smoothstep(.28,1.86,2.15-p.y));
	EMISSION=rgb*(.015+.044*fresnel)*pow(1.-rear,3.)*circuit;
}
