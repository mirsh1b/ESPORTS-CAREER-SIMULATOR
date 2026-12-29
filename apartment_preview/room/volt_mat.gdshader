shader_type spatial;
// A stitched cloth edge, a low-contrast lightning print and a weave which
// fades out before it can shimmer as the first-person camera moves away.
float strike(vec2 p, vec2 a, vec2 b, vec2 c, float aa) {
	vec2 x = b-a;
	vec2 y = c-b;
	vec2 z = a-c;
	float side = sign(x.x*y.y-x.y*y.x);
	float d = min(min(dot(normalize(vec2(-x.y,x.x)),p-a)*side,
		dot(normalize(vec2(-y.y,y.x)),p-b)*side),dot(normalize(vec2(-z.y,z.x)),p-c)*side);
	return smoothstep(-aa,aa,d);
}
void fragment() {
	vec2 p = (UV-.5)*vec2(1.012,.476);
	float aa = max(.0001,length(fwidth(p))*.48);
	vec2 d = abs(p) - vec2(.492,.224);
	float edge = .014-length(max(d,vec2(0.)))-min(0.,max(d.x,d.y));
	if (edge<0.) discard;
	float fade = 1.-smoothstep(.00025,.0013,aa);
	float knit = sin(3100.*p.x)*sin(3200.*p.y);
	vec3 fabric = vec3(.016,.016,.020)*(1.+.17*knit*fade);
	float print = strike(p,vec2(-.059,.238),vec2(.201,.132),vec2(.013,.238),aa);
	print += strike(p,vec2(.025,.238),vec2(.262,.076),vec2(.085,.186),aa);
	print += strike(p,vec2(.123,.159),vec2(.323,.061),vec2(.172,.124),aa);
	print += strike(p,vec2(.09,.238),vec2(.245,.128),vec2(.118,.238),aa);
	fabric += vec3(.015,.016,.020)*min(print,1.);
	float stitch = .78+.22*sin(1900.*(p.x+p.y))*fade;
	float thread = 1.-smoothstep(.00085-aa,.00085+aa,abs(edge-.0026));
	ALBEDO = mix(fabric,vec3(.33,.405,.018)*stitch,thread);
	ROUGHNESS = .87;
	SPECULAR = .155;
}
