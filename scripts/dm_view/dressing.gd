extends "res://scripts/dm_view/maps/quarter.gd"

## Dust II • an original hill quarter for the CYBERSHOKE viewport.
## A chalk-white hotel, ochre repair yard, restored western kasbah and
## sunlit tunnel hall. All trim is in static, spatially local batches.
const District = preload("res://scripts/dm_view/maps/dust2.gd")
const Medina = preload("res://scripts/dm_view/maps/medina.gd")
const PEARL := Color("#f0e5ca")
const CHISEL := Color("#dac29a")
const CEDAR := Color("#986039")
const DEEP := Color("#29434b")
const BLUE := Color("#316787")
const OLIVE_LEAF := Color("#6a704b")
const DENIM := Color("#5b8491")
const VERMILION := Color("#ae4027")
const COPPER := Color("#c38949")
const FADED := Color("#e8bf7c")
const DIRECTIONS := [
	"B","CT","A","B / ТОННЕЛИ","MID","A / ШОРТ","T","A / ЛОНГ","LONG"
]
const TAR := Color("#8f897e")
const PLASTER := [
	Color("#c5935f"), Color("#ccb18b"), Color("#e8dbc1"),
	Color("#dabc8c"), Color("#e2cdac"), Color("#dccaa7"),
	Color("#ddba91"), Color("#dfd5be"), Color("#c5ad8a")
]

static func tone(env: Environment, sun: DirectionalLight3D) -> void:
	# Common daylight base; individual skies are picked in maps/world.gd.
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

func _init() -> void:
	paving = Color("#d0b998")
	border = PEARL
	joinery = BLUE
	arch_stone = CHISEL

func _frame(centre: Vector2, normal: Vector2) -> void:
	super._frame(centre,normal)
	_face.origin.y = District.grade(centre)

func _terrain(x: float, z: float, offset: float) -> Vector3:
	return Vector3(x,District.grade(Vector2(x,z))+offset,z)

# Clip the surface to a tiny, fixed grid, including the painted stripes.
# Adjacent pieces share their exact corner heights across every ramp.
func _pave(area: Rect2, tint: Color, lift_m: float) -> void:
	for i in range(1,District.EAST.size()):
		var x := maxf(area.position.x,District.EAST[i-1])
		var xx := minf(area.end.x,District.EAST[i])
		if xx <= x: continue
		for j in range(1,District.SOUTH.size()):
			var z := maxf(area.position.y,District.SOUTH[j-1])
			var zz := minf(area.end.y,District.SOUTH[j])
			if zz <= z: continue
			stone.face(_terrain(x,z,lift_m),_terrain(x,zz,lift_m),
				_terrain(xx,zz,lift_m),_terrain(xx,z,lift_m),tint)

func _foundation() -> void:
	# Opaque alpha tag: use the same staggered flagstones at every elevation.
	_pave(Rect2(-43,-34,86,68),Color(paving,0.82),0.0)
	# An old service road runs up Long. Pale interrupted kerbs, not a maze
	# of raised edges or props for the automatic runners to catch on.
	_pave(Rect2(28.42,-13.0,5.16,25.9),TAR,0.005)
	_pave(Rect2(25.0,12.9,8.52,2.61),TAR,0.005)
	for side: int in [-1,1]:
		var edge := 30.93+side*2.15
		for i in 22:
			_pave(Rect2(edge,-12.97+i*1.17,0.14,1.08),FADED if i%2 else DEEP,0.012)
	for i in 8:
		_pave(Rect2(30.95,-12.1+i*3.1,0.095,1.03),PEARL.darkened(0.13),0.012)
	# The risers at short are inlaid nosings on continuous slopes.
	for i in 6:
		_pave(Rect2(7.13+i*0.52,1.93,0.047,4.14),CHISEL.darkened(0.23),0.008)
		_pave(Rect2(21.42,-12.86+i*0.708,4.15,0.069),CHISEL.darkened(0.21),0.008)

func _square(plot: Rect2, room: int) -> void:
	# Read very different surfaces at ground level, without adding a
	# lane divider. Lay drains and repairs on the exact tessellated slope.
	match room:
		1:
			_drain_run(Vector2(-4.85,-19.86),6.82,false)
		3:
			_drain_run(Vector2(-26.94,1.52),6.71,true)
		4:
			_drain_run(Vector2(-5.3,1.83),7.68,false)
		6:
			for j in 7:
				var patch := Rect2(-7.90+1.096*j,24.13+0.092*posmod(j*3,4),1.042,0.285)
				_pave(patch,CHISEL.darkened(0.106+0.035*float(j%3)),0.009)
	# Gates live in the nearest block so that the two far pairs cull with it.
	var gate := -1
	match room:
		4:
			gate = 0
			Medina.new(self).skyline()
		1: gate = 1
		8: gate = 2
	if gate >= 0:
		_double_gate(District.DOORS[gate])
		Medina.new(self).gate_tile(District.DOORS[gate])
	# Inlaid risers follow the same grade as route sampling. No raised
	# step is placed in the narrow corridor or at a spawn socket.
	if room == 0:
		for i in 12:
			_pave(Rect2(-18.78+i*0.762,-25.28,0.053,3.456),CHISEL.darkened(0.271),0.009)
	if room == 5:
		for i in 6:
			_pave(Rect2(7.13+i*0.514,-13.68,0.059,3.562),CHISEL.darkened(0.237),0.009)
	if room not in [0,2]: return
	var centre := plot.get_center()
	var p := _terrain(centre.x,centre.y,0.012)
	var dye := VERMILION if room == 2 else BLUE
	for side: int in [-1,1]:
		for i in 6:
			var offset := (i-2.5)*1.01
			stone._panel(p+Vector3(offset,0,side*3.07),Vector3.BACK*0.067,Vector3.RIGHT*0.462,dye)
			stone._panel(p+Vector3(side*3.07,0,offset),Vector3.BACK*0.462,Vector3.RIGHT*0.067,dye)
	# A scuffed circle around the survey mark.
	for i in 28:
		var yaw := Basis(Vector3.UP,TAU*i/28.0)
		var arc := yaw*Vector3(0,0,1.73)
		stone._panel(p+arc,yaw.z*0.088,yaw.x*0.186,dye.lightened(0.04*(i%3)))
	for s: float in [-0.73,0.73]:
		var turn := Basis(Vector3.UP,s)
		stone._panel(p,turn.z*1.14,turn.x*0.107,dye)

func _drain_run(start: Vector2, length: float, north_south: bool) -> void:
	var extent := Vector2(0.36,length) if north_south else Vector2(length,0.36)
	_pave(Rect2(start,extent),TAR.darkened(0.22),0.007)
	var count := maxi(2,floori(length/0.53))
	for j in count:
		if j%4 == 1: continue
		var distance := (j+0.23)*length/count
		var step := Vector2(0.021,distance) if north_south else Vector2(distance,0.021)
		var bar_size := Vector2(0.318,0.049) if north_south else Vector2(0.049,0.318)
		_pave(Rect2(start+step,bar_size),CHISEL.darkened(0.29),0.011)

func _roofed(plan: Layout) -> void:
	for roof: Rect2 in plan.ceilings:
		var high := maxf(plan.elevation(roof.position),plan.elevation(roof.end))
		high = maxf(high,plan.elevation(Vector2(roof.position.x,roof.end.y)))
		high = maxf(high,plan.elevation(Vector2(roof.end.x,roof.position.y)))
		var p := Layout.lift(roof.get_center()) + Vector3.UP*(high+4.85)
		var span := Vector3(roof.size.x,0.252,roof.size.y)
		stone.box(p,span,CHISEL)
		_lens_box(p+Vector3.DOWN*0.18,Vector3(span.x,0.66,span.z))
		var across := span.x>=span.z
		var length := maxf(span.x,span.z)
		var width := minf(span.x,span.z)
		var count := maxi(2,roundi(length/1.53))
		for j in count:
			var along := ((j+0.5)/count-0.5)*length
			var bar_p := p + Vector3(along if across else 0.0,-0.233,0.0 if across else along)
			var extent := Vector3(0.152,0.218,width) if across else Vector3(width,0.218,0.152)
			wood.box(bar_p,extent,Color(UMBER,0.5))
	Medina.new(self).skylight()
	# Three pools of indirect light; no new shadow maps. Leave the six-
	# metre opening in the roof unobstructed apart from its cross braces.
	for x in [-27.77,-26.44,-24.12,-22.25]:
		wood.box(Vector3(x,5.187,3.5),Vector3(0.13,0.165,3.43),CEDAR)
	for ground: Vector2 in [Vector2(-25,7.5),Vector2(-14,1.7),Vector2(-27,-8)]:
		var top := plan.surface(ground)+Vector3.UP*4.68
		paint.bar(top,top+Vector3.DOWN*0.89,0.032,0.032,IRON)
		_lamp(top+Vector3.DOWN*0.94)
		var light := OmniLight3D.new()
		light.omni_range = 9.24
		light.omni_attenuation = 0.82
		light.light_energy = 1.16
		light.light_color = Color("#ffe4bb")
		light.light_specular = 0.17
		light.shadow_enabled = false
		light.position = top+Vector3.DOWN*1.24
		light.distance_fade_enabled = true
		light.distance_fade_begin = 20
		add_child(light)

# At a plaza mouth, use precisely the jamb profile in Layout._jambs.
# Keep the approach to each of the three main double doors unobscured.
# Keep the masonry courses and arch spring level while the paving drops
# under one post. Only ground the underside of its first stone course.
func _footing_drop(x: float, width: float, depth: float) -> float:
	var lowest := _face.origin.y
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var corner := Vector3(x+side*width*0.5,0.0,end*depth*0.5)
			lowest = minf(lowest,District.grade(Layout.ground(_face*corner)))
	var drop := _face.origin.y-lowest
	return drop+0.012 if drop>0.0001 else 0.0

func _gateway(gate: Dictionary, destination: int, _plan: Layout) -> void:
	_frame(gate.gap,gate.axis)
	var half: float = gate.width
	var rounded: bool = int(gate.index)%3 != 1
	var radius := half-0.125
	var width := radius*0.255 if rounded else 0.322
	var inset := radius+width*0.5 if rounded else half-0.016
	var depth := 0.74 if rounded else 0.663
	var tunnel: bool = destination==3 or (gate.gap.x < -18.9 and absf(gate.gap.y-4.0)<=6.1)
	if gate.gap.is_equal_approx(Vector2(7,-20)): tunnel = true
	var crossing := false
	for aperture: Vector2 in District.CUTS:
		if gate.gap.is_equal_approx(aperture):
			crossing = true
			break
	var spring := 2.10 if tunnel else 2.51
	var high := 3.78 if tunnel and not rounded else spring
	if crossing: high = 2.941
	for side: int in [-1,1]:
		var p := Vector3(side*inset,high*0.5,0)
		_clearance(p,Vector3(width,high,depth))
		var count := 8 if high>3.0 else 5
		var base_drop := _footing_drop(p.x,width,depth)
		for i in count:
			var drop := base_drop if i==0 else 0.0
			var course := Vector3(p.x,(i+0.5)*high/count-drop*0.5,0)
			_box(stone,course,Vector3(width,high/count-0.007+drop,depth),CHISEL.darkened(0.025*(i%3)))
		_box(stone,Vector3(p.x,high-0.076,0),Vector3(width,0.152,depth+0.02),PEARL)
		_box(stone,Vector3(p.x,high-0.19,0),Vector3(width,0.06,depth+0.023),BLUE if tunnel else CEDAR)
	if tunnel:
		if rounded:
			_vault(radius,width,spring)
		else:
			_box(wood,Vector3(0,3.8,0),Vector3(half*2+0.32,0.371,0.722),UMBER)
			_box(stone,Vector3(0,4.36,0),Vector3(half*2+0.32,0.76,0.661),CHISEL)
			_clearance(Vector3(0,4.11,0),Vector3(half*2+0.32,1.08,0.75))
	if crossing:
		Medina.new(self).portal(gate.gap,half)
		return
	# One real destination per arch. Keep the signs on the outgoing
	# pilaster, not in the gap or above an inaccessible plaster recess.
	var nameplate: String = DIRECTIONS[destination]
	var sign_width := clampf(0.47+0.128*nameplate.length(),0.70,2.19)
	var centre := Vector3(inset+sign_width*0.43,1.97,depth*0.5+0.029)
	var colour := BLUE if destination in [0,3] else (VERMILION if destination in [2,5,7,8] else DEEP)
	_box(paint,centre,Vector3(sign_width,0.575,0.052),PEARL)
	_box(paint,centre+Vector3.BACK*0.033,Vector3(sign_width-0.067,0.511,0.026),colour)
	var print_at := centre+Vector3.BACK*0.059
	if nameplate.length() <= 4:
		var letter := minf(0.398,sign_width/maxf(1.0,0.95*nameplate.length()))
		Medina.new(self).badge(nameplate,print_at,letter,PEARL)
	else:
		_letters(nameplate,print_at,minf(0.181,sign_width/(0.85*nameplate.length())),PEARL)

func _double_gate(door: Array) -> void:
	var half: float = District.LANES[door[0]][2]
	var normal: Vector2 = door[2]
	var centre: Vector2 = door[1]
	var trim := BLUE if door[0]==3 else CEDAR
	_frame(centre,normal)
	var spring := 2.67
	var radius := half-0.025
	var width := radius*0.255
	for side: int in [-1,1]:
		var x := side*(radius+width*0.5)
		var base_drop := _footing_drop(x,width,0.74)
		for j in 7:
			var drop := base_drop if j==0 else 0.0
			_box(stone,Vector3(x,(j+0.5)*spring/7-drop*0.5,0),Vector3(width,spring/7-0.006+drop,0.74),CHISEL.darkened(0.04*(j%3)))
		_box(stone,Vector3(x,spring,0),Vector3(width+0.068,0.19,0.821),PEARL)
		_box(stone,Vector3(x,spring-0.155,0),Vector3(width+0.027,0.061,0.796),trim)
	_vault(radius,width,spring)
	# Spandrels behind the arch on both sides. No visual wall inside it.
	var top := spring+radius+width+0.108
	for j in 15:
		var a := PI*j/15.0
		var b := PI*(j+1)/15.0
		var p := Vector3(cos(a)*(radius+width),spring+sin(a)*(radius+width),0.272)
		var q := Vector3(cos(b)*(radius+width),spring+sin(b)*(radius+width),0.272)
		var u := Vector3(p.x,top,p.z)
		var v := Vector3(q.x,top,q.z)
		_panel(q,p,u,v,PLASTER[1])
		var back := Vector3.FORWARD*0.544
		_panel(p+back,q+back,v+back,u+back,PLASTER[1])
	_box(stone,Vector3(0,top,0),Vector3((radius+width)*2+0.32,0.238,0.88),PEARL)
	_box(wood,Vector3(0,top+0.172,0),Vector3((radius+width)*2+0.12,0.121,0.66),trim)
	for j in 7:
		_box(stone,Vector3((j-3)*0.82,top+0.408,0),Vector3(0.40,0.368,0.54),CHISEL)
	for side: int in [-1,1]:
		var base := District.leaf_centre(door,side)
		_frame(base,normal)
		_clearance(Vector3(0,1.71,0),Vector3(District.LEAF.x,3.42,District.LEAF.y))
		_leaf(side,trim)

# Two partially open, iron-strapped timber leaves. The local swing and
# fasteners fit within the same 0.61 x 1.92 m box used by the walk graph.
func _leaf(side: int, dye: Color) -> void:
	var turn := Basis(Vector3.UP,side*0.158)
	var grain := CEDAR.lerp(dye,0.172)
	for j in 9:
		var z := (j-4)*0.204
		var height := 3.08+0.278*sqrt(maxf(0.0,1.0-z*z))
		var p := turn*Vector3(0,height*0.5-0.07,z)
		_box(wood,p,Vector3(0.126,height,0.198),grain.darkened(0.036*posmod(j*7,4)),turn)
	for s: int in [-1,1]:
		for y: float in [0.39,1.49,2.77]:
			_box(paint,turn*Vector3(s*0.084,y,0),Vector3(0.045,0.119,1.817),IRON,turn)
			for j in 5:
				_box(paint,turn*Vector3(s*0.114,y,(j-2)*0.376),Vector3(0.024,0.042,0.042),GILT,turn)
		var anchor := Vector3(s*0.104,1.29,0.55)
		_box(paint,turn*anchor,Vector3(0.055,0.263,0.198),IRON,turn)
		for j in 10:
			var a := TAU*j/10.0
			var b := TAU*(j+1)/10.0
			var home := anchor+Vector3(s*0.052,-0.085,0)
			_bar(paint,turn*(home+Vector3(0,cos(a),sin(a))*0.115),
				turn*(home+Vector3(0,cos(b),sin(b))*0.115),0.026,0.03,COPPER)

func _front(section: Dictionary, room: int, index: int) -> void:
	var a: Vector2 = section.a
	var b: Vector2 = section.b
	var n: Vector2 = section.inward
	var span := a.distance_to(b)
	var mid := (a+b)*0.5
	_frame(mid,n)
	# Foundations extend under the entire change of grade on long faces.
	_clearance(Vector3(0,1.71,-0.072),Vector3(span,5.25,0.632))
	var western := room==0 or (room<0 and mid.x < -18.8)
	var inside := room==3 or (room<0 and mid.x < -9.1 and mid.y >= -13.1 and mid.y < 5.9)
	var hotel := room==2 and n.y>0.95 and span>11.0
	var fortress := room==0 and n.y>0.95 and span>11.0
	var depot := room==7 and n.x < -0.95 and span>8.0
	var east_wing := room==2 and n.x < -0.95 and span>11.0
	var citadel := room==0 and n.x>0.95 and span>11.0
	var station := (room==1 and n.y>0.95) or (room==6 and n.y < -0.95)
	var parapet := room==5 and n.x>0.95 and span>7.5
	# The continuous west frontage of the elbow is a single wall.
	# Its south face is split between two floor rectangles.
	var workshop := room<0 and n.x>0.95 and is_equal_approx(mid.x,19.01) and mid.y>0.0 and mid.y<5.85
	var tint: Color = PLASTER[room] if room>=0 else (PLASTER[0] if western else PLASTER[4])
	# Whitewash through the middle and east, warmer earthen walls in
	# the kasbah. Keep the two regions distinct behind moving silhouettes.
	if not inside and not western:
		var wash := 0.44 if room in [2,4,5,7,8] or (room<0 and mid.x>=0.0) else 0.164
		tint = tint.lerp(Medina.CHALK,wash)
	tint = tint.darkened(0.019*posmod(index*7,4))
	var height := 5.6+0.407*posmod(index*5,4)
	if inside: height = 5.33
	if hotel: height = 9.91
	if fortress: height = 7.72
	if east_wing: height = 8.44
	if citadel: height = 6.51
	if station: height = 6.77
	if parapet: height = 3.42
	_box(stone,Vector3(0,(height-1.42)*0.5,-0.231),Vector3(span+0.014,height+1.42,0.462),tint)
	_box(stone,Vector3(0,-0.38,0.014),Vector3(span,2.1,0.043),tint.darkened(0.135))
	_box(stone,Vector3(0,0.731,0.036),Vector3(span,0.122,0.081),PEARL.darkened(0.058))
	_box(stone,Vector3(0,height-0.174,-0.162),Vector3(span+0.057,0.22,0.717),PEARL)
	_box(stone,Vector3(0,height-0.411,-0.133),Vector3(span,0.071,0.567),tint.darkened(0.258))
	if span < 1.33: return
	var facade := Medina.new(self)
	var parts := ceili(span*1.12)
	for i in parts:
		var x := span*((i+0.5)/parts-0.5)
		var chip := 0.117 + 0.071*posmod(5*i+index,4)
		var y := 0.914 + 0.146*posmod(i*13+index,12)
		facade.flake(x,y,chip,i+index,tint.darkened(0.063+0.034*(i%3)))
	if western and not inside:
		var blocks := ceili(span/1.26)
		for j in blocks:
			var x := span*((j+0.5)/blocks-0.5)
			_box(stone,Vector3(x,height+0.24,-0.211),Vector3(0.63,0.62,0.462),tint)
			_box(stone,Vector3(x,height+0.574,-0.211),Vector3(0.7,0.084,0.539),CHISEL)
	if east_wing:
		facade.hotel_wing(span,height)
		return
	if citadel:
		facade.citadel(span,height)
		return
	if station and span >= 14.0:
		facade.junction(span,height,room==6)
		return
	if room==4 and n.y>0.95 and span>3.9:
		facade.mid_wall(mid.x>0.0,height)
		return
	if parapet:
		facade.parapet(span,height)
		return
	if workshop and span>4.9:
		facade.repair_shop(span)
		return
	if inside:
		_arcade(span,index)
		return
	if hotel:
		_hotel(span)
		return
	if fortress:
		_kasbah(span)
		return
	if depot:
		_garage(span)
		return
	if span<2.77: return
	var trim := OLIVE_LEAF if western else (BLUE if (index%3) else DENIM)
	var count := maxi(1,floori(span/2.664))
	var grilles := room<0 and not western
	for i in count:
		var x := span*((i+0.5)/count-0.5)
		if grilles:
			facade.grille(x,height-1.786,trim)
		else:
			_louvre(x,height-1.786,trim,room>=0)
	if span >= 4.3:
		if room>=0:
			_shuttered_shop(0,trim)
		else:
			_service_box(span*0.214,trim)
	if room>=0 and span>6.9:
		var edge := span*0.365
		if room == 1:
			_enamel("CT",edge,2.05,1.406,0.876,DEEP)
		elif room == 4:
			_enamel("M",edge,1.96,1.02,0.87,BLUE)
		elif room == 6 or room == 8:
			_canopy(0,3.98,VERMILION if room==6 else BLUE)
		else:
			_service_box(-edge,trim)
	if span>5.6 and index%3==0:
		# Antenna and enamel header tank stay beyond the wall.
		var mast := Vector3(-span*0.173,height+0.85,-0.299)
		_box(sky,mast,Vector3(0.054,2.1,0.068),IRON)
		for i in 4:
			_box(sky,mast+Vector3(0,0.87-i*0.217,0),Vector3(0.88+i*0.219,0.039,0.04),IRON)
		_box(sky,Vector3(span*0.25,height+0.45,-0.73),Vector3(0.81,0.991,0.775),DENIM)
		_box(sky,Vector3(span*0.25,height+0.954,-0.73),Vector3(0.907,0.084,0.838),DEEP)

func _louvre(x: float, y: float, tint: Color, sill: bool) -> void:
	var p := Vector3(x,y,0.064)
	_box(stone,p,Vector3(1.197,1.542,0.151),PEARL)
	_box(paint,p+Vector3.BACK*0.088,Vector3(0.934,1.309,0.044),Color(DEEP,0.5))
	for side: int in [-1,1]:
		var edge := p+Vector3(side*0.408,0,0.139)
		_box(wood,edge,Vector3(0.317,1.421,0.068),tint.darkened(0.173))
		for j in 7:
			_box(wood,edge+Vector3(0,0.168*(j-3),0.053),Vector3(0.276,0.109,0.04),tint,Basis(Vector3.RIGHT,-0.48))
	_box(wood,p+Vector3(0,0.109,0.121),Vector3(0.491,0.048,0.046),PEARL)
	if sill:
		_box(stone,p+Vector3(0,-0.795,0.096),Vector3(1.348,0.094,0.389),PEARL)

func _shuttered_shop(x: float, colour: Color) -> void:
	var p := Vector3(x,1.259,0.083)
	_box(stone,p,Vector3(3.127,2.515,0.154),PEARL)
	_box(paint,p+Vector3.BACK*0.121,Vector3(2.84,2.347,0.118),colour.darkened(0.33))
	for j in 14:
		var slat := Vector3(0,(j-6.5)*0.163,0.203)
		_box(paint,p+slat,Vector3(2.766,0.145,0.062),colour.lightened(0.016*posmod(j*7,4)))
	for s: int in [-1,1]:
		_box(paint,p+Vector3(1.284*s,0,0.247),Vector3(0.053,2.317,0.031),STEEL)
	_box(paint,p+Vector3(0,-0.721,0.265),Vector3(0.419,0.066,0.089),IRON)

func _service_box(x: float, shade: Color) -> void:
	var p := Vector3(x,2.48,0.158)
	_box(paint,p,Vector3(0.884,0.617,0.262),CHISEL)
	for j in 5:
		_box(paint,p+Vector3(-0.15,(j-2)*0.077,0.144),Vector3(0.477,0.033,0.042),shade)
	_box(paint,p+Vector3(0.264,0,0.135),Vector3(0.21,0.367,0.041),DEEP)
	_box(paint,p+Vector3(0,-0.608,-0.033),Vector3(0.07,0.604,0.087),IRON)

func _enamel(word: String, x: float, y: float, width: float, height: float, colour: Color) -> void:
	var base := Vector3(x,y,0.171)
	_box(paint,base,Vector3(width,height,0.11),PEARL)
	_box(paint,base+Vector3.BACK*0.064,Vector3(width-0.1,height-0.107,0.038),colour)
	_letters(word,base+Vector3.BACK*0.104,minf(height*0.627,width*0.969/maxi(1,word.length())),PEARL)

func _canopy(x: float, span: float, colour: Color) -> void:
	var base := Vector3(x,3.028,0.842)
	_clearance(base,Vector3(span,0.91,1.637))
	var count := maxi(6,roundi(span/0.398))
	for i in count:
		var p := base+Vector3(span*((i+0.5)/count-0.5),0,0)
		var cloth := Color(PEARL if i%2 else colour,0.24)
		_box(wood,p,Vector3(span/count,0.048,1.656),cloth,Basis(Vector3.RIGHT,0.32))
		_box(wood,p+Vector3(0,-0.36,0.789),Vector3(span/count,0.211,0.043),cloth)
	for side: int in [-1,1]:
		var foot := Vector3(side*span*0.428,-0.18,-0.734)
		_bar(paint,base+foot,base+foot+Vector3(0,-0.123,1.477),0.06,0.05,IRON)

func _arcade(span: float, index: int) -> void:
	_box(wood,Vector3(0,3.336,0.134),Vector3(span,0.24,0.206),Color(UMBER,0.5))
	var count := maxi(1,floori(span/2.71))
	for i in count:
		var x := span*((i+0.5)/count-0.5)
		_box(stone,Vector3(x,1.55,0.108),Vector3(0.276,3.1,0.209),CHISEL)
		_box(stone,Vector3(x,3.094,0.119),Vector3(0.487,0.243,0.364),PEARL)
		_bar(wood,Vector3(x,3.191,0.173),Vector3(x,4.489,1.119),0.135,0.166,UMBER)
		_clearance(Vector3(x,3.881,0.656),Vector3(0.224,1.465,1.106))
		if i%2 != index%2: continue
		var p := Vector3(x,2.673,0.245)
		_box(paint,p,Vector3(0.32,0.472,0.185),DEEP)
		_box(paint,p+Vector3.BACK*0.097,Vector3(0.239,0.351,0.066),Color("#ffe3b32d"))

# The two sites have deliberately different silhouettes and materials.
# The hotel has a breezeway and louvred blue balconies; opposite it the
# restoration scaffold is confined to the upper storey of the kasbah.
func _hotel(span: float) -> void:
	for row in 2:
		var y := 4.641+row*2.68
		for j in 6:
			var x := span*((j+0.5)/6.0-0.5)
			_louvre(x,y,BLUE,false)
			var floor_p := Vector3(x,y-0.852,0.539)
			_box(stone,floor_p,Vector3(2.284,0.172,1.129),PEARL)
			_clearance(floor_p+Vector3.UP*0.42,Vector3(2.285,1.127,1.17))
			for s: int in [-1,1]:
				_box(paint,floor_p+Vector3(s*1.024,0.513,0),Vector3(0.06,0.928,1.074),BLUE)
			for k in 10:
				_box(paint,floor_p+Vector3((k-4.5)*0.215,0.515,0.487),Vector3(0.037,0.907,0.056),BLUE)
			_box(wood,floor_p+Vector3(0,0.942,0.461),Vector3(2.179,0.099,0.127),CEDAR)
	_box(stone,Vector3(0,10.629,-0.757),Vector3(9.705,1.586,1.591),PEARL)
	_enamel("HÔTEL  SIRAJ",0,10.625,8.36,1.396,BLUE)
	# Ceramic sun emblem; no imported decals, lettering or signs.
	var halo := Vector3(0,11.548,-0.638)
	for j in 13:
		var roll := Basis(Vector3.BACK,PI*j/12.0)
		_box(paint,halo+roll.x*0.861,Vector3(0.648,0.133,0.137),COPPER,roll)
	for s: int in [-1,1]:
		_shuttered_shop(s*5.32,BLUE)
		_canopy(s*5.32,4.267,DENIM)
	_enamel("A",0,1.917,2.1,2.16,VERMILION)
	_box(stone,Vector3(0,0.438,0.077),Vector3(3.42,0.877,0.102),CHISEL)

func _kasbah(span: float) -> void:
	_enamel("B",span*0.27,1.911,2.144,2.251,BLUE)
	_enamel("KASBAH",span*0.27,3.535,3.11,0.751,DEEP)
	for i in 4:
		var x := -6.593+i*2.419
		_box(wood,Vector3(x,3.754,0.243),Vector3(0.131,7.521,0.143),CEDAR)
		for y: float in [1.357,3.124,5.384,7.046]:
			_box(paint,Vector3(x,y,0.249),Vector3(0.171,0.095,0.204),IRON)
	for i in 3:
		var x := -6.593+i*2.419
		_bar(wood,Vector3(x,3.321,0.297),Vector3(x+2.419,5.394,0.297),0.103,0.111,CEDAR)
	for y: float in [3.15,5.435]:
		_box(wood,Vector3(-3.014,y,0.56),Vector3(8.145,0.179,1.038),Color(CEDAR,0.5))
		_clearance(Vector3(-3.014,y,0.56),Vector3(8.145,0.203,1.13))
		for s: int in [-1,1]:
			_box(wood,Vector3(-3.014,y+0.679+s*0.237,0.977),Vector3(7.409,0.079,0.086),Color(UMBER,0.5))
	var sheet := Vector3(-3.398,4.486,1.039)
	_box(wood,sheet,Vector3(3.616,1.97,0.048),Color(DENIM,0.24))
	_clearance(sheet,Vector3(3.643,1.973,0.144))
	for j in 8:
		_box(wood,sheet+Vector3((j-3.5)*0.43,0,0.031),Vector3(0.085,1.916,0.064),Color(BLUE,0.24))
	for j in 4:
		var x := 1.94+j*1.476
		_box(stone,Vector3(x,5.382,0.088),Vector3(0.774,1.587,0.178),CHISEL)
		_box(wood,Vector3(x,5.382,0.187),Vector3(0.316,1.113,0.053),DEEP)

func _garage(span: float) -> void:
	_shuttered_shop(-span*0.219,BLUE)
	_shuttered_shop(span*0.219,DEEP)
	_enamel("GARAGE  24",0,3.128,6.382,1.005,VERMILION)
	_box(wood,Vector3(0,3.875,0.627),Vector3(span,0.184,1.416),Color(PEARL,0.5))
	_clearance(Vector3(0,3.875,0.627),Vector3(span,0.197,1.456))
	for i in 8:
		var x := (i-3.5)*1.266
		_box(paint,Vector3(x,4.714,0.101),Vector3(1.201,1.023,0.134),Color(DENIM,0.529))
		_box(wood,Vector3(x,4.73,0.176),Vector3(1.247,0.055,0.09),PEARL)

func _cargo(index: int, foot: Vector3, tall: bool) -> void:
	# One continuous dented chassis per adjacent pair. Quarter.construct
	# still registers BOTH individual low bounds for the orbit camera.
	if index == District.CAR_B or index == District.CAR_LONG:
		var long_side := index == District.CAR_LONG
		var other: Vector2 = District.PACKS[District.CAR_LONG_END if long_side else District.CAR_B_END]
		Medina.new(self).compact(foot,_terrain(other.x,other.y,0.0),long_side)
		return
	if index == District.CAR_B_END or index == District.CAR_LONG_END: return
	if not tall and index in [4,7,8,11]:
		Medina.new(self).drums(foot,BLUE if index in [4,8] else VERMILION)
		return
	# Leave all trim within the nav footprint. The two-pallet stack ends
	# at exactly 2.45 m; a single low case stays below a metre.
	var levels := 2 if tall else 1
	var height := 1.225 if tall else 1.0
	for tier in levels:
		var p := foot+Vector3.UP*(tier+0.5)*height
		if index in [3,6,10,12,16,18,19,21]:
			var shade := BLUE if index%3 else DENIM
			paint.box(p,Vector3(1.557,height-0.047,1.557),shade.darkened(0.187))
			for side in 4:
				var yaw := Basis(Vector3.UP,PI*0.5*side)
				for rib in 6:
					var centre := p+yaw*Vector3(0.241*(rib-2.5),0,0.79)
					paint.box(centre,Vector3(0.155,height-0.143,0.094),shade,yaw)
				for s: int in [-1,1]:
					paint.box(p+yaw*Vector3(0.782*s,0,0.788),Vector3(0.11,height,0.114),DEEP,yaw)
					paint.box(p+yaw*Vector3(0,(height*0.5-0.043)*s,0.8),Vector3(1.61,0.082,0.089),shade,yaw)
		else:
			var dye := CEDAR.lightened(0.044*((index+tier)%4))
			var tied := index in [1,4,7,9,13,14,20]
			var wrap := Color(OLIVE_LEAF if index%2 else CHISEL,0.23)
			wood.box(p,Vector3(1.558,height-0.091,1.558),wrap if tied else dye.darkened(0.13))
			for side in 4:
				var yaw := Basis(Vector3.UP,PI*0.5*side)
				for s: int in [-1,1]:
					var support := p+yaw*Vector3(s*(0.43 if tied else 0.717),0,0.784)
					wood.box(support,Vector3(0.108,height-0.071,0.079),UMBER if tied else dye,yaw)
					var lip := p+yaw*Vector3(0,s*(height*0.5-0.049),0.788)
					wood.box(lip,Vector3(1.624,0.098,0.094),Color(dye,0.5),yaw)
				if not tied:
					var left := p+yaw*Vector3(-0.664,-height*0.384,0.798)
					var right := p+yaw*Vector3(0.664,height*0.384,0.798)
					wood.bar(left,right,0.09,0.063,dye.lightened(0.092))
				paint.box(p+yaw*Vector3(0.411,0.168,0.842),Vector3(0.196,0.092,0.018),FADED,yaw)

func _landmarks(_plan: Layout) -> void:
	# Everything below lives behind the street line or above the roofs.
	# In particular the access under the terrace is never blocked by a prop.
	_watchtower(Vector3(-34.2,0,-29.3),10.32,false)
	_watchtower(Vector3(-21.7,0,-29.3),12.73,true)
	_watchtower(Vector3(-36.4,0,4.1),9.35,true)
	_watchtower(Vector3(8.1,0,31.0),9.07,false)
	_palm(Vector3(-33.8,0,9.87),1)
	_palm(Vector3(-13.3,0,15.87),1)
	_palm(Vector3(20.8,0,18.42),1)
	_palm(Vector3(24.4,0,8.52),-1)
	_palm(Vector3(37.8,0,-12.1),1)
	for index in 6:
		var x := -35.6+index*13.97
		var h := 6.87+1.246*posmod(index*7,4)
		var mid := Vector3(x,0.5*h,-32.04)
		sky.box(mid,Vector3(10.73,h,4.46),PLASTER[index])
		sky.box(mid+Vector3.UP*h*0.5,Vector3(10.92,0.25,4.73),PEARL)
		for i in 5:
			sky.box(mid+Vector3((i-2)*1.889,h*0.5-1.42,2.236),Vector3(0.785,1.303,0.115),DEEP)
	for line: Array in [
		[Vector3(-8.99,5.23,1.0),Vector3(6,5.879,7.38)],
		[Vector3(26.0,6.071,3.0),Vector3(36.0,6.713,6.11)],
		[Vector3(-7.117,5.87,28.0),Vector3(5.96,6.237,17.1)],
		[Vector3(18,6.302,-2.62),Vector3(21.3,6.048,-11.2)]
	]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		_wire(a,b,0.67,0.024)
		_wire(a+Vector3.UP*0.19,b+Vector3.UP*0.19,0.86,0.017)

func _watchtower(base: Vector3, height: float, dome: bool) -> void:
	var p := base+Vector3.UP*height
	sky.box(base+Vector3.UP*height*0.5,Vector3(3.57,height,3.56),PLASTER[0])
	sky.box(p-Vector3.UP*2.31,Vector3(3.73,0.22,3.74),PEARL)
	sky.box(p,Vector3(3.884,0.229,3.889),CHISEL)
	for side in 4:
		var turn := Basis(Vector3.UP,side*PI*0.5)
		for j in 3:
			var slot := p+turn*Vector3((j-1)*0.934,-1.147,1.789)
			sky.box(slot,Vector3(0.482,1.416,0.071),DEEP,turn)
			sky.box(slot+Vector3.UP*0.758,Vector3(0.632,0.11,0.216),PEARL,turn)
			if not dome:
				sky.box(p+turn*Vector3((j-1)*1.249,0.462,1.602),Vector3(0.714,0.784,0.51),CHISEL,turn)
	if not dome: return
	sky.loft([[p.y+0.11,1.537,1.537,p.x,p.z],[p.y+0.35,1.527,1.527,p.x,p.z],
		[p.y+0.751,1.374,1.374,p.x,p.z],[p.y+1.23,0.933,0.933,p.x,p.z],
		[p.y+1.62,0.327,0.327,p.x,p.z],[p.y+1.78,0.098,0.098,p.x,p.z]],BLUE,22)
	sky.box(p+Vector3.UP*1.989,Vector3(0.072,0.613,0.073),COPPER)
