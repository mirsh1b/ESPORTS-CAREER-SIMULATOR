extends "res://apartment_preview/room/kit.gd"

const BRONZE:=Color("ad8553")
const EBONY:=Color("312721")

func build(parent:Node3D,palette:Surfaces,_rules:Dictionary) -> void:
	var bulbs:=palette.get_surface("bulb").duplicate() as StandardMaterial3D
	bulbs.emission=Color("ffcc80")
	palette._pool["suite_bulbs"]=bulbs
	var decor:=assemble(parent,palette,"PanoramaFinishes",715)
	decor.set_meta("bulbs",bulbs)

func populate() -> void:
	# Keep the edge clear of the runner that leads from the desk to the window.
	box(Vector3(1.663,.006,1.899),Vector3(2.288,.010,2.29),"linen",Color("797982"),.004)
	for x in [.536,2.79]:
		box(Vector3(x,.0114,1.9),Vector3(.007,.001,2.27),"cotton",Color("393632"))
	for z in [.774,3.027]:
		box(Vector3(1.664,.0114,z),Vector3(2.258,.001,.007),"cotton",Color("393632"))
	push(Vector3(3.496,0,1.71),Basis(UP,-PI*.5))
	# Recessed champagne inlay and framed landscape over the headboard.
	for x in [-1.135,-.593,.593]:
		box(Vector3(x,1.32,.004),Vector3(.009,2.635,.008),"metal",BRONZE)
	box(Vector3(0,1.64,.018),Vector3(.927,.586,.033),"walnut",EBONY,.005)
	box(Vector3(0,1.64,.036),Vector3(.879,.54,.007),"paper",Color("e7ddc9"))
	panel(Vector3(0,1.64,.041),RIGHT*.816,-UP*.466,"landscape",Color("c4ae98"))
	# Brass reading lamp with a pull chain mounted beside the pillow.
	cylinder(Vector3(-.885,1.32,0),Vector3(-.885,1.32,.036),.068,"metal",BRONZE,24)
	cylinder(Vector3(-.885,1.32,.036),Vector3(-.885,1.32,.112),.013,"metal",BRONZE)
	cylinder(Vector3(-.885,1.15,.112),Vector3(-.885,1.47,.112),.036,"opal",Color("fff0d9"),24)
	for y in [1.147,1.473]:
		cylinder(Vector3(-.885,y-.007,.112),Vector3(-.885,y+.007,.112),.039,"metal",BRONZE,24)
	pop()
	_planter()
	_pendant()

func _pendant() -> void:
	push(Vector3(1.17,2.638,2.235))
	box(-UP*.016,Vector3(.051,.031,3.124),"metal",EBONY,.005)
	for z:float in [-1.32,-1.11,-.22,.72,.95,1.24]:
		var p:=FRONT*z
		cylinder(p-UP*.021,p-UP*.061,.012,"metal",EBONY,14)
		cylinder(p-UP*.051,p-UP*.147,.041,"metal",Color("24242a"),28)
		cylinder(p-UP*.148,p-UP*.151,.034,"suite_bulbs",WHITE,28)
		ring(p-UP*.15,UP,.036,.002,"metal",BRONZE,24,6)
	pop()

func _planter() -> void:
	push(Vector3(.255,0,.649))
	lathe(Vector3.ZERO,[Vector2(.115,0),Vector2(.16,.36),Vector2(.16,.38),
		Vector2(.148,.38),Vector2(.148,.34)],"enamel",EBONY,32)
	ring(UP*.364,UP,.16,.004,"metal",BRONZE,32,8)
	cylinder(UP*.337,UP*.349,.147,"rubber",Color("423328"),24)
	for i in 23:
		var a:=2.40*i
		var d:=Vector3(sin(a),0,cos(a))
		var tangent:=d.cross(UP)
		var length:=rng.randf_range(.43,1.18)
		var pts:=PackedVector3Array()
		for j in 13:
			var u:=float(j)/12.
			var p:=UP*(.349+length*u-.18*u*u*u)+d*(.032+(.29-.14*length)*u*u)
			var w:=pow(sin(PI*u),.69)*.047+.0001
			pts.append(p-tangent*w)
			pts.append(p+d*w*.43)
			pts.append(p+tangent*w)
		drape(pts,3,"leaf",Color("263721").lerp(Color("879652"),rng.randf()),FULL)
	collider("FloorPlanter",UP*.19,Vector3(.278,.38,.278))
	pop()
