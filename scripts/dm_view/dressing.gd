extends "res://scripts/dm_view/arcade.gd"
## Permanent scenery for Dust II. Everything is built into vertex-
## painted batches once. No process callback, collision, imported art, RNG,
## dynamic lights or camera changes. +Z in the workshop below faces the viewer.
const Finishes = preload("res://scripts/dm_view/maps/finishes.gd")
const MADDER := Color("#a33628")
const PETROL := Color("#136d73")
const INDIGO := Color("#223e5e")
const OCHRE := Color("#cd8537")
const BONE := Color("#ecd6ac")
const REED := Color("#b37944")
const EARTH := Color("#82432d")
const EBONY := Color("#372626")
# Alpha is a local finish tag, never opacity. The masonry shader leaves
# ALPHA untouched, so the fittings and lit glass share one opaque batch.
const BRASS := Color("#b6804480")
const GLASS_EDGE := Color("#eaa2505c")
const GLASS_CORE := Color("#ffdf9a28")
const WASH := Color("#4f978e")
const PIGMENT := [OCHRE, PETROL, INDIGO, MADDER, WASH, OCHRE, OLIVE, OXIDE, INDIGO]
var _batch: Geo
var _axes := Transform3D.IDENTITY

static func tone(env: Environment, sun: DirectionalLight3D) -> void:
	# Cool skylight in the alleys, chalkier sun in the open squares. Keep the
	# original directions, reach, shadow map, visibility and light count.
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var air := env.sky.sky_material as ProceduralSkyMaterial
		air.sky_horizon_color = Color("#d4d7cc")
		air.sky_top_color = Color("#2c6991")
		air.sky_curve = 0.206
		air.ground_horizon_color = Color("#e2c491")
	env.fog_light_color = Color("#bbd0dc")
	env.fog_density = 0.0027
	env.ambient_light_color = Color("#c6def9")
	env.ambient_light_energy = 0.535
	sun.light_energy = 0.742
	sun.light_color = Color("#ffdfb4")

func decorate(plan: Layout) -> void:
	var material := Finishes.surface(4)
	for room in plan.zones.size():
		_batch = Geo.new()
		for section in plan.walls:
			if section.room != room: continue
			var a: Vector2 = section.a
			var b: Vector2 = section.b
			var inward: Vector2 = section.inward
			_axes = Transform3D(Basis(Vector3.UP,atan2(inward.x,inward.y)),Layout.lift((a+b)*0.5))
			_frontage(room, a.distance_to(b), inward)
		_paving(room,plan)
		_hang("Souk_%02d" % room, material, false)
	_batch = Geo.new()
	_axes = Transform3D.IDENTITY
	_roofs()
	_hang("Windcatchers",material,true)
	_batch = Geo.new()
	_returns(plan)
	_hang("Tiled returns",material,false)
	_batch = null

func _hang(label: String, mat: Material, skyline: bool) -> void:
	if _batch._vertices.is_empty(): return
	var piece := _batch.attach(self,"flat")
	piece.name = label
	piece.material_override = mat
	if skyline:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		piece.visibility_range_end = 42.0

func _panel_at(x: float, y: float, z: float, w: float, h: float, tint: Color) -> void:
	_batch._panel(_axes * Vector3(x,y,z),_axes.basis.x*(0.5*w),_axes.basis.y*(0.5*h),tint)

func _trim(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color) -> void:
	_batch.box(_axes * Vector3(x,y,z),Vector3(w,h,d),tint,_axes.basis)

func _rhombus(x: float, y: float, z: float, w: float, h: float, tint: Color) -> void:
	var p := _axes * Vector3(x,y,z)
	var u := _axes.basis.x*(0.5*w)
	var v := _axes.basis.y*(0.5*h)
	_batch.face(p-u,p-v,p+u,p+v,tint)

func _frontage(room: int, span: float, n: Vector2) -> void:
	# End margins account for the drainpipe and the existing stone returns.
	# Long walls already carry roll-up doors, signs or striped shop awnings.
	var dye: Color = PIGMENT[room]
	if room in [0,4]:
		if span<14.5:
			if span>=5.1 and span<6.9: _grille(-span*0.5+2.555)
			elif span>11.3: _grille(-span*0.5+7.686)
			return
		# The beam grid in the workshops leaves a clear 2.4 m display bay.
		var bay := -span*0.5+2.555
		_loom(bay,dye)
		return
	if span > 10.8:
		var side := span*0.071
		if span >= 17.0:
			# Window-high displays, clear of the street lettering to the right.
			_cabinet(side+0.47,dye,room)
			_sconce(side+2.04,2.30)
			if room in [1,3,8]:
				_loom(-span*0.5+2.08,dye)
		elif span >= 14.5 and room in [3,6,8]:
			if room==6: _trailing_vine(side+0.625)
			else: _loom(side+0.714,dye)
			_sconce(side+1.97,2.31)
		elif room in [1,3,8]:
			_sconce(side+0.63,2.15)
		else:
			_sconce(side+0.87,2.33)
		return
	if span > 6.9: return
	if span >= 6.1:
		if room in [3,8,2]:
			_cabinet(-0.72,dye,room)
			_sconce(1.45,2.36)
		else:
			_shutters(0.0,dye)
			if room==6: _trailing_vine(1.7)
		return
	if span >= 4.35:
		if room==3 or room==1 or room==8: _loom(-0.18,dye)
		else: _shutters(-0.18,dye)
		if room==6: _trailing_vine(-0.15)
		elif span>4.5: _sconce(1.04,2.39)
	elif span>=3.0 and n.y!=0.0:
		_sconce(0.10,2.20)

# The dyed warp, brass hanging rod, hooked diamonds and individual tassels are
# low relief. The deepest hanging fixture is 17.6 cm from the original wall.
func _loom(x: float, dye: Color) -> void:
	_trim(x,2.814,0.091,1.958,0.057,0.067,EBONY)
	for side in [-1,1]:
		_trim(x+side*0.947,2.814,0.105,0.085,0.106,0.082,BRASS)
		_panel_at(x+side*0.621,2.742,0.139,0.126,0.177,dye)
	var y := 1.647
	var border := Color(PETROL if dye == INDIGO else INDIGO, 0.75)
	var textile := Color(dye, 0.75)
	_trim(x,y,0.112,1.527,2.122,0.024,border.darkened(0.32))
	_panel_at(x,y,0.127,1.49,2.086,textile)
	for s in [-1,1]:
		_panel_at(x+s*0.689,y,0.129,0.029,2.084,BONE)
		_panel_at(x+s*0.614,y,0.129,0.081,2.084,border)
		_panel_at(x,y+s*0.949,0.131,1.334,0.104,border)
		_panel_at(x,y+s*0.866,0.131,1.154,0.031,OCHRE)
		for j in 7:
			_rhombus(x+(j-3)*0.173,y+s*0.949,0.133,0.107,0.076,BONE)
		for j in 9:
			_rhombus(x+s*0.614,y+(j-4)*0.193,0.133,0.066,0.101,BONE)
		for k in [-1,1]:
			_rhombus(x+s*0.376,y+k*0.613,0.131,0.218,0.27,BONE)
			_rhombus(x+s*0.376,y+k*0.613,0.135,0.142,0.192,border)
	_rhombus(x,y,0.133,1.065,1.553,OCHRE)
	_rhombus(x,y,0.136,0.942,1.38,BONE)
	_rhombus(x,y,0.139,0.83,1.215,border)
	_rhombus(x,y,0.142,0.632,0.902,textile)
	_rhombus(x,y,0.145,0.441,0.417,BONE)
	_rhombus(x,y,0.148,0.233,0.656,BONE)
	_rhombus(x,y,0.151,0.231,0.283,OCHRE)
	for k in 19:
		var len_f := 0.095+0.031*sin(k*7.82)
		_panel_at(x+(k-9)*0.079,0.59-len_f*0.5,0.127,0.038,len_f,BONE if k%3 else REED)

func _sconce(x: float, y: float) -> void:
	_trim(x,y+0.039,0.056,0.095,0.682,0.087,EBONY)
	_trim(x,y+0.341,0.085,0.069,0.05,0.169,BRASS)
	_trim(x,y,0.11,0.201,0.314,0.102,BRASS.darkened(0.45))
	_panel_at(x,y,0.165,0.164,0.279,GLASS_EDGE)
	_panel_at(x,y,0.167,0.074,0.265,GLASS_CORE)
	_panel_at(x,y,0.17,0.016,0.281,EARTH)
	for s in [-1,1]:
		_trim(x,y+s*0.163,0.108,0.265,0.039,0.136,BRASS)
		_rhombus(x,y+s*0.19,0.154,0.209,0.182,EARTH)

func _shutters(x: float, dye: Color) -> void:
	var y := 1.694
	_panel_at(x,y-0.058,0.013,1.829,1.62,EARTH.darkened(0.295))
	_trim(x,y,0.049,1.792,1.596,0.071,BONE)
	_panel_at(x,y,0.087,1.608,1.47,EBONY)
	for s in [-1,1]:
		var leaf: float = x+s*0.394
		for k in 5:
			_panel_at(leaf+(k-2)*0.148,y,0.099,0.14,1.385,dye.darkened(k*0.029))
		for k in [-1,1]:
			_trim(leaf,y+k*0.497,0.116,0.758,0.096,0.052,dye.lightened(0.069))
			_panel_at(leaf+s*0.265,y+k*0.497,0.148,0.224,0.047,EBONY)
	_trim(x,y-0.794,0.082,1.929,0.084,0.163,EARTH)
	_trim(x,y+0.852,0.083,1.932,0.122,0.161,UMBER)

# Painted terracotta and willow weave are bas-reliefs inside the cabinet.
# At most 0.172 m deep, rather than gameplay-sized freestanding urns.
func _cabinet(x: float, dye: Color, shop: int) -> void:
	_panel_at(x,1.574,0.015,2.52,1.858,EARTH)
	_panel_at(x,1.624,0.041,2.374,1.633,EBONY)
	for side in [-1,1]:
		_trim(x+side*1.181,1.60,0.093,0.105,1.77,0.161,UMBER)
	_trim(x,2.496,0.081,2.712,0.099,0.161,EARTH)
	_trim(x,2.35,0.077,2.597,0.195,0.111,dye)
	for j in 15:
		_rhombus(x+(j-7)*0.154,2.351,0.136,0.105,0.094,BONE if j%2==0 else OCHRE)
	for k in 2:
		var y := 0.782+0.725*k
		_panel_at(x,y+0.251,0.057,2.237,0.543,Color("#4b3427"))
		_trim(x,y,0.092,2.544,0.094,0.168,REED)
		_trim(x,y-0.053,0.111,2.43,0.059,0.093,EARTH)
		if shop in [7,8] or (shop==1 and k==0):
			_bolts(x,y+0.055,shop,k)
		elif k==1:
			_urn(x-0.844,y+0.054,0.417,0.51,Color("#b6653e"))
			_urn(x-0.448,y+0.054,0.311,0.409,WASH)
			_basket(x+0.178,y+0.042,0.72)
			_urn(x+0.817,y+0.041,0.482,0.562,OCHRE if shop==2 else PETROL)
		else:
			_basket(x-0.566,y+0.042,0.913)
			_urn(x+0.321,y+0.047,0.454,0.621,Color("#c57848"))
			_urn(x+0.811,y+0.047,0.383,0.513,Color("#b35c34"))
	_panel_at(x,0.415,0.101,2.388,0.595,dye.darkened(0.134))
	_trim(x,0.122,0.114,2.431,0.154,0.11,EARTH)
	for j in 3:
		_panel_at(x+(j-1)*0.747,0.46,0.105,0.707,0.407,dye)
		_rhombus(x+(j-1)*0.747,0.46,0.11,0.372,0.23,dye.lightened(0.172))

func _urn(x: float, y: float, w: float, h: float, tint: Color) -> void:
	const PROFILE := [
		Vector2(0.26,0),Vector2(0.45,0.259),Vector2(0.49,0.586),
		Vector2(0.465,0.706),Vector2(0.226,0.867),Vector2(0.227,0.941),Vector2(0.297,1)
	]
	for j in range(1,PROFILE.size()):
		var low: Vector2 = PROFILE[j-1]
		var high: Vector2 = PROFILE[j]
		var col := BONE.darkened(0.12) if j==3 else tint.darkened(0.16 if j==1 else 0.0)
		for k in 5:
			var a := PI*(k/5.0)
			var b := PI*((k+1)/5.0)
			var dz1 := 0.093+sin(a)*0.078
			var dz2 := 0.093+sin(b)*0.078
			_batch.face(
				_axes*Vector3(x+w*low.x*cos(b),y+h*low.y,dz2),
				_axes*Vector3(x+w*low.x*cos(a),y+h*low.y,dz1),
				_axes*Vector3(x+w*high.x*cos(a),y+h*high.y,dz1),
				_axes*Vector3(x+w*high.x*cos(b),y+h*high.y,dz2),
				col.darkened(0.19*absf(k-2)/2.0)
			)
	_panel_at(x,y+h,0.173,0.66*w,0.039,tint.lightened(0.12))

func _basket(x: float, y: float, w: float) -> void:
	var h := 0.333
	for i in 9:
		var fruit: Color = [OCHRE,Color("#e57633"),Color("#c94a26"),OCHRE][i%4]
		var center := x+(i%5-2+0.5*floorf(i/5.0))*w*0.184
		_rhombus(center,y+h+floorf(i/5.0)*0.09,0.116,0.189*w,0.175,fruit)
	for j in 7:
		var width := w*(0.634+j*0.062)
		_panel_at(x,y+(j+0.5)*h/7,0.128,width,0.051,REED if j%2==0 else UMBER)
	for j in 9:
		_panel_at(x+(j-4)*0.076*w,y+0.167,0.132,0.016,h,WOOD.lightened(0.16))
	_trim(x,y+h,0.135,w*1.055,0.061,0.063,WOOD)

func _paving(room: int,plan: Layout) -> void:
	# Hand-laid running borders, not markers in the playable lane. Mounted
	# 9–16 mm above paving to clear the original 6 mm joints and gravel.
	if room not in [1,3,5,7]: return
	var hub := Layout.lift(plan.hubs[room])
	var accent: Color = [OXIDE,PETROL,OLIVE,EARTH][floori(room/2.0)]
	var bone_tile := Color("#d0b38b")
	var pigment := accent.lerp(bone_tile,0.33)
	for side in [-1,1]:
		_axes = Transform3D(Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP),hub+Vector3.BACK*(side*2.568))
		_panel_at(0,0,0.009,6.607,0.367,Color("#755c47"))
		for j in 19:
			var x := (j-9)*0.347
			_panel_at(x,0,0.011,0.334,0.336,bone_tile.darkened(0.041*(j%3)))
			_rhombus(x,0,0.013,0.325,0.327,pigment if j%4 else accent.lerp(bone_tile,0.338))
			_rhombus(x,0,0.015,0.136,0.134,bone_tile)

# Carved capstones and glazed running bands on the top of solid lintels.
# All of these pieces are ABOVE the existing arch opening, not inside it.
func _cornice(point: Vector2, axis: Vector2, half_width: float, tint: Color) -> void:
	_axes = Transform3D(Basis(Vector3.UP,atan2(axis.x,axis.y)),Layout.lift(point))
	_trim(0,4.804,0,half_width*2.70,0.099,0.874,tint.darkened(0.205))
	_trim(0,4.871,0,half_width*2.77,0.059,0.921,BONE)
	for side in [-1,1]:
		_trim(side*half_width*1.122,5.002,0,0.448,0.236,0.443,REED)
		_trim(side*half_width*1.122,5.151,0,0.526,0.081,0.515,BONE)
		var base := _axes*Vector3(side*half_width*1.122,5.19,0)
		_batch.loft([[base.y,0.165,0.165,base.x,base.z],[base.y+0.159,0.149,0.149,base.x,base.z],[base.y+0.322,0.044,0.044,base.x,base.z]],tint,8)
	# Eight-point glazed inset on the existing lintel, above the aperture.
	_panel_at(0,4.59,0.425,0.34,0.308,tint)
	_rhombus(0,4.59,0.431,0.477,0.339,BRASS)
	_panel_at(0,4.59,0.435,0.202,0.203,BONE)
	_rhombus(0,4.59,0.44,0.174,0.177,tint)
	for side in [-1,1]:
		var midpoint: float = side*half_width*0.983
		_panel_at(midpoint,4.593,0.422,half_width*0.591,0.241,tint)
		for j in 5:
			_rhombus(midpoint+(j-2)*half_width*0.115,4.593,0.426,0.205,0.154,BONE)

func _roofs() -> void:
	_cornice(Vector2(-21,1),Vector2.LEFT,2.4,PETROL)
	_cornice(Vector2(-27,-6),Vector2.DOWN,2.7,MADDER)
	_cornice(Vector2(-31,10),Vector2.UP,2.5,PETROL)
	_cornice(Vector2(20,-15),Vector2.RIGHT,2.5,INDIGO)
	_cornice(Vector2(12,26),Vector2.LEFT,2.3,OXIDE)
	_axes = Transform3D.IDENTITY
	# Rear towers occupy voids beyond the stone scenery. Narrow wind scoops
	# and short timber screens interrupt the roof line without enclosing it.
	_palm_crown(Vector3(-20.675,5.644,-2.208),0.367)
	_palm_crown(Vector3(26.483,6.097,-7.495),0.656)
	_palm_crown(Vector3(-21.991,5.823,37.322),2.264)
	_tower(Vector3(-18.19,4.06,5.37),3.12,PETROL)
	_tower(Vector3(-19.04,4.07,-8.17),3.61,MADDER)
	_tower(Vector3(-15.128,4.1,-17.35),5.45,INDIGO)
	_tower(Vector3(20.86,4.11,17.375),4.638,MADDER)
	_tower(Vector3(-11.418,4.16,31.94),4.517,OLIVE)
	_tower(Vector3(16.553,4.09,-26.609),5.238,INDIGO)

func _tower(p: Vector3, height: float, dye: Color) -> void:
	var tip := p+Vector3.UP*height
	var plaster_tone := Color("#c69e6c")
	_batch.box(p+Vector3.UP*(height*0.5),Vector3(2.768,height,2.768),plaster_tone)
	_batch.box(tip-Vector3.UP*1.681,Vector3(2.93,0.108,2.93),BONE)
	_batch.box(tip,Vector3(3.17,0.17,3.17),BONE)
	_batch.box(tip+Vector3.UP*0.162,Vector3(2.874,0.131,2.874),dye)
	# The existing market and dye-house roofs now have different
	# silhouettes. Every new piece starts above the old capstone.
	if dye == INDIGO:
		_batch.loft([[tip.y+0.23,1.128,1.128,tip.x,tip.z],
			[tip.y+0.46,1.174,1.174,tip.x,tip.z],
			[tip.y+1.02,0.757,0.757,tip.x,tip.z],
			[tip.y+1.35,0.11,0.11,tip.x,tip.z]],PETROL,16)
		_batch.box(tip+Vector3.UP*1.52,Vector3(0.093,0.529,0.093),BRASS)
	elif dye == MADDER:
		var pole := tip+Vector3(-0.615,0,0.665)
		_batch.box(pole+Vector3.UP*1.245,Vector3(0.068,2.049,0.068),UMBER)
		for j in 5:
			var start := pole+Vector3(j*0.294,2.137-j*0.052,sin(j*1.224)*0.111)
			var end := pole+Vector3((j+1)*0.294,2.137-(j+1)*0.052,sin((j+1)*1.224)*0.111)
			var down := Vector3.DOWN*0.704
			var fabric := Color(BONE if j == 1 else MADDER,0.75)
			_batch.face(start,end,end+down,start+down,fabric)
			_batch.face(end,start,start+down,end+down,fabric)
	else:
		for a in 4:
			var frame := Basis(Vector3.UP,a*PI*0.5)
			for j in 3:
				var pos := tip+frame*Vector3((j-1)*0.896,0.484,1.248)
				_batch.box(pos,Vector3(0.462,0.531,0.35),plaster_tone,frame)
				_batch.box(pos+Vector3.UP*0.262,Vector3(0.518,0.097,0.405),BONE,frame)
	for k in 4:
		var basis := Basis(Vector3.UP,k*PI*0.5)
		for i in 3:
			var at := tip+basis*Vector3((i-1)*0.71,-0.835,1.389)
			_batch._panel(at,basis.x*0.248,Vector3.UP*0.626,dye.darkened(0.456))
			_batch.box(at+Vector3.UP*0.649,Vector3(0.623,0.139,0.284),BONE,basis)
			_batch.box(at,Vector3(0.049,1.246,0.102),REED,basis)

# Closed wooden screens at the short blind ends. No opening painted onto a
# walkable wall. Larger returns keep the walkway clear below the existing ledges.
func _returns(plan: Layout) -> void:
	for wall in plan.walls:
		if wall.room != -1: continue
		var a: Vector2 = wall.a
		var b: Vector2 = wall.b
		var len_m := a.distance_to(b)
		var n: Vector2 = wall.inward
		var middle := (a+b)*0.5
		_axes = Transform3D(Basis(Vector3.UP,atan2(n.x,n.y)),Layout.lift(middle))
		if len_m>=3.94 and len_m<4.2:
			_shutters(0.127,PETROL if n.x!=0 else INDIGO)
			_sconce(1.35,2.426)
		elif len_m>5.46 and len_m<9.0:
			# Hand-pressed turquoise tiles set in the raised plinth.
			var count := floori((len_m-1.42)/0.38)
			var dye := PETROL if middle.y<4.0 else MADDER
			for i in count:
				var x := 0.18+(i-0.5*(count-1))*0.38
				_panel_at(x,0.458,0.061,0.367,0.311,dye.lerp(BONE,0.524+0.067*sin(i)))
				_panel_at(x,0.512,0.066,0.367,0.052,dye.lerp(BONE,0.37))
			if n.x>0 or n.y>0: _sconce(len_m*0.328,2.47)

# A folded crown, deliberately irregular and cropped high, rising behind
# the skyline. Even the longest fronds stay more than 3.65 m above paving.
func _palm_crown(p: Vector3, phase: float) -> void:
	_batch.bar(Vector3(p.x-0.375,4.112,p.z),p,0.227,0.237,UMBER)
	for branch in 10:
		var az := branch*2.39996+phase
		var along := Vector3(cos(az),0,sin(az))
		var across := along.cross(Vector3.UP)
		var reach := 2.189+0.5*sin(az*2.3)
		var drop := 0.717+0.379*cos(az*1.52)
		var hue := Color("#5d793c").darkened((branch%3)*0.105)
		var previous := p
		for i in range(1,8):
			var t := i/7.0
			var arch := 3.321*t*(1.0-t)-drop*t*t
			var knot := p+along*(t*reach)+Vector3.UP*arch
			var rib := 0.055*(1.0-0.821*t)*across
			_batch.face(previous-rib,knot-rib,knot+rib,previous+rib,hue)
			for side in [-1,1]:
				var w := 0.146+sin(t*PI)*0.296
				var blade: Vector3 = across*(w*side)+along*(0.262+0.057*sin(i*1.7))-Vector3.UP*0.264
				var point: Vector3 = previous.lerp(knot,0.04)+blade
				var tip: Vector3 = knot+blade*(0.77 if i!=7 else 0.36)
				var tint := hue.lightened(0.07 if side<0 else 0.015)
				_batch.face(previous,knot,tip,point,tint)
				_batch.face(previous,point,tip,knot,tint.darkened(0.084))
			previous=knot

# Recessed gallery screens. The ochre light is just painted glass over a
# dark reveal (not a new light source). The upper course repeats the loom.
func _grille(x: float) -> void:
	_trim(x,1.707,0.058,1.476,1.67,0.087,UMBER)
	_panel_at(x,1.707,0.106,1.362,1.521,PETROL.darkened(0.415))
	for i in 4:
		for j in 3:
			var u := x+(i-1.5)*0.303
			var v := 1.295+j*0.432
			var honey := GLASS_EDGE.darkened(0.115+(3-i)*0.04+0.061*j)
			_rhombus(u,v,0.111,0.282,0.407,honey)
			_rhombus(u,v,0.115,0.209,0.313,GLASS_CORE.darkened(0.118+0.052*j))
	_trim(x,1.682,0.129,0.067,1.542,0.071,EARTH)
	for side in [-1,1]:
		_trim(x,1.707+side*0.864,0.091,1.664,0.107,0.167,UMBER)

func _trailing_vine(x: float) -> void:
	_trim(x,2.597,0.085,1.275,0.162,0.145,EARTH)
	_panel_at(x,2.61,0.164,1.292,0.054,REED)
	for k in 6:
		var col := Color("#637342").darkened(0.085*(k%3))
		for j in 4+(k*7)%5:
			var left_or_right := 1 if j%2==1 else -1
			var u := x+(k-2.5)*0.188+0.095*sin(k*2.294+j*0.746)
			var v := 2.818-0.123*j
			var z := 0.165+0.0015*k
			_rhombus(u,v,z,0.201,0.295,col.lightened(0.124*(j%2)))
			_rhombus(u+left_or_right*0.113,v-0.012,z+0.002,0.195,0.131,col)

# Cloth stacks and spools replace the market wares in the dye house.
func _bolts(x: float, y: float, shop: int, tier: int) -> void:
	const DYES := [PETROL, OCHRE, MADDER, WASH, INDIGO, BONE, EARTH]
	for k in 3:
		var tint: Color = DYES[(k+tier*2+shop)%DYES.size()]
		var height := y+0.089+0.157*k
		var left := x-0.674+(0.031*k if tier==1 else 0.0)
		_trim(left,height,0.102,0.799-k*0.032,0.143,0.109,tint)
		_panel_at(left,height+0.046,0.158,0.793-k*0.032,0.019,tint.lightened(0.319))
		_panel_at(left+0.229,height,0.161,0.071,0.139,BONE)
	for k in 6:
		var tint: Color = DYES[posmod(shop+2*k+tier,DYES.size())]
		var at := x-0.093+k*0.212
		var height := 0.442+0.071*posmod(k*7+tier,3)
		_trim(at,y+0.302,0.089,0.062,0.593,0.071,REED)
		_trim(at,y+height*0.5,0.111,0.204,height,0.102,tint)
		_panel_at(at-0.056,y+height*0.5,0.164,0.039,height,tint.lightened(0.177))
		_panel_at(at,y+0.173,0.166,0.19,0.054,BONE.darkened(k*0.049))
