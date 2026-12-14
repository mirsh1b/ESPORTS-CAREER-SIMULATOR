extends RefCounted

## Hand-shaped, original landmarks replacing a few identical cargo stacks.
## Build directly into Quarter's existing stone, paint and wood batches.
## All coordinates are fractions of the registered cover box: its ground
## projection and height never depend on an artist's extra mesh or collider.
const Geo = preload("res://scripts/aim_arena/geometry.gd")
const LINEN := Color("#e6d3ac")
const EBONY := Color("#4b3530")
const WALNUT := Color("#805234")
const SILT := Color("#a49b88")
const LIMESTONE := Color("#d1bea0")
const BRASS := Color("#b08d54")
const IRON := Color("#424b48")
const TEAL := Color("#375e62")
const AZURE := Color("#3d7294")
const JADE := Color("#4c7366")
const CLAY := Color("#a3573e")
const SAFFRON := Color("#b48045")
const LINING := Color("#ddd2af")

var _foot: Vector3
var _extent: Vector3
var _axis := Basis.IDENTITY
var _stone: Geo
var _paint: Geo
var _wood: Geo

static func draw(kind: StringName,foot: Vector3,extent: Vector3,stone: Geo,paint: Geo,wood: Geo) -> void:
	var model = new()
	model._foot = foot
	model._extent = extent
	model._stone = stone
	model._paint = paint
	model._wood = wood
	if extent.z > extent.x:
		model._axis = Basis(Vector3.UP,PI*0.5)
		model._extent = Vector3(extent.z,extent.y,extent.x)
	match kind:
		&"limestone_screen":
			model._screen(0,LIMESTONE,AZURE)
		&"workshop_stock":
			model._screen(1,SILT,IRON)
		&"market_divider":
			model._screen(2,LIMESTONE,JADE)
		&"chapel_screen":
			model._screen(3,WALNUT,EBONY)
		&"cellar_press":
			model._screen(4,WALNUT,IRON)
		&"water_table":
			model._basin(AZURE,false)
		&"glazed_basin":
			model._basin(JADE,true)
		&"work_table":
			model._counter(0)
		&"textile_table":
			model._counter(1)
		&"palace_seat":
			model._divan()
		&"library_case":
			model._counter(2)
		&"market_cart":
			model._counter(3)

func _pt(v: Vector3) -> Vector3:
	return _foot+_axis*(v*_extent)

func _box(mesh: Geo,p: Vector3,extent: Vector3,tone: Color) -> void:
	mesh.box(_pt(p),extent*_extent,tone,_axis)

func _front(mesh: Geo,side: int,x: float,y: float,span: Vector2,tone: Color,z := 0.486) -> void:
	var p := _pt(Vector3(x*side,y,z*side))
	var u := _axis.x*(span.x*_extent.x*0.5*side)
	var v := Vector3.UP*(span.y*_extent.y*0.5)
	mesh._panel(p,u,v,tone)

func _lozenge(mesh: Geo,side: int,x: float,y: float,half: Vector2,tone: Color,z := 0.495) -> void:
	var p := _pt(Vector3(x*side,y,z*side))
	var u := _axis.x*(half.x*_extent.x*side)
	var v := Vector3.UP*(half.y*_extent.y)
	mesh.face(p-u,p-v,p+u,p+v,tone)

func _screen(style: int,body: Color,trim: Color) -> void:
	var masonry := style in [0,2]
	var core := _stone if masonry else (_paint if style == 1 else _wood)
	_box(core,Vector3(0,0.5,0),Vector3(0.958,0.994,0.952),body)
	_box(core,Vector3(0,0.045,0),Vector3(1,0.09,1),body.darkened(0.22))
	_box(core,Vector3(0,0.975,0),Vector3(1,0.05,1),body.lightened(0.15))
	for side: int in [-1,1]:
		_front(core,side,0,0.893,Vector2(0.964,0.049),trim)
		_front(core,side,0,0.103,Vector2(0.964,0.022),trim.darkened(0.06))
		for edge: int in [-1,1]:
			var stile := trim.darkened(0.18) if style in [1,3,4] else body.lightened(0.16)
			_box(core,Vector3(0.434*edge,0.5,0.473*side),Vector3(0.106,0.8,0.048),stile)
		match style:
			0:
				# Sand-stained masonry under a limited strip of enamel.
				for row in 5:
					var y := 0.206+0.125*row
					_front(_stone,side,0,y,Vector2(0.75,0.1),body.darkened(0.038*posmod(row+side,4)))
					for j in 3:
						var x := 0.24*(j-1)+0.041*posmod(row,2)
						_front(_stone,side,x,y,Vector2(0.008,0.096),SILT.darkened(0.16),0.493)
				_front(_stone,side,0,0.755,Vector2(0.72,0.068),AZURE)
				for j in 5:
					_lozenge(_stone,side,0.136*(j-2),0.754,Vector2(0.041,0.022),LINEN)
			1:
				# Two folded sheet-steel doors and workshop bin cards.
				for leaf: int in [-1,1]:
					var x := 0.193*leaf
					_front(_paint,side,x,0.49,Vector2(0.376,0.723),TEAL.darkened(0.10))
					for slot in 7:
						_front(_paint,side,x,0.205+0.079*slot,Vector2(0.337,0.017),IRON,0.493)
					_front(_paint,side,x,0.78,Vector2(0.149,0.071),LINING,0.492)
					_front(_paint,side,x-0.108*leaf,0.49,Vector2(0.031,0.118),BRASS,0.497)
			2:
				# A freestanding glazed partition, not a grille to see
				# through. Rugs and arabesque face the two market aisles.
				_front(_stone,side,0,0.49,Vector2(0.743,0.705),trim.darkened(0.11))
				for column in 5:
					for row in 7:
						var tint: Color = [LINEN,AZURE,JADE,SAFFRON][posmod(row+column,4)]
						var x := (column-2)*0.147
						var y := 0.223+0.089*row
						_lozenge(_stone,side,x,y,Vector2(0.061,0.041),tint,0.492)
						_lozenge(_stone,side,x,y,Vector2(0.017,0.012),trim.darkened(0.18),0.496)
			3:
				# A linen-backed choir screen, closed at eye height.
				for panel in 3:
					var x := 0.248*(panel-1)
					_front(_wood,side,x,0.49,Vector2(0.227,0.707),Color(EBONY,0.62))
					_front(_wood,side,x,0.50,Vector2(0.184,0.574),Color(WALNUT.lightened(0.14),0.62),0.49)
					for y: float in [0.31,0.51,0.71]:
						_lozenge(_wood,side,x,y,Vector2(0.058,0.051),Color(LINEN,0.61),0.494)
						_lozenge(_wood,side,x,y,Vector2(0.032,0.026),Color(BRASS,0.61),0.498)
			4:
				# Boarded cellar press with a visible cast-iron spindle;
				# the dark planks are the solid waist-to-eye silhouette.
				_front(_wood,side,0,0.487,Vector2(0.747,0.692),Color(EBONY,0.58))
				for j in 7:
					var x := (j-3)*0.106
					_front(_wood,side,x,0.491,Vector2(0.098,0.669),Color(WALNUT.lightened(0.045*(j%3)),0.56),0.49)
				for band: float in [0.26,0.68]:
					_front(_paint,side,0,band,Vector2(0.764,0.069),IRON,0.494)
				_front(_paint,side,0,0.669,Vector2(0.027,0.33),BRASS,0.496)
				_front(_paint,side,0,0.803,Vector2(0.34,0.027),IRON,0.496)

func _basin(dye: Color,tiled: bool) -> void:
	var stone := LIMESTONE.lightened(0.04) if tiled else LIMESTONE
	_box(_stone,Vector3(0,0.121,0),Vector3(1,0.242,1),stone.darkened(0.20))
	_box(_stone,Vector3(0,0.478,0),Vector3(0.953,0.578,0.952),stone)
	_box(_paint,Vector3(0,0.79,0),Vector3(0.934,0.065,0.886),Color(dye,0.53))
	for side: int in [-1,1]:
		_box(_stone,Vector3(0,0.877,0.435*side),Vector3(1,0.246,0.13),stone.lightened(0.12))
		_box(_stone,Vector3(0.426*side,0.877,0),Vector3(0.148,0.246,0.74),stone.lightened(0.12))
		_front(_stone,side,0,0.558,Vector2(0.958,0.213),dye)
		for j in 7:
			_lozenge(_stone,side,(j-3)*0.133,0.563,Vector2(0.047,0.081),LINEN if tiled else SILT)
	# Still water and two shallow stone outlets. No simulation emitters.
	for j in 5:
		var shine := dye.lightened(0.089+0.035*float(j%3))
		_box(_paint,Vector3((j-2)*0.124,0.827,(j%2-0.5)*0.31),Vector3(0.14,0.002,0.016),Color(shine,0.52))

func _divan() -> void:
	_box(_stone,Vector3(0,0.218,0),Vector3(0.993,0.435,1),LIMESTONE)
	_box(_stone,Vector3(0,0.688,0.411),Vector3(1,0.624,0.172),JADE.darkened(0.09))
	_box(_wood,Vector3(0,0.486,-0.041),Vector3(0.941,0.17,0.814),Color(TEAL,0.24))
	for j in 4:
		var x := (j-1.5)*0.222
		_box(_wood,Vector3(x,0.601,-0.052),Vector3(0.213,0.123,0.761),Color(JADE.lightened(0.069*(j%3)),0.24))
		_lozenge(_stone,-1,x,0.23,Vector2(0.061,0.112),AZURE)
		_lozenge(_stone,1,x,0.75,Vector2(0.042,0.093),LINEN,0.499)
	for side: int in [-1,1]:
		_box(_stone,Vector3(0.449*side,0.555,0),Vector3(0.102,0.238,0.976),LIMESTONE)
		_box(_wood,Vector3(0.449*side,0.7,0),Vector3(0.1,0.052,0.892),Color(WALNUT,0.61))

func _counter(style: int) -> void:
	var colours := [TEAL,JADE,WALNUT,CLAY]
	var trim: Color = colours[style]
	_box(_wood,Vector3(0,0.437,0),Vector3(0.967,0.874,0.972),Color(WALNUT,0.57))
	_box(_wood,Vector3(0,0.847,0),Vector3(1,0.092,1),Color(trim,0.58))
	_box(_wood,Vector3(0,0.081,0),Vector3(0.984,0.162,0.989),Color(EBONY,0.60))
	for side: int in [-1,1]:
		_front(_wood,side,0,0.485,Vector2(0.83,0.643),Color(trim.darkened(0.18),0.57),0.49)
		for panel in 3:
			var x := (panel-1)*0.264
			_front(_wood,side,x,0.48,Vector2(0.235,0.605),Color(trim,0.54),0.493)
			if style in [0,2]:
				_front(_paint,side,x,0.686,Vector2(0.073,0.068),BRASS,0.498)
			else:
				_lozenge(_wood,side,x,0.479,Vector2(0.082,0.211),Color(LINING,0.24),0.498)
	match style:
		0:
			_box(_paint,Vector3(0.071,0.935,0.119),Vector3(0.53,0.084,0.59),IRON)
			for j in 3:
				_box(_paint,Vector3(0.071,0.983,0.127*(j-1)+0.104),Vector3(0.451,0.012,0.032),SILT)
		1:
			for j in 4:
				var p := Vector3((j-1.5)*0.223,0.938,0)
				var tint: Color = [CLAY,AZURE,JADE,SAFFRON][j]
				_box(_wood,p,Vector3(0.209,0.086,0.915),Color(tint,0.24))
				_box(_wood,p+Vector3.BACK*0.284+Vector3.UP*0.047,Vector3(0.199,0.009,0.038),Color(LINEN,0.24))
		2:
			for j in 8:
				var x := (j-3.5)*0.108
				var tint: Color = [CLAY,JADE,AZURE,SAFFRON][j%4]
				var rise := 0.071+0.014*(j%3)
				_box(_wood,Vector3(x,0.893+rise*0.5,0.137),Vector3(0.09,rise,0.48),Color(tint,0.61))
				_box(_wood,Vector3(x,0.892+rise,0.137),Vector3(0.079,0.009,0.414),Color(LINING,0.61))
		3:
			for side: int in [-1,1]:
				_box(_wood,Vector3(0,0.946,0.424*side),Vector3(0.958,0.108,0.136),Color(WALNUT,0.55))
			for j in 5:
				for row in 2:
					var tint := SAFFRON if (j+row)%3 else CLAY
					var p := Vector3((j-2)*0.166,0.942,0.218*(row-0.5))
					_box(_wood,p,Vector3(0.136,0.102,0.186),Color(tint,0.28))
