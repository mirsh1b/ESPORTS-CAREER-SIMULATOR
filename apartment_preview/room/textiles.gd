extends "res://apartment_preview/room/kit.gd"

## Window with an opaque pair of heavy, ring-hung curtains. A separate layer
## of daylight gauze is kept out of the shadow pass and clear of the sill.
const BRASS := Color("a28a62")
const MAHOGANY := Color("743d27")
const FRINGE := Color("c2ae8f")
const Blackout := preload("res://apartment_preview/room/blackout.gd")
const Ordinary := preload("res://apartment_preview/room/ordinary.gd")
const RAIL := Blackout.RAIL
const TOUCH := .22
const RELEASE := 1.30
const DURATION := 1.55
var _panels: Array[Blackout] = []
# Resolve once while building. No in-game menu, persistence or progression.
var level := 2
var _time := 0.0
var moving := false
var closed := false
var closure := 0.0

func populate() -> void:
	level = 1 if ProjectSettings.get_setting("apartment/curtain_level",2)==1 else 2
	_cornice()
	if level==1:
		Ordinary.new().assemble(root,mats,"OriginalCurtains",101)
	else:
		for side in 2:
			var panel_art := Blackout.new()
			panel_art.set_side(bool(side))
			panel_art.assemble(root,mats,"DrapeEast" if side else "DrapeWest",101+side)
			_panels.append(panel_art)
	for side in 2:
		_tulle(bool(side))
	_plant()
	_rug()

func _cornice() -> void:
	for x in [.817,1.96,3.126]:
		cylinder(Vector3(x,RAIL+.006,.001),Vector3(x,RAIL+.006,.024),.040,"walnut",MAHOGANY,18)
		cylinder(Vector3(x,RAIL,.021),Vector3(x,RAIL,.218),.012,"metal",BRASS,12)
		cylinder(Vector3(x-.014,RAIL,.223),Vector3(x+.014,RAIL,.223),.026,"metal",BRASS,16)
	cylinder(Vector3(.750,RAIL,.223),Vector3(3.192,RAIL,.223),.015,"walnut",Color("ae8e6e"),22)
	cylinder(Vector3(.853,RAIL-.012,.16),Vector3(3.098,RAIL-.012,.16),.006,"iron",BRASS,10)
	for side in 2:
		var s := -1.0 if side==0 else 1.0
		var finial := Vector3(.750 if side==0 else 3.192,RAIL,.223)
		cylinder(finial,finial+RIGHT*.024*s,.022,"metal",BRASS,18)
		ellipsoid(finial+RIGHT*.047*s,Vector3(.034,.028,.028),"walnut",Color("c49f77"),22,10)

func station() -> Dictionary:
	var edge := []
	var goal := []
	for panel_art in _panels:
		edge.append(root.to_global(panel_art.grasp(closure)))
		goal.append(root.to_global(panel_art.grasp(0. if closed else 1.)))
	var middle := root.to_global(Vector3(1.96,1.43,.292))
	return {
		"id":"curtain_room", "kind":"curtain", "radius":1.50,
		"target":middle, "approach":root.to_global(Vector3(1.96,0,.83)),
		"targets":[middle,edge[0],edge[1]], "edges":edge, "to_edges":goal,
		"label":"Раздвинуть шторы • Комната" if closed else "Задёрнуть шторы • Комната",
		"closed":closed, "moving":moving, "closure":closure
	}

func draw_pair() -> bool:
	if level!=2 or moving: return false
	moving = true
	closed = not closed
	_time = 0.
	return true

func advance(delta: float) -> bool:
	var previous := closure
	_time += maxf(0.,delta)
	if _time < TOUCH: return false
	var phase := (_time-TOUCH)/(RELEASE-TOUCH)
	var value := smoothstep(0.,1.,phase)
	closure = value if closed else 1.-value
	moving = _time+0.00001<DURATION
	for panel_art in _panels:
		panel_art.pose(closure,phase,closed)
	return previous != closure

func _tulle(right: bool) -> void:
	var s := 1.0 if right else -1.0
	var pts := PackedVector3Array()
	for j in 16:
		var v := float(j)/15
		for i in 31:
			var u := float(i)/30
			var x := 1.95+s*(.434+u*.36+.052*v+.025*sin(PI*v))
			var z := .159+.011*sin(u*TAU*5+v*.7)
			var y := 2.318-1.42*v+.003*sin(u*TAU*10)
			# The sheer is gathered at the latch; neither a hand nor the
			# tilt sash needs to pass through the fabric. The heavy outer
			# drapes retain their own anchors and independent motion.
			if right:
				var tie:=smoothstep(.88,1.27,y)*(1.-smoothstep(1.9,2.38,y))
				x=lerpf(x,2.658+u*.173+.009*sin(2.6*v),tie)
			pts.append(Vector3(x,y,z))
	drape(pts,31,"gauze",Color(1,1,1,.71),Rect2(0,0,1.73,6.32))

func _plant() -> void:
	# Sill centre deliberately leaves the right-hand window latch unobstructed.
	# Every variegated blade twists, carries one pale vein and a separate tip.
	push(Vector3(1.621,.8461,.044))
	var pot := Color("9d6047")
	lathe(Vector3.ZERO,[Vector2(.065,0),Vector2(.077,.006),Vector2(.079,.014),Vector2(.079,.018),
		Vector2(.074,.019),Vector2(.068,.008),Vector2(.002,.008)],"enamel",Color("8c533a"),32)
	lathe(Vector3.ZERO,[Vector2(.048,.007),Vector2(.052,.009),Vector2(.068,.114),
		Vector2(.072,.116),Vector2(.073,.139),Vector2(.068,.142),Vector2(.064,.139),
		Vector2(.059,.120)],"rubber",pot,36)
	ring(Vector3(0,.122,0),UP,.0729,.0017,"enamel",Color("c28d64"),32,6)
	cylinder(UP*.121,UP*.127,.063,"rubber",Color("43352a"),26)
	for i in 19:
		var angle := rng.randf_range(0,TAU)
		var dist := rng.randf_range(.022,.056)
		var p := Vector3(sin(angle)*dist,.127,cos(angle)*dist)
		ellipsoid(p,Vector3(.004,.0019,.003),"paper",Color("806449"),7,4)
	for i in 28:
		var a := i*2.399963+.365
		var direction := Vector3(cos(a),0,sin(a))
		var across := direction.cross(UP)
		var radius := rng.randf_range(.075,.181)
		if direction.z<0:
			radius = minf(radius,.116)
		elif direction.z>.40:
			radius = minf(radius,.119/direction.z)
		var high := rng.randf_range(.079,.159)
		var hang := rng.randf_range(.032,.15)
		var leaf_tint := Color("4c673b").lerp(Color("87935f"),rng.randf())
		if i<8:
			radius *= .49
			high *= 1.23
			hang = -.13
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		for q in 13:
			var t := float(q)/12
			var p := direction*(.009+radius*pow(t,1.17))+UP*(.125+high*sin(t*PI*.89)-hang*pow(t,2.1))
			var width := .0011+.011*sin(PI*pow(t,.75))
			var perp := across.rotated(direction,(t-.3)*.65*sin(a))
			for j in 5:
				var s := j*.5-1.0
				points.append(p+perp*width*s+UP*(.0028*absf(s)))
				var tint := Color("c4c487") if j==2 else leaf_tint
				colors.append(tint.lerp(Color("576039"),(1-t)*.28))
		drape(points,5,"leaf",WHITE,FULL,false,colors)
	shade(UP*.00053,.192,.184,.41,true)
	pop()

func _rug() -> void:
	# A narrow old carpet, 1.74 m × 2.61 m. Edges are stitched geometry;
	# the weave has a second normal layer, independent of the printed pattern.
	push(Vector3(2.277,0,2.905),Basis(UP,-.017))
	var width := 1.740
	var length := 2.610
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var lt := PackedVector3Array()
	var rt := PackedVector3Array()
	var near_edge := PackedVector3Array()
	var far_edge := PackedVector3Array()
	for j in 53:
		var v := float(j)/52
		for i in 37:
			var u := float(i)/36
			var x := (u-.5)*width+.0026*sin(v*15.3)
			var z := (v-.5)*length+.0016*sin(u*18.6)
			var curl := .013*exp(-pow((u-.013)*16,2)-pow((v-.925)*15,2))
			curl += .004*exp(-pow((u-.949)*9.1,2)-pow((v-.005)*33,2))
			var y := .0076+curl+.00053*sin(u*18.0+v*6.2)
			var p := Vector3(x,y,z)
			points.append(p)
			var tone := .95+.047*cos(v*5.4)
			colors.append(Color(tone,.976*tone,.949*tone))
			if i==0: lt.append(p)
			if i==36: rt.append(p)
			if j==0: far_edge.append(p)
			if j==52: near_edge.append(p)
	drape(points,37,"kerman",WHITE,FULL,false,colors)
	for seam in [lt,rt,near_edge,far_edge]:
		tube(seam,.0047,"cotton",Color("6b4334"),6)
	for edge in 2:
		var s := -1.0 if edge==0 else 1.0
		for i in 115:
			var x := -.853+i*.0149
			var z := s*length*.5
			var d := rng.randf_range(.017,.041)
			var shift := rng.randf_range(-.008,.008)
			var thread := FRINGE.lerp(Color("8e7e63"),rng.randf()*.51)
			var coords := PackedVector3Array([Vector3(x-.0055,.0074,z),Vector3(x+.0055,.0074,z),
				Vector3(x-.005+shift*.5,.0031,z+s*d*.51),Vector3(x+.005+shift*.5,.0031,z+s*d*.51),
				Vector3(x-.0033+shift,.0026,z+s*d),Vector3(x+.0033+shift,.0026,z+s*d)])
			drape(coords,2,"cotton",thread,Rect2(.13,.25,.085,.23))
	shade(UP*.00185,width*1.085,length*1.053,.22)
	pop()
