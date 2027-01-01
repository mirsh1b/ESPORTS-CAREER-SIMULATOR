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
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	var suffix := "_L" if p.x<0. else "_R"
	remodel.replace(d,[remodel.specification("speaker_starter"+suffix,p,Basis(Y,angle))],Callable(_native_speaker).bind(d,p,angle))
	d.tube([p-Z*.05+Y*.048,p-Z*.092+Y*.012,Vector3(p.x,.759,.044),Vector3(p.x*.62,.759,.036),outlet],.0018,"rubber",DARK,7,5)

static func _native_speaker(d,p:Vector3,angle:float) -> void:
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
