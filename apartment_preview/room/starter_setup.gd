extends RefCounted

## T1. Coordinates are in the same frame as the keyboard and mouse contacts.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const BLACK:=Color("171820")
const RUBBER:=Color("282831")
const STEEL:=Color("a7a9b0")
const RED:=Color("d71521")
const BASE:=Vector3(.428,.755,.665)
const CORD:=Vector3(.401,.756,.072)

# Reuse the shop photograph as a texture atlas. Sample inside the bevels;
# a grid keeps the photographed screen and stitched logos free of a diagonal seam.
static func print_quad(d,p:Vector3,u:Vector3,v:Vector3,corners:PackedVector2Array,screen:=false) -> void:
	var batch=d._batch("starter_photo" if screen else "starter_print")
	var start:int=batch.points.size()
	var across:Vector3=d._place.basis*u
	var down:Vector3=d._place.basis*v
	var normal:=down.cross(across).normalized()
	var count:=12 if screen else 3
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

static func wallpaper(d,p:Vector3,size:Vector2) -> void:
	print_quad(d,p,X*size.x,-Y*size.y,[Vector2(255,239),Vector2(505,193),Vector2(524,340),Vector2(298,424)],true)

static func top(d,p:Vector3,width:float) -> void:
	d.box(p,Vector3(width,.038,.695),"starter_maple",Color("ffdfb6"),.005)
	# Staggered stave lengths and alternating grain on a single solid slab.
	for j in 10:
		var x:=-width*.5+.005
		for i in 3:
			var length:=width*.5-.005-x if i==2 else .38+.135*((i+2*j)%3)
			var tint:=Color("ffe6ca").darkened(.023*((j*7+i)%4))
			var c:=Vector3(x+length*.5,.75516,.005+(j+.5)*.0685)
			d.panel(c,Z*.0685,-X*length,"starter_maple",tint,Rect2(.17*i,.123*j,.14,length*1.3))
			x+=length
	d.shade(Vector3(0,.0013,.345),width+.21,.91,.34)
	if d.top_case:d.shade(Vector3(.594,.75564,.49),.324,.537,.57)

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

static func _mat(d) -> void:
	var p:=Vector3(.008,.757,.494)
	d.shade(p-Y*.0014,.856,.404,.58)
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
	print_quad(d,p+Vector3(.316,.0023,.126),X*.115,Z*.034,
		[Vector2(614,432),Vector2(659,406),Vector2(680,415),Vector2(632,442)])

static func _speaker(d,p:Vector3,angle:float) -> void:
	d.push(p,Basis(Y,angle))
	d.shade(Y*.00068,.176,.198,.56)
	d.box(Y*.016,Vector3(.112,.032,.136),"rubber",BLACK,.005)
	d.push(Y*.031,Basis(X,-.115))
	d.box(Y*.075,Vector3(.119,.15,.117),"enamel",RED,.005)
	for driver:Vector2 in [Vector2(.05,.037),Vector2(.121,.017)]:
		var c:=Y*driver.x+Z*.059
		var r:float=driver.y
		d.cylinder(c,c+Z*.003,r*1.1,"plastic",BLACK,32)
		d.ring(c+Z*.003,Z,r,.0023,"metal",Color("47474e"),36,6)
		d.ring(c+Z*.004,Z,r*.81,r*.103,"rubber",RUBBER,36,8)
		d.cylinder(c+Z*.0031,c+Z*.005,r*.74,"speaker_cone",Color("565663"),32,r*.44)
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
	d.box(Y*.006,Vector3(.084,.012,.067),"metal",STEEL,.005)
	d.push(Y*.079,Basis(X,-.27))
	d.box(Vector3.ZERO,Vector3(.071,.145,.01),"metal",RUBBER,.004)
	d.box(Z*.005,Vector3(.068,.142,.002),"black_glass",Color("12121b"),.001)
	d.box(Y*.066+Z*.006,Vector3(.015,.002,.001),"metal",RUBBER)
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
	spot.light_color=Color("fff3e8")
	spot.light_energy=.51
	spot.light_size=.13
	spot.shadow_enabled=false
	var bounce:=OmniLight3D.new()
	d.root.add_child(bounce)
	d.desk_bounce=bounce
	bounce.position=d._place*Vector3(-.25,1.37,.46)
	bounce.omni_range=1.18
	bounce.light_specular=.13
	bounce.light_color=Color("fff7ec")
	bounce.light_energy=.34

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
	d.tube([pivot,elbow,tip,tip-Y*.061,tip-X*.024-Y*.076],.002,"rubber",BLACK,8,2)
	d.push(tip-X*.035,Basis(Z,-.25))
	d.cylinder(-Y*.074,Y*.022,.022,"metal",BLACK,32)
	d.cylinder(Y*.022,Y*.071,.025,"speaker_cone",RUBBER,32)
	d.ellipsoid(Y*.071,Vector3(.025,.013,.025),"speaker_cone",RUBBER,24,12)
	for i in 9:d.ring(Y*(.026+i*.005),Y,.025,.00068,"metal",BLACK,24,5)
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
