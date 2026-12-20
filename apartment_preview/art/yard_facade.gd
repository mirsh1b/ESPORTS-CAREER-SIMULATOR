extends RefCounted
## Detail pass on the same courtyard canvas. The long-distance dressing
## reaches only as far as the two windows require. No sky billboard photo.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DARK := Color("394b59")
const STEEL := Color("697d8b")
const METAL := Color("8796a2")
const FRAME := Color("bec3bd")
const SNOW := Color("e6edf1")
const WARM := Color("ffc986")
const CLAY := Color("ab725b")
const PALE := Color("ecbe84")
var yard: RefCounted
var rng := RandomNumberGenerator.new()
var homes: RefCounted

func _init(canvas:RefCounted) -> void:
	yard=canvas
	homes=preload("res://apartment_preview/art/yard_homes.gd").new(canvas)
	rng.seed=19970409

func _t(col:Color,k:float) -> Color:
	return Color(col.r*k,col.g*k,col.b*k)

func _f(x:float,y:float,z:float,w:float,h:float,col:Color,top:=Color.TRANSPARENT) -> void:
	if top.a>0.:
		yard._graded(x,y,z,w,h,col,top)
	else:
		yard._face(x,y,z,w,h,col)

func _q(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color) -> void:
	yard._quad(a,b,c,d,tone)

func _box(x:float,y:float,z:float,w:float,h:float,d:float,col:Color,
		top:=Color.TRANSPARENT) -> void:
	yard._prism(x,y,z,w,h,d,col,top)

func _rod(a:Vector3,b:Vector3,r:float,tone:Color,end_r:=-1.) -> void:
	yard._line(a,b,r,tone,end_r)

func _disk(center:Vector3,dx:Vector3,dy:Vector3,tone:Color,steps:=9) -> void:
	for i in steps:
		var angle := TAU*i/steps
		var point := dx*cos(angle)+dy*sin(angle)
		var other := dx*cos(angle+TAU/steps)+dy*sin(angle+TAU/steps)
		_q(center+point*.001,center+point,center+other,center+other*.001,tone)

func distance_layers() -> void:
	# Several separate layers avoid a hard horizon when looking out sideways.
	_f(0.,-16.,-59.,222.,45.,Color("c9d6dd"),Color("e0e2e5"))
	_f(0.,12.5,-59.,222.,12.,Color("e0e2e5"),Color("c1d0df"))
	_f(0.,26.,-59.,222.,15.,Color("c1d0df"),Color("98b1c9"))
	_f(0.,63.5,-59.,222.,60.,Color("98b1c9"),Color("7792b0"))
	for x in [-47.2,-28.,-8.67,16.51,33.5,50.7]:
		var tower_x: float = x
		var far := -49.3-rng.randf()*3.88
		var top := 20.25+rng.randf()*4.73
		var tone := Color("97a9bb").lerp(Color("becbd4"),rng.randf())
		_box(tower_x,top-12.,far,10.48,24.,5.38,tone,Color("d9e3eb"))
		_f(tower_x,top-.24,far+.015,10.64,.24,_t(tone,.826))
		_f(tower_x-3.13,top-9.83,far+.027,1.56,19.,_t(tone,.882))
		for row in 5:
			var y := top-1.6-row*2.7
			for i in 5:
				var pos := tower_x+(i-2)*2.116
				var tint := _t(tone,.805) if rng.randf()>.21 else Color("cdbda8")
				_f(pos,y,far+.054,1.186,1.211,tint,_t(tint,1.09))
				_f(pos+.173,y,far+.087,.136,1.241,tone)
				if i in [0,4]:
					_box(pos,y-.371,far+.661,1.83,.77,.71,_t(tone,.887),_t(tone,1.08))
		_box(tower_x+.82,top+.65,far-1.13,2.1,1.34,2.7,_t(tone,.879))
		_rod(Vector3(tower_x-.41,top-.43,far-1.18),
			Vector3(tower_x-.41,top+2.416,far-1.18),.10,_t(tone,.81))
	# A slim striped district heat plant stack rises above the far roofs.
	for j in 8:
		var c := Color("a69d9d") if j%2 else Color("c1cbd2")
		var x := 3.776
		var r := .53-.033*j
		var a := Vector3(x,11.02+j*1.29,-51.14)
		_q(a-X*r,a+X*r,a+X*(r-.033)+Y*1.29,a-X*(r-.033)+Y*1.29,c)
		_f(x+r*.51,a.y+.649,a.z+.018,r*.49,1.27,_t(c,.89))
	_f(3.776,21.362,-51.096,.631,.117,Color("8f9da8"))
	_f(3.682,21.565,-51.042,.125,.203,Color("d68e74"))

func rooftop(start:float,z:float,bays:int,roof:float) -> void:
	if z> -26.:
		for i in bays:
			if i%5==4: homes.entrance(start+2.92*i,z)
	var a := start-1.43
	var b := a+bays*2.92
	for j in 3:
		var x := lerpf(a,b,.159+j*.31)
		var channel := Vector3(x,roof+.27,z-1.22)
		_box(x,roof+.502,z-.94,.871,.481,1.42,STEEL,SNOW)
		_box(x,roof+.854,z-.96,1.01,.091,1.57,METAL,SNOW)
		for k in 4:
			_rod(channel-Y*.15+X*.165*k,channel+Y*.647+X*.165*k,.036,STEEL)
		var vent := Vector3(x+.79,roof+.581,z-1.816)
		_rod(vent-Y*.46,vent+Y*.579,.171,METAL)
		_rod(vent+Y*.467-X*.163,vent+Y*.589,.123,STEEL)
		_rod(vent+Y*.467+X*.163,vent+Y*.589,.123,STEEL)
	for bay in bays:
		var x := start+bay*2.92
		# irregular piles built up on the roof coping and a few icicles below
		var p := Vector3(x-1.424,roof+.251,z+.246)
		for i in 6:
			var b0:=p+X*(i*.485)
			var b1:=b0+X*.485
			_q(b0,b1,b1+Y*rng.randf_range(.032,.119),b0+Y*rng.randf_range(.043,.112),SNOW)
		if bay%3==0:
			for i in 7:
				var tip := p+X*(.461+.073*i)-Y*.051
				_rod(tip,tip-Y*rng.randf_range(.076,.263),.035,FRAME,.012)
		if bay%5 in [2,4]:
			var p0:=Vector3(x-1.1,roof+.15,z-1.03)
			var next:=p0+Y*rng.randf_range(1.37,2.39)
			_rod(p0,next,.038,STEEL)
			for i in 3:
				_rod(next-Y*(i*.29)-X*.33,next-Y*(i*.29)+X*.33,.018,STEEL)
			if bay+3<bays:
				var last:=next-Y*.402
				for i in range(1,11):
					var u:=i*.1
					var p1 := next-Y*(.402+2.07*u*(1.-u)+.285*u)+X*(u*8.76)
					_rod(last,p1,.023,STEEL)
					last=p1

func facade(x:float,y:float,z:float,w:float,h:float,col:Color,
		section:int,level:int,stair:bool) -> void:
	homes.bay(x,y,z,w,h,col,section,level,stair)
	# One repaired panel, one damp edge, or just a few weathered seam ends.
	if not stair and (section*7+level*3)%17==7:
		_f(x-.020,y-.13,z+.012,w-.156,h-.377,col.lerp(Color("cfbda5"),.52))
	for j in 4:
		var offset := rng.randf_range(.153,.35)
		var at := x-w*.469+offset*j*.33
		var dark := _t(col,rng.randf_range(.81,.928))
		var tall := rng.randf_range(.12,.75)
		_f(at,y+.5*h-.06-tall*.5,z+.013,.037,tall,_t(col,.966),dark)
	if section%5==0:
		var downpipe:=x-w*.46
		for i in 2:
			_box(downpipe,y-.66+i*1.411,z+.277,.126,.055,.12,STEEL,FRAME)
		if level==0:
			var foot := Vector3(downpipe,-5.464,z+.301)
			_rod(foot,foot+Z*.357-Y*.244,.154,STEEL)
	if level==0:
		_box(x,-5.664,z+.047,w-.023,.759,.057,_t(col,.682),_t(col,.807))
		for j in 2:
			var u := x-.566+j*1.021
			_f(u,-5.437,z+.094,.541,.204,DARK)
			for k in 5:
				_f(u-.232+.116*k,-5.441,z+.114,.026,.188,STEEL)
	elif stair:
		# Line of slightly warmer concrete at stair landings.
		_f(x,y-.978,z+.016,w-.11,.058,_t(col,1.11))

func window(x:float,y:float,z:float,w:float,h:float,frame:Color,tint:Color,warm:bool,
		pivot:float,drapes:Vector2,cross:bool) -> void:
	# From the window reveal outwards, never duplicate coplanar faces.
	_f(x-.034,y+.04,z+.019,w+.18,h+.17,Color("657888"))
	_f(x,y,z+.035,w+.124,h+.121,frame)
	var old := tint
	if warm:
		tint = tint.lerp(Color("f0a265"),rng.randf_range(.12,.47))
	else:
		tint = tint.lerp(Color("42576a"),.29)
	var kind:int=homes.pane(x,y,z,w,h,tint,warm,frame)
	if kind<0:
		_f(x,y,z+.048,w,h,_t(tint,.72),_t(tint,1.15))
	if warm:
		var pendant := x+rng.randf_range(-.24,.20)
		var drop := rng.randf_range(.18,.28)
		_f(pendant,y+h*(.5-drop*.5),z+.061,.018,h*drop,Color("806353"))
		_f(pendant,y+h*(.5-drop),z+.07,.307,.098,Color("ffe5a7"))
		var pos:=Vector3(pendant,y+h*(.5-drop),z+.071)
		_q(pos+Vector3(-.111,.063,0.),pos+Vector3(.111,.063,0.),
			pos+Vector3(.187,-.063,0.),pos+Vector3(-.187,-.063,0.),Color("f7c58e"))
		_f(pendant,y+h*(.5-drop)-.071,z+.076,.247,.037,Color("fff3d4"))
		# Furniture cuts into the lower light, with small window-sill plants.
		var sign_x := 1. if rng.randf()>.421 else -1.
		_f(x+w*.179*sign_x,y-h*.39,z+.067,w*.434,h*.207,_t(tint,.452),_t(tint,.622))
		if rng.randf()>.48:
			_f(x+w*.102,y-h*.271,z+.072,.267,.172,Color("84604b"))
	elif kind<=0:
		_f(x,y-h*.39,z+.064,w,h*.194,_t(tint,.659))
		# Cool reflection of a broken skyline, different in each pane.
		var top:=Vector3(x-w*.5,y+h*.294,z+.061)
		var line:=Color("8a9eaf").lerp(tint,.522)
		_q(top,top+X*w-Y*.184,top+X*w-Y*.199,top-Y*.027,line)
	if rng.randf()<.33:
		var p:=Vector3(x-w*.21,y-h*.39,z+.081)
		_f(p.x,p.y,p.z,.216,.129,DARK)
		for i in 7:
			var end:=p+Vector3(rng.randf_range(-.17,.17),rng.randf_range(.11,.29),0.)
			_rod(p,end,.045,DARK,.017)
	for side:int in [-1,1]:
		var span := drapes.x if side<0 else drapes.y
		var db := x+side*(w*.5-span*.5)
		var cloth := _t(tint,.77 if warm else 1.29)
		if kind>=2: cloth=Color("bc7752") if kind==2 else Color("8d533f")
		if kind==1: cloth=Color("365369")
		if warm and int(absf(x*5.2+y))%3==0: cloth=Color("a46943")
		_f(db,y,z+.086,span,h,cloth,_t(cloth,1.19))
		for i in 3:
			var a := db-side*span*(.394-.229*i)
			_f(a,y-.031,z+.094,span*.094,h-.091,_t(cloth,.763),_t(cloth,.94))
	_f(x,y+h*.435,z+.105,w,h*.131,_t(tint,.65))
	_f(pivot,y,z+.116,.059,h,frame)
	if cross:
		_f(lerpf(pivot,x+w*.5,.5),y+h*.174,z+.119,x+w*.5-pivot,.055,frame)
	# The sash in a few kitchens is tilted inwards.
	if cross and not warm and rng.randf()>.671:
		var a:=Vector3(pivot+.037,y+h*.193,z+.121)
		var b:=Vector3(x+w*.5-.017,y+h*.193,z+.121)
		var delta:=Vector3(-.031,h*.243,0)
		_q(a,b,b+delta,a+delta,DARK)
		_rod(a+delta,b+delta,.040,frame)
		_rod(a,a+delta,.038,frame)
	if old.b < .50 and not warm:
		_f(x-w*.203,y-h*.121,z+.108,.163,.061,METAL)
	_box(x,y-h*.5-.056,z+.184,w+.224,.076,.19,Color("a1adb5"),SNOW)

func balcony(x:float,y:float,z:float,w:float,level:int,finish:Color,
		glazed:bool,glass:Color,carpet:bool) -> void:
	var scheme := posmod(roundi(x*71.36)+level*3,11)
	homes.washing(x,y,z,w,level,glazed,carpet or scheme in [4,8])
	var bars := not glazed and scheme in [0,2,5,8,9]
	var bronze := Color("958067")
	var frame := bronze if scheme in [6,10] else FRAME
	_box(x,y-.018,z+.92,w+.031,.144,.947,STEEL,SNOW)
	_f(x,y-.079,z+.933,w+.026,.034,_t(STEEL,.68))
	for side: int in [-1,1]:
		var edge := x+side*(w*.5-.027)
		_box(edge,y+.412,z+.892,.057,.84,.89,_t(finish,.72),SNOW)
		_f(edge,y+.41,z+.934,.043,.86,_t(finish,.67))
		var low := Vector3(edge,y-.102,z+.713)
		_rod(low,low-Y*.408-Z*.705,.062,_t(STEEL,.78))
		_rod(low-Y*.016,low-Y*.066-Z*.687,.047,METAL)
	if bars:
		# The older balconies retain simple steel grilles; a few contain
		# a box of winter supplies, a muted throw or a folded chair.
		if rng.randf()>.233:
			var o := Vector3(x-.574,y,z+.666)
			_box(o.x,o.y+.267,o.z,.658,.432,.39,bronze,FRAME)
			for k in 3:
				_f(o.x,o.y+.139+.123*k,o.z+.012,.655,.032,STEEL)
		for j in 17:
			_f(x+(j-8)*w*.058,y+.435,z+.937,.031,.799,DARK)
		for dy in [.126,.708]:
			_f(x,y+dy,z+.945,w,.042,STEEL)
		_box(x,y+.086,z+.951,w,.096,.065,finish,METAL)
	else:
		var pale := Color("b2c1bb") if scheme%3 else Color("96a1a1")
		var slat := finish.lerp(pale,.37 if scheme%2 else .057)
		_box(x,y+.427,z+.91,w,.83,.08,slat,FRAME)
		_f(x,y+.075,z+.922,w,.061,_t(slat,.62))
		if scheme in [3,4,9]:
			for j in 5:
				_f(x,y+.163+j*.141,z+.927,w-.09,.121,_t(slat,.83),_t(slat,1.08))
		else:
			var count:=12 if scheme%2 else 4
			for j in count:
				var u := x+(float(j+.5)/count-.5)*(w-.067)
				_f(u,y+.451,z+.925,.028,.732,_t(slat,.75))
				_f(u+.024,y+.452,z+.927,.018,.728,_t(slat,1.13))
		# Moisture stains under two fasteners.
		for i in 2:
			var u := x+.44+i*.216
			_f(u,y+.701,z+.938,.037,.234,_t(slat,.94),slat.lerp(CLAY,.42))
	_box(x,y+.872,z+.963,w+.066,.086,.117,METAL,SNOW)
	if glazed:
		_glazing(x,y,z,w,frame,glass,scheme)
	else:
		_laundry(x,y,z,w,scheme)
		if carpet or scheme in [4,8]:
			_throw(x-.457,y+.806,z+.989,scheme)
	if scheme in [2,6] and level>1:
		_dish(Vector3(x+w*.489,y+.718,z+.98))
	if scheme==1:
		_box(x+.54,y+.854,z+1.182,.76,.26,.23,_t(CLAY,.88),SNOW)
		for i in 9:
			var twig:=Vector3(x+.25+i*.08,y+.971,z+1.043)
			_rod(twig,twig+Y*rng.randf_range(.046,.21)+X*rng.randf_range(-.08,.08),.018,DARK)

func _glazing(x:float,y:float,z:float,w:float,frame:Color,glass:Color,scheme:int) -> void:
	var frames := 4 if scheme in [1,3,7,9] else 3
	var width := (w-.042)/float(frames)
	var lit := scheme in [0,5] or glass.r>.69
	var tint := Color("dda56e") if lit else glass.lerp(DARK,.293)
	var left := x-.5*w+.021
	_f(x,y+1.654,z+.884,w,1.482,DARK)
	for j in frames:
		var center := left+width*(j+.5)
		var lower := tint.lerp(DARK,.22+.10*cos(j*2.7+x))
		var upper := _t(tint,1.15+.16*cos(j*2.7+y))
		_f(center,y+1.654,z+.897,width-.021,1.459,lower,upper)
		_f(center-width*.466,y+1.653,z+.938,.053,1.516,frame)
		_f(center,y+1.071,z+.916,width-.037,.33,_t(lower,.76),lower)
		if not lit and j%2:
			var a := Vector3(center-width*.419,y+2.053,z+.923)
			var b := a+X*(width*.872)-Y*.14
			_q(a,b,b-Y*.291,a-Y*.172,lower.lerp(upper,.86))
		if lit and j==1:
			_f(center,y+2.081,z+.924,.314,.18,Color("ffe7b0"))
		if scheme%3==0:
			_f(center,y+2.083,z+.927,width-.019,.054,frame)
		if j==0 and scheme in [1,5,7]:
			for k in 6:
				_f(center,y+1.603+k*.118,z+.922,width-.087,.074,_t(METAL,1.1))
	_f(x+w*.485,y+1.659,z+.951,.054,1.5,frame)
	for side:float in [-1.,1.]:
		var edge := Vector3(x+w*.49*side,y+.894,z+.899)
		_q(edge,edge-Z*.791,edge-Z*.791+Y*1.506,edge+Y*1.506,_t(tint,.71))
		_rod(edge-Z*.35,edge+Y*1.52-Z*.35,.044,frame)
	_box(x,y+2.42,z+1.,w+.10,.086,.98,STEEL,SNOW)
	_f(x,y+2.466,z+1.01,w+.134,.047,SNOW)

func _laundry(x:float,y:float,z:float,w:float,scheme:int) -> void:
	if not scheme in [2,5,7,10]: return
	for s: float in [-1.,1.]:
		var a:=Vector3(x+s*(w*.5-.183),y+.849,z+.85)
		_rod(a,a+Y*.953+Z*.22,.043,METAL)
	_rod(Vector3(x-w*.5+.183,y+1.765,z+1.063),Vector3(x+w*.5-.183,y+1.737,z+1.063),.022,STEEL)
	if scheme in [2,10]:
		for i in 3:
			var u := x-.637+.513*i
			var h := .378 if i%2 else .563
			var linen := [Color("c4cbd0"),Color("8194a7"),Color("b29b91")][i] as Color
			_f(u,y+1.757-.5*h,z+1.077,.43,h,_t(linen,.86),linen)
			for k in 2:
				_f(u+(k-.5)*.352,y+1.762,z+1.094,.04,.113,CLAY)

func _throw(x:float,y:float,z:float,scheme:int) -> void:
	var base := Color("92524a") if scheme%2 else Color("637b7e")
	_f(x,y-.287,z,.692,.761,_t(base,.89),base)
	for k in 3:
		_f(x,y-.603+.057*k,z+.007,.666,.027,Color("c2a887"))
	for k in 8:
		_f(x-.29+.081*k,y-.686,z+.012,.036,.076,FRAME)
	_box(x,y+.096,z,.695,.031,.159,base)

func _dish(o:Vector3) -> void:
	var center := o+Vector3(.191,.17,.308)
	_rod(o,center,.057,STEEL)
	_disk(center,X*.22,Y*.259,STEEL,17)
	_disk(center+Z*.013,X*.202,Y*.241,FRAME,17)
	_rod(center+Y*.029,center+Vector3(.185,.081,.345),.043,METAL)
	_disk(center+Vector3(.19,.084,.359),X*.043,Y*.041,DARK,8)
