extends "res://scripts/dm_view/courtyard.gd"

## Common construction kit for compact districts. Distances are in metres.
## Architecture is static: four vertex-painted batches per block, plus
## lettering. There are no independent movement rules in the 3D scene.
const Furnishing = preload("res://scripts/dm_view/maps/furnishing.gd")
const CHALK := Color("#f0e2c6")
const IRON := Color("#333b3d")
const GILT := Color("#b99053")
const TILE_A := Color("#ad422d")
const TILE_B := Color("#2c6175")

var paving := Color("#cebb9d")
var border := Color("#eee0c2")
var joinery := Color("#345968")
var arch_stone := Color("#dbc8a7")
var _face := Transform3D.IDENTITY

func _foundation() -> void:
	stone.box(Vector3(0,-0.13,0),Vector3(87,0.26,76),paving)

func construct(plan: Layout) -> void:
	materials = Finishes.block(plan.map_id)
	_foundation()
	_roofed(plan)
	finish(materials)
	var cells := []
	var faces := []
	var prefix := Geo.FacePrefix.new()
	for room in plan.zones.size():
		cells.append([Geo.new(prefix),Geo.new(prefix),Geo.new(prefix),Geo.new(prefix)])
		faces.append([])
	var alleys := PackedInt32Array()
	for index in plan.walls.size():
		var block_id: int = plan.walls[index].room
		if block_id >= 0: faces[block_id].append(index)
		else: alleys.append(index)
	# Keep the original creation order of all lens volumes. Only the static
	# surfaces move between batches; there are still two independent gates.
	for room in plan.zones.size():
		_use_cell(cells[room])
		_square(plan.zones[room],room)
		for index: int in faces[room]:
			_front(plan.walls[index],room,index)
		for lane: int in plan.passages[room]:
			var design: Array = plan.lanes[lane]
			var side := 0 if design[0] == room else 1
			var neighbour: int = design[1-side]
			var opening_plan: Dictionary = plan.portals[lane][side]
			_gateway(opening_plan,neighbour,plan)
	# A route's two halves now cull with their neighbouring buildings.
	# Avoid large bounding boxes that spanned unrelated streets.
	for index in alleys:
		var section: Dictionary = plan.walls[index]
		_use_cell(cells[_nearest(plan,(section.a+section.b)*0.5)])
		_front(section,-1,index)
	for index in plan.packs.size():
		_use_cell(cells[_nearest(plan,plan.packs[index])])
		var foot := plan.surface(plan.packs[index])
		var extent := plan.cargo_extent(index)
		_lens_box(foot+Vector3.UP*(extent.y*0.5),extent)
		var kind := plan.cargo_kind(index)
		if kind == &"":
			_cargo(index,foot,index in plan.tall)
		else:
			Furnishing.draw(kind,foot,extent,stone,paint,wood)
	for cell: Array in cells: _emit(cell,materials)
	cells.clear()
	prefix = null
	_use_cell([Geo.new(),Geo.new(),Geo.new(),Geo.new()])
	_landmarks(plan)
	finish(materials)

func _nearest(plan: Layout, centre: Vector2) -> int:
	var found := 0
	var best := INF
	for i in plan.hubs.size():
		var distance := centre.distance_squared_to(plan.hubs[i])
		if distance < best:
			found = i
			best = distance
	return found

func _use_cell(cell: Array) -> void:
	stone = cell[0]
	paint = cell[1]
	wood = cell[2]
	sky = cell[3]
	_face = Transform3D.IDENTITY

# Frontage axes: positive Z faces into the street. Every detail is drawn
# directly into the block batch; clearance volumes use the same transform.
func _frame(centre: Vector2, normal: Vector2) -> void:
	_face = Transform3D(Basis(Vector3.UP,atan2(normal.x,normal.y)),Layout.lift(centre))

func _box(brush: Geo, p: Vector3, extent: Vector3, tint: Color, axes := Basis.IDENTITY) -> void:
	brush.box(_face*p,extent,tint,_face.basis*axes)

func _bar(brush: Geo, a: Vector3, b: Vector3, width: float, depth: float, tint: Color) -> void:
	brush.bar(_face*a,_face*b,width,depth,tint)

func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	stone.face(_face*a,_face*b,_face*c,_face*d,tint)

func _clearance(p: Vector3, extent: Vector3) -> void:
	lens_bounds.append((_face*AABB(p-extent*0.5,extent)).grow(0.225))

func _letters(value: String, p: Vector3, height: float, tint: Color) -> void:
	_sign(value,_face*p,height,tint,atan2(_face.basis.z.x,_face.basis.z.z))

func _front(section: Dictionary, room: int, index: int) -> void:
	var a: Vector2 = section.a
	var b: Vector2 = section.b
	var span := a.distance_to(b)
	_frame((a+b)*0.5,section.inward)
	# At actor height all trim stays within the 0.57 m walkable margin.
	_clearance(Vector3(0,1.85,-0.065),Vector3(span,3.8,0.66))
	_facade(span,room,index)
	_box(stone,Vector3(0,0.018,0.153),Vector3(span,0.036,0.32),border)
	if span >= 3.5:
		var count := maxi(2,floori(span/1.35))
		for j in range(1,count):
			var x := span*(float(j)/count-0.5)
			_box(stone,Vector3(x,0.038,0.159),Vector3(0.017,0.006,0.308),paving.darkened(0.23))

func _square(plot: Rect2, room: int) -> void:
	var p := Layout.lift(plot.get_center())
	# A shallow perimeter inlay and a radial stone seal; nowhere on this
	# floor is a drawn prop also a surprise, unregistered obstruction.
	for side: int in [-1,1]:
		var across := Vector3(0,0.004,side*(plot.size.y*0.5-0.81))
		var along := Vector3(side*(plot.size.x*0.5-0.81),0.004,0)
		stone.box(p+across,Vector3(plot.size.x-1.42,0.008,0.16),border)
		stone.box(p+along,Vector3(0.16,0.008,plot.size.y-1.82),border)
	if room not in [0,7,8]: return
	for j in 16:
		var turn := Basis(Vector3.UP,j*TAU/16.0)
		var arc := turn*Vector3(0,0.004,1.93)
		stone.box(p+arc,Vector3(0.735,0.008,0.155),border if j%2 else joinery,turn)
		if j%2 == 0:
			stone.box(p+turn*Vector3(0,0.004,1.63),Vector3(0.177,0.008,0.177),border,turn*Basis(Vector3.UP,PI*0.25))

func _roofed(plan: Layout) -> void:
	for index in plan.ceilings.size():
		var roof: Rect2 = plan.ceilings[index]
		var p := Layout.lift(roof.get_center())+Vector3.UP*4.55
		var span := Vector3(roof.size.x+0.38,0.27,roof.size.y+0.38)
		stone.box(p,span,arch_stone.darkened(0.08))
		_lens_box(p+Vector3.DOWN*0.17,Vector3(span.x,0.65,span.z))
		var count := maxi(2,ceili(roof.size.x/2.1))
		for j in count:
			var x := ((j+0.5)/count-0.5)*roof.size.x
			wood.box(p+Vector3(x,-0.22,0),Vector3(0.151,0.233,span.z),UMBER)
		for side: int in [-1,1]:
			wood.box(p+Vector3(0,-0.33,side*roof.size.y*0.39),Vector3(span.x,0.10,0.129),WOOD)
		paint.bar(p,p+Vector3.DOWN*0.7,0.032,0.032,IRON)
		_lamp(p+Vector3.DOWN*0.77)
		var light := OmniLight3D.new()
		light.omni_range = minf(10.5,0.65*roof.size.length())
		light.omni_attenuation = 0.84
		light.light_energy = 1.18
		light.light_color = Color("#ffe4c1")
		light.light_specular = 0.2
		light.shadow_enabled = false
		light.position = p+Vector3.DOWN*1.1
		light.distance_fade_enabled = true
		light.distance_fade_begin = 20
		add_child(light)

func _gateway(gate: Dictionary, destination: int, plan: Layout) -> void:
	_frame(gate.gap,gate.axis)
	# Match Layout._jambs exactly, including its non-arched lintels.
	var half: float = gate.width
	var round_top: bool = int(gate.index)%3 != 1
	var radius := half-0.125
	var width := radius*0.255 if round_top else 0.322
	var inset := radius+width*0.5 if round_top else half-0.016
	var height := 1.96 if round_top else 3.61
	var depth := 0.74 if round_top else 0.663
	_jamb_inlay(_face,plan.map_id,inset,width,depth,gate.index)
	_threshold(half-0.351,plan.map_id)
	for side: int in [-1,1]:
		var centre := Vector3(side*inset,height*0.5,0)
		_clearance(centre,Vector3(width,height,depth))
		var rows := 5 if round_top else 8
		for i in rows:
			var course := Vector3(centre.x,(i+0.5)*height/rows,0)
			_box(stone,course,Vector3(width,height/rows-0.004,depth),arch_stone.darkened((i%3)*0.022))
		_box(stone,Vector3(centre.x,height-0.06,0),Vector3(width,0.12,depth+0.012),joinery)
	if round_top:
		_vault(radius,width,height)
	else:
		_box(wood,Vector3(0,3.66,0),Vector3(half*2+0.69,0.32,0.74),UMBER)
		_box(stone,Vector3(0,4.27,0),Vector3(half*2+0.62,0.91,0.56),arch_stone)
		_clearance(Vector3(0,3.76,0),Vector3(half*2+0.6,0.55,0.74))
	# Read from inside the room. A sign is attached to the destination
	# edge, never guessed from a nearby wall or a sequence number.
	var title: String = plan.districts[destination]
	var plaque := Vector3(half+0.61,2.38,0.425)
	var site := title.ends_with(" A") or title.ends_with(" B")
	# Near a corner the usual post can place lettering inside the other
	# wall. Use the opposite jamb only if the whole plaque fits there.
	var source := plan.district(gate.gap+gate.axis*0.12)
	if source>=0:
		var room: Rect2 = plan.zones[source]
		var board_half := 0.52 if site else 0.82
		for side: int in [1,-1]:
			var plaque_x := plaque.x*side
			var fits := true
			for edge: float in [-board_half,board_half]:
				for lip: float in [-0.046,0.082]:
					var corner := Vector3(plaque_x+edge,plaque.y,plaque.z+lip)
					if not room.has_point(Layout.ground(_face*corner)): fits = false
			if fits:
				plaque.x = plaque_x
				break
	var tint := TILE_B if title.ends_with(" B") else (TILE_A if title.ends_with(" A") else joinery)
	if site:
		_box(stone,plaque,Vector3(1.04,0.98,0.074),CHALK)
		_box(paint,plaque+Vector3.BACK*0.045,Vector3(0.96,0.90,0.037),tint)
		_letters(title.right(1),plaque+Vector3.BACK*0.07,0.626,CHALK)
	else:
		_box(wood,plaque,Vector3(1.64,0.487,0.092),UMBER)
		_box(paint,plaque+Vector3.BACK*0.055,Vector3(1.54,0.413,0.045),tint)
		var letter_size := minf(0.203,1.65/maxi(1,title.length()))
		_letters(title.to_upper(),plaque+Vector3.BACK*0.082,letter_size,CHALK)

# Painted flush into the threshold, short of the existing perimeter
# border. The floor and camera shell stay exactly where they were.
func _threshold(span: float, slug: String) -> void:
	var centre := _face*Vector3(0,0.011,0.463)
	var across := _face.basis.x
	var along := _face.basis.z
	var count := maxi(5,roundi(span*2.0/0.358))
	var pitch := 2.0*span/count
	stone._panel(centre,along*0.161,across*span,paving.darkened(0.255))
	for j in count:
		var p := centre+across*((j+0.5)*pitch-span)+Vector3.UP*0.004
		if slug == Layout.Maps.MIRAGE:
			stone._panel(p,along*0.143,across*pitch*0.461,CHALK)
			var mid := p+Vector3.UP*0.005
			var u := along*0.124
			var v := across*pitch*0.42
			stone.face(mid-u,mid-v,mid+u,mid+v,joinery if j%2 else TILE_A)
		else:
			var tile := arch_stone if j%2 else border.darkened(0.157)
			stone._panel(p,along*0.153,across*pitch*0.476,tile)
			stone._panel(p+Vector3.UP*0.005,along*0.097,across*0.012,IRON)

func _vault(radius: float, width: float, spring: float) -> void:
	# Two finished faces. The central aperture is open, including in the
	# camera's clearance list; there is no invisible wall across the arch.
	var count := 15
	for j in count:
		var a := Vector3(cos(PI*j/count),sin(PI*j/count),0)
		var b := Vector3(cos(PI*(j+1)/count),sin(PI*(j+1)/count),0)
		var p := Vector3(0,spring,0.37)
		var dz := Vector3.FORWARD*0.74
		var out := radius+width
		var tint := arch_stone.darkened(0.04*(j%3))
		if j == 7: tint = joinery.lightened(0.18)
		_panel(p+a*radius,p+a*out,p+b*out,p+b*radius,tint)
		_panel(p+b*radius+dz,p+b*out+dz,p+a*out+dz,p+a*radius+dz,tint)
		_panel(p+a*radius,p+b*radius,p+b*radius+dz,p+a*radius+dz,tint.darkened(0.13))
		_panel(p+a*out,p+a*out+dz,p+b*out+dz,p+b*out,tint)
	# The masonry rim starts at the caller's spring, including Dust II's
	# taller gate pairs. Do not retain the default arch's invisible low
	# shoulder when the actual stone is higher.
	for side: int in [-1,1]:
		_clearance(Vector3(side*(radius-0.091),spring+0.55,0),Vector3(0.53,1.1,0.74))
		_clearance(Vector3(side*(radius-0.43),spring+1.26,0),Vector3(0.7,0.46,0.74))

# The districts own all architecture and landmarks. Low props fit
# entirely within 1.724 x 1.724 m and below the 1.02 m low-edge threshold.
func _facade(_span: float, _room: int, _index: int) -> void:
	pass

func _cargo(_index: int, _foot: Vector3, _tall: bool) -> void:
	pass

func _landmarks(_plan: Layout) -> void:
	pass
