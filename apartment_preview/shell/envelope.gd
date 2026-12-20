extends RefCounted
## Room shell. Both room sides of the thin partitions have separate finishes,
## but share a continuous opening, reveal and collider. The floor is flat
## across every threshold so the player never needs a hidden jump or teleport.

const Batch := preload("res://apartment_preview/shell/batch.gd")
const H := 2.50
const OPEN := 2.06
const SILL := .82
const HEAD := 2.23
const BANDS := {
	"room": [[0.,H,"wallpaper"]],
	"utility": [[0.,1.36,"kitchen_lower"],[1.36,H,"plaster"]],
	"bath": [[0.,1.95,"tiles_wall"],[1.95,H,"ceiling"]]
}

var g: Batch

func build(batch: Batch) -> void:
	g = batch
	g.begin("Masonry")
	_floors()
	_perimeter()
	_divisions()
	g.flush()
	g.begin("Cornices")
	_trims()
	g.flush()
	g.begin("Doorways")
	_jamb(Vector3(3.95,0,3.825),Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT),.95)
	_jamb(Vector3(4.655,0,2.50),Basis.IDENTITY,.99)
	_jamb(Vector3(5.23,0,3.89),Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT),.82)
	_living_door()
	g.box(Vector3(5.244,2.006,3.89),Vector3(.062,.029,.764),"jamb_dark")
	g.flush()

func _floors() -> void:
	# Common, continuous walk surface across the joints.
	g.collision(Vector3(3.40,-.083,2.75),Vector3(7.36,.166,6.06),Basis.IDENTITY,"Floor")
	g.bounds(Vector3(-.26,-.17,-.26),Vector3(3.95,0,5.75),"parquet")
	g.bounds(Vector3(3.95,-.17,-.26),Vector3(5.23,0,5.75),"linoleum")
	g.bounds(Vector3(5.23,-.17,-.26),Vector3(7.06,0,3.19),"linoleum")
	g.bounds(Vector3(5.23,-.17,3.19),Vector3(7.06,0,5.75),"tiles_floor")
	g.bounds(Vector3(-.26,H,-.26),Vector3(7.06,H+.18,5.75),"ceiling",true)

func _piece(x0: float, x1: float, z0: float, z1: float, kind: String, bottom := 0., top := H) -> void:
	for band in BANDS[kind]:
		var low := maxf(bottom,band[0])
		var high := minf(top,band[1])
		if low < high:
			g.bounds(Vector3(x0,low,z0),Vector3(x1,high,z1),band[2])
	g.collision(Vector3((x0+x1)*.5,(bottom+top)*.5,(z0+z1)*.5),
		Vector3(x1-x0,top-bottom,z1-z0),Basis.IDENTITY,"Lintel" if bottom > 1.9 else "Wall")

func _front(x0: float, win0: float, win1: float, x1: float, kind: String) -> void:
	_piece(x0,win0,-.25,0.,kind)
	_piece(win0,win1,-.25,0.,kind,0.,SILL)
	_piece(win0,win1,-.25,0.,kind,HEAD,H)
	_piece(win1,x1,-.25,0.,kind)
	# The upper vent has its own moving collider. Do not retain an
	# invisible pane through that aperture when the flap swings outward.
	var slot:=win0+(win1-win0)*(.61 if kind=="room" else .565)+.030
	var stop:=win1-.060
	var low:=1.858
	var high:=2.17
	for b:Vector4 in [Vector4(win0,win1,SILL,low),Vector4(win0,win1,high,HEAD),
		Vector4(win0,slot,low,high),Vector4(stop,win1,low,high)]:
		g.collision(Vector3((b.x+b.y)*.5,(b.z+b.w)*.5,-.13),
			Vector3(b.y-b.x,b.w-b.z,.105),Basis.IDENTITY,"Glass")

func _perimeter() -> void:
	_front(-.25,1.10,2.80,3.95,"room")
	_front(3.95,4.50,6.10,7.05,"utility")
	_piece(-.25,0.,0.,5.5,"room")
	_piece(6.8,7.05,0.,3.19,"utility")
	_piece(6.8,7.05,3.19,5.5,"bath")
	_piece(-.25,3.95,5.5,5.75,"room")
	_piece(3.95,5.23,5.5,5.75,"utility")
	_piece(5.23,7.05,5.5,5.75,"bath")

func _divisions() -> void:
	for edge in [[3.90,3.95,"room"],[3.95,4.0,"utility"]]:
		_piece(edge[0],edge[1],0.,3.35,edge[2])
		_piece(edge[0],edge[1],3.35,4.30,edge[2],OPEN)
		_piece(edge[0],edge[1],4.30,5.50,edge[2])
	_piece(4.,4.16,2.45,2.55,"utility")
	_piece(4.16,5.15,2.45,2.55,"utility",OPEN)
	_piece(5.15,6.8,2.45,2.55,"utility")
	for edge in [[5.18,5.23,"utility"],[5.23,5.28,"bath"]]:
		_piece(edge[0],edge[1],3.24,3.48,edge[2])
		_piece(edge[0],edge[1],3.48,4.30,edge[2],OPEN)
		_piece(edge[0],edge[1],4.30,5.50,edge[2])
	_piece(5.18,6.80,3.14,3.19,"utility")
	_piece(5.18,6.80,3.19,3.24,"bath")

# One continuous seam per exposed face. Profile projected toward the inside.
func _trim(start: Vector2, finish: Vector2, inside: Vector3, kind: String,
		corner_a := true, corner_b := true, is_window := false) -> void:
	var a := Vector3(start.x,0,start.y)
	var b := Vector3(finish.x,0,finish.y)
	var centre := .5*(a+b)
	var run := (b-a).abs()
	var thick := inside.abs()
	var along := (b-a).normalized()
	var skirting := "tile" if kind == "bath" else "walnut"
	var up := Vector3.UP
	var depth := .015 if kind == "bath" else .019
	g.box(centre+inside*depth*.5+up*.035,run+up*.070+thick*depth,skirting)
	g.box(centre+inside*.005+up*.076,run+up*.013+thick*.010,skirting)
	g.tube(a+inside*.011+up*.070,b+inside*.011+up*.070,.006,skirting,8)
	g.box(centre+inside*.012+up*(H-.012),run+up*.024+thick*.024,"paint")
	g.box(centre+inside*.007+up*(H-.030),run+up*.013+thick*.014,"paint")
	g.feather(a+up*.001,b+up*.001,inside*.205,.37)
	g.feather(a+inside*.001+up*.074,b+inside*.001+up*.074,up*.163,.21)
	g.feather(a+up*(H-.001),b+up*(H-.001),inside*.255,.24)
	g.feather(a+inside*.001+up*(H-.033),b+inside*.001+up*(H-.033),-up*.265,.18)
	if corner_a:
		g.feather(a+inside*.001,a+inside*.001+up*H,along*minf(.225,run.length()),.20)
	if corner_b:
		g.feather(b+inside*.001,b+inside*.001+up*H,-along*minf(.225,run.length()),.20)
	if kind == "utility" and not is_window:
		g.box(centre+inside*.0017+up*1.35,run+up*.023+thick*.0034,"sage_stripe")
		g.box(centre+inside*.0017+up*1.38,run+up*.004+thick*.0034,"sage_stripe")
	elif kind == "bath":
		g.box(centre+inside*.005+up*1.954,run+up*.012+thick*.010,"jade")
		g.box(centre+inside*.004+up*1.93,run+up*.009+thick*.008,"tile")

func _overpass(a: Vector3, b: Vector3, inward: Vector3) -> void:
	var center := (a+b)*.5+Vector3.UP*H
	var run := (b-a).abs()
	g.box(center+inward*.012-Vector3.UP*.012,run+Vector3.UP*.024+inward.abs()*.024,"paint")
	g.box(center+inward*.007-Vector3.UP*.030,run+Vector3.UP*.013+inward.abs()*.014,"paint")
	g.feather(a+Vector3.UP*(H-.001),b+Vector3.UP*(H-.001),inward*.255,.24)
	g.feather(a+Vector3.UP*(H-.033)+inward*.001,b+Vector3.UP*(H-.033)+inward*.001,-Vector3.UP*.265,.18)

func _trims() -> void:
	_trim(Vector2(0,0),Vector2(3.90,0),Vector3.BACK,"room")
	_trim(Vector2(0,5.50),Vector2(3.90,5.50),Vector3.FORWARD,"room")
	_trim(Vector2(0,0),Vector2(0,5.50),Vector3.RIGHT,"room")
	for x: float in [3.9,4.]:
		var side := Vector3.LEFT if x < 4. else Vector3.RIGHT
		var kind := "room" if x < 4. else "utility"
		_trim(Vector2(x,0.),Vector2(x,2.45 if x==4. else 3.35),side,kind,true,x==4.)
		if x == 4.:
			_trim(Vector2(x,2.55),Vector2(x,3.35),side,kind,true,false)
		_trim(Vector2(x,4.30),Vector2(x,5.50),side,kind,false,true)
		_overpass(Vector3(x,0,3.35),Vector3(x,0,4.30),side)
	_trim(Vector2(4,0),Vector2(4.50,0),Vector3.BACK,"utility",true,false)
	_trim(Vector2(4.50,0),Vector2(6.10,0),Vector3.BACK,"utility",false,false,true)
	_trim(Vector2(6.10,0),Vector2(6.80,0),Vector3.BACK,"utility",false,true)
	_trim(Vector2(6.80,0),Vector2(6.80,2.45),Vector3.LEFT,"utility")
	for z: float in [2.45,2.55]:
		var side := Vector3.FORWARD if z < 2.50 else Vector3.BACK
		_trim(Vector2(4.,z),Vector2(4.16,z),side,"utility",true,false)
		_trim(Vector2(5.15,z),Vector2(6.80,z),side,"utility",false,true)
		_overpass(Vector3(4.16,0,z),Vector3(5.15,0,z),side)
	_trim(Vector2(4.,5.50),Vector2(4.11,5.50),Vector3.FORWARD,"utility",true,false)
	_trim(Vector2(5.07,5.50),Vector2(5.18,5.50),Vector3.FORWARD,"utility",false,true)
	_overpass(Vector3(4.11,0,5.50),Vector3(5.07,0,5.50),Vector3.FORWARD)
	for x: float in [5.18,5.28]:
		var side := Vector3.LEFT if x < 5.23 else Vector3.RIGHT
		var kind := "utility" if x < 5.23 else "bath"
		_trim(Vector2(x,3.14 if x < 5.23 else 3.24),Vector2(x,3.48),side,kind,true,false)
		_trim(Vector2(x,4.30),Vector2(x,5.50),side,kind,false,true)
		_overpass(Vector3(x,0,3.48),Vector3(x,0,4.30),side)
	_trim(Vector2(5.28,3.24),Vector2(6.8,3.24),Vector3.BACK,"bath")
	_trim(Vector2(5.28,5.50),Vector2(6.8,5.50),Vector3.FORWARD,"bath")
	_trim(Vector2(6.8,3.24),Vector2(6.8,5.50),Vector3.LEFT,"bath")

func _jamb(center: Vector3, frame: Basis, width: float) -> void:
	var w := width*.5
	var side := frame.x
	var normal := frame.z
	var up := frame.y
	# Recess the strip into the two finishes. A 12 mm trim standing proud
	# of the physics plane would intersect the slippers during a step.
	g.box(center-up*.0036,Vector3(width,.010,.142),"walnut",frame)
	g.box(center+up*.00185,Vector3(width-.055,.0017,.071),"brass_worn",frame)
	for side_strip:float in [-1.,1.]:
		var edge:=center+normal*(.033*side_strip)
		g.box(edge+up*.00277,Vector3(width-.058,.00031,.0022),"brass",frame)
		var groove:=center+normal*(.024*side_strip)
		g.box(groove+up*.00277,Vector3(width-.058,.00031,.0013),"ebony",frame)
		var foot:=center+normal*(.069*side_strip)+up*.0004
		g.feather(foot-side*(w-.027),foot+side*(w-.027),normal*side_strip*.026,.157)
	for j in 4:
		var head:=center+side*((float(j)-1.5)*(width-.185)/3.)
		g.tube(head+up*.00261,head+up*.00309,.00478,"brass",10)
		g.box(head+up*.00317,Vector3(.0066,.00023,.0011),"ebony",frame*Basis(up,.41*j))
	for sign_x: float in [-1.,1.]:
		var origin := center+side*sign_x*(w-.014)
		g.box(origin+up*1.03, Vector3(.028,2.06,.105),"door_paint",frame,true)
		g.box(origin-side*sign_x*.020+normal*.037+up*1.015,Vector3(.013,2.03,.026),"jamb_dark",frame,frame.z.z>.5)
		for y: float in [.29,1.77]:
			g.tube(origin-side*sign_x*.015+up*y,origin-side*sign_x*.018+up*y,.0047,"brass_worn",8)
		if width>.9:
			# The kitchen leaf was removed. Its small unpainted hinge seats
			# and strike remain visible in the shared hall, not UI markers.
			var face:=origin-side*sign_x*.014
			var keeper:bool=(sign_x>.0)==(frame.z.z>.5)
			if keeper:
				var inward:=-side*sign_x
				var latch:=face+up*.961-normal*.009
				g.rounded_box(latch+inward*.00091,Vector3(.002,.158,.041),
					.00084,"brass_worn",frame,2)
				g.box(latch+inward*.0021,Vector3(.0008,.050,.019),"ebony",frame)
				g.box(latch+inward*.0024-normal*.0088,Vector3(.0009,.055,.003),"brass",frame)
				for s:float in [-1.,1.]:
					var tiny:=latch+inward*.0021+up*.061*s
					g.tube(tiny,tiny+inward*.0009,.0038,"brass",10)
					g.box(tiny+inward*.0011,Vector3(.00046,.00094,.0053),"ebony",frame*Basis(Vector3.RIGHT,.32*s))
			elif frame.z.z>.5:
				for y:float in [.276,1.784]:
					var mortise:=face+up*y-normal*.014
					g.box(mortise-side*sign_x*.00043,Vector3(.0009,.091,.044),"jamb_dark",frame)
					for j:float in [-1.,0.,1.]:
						var pin:=mortise+up*.031*j-side*sign_x*.0008
						g.tube(pin,pin-side*sign_x*.00054,.0024,"brass_worn",7)
	g.box(center+up*2.045,Vector3(width-.056,.030,.105),"door_paint",frame,true)
	for sign_z: float in [-1.,1.]:
		var face := center+normal*sign_z*.052
		for sign_x: float in [-1.,1.]:
			var post := face+side*sign_x*(w+.010)
			g.box(post+normal*sign_z*.007+up*1.025,Vector3(.068,2.05,.014),"door_paint",frame,frame.z.z>.5)
			for shift: float in [.011,.024]:
				g.tube(post+side*sign_x*shift+normal*sign_z*.014,post+side*sign_x*shift+
					normal*sign_z*.014+up*2.05,.0037,"door_paint",8)
			var line := post+side*sign_x*.032
			g.feather(line,line+up*2.05,side*sign_x*.065,.20)
		g.box(face+normal*sign_z*.007+up*2.084,Vector3(width+.088,.068,.014),"door_paint",frame)
		g.tube(face-side*(w+.043)+up*2.105+normal*sign_z*.014,
			face+side*(w+.043)+up*2.105+normal*sign_z*.014,.004,"door_paint",8)
		g.feather(face-side*(w+.042)+up*2.117,face+side*(w+.042)+up*2.117,up*.048,.24)

# Typical white glazed living-room door, parked open on the hinge, not
# substituted by an invisible gap. The center pane has moulded ribbed glass.
func _living_door() -> void:
	var x := 3.442
	var z := 4.316
	g.collision(Vector3(x,1.017,z),Vector3(.874,2.01,.040),Basis.IDENTITY,"LivingDoor")
	for sx: float in [-1.,1.]:
		g.box(Vector3(x+sx*.386,1.017,z),Vector3(.101,2.001,.039),"door_paint")
	for spec in [[.089,.145],[.798,.105],[1.957,.121]]:
		g.box(Vector3(x,spec[0],z),Vector3(.672,spec[1],.039),"door_paint")
	g.box(Vector3(x,.454,z),Vector3(.672,.589,.025),"door_paint")
	g.box(Vector3(x,1.373,z),Vector3(.669,1.048,.010),"frosted")
	for side: float in [-1.,1.]:
		for i in 50:
			var u := x-.326+float(i)*.01328
			g.tube(Vector3(u,.864,z+.0047*side),Vector3(u,1.89,z+.0047*side),.002,"frosted",6)
		for spec in [[.455,.578],[1.374,1.038]]:
			var mid := Vector3(x,spec[0],z+side*.0175)
			for h: float in [-1.,1.]:
				g.box(mid+Vector3.RIGHT*h*.334,Vector3(.020,spec[1]+.018,.012),"door_paint")
				g.box(mid+Vector3.UP*h*spec[1]*.5,Vector3(.650,.020,.012),"door_paint")
				g.tube(mid+Vector3.RIGHT*h*.333-Vector3.UP*spec[1]*.5+Vector3.BACK*side*.006,
					mid+Vector3.RIGHT*h*.333+Vector3.UP*spec[1]*.5+Vector3.BACK*side*.006,.004,"ivory",8)
		var pin := Vector3(x-.376,.965,z+side*.020)
		g.rounded_box(pin,Vector3(.047,.160,.010),.004,"brass_worn")
		g.tube(pin, pin+Vector3.BACK*side*.048,.016,"brass",16)
		g.rounded_box(pin+Vector3(.045,0,side*.048),Vector3(.131,.023,.021),.009,"brass")
		g.tube(pin+Vector3.DOWN*.046,pin+Vector3.DOWN*.046+Vector3.BACK*.008*side,.006,"ebony",10)
	for h: float in [.245,1.81]:
		g.tube(Vector3(3.883,h-.06,z-.011),Vector3(3.883,h+.06,z-.011),.009,"brass_worn")
		g.box(Vector3(3.878,h,z+.007),Vector3(.039,.075,.011),"brass_worn")
	g.feather(Vector3(3.005,.0015,z),Vector3(3.879,.0015,z),Vector3.FORWARD*.074,.33)
	g.feather(Vector3(3.005,.0015,z),Vector3(3.879,.0015,z),Vector3.BACK*.074,.33)
