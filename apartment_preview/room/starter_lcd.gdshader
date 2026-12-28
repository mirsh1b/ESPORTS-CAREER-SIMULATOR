shader_type spatial;
render_mode unshaded;

// Only the artwork comes from the store image. The desktop chrome is drawn
// in panel UVs, so tiny features don't inherit the camera's compression.
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

float rect(vec2 p, vec2 extent, vec2 aa) {
	vec2 coverage = smoothstep(-aa, aa, extent - abs(p));
	return coverage.x * coverage.y;
}

void fragment() {
	vec2 uv = UV;
	vec2 left = mix(vec2(255.,239.), vec2(298.,424.), uv.y);
	vec2 right = mix(vec2(505.,193.), vec2(524.,340.), uv.y);
	vec3 sample_rgb = texture(photo, mix(left,right,uv.x) / vec2(1080.,810.)).rgb;
	vec3 bg = mix(vec3(.021,.029,.052), vec3(.064,.101,.149), 1.-uv.x);
	bg *= .73 + .36 * (1.-length(uv-.5));
	float contrast = max(sample_rgb.r - sample_rgb.b * .54, sample_rgb.g * .85);
	float artwork = smoothstep(.124,.24,contrast) * smoothstep(.085,.17,uv.x) * (1.-smoothstep(.93,.975,uv.y));
	vec3 col = mix(bg, sample_rgb, artwork);
	vec2 pixel = uv * vec2(1920.,1080.);
	vec2 aa = max(fwidth(pixel)*.55, vec2(.5));
	vec2 tile = floor(pixel / vec2(66.,89.));
	vec2 icon = mod(pixel, vec2(66.,89.)) - vec2(33.,36.);
	if ((tile.x == 0. && tile.y < 10.) || (tile.x == 1. && tile.y < 4.)) {
		float id = mod(tile.y + tile.x * 2., 4.);
		vec3 hue = id < 1. ? vec3(.2,.62,.97) : (id < 2. ? vec3(.95,.62,.12) : (id < 3. ? vec3(.85,.89,.97) : vec3(.86,.12,.08)));
		col = mix(col, hue, rect(icon, vec2(15.,14.), aa));
		col = mix(col, vec3(.91), rect(icon+vec2(0.,3.),vec2(10.,5.),aa)*.88);
		col = mix(col, vec3(.71), rect(icon-vec2(0.,25.),vec2(19.+id*2.,1.7),aa));
	}
	col = mix(col,vec3(.007,.012,.022),smoothstep(1041.-aa.y,1041.+aa.y,pixel.y));
	if (pixel.x < 520.) {
		vec2 app = vec2(mod(pixel.x,40.)-20.,pixel.y-1060.);
		vec3 hue = .52 + .42*cos(floor(pixel.x/40.)*2.7 + vec3(1.,3.,5.));
		col = mix(col,hue,rect(app,vec2(9.),aa));
	}
	col += vec3(.53,.69,.8)*rect(pixel-vec2(1840.,1060.),vec2(49.,3.),aa);
	float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO = col + vec3(.044,.055,.071)*fresnel + .009*uv.x;
}
