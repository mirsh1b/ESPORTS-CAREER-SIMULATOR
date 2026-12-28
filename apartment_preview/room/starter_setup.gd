extends RefCounted

## T1. Coordinates are in the same frame as the keyboard and mouse contacts.
const Audio:=preload("res://apartment_preview/room/starter_audio.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const BLACK:=Color("171820")
const RUBBER:=Color("282831")
const STEEL:=Color("a7a9b0")
const RED:=Color("b51320")
const BASE:=Vector3(.428,.755,.665)
const CORD:=Vector3(.401,.756,.072)

# Strokes in the local tangent plane. The fabric shows through the open
# counters and between letters, even when viewed up close.
const STITCHES:={
	"D":[[0,0,6,0,8,2,8,6,6,8,0,8,0,0]],
	"X":[[0,0,8,8],[0,8,8,0]],
	"R":[[0,8,0,0,7,0,8,1,8,3,7,4,0,4],[4,4,8,8]],
	"A":[[0,8,4,0,8,8],[2,5,6,5]],
	"C":[[8,0,1,0,0,1,0,7,1,8,8,8]],
	"E":[[8,0,0,0,0,8,8,8],[0,4,7,4]],
	"H":[[0,0,0,8],[8,0,8,8],[0,4,8,4]],
	"Y":[[0,0,4,4,8,0],[4,4,4,8]],
	"P":[[0,8,0,0,7,0,8,1,8,3,7,4,0,4]]
}

static func embroidery(d,p:Vector3,right:Vector3,down:Vector3,label:String,unit:float,curve:=0.) -> void:
	var center:=(label.length()-1)*5.75+4.
	var normal:=down.cross(right)
	for i in label.length():
		var red:=label=="HYPER" or i==2
		var tint:=Color("ec273b") if red else Color("dce0e7")
		# Follow the cushion's arc with a tangent plane for each letter.
		var x:=(i*11.5-center+4.)*unit
		var tangent:=(right+normal*(2.*curve*x)).normalized()
		var base:=p+right*x+normal*(curve*x*x)-tangent*(2.4*unit)-down*(4.*unit)
		for path:Array in STITCHES[label[i]]:
			_stroke(d,base,tangent,down,path,tint,unit,1.65)

static func _stroke(d,p:Vector3,x:Vector3,y:Vector3,path:Array,tint:Color,unit:float,width:float) -> void:
	var normal:=y.cross(x)
	var last:=p
	for j in range(0,path.size(),2):
		var pos:Vector3=p+unit*(x*(path[j]-.4*path[j+1])+y*path[j+1])
		if j>0:
			var dir:=(pos-last).normalized()
			d.panel((last+pos)*.5,pos-last+dir*unit*.65,dir.cross(normal)*unit*width,"starter_thread",tint)
		last=pos

static func wallpaper(d,p:Vector3,size:Vector2) -> void:
	d.panel(p,X*size.x,-Y*size.y,"starter_photo")

# Soft occlusion baked into the stationary furniture vertices. Material and
# room lighting stay live, with no additional shadow maps or per-frame updates.
static func _shade_top(d,x:float,z:float) -> float:
	var occlusion:=.37*exp(-z*10.)
	var mat:=Vector2(absf(x-.008)-.4,absf(z-.494)-.177).max(Vector2.ZERO)
	occlusion+=.32*exp(-mat.length()*74.)
	if d.top_case:
		var footprint:=Vector2(absf(x-.594)-.126,maxf(.29-z,0.)).max(Vector2.ZERO)
		occlusion+=.49*exp(-footprint.length()*12.)
	if not d.gear.has("secondary") and d.gear.get("monitor",0)<2:
		occlusion+=.27*exp(-Vector2(x+.7,z-.22).length_squared()*71.)
		occlusion+=.23*exp(-Vector2(x+.49,z-.21).length_squared()*65.)
		occlusion+=.18*exp(-Vector2(x-.377,z-.2).length_squared()*82.)
	if d.gear.has("monitor"):
		occlusion+=.19*exp(-Vector2(x*2.,(z-.24)*5.).length_squared()*2.)
	return minf(.75,occlusion)

static func top(d,p:Vector3,width:float) -> void:
	d.box(p,Vector3(width,.038,.695),"starter_maple",Color("eac39b"),.005)
	# Edge-glued strips. Grain is continuous along each stave and the side
	# bevel catches a separate highlight from the window.
	for j in 10:
		var x:=-width*.5+.005
		for i in 3:
			var length:=width*.5-.005-x if i==2 else .38+.135*((i+2*j)%3)
			var hue:=float((j*7+i*3)%11)/10.
			var tint:=Color("f9d8b7").lerp(Color("efc398"),hue)
			var pts:=PackedVector3Array()
			var colors:=PackedColorArray()
			var rows:=ceili(length/.022)
			for k in rows+1:
				var px:=x+length*(1.-float(k)/rows)
				for m in 5:
					var z:=.005+(j+m*.25)*.0685
					pts.append(Vector3(px,.75517,z))
					var joint:=.05 if k==0 or k==rows or m==0 or m==4 else 0.
					colors.append(tint.darkened(_shade_top(d,px,z)+joint))
			d.drape(pts,5,"starter_maple",tint,Rect2(.137*i+.054*j,.123*j,.27,length*2.08),false,colors)
			x+=length
	# End grain and a narrow shadow line at the underside of the glued slab.
	for j in 10:
		var tint:=Color("e9be8e").darkened(.026*((j*7)%4))
		for s:float in [-1.,1.]:
			d.panel(Vector3(s*(width*.5+.0001),.736,.03925+j*.0685),-Z*s*.0685,-Y*.028,"starter_maple",tint,Rect2(j*.12,.02,.28,.14))
	d.panel(Vector3(0,.736,.6951),Y*.028,X*(width-.01),"starter_maple",Color("e5bc9b"),Rect2(0,0,.1,3.8))
	d.box(Vector3(0,.714,.348),Vector3(width-.055,.007,.639),"starter_maple",Color("c89b73"),.003)
	d.shade(Vector3(0,.0013,.345),width+.21,.91,.34)
	if d.top_case:d.shade(Vector3(.594,.75564,.49),.324,.537,.57)

static func foot(d,x:float) -> void:
	var steel:=Color("454853")
	var shell:=Color("333742")
	d.shade(Vector3(x,.0016,.351),.161,.776,.53)
	d.box(Vector3(x,.03,.353),Vector3(.071,.037,.618),"starter_satin",shell,.012)
	for z in [.086,.619]:
		var pin:=Vector3(x,.002,z)
		d.cylinder(pin,pin+Y*.012,.029,"rubber",BLACK,24,.024)
		d.ring(pin+Y*.012,Y,.023,.0012,"metal",steel,24,7)
		d.cylinder(pin+Y*.046,pin+Y*.048,.006,"metal",steel,8)
		d.cylinder(pin+Y*.048,pin+Y*.0485,.003,"rubber",BLACK,6)
	d.box(Vector3(x,.51,.31),Vector3(.064,.392,.087),"starter_satin",steel,.008)
	d.box(Vector3(x,.223,.31),Vector3(.076,.385,.099),"starter_satin",shell,.01)
	for h in [.055,.407]:
		d.box(Vector3(x,h,.31),Vector3(.081,.015,.103),"rubber",BLACK,.006)
	d.box(Vector3(x,.697,.338),Vector3(.073,.036,.568),"starter_satin",shell,.006)
	for z in [.116,.557]:
		d.cylinder(Vector3(x,.675,z),Vector3(x,.68,z),.008,"metal",STEEL,8)
	d.collider("GamingLeg",Vector3(x,.37,.31),Vector3(.077,.70,.103))

static func wall(d,gear:Dictionary) -> void:
	var tint:=Color("e6e3db")
	var pts:=PackedVector3Array()
	var colors:=PackedColorArray()
	var tower:bool=gear.has("case")
	for j in 53:
		var y:=2.555-2.49*j/52.
		for i in 49:
			var x:=-1.042+2.114*i/48.
			var dark:=.32*exp(-absf(y-.735)*12.)*(1.-smoothstep(.77,.94,absf(x)))
			dark+=.34*(1.-smoothstep(.08,.75,y))*(1.-smoothstep(.76,1.,absf(x)))
			dark+=.24*exp(-maxf(0.,1.072-x)*8.)
			if tower:
				var dst:=Vector2(absf(x-.61)-.105,absf(y-1.)-.18).max(Vector2.ZERO)
				dark+=.27*exp(-dst.length()*9.)
			dark+=.15*exp(-Vector2(x*2.,(y-1.)*3.4).length_squared())
			pts.append(Vector3(x,y,.0012))
			colors.append(tint.darkened(minf(.64,dark)))
	d.drape(pts,49,"starter_plaster",tint,Rect2(0,0,3.8,4.4),false,colors)

static func mount(d,p:Vector3) -> void:
	var base:=Vector3(-.161,.755,.044)
	var a:=base+Y*.23
	var b:=Vector3(-.312,.971,.133)
	var c:=p-Z*.092
	d.box(base+Y*.007,Vector3(.107,.014,.088),"metal",BLACK,.004)
	d.cylinder(base,base+Y*.274,.017,"metal",STEEL,28)
	d.shade(base+Y*.00056,.18,.13,.69)
	for h in [.024,.185,.266]:
		d.ring(base+Y*h,Y,.018,.0025,"starter_satin",BLACK,28,8)
	for joint:Vector3 in [a,b,c]:
		d.ring(joint-Y*.025,Y,.027,.0012,"metal",STEEL,28,6)
		d.ring(joint+Y*.019,Y,.027,.001,"starter_satin",Color("494d57"),28,6)
		d.cylinder(joint-Y*.033,joint+Y*.033,.027,"plastic",BLACK,24)
		d.cylinder(joint+Y*.033,joint+Y*.035,.014,"metal",STEEL,24)
	for link in [[a,b],[b,c]]:
		var axis:Vector3=link[0].direction_to(link[1])
		d.cylinder(link[0],link[1],.021,"metal",STEEL,32)
		for f in [.19,.81]:
			d.ring(link[0].lerp(link[1],f),axis,.021,.0021,"starter_satin",RUBBER,28,6)
		d.cylinder(link[0]-Y*.017,link[1]-Y*.017,.009,"plastic",BLACK,12)
	d.cylinder(c,p-Z*.05,.022,"metal",BLACK,20)
	d.tube([c-Y*.02,b-Y*.025,a-Y*.03,base+Y*.018,CORD],.003,"rubber",BLACK,8,4)

static func accessories(d) -> void:
	_mat(d)
	_lamp(d)
	var crowded:bool=d.gear.has("secondary") or d.gear.get("monitor",0)>=2
	if not crowded:
		Audio.speaker(d,Vector3(-.704,.755,.229),.32,CORD)
		Audio.speaker(d,Vector3(.369,.755,.198),-.23,CORD)
		Audio.headphones(d,Vector3(-.497,.755,.212))
		_phone(d,Vector3(-.34,.755,.271))
	else:
		Audio.headphones(d,Vector3(-.64,.755,.509))
		_phone(d,Vector3(-.483,.755,.505))
	_boom(d)

# Tapered cross sections around the switch. The moving WASD keys use
# exactly the same origin and travel as the plain desk.
static func keycap(d,p:Vector3,w:float,depth:float,uv:Rect2) -> void:
	var rim:=PackedVector3Array()
	var colors:=PackedColorArray()
	for band in [Vector3(.0,-.0052,.45),Vector3(.0005,-.0037,1.),
			Vector3(.00135,.0042,.89),Vector3(.00188,.00525,1.0)]:
		for i in 4:
			var a:=i*PI*.5
			var c:=p+Vector3(signf(cos(a+.7))*(w*.5-band.x-.001),band.y,
				signf(sin(a+.7))*(depth*.5-band.x-.001))
			for j in 3:
				var t:=a+PI*j*.25
				rim.append(c+.001*Vector3(cos(t),0,sin(t)))
				colors.append(Color("38373e").darkened(1.-band.z))
		rim.append(rim[rim.size()-12])
		colors.append(colors[-1])
	d.drape(rim,13,"plastic",BLACK,Rect2(0,0,.4,.22),true,colors)
	# Shallow cylindrical dish. Preserve the switch centre and the key's atlas UV.
	var cap:=PackedVector3Array()
	for j in 3:
		for i in 5:
			var u:=i*.5-1.
			var dip:=.00063*(1.-u*u)*(1.-absf(j-1.))
			cap.append(p+Vector3((w-.00355)*u*.5,.00525-dip,(depth-.00355)*(j-1)*.5))
	d.drape(cap,5,"starter_keys",Color.WHITE,uv)
	d.box(p-Y*.0046,Vector3(w+.00025,.0013,depth+.00025),"tournament_light",Color("b20d14"))

static func mouse(d) -> void:
	# Two thumb switches and rubber grip ribs follow the moving mouse shell.
	for z in [-.013,.002]:
		var edge:Vector3=d._mouse_point(-1.11,z)
		d.push(edge,Basis(Z,.45))
		d.box(Vector3.ZERO,Vector3(.004,.006,.013),"starter_satin",Color("595d6b"),.0016)
		d.pop()
	for side:float in [-1.,1.]:
		for i in 10:
			var z:=.005+i*.0026
			var a:Vector3=d._mouse_point(side*1.16,z)
			var b:Vector3=d._mouse_point(side*1.51,z+.004)
			d.cylinder(a,b,.00064,"rubber",Color("444851"),6)
		d.ring(Vector3(side*.0036,.026,-.026),X,.0075,.00076,"tournament_light",RED,24,6)
		var arc:=PackedVector3Array()
		for j in 15:
			arc.append(d._mouse_point(side*(.65+j*.057),.006)+Y*.0005)
		d.tube(arc,.00072,"starter_satin",Color("777b83"),6)
	var dpi:Vector3=d._mouse_point(0.,-.006)
	d.box(dpi,Vector3(.007,.003,.01),"starter_satin",Color("64656d"),.0014)
	for s:float in [-1.,1.]:
		var stripe:=PackedVector3Array()
		for j in 9:
			stripe.append(d._mouse_point(s*(.19-j*.019),.021+j*.001)+Y*.00042)
		d.tube(stripe,.00088,"tournament_light",Color("d72932"),6)

static func _mat(d) -> void:
	var p:=Vector3(.008,.757,.494)
	d.shade(p-Y*.0014,.856,.404,.58)
	# These contacts sit above the fabric instead of disappearing into the wood.
	var surface:=.75917
	d.shade(Vector3(.303,surface,.528),.111,.16,.66,true)
	d.shade(Vector3(.303,surface+.00005,.528),.084,.127,.64,true)
	d.shade(Vector3(-.036,surface,.531),.534,.217,.59)
	d.shade(Vector3(-.036,surface+.00005,.531),.48,.183,.73)
	# Follow the stitched edge with the fabric and rubber backing.
	var seam:=PackedVector3Array()
	var backing:=PackedVector3Array()
	var face=d._batch("starter_felt")
	var start:int=face.points.size()
	var origin:Vector3=d._place*(p+Y*.00195)
	var normal:Vector3=d._place.basis*Y
	var tangent:Vector3=d._place.basis*X
	var tint:=Color("434a5c")
	face.add(origin,normal,tangent,Vector2(1.6,.72),tint)
	for i in 4:
		var a:=i*PI*.5
		var c:=Vector3(signf(cos(a+.7))*.38,0,signf(sin(a+.7))*.158)
		for j in 10:
			var t:=a+PI*j/18.
			var q:=c+.02*Vector3(cos(t),0,sin(t))
			seam.append(p+q+Y*.00195)
			face.add(origin+d._place.basis*q,normal,tangent,Vector2(1.6,.72)+Vector2(q.x,q.z)*4.,tint)
			var n:=i*10+j
			face.tri(start,start+n+1,start+(n+1)%40+1)
	seam.append(seam[0])
	for point in seam:backing.append(point-Y*.0037)
	backing.append_array(seam)
	d.drape(backing,seam.size(),"rubber",BLACK,Rect2(0,0,1,1),true)
	d.tube(seam,.00132,"starter_thread",Color("272936"),8)
	var mark:=p+Vector3(.297,.00235,.126)
	embroidery(d,mark,X,Z,"HYPER",.0014)
	var cross_mark:=mark+X*.043
	_stroke(d,cross_mark,X,Z,[-17,-11,-7,-7,0,-1,6,6,9,13],Color("dde4ef"),.0012,2.1)
	_stroke(d,cross_mark,X,Z,[-20,12,-7,5,0,0,6,-6,9,-12],Color("e9eef4"),.0012,2.6)

static func _phone(d,p:Vector3) -> void:
	d.push(p,Basis(Y,.18))
	d.shade(Y*.00065,.113,.103,.58)
	d.box(Y*.006,Vector3(.084,.012,.067),"metal",STEEL,.005)
	d.box(Y*.014+Z*.023,Vector3(.074,.01,.012),"rubber",RUBBER,.004)
	d.box(Vector3(0,.042,-.017),Vector3(.05,.074,.009),"starter_satin",RUBBER,.004)
	d.tube([Vector3(0,.008,-.027),Vector3(-.003,.003,-.06),Vector3(-.064,.003,-.113),Vector3(-.074,.003,-.19)],.00155,"rubber",BLACK,8,4)
	d.push(Y*.079,Basis(X,-.27))
	d.box(Vector3.ZERO,Vector3(.071,.145,.01),"metal",RUBBER,.004)
	d.box(Z*.005,Vector3(.068,.142,.002),"starter_phone",Color("10111b"),.001)
	d.box(Y*.066+Z*.006,Vector3(.015,.002,.001),"metal",RUBBER)
	d.ring(Vector3(-.014,.066,.0061),Z,.0016,.00044,"metal",STEEL,16,5)
	d.box(Vector3(0,-.066,.0061),Vector3(.018,.001,.0002),"metal",STEEL)
	d.box(Vector3(-.0356,.031,0),Vector3(.0014,.022,.003),"metal",STEEL,.0006)
	d.pop()
	d.pop()

# Keep the real switch by the back-left corner, independent of PC power.
static func _lamp(d) -> void:
	var p:=Vector3(-.609,.755,.214)
	d.cylinder(p,p+Y*.026,.026,"metal",BLACK,24)
	d._moving_begin("Rocker")
	d.cylinder(p+Y*.025,p+Y*.034,.021,"metal",STEEL,24)
	d.ring(p+Y*.034,Y,.013,.001,"bulb",Color.WHITE,24,6)
	d._moving_end()
	var head:=Vector3(.544,1.483,.012)
	d.cylinder(head,head+Z*.046,.048,"metal",STEEL,28,.022)
	var end:=head+Vector3(-.009,.095,.044)
	d.lathe(end,[Vector2(.016,-.095),Vector2(.019,-.082),Vector2(.028,-.071),
		Vector2(.043,-.043),Vector2(.053,-.012),Vector2(.055,0),Vector2(.052,.002),Vector2(.048,-.008)],"metal",Color("b8bcc3"),48)
	d.ring(end-Y*.078,Y,.022,.002,"starter_satin",BLACK,32,8)
	d.ring(head+Z*.008,Z,.044,.002,"metal",STEEL,36,6)
	d.ring(end,Y,.055,.0018,"metal",STEEL,36,6)
	d.cylinder(end,end+Y*.001,.050,"lamp_lining",Color("ffefdd"),28)
	d.tube([head,Vector3(.661,1.32,.014),Vector3(.633,.758,.013),CORD],.002,"rubber",RUBBER,7,5)
	var spot:=SpotLight3D.new()
	d.root.add_child(spot)
	d.desk_light=spot
	var from:Vector3=d._place*(end+Z*.118)
	spot.transform=Transform3D(Basis.looking_at(d._place*Vector3(0,.78,.47)-from,Y),from)
	spot.spot_angle=65.
	spot.spot_range=1.98
	spot.light_color=Color("ffdfbd")
	spot.light_energy=.84
	spot.light_size=.13
	spot.shadow_enabled=RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.has_feature("mobile")
	spot.shadow_bias=.013
	spot.shadow_normal_bias=.34
	spot.shadow_blur=1.55
	spot.light_specular=.36
	var bounce:=OmniLight3D.new()
	d.root.add_child(bounce)
	d.desk_bounce=bounce
	bounce.position=d._place*Vector3(.44,1.59,.195)
	bounce.omni_range=1.48
	bounce.omni_attenuation=1.46
	bounce.light_specular=.13
	bounce.light_color=Color("ffdaaf")
	bounce.light_energy=.43

static func _boom(d) -> void:
	var pivot:=BASE+Y*.041
	d.cylinder(BASE,pivot,.031,"metal",BLACK,32,.012)
	d.ring(BASE+Y*.004,Y,.028,.0016,"metal",STEEL,28,6)
	d._moving_begin("MicArm")
	var elbow:=pivot+Vector3(.006,.397,-.067)
	var tip:=pivot+Vector3(-.102,.22,-.221)
	var path:=[pivot,elbow,tip]
	for j in 2:
		var a:Vector3=path[j]
		var b:Vector3=path[j+1]
		var side:=a.direction_to(b).cross(X).normalized()
		for s:float in [-1.,1.]:
			var offset:=side*.011*s
			d.cylinder(a+offset,b+offset,.006,"metal",BLACK,8)
		var spring:=a.lerp(b,.25)
		d.cylinder(a,spring,.002,"metal",STEEL,8)
		d.cylinder(spring,a.lerp(b,.75),.004,"metal",RUBBER,10)
		for i in 23:
			d.ring(spring.lerp(a.lerp(b,.75),i/23.),a.direction_to(b),.004,.00065,"metal",Color("55555f"),8,4)
	for joint:Vector3 in path:
		d.cylinder(joint-X*.014,joint+X*.014,.021,"plastic",BLACK,24)
		d.cylinder(joint-X*.016,joint+X*.016,.007,"metal",STEEL,16)
		d.cylinder(joint-X*.018,joint-X*.016,.004,"metal",RUBBER,6)
		d.ring(joint-X*.0145,X,.011,.0009,"metal",Color("666872"),24,5)
	d.tube([pivot,elbow,tip,tip-Y*.061,tip-X*.024-Y*.076],.002,"rubber",BLACK,8,2)
	d.push(tip-X*.035,Basis(Z,-.25))
	d.lathe(Vector3.ZERO,[Vector2(.014,-.076),Vector2(.02,-.074),Vector2(.022,-.067),
		Vector2(.022,.014),Vector2(.024,.018),Vector2(.024,.022)],"starter_satin",Color("31323b"),40)
	for h in [-.069,-.064,.013,.018]:
		d.ring(Y*h,Y,.022,.0009,"metal",Color("61636d"),32,6)
	d.cylinder(Z*.021-Y*.012,Z*.026-Y*.012,.006,"rubber",RUBBER,20)
	d.ring(Z*.026-Y*.012,Z,.0057,.00055,"metal",STEEL,20,6)
	d.box(Z*.0263-Y*.009,Vector3(.0007,.003,.0004),"metal",STEEL)
	d.cylinder(Y*.022,Y*.071,.025,"speaker_cone",RUBBER,32)
	d.ellipsoid(Y*.071,Vector3(.025,.013,.025),"speaker_cone",RUBBER,24,12)
	for i in 16:d.ring(Y*(.024+i*.003),Y,.025,.00054,"starter_satin",Color("656873"),28,5)
	for i in 16:
		var rail:=Basis(Y,TAU*i/16.)*X*.025
		d.cylinder(rail+Y*.023,rail+Y*.072,.00058,"metal",BLACK,5)
	d.ring(Y*.021,Y,.024,.0014,"metal",STEEL,28,6)
	d.cylinder(-Y*.081,-Y*.074,.012,"metal",RUBBER,16)
	d.cylinder(-Y*.096,-Y*.081,.007,"rubber",BLACK,16)
	d.tube([-Y*.096,-Y*.117,Vector3(.041,-.10,.002),Vector3(.04,-.016,0)],.002,"rubber",BLACK,8,7)
	for h in [-.028,.002]:
		d.ring(Y*h,Y,.042,.002,"metal",BLACK,36,6)
	for i in 8:
		var a:=Basis(Y,TAU*i/8.)*X
		d.cylinder(a*.042-Y*.028,a*.022+Y*.004,.001,"rubber",RUBBER,6)
	d.pop()
	d._moving_end()

static func swing(d,opening:float) -> void:
	# Batches already include DESK_POSE. Rotate around the clamp in that frame.
	var pivot:Vector3=d.DESK_POSE+Basis(Y,PI*.5)*BASE
	var turn:=Basis(Y,1.45*smoothstep(0.,.39,opening))
	d.moving_parts.MicArm.transform=Transform3D(turn,pivot-turn*pivot)
