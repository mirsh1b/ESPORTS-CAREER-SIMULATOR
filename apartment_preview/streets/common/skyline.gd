extends Node3D
## Static district in two meshes, plus a rotating wheel in Scandi. Window coordinates are in bays and
## storeys, independent of resolution. All elevations are local to Street.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const UP := Vector3.UP
const STOREY_RATIO := .88 # 2.58 m between slabs on the neighbouring blocks
var _facade := ShaderMaterial.new()
var _roofs := Craft.new()
var _walls := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _ground: float
var _steam := ShaderMaterial.new()
var _elapsed := 0.
var _wheel: Node3D
var _cabins: MultiMesh
var _axles := PackedVector3Array()
var _frontages: Array[ShaderMaterial] = []

func build(id: StringName, ground: float) -> void:
	_ground = ground
	_rng.seed = 218573
	_facade.shader = preload("res://apartment_preview/streets/common/residential.gdshader")
	_facade.set_shader_parameter("concrete",preload("res://apartment_preview/streets/textures/panel.png"))
	_facade.set_shader_parameter("brick",preload("res://apartment_preview/streets/textures/brick.png"))
	_roofs.swatch("concrete", "647182")
	_roofs.swatch("snow", "c4d2db")
	_roofs.swatch("metal", "374454", .47, .36)
	_roofs.swatch("signal", "ff3921", .4, .0, 4.)
	_roofs.swatch("fir","284d40",.89)
	_roofs.swatch("cedar","9c6347",.81)
	_roofs.swatch("frost","7da4be59",.22,.31,0.,true)
	_roofs.swatch("band", "ffbf72", .4, .0, 2.)
	_steam.shader = preload("res://apartment_preview/streets/common/steam.gdshader")
	_roofs.materials["steam"] = _steam
	_walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		&"starter":
			_front("panel",Vector3(-21.52,11.12,-28.15),41.55,13.78,15,5)
			for x: float in [-9.42,1.58]:
				_entry(Vector3(x,ground,-28.15),1.96)
			_rooftop(Vector3(-7.2,11.,-31.6),.84)
			_parapet(Vector3(0.,11.1,-29.12),31.6)
			_rooftop(Vector3(5.8,11.,-32.2),.72)
			for side: int in [-1,1]:
				_block(side*24., -34., 13., 11., 6 if side<0 else 8)
				_block(side*38., -31., 12., 13., 9)
				_block(side*49., -19., 10., 17., 7)
				_block(side*15., -45., 12., 9., 8 if side<0 else 6)
			_block(-1.6, -49., 12., 8., 7)
			_row(68., 12., 6, 8, 12)
			_mast(Vector3(7.4,ground,-53.), 37.)
		&"middle":
			var left := lerpf(ground,14.61,STOREY_RATIO)
			var right := lerpf(ground,11.72,STOREY_RATIO)
			_front("brick",Vector3(-18.55,left,-43.66),16.47,left-ground,6,13)
			_front("limestone",Vector3(1.42,right,-37.49),16.22,right-ground,6,12)
			_entry(Vector3(-6.19,ground,-43.66),2.52)
			_entry(Vector3(2.77,ground,-37.49),2.38)
			_rooftop(Vector3(-12.2,left,-48.),1.1)
			_parapet(Vector3(-10.32,left,-44.39),16.34)
			_parapet(Vector3(9.54,right,-38.62),16.15)
			_rooftop(Vector3(8.7,right,-43.),1.)
			for side: int in [-1,1]:
				_block(side*28.,-40.,14.,11.,6)
				_block(side*49.,-46.,17.,15.,12 if side<0 else 10)
				_block(side*69.,-34.,17.,18.,9)
			_row(105.,17.,7,11,19)
			_row(151.,20.,9,14,24)
			_mast(Vector3(-.72,ground,-100.), 75.)
			_observation_wheel(Vector3(-17.7,ground,-75.),25.9)
		&"high":
			_front("brick",Vector3(-48.74,-4.09,-70.8),21.85,35.6,8,12)
			_front("limestone",Vector3(12.05,-1.99,-88.57),23.,37.6,8,13)
			_rooftop(Vector3(-36.,-4.45,-77.),1.63)
			_rooftop(Vector3(19.,-1.6,-95.),1.55)
			_rooftop(Vector3(45.,7.6,-80.),1.78)
			for side: int in [-1,1]:
				_block(side*72.,-83.,15.,13.,7 if side<0 else 9)
				_block(side*91.,-76.,16.,11.,12)
				_block(side*113.,-79.,20.,15.,15)
			_block(-32.,-101.,17.,13.,10)
			_block(8.,-113.,15.,13.,14)
			_block(27.,-116.,15.,15.,11)
			_block(-31.,-141.,16.,16.,15)
			_block(10.,-147.,21.,17.,12)
			_block(-31.,-167.,17.,14.,8)
			_row(388.,28.,14,27,51)
			_mast(Vector3(-38.,ground,-219.), 160.)
	var blocks := MeshInstance3D.new()
	blocks.name = "Housing"
	blocks.mesh = _walls.commit()
	blocks.material_override = _facade
	add_child(blocks)
	_roofs.bake()
	_walls.clear()

func set_phase(fade: float, midnight: bool, dawn: bool = false) -> void:
	for material in _frontages:
		material.set_shader_parameter("dusk",fade)
		material.set_shader_parameter("late",midnight)
		material.set_shader_parameter("dawn",dawn)
	_steam.set_shader_parameter("night",fade)
	_facade.set_shader_parameter("night",fade)
	_facade.set_shader_parameter("late",midnight)
	_roofs.materials.band.emission_enabled = fade > .0
	if _wheel:
		for key in ["porcelain","rose"]:
			_roofs.materials[key].emission_enabled = fade > 0.
			_roofs.materials[key].emission_energy_multiplier = 1.65 if midnight else 3.8

func _process(delta: float) -> void:
	_elapsed += delta
	if _wheel:
		_wheel.rotation.z = fposmod(_elapsed,360.) * TAU / 360.
		_level_cabins()
	_steam.set_shader_parameter("drift",_elapsed)

func _rooftop(p: Vector3, size: float) -> void:
	# All dimensions are local to the same stack. The steam starts at the
	# cap and drifts east, away from the aerial and its two guy wires.
	_roofs.box(self,p+UP*.34,Vector3(1.7,1.8,1.2)*size,"concrete")
	_roofs.box(self,p+UP*(.34+.91*size),Vector3(1.85,.13,1.32)*size,"snow")
	var cap := p+UP*2.13*size
	_roofs.rod(self,p,cap,.28*size,"metal",10)
	_roofs.cyl(self,cap,.37*size,.19*size,"concrete",10)
	_roofs.card(self,cap+Vector3(1.7,2.9,0.)*size,Vector2(6.8,5.8)*size,"steam")
	var foot := p-Vector3.RIGHT*3.1*size
	var top := foot+UP*4.3*size
	_roofs.rod(self,foot-UP,top,.048*size,"metal",6)
	for s: int in [-1,1]:
		_roofs.rod(self,foot+Vector3(s*1.6,-.36,0.)*size,top-UP*size,.017*size,"metal",4)
	for j in 3:
		var bar := top-UP*j*.37*size
		var span := Vector3.RIGHT*(.91-.17*j)*size
		_roofs.rod(self,bar-span,bar+span,.036*size,"metal",5)

func _row(distance: float, width: float, count: int, low: int, high: int) -> void:
	for i in range(-count,count+1):
		_block(i*width*1.14, -distance-_rng.randf_range(0.,width*.7),
			width*_rng.randf_range(.72,1.08), width*.63, _rng.randi_range(low,high))

func _block(x: float, z: float, width: float, depth: float, floors: int) -> void:
	var h := floors*2.85
	var roof := Vector3(x,_ground+h,z-depth*.5)
	var corners := [Vector3(x-width*.5,_ground,z), Vector3(x+width*.5,_ground,z),
		Vector3(x+width*.5,_ground,z-depth), Vector3(x-width*.5,_ground,z-depth)]
	var tone := _rng.randf_range(.09,.97)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i+1)%4]
		var bays := roundf(a.distance_to(b)/2.64)
		_walls.set_color(Color(tone, 1. if i==0 else .19, 0.))
		for q: Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ONE,Vector2.RIGHT,Vector2.ZERO]:
			_walls.set_uv(q*Vector2(bays,floors))
			_walls.add_vertex(a.lerp(b,q.x)+UP*h*q.y)
	_roofs.box(self,roof,Vector3(width+.3,.45,depth+.3),"snow")
	_roofs.box(self,roof+UP*.75,Vector3(width*.37,1.27,depth*.46),"concrete")
	for side: int in [-1,1]:
		var duct := roof+Vector3(side*width*.34,.55,-.4)
		_roofs.box(self,duct,Vector3(1.,.94,1.3),"metal")
		_roofs.box(self,duct+UP*.48,Vector3(1.16,.11,1.52),"snow")
	if z > -175.:
		_parapet(roof+Vector3.BACK*(depth*.5-.38),width-.64)
		_roofs.box(self,roof+UP*1.41,Vector3(width*.37+.24,.12,depth*.46+.26),"snow")
		for j in range(3,floors,4):
			_roofs.box(self,Vector3(x,_ground+2.85*j,z+.031),Vector3(width,.089,.16),"concrete")
	if tone>.5:
		var tip := roof+Vector3(width*.15,4.2,0.)
		_roofs.rod(self,tip-UP*3.,tip,.059,"metal",5)
		_roofs.rod(self,tip-Vector3.RIGHT*.83,tip+Vector3.RIGHT*.83,.05,"metal",5)

func _mast(base: Vector3, height: float) -> void:
	# Tapered shaft, three circular observation galleries and a striped aerial.
	var unit := height/100.
	var end := base+UP*height*.71
	_roofs.rod(self,base,end,2.4*unit,"concrete",12,.66*unit)
	for info: Vector2 in [Vector2(.59,3.8),Vector2(.645,2.54),Vector2(.71,1.67)]:
		var p := base+UP*height*info.x
		var radius := info.y*unit
		_roofs.rod(self,p-UP*1.9*unit,p,radius*.48,"concrete",16,radius)
		_roofs.cyl(self,p+UP*unit,radius,2.*unit,"metal",16)
		_roofs.cyl(self,p+UP*1.62*unit,radius*1.03,.64*unit,"band",16)
		_roofs.cyl(self,p+UP*2.13*unit,radius*1.14,.33*unit,"snow",16)
		for j in 18:
			var spoke := Vector3.RIGHT.rotated(UP,TAU*j/18.)*radius
			_roofs.rod(self,p+spoke+UP*unit,p+spoke*1.1+UP*unit*2.17,.063*unit,"metal",4)
		_roofs.cyl(self,p+UP*.31*unit,radius*1.014,.09*unit,"band",20)
	for j in 10:
		var p := end+UP*height*.029*j
		_roofs.rod(self,p,p+UP*height*.029,unit*(.52-.041*j),"snow" if j%2 else "metal",7)
		if j in [4,7,9]:
			_roofs.cyl(self,p+UP*height*.029,.39*unit,.86*unit,"signal",8)

# Twin steel rims and tension cables rotate in the frame's local plane.
# The axles move with the wheel while the cabin floors stay horizontal.
func _observation_wheel(base: Vector3, radius: float) -> void:
	_roofs.swatch("porcelain","8bfaff",.23,.16,3.8)
	_roofs.swatch("rose","ff6087",.25,.1,3.8)
	var hub := base + UP * (radius + 4.5)
	var frame := Basis(UP,.56)
	var axis := frame.z
	_wheel = _roofs.part(self,"ObservationWheel",hub,.56)
	_roofs.rod(self,hub-axis*4.,hub+axis*4.,1.02,"metal",16)
	for side: int in [-1,1]:
		var bearing := hub+axis*side*3.2
		for leg: int in [-1,1]:
			var foot := base+frame.x*leg*9.+axis*side*5.
			_roofs.rod(self,foot,bearing,.71,"snow",8,.37)
		_roofs.rod(self,bearing,bearing+axis*side*1.1,1.39,"porcelain",16,.58)
	for i in 64:
		var ray := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/64.)
		var next := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/64.)
		var p := ray*radius
		var q := next*radius
		var tint := "rose" if i%16<8 else "porcelain"
		for side: int in [-1,1]:
			var offset := Vector3.BACK*side*1.07
			_roofs.rod(_wheel,p+offset,q+offset,.16,tint,6)
			if i%2==0:
				_roofs.rod(_wheel,offset*2.,p+offset,.062,"snow",4)
		_roofs.rod(_wheel,p+Vector3.BACK,q-Vector3.BACK,.08,"metal",4)
		if i%2==0:
			_roofs.rod(_wheel,p-Vector3.BACK,p+Vector3.BACK,.21,"snow",6)
			_axles.append(p+Vector3.BACK*1.22)
	_build_cabins()

func _build_cabins() -> void:
	var shape := Node3D.new()
	var shell := Craft.new()
	shell.materials = _roofs.materials
	shell.box(shape,Vector3(0,-.17,.54),Vector3(2.12,1.66,1.26),"metal",.23)
	shell.box(shape,Vector3(0,.69,.54),Vector3(2.17,.14,1.32),"snow",.06)
	shell.box(shape,Vector3(0,-.93,.54),Vector3(2.14,.28,1.32),"concrete",.07)
	for side: int in [-1,1]:
		shell.box(shape,Vector3(.46*side,-.04,1.18),Vector3(.82,.93,.055),"band",.025)
		shell.box(shape,Vector3(1.055*side,-.04,.54),Vector3(.05,.91,.86),"band",.02)
		shell.box(shape,Vector3(.46*side,-.06,1.22),Vector3(.063,.96,.04),"metal")
	shell.bake()
	_cabins = MultiMesh.new()
	_cabins.transform_format = MultiMesh.TRANSFORM_3D
	_cabins.mesh = (shape.get_node("Craft") as MeshInstance3D).mesh
	shape.free()
	_cabins.instance_count = _axles.size()
	var pods := MultiMeshInstance3D.new()
	pods.name = "Cabins"
	pods.multimesh = _cabins
	pods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheel.add_child(pods)
	_level_cabins()

func cabin_transform(index: int) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK,-_wheel.rotation.z),_axles[index])

func _level_cabins() -> void:
	for i in _axles.size():
		_cabins.set_instance_transform(i,cabin_transform(i))

# Safety rail and wind-blown snow along the street-facing roof edges.
func _parapet(center: Vector3, width: float) -> void:
	var start := center-Vector3.RIGHT*width*.5
	var steps := ceili(width/1.82)
	_roofs.box(self,center,Vector3(width,.17,.85),"snow")
	for i in steps+1:
		var foot := start+Vector3.RIGHT*width*i/steps
		_roofs.rod(self,foot-UP*.19,foot+UP*.75,.04,"metal",5)
		if i%4==2:
			_roofs.egg(self,foot,Vector3(1.34,.23,.47),"snow",9,4)
	for h: float in [.34,.75]:
		_roofs.rod(self,start+UP*h,start+UP*h+Vector3.RIGHT*width,.036,"metal",6)

# New street-facing skins sit outside the imported bays, with wrapped
# corners, a snow lip, slab returns and actual depth at each balcony.
func _front(key: String, origin: Vector3, width: float, height: float, bays: int, levels: int) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://apartment_preview/streets/common/frontage.gdshader")
	var panel := key == "panel"
	material.set_shader_parameter("facade",preload("res://apartment_preview/streets/textures/panel.png") if panel else preload("res://apartment_preview/streets/textures/brick.png"))
	material.set_shader_parameter("brick",not panel)
	material.set_shader_parameter("limestone",key == "limestone")
	_frontages.append(material)
	_roofs.materials[key] = material
	var across := Vector3.RIGHT*width/bays
	var down := Vector3.DOWN*height/levels
	var back := Vector3.FORWARD*1.72
	var offset := 2 if key == "limestone" else 0
	var rail := origin+across*bays*.5
	_roofs.box(self,rail+back*.46,Vector3(width+.12,.19,1.92),"snow")
	for side: int in [0,bays]:
		var start := origin+across*side
		_roofs.box(self,start+down*levels*.5+back*.5,Vector3(.1,height,1.74),"concrete")
	for row in levels:
		for col in bays:
			var p := origin+across*col+down*row
			var rect := Rect2(col+offset,row,1.,1.)
			_roofs.quad(self,p+down,p+down+across,p+across,p,key,rect)
			var corner := p+across*.5
			if panel:
				if not (col%10 in [[2,6,8],[4,8],[1,6],[3,6,8],[2,5,8]][row]): continue
			var lip := corner+down*(.976 if panel else .965)+Vector3.BACK*.13
			var span := across.x*(.91 if panel else .79)
			_roofs.box(self,lip,Vector3(span,.103,.35),"concrete")
			_roofs.box(self,lip+UP*.065,Vector3(span+.016,.041,.37),"snow")
			if not panel:
				for side: int in [-1,1]:
					var anchor := lip+Vector3(side*span*.485,0.,.16)
					_roofs.rod(self,anchor,anchor+UP*1.05,.023,"metal",4)
				_roofs.box(self,lip+Vector3(0,1.05,.16),Vector3(span,.033,.055),"metal")

				_balcony(lip,span,row,col+offset)

func _balcony(base: Vector3, span: float, row: int, column: int) -> void:
	var variant := posmod(row*7+column*13+row*column*3,19)
	if variant in [1,4,5,7,9,10,14,17]:
		var sill := base+Vector3((-.22 if variant%2 else .22)*span,.86,.27)
		_roofs.box(self,sill,Vector3(.89,.24,.31),"cedar")
		_roofs.box(self,sill+UP*.119,Vector3(.94,.052,.34),"metal")
		for i in 4:
			var bush := sill+Vector3((i-1.5)*.216,.185,0.)
			_roofs.egg(self,bush,Vector3(.175,.145,.16),"fir",7,4)
			_roofs.egg(self,bush+UP*.122,Vector3(.146,.054,.121),"snow",6,4)
	if variant in [0,6,8,11,13,16]:
		var rail := base+UP*1.049+Vector3.BACK*.225
		var prev := rail-Vector3.RIGHT*span*.485
		for i in range(1,11):
			var t := i*.1
			var pos := rail+Vector3((t-.5)*span*.97,-.19*absf(sin(t*TAU)),0.)
			_roofs.rod(self,prev,pos,.012,"metal",4)
			_roofs.egg(self,pos-UP*.04,Vector3(.038,.055,.038),"band",5,3)
			prev = pos
	elif variant in [2,3,12,15,18]:
		_roofs.box(self,base+Vector3(0,.582,.153),Vector3(span*.96,.894,.02),"frost")

func _entry(p: Vector3, width: float) -> void:
	# Entrance frame sits in front of the existing ground floor bay.
	var door := p+Vector3.BACK*.13
	_roofs.box(self,door+UP*1.26,Vector3(width,2.52,.23),"metal")
	for side: int in [-1,1]:
		var leaf := door+Vector3(side*width*.21,1.16,.13)
		_roofs.box(self,leaf,Vector3(width*.405,2.22,.045),"cedar")
		_roofs.box(self,leaf+Vector3(0,.24,.036),Vector3(width*.303,1.52,.032),"metal")
		_roofs.box(self,leaf+Vector3(0,.24,.061),Vector3(width*.281,1.46,.025),"frost")
		_roofs.box(self,leaf+Vector3(-side*width*.133,.015,.109),Vector3(.043,.61,.082),"snow")
		_roofs.box(self,leaf+Vector3(0,1.24,.04),Vector3(width*.396,.125,.043),"band")
	var hood := door+Vector3(0,2.56,.54)
	_roofs.box(self,hood,Vector3(width+.51,.16,1.39),"metal")
	_roofs.box(self,hood+UP*.106,Vector3(width+.55,.08,1.43),"snow")
	_roofs.box(self,hood+Vector3(0,-.095,.59),Vector3(width-.13,.043,.09),"band")
	_roofs.box(self,door+Vector3(0,.074,.53),Vector3(width+.34,.15,1.22),"concrete")
