extends RefCounted

## Construction-only details for the desert district. Each instance borrows
## just the current cell's four vertex buffers. No _process, random draws,
## new material, light, texture, physics body or per-piece mesh instance.
const Quarter = preload("res://scripts/dm_view/maps/quarter.gd")
const Geo = preload("res://scripts/aim_arena/geometry.gd")
const District = preload("res://scripts/dm_view/maps/dust2.gd")

const LIME := Color("#ede3cc")
const CHALK := Color("#faf1df")
const ASH := Color("#455059")
const INK := Color("#273941")
const GLASS := Color("#426b7c80")
const INDIGO := Color("#385975")
const AZURE := Color("#508998")
const MARIGOLD := Color("#dfae61")
const RED := Color("#ba4f35")
const ADOBE := Color("#cb9769")
const LOAM := Color("#986242")
const CEDAR := Color("#865335")
const WORN := Color("#b2a183")

var _cell: Quarter
var _axes: Transform3D
var _stone: Geo
var _paint: Geo
var _wood: Geo
var _sky: Geo

func _init(cell: Quarter) -> void:
	_cell = cell
	_axes = cell._face
	_stone = cell.stone
	_paint = cell.paint
	_wood = cell.wood
	_sky = cell.sky

func _box(mesh: Geo, p: Vector3, size: Vector3, tone: Color, basis := Basis.IDENTITY) -> void:
	mesh.box(_axes*p,size,tone,_axes.basis*basis)

func _bar(mesh: Geo, a: Vector3, b: Vector3, width: float, depth: float, tone: Color) -> void:
	mesh.bar(_axes*a,_axes*b,width,depth,tone)

func _quad(mesh: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color) -> void:
	mesh.face(_axes*a,_axes*b,_axes*c,_axes*d,tone)

# Only visible faces for painted relief and recessed joinery. The normal
# is the frontage's local +Z, into the street.
func _tile(mesh: Geo, p: Vector3, width: float, height: float, tone: Color) -> void:
	mesh._panel(_axes*p,_axes.basis.x*(width*0.5),_axes.basis.y*(height*0.5),tone)

func _shell(p: Vector3, size: Vector3) -> void:
	_cell.lens_bounds.append((_axes*AABB(p-size*0.5,size)).grow(0.225))

# Paint the short, familiar route calls into the existing opaque
# batch. Reserve font-backed signs for the full Russian place names.
const STENCILS := {
	"A": [[Vector2(-0.334,-0.421),Vector2(0,0.414),Vector2(0.334,-0.421)],
		[Vector2(-0.231,-0.14),Vector2(0.231,-0.14)]],
	"B": [[Vector2(-0.269,-0.417),Vector2(-0.269,0.417),Vector2(0.105,0.417),
		Vector2(0.238,0.36),Vector2(0.286,0.227),Vector2(0.232,0.071),
		Vector2(0.127,0.014),Vector2(-0.269,0.014)],
		[Vector2(0.129,0.014),Vector2(0.263,-0.057),Vector2(0.31,-0.207),
		Vector2(0.244,-0.355),Vector2(0.105,-0.417),Vector2(-0.269,-0.417)]],
	"C": [[Vector2(0.271,0.276),Vector2(0.144,0.398),Vector2(-0.067,0.412),
		Vector2(-0.225,0.291),Vector2(-0.295,0.094),Vector2(-0.295,-0.094),
		Vector2(-0.225,-0.291),Vector2(-0.067,-0.412),Vector2(0.144,-0.398),Vector2(0.271,-0.276)]],
	"T": [[Vector2(-0.332,0.415),Vector2(0.332,0.415)],
		[Vector2(0,0.415),Vector2(0,-0.421)]],
	"M": [[Vector2(-0.32,-0.41),Vector2(-0.32,0.41),Vector2(0,-0.018),
		Vector2(0.32,0.41),Vector2(0.32,-0.41)]],
	"I": [[Vector2(-0.238,0.41),Vector2(0.238,0.41)],
		[Vector2(0,0.41),Vector2(0,-0.41)],[Vector2(-0.238,-0.41),Vector2(0.238,-0.41)]],
	"D": [[Vector2(-0.27,-0.412),Vector2(-0.27,0.41),Vector2(0.12,0.41),
		Vector2(0.29,0.24),Vector2(0.29,-0.24),Vector2(0.12,-0.412),Vector2(-0.27,-0.412)]],
	"L": [[Vector2(-0.27,0.411),Vector2(-0.27,-0.412),Vector2(0.293,-0.412)]],
	"O": [[Vector2(-0.13,-0.413),Vector2(-0.29,-0.25),Vector2(-0.29,0.25),
		Vector2(-0.13,0.411),Vector2(0.13,0.411),Vector2(0.29,0.25),Vector2(0.29,-0.25),Vector2(0.13,-0.413),Vector2(-0.13,-0.413)]],
	"N": [[Vector2(-0.29,-0.413),Vector2(-0.29,0.411),Vector2(0.29,-0.413),Vector2(0.29,0.411)]],
	"G": [[Vector2(0.29,0.252),Vector2(0.137,0.41),Vector2(-0.13,0.41),Vector2(-0.29,0.25),
		Vector2(-0.29,-0.25),Vector2(-0.13,-0.41),Vector2(0.13,-0.41),Vector2(0.29,-0.25),Vector2(0.29,-0.01),Vector2(0.05,-0.01)]]
}

func badge(value: String, p: Vector3, height: float, tint: Color) -> void:
	_word(value,p,height,tint)

func _word(value: String, p: Vector3, height: float, tint: Color) -> void:
	for i in value.length():
		if STENCILS.has(value[i]): continue
		_cell._sign(value,_axes*p,height,tint,atan2(_axes.basis.z.x,_axes.basis.z.z))
		return
	for i in value.length():
		var offset := 0.82*height*(i-(value.length()-1)*0.5)
		_glyph(value[i],p+Vector3.RIGHT*offset,height,tint)

func _glyph(symbol: String, p: Vector3, h: float, tint: Color) -> void:
	for path: Array in STENCILS[symbol]:
		for i in range(1,path.size()):
			var a: Vector2 = path[i-1]
			var b: Vector2 = path[i]
			var mid := (a+b)*0.5
			var heading := a.direction_to(b)
			var u := Vector3(heading.x,heading.y,0)*(a.distance_to(b)*0.5+0.052)
			var v := Vector3(-heading.y,heading.x,0)*0.074
			_paint._panel(_axes*(p+Vector3(mid.x,mid.y,0)*h),_axes.basis*u*h,_axes.basis*v*h,tint)

# Each derelict is bounded by the two registered low crates that it
# replaces. Wheels, lamps and bumpers included: no invisible overspill
# and no roof above the 1.00 m cover used by the lens and low cues.
func compact(first: Vector3, last: Vector3, blue: bool) -> void:
	var along := first.direction_to(last)
	_axes = Transform3D(Basis(along,Vector3.UP,along.cross(Vector3.UP)),(first+last)*0.5)
	var enamel := Color("#4c7a98") if blue else Color("#ddd6c2")
	var faded := enamel.lerp(WORN,0.31)
	_box(_paint,Vector3(0,0.266,0),Vector3(3.13,0.279,1.441),ASH)
	_box(_paint,Vector3(0,0.421,0),Vector3(3.28,0.347,1.514),enamel)
	_box(_paint,Vector3(-1.321,0.603,0),Vector3(0.62,0.079,1.479),faded)
	_box(_paint,Vector3(1.206,0.617,0),Vector3(0.863,0.088,1.457),faded,Basis(Vector3.BACK,-0.057))
	_box(_paint,Vector3(-0.15,0.968,0),Vector3(1.25,0.056,1.239),faded)
	var axle := _axes
	for side: int in [-1,1]:
		# Work on the outside of each door panel, then return to the
		# longitudinal frame for the head and tail clusters.
		_axes = axle*Transform3D(Basis(Vector3.UP,PI if side<0 else 0.0),Vector3.ZERO)
		var lower_l := Vector3(-1.045*side,0.595,0.716)
		var lower_r := Vector3(0.880*side,0.595,0.716)
		var upper_l := Vector3(-0.752*side,0.955,0.602)
		var upper_r := Vector3(0.465*side,0.955,0.602)
		if side>0:
			_quad(_paint,lower_l,lower_r,upper_r,upper_l,GLASS)
		else:
			_quad(_paint,lower_r,lower_l,upper_l,upper_r,GLASS)
		for edge: float in [0.0,0.47,1.0]:
			_bar(_paint,lower_l.lerp(lower_r,edge),upper_l.lerp(upper_r,edge),0.067,0.062,enamel)
		for wheel: float in [-1.046,1.046]:
			_wheel(Vector3(wheel,0.26,0.768))
		_tile(_paint,Vector3(0,0.284,0.763),1.473,0.061,LOAM)
		_tile(_paint,Vector3(0,0.553,0.763),3.251,0.044,ASH)
		for x: float in [-0.648,0.117]:
			_tile(_paint,Vector3(x*side,0.461,0.765),0.139,0.041,LIME)
		_axes = axle
		var nose := Vector3(1.635*side,0.257,0)
		_box(_paint,nose,Vector3(0.137,0.122,1.565),ASH)
		_box(_paint,nose+Vector3(side*0.06,0.134,0),Vector3(0.042,0.148,0.454),LIME)
		for lamp: int in [-1,1]:
			var p := nose+Vector3(side*0.019,0.188,lamp*0.54)
			_box(_paint,p,Vector3(0.047,0.157,0.319),CHALK if side>0 else RED)
			_box(_paint,p+Vector3(0,0,lamp*0.155),Vector3(0.058,0.152,0.061),MARIGOLD)
	# Compressed windscreen beneath a weathered metal cap.
	_quad(_paint,Vector3(0.88,0.595,0.716),Vector3(0.88,0.595,-0.716),
		Vector3(0.465,0.955,-0.602),Vector3(0.465,0.955,0.602),GLASS)
	_quad(_paint,Vector3(-1.045,0.595,-0.716),Vector3(-1.045,0.595,0.716),
		Vector3(-0.752,0.955,0.602),Vector3(-0.752,0.955,-0.602),GLASS)

func _wheel(p: Vector3) -> void:
	var hub := p+Vector3.BACK*0.064
	var dark := Color("#353638")
	for j in 12:
		var step := TAU/12.0
		var a := Vector3(cos(j*step),sin(j*step),0)
		var b := Vector3(cos((j+1)*step),sin((j+1)*step),0)
		_quad(_paint,hub+a*0.136,hub+a*0.252,hub+b*0.252,hub+b*0.136,dark)
		_quad(_paint,hub+a*0.252,p+a*0.252,p+b*0.252,hub+b*0.252,dark)
		_quad(_paint,hub+a*0.031,hub+a*0.136,hub+b*0.136,hub+b*0.031,WORN if j%2 else ASH)
	_tile(_paint,hub+Vector3.BACK*0.003,0.066,0.066,INK)

# Four squat drums on a shared timber pallet, contained by one low box.
func drums(foot: Vector3, hue: Color) -> void:
	_wood.box(foot+Vector3.UP*0.057,Vector3(1.676,0.114,1.676),Color(CEDAR,0.50))
	for u: int in [-1,1]:
		for v: int in [-1,1]:
			var p := foot+Vector3(u*0.409,0.113,v*0.409)
			_paint.loft([[p.y,0.362,0.362,p.x,p.z],[p.y+0.094,0.39,0.39,p.x,p.z],
				[p.y+0.814,0.39,0.39,p.x,p.z],[p.y+0.871,0.368,0.368,p.x,p.z]],
				hue if u==v else WORN,12)
			for height: float in [0.173,0.672]:
				_paint.loft([[p.y+height,0.406,0.406,p.x,p.z],[p.y+height+0.041,0.406,0.406,p.x,p.z]],ASH,12)

# Every new aperture keeps the exact pillars already registered by
# Layout._jambs. A missing sill makes the break in the wall a continuous
# walk-through rather than a step the automatic runners cannot take.
func portal(gap: Vector2, half: float) -> void:
	var ochre := gap.is_equal_approx(District.WINDOW) or gap.is_equal_approx(District.WINDOW_CT)
	var market := gap.is_equal_approx(District.WORKSHOPS) or gap.is_equal_approx(District.WORKSHOPS_LONG)
	var lintel := Vector3(0,3.342,0)
	var span := 2.0*half+0.41
	var hue := ADOBE if ochre else LIME
	var timber := Color(CEDAR,0.5)
	_box(_stone,lintel,Vector3(span,0.71,0.608),hue)
	_box(_wood,lintel+Vector3.DOWN*0.373,Vector3(span+0.104,0.194,0.741),timber)
	_box(_wood,lintel+Vector3.UP*0.34,Vector3(span+0.11,0.156,0.748),timber)
	_shell(Vector3(0,3.311,0),Vector3(span+0.12,0.971,0.794))
	# Short link names face their actual departure room. They cannot
	# stick through a neighbouring portal even when two mouths are close.
	var title := ""
	var tone := INDIGO
	if gap.is_equal_approx(District.WINDOW):
		title = "CT"
		_cracked_crown(half)
	elif gap.is_equal_approx(District.WINDOW_CT):
		title = "B  /  ОКНО"
	elif gap.is_equal_approx(District.DESCENT):
		title = "CT  /  СПУСК"
	elif gap.is_equal_approx(District.DESCENT_CT):
		title = "A  /  ШОРТ"
		tone = RED
	elif gap.is_equal_approx(District.WORKSHOPS):
		title = "ЛОНГ"
		tone = RED
	else:
		title = "ШОРТ"
		tone = RED
	if market:
		for j in 9:
			var p := Vector3((j-4)*0.419,3.844,0)
			_box(_wood,p,Vector3(0.411,0.057,1.08),Color(MARIGOLD if j%2 else LIME,0.25))
			_box(_wood,p+Vector3(0,-0.09,0.531),Vector3(0.411,0.182,0.036),Color(MARIGOLD if j%2 else LIME,0.25))
	var at := Vector3(0,3.331,0.319)
	_tile(_paint,at,2.578,0.545,CHALK)
	_tile(_paint,at+Vector3.BACK*0.012,2.455,0.466,tone)
	_word(title,at+Vector3.BACK*0.033,minf(0.281,2.10/title.length()),CHALK)

func _cracked_crown(half: float) -> void:
	# Two remnants of a rough arch. The central break admits the sky.
	for side: int in [-1,1]:
		for i in 4:
			var p := Vector3(side*(half-0.032-0.352*i),3.746,0)
			var h := 1.348-0.257*i-0.091*posmod(side+i,3)
			_box(_stone,p+Vector3.UP*(h*0.5),Vector3(0.369,h,0.587),ADOBE.darkened(0.045*i))
			_box(_stone,p+Vector3.UP*h,Vector3(0.362,0.145,0.664),WORN,Basis(Vector3.BACK,-side*0.11))
		for y: float in [1.32,2.16]:
			_tile(_paint,Vector3(side*(half+0.116),y,0.388),0.17,0.054,LOAM)

# Broken laths around the high cut in the tunnel, not across the exit.
# Keep the middle open to the same sun used for the rest of the map.
func skylight() -> void:
	for end: int in [-1,1]:
		var z := 3.5+end*1.54
		_wood.box(Vector3(-25,5.292,z),Vector3(6.31,0.134,0.221),Color(CEDAR,0.5))
		for j in 10:
			if (j+end)%4==0: continue
			var x := -27.747+j*0.613
			var reach := 0.37+0.154*posmod(j*7+end*2,5)
			var slope := Basis(Vector3.RIGHT,-end*(0.092+0.044*(j%3)))
			var p := Vector3(x,5.144-reach*0.088,z-end*(reach*0.5))
			_wood.box(p,Vector3(0.28,0.062,reach),CEDAR.lightened(0.055*(j%3)),slope)
		_cell._lens_box(Vector3(-25,5.165,z-end*0.42),Vector3(6.34,0.45,1.24))

# A sequence of front-facing strips forms a pointed arch. The centre
# opens onto a coloured pane, never a false through-door at actor height.
func _lancet(p: Vector3, half: float, upright: float, rise: float, frame: Color, inset: Color) -> void:
	var spring := p+Vector3.UP*upright
	_tile(_paint,p+Vector3.UP*(upright*0.5),half*2.0,upright,inset)
	var band := clampf(half*0.121,0.072,0.168)
	for side: int in [-1,1]:
		var edge := p+Vector3(side*(half+band*0.50),upright*0.5,0.019)
		_box(_stone,edge,Vector3(band,upright,0.103),frame)
		_box(_stone,edge+Vector3.UP*(upright*0.5),Vector3(band*1.77,band*0.886,0.146),frame)
	var low := Vector3(half,0,0)
	var outer := Vector3(half+band,0,0.056)
	for i in 6:
		var t := (i+1)/6.0
		var inward := maxf(0.002,1.0-t*t*(1.42-0.42*t))
		var high := Vector3(half*inward,rise*t,0)
		var upper := Vector3((half+band)*inward,(rise+band*1.19)*t,0.056)
		var left := Vector3(-1,1,1)
		_quad(_paint,spring+low*left,spring+low,spring+high,spring+high*left,inset)
		var shade := frame.darkened(0.022*(i%3))
		_quad(_stone,spring+low,spring+outer,spring+upper,spring+high,shade)
		_quad(_stone,spring+high*left,spring+upper*left,spring+outer*left,spring+low*left,shade)
		low = high
		outer = upper
	_box(_stone,p,Vector3(2.0*(half+band)+0.102,band,0.184),frame)
	_tile(_paint,p+Vector3(0,0.5*(upright+rise),0.012),band*0.46,upright+rise,frame)
	_tile(_paint,spring+Vector3.BACK*0.014,half*2.0,band*0.48,frame)

# Shallow glazed geometric bands. No transparent panels or freestanding
# dressing on the lane. Each diagonal is a single visible face.
func _fret(p: Vector3, span: float, count: int, hue: Color) -> void:
	var pitch := span/count
	_tile(_paint,p,span,pitch*0.89,hue.darkened(0.27))
	for i in count:
		var q := p+Vector3(pitch*(i+0.5-count*0.5),0,0.009)
		var x := Vector3.RIGHT*pitch*0.437
		var y := Vector3.UP*pitch*0.386
		_quad(_stone,q-x,q-y,q+x,q+y,LIME)
		q.z += 0.008
		_quad(_paint,q-x*0.669,q-y*0.669,q+x*0.669,q+y*0.669,hue)

func _arrow(p: Vector3, side: int, shade: Color) -> void:
	var tail := p+Vector3(-0.09*side,0,0)
	_tile(_paint,tail,0.78,0.077,shade)
	for up: int in [-1,1]:
		var q := p+Vector3(side*0.327,0,0)
		_bar(_paint,q,q+Vector3(-side*0.287,up*0.247,0),0.073,0.026,shade)

# Secondary wing on the eastern terrace. A quiet white wall at eye
# level, jade screens and a roof garden above the original hotel.
func hotel_wing(span: float, h: float) -> void:
	var ledge := Vector3(0,3.151,0.37)
	_box(_stone,ledge,Vector3(span,0.337,0.782),CHALK)
	_box(_paint,ledge+Vector3(0,-0.146,0.372),Vector3(span,0.061,0.062),AZURE)
	_shell(ledge+Vector3.UP*0.361,Vector3(span,1.237,0.804))
	for i in 4:
		var x := (i-1.5)*span*0.228
		_lancet(Vector3(x,3.354,0.076),1.136,2.104,1.57,CHALK,GLASS)
		for side: int in [-1,1]:
			var p := Vector3(x+side*0.807,4.412,0.109)
			_tile(_wood,p,0.337,2.024,AZURE)
			for j in 6:
				_tile(_wood,p+Vector3(0,(j-2.5)*0.303,0.013),0.274,0.173,INDIGO)
	for edge: int in [-1,1]:
		var q := Vector3(edge*(span*0.5-0.32),4.116,0.083)
		_box(_stone,q,Vector3(0.562,7.408,0.208),CHALK)
		for j in 4:
			_box(_paint,Vector3(q.x,3.84+j*0.793,0.221),
				Vector3(0.223,0.223,0.043),AZURE,Basis(Vector3.BACK,PI/4))
	_fret(Vector3(0,3.664,0.706),span-0.42,19,INDIGO)
	_box(_paint,Vector3(0,4.031,0.718),Vector3(span-0.327,0.081,0.092),AZURE)
	_box(_stone,Vector3(0,h-0.34,0.181),Vector3(span,0.223,0.547),LIME)
	# Plant boxes and crenels above the street make the roof legible from Long.
	for i in 5:
		var x := (i-2)*span*0.209
		_box(_stone,Vector3(x,h+0.238,-0.656),Vector3(2.296,0.672,1.327),LIME)
		_box(_paint,Vector3(x,h+0.581,-0.656),Vector3(2.348,0.092,1.378),AZURE)
		if i%2: _fan(Vector3(x,h+0.603,-0.835),1.04)
	# A broad painted site plate; the passage around it remains unbroken.
	var p := Vector3(-span*0.212,1.887,0.135)
	_tile(_stone,p,2.335,1.95,CHALK)
	_tile(_paint,p+Vector3.BACK*0.021,2.164,1.779,RED)
	_word("A",p+Vector3.BACK*0.046,1.233,CHALK)

func _fan(p: Vector3, scale_m: float) -> void:
	for i in 9:
		var yaw := Basis(Vector3.UP,i*TAU/9.0)
		var tip := p+(yaw.z*0.919+Vector3.UP*(0.658+0.325*(i%3)))*scale_m
		var elbow := p.lerp(tip,0.62)+Vector3.UP*0.343*scale_m
		var w := yaw.x*0.16*scale_m
		var hue := Color("#6a784d").darkened((i%3)*0.12)
		_quad(_wood,p,elbow-w,tip,elbow+w,hue)
		_quad(_wood,p,elbow+w,tip,elbow-w,hue)

# The west wall is a sun-baked workshop rather than another row of
# apartment shutters. Sealed blind arches and small slits read as masonry.
func citadel(span: float, h: float) -> void:
	var stone := ADOBE.lightened(0.16)
	for side: int in [-1,1]:
		var edge := side*span*0.372
		_box(_stone,Vector3(edge,h*0.5,0.093),Vector3(1.528,h,0.198),ADOBE)
		_box(_stone,Vector3(edge,h+0.328,-0.548),Vector3(1.58,1.221,1.42),ADOBE)
		_box(_stone,Vector3(edge,h+0.845,-0.521),Vector3(1.74,0.15,1.52),stone)
		for i in 3:
			_tile(_wood,Vector3(edge,3.915+0.496*i,0.207),0.206,0.295,LOAM)
		_tile(_stone,Vector3(edge,1.614,0.213),0.87,1.031,stone)
		_tile(_paint,Vector3(edge,1.614,0.223),0.693,0.838,INDIGO)
		_word("B",Vector3(edge,1.614,0.241),0.496,CHALK)
	for i in 3:
		var x := (i-1)*2.899
		_lancet(Vector3(x,2.68,0.036),0.823,1.153,0.96,stone,LOAM)
		var sill := Vector3(x,2.56,0.12)
		for s: int in [-1,1]:
			_tile(_wood,sill+Vector3(0.447*s,0.625,0.009),0.261,1.044,CEDAR)
	for i in 16:
		var x := (i-7.5)*0.563
		_tile(_stone,Vector3(x,1.13+0.049*(i%3),0.035),0.531,0.239,ADOBE.darkened(0.049*(i%4)))
	for j in 2:
		var beam := Vector3(0,2.243+j*0.147,0.133)
		_box(_wood,beam,Vector3(9.327,0.081,0.173),Color(CEDAR,0.50))

# Opposite sides of the quarter. These are painted directly on the
# frontage planes, so a breadcrumb is never an extra standing prop.
func junction(span: float, h: float, south: bool) -> void:
	var direction := -1 if south else 1
	var band := 2.834
	if south:
		# A faded, hand-built skyline mural doubles as a landmark for T.
		_tile(_stone,Vector3(0,2.764,0.041),8.662,3.546,LIME)
		_tile(_paint,Vector3(0,2.764,0.052),8.418,3.282,Color("#8faba8"))
		var sun := Vector3(-1.831,3.204,0.064)
		for j in 14:
			var a := TAU*j/14.0
			var b := TAU*(j+1)/14.0
			var u := Vector3(cos(a),sin(a),0)
			var v := Vector3(cos(b),sin(b),0)
			_quad(_stone,sun+u*0.012,sun+u*0.731,sun+v*0.731,sun+v*0.012,MARIGOLD)
		for j in 14:
			var x := (j-6.5)*0.599
			var y := 0.578+0.192*posmod(j*7,5)
			if j in [2,8,11]: y += 0.983
			_tile(_stone,Vector3(x,1.128+y*0.5,0.081),0.60,y,ADOBE.darkened(0.055*(j%3)))
			for s: int in [-1,1]:
				_tile(_paint,Vector3(x+0.151*s,0.86+y,0.093),0.126,0.221,LOAM)
		_tile(_paint,Vector3(2.404,3.407,0.117),1.196,1.291,INDIGO)
		_word("T",Vector3(2.404,3.407,0.134),0.782,CHALK)
	else:
		# Shaded freight office above CT, distinct from the white hotel.
		for j in 3:
			var x := (j-1)*2.814
			_lancet(Vector3(x,2.78,0.046),0.936,1.402,0.742,LIME,INDIGO)
			for k in 6:
				_tile(_wood,Vector3(x,2.967+k*0.209,0.074),1.712,0.088,AZURE)
		_box(_stone,Vector3(0,2.637,0.468),Vector3(8.168,0.211,1.029),LIME)
		_shell(Vector3(0,2.637,0.468),Vector3(8.168,0.216,1.063))
		_tile(_paint,Vector3(0,1.789,0.106),2.167,1.113,INDIGO)
		_word("CT",Vector3(0,1.789,0.134),0.683,CHALK)
		for i in 12:
			var x := (i-5.5)*0.639
			_tile(_wood,Vector3(x,2.651,0.999),0.602,0.132,Color(CEDAR,0.50))
	for side: int in [-1,1]:
		var x := span*0.383*side
		_direction(Vector3(x,1.984,0.069),side,side==direction)
		_box(_wood,Vector3(x,h-0.944,0.236),Vector3(band,0.146,0.688),Color(CEDAR,0.50))
		_fret(Vector3(x,3.376,0.072),band,5,AZURE if south else LOAM)
		# Low-contrast ventilation and rooftop fins in the skyline batch.
		for i in 3:
			var q := Vector3(x+(i-1)*0.732,h+0.364,-0.619)
			_box(_sky,q,Vector3(0.589,0.878,0.827),WORN)
			_box(_sky,q+Vector3.UP*0.439,Vector3(0.65,0.071,0.883),LIME)

func _direction(p: Vector3, side: int, east: bool) -> void:
	_tile(_stone,p,2.359,1.018,CHALK)
	_tile(_paint,p+Vector3.BACK*0.013,2.233,0.881,RED if east else INDIGO)
	_word("A" if east else "B",p+Vector3(-0.579*side,0,0.049),0.593,LIME)
	_arrow(p+Vector3(0.42*side,0,0.038),side,LIME)

func mid_wall(east: bool, height: float) -> void:
	var side := 1 if east else -1
	_direction(Vector3(0,1.901,0.066),side,east)
	var grille := Vector3(0,height-1.955,0.078)
	for i in 2:
		var x := i*1.606-0.803
		_lancet(grille+Vector3(x,-0.543,0),0.431,0.684,0.461,LIME,GLASS)
		for j in 3:
			_tile(_paint,grille+Vector3(x+0.18*(j-1),-0.153,0.063),0.044,0.983,ASH)
	for s: int in [-1,1]:
		_box(_wood,Vector3(1.452*s,2.604,0.166),Vector3(0.115,0.134,0.314),CEDAR)
	_box(_wood,Vector3(0,2.725,0.252),Vector3(3.229,0.136,0.557),Color(CEDAR,0.50))
	_shell(Vector3(0,2.725,0.252),Vector3(3.229,0.183,0.585))

func parapet(span: float, h: float) -> void:
	# A lower, solid skyline down the catwalk. No sight through a gap
	# that does not exist in the plan's planar line-of-sight model.
	_fret(Vector3(0,h-0.834,0.051),span-0.415,17,INDIGO)
	for edge: int in [-1,1]:
		var x := edge*(span*0.5-0.62)
		_box(_stone,Vector3(x,1.687,0.082),Vector3(0.461,3.381,0.181),LIME)
		_box(_stone,Vector3(x,h+0.087,-0.207),Vector3(0.597,0.316,0.707),CHALK)
	for i in 7:
		var p := Vector3((i-3)*1.066,1.151,0.076)
		_tile(_paint,p,0.728,0.196,AZURE if i%2 else LIME)

func repair_shop(span: float) -> void:
	var width := minf(4.44,span-0.678)
	_box(_stone,Vector3(0,1.199,0.047),Vector3(width+0.28,2.41,0.159),WORN)
	_tile(_paint,Vector3(0,1.173,0.145),width,2.329,INK)
	for i in 12:
		var p := Vector3(0,0.145+0.186*i,0.157)
		_tile(_paint,p,width-0.047,0.162,INDIGO.lightened(0.033*(i%3)))
	_tile(_paint,Vector3(0,2.799,0.141),width,0.651,LIME)
	_word("МАСТЕРСКИЕ",Vector3(0,2.799,0.166),0.297,INDIGO)
	for i in 7:
		var p := Vector3((i-3)*width/7.0,3.276,0.567)
		_box(_wood,p,Vector3(width/7.0,0.067,1.142),
			Color(LIME if i%2 else MARIGOLD,0.25),Basis(Vector3.RIGHT,0.122))
	_shell(Vector3(0,3.244,0.558),Vector3(width,0.233,1.167))

# A coloured key on the inner ring distinguishes the three pairs of
# doors without changing the navigable gap or the timber leaf outlines.
func gate_tile(door: Array) -> void:
	var axis: Vector2 = door[2]
	var p: Vector2 = door[1]
	var origin := Vector3(p.x,District.grade(p),p.y)
	var hue := INDIGO if door[0]==3 else (RED if door[0]==10 else AZURE)
	var r: float = District.LANES[door[0]][2]-0.025
	for side: int in [-1,1]:
		var bearing := atan2(axis.x,axis.y)+(PI if side<0 else 0.0)
		_axes = Transform3D(Basis(Vector3.UP,bearing),origin)
		var c := Vector3(0,2.67,0.383)
		for j in 15:
			var a := Vector3(cos(PI*j/15.0),sin(PI*j/15.0),0)
			var b := Vector3(cos(PI*(j+1)/15.0),sin(PI*(j+1)/15.0),0)
			_quad(_paint,c+a*(r+0.099),c+a*(r+0.232),c+b*(r+0.232),c+b*(r+0.099),hue)
			var mid := c+(a+b)*0.5*(r+0.166)+Vector3.BACK*0.008
			var spin := Basis(Vector3.BACK,PI*(j+0.5)/15.0+PI/4)
			_paint._panel(_axes*mid,_axes.basis*spin.x*0.038,_axes.basis*spin.y*0.038,MARIGOLD if j%2 else LIME)

# Read the direction of Mid against the sky even from a low camera.
# Both battered towers stand strictly inside the two inaccessible blocks.
func skyline() -> void:
	_tower(Vector3(-5.96,0,-7.42),1.64,10.31,ADOBE)
	_tower(Vector3(8.15,0,-6.76),1.12,8.43,LIME)
	_cell._wire(Vector3(-5.48,9.663,-5.877),Vector3(8.15,8.279,-5.623),0.93,0.018)
	_cell._wire(Vector3(-5.48,9.515,-5.877),Vector3(8.15,8.153,-5.623),1.104,0.021)

func _tower(p: Vector3, r: float, h: float, clay: Color) -> void:
	var cap := p+Vector3.UP*h
	_sky.box(cap,Vector3(2*r+0.163,0.316,2*r+0.163),clay)
	_sky.box(cap+Vector3.UP*0.181,Vector3(2*r+0.32,0.081,2*r+0.32),LIME)
	_sky.box(cap-Vector3.UP*1.691,Vector3(2*r+0.14,0.142,2*r+0.14),clay.darkened(0.223))
	for i in 4:
		_axes = Transform3D(Basis(Vector3.UP,i*PI*0.5),p)
		var w := r+0.137
		_quad(_sky,Vector3(-w,0,w),Vector3(w,0,w),Vector3(r,h,r),Vector3(-r,h,r),clay)
		for j in 3:
			var x := r*0.531*(j-1)
			_tile(_sky,Vector3(x,h-0.927,r+0.036),0.21,0.743,LOAM)
			_tile(_sky,Vector3(x,h-0.927,r+0.047),0.129,0.596,INK)
			_box(_sky,Vector3(x,h+0.437,r-0.205),Vector3(r*0.287,0.432,0.369),clay)
			_box(_sky,Vector3(x,h+0.686,r-0.205),Vector3(r*0.229,0.108,0.278),clay.lightened(0.077))
		# Buttresses catch a second tone at the corners.
		_box(_sky,Vector3(-r+0.148,h-0.841,r-0.136),Vector3(0.393,2.356,0.407),clay.darkened(0.062))
		_box(_sky,Vector3(-r+0.148,h+0.482,r-0.136),Vector3(0.318,0.473,0.339),clay)

# Each patch replaces a solid chipped brick with two irregular,
# coplanar quads; the plaster needs neither a back nor side walls.
func flake(x: float, y: float, width: float, index: int, hue: Color) -> void:
	var p := Vector3(x,y,0.011)
	var v := 0.039+0.009*posmod(index,5)
	var a := p+Vector3(-width*0.567,-v,0)
	var b := p+Vector3(-width*0.144,-v*0.72,0)
	var c := p+Vector3(width*0.473,-v*1.082,0)
	var d := p+Vector3(width*0.652,v*0.871,0)
	var e := p+Vector3(width*0.083,v*1.339,0)
	var f := p+Vector3(-width*0.429,v*0.736,0)
	_quad(_stone,a,b,e,f,hue)
	_quad(_stone,b,c,d,e,hue.lightened(0.019*(index%3)))

# Small antique grilles on side alleys rather than repeating the plaza
# shutters on every wall. Relief and lattice use front faces, not a row
# of closed boxes with unseen back faces.
func grille(x: float, h: float, tone: Color) -> void:
	var p := Vector3(x,h,0.074)
	_box(_stone,p,Vector3(1.243,1.536,0.168),LIME)
	_tile(_paint,p+Vector3.BACK*0.093,1.052,1.322,GLASS)
	for j in 5:
		_tile(_wood,p+Vector3((j-2)*0.188,0,0.118),0.036,1.319,Color(CEDAR,0.45))
	for s: int in [-1,1]:
		_tile(_wood,p+Vector3(0,0.373*s,0.136),1.063,0.076,tone)
		_box(_stone,p+Vector3(0,0.73*s,0.032),Vector3(1.318,0.106,0.256),LIME)
	_fret(p+Vector3.BACK*0.151,1.024,3,tone)
