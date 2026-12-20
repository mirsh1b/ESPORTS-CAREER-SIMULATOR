extends RefCounted
## Compact entry: upholstered front door, overhead cupboards and the old
## full-height pantry immediately behind the kitchen return wall.
const Batch := preload("res://apartment_preview/shell/batch.gd")
const R := Vector3.RIGHT
const U := Vector3.UP
const D := Vector3.BACK
const FRONT := Vector3(4.59,0,5.50)
const QUILT := Vector3(4.59,1.035,5.425)
const PANEL_WIDTH := .809
const PANEL_HEIGHT := 1.913
var g: Batch

func build(batch: Batch) -> void:
	g = batch
	var leather := g.materials["paint"].duplicate() as StandardMaterial3D
	leather.resource_name = "finish/door_leather"
	leather.albedo_color = Color.html("694234")
	leather.normal_scale = .73
	leather.roughness = .484
	g.materials["door_vinyl"] = leather
	for pair in [["cupboard","ba9061"],["edge_wood","765035"],["beech","d3b479"]]:
		var mat := g.materials["oak"].duplicate() as StandardMaterial3D
		mat.resource_name = "finish/"+pair[0]
		mat.albedo_color = Color.html(pair[1])
		g.materials[pair[0]] = mat
	g.begin("Entry")
	_door_frame()
	_upholstery()
	_lockset()
	_pantry()
	_loft()
	_bell()
	g.flush()

func _door_frame() -> void:
	g.box(FRONT+U*1.04-D*.022,Vector3(.961,2.079,.042),"edge_wood")
	g.box(FRONT+U*1.029-D*.049,Vector3(.885,2.016,.031),"seam")
	g.box(FRONT+U*1.036-D*.063,Vector3(.839,1.958,.014),"walnut")
	g.collision(FRONT+U*1.039-D*.047,Vector3(.987,2.078,.094),Basis.IDENTITY,"FrontDoor")
	for side: float in [-1.,1.]:
		var a := FRONT-D*.039+R*side*.471
		g.box(a+U*1.032,Vector3(.065,2.064,.079),"walnut")
		g.box(a+U*1.032-D*.044,Vector3(.047,2.064,.011),"edge_wood")
		for shift: float in [-.017,.017]:
			var p := a+R*shift-D*.050
			g.tube(p,p+U*2.065,.003,"cupboard",7)
		var offset := FRONT+R*side*.503-D*.002
		g.feather(offset,offset+U*2.065,R*side*.087,.32)
		g.box(a+U*.021,Vector3(.078,.039,.096),"brass_worn")
	g.box(FRONT-D*.039+U*2.084,Vector3(1.007,.065,.079),"walnut")
	g.box(FRONT-D*.084+U*2.088,Vector3(1.007,.040,.011),"edge_wood")
	g.box(FRONT-D*.055+U*.014,Vector3(.9,.028,.11),"walnut")
	g.box(FRONT-D*.081+U*.030,Vector3(.875,.004,.046),"brass_worn")
	g.box(FRONT-D*.068+U*.067,Vector3(.817,.064,.023),"brass_worn")
	for i in 8:
		var b := FRONT-D*.110+U*.031+R*(float(i)-3.5)*.11
		g.tube(b,b+U*.004,.004,"brass",8)
	for y: float in [.205,1.81]:
		var p := FRONT-R*.437+U*y-D*.078
		g.tube(p-U*.071,p+U*.071,.011,"brass_worn",10)
		g.tube(p-U*.008,p+U*.008,.012,"steel_old")
		g.oval(p+U*.071,Vector3(.023,.026,.023),"brass",10)
	g.feather(FRONT-D*.075+R*.44+U*.001,FRONT-D*.075-R*.44+U*.001,-D*.179,.39)

func _quilt_point(a: float, b: float) -> Vector3:
	# Two intersecting families of diagonal seams. They meet at the
	# metal buttons instead of being printed onto an otherwise flat panel.
	var x := a*.25-.50
	var y := b/7.-.50
	var roll := pow(absf(sin((a+b)*PI)*sin((a-b)*PI)),.44)
	var rim := clampf(minf(minf(a,4.-a),minf(b,7.-b))*15.,0.,1.)
	var pinch := .014*roll+.003*sin(a*7+b*4)*roll+.003
	return QUILT+Vector3(x*PANEL_WIDTH,y*PANEL_HEIGHT,-pinch*rim)

func _upholstery() -> void:
	var rows := []
	for j in 85:
		var row := PackedVector3Array()
		for i in 49:
			row.append(_quilt_point(i/12.,j/12.))
		rows.append(row)
	g.surface("door_vinyl").skin(rows,false,false)
	for sx: float in [-1.,1.]:
		var side := QUILT+R*sx*.412
		g.tube(side-U*.968,side+U*.968,.011,"door_vinyl")
		g.tube(side-U*.971-R*sx*.006,side+U*.971-R*sx*.006,.004,"seam")
	for sy: float in [-1.,1.]:
		var edge := QUILT+U*sy*.958
		g.tube(edge-R*.412,edge+R*.412,.009,"door_vinyl")
	for j in 15:
		for i in 5 if j%2 == 0 else 4:
			var u := float(i)+.5*float(j%2)
			var p := _quilt_point(u,j*.5)
			if p.x > 4.875 and p.y > .84 and p.y < 1.39:
				continue
			g.oval(p-D*.0036,Vector3(.013,.013,.008),"brass",8)
			g.tube(p-D*.006,p-D*.009,.0023,"brass_worn",6)

func _fastener(c: Vector3, n: Vector3, radius := .0036, key := "steel") -> void:
	g.tube(c,c+n*.002,radius,key,9)

func _lockset() -> void:
	var hole := FRONT+U*1.542-D*.089
	g.tube(hole+D*.016,hole-D*.010,.024,"brass_worn",24,.021)
	g.tube(hole-D*.009,hole-D*.013,.019,"brass",24)
	g.tube(hole-D*.013,hole-D*.015,.014,"ebony",24)
	g.oval(hole-D*.015,Vector3(.018,.018,.006),"steel_old",14)
	g.oval(hole-D*.018,Vector3(.012,.012,.003),"ebony",14)
	var handle := Vector3(4.933,.962,5.395)
	g.rounded_box(handle,Vector3(.056,.196,.034),.006,"brass_worn")
	for h: float in [-.086,.086]:
		_fastener(handle-D*.017+U*h,-D)
	# A compact turned knob, rather than a lever sticking out across the
	# left elbow's path when the hall light is reached from this doorway.
	var spindle:=handle+U*.030
	g.tube(spindle-D*.016,spindle-D*.021,.021,"brass",22,.019)
	g.tube(spindle-D*.019,spindle-D*.043,.014,"brass_worn",18,.012)
	g.tube(spindle-D*.033,spindle-D*.038,.016,"brass",20,.017)
	g.oval(spindle-D*.055,Vector3(.059,.059,.041),"walnut",24)
	for stop in [.049,.056,.063]:
		var radius:=.0298-.0025*absf(stop-.056)/.007
		g.line(g.ring(spindle-D*stop,R*radius,U*radius,24),.0014,"edge_wood",6)
	g.tube(spindle-D*.072,spindle-D*.076,.014,"brass_worn",18,.013)
	g.tube(spindle-D*.076,spindle-D*.0775,.010,"brass",18,.008)
	g.box(spindle-D*.0777,Vector3(.009,.0015,.0009),"ebony",Basis(D,-.24))
	g.tube(handle-U*.039,handle-U*.039-D*.020,.012,"ebony")
	g.box(handle+Vector3(0,-.055,-.019),Vector3(.008,.025,.004),"ebony")
	var bolt := Vector3(4.968,1.161,5.382)
	g.rounded_box(bolt,Vector3(.131,.091,.057),.008,"steel_old")
	g.rounded_box(bolt-D*.026,Vector3(.119,.079,.011),.005,"brass_worn")
	g.tube(bolt-D*.032,bolt-D*.043,.028,"brass",16)
	g.tube(bolt-D*.042,bolt-D*.052,.023,"steel_old",16)
	g.rounded_box(bolt-D*.057,Vector3(.043,.013,.017),.005,"brass",Basis(D,-.26))
	for sx: float in [-1.,1.]:
		for sy: float in [-1.,1.]:
			_fastener(bolt+Vector3(.051*sx,.032*sy,-.032),-D)
	g.box(bolt+R*.078,Vector3(.036,.073,.042),"brass_worn")
	var lock := Vector3(5.045,1.625,5.386)
	var rail := lock-R*.151
	g.rounded_box(lock,Vector3(.032,.086,.041),.004,"brass")
	g.rounded_box(rail,Vector3(.137,.032,.048),.004,"brass")
	g.rounded_box(rail-D*.024,Vector3(.104,.007,.003),.0014,"ebony")
	g.tube(rail-R*.044-D*.025,rail-R*.044-D*.029,.008,"ebony")
	g.tube(lock-D*.021,lock-D*.037,.010,"brass_worn")
	g.tube(rail+R*.035-D*.020,rail+R*.035-D*.038,.007,"brass_worn")
	for offset in [-.033,.033]:
		_fastener(lock+U*offset-D*.021,-D)
	for offset in [-.061,.061]:
		_fastener(rail+R*offset-D*.024,-D)
	# Fitted security chain. Links follow the sagging catenary.
	var last := lock-D*.036
	for j in 12:
		var t := float(j+1)/12.
		var next := lock+Vector3(-.116*t,-.044*4*t*(1.-t),-.036-.006*sin(PI*t))
		var dir := (next-last).normalized()
		var tangent := dir.cross(D).normalized() if j%2 else D
		g.line(g.ring((last+next)*.5,dir*(last.distance_to(next)*.64),tangent*.0045,10),.00138,"brass",5)
		last = next

func _panels(c: Vector3, xf: Basis, width: float, height: float, key: String, knob_y: float) -> void:
	var side := xf.x
	var normal := xf.z
	g.box(c-normal*.012,Vector3(width,height,.024),"walnut",xf)
	for sign_side: float in [-1.,1.]:
		var panel := c+side*sign_side*width*.247+normal*.006
		g.rounded_box(panel,Vector3(width*.484,height-.016,.018),.003,key,xf,2)
		g.box(panel+normal*.009,Vector3(width*.436,height-.052,.009),"cupboard",xf)
		var h := c+side*minf(width*.108,.063)*sign_side+U*knob_y
		g.tube(h+normal*.014,h+normal*.025,.013,"brass_worn")
		g.tube(h+normal*.024,h+normal*.046,.009,"steel_old")
		g.oval(h+normal*.046,Vector3(.029,.031,.029),"brass")
		for y: float in [-1.,1.]:
			var pin := c+U*(height*.5-.064)*y+side*(width*.5-.010)*sign_side+normal*.014
			g.tube(pin-U*.025,pin+U*.025,.0048,"steel_old",8)
	g.feather(c-side*width*.490-U*height*.472+normal*.021,
		c+side*width*.490-U*height*.472+normal*.021,U*.035,.23)

func _pantry() -> void:
	var axis := Basis(D,U,Vector3.LEFT)
	var o := Vector3(5.185,0,2.845)
	g.collision(o+R*.706+U*1.25,Vector3(1.505,2.50,.592),Basis.IDENTITY,"Pantry")
	g.box(o+R*.034+U*1.25,Vector3(.077,2.5,.586),"edge_wood")
	_panels(o-R*.019+U*1.025,axis,.558,1.919,"edge_wood",.058)
	_panels(o-R*.019+U*2.225,axis,.558,.437,"edge_wood",-.079)
	for y: float in [.047,1.998,2.472]:
		g.box(o-R*.014+U*y,Vector3(.076,.056,.58),"walnut")
	for sz: float in [-1.,1.]:
		var p := o+D*sz*.281-R*.052
		g.box(p+U*1.25,Vector3(.014,2.50,.033),"edge_wood")
	g.feather(o-D*.293-R*.052+U*.001,o+D*.293-R*.052+U*.001,-R*.184,.38)

func _loft() -> void:
	# Rudimentary storage above the front door, below the 2.5 m ceiling.
	var c := Vector3(4.59,2.313,4.997)
	g.box(c+D*.249,Vector3(1.178,.340,.498),"walnut",Basis.IDENTITY,true)
	g.box(c+D*.221-U*.174,Vector3(1.178,.021,.522),"edge_wood")
	g.box(c+D*.215-U*.177,Vector3(1.161,.015,.497),"beech")
	_panels(c-D*.022,Basis(-R,U,-D),1.136,.330,"edge_wood",-.076)
	g.feather(c-R*.578+D*.5-U*.188,c+R*.578+D*.5-U*.188,-U*.208,.37)

func _bell() -> void:
	# Surface run to the low-voltage chime.
	var c := Vector3(5.161,1.884,5.152)
	g.line([c+R*.007+D*.254,c+R*.007+D*.106,c-D*.044,c-D*.044+U*.255],.004,"ivory",7)
	g.rounded_box(c,Vector3(.052,.109,.149),.015,"ivory")
	for i in 6:
		g.box(c+Vector3(-.0265,.023-i*.009,0),Vector3(.002,.003,.108),"cocoa")
	for z: float in [-.054,.054]:
		_fastener(c+Vector3(-.026,.038,z),-R,.0035,"brass_worn")
	g.feather(c+Vector3(.017,-.057,-.083),c+Vector3(.017,-.057,.083),-U*.075,.28)
