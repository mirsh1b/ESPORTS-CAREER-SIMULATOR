shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D portraits : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D swatches : filter_linear_mipmap, repeat_disable;
uniform vec2 drape;
uniform float dusk = 0.;
varying vec3 local;
varying vec3 dye;
varying vec3 cloth_normal;
varying flat int material_id;

// Material id is packed in the otherwise unused vertex alpha channel.
// Each articulated part still draws as a single opaque surface.
void vertex() {
	local = VERTEX;
	cloth_normal = NORMAL;
	dye = pow(max(COLOR.rgb,vec3(0.)),vec3(1.95));
	material_id = int(round(COLOR.a*10.));
	if (material_id==6 || material_id==8) {
		// Lower coat follows the forward thigh on each side. The waist stays fixed.
		float angle = mix(drape.y,drape.x,smoothstep(-.07,.07,local.z));
		float hem = smoothstep(-.035,.13,-local.y);
		float side = smoothstep(.015,.13,abs(local.x));
		float reach = material_id==6 ? .068 : .148;
		float stretch = max(0.,sign(local.x)*angle);
		VERTEX.x += sign(local.x)*reach*stretch*hem*side;
		VERTEX.z *= 1.+.065*hem*stretch;
		VERTEX.y += .033*stretch*hem*side;
	}
}

float sample_fibre(vec2 uv, vec2 tile) {
	vec2 m = abs(fract(uv*.5)*2.-1.);
	return texture(swatches, tile*.5+.008+m*.484).r;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (dot(n,VIEW)<0.) n=-n;
	NORMAL=n;
	float facing = clamp(dot(n,VIEW),0.,1.);
	float edge = pow(1.-facing,3.);
	float width = length(fwidth(local));
	float detail = 1.-smoothstep(.004,.023,width);
	vec3 base = dye;
	float ambient = .042;
	float nap = 0.;
	ROUGHNESS = .59;
	SPECULAR = .21;
	if (material_id==7) {
		base = mix(dye*.72,texture(portraits,UV).rgb,.85);
		SPECULAR = .12;
		ROUGHNESS = .76;
	} else if (material_id==1) {
		// De-lit skin scan. Fade out at the sideburns and under the jaw.
		vec3 skin = texture( portraits, UV ).rgb;
		float side = smoothstep(.007,.046,local.x)*(1.-smoothstep(.06,.074,abs(local.z)));
		float jaw = smoothstep(-.115,-.096,local.y);
		float brow = smoothstep(.005,.032,local.y);
		float shade = 1.-.24*brow-.19*smoothstep(.067,.107,-local.y);
		base = mix(dye*.65,skin,side*jaw)*shade;
		ROUGHNESS = .66;
		SPECULAR = .135;
		ambient = .076;
	} else if (material_id>=2) {
		vec3 axis = abs(normalize(cloth_normal));
		float fold = sin(local.y*78.+local.x*17.+sin(local.z*26.+local.y*12.)*1.6);
		float along = local.y+.004*fold;
		vec2 tile = vec2(0.);
		vec2 scale = vec2(2.84,3.47);
		float median = .45;
		float strength = 1.77;
		if (material_id==3) {
			tile.x=1.;
			scale=vec2(4.85,4.);
			median=.603;
			strength=2.3;
		} else if (material_id==4) {
			tile.y=1.;
			median=.46;
			strength=1.6;
		} else if (material_id==5) {
			tile=vec2(1.);
			scale=vec2(4.,3.);
			median=.3;
			strength=3.1;
		}
		float front=sample_fibre(vec2(local.z,along)*scale+.46,tile);
		float side=sample_fibre(vec2(local.x,along)*scale+.46,tile);
		float fibre=mix(front,side,smoothstep(.35,.91,axis.z));
		float shadow = 1.+(fibre-median)*strength*detail;
		// Darken valleys between quilted panels and brighten their lips.
		if (material_id==6) {
			float seam=abs(fract((local.y+.081)/.09+.5)-.5);
			shadow*=.63+.37*smoothstep(.008,.113,seam);
		}
		nap = material_id==5 ? .96 : .55;
		base *= clamp(shadow,.32,1.68)*(1.+.055*fold);
		ROUGHNESS = material_id==5 ? .46 : .84;
		SPECULAR = material_id==5 ? .32 : .15;
	}
	ALBEDO=base;
	RIM=.18*nap;
	RIM_TINT=.72;
	EMISSION=base*(ambient+.105*edge*nap+vec3(.124,.107,.099)*dusk);
}
