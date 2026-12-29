shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float dusk = 0.;
uniform float road_width = 6.65;
uniform float lane_width = 3.325;
uniform float road_length = 78.;
uniform bool cross_street = false;
uniform sampler2D frontage : source_color, filter_linear_mipmap, repeat_enable;

float hash(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float surface(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}

void fragment() {
	vec2 q = cross_street ? UV.yx : UV;
	vec2 p = (q-.5)*vec2(road_length,road_width);
	float broad = surface(p*vec2(.38,1.35));
	float pits = surface(p*vec2(1.7,4.9));
	float grain = surface(p*vec2(8.,19.));
	float edge = road_width*.5-abs(p.y);
	float line = abs(mod(p.y+road_width*.5+.047*(broad-.5),lane_width)-lane_width*.5);
	float tracks = 1.-smoothstep(.085,.29,abs(line-.78));
	float snow = 1.-smoothstep(.07,.49,edge+.44*(pits-.5)+.17*grain);
	float water = smoothstep(.44,.8,.58*broad+.27*pits+.19*grain+.082*tracks);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec2 reflected = vec2(atan(ray.x,ray.z)*.73,ray.y*1.68);
	reflected += vec2(.012*(pits-.5),.074*(grain-.5)+.041*broad);
	vec3 block = textureLod(frontage,reflected,3.8).rgb;
	vec3 sky = mix(vec3(.32,.43,.6),vec3(.026,.062,.141),dusk);
	vec3 colour = sky*(.41+.63*grain) + block*mix(.44,.18,dusk);
	colour += vec3(.39,.17,.052)*dusk*smoothstep(.033,.22,block.r-block.b);
	colour = mix(colour,mix(vec3(.69,.75,.81),vec3(.087,.132,.24),dusk),snow);
	float fade = smoothstep(.0,.032,min(q.x,1.-q.x));
	ALBEDO = colour;
	ALPHA = fade*clamp(.055+.32*water+.085*tracks+snow*.59,.0,.68);
}
