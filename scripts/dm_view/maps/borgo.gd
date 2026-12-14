extends "res://scripts/dm_view/maps/quarter.gd"

## Inferno's material and ornament kit. All reliefs are opaque vertex
## batches in Quarter's existing cells. Heights here are metres above the
## level street; inlays are not new walkable surfaces or navigation nodes.
const LEAF := Color("#405f44")
const LAUREL := Color("#607d42")
const ROSE := Color("#bd462d")
const EARTH := Color("#86543d")
const CLAY := Color("#bc5837")
const SILT := Color("#9c917f")
const LINEN := Color("#f0e5c8")
const GLASS := Color("#3d535a")
const PALE_BLUE := Color("#85b6cb")
const COBALT := Color("#275d7e")
const SAFFRON := Color("#eaa54b")
const VERDINO := Color("#42746a")

func _square(plot: Rect2, room: int) -> void:
	var p := Layout.lift(plot.get_center())
	# A cooler church floor, warm terra cotta in the market and library.
	# Leave the lanes in the quiet, grey limestone of the foundation.
	var sets: Color = [Color("#bebdb0"), LINEN, border, Color("#c6ae8e"), border,
		Color("#c39e7b"), Color("#b9aa8c"), SILT, Color("#ddbb96")][room]
	var x := Vector3.RIGHT*(plot.size.x*0.5-0.85)
	var z := Vector3.BACK*(plot.size.y*0.5-0.85)
	stone._panel(p+Vector3.UP*0.004,z,x,Color(paving.lerp(sets,0.64),0.82))
	for side: int in [-1,1]:
		var edge := p+Vector3.UP*0.008
		stone._panel(edge+x*side,z,Vector3.RIGHT*0.091,border)
		stone._panel(edge+z*side,Vector3.BACK*0.091,x-Vector3.RIGHT*0.092,border)
	match room:
		0:
			_basin_mosaic(Layout.lift(Layout.Inferno.PACKS[Layout.Inferno.FOUNTAIN]))
		8:
			# The market is a square of split limestone with clipped
			# corners. Warm diamonds on A echo the B fountain's blue glaze.
			for i in 4:
				var turn := Basis(Vector3.UP,i*PI*0.5)
				var edge := p+turn*Vector3(0,0.012,2.4)
				stone._panel(edge,turn.z*0.086,turn.x*1.72,TILE_A)
				var corner := turn*Basis(Vector3.UP,PI*0.25)
				var cut := p+corner*Vector3(0,0.012,2.91)
				stone._panel(cut,corner.z*0.086,corner.x*0.455,TILE_A)
				stone._panel(cut+Vector3.UP*0.004,turn.z*0.141,turn.x*0.141,CHALK)
				for side: int in [-1,1]:
					var chip := edge+turn*Vector3(side*1.22,0,-0.293)
					stone._panel(chip,corner.z*0.106,corner.x*0.106,CLAY)
		1:
			# Beneath the choir screen, a quiet inset in the nave rather
			# than the fountain's ring or the market's coloured diamonds.
			var inset := p+Vector3(0,0.012,-1.26)
			stone._panel(inset,Vector3.BACK*1.455,Vector3.RIGHT*0.88,CLAY.darkened(0.11))
			for j in 7:
				var pos := inset+Vector3(0,0.004,(j-3)*0.393)
				stone._panel(pos,Vector3.BACK*0.157,Vector3.RIGHT*0.801,LINEN)
				stone.face(pos+Vector3.LEFT*0.64,pos+Vector3.BACK*0.138,
					pos+Vector3.RIGHT*0.64,pos+Vector3.FORWARD*0.138,COBALT)
		5:
			# Small brass mesh set into the marble by the library door.
			var step := p+Vector3(2.94,0.011,-1.71)
			stone._panel(step,Vector3.BACK*0.226,Vector3.RIGHT*0.70,IRON)
			for j in 11:
				var bar := step+Vector3((j-5)*0.118,0.006,0)
				paint._panel(bar,Vector3.BACK*0.192,Vector3.RIGHT*0.024,GILT)
		6:
			# Uneven old terracotta blocks by the press, kept off the
			# line to Second Mid so it isn't a painted running rail.
			for j in 8:
				var pos := p+Vector3(-3.45+0.53*j,0.013,3.11+0.057*posmod(j*3,4))
				stone._panel(pos,Vector3.BACK*0.192,Vector3.RIGHT*0.246,EARTH.lerp(CLAY,0.27*float(j%3)))
		3, 4, 7:
			# A single shallow drain rather than an identical radial
			# stamp in the middle of every residential court.
			var drain := p+Vector3(1.71,0.012,-1.47)
			stone._panel(drain,Vector3.BACK*0.259,Vector3.RIGHT*0.494,IRON)
			for i in 9:
				var rib := drain+Vector3((i-4)*0.103,0.005,0)
				paint._panel(rib,Vector3.BACK*0.235,Vector3.RIGHT*0.023,SILT)

func _basin_mosaic(foot: Vector3) -> void:
	var p := foot+Vector3.UP*0.012
	for j in 24:
		var step := TAU/24
		var a := Vector3(sin(j*step),0,cos(j*step))
		var b := Vector3(sin((j+1)*step),0,cos((j+1)*step))
		var c := (a+b).normalized()
		var tint := COBALT if j%2 else VERDINO
		stone.face(p+a*0.94,p+a*1.14,p+b*1.14,p+b*0.94,LINEN if j%2 else tint)
		stone.face(p+c*1.15,p+a*1.52,p+c*1.94,p+b*1.52,tint if j%2 else LINEN)
		stone.face(p+a*1.97,p+a*2.15,p+b*2.15,p+b*1.97,tint)
		stone.face(p+a*2.16,p+a*2.23,p+b*2.23,p+b*2.16,LINEN)

# Alternating, deliberately broken courses beneath the limewash.
# Depth stays within the wall shell; no floating or penetrating decals.
func _brick_reveal(p: Vector3, seed_id: int) -> void:
	for row in 5:
		var count := 4-floori(row*0.5)
		for j in count:
			var x := (j-0.5*(count-1))*0.306+0.058*(row%2)
			var corner := p+Vector3(x,0.127*row,0)
			var clay := BRICK.lerp(SILT,0.19+0.092*((row+3*j+seed_id)%4))
			_box(stone,corner,Vector3(0.293,0.115,0.028),clay)

func _roundel(p: Vector3, r: float, mark := "") -> void:
	# Two courses of hand-cut, glazed stone around an eight-petal centre.
	for j in 16:
		var a := Vector3(cos(j*TAU/16),sin(j*TAU/16),0)*r
		var b := Vector3(cos((j+1)*TAU/16),sin((j+1)*TAU/16),0)*r
		var glaze := COBALT if j%2 else PALE_BLUE
		if not mark.is_empty(): glaze = TILE_A if mark=="A" else COBALT
		_panel(p+a*0.09,p+a*0.8,p+b*0.8,p+b*0.09,glaze)
		_panel(p+a*0.8,p+a,p+b,p+b*0.8,LINEN if j%2 else GILT)
		if j%2 and mark.is_empty():
			var c := (a+b).normalized()*r
			var front := p+Vector3.BACK*0.012
			_panel(front+c*0.15,front+a*0.48,front+c*0.74,front+b*0.48,CHALK)
	if mark.is_empty():
		_box(paint,p+Vector3.BACK*0.013,Vector3(0.21*r,0.21*r,0.039),GILT,Basis(Vector3.BACK,PI/4))
	else:
		_box(stone,p,Vector3(0.213*r,0.213*r,0.018),TILE_A if mark=="A" else COBALT)
		_letters(mark,p+Vector3.BACK*0.028,r*0.893,LINEN)

func _canopy(tone: Color) -> void:
	# Canvas dips as it projects from the wall. The two sides of each
	# scallop share the cloth tag; there are no transparent surfaces.
	var base := Vector3(0,3.54,0.2)
	var fall := Vector3(0,-0.47,1.31)
	_clearance(base+fall*0.5,Vector3(3.84,0.94,1.63))
	for side: int in [-1,1]:
		var pin := base+Vector3(1.75*side,0,0)
		_bar(paint,pin+Vector3.DOWN*0.93,pin+fall,0.051,0.042,IRON)
		_bar(paint,pin,pin+fall,0.063,0.048,IRON)
	_bar(paint,base+fall+Vector3.LEFT*1.88,base+fall+Vector3.RIGHT*1.88,0.057,0.058,IRON)
	for i in 9:
		var cloth := Color(tone if i%2 == 0 else LINEN,0.24)
		var a := base+Vector3.RIGHT*((i-4.5)*0.414)
		var b := a+Vector3.RIGHT*0.414
		var c := a+fall
		var d := b+fall
		wood.face(_face*a,_face*b,_face*d,_face*c,cloth)
		wood.face(_face*c,_face*d,_face*b,_face*a,cloth)
		var lip := Vector3(0,-0.109,0.032)
		var mid := (c+d)*0.5
		var tail := mid+Vector3(0,-0.199,0.032)
		wood.face(_face*(c+lip),_face*tail,_face*mid,_face*c,cloth)
		wood.face(_face*tail,_face*(d+lip),_face*d,_face*mid,cloth)

func _harvest(foot: Vector3) -> void:
	# Two low produce bins. Even the brightest orange lies below the
	# one-metre silhouette registered by Quarter for this footprint.
	wood.box(foot+Vector3.UP*0.339,Vector3(1.59,0.678,1.59),EARTH)
	for y: float in [0.105,0.32,0.54,0.755]:
		wood.box(foot+Vector3.UP*y,Vector3(1.662,0.185,1.662),Color(WOOD,0.5))
	for side: int in [-1,1]:
		wood.box(foot+Vector3(0,0.835,0.785*side),Vector3(1.532,0.125,0.073),UMBER)
		wood.box(foot+Vector3(0.785*side,0.835,0),Vector3(0.073,0.125,1.532),UMBER)
		for edge: int in [-1,1]:
			wood.box(foot+Vector3(0.806*side,0.43,0.806*edge),Vector3(0.099,0.86,0.099),UMBER)
	wood.box(foot+Vector3.UP*0.846,Vector3(1.471,0.046,1.471),LEAF)
	wood.box(foot+Vector3.UP*0.88,Vector3(0.064,0.118,1.556),EARTH)
	for j in 4:
		for i in 4:
			var q := foot+Vector3((i-1.5)*0.369,0,(j-1.5)*0.349)
			var hue := SAFFRON if i<2 else ROSE
			wood.loft([[0.842,0.114,0.114,q.x,q.z],[0.898,0.155,0.155,q.x,q.z],
				[0.981,0.084,0.084,q.x,q.z]],hue.lightened(0.059*((i+j)%3)),7)

func _vats(foot: Vector3) -> void:
	# Two tiers of coopered barrels. A solid centre and three shelves
	# keep the physical silhouette continuous through the gaps.
	wood.box(foot+Vector3.UP*1.225,Vector3(1.26,2.42,1.26),EARTH.darkened(0.23))
	for tier in 3:
		wood.box(foot+Vector3.UP*(0.059+tier*1.163),Vector3(1.688,0.107,1.688),UMBER)
	for side: int in [-1,1]:
		for edge: int in [-1,1]:
			for tier in 2:
				var p := foot+Vector3(0.414*side,0.108+tier*1.163,0.414*edge)
				var hue := EARTH.lerp(WOOD,0.34+0.16*edge*side)
				wood.loft([[p.y,0.336,0.336,p.x,p.z],[p.y+0.5,0.406,0.406,p.x,p.z],
					[p.y+1.073,0.336,0.336,p.x,p.z]],hue.lightened(0.08*tier),10)
				for band: float in [0.144,0.912]:
					var hoop := p+Vector3.UP*band
					for i in 10:
						var a := hoop+Vector3(cos(i*TAU/10),0,sin(i*TAU/10))*0.377
						var b := hoop+Vector3(cos((i+1)*TAU/10),0,sin((i+1)*TAU/10))*0.377
						paint.face(b,a,a+Vector3.UP*0.047,b+Vector3.UP*0.047,IRON)

func _fountain(p: Vector3) -> void:
	# B's octagonal basin is a low marker, not a tall blocker. All stone
	# and water remain below the same one-metre silhouette as the planters.
	stone.loft([[0,0.79,0.79,p.x,p.z],[0.12,0.85,0.85,p.x,p.z],
		[0.29,0.786,0.786,p.x,p.z],[0.455,0.856,0.856,p.x,p.z]],arch_stone,8)
	# Hand-set cobalt diamonds continue from the paving up the octagon.
	for i in 8:
		var a := Vector3(cos(i*TAU/8),0,sin(i*TAU/8))
		var b := Vector3(cos((i+1)*TAU/8),0,sin((i+1)*TAU/8))
		var left := p+a*0.854+Vector3.UP*0.147
		var right := p+b*0.854+Vector3.UP*0.147
		var rise := Vector3.UP*0.178
		stone.face(left+rise,right+rise,right,left,COBALT)
		var along := a.direction_to(b)
		var face := (left+right+rise)*0.5+(a+b)*0.005
		for j in 3:
			var q := face+along*(j-1)*0.186
			stone.face(q-along*0.067,q+Vector3.UP*0.068,q+along*0.067,q-Vector3.UP*0.068,LINEN)
	paint.loft([[0.456,0.711,0.711,p.x,p.z],[0.479,0.713,0.713,p.x,p.z]],Color("#449ba778"),16)
	stone.loft([[0.47,0.253,0.253,p.x,p.z],[0.614,0.138,0.138,p.x,p.z],
		[0.796,0.111,0.111,p.x,p.z],[0.884,0.276,0.276,p.x,p.z],
		[0.936,0.286,0.286,p.x,p.z]],LINEN,12)
	paint.loft([[0.935,0.229,0.229,p.x,p.z],[0.957,0.231,0.231,p.x,p.z]],Color("#5bb1bd78"),12)
	# Static highlights where each arc meets the water.
	for i in 8:
		var angle := TAU*(i+0.5)/8.0
		var axis := Vector3(cos(angle),0,sin(angle))
		var splash := p+axis*0.569+Vector3.UP*0.484
		var cross := Vector3.UP.cross(axis)
		for j in 8:
			var start := TAU*j/8.0
			var end := TAU*(j+1)/8.0
			var u := axis*cos(start)+cross*sin(start)
			var v := axis*cos(end)+cross*sin(end)
			paint.face(splash+u*0.079,splash+u*0.097,splash+v*0.097,splash+v*0.079,Color("#bfebeb79"))
		var a := p+axis*0.224+Vector3.UP*0.948
		for j in range(1,6):
			var t := j/5.0
			var b := p+axis*(0.224+0.345*t)+Vector3.UP*(0.948+0.183*t-0.647*t*t)
			paint.bar(a,b,0.019,0.017,PALE_BLUE)
			a = b
