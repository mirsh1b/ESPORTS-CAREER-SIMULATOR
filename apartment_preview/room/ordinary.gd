extends "res://apartment_preview/room/kit.gd"

## Original level-one curtains from the first apartment, kept as a separate
## still textile asset. The room supplies the shared wood rail and gauze.
const BRASS := Color("a28a62")
const HEM := Color("687d65")
const RAIL := 2.344

func populate() -> void:
	for side in 2:
		_panel(bool(side))

func _pleat(u:float,v:float,sign_value:float) -> Vector3:
	var t := u*6.0
	var w := .482-.042*sin(PI*v)+.012*v
	var x := 1.953+sign_value*(.630+w*u+.046*v+.045*sin(v*PI))
	var phase := TAU*t+.089*sin(u*7.0+v*5.7)+v*.41*sin(t*2.7+v*.54)
	var z := .238-.041*cos(phase)+(.006+.003*v)*sin(2.0*phase)
	z += .011*v*sin(u*31.0-v*3.1)+v*v*.022+.008*sin(u*8.6+v*8.0)
	var scallop := .012*(.5-.5*cos(phase))
	var hem := .074+.008*sin(21*u+sign_value)+.0045*cos(43*u)
	var y := lerpf(2.289-scallop,hem,v)
	return Vector3(x,y,z)

func _panel(right: bool) -> void:
	var s := 1.0 if right else -1.0
	var pts := PackedVector3Array()
	var colors := PackedColorArray()
	var inner := PackedVector3Array()
	var bottom := PackedVector3Array()
	var upper := PackedVector3Array()
	for j in 35:
		var v := float(j)/34
		for i in 61:
			var u := float(i)/60
			var p := _pleat(u,v,s)
			pts.append(p)
			var shade_value := clampf(.75+(p.z-.185)*2.95,.68,1.0)
			shade_value *= 1.0-.12*exp(-v*33.0)-.16*exp(-(1.0-v)*18.0)
			colors.append(Color(.98*shade_value,shade_value,.99*shade_value))
			if i==0: inner.append(p)
			if j==34: bottom.append(p)
			if j==0: upper.append(p)
	drape(pts,61,"drape",WHITE,Rect2(.03,.11,1.206,3.22),false,colors)
	tube(inner,.0045,"cotton",HEM,6)
	# Folded tape follows the pleats as a flat band, not a tube that can
	# self-intersect at the narrow, tightly gathered corners.
	for path: PackedVector3Array in [bottom,upper]:
		var ribbon := PackedVector3Array()
		for p in path:
			ribbon.append(p + FRONT*.0012)
		for p in path:
			ribbon.append(p + FRONT*.0012 + UP*(.014 if path[0].y<1.0 else -.022))
		drape(ribbon,path.size(),"cotton",HEM,Rect2(0,0,1.67,.031))
	# Rings support the six repeating folds, leaving visible slack in between.
	for i in 7:
		var p := _pleat(float(i)/6.0,0,s)
		ring(Vector3(p.x,RAIL,.223),RIGHT,.024,.0027,"metal",BRASS,17,5)
		cylinder(Vector3(p.x,RAIL-.022,.223),p,.0034,"metal",BRASS,8)
		box(p+Vector3(0,-.006,.004),Vector3(.012,.016,.009),"iron",BRASS,.002)
	# The textile is excluded from solid collision: the window and radiator are physical.
	shade(Vector3(_pleat(.5,1,s).x,.00158,.257),.626,.292,.28)
