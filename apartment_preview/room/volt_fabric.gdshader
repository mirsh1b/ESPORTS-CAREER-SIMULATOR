shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec2 p = UV;
	float x = abs(2.*p.x-1.);
	float edge = x + .24*p.y;
	float yarn = 1.-smoothstep(.002,.009,length(fwidth(p)));
	float mesh = sin(540.*p.x)*sin(800.*p.y)*yarn;
	float v = p.y + x*.32;
	float tonal = smoothstep(.28,.92,x)*(.54+.46*sin(v*64.));
	vec3 cloth = vec3(.009,.011,.016) * (1. + mesh*.32 + tonal*.9);
	vec3 ink = COLOR.rgb;
	float band = smoothstep(.965,.978,edge);
	float stripe = 1.-smoothstep(.009,.025,abs(edge-.92));
	float yoke = 1.-smoothstep(.025,.037,p.y-.075*x);
	float hem = 1.-smoothstep(.004,.01,abs(p.y-.963));
	float accent = max(max(band*.47,stripe),max(yoke,hem*.58));
	ALBEDO = mix(cloth,ink*.68,accent);
	ROUGHNESS=.79;
	SPECULAR=.18;
}
