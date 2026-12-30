shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Bead-blasted aluminium with a clear anodised finish.
varying vec3 local;
void vertex() {local=VERTEX;}
void fragment() {
	vec3 base=pow((COLOR.rgb+.055)/1.055,vec3(2.4));
	vec3 cell=floor(local*1320.);
	float grain=fract(52.982*fract(dot(cell,vec3(.067,.00584,.0143))));
	float fine=1.-smoothstep(.00035,.0015,length(fwidth(local)));
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	ALBEDO=base*(.89+.08*(grain-.5)*fine);
	METALLIC=.46;
	ROUGHNESS=.32+.12*(grain-.5)*fine;
	SPECULAR=.38;
	CLEARCOAT=.18;
	CLEARCOAT_ROUGHNESS=.25;
	EMISSION=base*vec3(.041,.045,.059)*(.48+rim);
}
