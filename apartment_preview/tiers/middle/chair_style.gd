extends "res://apartment_preview/room/chair.gd"
## Mesh-backed office chair, with the canonical swivel, wheel drive,
## base footprint and foam deformation of the worn starter chair.
const GRAY := Color("555d58")
const CHAIR_GREEN := Color("687d76")
const RAIL := Color("444d49")
const CLOTH_DARK := Color("516363")

func _seat() -> void:
	box(UP*.392,Vector3(.428,.044,.407),"middle_shaft",GRAY,.012)
	_flush("MiddleSeatFrame")
	var frame:=root
	_foam=Node3D.new()
	_foam.name="FoamCushion"
	frame.add_child(_foam)
	root=_foam
	box(UP*.428,Vector3(.423,.041,.403),"middle_cloth",CLOTH_DARK,.0175)
	var surface:=PackedVector3Array()
	var colors:=PackedColorArray()
	for j in 35:
		var b:=float(j)/17.-1.
		for i in 35:
			var a:=float(i)/17.-1.
			var edge:=maxf(absf(a),absf(b))
			var c:=exp(-3.85*(pow(.93*a,2.)+pow(1.09*b-.081,2.)))
			var p:=Vector3(a*.213*(1.-.065*pow(absf(b),9.)),
				.468-c*.0078-.037*pow(edge,7.)+.0014*sin(a*22.+b*9.)*pow(edge,8.),
				b*.201*(1.-.071*pow(absf(a),8.)))
			surface.append(p)
			colors.append(CHAIR_GREEN.lerp(Color("8e9b91"),.19*c+.06*sin(b*14.+a*7.7)))
	drape(surface,35,"middle_cloth",CHAIR_GREEN,Rect2(0,0,1.31,1.22),false,colors)
	var edge:=PackedVector3Array()
	for i in 54:
		var f:=TAU*float(i)/53.
		edge.append(Vector3(signf(cos(f))*pow(absf(cos(f)),.33)*.208,.425,
			signf(sin(f))*pow(absf(sin(f)),.33)*.197))
	tube(edge,.00224,"middle_cloth",Color("839390"),7)
	_flush("MiddleSeat")
	root=frame

func _back() -> void:
	# S-shaped black frame and woven lumbar panel, distinct from the
	# original plywood shell but with the same safe outline and hinge.
	var back_panel:=PackedVector3Array()
	var colors:=PackedColorArray()
	for j in 27:
		var t:=float(j)/26.
		for i in 37:
			var u:=float(i)/18.-1.
			var x:=.206*u*(1.-.113*pow(absf(t*2.-1.),6.))
			var y:=.538+.343*t
			var z:=.238+.057*t-.018*cos(t*PI*1.83)-.026*u*u
			back_panel.append(Vector3(x,y,z))
			colors.append(CHAIR_GREEN.lerp(Color("899895"),.22*sin(PI*t)*(1.-u*u)))
	drape(back_panel,37,"middle_cloth",CHAIR_GREEN,Rect2(0,0,1.33,1.36),false,colors)
	for j in 2:
		var border:=PackedVector3Array()
		for i in 37: border.append(back_panel[j*26*37+i]+FRONT*.0028)
		tube(border,.009,"middle_shaft",RAIL,8)
	for s in [0,36]:
		var border:=PackedVector3Array()
		for j in 27: border.append(back_panel[j*37+s]+FRONT*.005)
		tube(border,.009,"middle_shaft",RAIL,8)
	for q in [-1,1]:
		var f:=float(q)
		tube([Vector3(.093*f,.378,.043),Vector3(.119*f,.412,.197),Vector3(.138*f,.504,.250),
			Vector3(.140*f,.661,.283),Vector3(.109*f,.788,.289)],.013,"middle_shaft",GRAY,9,5)
	var ribs:=PackedVector3Array()
	for i in 17:
		var u:=float(i)/8.-1.
		ribs.append(Vector3(u*.174,.632+.012*u*u,.286-.021*u*u))
	tube(ribs,.0102,"middle_abs",DARK,11)
	box(Vector3(0,.616,.278),Vector3(.124,.032,.030),"middle_abs",DARK,.012)
