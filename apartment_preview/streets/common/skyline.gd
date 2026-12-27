extends Node3D
## Entire outer district in two meshes. Window coordinates are in bays and
## storeys, independent of resolution. All elevations are local to Street.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const UP := Vector3.UP
var _facade := ShaderMaterial.new()
var _roofs := Craft.new()
var _walls := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _ground: float
var _steam := ShaderMaterial.new()
var _elapsed := 0.

func build(id: StringName, ground: float) -> void:
	_ground = ground
	_rng.seed = 218573
	_facade.shader = preload("res://apartment_preview/streets/common/residential.gdshader")
	_roofs.swatch("concrete", "647182")
	_roofs.swatch("snow", "c4d2db")
	_roofs.swatch("metal", "374454", .47, .36)
	_roofs.swatch("signal", "ff3921", .4, .0, 4.)
	_roofs.swatch("band", "ffbf72", .4, .0, 2.)
	_steam.shader = preload("res://apartment_preview/streets/common/steam.gdshader")
	_roofs.materials["steam"] = _steam
	_walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		&"starter":
			_rooftop(Vector3(-7.2,11.,-31.6),.84)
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
			_rooftop(Vector3(-12.2,15.,-48.),1.1)
			_rooftop(Vector3(8.7,12.,-43.),1.)
			for side: int in [-1,1]:
				_block(side*28.,-40.,14.,11.,6)
				_block(side*49.,-46.,17.,15.,12 if side<0 else 10)
				_block(side*69.,-34.,17.,18.,9)
			_row(105.,17.,7,11,19)
			_row(151.,20.,9,14,24)
			_mast(Vector3(-.72,ground,-100.), 75.)
		&"high":
			_rooftop(Vector3(-36.,-4.45,-77.),1.63)
			_rooftop(Vector3(19.,-1.6,-95.),1.55)
			_rooftop(Vector3(45.,7.6,-80.),1.78)
			for side: int in [-1,1]:
				_block(side*65.,-80.,17.,16.,7 if side<0 else 9)
				_block(side*86.,-89.,18.,17.,12)
				_block(side*113.,-79.,20.,15.,15)
			_row(388.,28.,14,27,51)
			_mast(Vector3(-38.,ground,-219.), 160.)
	var blocks := MeshInstance3D.new()
	blocks.name = "Housing"
	blocks.mesh = _walls.commit()
	blocks.material_override = _facade
	add_child(blocks)
	_roofs.bake()
	_walls.clear()

func set_phase(fade: float, midnight: bool) -> void:
	_steam.set_shader_parameter("night",fade)
	_facade.set_shader_parameter("night",fade)
	_facade.set_shader_parameter("late",midnight)
	_roofs.materials.band.emission_enabled = fade > .0

func _process(delta: float) -> void:
	_elapsed += delta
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
	for j in 10:
		var p := end+UP*height*.029*j
		_roofs.rod(self,p,p+UP*height*.029,unit*(.52-.041*j),"snow" if j%2 else "metal",7)
		if j in [4,7,9]:
			_roofs.cyl(self,p+UP*height*.029,.39*unit,.86*unit,"signal",8)
