extends RefCounted
## Outside the two windows. Everything here is scenery: no script callback,
## interaction, external mesh, collision or navigation volume. Share one
## two-sided vertex-colour batch with the original birches and apartment block.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const GROUND := -6.05
const SNOW := Color("e1eaf2")
const BLUE := Color("a4b4c6")
const IVORY := Color("d2d7d2")
const STEEL := Color("596976")
const TAR := Color("29343d")
const RUST := Color("985343")
const STONE := Color("8792a0")
const ROAD := Color("727f89")
const LAMP := Color("fada9a")
const NEW_SNOW := Color("f3f5f7")
var yard: RefCounted
var rng := RandomNumberGenerator.new()

func _init(canvas: RefCounted) -> void:
	yard = canvas
	rng.seed = 19840217

func _q(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	yard._quad(a,b,c,d,col)

func _fade(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,far: Color) -> void:
	yard._quad(a,b,c,d,col)
	var f:Color = yard._twilight(far)
	yard.colors[-1] = f
	yard.colors[-2] = f

func _cast(col:Color,k:float) -> Color:
	return Color(col.r*k,col.g*k,col.b*k)

func _hull(x:float,y:float,z:float,w:float,h:float,depth:float,col:Color,top:=Color.TRANSPARENT) -> void:
	yard._prism(x,y,z,w,h,depth,col,top)

func _face(x:float,y:float,z:float,w:float,h:float,col:Color) -> void:
	yard._face(x,y,z,w,h,col)

func _rod(p:Vector3,q:Vector3,width:float,col:Color) -> void:
	yard._line(p,q,width,col)

func build() -> void:
	_snowfield()
	_slush()
	_snowbanks()
	_entrances()
	_lamps()
	_traces()
	_vehicles()
	_garden()
	_garages()
	_weather()

# Soft shading is baked into the visible face of the snow, rather than a stack of
# transparent full-screen quads. Height values are metres above the snow base.
func _patch(x:float,z:float,w:float,d:float,h:float,core:Color,edge:Color,
		y:=.012,swirl:=.0,steps:=14) -> void:
	var p := Vector3(x,GROUND+y,z)
	var last: PackedVector3Array
	var shades: PackedColorArray
	var rings:= 6 if h>.115 else 4
	for j in rings:
		var r := .0008 if j==0 else float(j)/float(rings-1)
		var points := PackedVector3Array()
		var tint := PackedColorArray()
		for i in steps:
			var a := TAU*i/steps
			var stretch := 1.+swirl*(.083*cos(a*3.+x*.61)+.055*sin(a*7.+z*2.39))
			var bump := h*(1.-pow(r,2.1))*(1.+.11*r*sin(a*3.+z))
			var vec := Vector3(cos(a)*w,bump,sin(a)*d)
			points.append(p+Vector3(vec.x*r*stretch,bump,vec.z*r*stretch))
			var t := core.lerp(edge,pow(r,1.31))
			tint.append(_cast(t,1.-minf(.20,h*.39)*r*maxf(0.,cos(a+.24))))
		if j>0:
			for i in steps:
				var k := (i+1)%steps
				_fade(last[i],last[k],points[k],points[i],shades[i],tint[i])
				yard.colors[-3] = yard._twilight(shades[k])
				yard.colors[-2] = yard._twilight(tint[k])
		last=points
		shades=tint

func _snowfield() -> void:
	_hull(0.,GROUND-.11,3.,112.,.22,56.,BLUE,SNOW)
	_hull(0.,GROUND+.006,-9.41,100.,.012,4.81,ROAD,ROAD)
	for i in 33:
		var px := -17.+rng.randf()*42.
		var pz := -3.-rng.randf()*20.
		if pz< -8.6 and pz> -15.75: continue
		_patch(px,pz,rng.randf_range(.8,2.24),rng.randf_range(.25,1.39),.006,
			SNOW.lerp(BLUE,rng.randf_range(.10,.31)),SNOW,.002,1.27,10)
	for pair:Vector2 in [Vector2(-7.74,.64),Vector2(-19.47,.72)]:
		var hue := Color("aab6c1")
		_hull(0,GROUND+.015,pair.x+pair.y,86.,.03,pair.y*2.,STONE,hue)
		for j in range(-23,33):
			var x := float(j)*.91
			for i in 3:
				var w := .18 if i!=1 else .83
				var z := pair.x+float(i-1)*.52
				var z0 := z-w*.5+rng.randf_range(-.065,.016)
				var z1 := z+w*.5+rng.randf_range(-.014,.078)
				var c := hue.lerp(SNOW,rng.randf_range(.25,.52) if i!=1 else rng.randf_range(.05,.24))
				var p := Vector3(x,GROUND+.034+i*.0007,z0)
				var dir := Z*(z1-z0)
				_fade(p,p+dir,p+dir+X*.91,p+X*.91,c,c.lerp(hue,.37))
	# Paths towards lit entrance canopies.
	for x:float in [-7.07,7.53,22.13]:
		_hull(x,GROUND+.018,-14.03,1.55,.036,10.05,STONE,Color("a7b3c2"))
		for j in 14:
			var z := -14.1-j*.7
			var c := Color("cbd5da")
			for s: float in [-1.,1.]:
				var side := x+s*.753
				var p := Vector3(side,GROUND+.039,z)
				var edge := p-X*s*rng.randf_range(.07,.22)
				_fade(p,p-Z*.70,edge-Z*.693,edge,c,Color("aab7c5"))

func _slush() -> void:
	# Two swept tyre paths on each side, a dirty median and broken icy lips.
	# In this hand-sized scene the road is seen at a shallow downward angle:
	# very broad painted stripes would appear as a railway track.
	var keep:=rng.state
	var profile := [
		Vector2(-9.33,.88),Vector2(-9.54,.64),Vector2(-9.86,.35),
		Vector2(-10.07,.26),Vector2(-10.16,.06),Vector2(-10.33,.022),
		Vector2(-10.46,.129),Vector2(-10.57,.286),Vector2(-10.78,.34),
		Vector2(-11.29,.265),Vector2(-11.54,.205),Vector2(-11.66,.018),
		Vector2(-11.84,.032),Vector2(-11.98,.143),Vector2(-12.15,.311),
		Vector2(-12.38,.395),Vector2(-12.67,.365),Vector2(-12.95,.21),
		Vector2(-13.13,.14),Vector2(-13.23,.032),Vector2(-13.41,.016),
		Vector2(-13.52,.184),Vector2(-13.73,.31),Vector2(-13.97,.407),
		Vector2(-14.18,.71)]
	var old: PackedVector3Array
	var old_t: PackedColorArray
	for i in 155:
		var x := -23.+i*.326
		var row := PackedVector3Array()
		var tint := PackedColorArray()
		var wander := .088*sin(.49*x)+.035*sin(.86*x+.45)
		for j in profile.size():
			var line:Vector2 = profile[j]
			var z := line.x + wander + rng.randf_range(-.025,.025)
			var wet := line.y + rng.randf_range(-.07,.082)+.065*sin(x*1.6+j*.4)
			var col := Color("404d5b").lerp(Color("c2ced8"),clampf(wet,.0,1.))
			var x_lamp := fposmod(x+8.6-.584+5.73,11.46)-5.73
			# Sodium light reaches the near kerb. Its reflection breaks into
			# uneven fragments on the ruts instead of a uniform yellow stripe.
			var lit := (1.-smoothstep(.0,1.92,absf(x_lamp)))*smoothstep(-14.36,-9.6,z)
			col=col.lerp(Color("dbc398"),lit*rng.randf_range(.036,.265))
			var p := Vector3(x,GROUND+.026+line.y*.016,z)
			row.append(p)
			tint.append(col)
		if i>0:
			for j in profile.size()-1:
				_q(old[j],row[j],row[j+1],old[j+1],old_t[j])
				yard.colors[-3] = yard._twilight(tint[j])
				yard.colors[-2] = yard._twilight(tint[j+1])
				yard.colors[-1] = yard._twilight(old_t[j+1])
		old=row
		old_t=tint
	for i in 235:
		var x := rng.randf_range(-18.,21.)
		var lane := [-9.74,-10.318,-11.7,-12.24,-13.21,-13.89][i%6] as float
		var z := lane+rng.randf_range(-.231,.261)
		var p := Vector3(x,GROUND+.043,z)
		var dx := X*rng.randf_range(.12,.95)+Z*rng.randf_range(-.036,.036)
		var dz := Z*rng.randf_range(.01,.055)
		var tone := Color("73889b").lerp(Color("475663"),rng.randf())
		if i%6==0: tone=Color("abb8c0")
		_fade(p,p+dz,p+dx+dz*.71,p+dx,tone,tone.lerp(ROAD,.62))
	_thaw()
	# Intermittent reflections of the low street lamps where snow has melted.
	for light_x:float in [-8.6,2.81,14.4]:
		for i in 19:
			var z := -9.83-i*.164
			var x := light_x+.55+rng.randf_range(-.59,.66)
			var p := Vector3(x,GROUND+.047,z)
			var dx := X*rng.randf_range(.06,.68)+Z*rng.randf_range(-.015,.026)
			var tone := Color("aea78a").lerp(Color("677686"),rng.randf())
			var highlight:=1.-smoothstep(.04,.61,absf(x-light_x-.55))
			var lifted:=tone.lerp(Color("e6c689"),highlight*.72)
			_fade(p,p+Z*.035,p+dx+Z*.017,p+dx,lifted,ROAD)
	rng.state=keep

func _thaw() -> void:
	# Thin oblique ruts, interrupted by drifting pellet-shaped areas of thaw.
	# Different edges on each side so the verge never reads as road markings.
	var noise:=RandomNumberGenerator.new()
	noise.seed=910187
	for j in 4:
		var base:float=[-10.29,-11.72,-11.818,-13.308][j]
		var start:float=-16.0+noise.randf()*1.46
		var old:Vector3
		var edge:Vector3
		var tone:=Color("445263")
		for k in 158:
			var x:=start+k*.264
			var z:=base+.085*sin(.49*x)+.035*sin(.86*x+.45)+.088*sin(.68*x+1.86*j)
			var p:=Vector3(x,GROUND+.041+j*.00048,z+noise.randf_range(-.012,.012))
			var q:=p+Z*noise.randf_range(.048,.107)
			var shade:=Color("324352").lerp(Color("60707d"),noise.randf())
			if k>0 and noise.randf()<.86:
				_fade(old,edge,q,p,tone,shade)
			old=p
			edge=q
			tone=shade
	for i in 470:
		var x:=noise.randf_range(-17.,23.)
		var z:=(-14.155 if i%2 else -9.419)+noise.randf_range(-.16,.16)
		z+= (.21*cos(x*2.7)+.095*sin(4.09*x))
		var u:=noise.randf_range(.023,.18)*X
		var v:=noise.randf_range(.011,.096)*Z
		var p:=Vector3(x,GROUND+.048+.0002*(i%9),z)
		var top:=Color("c9d5d9").lerp(Color("829099"),noise.randf())
		_fade(p-u,p-v,p+u*.72,p+v,top,_cast(top,.81))
	# Bare patches of slush join the road to an empty space between two cars.
	# Two joined grooves with crumbly lips, not dashes painted on the asphalt.
	for k in 2:
		var a:=Vector3(10.73,GROUND+.054,-11.81-1.42*k)
		var b:=a-X*3.04
		var c:=Vector3(6.88,GROUND+.054,-14.918-.617*k)
		var d:=Vector3(3.83,GROUND+.054,-14.95-1.41*k)
		var prev:=PackedVector3Array()
		var old:=PackedColorArray()
		for j in 71:
			var u:float=.118+.882*j/70.
			var p:=a.bezier_interpolate(b,c,d,u)
			var dir:=a.bezier_derivative(b,c,d,u).cross(Y).normalized()
			var verge:=1.-smoothstep(-14.35,-13.93,p.z)
			var floor_tone:=Color("607083").lerp(Color("dfe9f1"),verge)
			var ice:=Color("35485b").lerp(Color("798899"),verge)
			var powder:=Color("788993").lerp(Color("e5eef5"),verge)
			var pressure:float=smoothstep(.115,.36,u)*(1.-smoothstep(.88,1.,u))
			pressure*=.88+.09*cos(j*.834)+noise.randf_range(-.041,.071)
			var grain:=noise.randf_range(-.007,.007)
			var row:=PackedVector3Array()
			var shade:=PackedColorArray()
			var slice:Array[Vector2]=[Vector2(-.158,.0),Vector2(-.117,-.47),Vector2(-.094,.25),
				Vector2(-.069,.86),Vector2(-.035,.71),Vector2(-.021,.54),
				Vector2(.016,.90),Vector2(.04,.65),Vector2(.07,.88),
				Vector2(.096,.14),Vector2(.115,-.64),Vector2(.158,.0)]
			for m in slice.size():
				var pr:Vector2=slice[m]
				var width:=pr.x+grain+noise.randf_range(-.005,.005)
				row.append(p+dir*width+Y*.006*(-pr.y+.5))
				var tone:=ice if pr.y>=.0 else powder
				shade.append(floor_tone.lerp(tone,pressure*absf(pr.y)))
			if j>0:
				for m in row.size()-1:
					_q(prev[m],row[m],row[m+1],prev[m+1],old[m])
					yard.colors[-3]=yard._twilight(shade[m])
					yard.colors[-2]=yard._twilight(shade[m+1])
					yard.colors[-1]=yard._twilight(old[m+1])
				if j%2==1 and pressure>.37:
					var v:=dir*(.107 if j%4==1 else -.117)
					var w:=dir*noise.randf_range(.017,.043)
					_fade(p+v-w+Y*.013,p+v+w+Y*.013,p+v+dir.cross(Y)*.033+Y*.014,
						p+v-w*.3+dir.cross(Y)*.031+Y*.014,powder,floor_tone)
			prev=row
			old=shade

func _ridge(start:float,end:float,z:float,signum:float) -> void:
	# Tapered ridges excavated between pavement and road. A shared cross-section
	# keeps a continuous silhouette even when low winter light catches the edge.
	var noise:=RandomNumberGenerator.new()
	noise.seed=1007+int(z*461.+start*238.)
	var last:=PackedVector3Array()
	var shades:=PackedColorArray()
	var steps:=ceili((end-start)/.216)
	for i in steps+1:
		var x:=lerpf(start,end,float(i)/steps)
		var amount:=smoothstep(.0,.73,minf(x-start,end-x))
		var thump:=sin(x*1.633+z*.87)*.066+cos(x*4.116+z)*.034
		var rise:=amount*(.224+thump+noise.randf_range(-.034,.037))
		var depth:=.586+.081*cos(x*2.323+z)+noise.randf_range(-.046,.058)
		var axis:=z+sin(x*2.113)*.081+cos(x*.547+z)*.063
		var row:=PackedVector3Array()
		var tint:=PackedColorArray()
		for k in 9:
			# k=0 is the swept pavement side; k=8 is wet roadside grit.
			var u:=k*.25-1.
			var h:=rise*(1.-pow(absf(u),1.75 if u<0. else 2.64))
			var wz:=axis+signum*depth*u*(1.12 if u>0. else .95)
			var p:=Vector3(x+noise.randf_range(-.04,.04),GROUND+.008+h,wz+noise.randf_range(-.046,.046))
			var col:=Color("b8c5d3").lerp(NEW_SNOW,.71+.13*cos(x*3.4+z))
			if u<0.0:
				col=col.lerp(Color("99a8bd"),absf(u)*.86)
			else:
				col=col.lerp(Color("758392") if signum<0. else Color("8ba3b5"),smoothstep(.03,1.,u))
			var lamp:=1.-smoothstep(.24,1.43,absf(fposmod(x+8.28+5.73,11.46)-5.73))
			if signum<0.: col=col.lerp(Color("ecdbaf"),lamp*.19)
			var shade:=.985+thump*.196+noise.randf_range(-.046,.037)
			row.append(p)
			tint.append(_cast(col,shade))
		if i>0:
			for j in 8:
				_q(last[j],row[j],row[j+1],last[j+1],shades[j])
				yard.colors[-3]=yard._twilight(tint[j])
				yard.colors[-2]=yard._twilight(tint[j+1])
				yard.colors[-1]=yard._twilight(shades[j+1])
		last=row
		shades=tint

func _snowbanks() -> void:
	for z:float in [-8.89,-16.77]:
		var signum:float=-1. if z> -11. else 1.
		for strip:Vector2 in [Vector2(-24.6,-7.84),Vector2(-6.3,6.76),Vector2(8.30,21.36),Vector2(22.90,30.77)]:
			_ridge(strip.x,strip.y,z,signum)
		for i in 36:
			var x:= -19.+1.262*i+rng.randf_range(-.59,.48)
			if absf(x+7.07)<.91 or absf(x-7.53)<.90 or absf(x-22.13)<.94: continue
			var s:=signum*(.483 if i%4!=3 else -.413)
			var h:=rng.randf_range(.047,.208)
			var lit:=Color("b6c6d6") if s*signum>0. else SNOW
			var grit:=Color("84929d") if s*signum>0. else BLUE
			_patch(x,z+s+rng.randf_range(-.105,.075),
				rng.randf_range(.24,.69),rng.randf_range(.142,.286),h,lit,grit,.011,1.27,13)
	for i in 35:
		var x := -19.+i*1.41
		if absf(x+7.07)<1.17 or absf(x-7.53)<1.17 or absf(x-22.13)<1.17: continue
		_patch(x,-23.69+rng.randf_range(-.33,.35),1.37,.91,rng.randf_range(.23,.66),
			BLUE.lerp(SNOW,rng.randf()*.63),BLUE,.012,1.59,14)
	for loc:Vector2 in [Vector2(-.5,-6.27),Vector2(6.39,-8.70),Vector2(10.24,-6.35),
			Vector2(-8.118,-6.15),Vector2(3.13,-16.10),Vector2(13.13,-16.18)]:
		_patch(loc.x,loc.y,.72,.49,.136,BLUE,SNOW,.042,1.07,14)
		# Soft groundward contact thrown by the tree in front of the snow.
		if loc.y> -8.:
			_patch(loc.x-.201,loc.y-.048,1.21,.39,.032,STONE,SNOW,.01,.95,13)

func _traces() -> void:
	# Two winding lines of winter-boot impressions in the nearest pavement,
	# with the heel and tread separated. No change to the shared random stream.
	var prints:=RandomNumberGenerator.new()
	prints.seed=12167
	for route in 2:
		var step:=0.
		var count:=15 if route==0 else 20
		for i in count:
			step+=prints.randf_range(.484,.642)
			var x:=(-5.65+step) if route==0 else (14.163-step)
			var road:= -7.816+.084*cos(1.31*x)+.129*float(i%2)+.152*float(route)
			if absf(x-2.81)<.72 or absf(x-6.39)<.58 or (route==1 and i%7==3): continue
			var foot:=Vector3(x,GROUND+.052,road)
			var toe:=Vector3(-1. if route else 1.,.0,prints.randf_range(-.24,.24)).normalized()
			var sole:=toe.cross(Y)*.061
			var dirty:=Color("79878d").lerp(STONE,prints.randf())
			# Irregular elliptical toe and heel. A glacis of compacted powder
			# on one rim keeps them legible at a steep angle from the room.
			for half in 2:
				var center:=foot+toe*(.061 if not half else -.069)
				var u:=toe*(.089 if not half else .042)
				var v:=sole*(.98 if not half else .76)
				for k in 8:
					var a:=TAU*k/8.
					var b:=TAU*(k+1)/8.
					var p:=v*cos(a)+u*sin(a)
					var q:=v*cos(b)+u*sin(b)
					var fringe:=BLUE if k>2 else dirty.lerp(BLUE,.48)
					_fade(center+p*.033,center+q*.033,center+q,center+p,dirty,fringe)
			for k in 2:
				var p:=foot+toe*(.034+.058*k)+Y*.003
				_q(p+sole*.773,p-sole*.773,p-sole*.722+toe*.006,p+sole*.722+toe*.006,BLUE)
	for path:Vector3 in [Vector3(-8.04,-18.80,.08),Vector3(-6.47,-23.38,-.16),
			Vector3(6.47,-22.87,.14),Vector3(10.25,-8.16,-.32),Vector3(.32,-2.36,.42)]:
		var n := 17 if path.y< -14. else 11
		for i in n:
			var x := path.x+path.z*i+.063*cos(.91*i)+.19*float(i%2)
			var z := path.y+(.46*i if path.y< -14. else -.51*i)
			if z> -13. and path.y< -14.: continue
			if z< -9.08 and path.y> -13.: continue
			var u := Vector3(.048,0,.048*path.z)
			var v := Vector3(path.z*.208,0,.115)
			var p := Vector3(x,GROUND+.0395,z)
			_fade(p-u-v*.70,p+u-v*.70,p+u*.85+v*.74,p-u*.85+v*.74,STONE,BLUE)
			_q(p-u*.7+v,p+u*.7+v,p+u*.63+v*1.47,p-u*.63+v*1.47,BLUE)
	for i in 118:
		var p := Vector3(rng.randf_range(-19.,20.),GROUND+.041,rng.randf_range(-20.05,-18.78))
		var v := Vector3(rng.randf_range(.035,.22),0.,rng.randf_range(-.05,.047))
		var u := Z*rng.randf_range(.01,.063)
		_fade(p,p+v,p+v+u*.78,p+u,STONE.lerp(BLUE,.65),BLUE)

func _vehicles() -> void:
	var cars := preload("res://apartment_preview/art/yard_cars.gd").new()
	cars.build(self)

func _entrances() -> void:
	for x:float in [-7.07,7.53,22.13]:
		# Coarse stair treads with short doubled handrails, thaw puddle below.
		_patch(x,-21.956,1.28,.97,.002,Color("798492"),Color("b1bec8"),.045,.92,14)
		for i in 4:
			var y := GROUND+.109+.134*i
			var z := -22.11-.337*i
			_hull(x,y-.065,z,2.50,.157,.43 if i<3 else 1.07,STEEL,STONE if i>0 else BLUE)
			_face(x,y,z+.006,2.51,.037,BLUE)
		for side:float in [-1.,1.]:
			var rail := x+side*1.14
			var p := Vector3(rail,GROUND+1.10,-22.221)
			var q := p+Vector3(0,.439,-1.13)
			for k in 3:
				var u := p.lerp(q,.5*k)
				_rod(u,u-Y*.938,.042,STEEL)
			_rod(p,q,.055,STEEL)
			_rod(q,Vector3(rail,q.y,-24.39),.057,STEEL)
			_rod(p+Y*.014,q+Y*.019,.017,IVORY)
			_rod(p-Y*.442,q-Y*.442,.035,STEEL)
		# Framed notice board, metal hood, intercom and lower coded mail slot.
		_hull(x-1.11,-4.14,-24.008,.438,.625,.098,STEEL)
		for j in 4:
			var pos := Vector3(x-1.22+.169*(j%2),-4.242+.215*(j/2),-24.+j*.001)
			_face(pos.x,pos.y,pos.z,.131+.023*(j%2),.167,IVORY if j%3 else LAMP)
			for k in 3:
				_face(pos.x,pos.y-.031+.035*k,pos.z+.005,.08,.008,STEEL)
		_hull(x,-2.879,-23.116,2.612,.098,1.328,STONE,NEW_SNOW)
		_hull(x,-2.991,-23.106,2.504,.138,.101,STEEL)
		for j in 6:
			var tip := Vector3(x-1.13+.443*j,-2.939,-23.079)
			_rod(tip,tip-Y*(.073+.124*maxf(0.,sin(j*3.67))),.023,IVORY)
		_hull(x+.778,-5.796,-21.546,.095,.46,.13,STONE,BLUE)
		_hull(x-.778,-5.796,-21.546,.095,.46,.13,STONE,BLUE)

func _lamps() -> void:
	for x:float in [-8.6,2.81,14.4]:
		var root := Vector3(x,GROUND,-8.477)
		_hull(x,GROUND+.536,-8.434,.139,1.079,.163,STEEL,BLUE)
		_hull(x,GROUND+.535,-8.43,.144,.082,.173,RUST)
		for i in 3:
			_hull(x,GROUND+.222+.132*i,-8.427,.148,.055,.177,IVORY)
		_hull(x,-2.926,-8.451,.094,5.646,.091,STEEL,BLUE)
		_hull(x-.032,-2.926,-8.449,.022,5.644,.087,STONE)
		var bar := root+Y*5.57
		var knee := bar+Vector3(.456,.46,-.156)
		var lamp := knee+Vector3(.33,.041,-.145)
		_rod(bar,knee,.062,STEEL)
		_rod(knee,lamp,.054,STEEL)
		_rod(bar-Y*.096,knee-X*.18-Y*.035,.024,STEEL)
		_hull(lamp.x,lamp.y,lamp.z+.186,.55,.137,.338,STEEL,SNOW)
		_hull(lamp.x,lamp.y-.070,lamp.z+.178,.468,.092,.295,Color("ddae6f"),LAMP)
		_face(lamp.x,lamp.y-.087,lamp.z+.185,.408,.051,Color("ffe8a6"))
		for j in 3:
			_rod(lamp+Vector3(.114*j-.114,-.115,.183),lamp+Vector3(.114*j-.114,-.058,.185),.009,STONE)
		# Tiny portraits of the warm glow in the nearest ridges.
		_hull(x,GROUND+.426,-8.382,.098,.218,.048,STONE)
		_patch(x+.34,-8.228,.995,.555,.008,Color("decb9f"),Color("b1bdc8"),.039,.51,16)

func _bench(x:float,z:float,wood:Color,old:=false) -> void:
	_patch(x,z,1.31,.48,.008,STEEL,BLUE,.015,.25,12)
	var o := Vector3(x,GROUND+.503,z)
	for side:float in [-1.,1.]:
		var axle := o+X*.814*side
		_rod(axle-Z*.193-Y*.54,axle-Z*.207+Y*.45,.072,STEEL)
		_rod(axle+Z*.177-Y*.52,axle+Z*.158,.074,STEEL)
		_rod(axle-Z*.203-Y*.19,axle+Z*.227-Y*.35,.044,TAR)
		_rod(axle-Z*.208-Y*.042,axle+Z*.225-Y*.042,.055,TAR)
		_rod(axle-Z*.255+Y*.252,axle+Z*.235+Y*.195,.051,STONE)
		_rod(axle+Z*.238+Y*.193,axle+Z*.197-Y*.035,.051,STEEL)
	for j in 3:
		if not old or j!=1:
			_hull(x,o.y+.152+j*.118,z-.193,2.056,.095,.044,_cast(wood,.91+.041*j),SNOW)
		_hull(x,o.y,z+.197-j*.141,2.061,.042,.131,wood,SNOW if j>0 else BLUE)
	# A swept-off seat, white on one end and darker towards its middle.
	_patch(x-.637,z-.026,.376,.159,.058,SNOW,BLUE,.531,.43,11)
	_hull(x+1.31,GROUND+.317,z+.271,.366,.552,.368,STEEL)
	_hull(x+1.31,GROUND+.60,z+.278,.384,.054,.395,STONE,BLUE)
	_hull(x+1.31,GROUND+.62,z+.211,.301,.032,.271,TAR,TAR)

func _low_fence(x0:float,x1:float,z:float) -> void:
	var steps := ceili((x1-x0)/1.71)
	var width := (x1-x0)/steps
	for i in steps+1:
		var x := x0+i*width
		var y := GROUND+.311
		var col := Color("587969") if i%4 else Color("96804e")
		_hull(x,y,z,.068,.669,.069,col,IVORY)
		if i<steps:
			var base := Vector3(x,GROUND+.281,z)
			for h:float in [.0,.241]:
				var w := .032 if h>0 else .024
				_rod(base+Y*h,base+Y*h+X*width,w,Color("77834e") if i%2 else Color("537367"))
			for j in 4:
				var pt := base+X*(.254+j*.333)
				_rod(pt,pt+Y*.232,.018,STEEL)
			if not i%2:
				_rod(base+Y*.267,base+Y*.265+X*width*.857,.025,IVORY)

func _thicket(x:float,z:float,r:float) -> void:
	var crown := Vector3(x,GROUND+.03,z)
	_patch(x,z,r*.84,r*.42,.084,BLUE,SNOW,.018,.93,10)
	for i in 9:
		var angle := rng.randf()*TAU
		var hand := Vector3(cos(angle),0,sin(angle))
		var height := rng.randf_range(.27,.83)*r
		var a := crown+hand*rng.randf()*r*.33
		var b := a+height*(Y*.65+hand*.44)
		var c := b+height*(Y*.45+hand*.71)
		_rod(a,b,.024,STEEL)
		_rod(b,c,.016,TAR)
		_rod(b,b+height*(Y*.50-X*.39),.012,STEEL)
		if i%2:
			_rod(c,c+height*(Y*.28+X*.17),.009,STEEL)
			_rod(b+Y*.024,c+Y*.024,.022,IVORY)

func _garden() -> void:
	_bench(-4.42,-20.77,Color("a25f4d"))
	_bench(4.44,-20.99,Color("6d9079"))
	_bench(11.45,-20.94,Color("928363"),true)
	_bench(-1.32,-5.21,Color("84574c"))
	_bench(8.13,-5.36,Color("74917d"))
	for pair:Vector2 in [Vector2(-15.8,-8.18),Vector2(-5.84,6.45),Vector2(8.59,21.08)]:
		_low_fence(pair.x,pair.y,-18.54)
	_low_fence(-7.3,1.12,-6.79)
	_low_fence(3.12,12.37,-6.88)
	for i in 18:
		var x := -12.02+1.72*i
		if absf(x+7.07)<.94 or absf(x-7.53)<.94: continue
		_thicket(x,-17.69+rng.randf_range(-.20,.20),rng.randf_range(.62,1.21))
	for i in 9:
		var x := -5.8+1.68*i
		if x>1.3 and x<3.12: continue
		_thicket(x,-6.26+rng.randf_range(-.376,.098),rng.randf_range(.81,1.46))
	_swing(-1.016,-21.462)
	_slide(4.879,-4.37)

func _swing(x:float,z:float) -> void:
	var bar := Vector3(x,GROUND+2.037,z)
	for side:float in [-1.,1.]:
		var p := bar+X*side*1.274
		for s: float in [-1.,1.]:
			_rod(p,p-Y*2.087+Z*.782*s,.065,Color("467475"))
		_rod(p-Y*1.203-Z*.442,p-Y*1.204+Z*.447,.051,Color("b78d42"))
		var hinge := bar+X*.571*side
		for s:float in [-1.,1.]:
			var a := hinge+X*.278*s
			_rod(a,a-Y*1.626+Z*.051*side,.019,STEEL)
			_rod(a,a-Y*.168,.047,RUST)
		_hull(hinge.x,GROUND+.409,z+.151+side*.051,.638,.082,.332,RUST,SNOW)
		_patch(hinge.x,z,.545,.854,.015,STONE,Color("d6e0e9"),.012,.76,18)
		_patch(hinge.x+.021,z+.027,.341,.58,.008,Color("6b7b89"),BLUE,.026,1.23,16)
		for j in 6:
			var cx:=hinge.x+.17*sin(1.14*j+side)
			var cz:=z+.492*cos(j*2.52)
			var scratch:=Vector3(cx,GROUND+.041,cz)
			_fade(scratch-X*.022,scratch+X*.021,scratch+Z*.094+X*.025,scratch+Z*.134,
				Color("7d8998"),Color("b8c2c8"))
	_rod(bar-X*1.378,bar+X*1.378,.076,RUST)
	_rod(bar-X*1.354+Y*.038,bar+X*1.361+Y*.035,.044,IVORY)

func _slide(x:float,z:float) -> void:
	var top := Vector3(x,GROUND+1.413,z)
	var red := Color("b45c46")
	var blue := Color("437191")
	var yellow := Color("d2a554")
	for s:float in [-1.,1.]:
		var p := top+Z*s*.326
		for dx:float in [-.29,.21]:
			var a := p+X*dx
			_rod(a-Y*1.455,a+Y*.507,.06,blue)
		_rod(p-X*.32+Y*.507,p+X*.26+Y*.507,.056,yellow)
		_rod(p-X*.316,p-X*.96-Y*1.444,.081,red)
		_rod(p+X*.218+Y*.087,p+X*2.49-Y*1.193,.116,red)
		for j in 5:
			var a := p-X*(.361+j*.131)-Y*(.11+.264*j)
			_rod(a,a-Z*.647*s,.076,blue)
	_hull(x,top.y,z+.353,.659,.084,.701,red,SNOW)
	var hi := top+X*.253
	var low := top+X*2.473-Y*1.277
	_fade(hi-Z*.309,hi+Z*.309,low+Z*.309,low-Z*.309,BLUE,IVORY)
	_patch(low.x+.241,z,.793,.591,.128,BLUE,SNOW,.011,.412,13)






# The walk repeats behind two solid groups of metal garages at the ends of the
# footpath. Their closed backs cover *both* windows at the extreme parallax, too.
func _garages() -> void:
	var tones:=[Color("526e67"),Color("825340"),Color("495c67"),Color("827b62")]
	for i in 4:
		var x:float=[-26.17,-22.69,27.01,30.49][i]
		var y:=GROUND+.026
		var z:float=[-14.41,-14.56,-14.59,-14.48][i]
		var length:=18.24+z
		var colour:Color=tones[i]
		var shadow:=_cast(colour,.65)
		_hull(x,y+1.251,z,3.476,2.50,length,shadow,STEEL)
		_face(x,y+1.252,-18.244,3.477,2.503,shadow)
		for s:float in [-1.,1.]:
			var lo:=Vector3(x+1.753*s,y+2.422,z+.046)
			var hi:=Vector3(x,y+2.777,z+.046)
			var back:=Z*(length+.114)
			var base:=Vector3(lo.x,y+2.39,z+.041)
			_q(base,base-X*1.74*s,hi,lo,shadow)
			_q(lo,hi,hi-back,lo-back,STEEL)
			_fade(lo+Y*.047,hi+Y*.054,hi-back+Y*.08,lo-back+Y*.061,SNOW,BLUE)
			_rod(lo+Y*.022,hi+Y*.022,.069,BLUE)
			_rod(lo-Y*.057,hi-Y*.057,.034,TAR)
			var cx:=x+.785*s
			_hull(cx,y+1.166,z+.038,1.56,2.291,.042,colour,STEEL)
			for k in 5:
				var p:=Vector3(x+s*(.155+.304*k),y+.092,z+.049)
				_rod(p,p+Y*2.166,.021,_cast(colour,.78))
				_rod(p+X*.025,p+X*.025+Y*2.166,.018,_cast(colour,1.11))
			for k in 2:
				var pos:=Vector3(cx+.685*s,y+.391+k*1.51,z+.052)
				_rod(pos-X*.135*s,pos+X*.163*s,.067,TAR)
				_rod(pos+X*.093*s-Y*.083,pos+X*.093*s+Y*.083,.051,STEEL)
			_rod(Vector3(cx+.67*s,y+.236,z+.057),Vector3(cx-.667*s,y+1.943,z+.057),
				.039,shadow)
		_hull(x-.114,y+1.016,z+.088,.389,.072,.191,TAR,STEEL)
		_hull(x-.038,y+.938,z+.092,.123,.123,.116,STEEL)
		for j in 4:
			_face(x+.938,y+2.088-j*.070,z+.056,.409,.028,TAR)
		_patch(x-.95,z+.228,1.21,.418,.15,SNOW,BLUE,.008,1.2,12)
		_patch(x+1.338,z+.081,.824,.537,.255,SNOW,BLUE,.023,.82,13)

# The old runners are hollow steel; only the outer edges, turn-up and dyed
# seat read at this scale. The tow rope falls in the snow, short of the path.
func _sled(x:float,z:float) -> void:
	var p:=Vector3(x,GROUND+.042,z)
	_patch(x,z,.76,.287,.009,STEEL,BLUE,.032,.64,13)
	for side:float in [-1.,1.]:
		var a:=p+Z*(.173*side)-X*.548
		var b:=a+X*.886
		_rod(a,b,.039,STEEL)
		_rod(a+Y*.018,b+Y*.018,.022,IVORY)
		for j in 8:
			var arc_a:=PI*.69*j/8.
			var arc_b:=PI*.69*(j+1)/8.
			var u:=b+X*.156*sin(arc_a)+Y*.125*(1.-cos(arc_a))
			var v:=b+X*.156*sin(arc_b)+Y*.125*(1.-cos(arc_b))
			_rod(u,v,.034,IVORY)
		for j in 3:
			var base:=a+X*(.096+.322*j)
			_rod(base,base+Y*.222+X*.065,.028,STEEL)
			_rod(base+Y*.216,base+Y*.226-Z*(.331*side),.030,STEEL)
		var upper:=a+X*.05+Y*.217
		_rod(upper,upper+X*.77,.036,STEEL)
		_rod(upper+X*.092,upper+Y*.257+X*.051,.036,IVORY)
		_rod(upper+Y*.257+X*.051,upper+Y*.207+X*.31,.029,STEEL)
		_rod(upper+X*.371,upper+Y*.207+X*.31,.029,STEEL)
	for j in 6:
		var col:Color=[RUST,Color("ddb259"),Color("467477")][j%3]
		_hull(x-.36+.124*j,p.y+.246,z+.194,.116,.039,.384,col,
			col.lerp(SNOW,.88 if j<2 else .37))
	var rail:=p-X*.472+Y*.406
	_fade(rail-Z*.174,rail+Z*.174,rail+Z*.181+Y*.093,rail-Z*.181+Y*.093,RUST,IVORY)
	var last:=p+X*.449+Y*.188
	for j in range(1,14):
		var t:=float(j)/13.
		var q:=p+X*(.458+.64*t)+Z*(.037+sin(7.21*t)*.088)+Y*maxf(.013,.19-t*.44)
		_rod(last,q,.02,Color("914332"))
		last=q

func _bootpath(cx:float,cz:float,count:int,advance:Vector3,wobble:=.0) -> void:
	var along:=advance.normalized()
	var across:=along.cross(Y)
	var local:=RandomNumberGenerator.new()
	local.seed=1299+absi(roundi(cx*1000.))
	for k in count:
		var u:=float(k)/float(count-1)
		var xz:=Vector3(cx,GROUND+.048,cz)+k*advance
		var s:=1. if k%2 else -1.
		xz+=across*(s*.081+wobble*sin(PI*u)+local.randf_range(-.038,.052))
		xz+=along*local.randf_range(-.051,.051)
		if k%11==8: continue
		var toe:=along.rotated(Y,s*.102+local.randf_range(-.14,.135))
		var width:=toe.cross(Y)*local.randf_range(.047,.06)
		var hue:=Color("81919c").lerp(Color("acb8c5"),local.randf()*.591)
		# Separate toe and square heel, with loose snow kicked forward.
		var dirt:=hue.lerp(STEEL,.32)
		var ball:=xz+toe*.063
		var heel:=xz-toe*.079
		_fade(ball-width-toe*.075,ball+width-toe*.075,ball+width*.73+toe*.068,
			ball-width*.73+toe*.073,dirt,hue)
		_fade(heel-width*.78-toe*.039,heel+width*.78-toe*.041,heel+width*.83+toe*.039,
			heel-width*.84+toe*.043,hue,dirt)
		for j in 2:
			var p:=ball+width*(.72-1.42*j)+toe*local.randf_range(.065,.139)
			var q:=width*.45
			_fade(p-q,p+q,p+q*.5+toe*.027,p-q*.42+toe*.039,SNOW,BLUE)

func _weather() -> void:
	# Several routes cross the yard; loose snow stays mounded at the edges.
	_bootpath(-7.413,-22.067,15,Vector3(.026,0.,.528),.253)
	_bootpath(7.518,-22.033,16,Vector3(-.011,0.,.49),-.245)
	_bootpath(7.067,-18.954,8,Vector3(-.524,0.,.078),.112)
	_bootpath(11.326,-19.332,7,Vector3(.566,0.,-.042),-.08)
	_bootpath(-.261,-19.431,9,Vector3(-.557,0.,.006),.205)
	var chips:=RandomNumberGenerator.new()
	chips.seed=409177
	for i in 12:
		var x:=chips.randf_range(-16.,20.)
		if absf(x+7.07)<.91 or absf(x-7.53)<.91: continue
		var z:=chips.randf_range(-18.41,-18.04)
		var size:=chips.randf_range(.41,1.26)
		_patch(x,z,.61*size,.315*size,.082*size,NEW_SNOW,BLUE,.008,1.72,10)
	for i in 155:
		var x:=chips.randf_range(-13.,17.66)
		if absf(x+7.07)<.71 or absf(x-7.53)<.71: continue
		var z:=chips.randf_range(-18.812,-18.453)
		var p:=Vector3(x,GROUND+.043,z)
		var u:=X*chips.randf_range(.021,.102)
		var v:=Z*chips.randf_range(.015,.07)
		_fade(p-u,p-v,p+u,p+v,SNOW,BLUE)
	_sled(-3.947,-20.264)
