extends "res://scripts/aim_arena/hall.gd"
# One frontage of the original courtyard. Each face is built in its own local
# coordinates so windows and stone reveals always face into the playing area.
const LIME := Color("#e4cba3")
const UMBER := Color("#805037")
const OLIVE := Color("#586745")
const OXIDE := Color("#9a4029")
const SHUTTER := Color("#24565e")
const Layout = preload("res://scripts/dm_view/layout.gd")
# Lighter limewash inside the two roofed halls. The other squares get
# distinct sun-baked plaster, with the strongest colour on the joinery.
const FACADES := [0xdec399ff,0xd0ab82ff,0xba8969ff,0xc6b590ff,0xd8c6a9ff,0xbe865fff,0xc9b58dff,0xc18a62ff,0xcdbca3ff]
const PAINT := [Color("#386382"),SHUTTER,Color("#344f69"),Color("#a64430"),Color("#a04c34"),Color("#875431"),OLIVE,Color("#355771"),Color("#933c34")]
var block := 0
var plaster := Color("#cba47c")

# Broad shells only for lens clearance (including the near plane). Translate
# from the same local frontage axes as the artwork. No scene nodes or shared
# simulation geometry. High shells are ceilings; the others shorten the arm.
var lens_bounds: Array[AABB] = []
# Optional shared, spatially local batches for Dust II's individual faces.
# An empty array keeps the normal single-block path for other builders.
var sector: Array = []

func _lens_box(mid: Vector3, span: Vector3) -> void:
	lens_bounds.append((transform * AABB(mid - span * 0.5, span)).grow(0.225))

func stripe(section: Dictionary, index: int, materials: Array, plan: Layout) -> void:
	var a: Vector2 = section.a
	var b: Vector2 = section.b
	var n: Vector2 = section.inward
	var span := a.distance_to(b)
	position = Layout.lift((a+b)*0.5)
	rotation.y = atan2(n.x,n.y)
	var room := int(section.room)
	block = room if room>=0 else posmod(index,9)
	var interior := room in [0,4]
	_lens_box(Vector3(0, 1.65, 0), Vector3(span, 3.8, 0.37))
	var exterior := absf(position.x)>43 or absf(position.z)>29 or (span>8.5 and room>=0)
	var height := 4.31+0.572*posmod(index*19+block,4) if not interior else 4.416
	plaster = Color.hex(FACADES[block])
	var accent: Color = PAINT[block]
	var shade := plaster.darkened(0.12 if room>=0 else 0.07).lerp(accent, 0.115)
	stone.box(Vector3(0,height*0.5,-0.196),Vector3(span+0.012,height,0.392),plaster)
	stone.box(Vector3(0,0.337,-0.03),Vector3(span,0.676,0.143),shade)
	stone.box(Vector3(0,0.682,0.03),Vector3(span,0.072,0.13),LIME)
	stone.box(Vector3(0,0.095,0.034),Vector3(span,0.19,0.096),UMBER)
	stone.box(Vector3(0,height,-0.141),Vector3(span+0.024,0.187,0.71),LIME)
	if span >= 1.2:
		for j in floori(span):
			var x := fposmod((j*7.51+index)*0.878,span-0.54)-span*0.5+0.27
			var h := 0.161+0.152*posmod(j*3+index,13)
			stone.box(Vector3(x,h,0.043 if h<0.665 else 0.001),Vector3(0.237+0.061*(j%3),0.129,0.011),plaster.darkened(0.069+0.023*(j%3)))
	if span>2.66:
		var x := -span*0.5+0.437
		paint.box(Vector3(x,1.96,0.081),Vector3(0.088,3.911,0.078),STEEL)
		for y in [0.573,1.932,3.635]:
			paint.box(Vector3(x,y,0.112),Vector3(0.162,0.044,0.109),INK)
	if span>4.4:
		if interior:
			_lens_box(Vector3(0, 3.60, 0.55), Vector3(span, 1.20, 1.15))
			for j in floori(span/2.63):
				var x := -span*0.5+1.238+j*2.636
				wood.box(Vector3(x,2.088,0.055),Vector3(0.21,4.2,0.164),UMBER)
				wood.bar(Vector3(x,3.076,0.08),Vector3(x,4.17,1.028),0.128,0.146,WOOD)
		else:
			_lens_box(Vector3(0, height - 1.10, 0.25), Vector3(span, 0.82, 0.42))
			var windows := floori(span/2.91)
			for j in windows:
				var x := (j-0.5*(windows-1))*span/windows
				_window(x,height-0.846,SHUTTER if j%3 else accent)
	if span>6.9 and room>=0:
		match block:
			1,3,8: _shop(-span*0.156,accent,1)
			2,6,7: _door(-span*0.187,-1)
			_: _shutter(-span*0.123,accent)
		_sign("%02d"%(block+1),Vector3(0.32*span,1.562,0.196 if interior else 0.125),0.655,OXIDE)
		if span > 9.0:
			_sign(str(plan.districts[block]).to_upper(),Vector3(span*0.312,0.987,0.197 if interior else 0.124),0.215,SHUTTER)
			_wire(Vector3(-span/2+0.27,height,0.237),Vector3(span/2-0.26,height-0.182,0.61),0.797,0.017)
			_wire(Vector3(-span/2+0.25,height,0.277),Vector3(span/2-0.22,height-0.221,0.647),0.871,0.011)
	if exterior and not interior:
		var center := Vector3(0,height+1.407,-2.564)
		sky.box(center,Vector3(span*0.85,3.603,4.037),plaster.lightened(0.093))
		sky.box(center+Vector3.UP*1.823,Vector3(span*0.856+0.111,0.138,4.213),LIME)
		for j in floori(span/1.94):
			sky.box(center+Vector3((j-0.5*(floori(span/1.94)-1))*1.485,0.131,2.064),Vector3(0.576,1.061,0.108),SHUTTER)
		if index%3==0:
			paint.box(center+Vector3.UP*2.8,Vector3(0.069,2.558,0.067),INK)
			for j in 4:
				paint.box(center+Vector3(0,3.262+j*0.172,0),Vector3(1.142-0.186*j,0.039,0.047),STEEL)
	finish(materials)

func finish(materials: Array) -> void:
	var parts := [stone,paint,wood,sky]
	if sector.is_empty():
		_emit(parts,materials)
	else:
		# Bake the exact original rotation + translation into the static
		# vertices. The same transform is still used for labels and AABBs.
		# This is a rigid frame, so normals rotate without a translation.
		var turn := Transform3D(transform.basis,Vector3.ZERO)
		for index in parts.size():
			var source: Geo = parts[index]
			if source._vertices.is_empty(): continue
			var target: Geo = sector[index]
			var first := target._vertices.size()
			target._vertices.append_array(transform*source._vertices)
			target._normals.append_array(turn*source._normals)
			target._colors.append_array(source._colors)
			target._uv.append_array(source._uv)
			var triangles := source._indices
			if first > 0:
				for i in triangles.size(): triangles[i] += first
			target._indices.append_array(triangles)
		sector = []
	stone = null
	paint = null
	wood = null
	sky = null

func _emit(parts: Array, materials: Array) -> void:
	for index in parts.size():
		var brush: Geo = parts[index]
		if brush._vertices.is_empty(): continue
		var piece := brush.attach(self,"flat")
		piece.material_override = materials[index]
		if index!=3: piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _shutter(x: float, accent: Color) -> void:
	var p := Vector3(x,1.513,0.082)
	_lens_box(p + Vector3.BACK * 0.12, Vector3(4.38, 3.20, 0.39))
	stone.box(p,Vector3(4.382,3.18,0.173),LIME)
	paint.box(p+Vector3.BACK*0.127,Vector3(4.153,3.074,0.121),accent.darkened(0.423))
	for j in 17:
		paint.box(p+Vector3(0,-1.401+j*0.173,0.183),Vector3(4.031,0.152,0.071),accent.darkened(0.031*(j%4)))
	for j in [-1,1]:
		paint.box(p+Vector3(j*1.86,0,0.245),Vector3(0.044,3.005,0.063),STEEL)
	paint.box(p+Vector3(0,-1.003,0.233),Vector3(0.54,0.047,0.161),INK)

func _window(x: float, y: float, accent: Color) -> void:
	var p := Vector3(x,y,0.198)
	stone.box(p,Vector3(0.799,1.148,0.129),LIME)
	wood.box(p+Vector3.BACK*0.079,Vector3(0.673,1.022,0.069),Color("#1c3033"))
	for j in 8:
		wood.box(p+Vector3(0.0,-0.412+j*0.116,0.138),Vector3(0.602,0.074,0.038),Color(accent, 0.5),Basis(Vector3.RIGHT,-0.346))
	for s in [-1,1]:
		wood.box(p+Vector3(s*0.323,0,0.127),Vector3(0.061,1.006,0.043),accent.darkened(0.23))
	stone.box(p+Vector3(0,-0.599,0.026),Vector3(1.0,0.083,0.445),LIME)

func _shop(x: float, accent: Color, _side: int) -> void:
	var p := Vector3(x,0,0.26)
	_lens_box(p + Vector3.UP * 1.24, Vector3(3.96, 2.54, 0.45))
	_lens_box(p + Vector3(0, 2.61, 0.83), Vector3(4.28, 0.74, 1.84))
	stone.box(p+Vector3.UP*1.259,Vector3(3.96,2.52,0.22),LIME)
	paint.box(p+Vector3(0,1.213,0.14),Vector3(3.64,2.43,0.073),accent.darkened(0.49))
	for j in 16:
		paint.box(p+Vector3(0,0.101+j*0.147,0.191),Vector3(3.58,0.129,0.036),accent.darkened(0.068*(j%3)))
	for s in [-1,1]:
		_lens_box(p + Vector3(s * 1.94, 2.14, 0.974), Vector3(0.115, 0.97, 1.02))
		wood.box(p+Vector3(s*1.94,2.101,1.414),Vector3(0.101,0.86,0.1),UMBER)
		wood.bar(p+Vector3(s*1.94,1.923,1.415),p+Vector3(s*1.94,2.569,0.525),0.086,0.086,WOOD)
	var tilt := Basis(Vector3.RIGHT,0.286)
	for j in 12:
		var col := LIME.lightened(0.045) if j%2 else accent.lightened(0.012)
		var strip := p+Vector3((j-5.5)*0.356,2.708,0.803)
		stone.box(strip,Vector3(0.356,0.034,1.815),col,tilt)
		stone.box(strip+Vector3(0,-0.354,0.855),Vector3(0.355,0.221,0.045),col.darkened(0.115))

func _door(x: float, side: int) -> void:
	_lens_box(Vector3(x, 1.32, 0.33), Vector3(2.10, 2.66, 0.66))
	_lens_box(Vector3(x + 1.452, 1.75, 0.27), Vector3(0.49, 0.69, 0.14))
	stone.box(Vector3(x,1.326,0.259),Vector3(2.1,2.65,0.371),LIME)
	for j in 9:
		wood.box(Vector3(x+0.189*(j-4),1.22,0.49),Vector3(0.183,2.445,0.128),UMBER.lightened(0.041*(j%3)))
	for s in [-1,1]:
		paint.box(Vector3(x,1.236+s*0.773,0.568),Vector3(1.71,0.114,0.036),INK)
	paint.box(Vector3(x+side*0.608,1.125,0.598),Vector3(0.202,0.057,0.089),WOOD)
	stone.box(Vector3(x+1.452,1.75,0.27),Vector3(0.489,0.681,0.137),SHUTTER)
	_sign(str(27+block*4),Vector3(x+1.452,1.75,0.347),0.181,LIME)

# Flush inlays in the same opaque batches as the fittings. Nothing extends
# across the jamb into the free opening. The reverse side faces the alley.
func _jamb_inlay(frame: Transform3D, slug: String, inset: float, width: float, depth: float, number: int) -> void:
	var size := width*0.422
	var up := frame.basis.y
	for side: int in [-1,1]:
		for face: int in [-1,1]:
			var right := frame.basis.x*face
			var normal := frame.basis.z*face
			var p := frame*Vector3(inset*side,1.644,face*(depth*0.5+0.006))
			if slug == Layout.Maps.INFERNO:
				# Forged anchor plates with a single warm brass fixing.
				paint._panel(p,right*size,up*0.063,INK)
				paint._panel(p+normal*0.004,right*0.041,up*0.148,STEEL)
				paint._panel(p+normal*0.008,right*0.042,up*0.042,Color("#d4a762"))
				continue
			var tile := Color("#216b95") if slug == Layout.Maps.MIRAGE else (SHUTTER if number%2 else OXIDE)
			paint._panel(p,right*size,up*0.121,tile)
			var centre := p+normal*0.005
			var u := right*size*0.784
			var v := up*0.118
			paint.face(centre-u,centre-v,centre+u,centre+v,LIME)
			if slug == Layout.Maps.MIRAGE:
				paint._panel(centre+normal*0.003,u*0.693,v*0.693,LIME)
				paint._panel(centre+normal*0.007,u*0.374,v*0.374,tile)
			else:
				for sign_side: int in [-1,1]:
					paint._panel(p+up*0.139*sign_side,right*size,up*0.009,Color("#e4b75f"))

func opening(point: Vector2, axis: Vector2, half_width: float, index: int, materials: Array) -> void:
	position = Layout.lift(point)
	rotation.y = atan2(axis.x,axis.y)
	var hue := Color.hex(FACADES[index % 9])
	if index%3 != 1:
		var radius := half_width-0.125
		_jamb_inlay(Transform3D.IDENTITY,Layout.Maps.DUST,radius*1.1275,radius*0.255,0.74,index)
	else:
		_jamb_inlay(Transform3D.IDENTITY,Layout.Maps.DUST,half_width-0.016,0.322,0.663,index)
	for s in [-1, 1]:
		_lens_box(Vector3(s * (half_width + 0.137), 1.52, 0), Vector3(0.71, 3.04, 0.87))
		if index % 3 != 1:
			_lens_box(Vector3(s * (half_width - 0.20), 2.86, 0), Vector3(0.78, 0.98, 0.75))
	if index%3 != 1:
		# Alpha tags cut limestone for a glazed reveal in the opaque batch.
		_arch(0,0,half_width-0.125,1.959,Color(hue.lightened(0.17), 0.5))
		stone.box(Vector3(0,4.582,0),Vector3(half_width*2.7,0.358,0.831),LIME)
		for s in [-1,1]:
			stone.box(Vector3(s*(half_width+0.236),3.397,0),Vector3(0.767,2.185,0.68),hue)
	else:
		for s in [-1,1]:
			var p := Vector3((half_width-0.016)*s,1.86,0)
			stone.box(p,Vector3(0.322,3.719,0.663),LIME)
			for i in 4:
				stone.box(p+Vector3.UP*(i-1.6)*0.921,Vector3(0.398,0.137,0.689),SHUTTER if i == 2 else hue)
		wood.box(Vector3(0,3.641,0),Vector3(half_width*2.358,0.42,0.739),Color(WOOD.darkened(0.16), 0.5))
		stone.box(Vector3(0,4.23,0),Vector3(half_width*2.476,0.914,0.59),hue)
		_sign("%02d"%(index+1),Vector3(0,4.177,0.337),0.411,OXIDE)
	finish(materials)
