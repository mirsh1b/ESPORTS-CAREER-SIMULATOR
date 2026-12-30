shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Silk-screened map contours and eclipse, on a stitched woven desk mat.
// All print widths and margins are in metres.
void fragment() {
	vec2 p=(UV-.5)*vec2(1.012,.476);
	float aa=max(.00013,length(fwidth(p))*.52);
	vec2 d=abs(p)-vec2(.492,.224);
	float edge=.014-length(max(d,vec2(0.)))-min(0.,max(d.x,d.y));
	if(edge<0.) discard;
	float fade=1.-smoothstep(.00023,.001,aa);
	float knit=sin(3100.*p.x)*sin(3200.*p.y)*fade;
	vec2 q=p-vec2(.234,-.057);
	float waves=.026*sin(23.*q.x-4.*q.y)+.018*sin(39.*q.x+5.*q.y);
	float field=length(q*vec2(.69,1.36))+.76*waves+.021*sin(35.*q.y+13.*q.x);
	float contour=abs(fract(field/.013)-.5)*.013;
	float print_mask=smoothstep(-.17,.155,p.x)*(1.-smoothstep(.33,.48,length(q)));
	float hairline=(1.-smoothstep(.00025,.00047+aa,contour))*.68;
	float dist=length(q);
	float orbit=1.-smoothstep(.00055,.00094+aa,abs(dist-.066));
	float moon=1.-smoothstep(.048-aa,.048+aa,dist);
	float cut=1.-smoothstep(.044-aa,.044+aa,length(q-vec2(.008,-.006)));
	float ink=max(orbit,max(moon*(1.-cut),hairline*smoothstep(.076,.108,dist)));
	vec3 fabric=mix(vec3(.418,.412,.48),vec3(.11,.105,.15),ink*print_mask);
	fabric*=1.+knit*.10;
	float stitch=.78+.22*sin(1900.*(p.x+p.y))*fade;
	float thread=1.-smoothstep(.00085-aa,.00085+aa,abs(edge-.0026));
	ALBEDO=mix(fabric,vec3(.145,.14,.18)*stitch,thread);
	ROUGHNESS=.83+.045*knit;
	SPECULAR=.18;
}
