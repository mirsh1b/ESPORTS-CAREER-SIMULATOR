shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The LCD and hinge share the station coordinate system. Reflect only the
// panel-sized emitter, without rendering the apartment from another camera.
uniform sampler2D wallpaper : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 screen_center;
uniform vec2 screen_size = vec2(1.);
uniform float hinge = 0.;
uniform float screen_lit = 0.;
varying vec3 local_point;
varying vec3 eye;

void vertex() {
	local_point = VERTEX;
	eye = transpose(mat3(MODELVIEW_MATRIX)) * (-MODELVIEW_MATRIX[3].xyz);
}

void fragment() {
	vec3 incident = normalize(local_point - eye);
	vec3 reflected = incident * vec3(1.,1.,-1.);
	float c = cos(hinge);
	float s = sin(hinge);
	mat2 rotation = mat2(vec2(c,-s), vec2(s,c));
	reflected.xz = rotation * reflected.xz;
	vec3 start = local_point;
	start.xz = rotation * start.xz;
	float distance_to_screen = (start.x - screen_center.x) / max(.0001,-reflected.x);
	vec3 hit = start + reflected * distance_to_screen - screen_center;
	vec2 panel = vec2(.5) - hit.zy / screen_size;
	vec2 mask = smoothstep(vec2(.0),vec2(.042), min(panel,1.-panel));
	float lit = mask.x * mask.y * screen_lit * step(.0,distance_to_screen) * step(.0,reflected.z);
	vec2 edge = min(UV,1.-UV);
	float gasket = 1. - smoothstep(.01,.05,min(edge.x,edge.y));
	float fresnel = pow(1. - clamp(abs(incident.z),0.,1.),4.);
	vec3 image = textureLod(wallpaper,vec2(.36,.38) + (panel-.5)*vec2(.22,.19),3.).rgb;
	ALBEDO = vec3(.009,.013,.019) * (1.-.72*gasket);
	ROUGHNESS = .18 + .16*gasket;
	SPECULAR = .33;
	ALPHA = clamp(.45 + .29*fresnel + .4*gasket,.0,.98);
	EMISSION = lit * (1.-gasket) * (vec3(.014,.02,.036)+.085*image) * (.8+fresnel);
}
