extends "res://scripts/dm_view/maps/mirage_atelier.gd"

## Painted lime in the sun, blue mineral wash in the low court,
## timber galleries and cloth to distinguish the three levels.
const PLASTERS := [
	Color("#e3be95"), Color("#efdab9"), Color("#dbad88"),
	Color("#e0cba6"), Color("#e6cca6"), Color("#d79773"),
	Color("#9bbdc9"), Color("#e7bd8e"), Color("#f0d7b4")
]
const LATTICE := [JADE,DYE,AZURE,JADE,AZURE,DATE,AZURE,DYE,NIGHT]

func _init() -> void:
	paving = Color("#d5be9e")
	border = Color("#ebd4b0")
	joinery = AZURE
	arch_stone = Color("#e3c292")

func _facade(span: float, room: int, index: int) -> void:
	var local := room
	if room < 0:
		# Two faces in one alley should inherit the same block colour.
		# Index still staggers paint wear and ornaments, not whole facades.
		var at := Layout.ground(_face.origin)
		var best := INF
		for i in District.HUBS.size():
			var distance := at.distance_squared_to(District.HUBS[i])
			if distance < best:
				best = distance
				local = i
	var interior := room in [1,3,8]
	var great_door := room == 7 and span > 10.0 and _face.basis.z.z < -0.99
	var tone: Color = PLASTERS[local]
	if room < 0: tone = tone.lerp(PALE,0.38)
	if room == 4 and _face.basis.z.z < -0.99: tone = BLUE_WASH
	var trim: Color = LATTICE[local]
	var h := 5.22 if interior else 5.04+0.57*posmod(index+local,4)
	if great_door: h = 7.12
	elif room >= 0 and not interior and span >= 4.4: h = maxf(h,6.17)
	_box(stone,Vector3(0,h*0.5,-0.226),Vector3(span+0.016,h,0.452),tone)
	_box(stone,Vector3(0,0.306,0.021),Vector3(span,0.61,0.055),tone.darkened(0.135))
	_box(stone,Vector3(0,0.652,0.036),Vector3(span,0.089,0.101),PALE)
	_box(stone,Vector3(0,h-0.18,-0.141),Vector3(span+0.043,0.18,0.65),PALE)
	if room >= 0:
		_box(stone,Vector3(0,h-0.394,-0.072),Vector3(span+0.025,0.115,0.357),trim)
	if span < 1.15: return
	if interior:
		var count := maxi(2,floori(span/0.55))
		for j in count:
			var x := span*((j+0.5)/count-0.5)
			var col: Color = trim if j%2 == 0 else PALE
			_box(stone,Vector3(x,0.366,0.06),Vector3(0.194,0.194,0.023),col,Basis(Vector3.BACK,PI*0.25))
	if span < 2.6: return
	var edge := span*0.5-0.216
	for side: int in [-1,1]:
		_box(stone,Vector3(side*edge,h*0.5,0.036),Vector3(0.259,h-0.43,0.124),tone.lightened(0.12))
		_box(stone,Vector3(side*edge,h-0.62,0.081),Vector3(0.31,0.136,0.17),PALE)
	if not interior and span >= 4.25:
		_limewear(span,tone,index)
	if interior:
		_inside(span,local,index,trim)
		return
	if great_door:
		_cedar_portal()
		for s: int in [-1,1]:
			_niche(Vector3(s*4.97,4.114,0.023),JADE)
			_lantern(Vector3(s*3.756,2.754,0.218))
	elif room == 6 and _face.basis.z.z < -0.99 and span > 8.0:
		_ticket_office()
	elif room == 0 and _face.basis.z.x > 0.99:
		_shade(span,JADE)
		_recess(0,JADE)
		for s: int in [-1,1]:
			_niche(Vector3(s*3.55,3.938,0.023),JADE)
	elif room >= 0 and span >= 4.4:
		if room in [2,5] and span > 6.5:
			_shade(span,trim)
			_recess(0,trim)
			for s: int in [-1,1]:
				_niche(Vector3(s*span*0.36,3.937,0.01),trim)
		elif room in [0,4,6] or index%2 == 0:
			_screen(span,trim,index)
		else:
			_recess(0,trim)
			_niche(Vector3(0,4.277,0.05),trim)
		if span > 5.9:
			_lantern(Vector3(-span*0.36,2.52,0.218))
	else:
		# Keep long streets quiet at head height. The upper story has
		# shuttered pairs and water scuppers instead of repeated stalls.
		var count := maxi(1,floori(span/3.15))
		for j in count:
			var x := span*((j+0.5)/count-0.5)
			_niche(Vector3(x,h-1.812,0.06),trim)
		if span > 5.2 and index%2 == 0:
			var pipe := -span*0.5+0.517
			_box(paint,Vector3(pipe,h*0.455,0.091),Vector3(0.132,h*0.91,0.117),tone.darkened(0.18))
			for j in 3:
				_box(paint,Vector3(pipe,0.42+1.86*j,0.101),Vector3(0.204,0.073,0.159),IRON)
	if room not in [0,5,7]: return
	var merlons := maxi(1,floori(span/1.53))
	for j in merlons:
		var x := span*((j+0.5)/merlons-0.5)
		_box(stone,Vector3(x,h+0.101,-0.176),Vector3(0.635,0.446,0.447),tone)
		_box(stone,Vector3(x,h+0.38,-0.176),Vector3(0.401,0.167,0.429),PALE)

func _ticket_office() -> void:
	# Quiet glazed counter on the way back from A. The grille and the
	# shallow sill are flush with the solid wall, not another doorway.
	_box(stone,Vector3(0,1.862,0.062),Vector3(4.034,2.44,0.121),PALE)
	_box(paint,Vector3(0,1.856,0.134),Vector3(3.616,1.818,0.054),Color(BLUE_WASH.darkened(0.31),0.44))
	for i in 9:
		_box(paint,Vector3((i-4)*0.433,1.867,0.173),Vector3(0.034,1.823,0.044),JADE.darkened(0.21))
	for s: int in [-1,1]:
		_box(wood,Vector3(0,1.864+0.964*s,0.142),Vector3(3.871,0.125,0.243),Color(DATE,0.54))
		_lantern(Vector3(2.437*s,2.82,0.212))
	_box(wood,Vector3(0,3.257,0.133),Vector3(3.907,0.558,0.213),JADE)
	_letters("КАССА",Vector3(0,3.266,0.252),0.296,PALE)
	_box(wood,Vector3(0,3.776,0.562),Vector3(4.507,0.135,1.174),Color(CEDAR,0.54),Basis(Vector3.RIGHT,0.18))
	for s: int in [-1,1]:
		_bar(wood,Vector3(s*1.77,3.041,0.21),Vector3(s*1.77,3.614,1.044),0.093,0.119,DATE)
		_niche(Vector3(s*3.546,3.588,0.011),JADE)
	_clearance(Vector3(0,3.485,0.513),Vector3(4.544,1.031,1.282))

func _limewear(span: float, tone: Color, index: int) -> void:
	# Low-relief patches of old ashlar below the silhouette band. A
	# handful of single-sided quads rather than a second wall material.
	var count := maxi(2,floori(span/1.53))
	for i in count:
		var x := span*((i+0.5)/count-0.5)
		var base := 0.097+0.186*posmod(index+i,2)
		var width := 0.193+0.053*posmod(5*i+index,4)
		var tint := tone.darkened(0.072+0.037*posmod(index+i,4))
		_panel(Vector3(x-width,base,0.055),Vector3(x+width,base,0.055),
			Vector3(x+width*0.94,base+0.137,0.055),Vector3(x-width*0.91,base+0.124,0.055),tint)
		if (i+index)%3 == 0:
			_panel(Vector3(x,base+0.156,0.055),Vector3(x+width,base+0.152,0.055),
				Vector3(x+width*1.076,base+0.29,0.055),Vector3(x,base+0.285,0.055),tint.lightened(0.035))

func _inside(span: float, room: int, index: int, trim: Color) -> void:
	_box(wood,Vector3(0,3.599,0.068),Vector3(span,0.226,0.162),DATE)
	var count := maxi(1,floori(span/2.83))
	for j in count:
		var x := span*((j+0.5)/count-0.5)
		if room == 3:
			_spice_stall(x,j+index)
		elif room == 8:
			# Marble-edged alcoves open up to brass stars in the palace.
			_box(stone,Vector3(x,1.91,0.068),Vector3(2.121,3.143,0.079),PALE)
			_niche(Vector3(x,2.141,0.121),JADE)
			_lantern(Vector3(x,3.264,0.23))
			for i in 2:
				_box(paint,Vector3(x,4.19,0.086+0.019*i),Vector3(0.644,0.644,0.04),GILT if i else JADE,Basis(Vector3.BACK,i*PI*0.25))
		elif (index+j)%2:
			_niche(Vector3(x,2.345,0.047),trim)
			_lantern(Vector3(x,3.248,0.233))
		else:
			_carpet(Vector3(x,2.06,0.084),DYE if j%2 else NIGHT)

func _spice_stall(x: float, seed_index: int) -> void:
	# Hand-thrown ceramics on two shelves, entirely within the wall
	# margin. Only the hanging valance projects above the camera.
	_box(wood,Vector3(x,1.944,0.057),Vector3(2.235,2.521,0.056),CEDAR)
	_box(wood,Vector3(x,2.966,0.159),Vector3(2.339,0.29,0.269),Color(JADE,0.24))
	_box(wood,Vector3(x,2.859,0.293),Vector3(2.339,0.054,0.034),PALE)
	for j in 2:
		var y := 0.86+0.912*j
		_box(wood,Vector3(x,y,0.137),Vector3(2.252,0.105,0.256),DATE)
		for k in 5:
			var p := _face*Vector3(x+0.405*(k-2),y+0.054,0.16)
			var tint: Color = [DYE,PALE,SUN,BLUE_WASH,JADE][(seed_index+k+3*j)%5]
			var h := 0.333+0.107*posmod(seed_index+k+2*j,3)
			stone.loft([
				[p.y,0.07,0.07,p.x,p.z],[p.y+h*0.42,0.117,0.117,p.x,p.z],
				[p.y+h*0.75,0.094,0.094,p.x,p.z],[p.y+h*0.9,0.052,0.052,p.x,p.z],
				[p.y+h,0.067,0.067,p.x,p.z]
			],tint,7)

func _roofed(plan: Layout) -> void:
	for i in plan.ceilings.size():
		var roof: Rect2 = plan.ceilings[i]
		var y := maxf(plan.elevation(roof.position),plan.elevation(roof.end))+5.045
		var p := Layout.lift(roof.get_center())+Vector3.UP*y
		var span := Vector3(roof.size.x+0.38,0.271,roof.size.y+0.38)
		# The palace and the market have a daylight slot instead of an
		# opaque lid. Short transverse rafters frame the strip of sky.
		if i in [1,2]:
			var width := (span.x-1.994)*0.5
			for s: int in [-1,1]:
				stone.box(p+Vector3.RIGHT*s*(width+1.994)*0.5,Vector3(width,span.y,span.z),arch_stone)
				wood.box(p+Vector3(s*1.013,-0.139,0),Vector3(0.165,0.273,span.z),DATE)
			for k in 8:
				var z := span.z*((k+0.5)/8.0-0.5)
				wood.box(p+Vector3(0,-0.112,z),Vector3(2.132,0.152,0.131),DATE)
		else:
			stone.box(p,span,arch_stone.darkened(0.08))
		_lens_box(p+Vector3.DOWN*0.16,Vector3(span.x,0.62,span.z))
		var count := maxi(2,ceili(roof.size.x/2.1))
		for j in count:
			var x := ((j+0.5)/count-0.5)*roof.size.x
			wood.box(p+Vector3(x,-0.216,0),Vector3(0.142,0.222,span.z),DATE)
		for s: int in [-1,1]:
			wood.box(p+Vector3(0,-0.336,s*roof.size.y*0.371),Vector3(span.x,0.108,0.138),Color(CEDAR,0.54))
		# Hang from a crossbar that really spans the skylight.
		wood.box(p+Vector3.DOWN*0.34,Vector3(span.x,0.126,0.151),Color(DATE,0.49))
		paint.bar(p+Vector3.DOWN*0.34,p+Vector3.DOWN*0.875,0.04,0.04,IRON)
		_lamp(p+Vector3.DOWN*0.925)
		var light := OmniLight3D.new()
		light.omni_range = minf(10.5,0.65*roof.size.length())
		light.omni_attenuation = 0.84
		light.light_energy = 1.12 if i in [1,2] else 1.18
		light.light_color = Color("#d3edff") if i == 4 else Color("#ffe4c1")
		light.light_specular = 0.2
		light.shadow_enabled = false
		light.position = p+Vector3.DOWN*1.35
		light.distance_fade_enabled = true
		light.distance_fade_begin = 20
		add_child(light)

func _gateway(gate: Dictionary, destination: int, plan: Layout) -> void:
	super._gateway(gate,destination,plan)
	# Build the identifying features on real, existing exits. Described
	# from inside the room; the other side is still the navigable alley.
	var source := plan.district(gate.gap+gate.axis*0.12)
	if source == 4 and destination == 6:
		_gatehouse(gate,BLUE_WASH)
		# Blue window studio over the passage to the western terrace.
		var sill := Vector3(0,4.958,0.499)
		_box(wood,sill,Vector3(4.244,0.192,0.877),Color(DATE,0.58))
		_box(wood,sill+Vector3(0,0.895,-0.132),Vector3(3.21,1.635,0.098),NIGHT)
		for s: int in [-1,1]:
			_box(wood,sill+Vector3(s*1.63,0.864,0),Vector3(0.14,1.763,0.25),PALE)
			for j in 5:
				_box(wood,sill+Vector3(s*(1.79+0.121*j),0.913,0.058),Vector3(0.112,1.51,0.056),AZURE)
		_box(wood,sill+Vector3(0,1.789,0),Vector3(3.495,0.196,0.251),PALE)
		for j in 4:
			_box(wood,sill+Vector3(0.785*(j-1.5),0.899,-0.037),Vector3(0.062,1.586,0.164),DATE)
		_box(wood,sill+Vector3(0,0.97,-0.03),Vector3(3.18,0.088,0.173),DATE)
	elif (source == 0 and destination == 1) or (source == 7 and destination == 8):
		var palace := destination == 8
		_gatehouse(gate,PLASTERS[8] if palace else PLASTERS[1])
		_gallery(JADE if palace else DYE,palace)
	elif (source == 0 and destination == 3) or (source == 7 and destination == 5):
		# Enamel lintels distinguish Market from the lower red ramp.
		var tint := JADE if destination == 3 else DYE
		_box(wood,Vector3(0,4.148,0.338),Vector3(4.01,0.693,0.128),tint)
		for j in 11:
			_box(stone,Vector3((j-5)*0.328,4.154,0.425),Vector3(0.198,0.198,0.042),PALE if j%2 else SUN,Basis(Vector3.BACK,PI*0.25))

func _gatehouse(gate: Dictionary, wash: Color) -> void:
	# Follow the outer voussoirs of Quarter._vault. Fill only *above*
	# the opening; there is no decorative plane in front of the runner.
	var outer: float = (gate.width-0.125)*1.255
	for j in 15:
		var a := PI*j/15.0
		var b := PI*(j+1)/15.0
		var left := Vector3(outer*cos(b),1.96+outer*sin(b),0.302)
		var right := Vector3(outer*cos(a),1.96+outer*sin(a),0.302)
		var top_l := Vector3(left.x,4.805,0.302)
		var top_r := Vector3(right.x,4.805,0.302)
		_panel(left,right,top_r,top_l,wash)
		var dz := Vector3.FORWARD*0.604
		_panel(right+dz,left+dz,top_l+dz,top_r+dz,wash)
	_box(stone,Vector3(0,6.072,0),Vector3(5.521,2.547,0.606),wash)
	_box(stone,Vector3(0,7.212,0),Vector3(5.792,0.198,0.816),PALE)
	_box(wood,Vector3(0,7.014,0.285),Vector3(5.662,0.151,0.588),Color(DATE,0.5))
	_clearance(Vector3(0,5.86,0.35),Vector3(5.7,3.48,1.56))

func _gallery(trim: Color, palace: bool) -> void:
	var deck := Vector3(0,4.899,0.685)
	_box(wood,deck,Vector3(4.795,0.209,1.238),Color(DATE,0.49))
	for j in 3:
		var x := (j-1)*1.519
		_box(wood,Vector3(x,5.823,0.355),Vector3(1.321,1.885,0.055),NIGHT)
		_bar(wood,Vector3(x,4.276,0.328),Vector3(x,4.852,1.215),0.148,0.139,DATE)
	for j in 4:
		_box(wood,Vector3(1.517*(j-1.5),5.953,1.188),Vector3(0.119,2.135,0.137),DATE)
	for j in 17:
		_box(wood,Vector3(0.264*(j-8),5.399,1.157),Vector3(0.071,0.862,0.066),trim)
	_box(wood,Vector3(0,5.841,1.158),Vector3(4.571,0.112,0.147),Color(DATE,0.55))
	_box(wood,Vector3(0,6.912,0.787),Vector3(5.15,0.133,1.283),Color(trim,0.54))
	var rug := Vector3(-1.51 if palace else 1.51,5.117,1.314)
	_box(wood,rug,Vector3(1.294,1.517,0.043),Color(trim,0.24))
	for s: int in [-1,1]:
		_box(wood,rug+Vector3(0,s*0.614,0.029),Vector3(1.253,0.085,0.023),PALE)
	var twist := Basis(Vector3.BACK,PI*0.25)
	_box(wood,rug+Vector3.BACK*0.031,Vector3(0.586,0.586,0.016),SUN,twist)
	_box(wood,rug+Vector3.BACK*0.046,Vector3(0.383,0.383,0.016),NIGHT,twist)
	_clearance(Vector3(0,5.744,0.925),Vector3(5.04,2.818,1.176))

func _recess(x: float, trim: Color) -> void:
	# A shallow, brightly painted recess; neither side is an open portal.
	_box(stone,Vector3(x,1.47,0.051),Vector3(1.978,2.94,0.139),PALE)
	_box(wood,Vector3(x,1.366,0.135),Vector3(1.68,2.732,0.065),trim.darkened(0.32))
	for i in 8:
		var offset := x+0.199*(i-3.5)
		_box(wood,Vector3(offset,1.321,0.175),Vector3(0.183,2.503,0.029),trim.lightened(0.042*(i%3)))
	for s: int in [-1,1]:
		for y: float in [0.417,1.976]:
			_box(paint,Vector3(x+0.449*s,y,0.213),Vector3(0.72,0.083,0.051),IRON)
		_box(paint,Vector3(x+0.127*s,1.055,0.225),Vector3(0.057,0.241,0.066),GILT)
	for i in 7:
		var pattern := Basis(Vector3.BACK,PI*0.25)
		_box(stone,Vector3(x+(i-3)*0.229,2.831,0.13),Vector3(0.118,0.118,0.023),trim,pattern)

func _niche(p: Vector3, trim: Color) -> void:
	_box(stone,p,Vector3(1.174,1.475,0.113),PALE)
	_box(wood,p+Vector3.BACK*0.067,Vector3(0.996,1.295,0.041),NIGHT)
	for side: int in [-1,1]:
		_box(wood,p+Vector3(0.459*side,0,0.115),Vector3(0.089,1.314,0.062),trim)
	for j in 6:
		_box(wood,p+Vector3(0,0.201*(j-2.5),0.125),Vector3(0.858,0.135,0.053),trim,Basis(Vector3.RIGHT,-0.413))
	_box(stone,p+Vector3(0,-0.763,0.108),Vector3(1.37,0.105,0.321),PALE)
	if p.y > 3.56:
		# Glazed voussoirs on the upper floor. Flush with the painted
		# reveals, so they cannot intrude into a passage.
		var spring := p+Vector3(0,0.695,0.143)
		for j in 9:
			var a := Vector3(cos(PI*j/9.0),sin(PI*j/9.0)*0.695,0)
			var b := Vector3(cos(PI*(j+1)/9.0),sin(PI*(j+1)/9.0)*0.695,0)
			_panel(spring+a*0.446,spring+a*0.602,spring+b*0.602,spring+b*0.446,trim if j%2 else PALE)

func _screen(span: float, trim: Color, index: int) -> void:
	# Offset wooden oriel, with a folded rug over the balustrade.
	var w := minf(4.7,span-0.81)
	var centre := Vector3(0,4.087,0.433)
	_clearance(centre,Vector3(w+0.25,1.95,1.15))
	_box(wood,centre,Vector3(w,1.64,0.89),NIGHT)
	for side: int in [-1,1]:
		_box(wood,centre+Vector3(0,0.818*side,0),Vector3(w+0.27,0.159,1.14),trim)
		_bar(wood,Vector3(side*w*0.37,2.684,0.046),Vector3(side*w*0.37,3.187,0.835),0.104,0.128,DATE)
	var count := floori(w/0.229)
	for i in count:
		var x := w*((i+0.5)/count-0.5)
		_box(wood,centre+Vector3(x,0,0.482),Vector3(0.102,1.617,0.126),trim)
	for j in 5:
		_box(wood,centre+Vector3(0,0.299*(j-2),0.538),Vector3(w,0.069,0.054),trim.lightened(0.12))
	var colour := DYE if index%2 else JADE
	var rug := Vector3(w*0.184,3.282,1.039)
	_box(wood,rug,Vector3(1.464,0.951,0.046),Color(colour,0.24))
	for side: int in [-1,1]:
		_box(wood,rug+Vector3(0,side*0.353,0.027),Vector3(1.438,0.063,0.02),PALE)
	for j in 3:
		_box(wood,rug+Vector3(0.414*(j-1),0,0.027),Vector3(0.274,0.274,0.02),SUN,Basis(Vector3.BACK,PI*0.25))

func _carpet(p: Vector3, dye: Color) -> void:
	_box(wood,p,Vector3(1.525,2.346,0.043),Color(dye,0.24))
	_box(wood,p+Vector3(0,1.191,0),Vector3(1.755,0.08,0.08),DATE)
	for s: int in [-1,1]:
		_box(wood,p+Vector3(0.648*s,0,0.031),Vector3(0.067,2.205,0.018),PALE)
		_box(wood,p+Vector3(0,1.051*s,0.031),Vector3(1.347,0.067,0.018),PALE)
	for j in 3:
		var at := p+Vector3(0,0.623*(j-1),0.031)
		var rot := Basis(Vector3.BACK,PI*0.25)
		_box(wood,at,Vector3(0.41,0.41,0.018),SUN,rot)
		_box(wood,at+Vector3.BACK*0.013,Vector3(0.282,0.282,0.015),NIGHT,rot)
	for j in 9:
		_box(wood,p+Vector3(0.162*(j-4),-1.247,0),Vector3(0.032,0.161,0.023),PALE)

func _lantern(p: Vector3) -> void:
	_box(paint,p,Vector3(0.244,0.41,0.195),Color("#ffce7836"))
	for s: int in [-1,1]:
		_box(paint,p+Vector3(0,s*0.224,0),Vector3(0.288,0.064,0.26),GILT)
		_box(paint,p+Vector3(s*0.09,0,0.099),Vector3(0.026,0.407,0.025),IRON)
	_box(paint,p+Vector3(0,0.32,-0.102),Vector3(0.047,0.076,0.279),IRON)

func _shade(span: float, trim: Color) -> void:
	var w := minf(5.5,span-0.67)
	var count := maxi(6,ceili(w/0.456))
	_clearance(Vector3(0,3.36,0.841),Vector3(w,0.841,1.79))
	for j in count:
		var tint := Color(PALE if j%2 else trim,0.24)
		var x := w*((j+0.5)/count-0.5)
		_box(wood,Vector3(x,3.47,0.828),Vector3(w/count,0.048,1.78),tint,Basis(Vector3.RIGHT,0.284))
		_box(wood,Vector3(x,3.098,1.677),Vector3(w/count,0.258,0.052),tint.darkened(0.09))
		_box(wood,Vector3(x,3.015,1.708),Vector3(w/count,0.034,0.018),SUN)
		_box(wood,Vector3(x,2.935,1.69),Vector3(0.039,0.084,0.041),PALE)
	for side: int in [-1,1]:
		_bar(wood,Vector3(w*0.47*side,2.631,0),Vector3(w*0.47*side,3.19,1.625),0.087,0.096,DATE)
	_niche(Vector3(0,4.66,0.046),trim)

func _cargo(index: int, foot: Vector3, tall: bool) -> void:
	if index in [0,1,2,5,6,7,10,11,12,13,16,17,18]:
		_shipping_case(foot,tall,CEDAR if index%2 else WOOD)
		return
	# Bales with cloth bindings share the exact low/tall footprints from
	# the route data. No separate untracked props on the walking surface.
	var dye: Color = [DYE,AZURE,DATE,JADE][index%4]
	var count := 5 if tall else 2
	for j in count:
		var p := foot+Vector3.UP*(0.483*j+0.243)
		var fabric := dye.lightened(0.107*((j+index)%3))
		if j%3 == 1: fabric = PALE.darkened(0.095)
		wood.box(p,Vector3(1.628,0.47,1.628),Color(fabric,0.24))
		for s: int in [-1,1]:
			wood.box(p+Vector3(0.47*s,0,0),Vector3(0.083,0.477,1.659),UMBER)
			wood.box(p+Vector3(0,0,0.47*s),Vector3(1.659,0.477,0.083),UMBER)
	wood.box(foot+Vector3.UP*(count*0.483+0.016),Vector3(1.676,0.031,1.676),dye.darkened(0.08))

func _b_canopy(plot: Rect2) -> void:
	# Two ropes fixed to solid masonry on either side of Short.
	# Four loose panels share the catenary, with open light seams.
	var centre := plot.get_center()
	for s: int in [-1,1]:
		var a := Vector3(plot.position.x,5.092,centre.y+s*2.826)
		var b := Vector3(plot.end.x,5.092,centre.y+s*2.826)
		_wire(a,b,0.651,0.035)
		paint.box(a,Vector3(0.175,0.322,0.19),IRON)
		paint.box(b,Vector3(0.175,0.322,0.19),IRON)
	for i in 4:
		var x := centre.x+(i-1.5)*2.65
		var tone := Color(JADE.lightened(0.051*(i%3)),0.24)
		for j in 4:
			var a := x-1.278+j*0.639
			var b := a+0.639
			var y0 := 4.436+0.651*pow((a-centre.x)*2.0/plot.size.x,2)
			var y1 := 4.436+0.651*pow((b-centre.x)*2.0/plot.size.x,2)
			var front := Vector3(a,y0,centre.y-2.82)
			var back := Vector3(b,y1,centre.y-2.82)
			var droop := Vector3(0,-0.254-0.037*i,2.82)
			var rise := Vector3(0,-droop.y,2.82)
			for step: Vector3 in [droop,rise]:
				wood.face(front,front+step,back+step,back,tone)
				wood.face(front,back,back+step,front+step,tone.darkened(0.13))
				front += step
				back += step
	_lens_box(Layout.lift(centre)+Vector3.UP*4.477,Vector3(10.61,0.94,5.651))

func _dyers_line(p: Vector3, half: float, shade: Color) -> void:
	# Two short crossings are the dyers' workshop. Their bolts of cloth
	# use the same dip as the cable, with more than 3.4 m free below.
	var a := p+Vector3.FORWARD*half
	var b := p+Vector3.BACK*half
	_wire(a,b,0.266,0.026)
	for i in 3:
		var low := 0.119+0.27*i
		var high := low+0.218
		var left := a.lerp(b,low)-Vector3.UP*(4.0*low*(1.0-low)*0.266)
		var right := a.lerp(b,high)-Vector3.UP*(4.0*high*(1.0-high)*0.266)
		var tail := Vector3((i-1)*0.106,-0.708-0.109*i,0.042)
		var tint := Color(shade if i != 1 else PALE,0.24)
		wood.face(left,right,right+tail,left+tail,tint)
		wood.face(right,left,left+tail,right+tail,tint)
		wood.bar(left+tail*0.858,right+tail*0.858,0.074,0.027,Color(SUN,0.24))
	_lens_box(p+Vector3.DOWN*0.649,Vector3(0.286,1.219,half*1.63))

func _roofline() -> void:
	# Recessed west/east roofs; the vents and windcatchers are part of
	# the same distant, shadowless geometry as the skyline.
	for s: int in [-1,1]:
		for i in 4:
			var h := 7.65+0.72*posmod(3*i+s,5)
			var centre := Vector3(s*36.46,h*0.5,-25.1+14.1*i)
			var tint: Color = PLASTERS[posmod(3*i+s,9)]
			sky.box(centre,Vector3(5.33,h,10.977),tint)
			var edge := centre+Vector3.UP*h*0.5
			sky.box(edge,Vector3(5.494,0.256,11.306),PALE)
			var vent := edge+Vector3(-1.322*s,0.89,i-1.42)
			sky.box(vent,Vector3(1.284,1.883,1.864),tint)
			sky.box(vent+Vector3.UP*0.978,Vector3(1.46,0.103,2.056),PALE)
			for j in 3:
				sky.box(vent+Vector3(-0.641*s,0.379,0.457*(j-1)),Vector3(0.028,0.748,0.283),NIGHT)

func _landmarks(plan: Layout) -> void:
	# All trunks and skyline footprints are outside the walkable union.
	_roofline()
	_tower(Vector3(-33.68,0,-12.78),10.23,JADE)
	_tower(Vector3(2.55,0,-31.37),11.97,AZURE)
	_dome(Vector3(-1.35,7.93,26.82),2.71,JADE)
	_dome(Vector3(32.75,7.13,-8.51),2.44,AZURE)
	for i in 7:
		var x := -33.0+11.0*i
		for side: int in [-1,1]:
			var h := 6.7+1.26*posmod(5*i+side,4)
			var origin := Vector3(x,h*0.5,36.1*side)
			var tone: Color = PLASTERS[posmod(i+side,9)]
			sky.box(origin,Vector3(10.47,h,6.5),tone)
			sky.box(origin+Vector3.UP*h*0.5,Vector3(10.79,0.198,6.75),PALE)
	for p: Vector2 in [
		Vector2(-32.8,-1.7),Vector2(-16.1,-19.5),Vector2(13.037,-11.25),Vector2(-20.3,20.86),
		Vector2(12.37,24.88),Vector2(-12.2,24.86),Vector2(31.62,7.46)
	]:
		_palm(plan.surface(p)+Vector3.UP*1.532,1)
	_palm(plan.surface(Vector2(3.43,25.9))+Vector3.UP*1.246,-1)
	_b_canopy(plan.zones[0])
	_dyers_line(plan.surface(Vector2(-17.75,-24))+Vector3.UP*4.74,plan.lanes[0][2],DYE)
	_dyers_line(plan.surface(Vector2(8.5,0.25))+Vector3.UP*4.74,plan.lanes[11][2],AZURE)
	for room: int in [2,4,5,7]:
		var r: Rect2 = plan.zones[room]
		var a := plan.surface(r.position)+Vector3(0,4.841,0.776)
		var b := plan.surface(r.end)+Vector3(0,4.841,-1.164)
		_wire(a,b,0.435,0.019)
		if room == 5: _sail(a,b,DYE)

func _tower(origin: Vector3, h: float, trim: Color) -> void:
	sky.box(origin+Vector3.UP*(h*0.5),Vector3(3.43,h,3.43),arch_stone)
	for k in 3:
		var cap := Vector3.UP*(h-0.24*k)
		sky.box(origin+cap,Vector3(3.94-k*0.18,0.24,3.94-k*0.18),PALE if k!=1 else trim)
	for i in 4:
		var axes := Basis(Vector3.UP,i*PI*0.5)
		var seal := origin+axes*Vector3(0,h-4.348,1.736)
		var diamond := axes*Basis(Vector3.BACK,PI*0.25)
		sky.box(seal,Vector3(1.329,1.329,0.056),trim,diamond)
		sky.box(seal+axes.z*0.037,Vector3(1.288,1.288,0.054),trim,axes)
		sky.box(seal+axes.z*0.075,Vector3(1.035,1.035,0.044),PALE,diamond)
		sky.box(seal+axes.z*0.112,Vector3(0.847,0.847,0.035),NIGHT,axes)
		sky.box(seal+axes.z*0.143,Vector3(0.511,0.511,0.034),SUN,diamond)
		for s: int in [-1,1]:
			var offset := origin+axes*Vector3(s*0.649,h-2.136,1.739)
			sky.box(offset,Vector3(0.913,2.013,0.114),trim,axes)
			sky.box(offset+axes*Vector3(0,0,0.084),Vector3(0.621,1.715,0.083),NIGHT,axes)
			for j in 6:
				sky.box(offset+axes*Vector3(0,0.228*(j-2.5),0.137),Vector3(0.601,0.084,0.117),trim,axes)
	sky.box(origin+Vector3.UP*(h+0.82),Vector3(2.07,1.69,2.07),arch_stone)
	for j in 8:
		var frame := Basis(Vector3.UP,TAU*j/8.0)
		var tip := origin+frame*Vector3(0,h+0.58,1.584)
		sky.box(tip,Vector3(0.343,0.92,0.332),PALE,frame)
		sky.box(tip+Vector3.UP*0.455,Vector3(0.442,0.16,0.426),trim,frame)
		sky.box(tip+Vector3.UP*0.63,Vector3(0.185,0.246,0.176),GILT,frame)
	_dome(origin+Vector3.UP*(h+1.65),1.11,trim)

func _dome(p: Vector3, r: float, tint: Color) -> void:
	var rings := []
	for i in 7:
		var angle := PI*0.5*i/6.0
		var size := maxf(0.055,r*cos(angle))
		rings.append([p.y+sin(angle)*r*0.874,size,size,p.x,p.z])
	sky.loft(rings,tint,20)
	sky.box(p+Vector3.UP*(r*0.872+0.328),Vector3(0.07,0.776,0.07),GILT)
	if r>1.5: sky.box(Vector3(p.x,p.y*0.5,p.z),Vector3(2*r,p.y,2*r),PALE)
