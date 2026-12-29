shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float night = 0.0;
uniform bool projected = false;
uniform bool late = false;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

float hash(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

void vertex() {
	if (projected) {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
		bool side = abs(NORMAL.x)>abs(NORMAL.z);
		UV = vec2((side ? p.z : p.x)/2.64,(p.y+42.825)/2.85);
		COLOR.rg = vec2(side ? .57 : .49,side ? .21 : .88);
	}
}

void fragment() {
	vec2 cell = floor(UV);
	vec2 local = fract(UV);
	float block = round(COLOR.r*255.);
	float room = hash(cell+block);
	float suite = hash(vec2(floor(cell.x*.5),cell.y)+block);
	bool masonry = mod(block,5.)<2.;
	vec2 grid = vec2(masonry ? 7. : 10.,5.);
	vec2 scale = vec2(1.,masonry ? .938 : 1.)/grid;
	vec2 id = mod(vec2(cell.x+block,-cell.y+floor(block*.17)),grid);
	if (masonry) id = floor(vec2(hash(cell+block+17.),room)*grid);
	vec2 uv = (id+vec2(local.x,1.-local.y))*scale;
	vec2 dx = dFdx(UV)*scale*vec2(1.,-1.);
	vec2 dy = dFdy(UV)*scale*vec2(1.,-1.);
	vec3 art;
	if (masonry) art = textureGrad(brick,uv,dx,dy).rgb;
	else art = textureGrad(concrete,uv,dx,dy).rgb;
	vec3 tint = mix(vec3(.71,.81,1.),vec3(1.,.85,.68),hash(vec2(block,17.)));
	vec3 sky = mix(vec3(.85,.94,1.),vec3(.073,.112,.213),night);
	float bounce = mix(.55,1.14,COLOR.g)*mix(.6,1.,smoothstep(.0,3.,UV.y));
	vec2 edge = abs(local-.5);
	float frame = (1.-smoothstep(.27,.38,edge.x))*(1.-smoothstep(masonry ? .31 : .21,masonry ? .42 : .31,edge.y));
	float warm = smoothstep(.015,.23,art.r-art.b);
	float lit = max(step(late ? .85 : .62,suite)*step(.15,room),warm*(late ? .18 : .86));
	vec3 lamp = mix(vec3(1.55,.72,.24),vec3(.57,.86,1.12),smoothstep(.75,.91,room));
	float shade = .47+.53*smoothstep(.04,.31,local.y);
	vec3 interior = lamp*lit*frame*shade*(.035+1.9*night)*(.04+art.g*1.6);
	ALBEDO = art*tint*sky*bounce + interior;
}
