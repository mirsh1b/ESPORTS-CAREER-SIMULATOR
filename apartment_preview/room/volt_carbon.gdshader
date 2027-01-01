shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float circuit = 0.0;
// Opt-in imported model branch. The procedural fallback still uses its
// original shader values and existing circuit registration unchanged.
uniform bool use_surface_pbr = false;
uniform sampler2D pbr_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 pbr_color_factor : source_color = vec4(1.0);
uniform bool use_roughness_map = false;
uniform sampler2D pbr_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pbr_roughness_factor = 1.0;
uniform int roughness_channel = 1;
uniform bool use_normal_map = false;
uniform sampler2D pbr_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
uniform bool use_metallic_map = false;
uniform sampler2D pbr_metallic : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pbr_metallic_factor = 0.04;
uniform int metallic_channel = 2;
float read_channel(vec4 value, int channel){
	if(channel==0){return value.r;}
	if(channel==1){return value.g;}
	if(channel==2){return value.b;}
	if(channel==3){return value.a;}
	return dot(value.rgb,vec3(.2126,.7152,.0722));
}
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	// Original batches are already in the room coordinate frame. Imported
	// desk vertices are in neutral local metres: x width, z depth.
	vec2 p=use_surface_pbr?vec2(local.z+.04,1.075-local.x):local.xz;
	float grain=fract(52.982*fract(dot(floor(p*1340.),vec2(.067,.00584))));
	float rear=clamp((p.x-.04)/.18,0.,1.);
	float fresnel=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
	ALBEDO=vec3(.69,.696,.73)*(.991+.017*grain);
	ROUGHNESS=.315+.065*grain;
	SPECULAR=.38;
	CLEARCOAT=.19;
	CLEARCOAT_ROUGHNESS=.39;
	if(use_surface_pbr){
		ALBEDO=texture(pbr_albedo,UV).rgb*pbr_color_factor.rgb;
		ROUGHNESS=pbr_roughness_factor;
		if(use_roughness_map){ROUGHNESS*=read_channel(texture(pbr_roughness,UV),roughness_channel);}
		METALLIC=pbr_metallic_factor;
		if(use_metallic_map){METALLIC*=read_channel(texture(pbr_metallic,UV),metallic_channel);}
		if(use_normal_map){NORMAL_MAP=texture(pbr_normal,UV).rgb;NORMAL_MAP_DEPTH=normal_depth;}
		SPECULAR=.29;
		CLEARCOAT=.13;
		CLEARCOAT_ROUGHNESS=.36;
	}
	// Only the satin surface close to the hidden rear channel picks up its tint.
	vec3 rgb=mix(vec3(.12,.34,.86),vec3(.64,.17,.89),smoothstep(.28,1.86,2.15-p.y));
	EMISSION=rgb*(.015+.044*fresnel)*pow(1.-rear,3.)*circuit;
}
