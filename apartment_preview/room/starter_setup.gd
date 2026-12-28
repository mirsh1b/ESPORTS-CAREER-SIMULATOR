extends RefCounted

## T1. Coordinates are in the same frame as the keyboard and mouse contacts.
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

# Sample inside the monitor bevel. A grid avoids a visible diagonal seam.
static func wallpaper(d,p:Vector3,size:Vector2) -> void:
	var corners:PackedVector2Array=[Vector2(255,239),Vector2(505,193),Vector2(524,340),Vector2(298,424)]
	var batch=d._batch("starter_photo")
	var start:int=batch.points.size()
	var across:Vector3=d._place.basis*X*size.x
	var down:Vector3=d._place.basis*(-Y)*size.y
	var normal:=down.cross(across).normalized()
	var count:=12
	var first:Vector3=d._place*p-(across+down)*.5
	for j in count+1:
		var b:=float(j)/count
		var left:=corners[0].lerp(corners[3],b)
		var right:=corners[1].lerp(corners[2],b)
		for i in count+1:
			var a:=float(i)/count
			var uv:=left.lerp(right,a)/Vector2(1080,810)
			batch.add(first+a*across+b*down,normal,across.normalized(),uv,Color.WHITE)
			if i<count and j<count:
				var k:=start+j*(count+1)+i
				batch.face(k,k+1,k+count+2,k+count+1)

# Soft occlusion baked into the stationary furniture vertices. Material and
# room lighting stay live, with no additional shadow maps or per-frame updates.
static func _shade_top(d,x:float,z:float) -> float:
	var occlusion:=.23*exp(-z*14.)
	var mat:=Vector2(absf(x-.008)-.4,absf(z-.494)-.177).max(Vector2.ZERO)
	occlusion+=.21*exp(-mat.length()*87.)
	if d.top_case:
		var footprint:=Vector2(absf(x-.594)-.126,maxf(.29-z,0.)).max(Vector2.ZERO)
		occlusion+=.49*exp(-footprint.length()*12.)
	if not d.gear.has("secondary") and d.gear.get("monitor",0)<2:
		occlusion+=.27*exp(-Vector2(x+.7,z-.22).length_squared()*71.)
		occlusion+=.23*exp(-Vector2(x+.49,z-.21).length_squared()*65.)
		occlusion+=.18*exp(-Vector2(x-.377,z-.2).length_squared()*82.)
	return minf(.68,occlusion)

static func top(d,p:Vector3,width:float) -> void:
	d.box(p,Vector3(width,.038,.695),"starter_maple",Color("eac39b"),.005)
	# Edge-glued strips. Grain is continuous along each stave and the side
	# bevel catches a separate highlight from the window.
	for j in 10:
		var x:=-width*.5+.005
		for i in 3:
			var length:=width*.5-.005-x if i==2 else .38+.135*((i+2*j)%3)
			var tint:=Color("ffe2bf").darkened(.027*((j*7+i)%4))
			var pts:=PackedVector3Array()
			var colors:=PackedColorArray()
			var rows:=ceili(length/.022)
			for k in rows+1:
				var px:=x+length*(1.-float(k)/rows)
				for m in 5:
					var z:=.005+(j+m*.25)*.0685
					pts.append(Vector3(px,.75517,z))
					colors.append(tint.darkened(_shade_top(d,px,z)))
			d.drape(pts,5,"starter_maple",tint,Rect2(.137*i+.054*j,.123*j,.14,length*1.35),false,colors)
			x+=length
	d.shade(Vector3(0,.0013,.345),width+.21,.91,.34)
	if d.top_case:d.shade(Vector3(.594,.75564,.49),.324,.537,.57)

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
	for joint:Vector3 in [a,b,c]:
		d.cylinder(joint-Y*.033,joint+Y*.033,.027,"plastic",BLACK,24)
		d.cylinder(joint+Y*.033,joint+Y*.035,.014,"metal",STEEL,24)
	for link in [[a,b],[b,c]]:
		d.cylinder(link[0],link[1],.022,"metal",STEEL,24)
		d.cylinder(link[0]-Y*.017,link[1]-Y*.017,.009,"plastic",BLACK,12)
	d.cylinder(c,p-Z*.05,.022,"metal",BLACK,20)
	d.tube([c-Y*.02,b-Y*.025,a-Y*.03,base+Y*.018,CORD],.003,"rubber",BLACK,8,4)

static func accessories(d) -> void:
	_mat(d)
	_lamp(d)
	var crowded:bool=d.gear.has("secondary") or d.gear.get("monitor",0)>=2
	if not crowded:
		_speaker(d,Vector3(-.713,.755,.225),.26)
		_speaker(d,Vector3(.38,.755,.21),-.14)
		_headphones(d,Vector3(-.499,.755,.209))
		_phone(d,Vector3(-.34,.755,.271))
	else:
		_headphones(d,Vector3(-.64,.755,.509))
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
	d.panel(p+Y*.00525,X*(w-.00355),Z*(depth-.00355),"starter_keys",Color.WHITE,uv)
	d.box(p-Y*.0046,Vector3(w+.00025,.0013,depth+.00025),"tournament_light",Color("b20d14"))

static func _mat(d) -> void:
	var p:=Vector3(.008,.757,.494)
	d.shade(p-Y*.0014,.856,.404,.58)
	# These contacts sit above the fabric instead of disappearing into the wood.
	var surface:=.75917
	d.shade(Vector3(.303,surface,.528),.111,.16,.66,true)
	d.shade(Vector3(.303,surface+.00005,.528),.084,.127,.64,true)
	d.shade(Vector3(-.036,surface,.531),.534,.217,.59)
	d.shade(Vector3(-.036,surface+.00005,.531),.48,.183,.73)
	d.box(p,Vector3(.805,.0037,.36),"rubber",BLACK,.0018)
	d.panel(p+Y*.00195,X*.8,Z*.355,"starter_felt",Color("363641"),Rect2(0,0,2.4,1.08))
	var seam:=PackedVector3Array()
	for i in 4:
		var a:=i*PI*.5
		var c:=p+Vector3(signf(cos(a+.7))*.389,.00196,signf(sin(a+.7))*.167)
		for j in 9:
			var t:=a+PI*j/16.
			seam.append(c+.011*Vector3(cos(t),0,sin(t)))
	seam.append(seam[0])
	d.tube(seam,.001,"starter_thread",BLACK,7)
	var mark:=p+Vector3(.297,.00235,.126)
	embroidery(d,mark,X,Z,"HYPER",.0014)
	var cross_mark:=mark+X*.043
	_stroke(d,cross_mark,X,Z,[-17,-11,-7,-7,0,-1,6,6,9,13],Color("dde4ef"),.0012,2.1)
	_stroke(d,cross_mark,X,Z,[-20,12,-7,5,0,0,6,-6,9,-12],Color("e9eef4"),.0012,2.6)

static func _speaker(d,p:Vector3,angle:float) -> void:
	d.push(p,Basis(Y,angle))
	d.shade(Y*.00068,.176,.198,.56)
	d.box(Y*.016,Vector3(.112,.032,.136),"rubber",BLACK,.005)
	d.push(Y*.031,Basis(X,-.115))
	d.box(Y*.075,Vector3(.119,.15,.117),"starter_lacquer",RED,.006)
	d.box(Vector3(0,.075,.058),Vector3(.111,.144,.003),"starter_lacquer",Color("ca1f28"),.0014)
	for s:float in [-1.,1.]:
		for h in [.011,.139]:
			var pin:=Vector3(.046*s,h,.0594)
			d.cylinder(pin,pin+Z*.0008,.0016,"metal",RUBBER,10)
			d.box(pin+Z*.0009,Vector3(.002,.0005,.0002),"rubber",BLACK)
	for driver:Vector2 in [Vector2(.05,.037),Vector2(.121,.017)]:
		var c:=Y*driver.x+Z*.0597
		var r:float=driver.y
		d.cylinder(c,c+Z*.003,r*1.1,"plastic",BLACK,32)
		d.ring(c+Z*.003,Z,r,.0023,"metal",Color("47474e"),36,6)
		d.ring(c+Z*.004,Z,r*.81,r*.103,"rubber",RUBBER,36,8)
		d.cylinder(c+Z*.005,c+Z*.0032,r*.74,"speaker_cone",Color("565663"),40,r*.34,false)
		d.ring(c+Z*.005,Z,r*.7,.0007,"rubber",Color("33333d"),36,5)
		d.ring(c+Z*.0036,Z,r*1.04,.0007,"metal",Color("77777d"),40,5)
		d.ellipsoid(c+Z*.005,Vector3(r*.36,r*.36,r*.13),"rubber",BLACK,20,10)
	d.pop()
	d.pop()
	d.tube([p-Z*.05+Y*.048,p-Z*.092+Y*.012,Vector3(p.x,.759,.044),Vector3(p.x*.62,.759,.036),CORD],.0018,"rubber",BLACK,7,5)

static func _headphones(d,p:Vector3) -> void:
	d.push(p,Basis(Y,-.16))
	d.shade(Y*.0006,.201,.18,.55,true)
	d.cylinder(Y*.001,Y*.013,.078,"plastic",BLACK,48)
	d.ring(Y*.004,Y,.078,.001,"metal",STEEL,44,6)
	d.cylinder(-Z*.031,-Z*.031+Y*.225,.008,"metal",RUBBER,16)
	d.box(Y*.221,Vector3(.181,.012,.056),"rubber",BLACK,.005)
	for s:float in [-1.,1.]:
		d.push(X*.055*s,Basis(Y,1.55))
		_pair(d,Color("282832") if s<0 else Color("484855"))
		d.pop()
	d.pop()

static func _pair(d,shade:Color) -> void:
	for s:float in [-1.,1.]:
		var c:=Vector3(s*.078,.099,.009)
		d.cylinder(c-X*s*.014,c+X*s*.018,.047,"plastic",BLACK,40,.041)
		d.ring(c+X*s*.018,X,.04,.0018,"metal",STEEL,40,6)
		d.ring(c-X*s*.015,X,.036,.011,"starter_leather",RUBBER,40,10)
		d.box(c+Y*.055,Vector3(.012,.049,.03),"metal",RUBBER,.004)
		d.cylinder(c+X*s*.018,c+X*s*.021,.015,"metal",shade,24)
		d.ring(c+X*s*.021,X,.013,.00075,"metal",STEEL,32,5)
		d.cylinder(c+X*s*.021,c+X*s*.022,.011,"rubber",BLACK,24)
		for k in [-1.,1.]:
			d.tube([c+Z*.036*k,c+Y*.037+Z*.035*k,c+Y*.053],.0028,"metal",shade,8,5)
		for j in 4:d.ring(c+X*s*.0185,X,.021+.004*j,.0009,"metal",shade,32,5)
	var band:=PackedVector3Array()
	for i in 37:
		var a:=i*PI/36.
		var q:=Vector3(.078*cos(a),.156+.075*sin(a),.009)
		band.append(q)
		for side:float in [1.,-1.]:
			if i:d.cylinder(band[i-1]+Z*.015*side,q+Z*.015*side,.003,"plastic",BLACK,7)
	d.tube(band,.009,"starter_leather",shade,12,1,1.95)

static func _phone(d,p:Vector3) -> void:
	d.push(p,Basis(Y,.18))
	d.shade(Y*.00065,.113,.103,.58)
	d.box(Y*.006,Vector3(.084,.012,.067),"metal",STEEL,.005)
	d.box(Y*.014+Z*.023,Vector3(.074,.01,.012),"rubber",RUBBER,.004)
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
	d.cylinder(head+Z*.036,end,.017,"metal",STEEL,24,.056)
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
	spot.light_energy=.61
	spot.light_size=.13
	spot.shadow_enabled=false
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
	d.cylinder(-Y*.074,Y*.022,.022,"metal",BLACK,32)
	d.cylinder(Y*.022,Y*.071,.025,"speaker_cone",RUBBER,32)
	d.ellipsoid(Y*.071,Vector3(.025,.013,.025),"speaker_cone",RUBBER,24,12)
	for i in 12:d.ring(Y*(.024+i*.004),Y,.025,.00064,"metal",Color("4a4b51"),24,5)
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
