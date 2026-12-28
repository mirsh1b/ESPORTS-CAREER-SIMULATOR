extends RefCounted

## Desk space, in metres. All fixed parts share the workstation's material batches.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const DARK:=Color("191b22")
const CHARCOAL:=Color("343743")
const ALLOY:=Color("9197a1")
const PAINT:="starter_lacquer"
const HIDE:="starter_leather"
const SATIN:="starter_satin"

static func speaker(d,p:Vector3,angle:float,outlet:Vector3) -> void:
	d.push(p,Basis(Y,angle))
	d.shade(Y*.00062,.208,.226,.59)
	d.shade(Y*.00071,.145,.165,.77)
	# Tilted wedge with a recessed split between the foot and piano lacquer.
	d.box(Y*.011,Vector3(.119,.021,.134),"rubber",DARK,.006)
	d.push(Y*.026,Basis(X,-.146))
	d.box(Y*.001,Vector3(.116,.018,.128),SATIN,CHARCOAL,.003)
	d.box(Y*.012,Vector3(.109,.006,.12),"rubber",DARK,.002)
	d.box(Y*.088,Vector3(.123,.148,.123),PAINT,Color("b71823"),.008)
	d.box(Y*.088+Z*.060,Vector3(.116,.142,.006),PAINT,Color("ce1926"),.0029)
	for side:float in [-1.,1.]:
		for h in [.026,.15]:
			var pin:=Vector3(.048*side,h,.063)
			d.cylinder(pin,pin+Z*.0008,.00185,SATIN,Color("58151a"),12)
			d.box(pin+Z*.0009,Vector3(.002,.0005,.0002),"rubber",DARK)
	_driver(d,Y*.065+Z*.063,.040)
	_driver(d,Y*.133+Z*.063,.018)
	d.pop()
	d.pop()
	d.tube([p-Z*.05+Y*.048,p-Z*.092+Y*.012,Vector3(p.x,.759,.044),Vector3(p.x*.62,.759,.036),outlet],.0018,"rubber",DARK,7,5)

static func _driver(d,c:Vector3,r:float) -> void:
	# Positive local Y points out of the baffle. Keep the entire cone in
	# front of the solid cabinet, including the bottom of the dust cap.
	d.push(c,Basis(X,PI*.5))
	d.cylinder(Y*(-.0004),Y*(r*.126),r,SATIN,DARK,48,r*.96)
	d.ring(Y*(r*.119),Y,r*.948,r*.024,SATIN,ALLOY,48,7)
	d.ring(Y*(r*.131),Y,r*.866,r*.039,"rubber",DARK,48,8)
	d.ring(Y*(r*.178),Y,r*.755,r*.091,"rubber",Color("41434c"),48,10)
	var section:=PackedVector2Array()
	for q:Vector2 in [Vector2(.71,.21),Vector2(.66,.213),Vector2(.61,.20),Vector2(.4,.149),Vector2(.24,.138),Vector2(0,.14)]:
		section.append(q*r)
	d.lathe(Vector3.ZERO,section,"speaker_cone",Color("535763"),44)
	d.ellipsoid(Y*(r*.142),Vector3(.316,.144,.316)*r,SATIN,Color("30333e"),32,14)
	d.ring(Y*(r*.155),Y,r*.321,r*.019,"rubber",DARK,36,6)
	d.pop()

static func headphones(d,p:Vector3) -> void:
	d.push(p,Basis(Y,-.16))
	d.shade(Y*.00064,.235,.215,.64,true)
	d.shade(Y*.00072,.181,.18,.77,true)
	d.lathe(Vector3.ZERO,[Vector2(.078,0),Vector2(.081,.004),Vector2(.08,.011),Vector2(.074,.015),Vector2(.022,.016),Vector2(.011,.024),Vector2(0,.024)],SATIN,DARK,48)
	d.ring(Y*.006,Y,.081,.0011,"metal",ALLOY,48,6)
	d.cylinder(Y*.015,Y*.231,.009,SATIN,CHARCOAL,24)
	d.cylinder(Y*.017,Y*.052,.014,"rubber",DARK,24,.01)
	d.box(Y*.226,Vector3(.166,.011,.04),SATIN,CHARCOAL,.005)
	for side:float in [-1.,1.]:
		d.push(X*.055*side,Basis(Y,1.42+.18*side))
		_headset(d,side>0)
		d.pop()
	d.pop()

static func _headset(d,studio:bool) -> void:
	var color:=Color("585b68") if studio else Color("262632")
	# Moulded arch with a flatter padded underside and rolled edges.
	var arch:=PackedVector3Array()
	var colors:=PackedColorArray()
	for j in 35:
		var t:=PI*j/34.
		var outward:=Vector3(cos(t),sin(t),0)
		var center:=Vector3(.078*cos(t),.151+.088*sin(t),0)
		var half_width:=(.022 if studio else .016)*(.78+.22*sin(t))
		for k in 17:
			var a:=TAU*k/16.
			var lateral:=signf(cos(a))*pow(absf(cos(a)),.52)
			var radial:=signf(sin(a))*pow(absf(sin(a)),.66)
			arch.append(center+Z*lateral*half_width+outward*radial*(.005+.004*sin(t)))
			colors.append(color.darkened(.44*maxf(0.,-radial)))
	d.drape(arch,17,HIDE,color,Rect2(0,0,.37,1.48),true,colors)
	for side:float in [-1.,1.]:
		var c:=Vector3(.079*side,.106,0)
		d.push(c,Basis(Z,-side*1.52))
		var radius:=.044 if studio else .041
		# A stepped cup with a brushed rim, recessed centre and soft earpad.
		d.lathe(Vector3.ZERO,[Vector2(.035,-.016),Vector2(radius,-.012),Vector2(radius+.001,-.006),Vector2(radius,.005),Vector2(.039,.012),Vector2(.034,.016),Vector2(0,.016)],SATIN,color,40)
		d.ring(-Y*.017,Y,.034,.011,HIDE,CHARCOAL,44,12)
		d.cylinder(-Y*.017,-Y*.015,.027,"speaker_cone",DARK,32)
		d.ring(Y*.007,Y,radius-.0004,.0012,"metal",ALLOY,44,7)
		d.cylinder(Y*.015,Y*.017,.034,SATIN,DARK,40)
		if studio:
			for i in 8:d.ring(Y*.017,Y,.016+i*.0022,.00068,SATIN,Color("4e505c"),36,5)
		else:
			d.ring(Y*.017,Y,.029,.0008,SATIN,CHARCOAL,40,6)
		d.cylinder(Y*.017,Y*.019,.013,SATIN,color,24)
		d.ring(Y*.019,Y,.012,.0007,"metal",ALLOY,28,5)
		for j in 3:d.box(Vector3((j-1)*.003,.0194,0),Vector3(.0013,.0006,.009-j*.001),SATIN,ALLOY)
		d.pop()
		d.box(c+Y*.053,Vector3(.014,.028,.023),SATIN,DARK,.004)
		d.box(c+Y*.066,Vector3(.014,.004,.024),"metal",ALLOY,.001)
		for s:float in [-1.,1.]:
			var pin:=c+Z*.042*s
			d.tube([pin,pin+Y*.017,c+Y*.038+Z*.03*s,c+Y*.046],.003,SATIN,color,9,4)
			d.cylinder(pin,pin+Z*.004*s,.005,SATIN,ALLOY,12)
