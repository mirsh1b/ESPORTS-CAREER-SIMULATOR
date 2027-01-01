extends RefCounted
## Shared arc, LCD layers and pointer projection for the two curved monitors.
const R:=Vector3.RIGHT
const U:=Vector3.UP
const F:=Vector3.BACK
const BLACK:=Color("171624")
const DARK:=Color("0c0c14")
const STEPS:=48
const MONO_SIZE:=Vector2(.5984,.3366)
const WIDE_SIZE:=Vector2(.793,.346)
const MONO_P:=Vector3(-.045,1.066,.194)
const WIDE_P:=Vector3(-.034,1.083,.174)
var mono:bool
var center:Vector3
var size:Vector2
var sag:float
var browser_w:float

func _init(level:int):
	mono=level==2
	center=MONO_P if mono else WIDE_P
	size=MONO_SIZE if mono else WIDE_SIZE
	sag=.023 if mono else .047
	browser_w=size.x

func _curve(x:float) -> Vector3:
	return center+R*x+F*(sag*pow(2.*x/size.x,2.))

func cursor(uv:Vector2) -> Vector3:
	var x:float=(clampf(uv.x,.03,.94)-.5)*browser_w
	var y:float=(.5-clampf(uv.y,.04,.94))*size.y
	# The moving part is translated in the room frame, after desk rotation.
	return Vector3((_curve(x)-center).z+.001,y,-x)

func _strip(d,material:String,width:float,offset:float) -> void:
	for i in STEPS:
		var u:=float(i)/STEPS
		var a:=_curve((u-.5)*width)
		var b:=_curve((u+1./STEPS-.5)*width)
		d.panel((a+b)*.5+F*offset,b-a,-U*size.y,material,Color.WHITE,Rect2(u,0,1./STEPS,1))

func screen(d) -> void:
	var real_visual:=preload("res://apartment_preview/room/monitor_assets.gd").add(d,"primary_%d"%(2 if mono else 3),center)
	# A constant arc across the bezel, boot logo and live LCD.
	if not real_visual:
		for i in STEPS:
			var a:=_curve((float(i)/STEPS-.5)*size.x)
			var b:=_curve((float(i+1)/STEPS-.5)*size.x)
			var mid:=(a+b)*.5
			d.push(mid,Basis(U,-atan2(b.z-a.z,b.x-a.x)))
			d.box(-F*.011,Vector3(a.distance_to(b)+.0006,size.y+.019,.020),"plastic",BLACK)
			for s:float in [-1.,1.]:
				d.box(U*s*(size.y*.5+.0045),Vector3(a.distance_to(b)+.0005,.009,.006),"metal",DARK)
			d.pop()
	for s:float in [-1.,1.]:
		var edge:=_curve(s*size.x*.5)
		if not real_visual:d.box(edge+Vector3(s*.0045,0,-.008),Vector3(.010,size.y+.019,.023),"metal",DARK,.002)
		d.collider("CurvedLCD",center+Vector3(s*size.x*.25,0,.009),Vector3(size.x*.5,.36,.065))
	d.box(_curve(size.x*.5-.020)-U*(size.y*.5+.008)+F*.003,Vector3(.01,.001,.002),"lcd_led",Color("36a2ff"))
	if mono and not real_visual:
		for i in [-1,0,1]:
			var mark:=center+Vector3(i*.005,-size.y*.5-.0045,.0031)
			d.panel(mark,R*.0027,-U*.0048-R*.002,"metal",Color("b6bac1"))
		var hub:=Vector3(center.x,.789,.122)
		d.box(hub+U*.13,Vector3(.052,.274,.047),"metal",BLACK,.007)
		for side:float in [-1.,1.]:
			var end:=hub+Vector3(side*.191,-.029,.164)
			var rail:=end-hub
			d.push((hub+end)*.5,Basis.looking_at(rail,U))
			d.box(Vector3.ZERO,Vector3(.018,.009,rail.length()),"metal",DARK,.003)
			d.pop()
			d.cylinder(end-U*.005,end,.009,"rubber",DARK,12)
			d.shade(end-U*.0043,.049,.043,.6,true)
		d.tube([hub,hub+Vector3(0,-.026,-.074)],.008,"metal",DARK,10)
	elif not real_visual:
		# The wide base bridges the cable channel and the front mat.
		for x:float in [-.069,.061]:
			for z:float in [.068,.139]:
				d.cylinder(Vector3(x,.755,z),Vector3(x,.765,z),.009,"rubber",DARK,14)
		d.box(Vector3(-.004,.771,.101),Vector3(.172,.017,.106),"metal",Color("383444"),.007)
		d.cylinder(Vector3(0,.777,.094),Vector3(0,1.108,.094),.015,"metal",BLACK,26)
	if not real_visual:d.box(center-F*.050,Vector3(.18,.115,.063),"plastic",BLACK,.010)
	else:
		var foot:=Vector3(center.x,.772,.100 if not mono else .122)
		d.tube([center+Vector3(-.071,-size.y*.31,-.052),center+Vector3(-.070,-size.y*.31-.022,-.075),foot+U*.067+R*.021,foot+U*.012-F*.046],.003,"rubber",BLACK,9,5)
	_strip(d,"lcd_black",size.x,.0001)
	for layer in [["Firmware","post"],["Starting","start"],["Desktop","display"]]:
		d._moving_begin(layer[0])
		var w:=browser_w if layer[0]=="Desktop" else size.y*1.25
		_strip(d,layer[1],w,.00075)
		d._moving_end()
	d._moving_begin("Meter")
	for i in 5:d.panel(center+Vector3((i-2)*.004,-.03,.0011),R*.003,-U*.002,"meter_ink",Color.WHITE)
	d._moving_end()
	d._moving_begin("Cursor")
	for i in 13:
		var w:=mini(i+1,10) if i<10 else 3
		d.panel(center+Vector3(.00028*w,-i*.00055,.0017),R*.00055*w,-U*.00058,"cursor",Color.WHITE)
	d._moving_end()
	d.set_pointer_uv(Vector2(.65,.44))
