extends "res://scripts/dm_view/arcade.gd"

const Arcade = preload("res://scripts/dm_view/arcade.gd")
const Finishes = preload("res://scripts/dm_view/maps/finishes.gd")
const SAND := Color("#bca585")
const BRICK := Color("#aa5637")
var materials := []

func _sector(groups: Dictionary, centre: Vector2) -> Array:
	# The original quarter fits inside a four-by-four grid of 24 x 18 m
	# sectors. Keep frustum culling local instead of one city-wide mesh.
	var key := Vector2i(floori((centre.x+48.0)/24.0),floori((centre.y+36.0)/18.0))
	if not groups.has(key): groups[key] = [Geo.new(),Geo.new(),Geo.new(),Geo.new()]
	return groups[key]

func _keep_signs(frontage: Arcade) -> void:
	lens_bounds.append_array(frontage.lens_bounds)
	# Once the surfaces are in a sector, only lettering needs its old axes.
	if frontage.get_child_count() > 0:
		add_child(frontage)
	else:
		frontage.free()

func construct(plan: Layout) -> void:
	materials = Finishes.block(plan.map_id)
	var groups := {}
	stone.box(Vector3(0,-0.149,0),Vector3(117,0.298,88),SAND)
	for i in plan.walls.size():
		var wall: Dictionary = plan.walls[i]
		var frontage := Arcade.new()
		frontage.sector = _sector(groups,(wall.a+wall.b)*0.5)
		frontage.stripe(wall,i,materials,plan)
		_keep_signs(frontage)
	for i in plan.paths.size():
		var line: Array = plan.paths[i].duplicate()
		line.reverse()
		# Doors and head-height sight lines use one shared opening plan.
		for gate: Dictionary in plan.portals[i]:
			var portal := Arcade.new()
			portal.sector = _sector(groups,gate.gap)
			portal.opening(gate.gap,gate.axis,gate.width,gate.index,materials)
			_keep_signs(portal)
		# A hanging telephone line and hook between the two inner bends.
		if i not in [3,6,11]:
			var p := Layout.lift(line[1])+Vector3.UP*4.307
			var q := Layout.lift(line[2])+Vector3.UP*4.232
			for r in [p,q]:
				paint.box(r,Vector3(0.109,0.184,0.186),STEEL)
			_wire(p,q,0.59,0.023)
	for parts: Array in groups.values(): _emit(parts,materials)
	groups.clear()
	_interiors(plan)
	_street(plan)
	finish(materials)

func _interiors(plan: Layout) -> void:
	for j in plan.ceilings.size():
		var roof: Rect2 = plan.ceilings[j]
		var centre := Layout.lift(roof.get_center())
		var span := Vector3(roof.size.x+0.415,0.297,roof.size.y+0.415)
		var y := 4.23 if j<2 else 4.431
		stone.box(centre+Vector3.UP*y,span,LIME.darkened(0.175))
		var repeats := maxi(2,floori(span.x/2.257))
		for k in repeats:
			var offset := ((k+0.5)/repeats-0.5)*span.x
			var beam := centre+Vector3(offset,y-0.191,0)
			wood.box(beam,Vector3(0.202,0.266,span.z),Color(UMBER, 0.5))
			if k%3==0:
				_lamp(beam+Vector3.DOWN*0.671)
				paint.bar(beam,beam+Vector3.DOWN*0.63,0.035,0.035,STEEL)
		for side in [-1,1]:
			wood.box(centre+Vector3(0,y-0.225,side*(span.z*0.42)),Vector3(span.x,0.208,0.216),Color(WOOD.darkened(0.26), 0.5))
		var bounce := OmniLight3D.new()
		bounce.omni_range = 9.55
		# Warm workshop, pale gallery, skylight in the covered alleys.
		# Spread the existing pool of light without extending its range.
		bounce.light_color = Color("#ffd199") if j == 0 else (Color("#ffe3bc") if j == 1 else Color("#ffebd4"))
		bounce.omni_attenuation = 0.84 if j < 2 else 0.92
		bounce.light_energy = 1.19 if j < 2 else 1.025
		bounce.light_specular = 0.27
		bounce.shadow_enabled = false
		bounce.position = centre+Vector3.UP*3.13
		bounce.distance_fade_enabled = true
		bounce.distance_fade_begin = 20.0
		add_child(bounce)
	# Out-of-the-way, chipped threshold blocks and entrance cornices.
	for i in plan.zones.size():
		var space: Rect2 = plan.zones[i]
		var p := Layout.lift(space.get_center())
		for j in 17:
			var x := p.x+cos(i+j*7.41)*(space.size.x*0.462)
			var z := p.z+sin(i*j+1.153)*(space.size.y*0.467)
			stone.box(Vector3(x,0.003,z),Vector3(0.071+(j%3)*0.043,0.006,0.043),SAND.darkened(0.32))
		if i in [0,4]: continue
		var nw := Layout.lift(space.position)+Vector3(0.568,4.675,0.658)
		var ne := nw+Vector3.RIGHT*(space.size.x-1.11)
		var se := ne+Vector3.BACK*(space.size.y-1.124)
		var hub := nw.lerp(ne,0.44)+Vector3.BACK*3.14
		_wire(nw,se,0.931,0.023)
		_wire(nw+Vector3.DOWN*0.118,se,1.139,0.015)
		_wire(ne,hub,0.495,0.019)
		if i in [1,3,8]: _sail(ne,hub,OXIDE if i==1 else SHUTTER)

func _lamp(pos: Vector3) -> void:
	var fixture := MeshInstance3D.new()
	fixture.mesh = Finishes.bulb()
	fixture.position = pos
	fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fixture)
	paint.box(pos+Vector3.UP*0.117,Vector3(0.41,0.081,0.422),STEEL)
	paint.box(pos-Vector3.UP*0.111,Vector3(0.316,0.034,0.323),INK)

func _street(plan: Layout) -> void:
	for i in plan.packs.size():
		var p := Layout.lift(plan.packs[i])
		var col := SHUTTER if i%2 else UMBER
		var size := 1.52 if i in plan.tall else 0.944
		if i in plan.tall: _lens_box(p + Vector3.UP * 1.36, Vector3(2.17, 2.72, 2.17))
		_crate(p,size,0.012*i)
		if i in plan.tall:
			_crate(p+Vector3(0.045,size,-0.01),1.191,-0.104)
		else:
			paint.box(p+Vector3.UP*(size+0.031),Vector3(1.022,0.057,0.95),col,Basis(Vector3.UP,i*0.012))
	for pos in [Vector3(-36,0,35.9),Vector3(-43.4,0,-0.61),Vector3(9.66,0,-24.91),Vector3(17,0,-23),Vector3(43,0,-9),Vector3(42,0,15.77),Vector3(18,0,32)]:
		_palm(pos,int(signf(pos.z)))
	for i in [1,3,5,7]:
		var origin := Layout.lift(plan.hubs[i])
		var tone := BRICK if i%3 else SHUTTER
		for j in 12:
			var p := origin+Vector3((j%6-2.5)*1.107,0.003,2.3 if j<6 else -2.3)
			stone.box(p,Vector3(0.891,0.006,0.063),tone.darkened(0.04*(j%3)))
	for zone in [0,1,2,5,6,7]:
		var r: Rect2 = plan.zones[zone]
		var origin := Layout.lift(r.get_center())
		var azimuth := signf(origin.z)
		var x := origin.x+sin(zone)*6.51
		var z := azimuth*43.13
		var height := 9.35+0.826*posmod(zone*3,5)
		var wall := Color.hex(FACADES[zone]).lightened(0.17)
		sky.box(Vector3(x,0.5*height,z),Vector3(5.96,height,4.116),wall)
		sky.box(Vector3(x,height,z),Vector3(6.39,0.196,4.528),LIME)
		sky.loft([[height,1.75,1.75,x,z],[height+0.938,1.71,1.71,x,z],[height+1.513,1.418,1.418,x,z],[height+1.947,0.948,0.948,x,z],[height+2.142,0.258,0.258,x,z]],SHUTTER.lightened(0.17),22)
		for j in 4:
			sky.box(Vector3(x-2.044+j*1.336,height-1.664,z-azimuth*2.066),Vector3(0.641,1.355,0.167),STEEL)

func _sail(a: Vector3,b: Vector3,col: Color) -> void:
	for i in 9:
		var t := (i+0.5)/9.0
		var c := a.lerp(b,t) - Vector3.UP*1.52*t*(1.0-t)
		var tone := col.lightened(0.11) if i%2 else Color("#ecc693")
		var v := (b-a).normalized()*0.26
		var apex := c-Vector3.UP*(0.466+0.083*sin(i))
		stone.face(c-v,c+v,apex+v*0.031,apex-v*0.031,tone)
		stone.face(c+v,c-v,apex-v*0.031,apex+v*0.031,tone)

func _palm(p: Vector3,side: int) -> void:
	var trunk := p + Vector3(0.588,6.17+side*0.56,0.06)
	for j in 24:
		var a := p.lerp(trunk,j/24.0)
		var b := p.lerp(trunk,(j+1.0)/24)
		wood.bar(a,b,0.339-j*0.006,0.328-j*0.005,UMBER_TONE.darkened((j%3)*0.079))
	for i in 14:
		var angle := i*2.4
		var dir := Vector3(cos(angle),0,sin(angle))
		var cross := dir.cross(Vector3.UP)
		var last := trunk
		for j in range(1,8):
			var f := j/7.0
			var top := trunk+dir*f*(2.45+0.782*sin(i))+Vector3.UP*(3.621*f-4.57*f*f+0.84*sin(i*1.56)*f)
			var tint := Color("#687844").darkened((i%3)*0.138)
			wood.bar(last,top,0.046,0.039,tint)
			for s in [-1,1]:
				var w: Vector3 = cross*s*(0.446-0.031*j)
				var drop := Vector3.DOWN*0.268
				wood.face(last,top,top+w+drop,last+w+drop,tint)
				wood.face(last, last+w+drop,top+w+drop,top,tint)
			last = top

const UMBER_TONE := Color("#92613d")
