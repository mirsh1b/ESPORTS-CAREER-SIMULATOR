shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float night = 0.0;
uniform bool late = false;
uniform sampler2D concrete : source_color, filter_linear_mipmap, repeat_enable;

float hash(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

void fragment() {
	vec2 tile=floor(UV);
	vec2 f=fract(UV);
	// Quantize the interpolated ID before hashing to keep individual suites stable.
	float block=round(COLOR.r*255.)/255.;
	float face=COLOR.g;
	float suite=hash(vec2(floor(tile.x*.5),tile.y)+block*337.);
	float pane=hash(tile+block*132.);
	vec3 plaster=mix(vec3(.24,.28,.35),vec3(.82,.64,.49),block);
	plaster*=mix(.56,1.,face)*mix(1.,.084,night);
	float endwall=step(.72,hash(vec2(tile.x,block)));
	plaster*=1.-.49*endwall;
	plaster*=.8+.2*smoothstep(.0,.06,min(f.x,1.-f.x));
	plaster*=.8+.2*smoothstep(.0,.08,min(f.y,1.-f.y));
	vec2 edge=abs(f-.5);
	vec2 aa=clamp(fwidth(UV)*.55,vec2(.01),vec2(.23));
	vec2 opening=1.-smoothstep(vec2(.29,.275)-aa,vec2(.29,.275)+aa,edge);
	vec3 glass=mix(vec3(.069,.128,.187),vec3(.31,.41,.49),pane)*mix(1.,.076,night);
	vec3 lamp=mix(vec3(1.5,.57,.16),vec3(.52,.81,1.1),smoothstep(.51,.91,suite));
	float lit=step(late ? .82 : .61,suite)*step(.11,pane);
	float curtain=smoothstep(.10,.19,edge.x+.09*(pane-.5));
	float folds=.9+.1*sin(f.x*62.+suite*12.);
	float blinds=smoothstep(.45,.48,abs(f.y-.18)+pane*.28);
	glass+=lamp*lit*(.08+night)*(.18+.82*pane)*(.43+.61*f.y);
	glass*=mix(1.,folds*.63,curtain)*(1.-blinds*.39);
	glass*=1.-.5*smoothstep(.18,.28,f.y-.5);
	float mullion=1.-smoothstep(.006,.026+aa.x,edge.x);
	mullion=max(mullion,1.-smoothstep(.002,.016+aa.y,abs(f.y-.64)));
	glass=mix(glass,plaster*.53,mullion*.64);
	float sill=(1.-smoothstep(.01,.042+aa.y,abs(f.y-.208)))*opening.x;
	vec3 ageing = texture(concrete,UV*vec2(.1,-.2)+vec2(floor(block*9.)*.1,0.)).rgb;
	vec3 wall = plaster*(.49+1.07*ageing);
	vec3 rooms = glass*mix(vec3(.57),vec3(1.37),smoothstep(.04,.48,ageing.r));
	ALBEDO=mix(wall,rooms,opening.x*opening.y)+sill*plaster*.31;
}
