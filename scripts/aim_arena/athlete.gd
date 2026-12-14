extends Node3D
## Original, anonymous characters. Local +X faces the other athlete. The
## mesh is assembled once, and only the pose changes during each replay.
const Geo = preload("res://scripts/aim_arena/geometry.gd")
const Cosmetic = preload("res://scripts/aim_arena/cosmetic.gd")
const BLACK := Color("#121417")
const LEATHER := Color("#252626")
const DARK := Color("#313439")
const GUNMETAL := Color("#666865")
const SKIN := Color("#b37b5e")
const LIGHT := Color("#d2b698")

# Two fixed contact shapes. Per-actor fading/pose uses instance overrides,
# never changes the plane, its base material or its radial texture.
static var _shadow_meshes := {}


# Constant local axes of the two mirrored poses. These contain no model,
# scale, live prop, skeleton or actor references. Each invocation still
# selects the current handedness and silhouette and applies the live pose.
class PoseAxes:
	var neck: Basis
	var regular: Array[Transform3D] = []
	var compact: Array[Transform3D] = []

	func _init(facing: float) -> void:
		neck = Basis(Vector3.UP,-facing*0.29)
		for i in 2:
			var close := i == 0
			var side := facing if close else -facing
			var socket := Vector3(-0.089,-0.029,side*0.029) if close else Vector3(0.139,-0.007,side*0.019)
			var rotate := Basis(Vector3.BACK,0.14 if close else -0.611)
			regular.append(Transform3D(rotate,socket))
			socket = Vector3(-0.052,-0.029,side*0.031) if close else Vector3(-0.016,-0.024,side*0.029)
			rotate = Basis(Vector3.BACK,0.163 if close else -0.29)
			compact.append(Transform3D(rotate,socket))


static var _positive_axes := PoseAxes.new(1.0)
static var _negative_axes := PoseAxes.new(-1.0)
# Keep the axis-angle constructor's exact signed-zero entries.
static var _roll_positive_zero := Basis(Vector3.RIGHT,0.0)
static var _roll_negative_zero := Basis(Vector3.RIGHT,-0.0)
static var _yaw_positive_zero := Basis(Vector3.UP,0.0)
static var _yaw_negative_zero := Basis(Vector3.UP,-0.0)

var shirt: Color
var trousers: Color
var vest: Color
var band: Color
var webbing: Color
var home: bool
var near_side := 1.0

var body: MeshInstance3D
var helmet: MeshInstance3D
var marker := Cosmetic.new()
var feet: Array[MeshInstance3D] = []
var gaiters: Array[MeshInstance3D] = []
var shins: Array[MeshInstance3D] = []
var thighs: Array[MeshInstance3D] = []
var arms: Array[MeshInstance3D] = []
var sleeves: Array[MeshInstance3D] = []
var gloves: Array[MeshInstance3D] = []
var contacts: Array[MeshInstance3D] = []

# The walking presentation can supply a final local carry for this pose.
# Wrist, elbow and shoulder calculations always stay in uncarried space.
var _carry_arms := false
var _upright_stride := false
var _arm_carry := Transform3D.IDENTITY
# Uncarried transforms for the current stride solve, never previous-frame
# state. Direct AIM and late falls still publish their nodes immediately.
var _torso_local := Transform3D.IDENTITY
var _head_local := Transform3D.IDENTITY
var _prop_local := Transform3D.IDENTITY
# Set only around a stock Runner.build; AIM has no batch.
var _cold_contours: Geo.StockContours

# Markers in local space, projected only for the short overlay FX.
var tip: Vector3
var target: Vector3


func build(player: bool, mode: String) -> void:
	home = player
	shirt = Color("#364e63") if home else Color("#8d513a")
	trousers = Color("#333f4b") if home else Color("#746955")
	vest = Color("#2f353a") if home else Color("#443a30")
	band = Color("#3677a3") if home else Color("#bb5237")
	webbing = Color("#50575a") if home else Color("#766047")
	body = _body()
	helmet = _helmet()
	add_child(marker)
	marker.show_class(mode, band)
	_pair(feet, _shoe())
	_pair(shins, _shin())
	_pair(gaiters, _gaiter())
	_pair(thighs, _thigh())
	_pair(arms, _arm())
	_pair(sleeves, _sleeve())
	_pair(gloves, _glove())
	_pair(contacts, _shadow(Vector2(0.455, 0.257), 0.96))
	var soft := _shadow(Vector2(1.62, 0.625), 0.40)
	soft.position = Vector3(-0.02, 0.009, 0.02)
	soft.rotation.y = -0.07


func _pair(parts: Array[MeshInstance3D], piece: MeshInstance3D) -> void:
	parts.append(piece)
	var other := MeshInstance3D.new()
	other.mesh = piece.mesh
	other.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(other)
	parts.append(other)


func _uniform_piece(group: int) -> Geo:
	var piece := Geo.new()
	if _cold_contours!=null:
		piece._stock = _cold_contours
		piece._stock_piece = group*2+int(home)
	return piece


func _body() -> MeshInstance3D:
	var m := _uniform_piece(1)
	m.loft([[-0.109,0.071,0.110,-0.019],[-0.065,0.127,0.178,-0.019],[0.021,0.127,0.175,-0.010],[0.089,0.121,0.143]], trousers,14,0.84,0.5)
	m.loft([[0.046,0.135,0.163],[0.072,0.138,0.178],[0.133,0.133,0.174],[0.221,0.136,0.185],[0.307,0.152,0.202],[0.45,0.128,0.211],[0.512,0.099,0.159],[0.539,0.065,0.096]], shirt,16,0.83,0.64)
	m.loft([[0.008,0.142,0.178,-0.006],[0.017,0.152,0.188,-0.005],[0.067,0.150,0.185,-0.005],[0.076,0.139,0.176]], LEATHER,18,0.78)
	m.box(Vector3(0.147,0.043,0),Vector3(0.021,0.048,0.082),GUNMETAL)
	m.box(Vector3(0.159,0.043,0),Vector3(0.008,0.032,0.067),vest)
	# Fitted layered carrier on the navy coat, shorter canvas vest over
	# the russet overshirt. Lower edge, stitched pockets and webbing.
	var edge := 0.123 if home else 0.185
	m.loft([[edge-0.027,0.132,0.155],[edge-0.008,0.159,0.178],[edge+0.009,0.156,0.187],[0.315,0.172,0.201],[0.392,0.162,0.218],[0.467,0.143,0.197],[0.509,0.102,0.131]], vest,14,0.68,0.13)
	m.loft([[edge,0.163,0.181],[edge+0.019,0.166,0.186]],BLACK,16,0.67)
	for i in 3:
		var z := (i-1)*0.103
		m.box(Vector3(0.164,edge+0.090,z),Vector3(0.062,0.134,0.099),vest.darkened(0.13))
		m.box(Vector3(0.184,edge+0.130,z),Vector3(0.047,0.060,0.104),webbing)
		m.box(Vector3(0.200,edge+0.085,z),Vector3(0.008,0.059,0.027),vest.lightened(0.09))
		m.box(Vector3(0.209,edge+0.070,z),Vector3(0.009,0.014,0.021),BLACK)
	m.box(Vector3(0.161,0.395,0),Vector3(0.018,0.058,0.183),BLACK)
	if home:
		for i in 5:
			m.box(Vector3(0.173,0.394,(i-2)*0.028),Vector3(0.009,0.029,0.018),Color("#aaa99a"))
	m.loft([[0.449,0.085,0.090],[0.557,0.087,0.091,0.035],[0.654,0.069,0.074,0.044]],BLACK,14)
	m.loft([[0.473,0.137,0.168],[0.512,0.144,0.143,0.010],[0.550,0.114,0.125,0.028]],shirt,16,0.83,0.54)
	# A compact back panel without the blocky silhouette of a hard case.
	m.loft([[edge+0.025,0.021,0.126,-0.147],[edge+0.060,0.046,0.155,-0.163],[0.365,0.056,0.159,-0.166],[0.464,0.041,0.139,-0.134],[0.475,0.025,0.097,-0.115]],vest,12,0.58,0.20)
	for s in [-1,1]:
		for i in 4:
			var y := 0.197 + i * 0.046
			m.box(Vector3(-0.025,y,s*(0.187 + i*0.003)),Vector3(0.175,0.018,0.013),webbing.darkened(0.141))
			m.box(Vector3(-0.217,y+0.026,s*0.071),Vector3(0.013,0.021,0.131),webbing)
		var flap := Basis(Vector3.BACK,0.06)
		m.box(Vector3(-0.084,0.043,0.177 * s),Vector3(0.113,0.131,0.061),vest,flap)
		m.box(Vector3(-0.084,0.075,0.201 * s),Vector3(0.116,0.048,0.026),webbing,flap)
		m.box(Vector3(-0.084,0.031,0.211 * s),Vector3(0.033,0.065,0.009),LEATHER)
		m.box(Vector3(-0.084,0.028,0.218 * s),Vector3(0.021,0.014,0.004),GUNMETAL)
		# Woven side panel and a short zip pull.
		var dark := vest.darkened(0.12)
		m.box(Vector3(-0.085,0.184,s*0.191),Vector3(0.076,0.151,0.043),dark,Basis(Vector3.BACK,-0.067))
		m.box(Vector3(-0.087,0.224,s*0.213),Vector3(0.080,0.044,0.009),webbing)
		m.box(Vector3(-0.085,0.197,s*0.221),Vector3(0.016,0.036,0.008),LEATHER)
		m.box(Vector3(-0.090,0.165,s*0.218),Vector3(0.009,0.023,0.007),GUNMETAL)
		for j in 3:
			m.box(Vector3(0.039+j*0.026,0.236,s*0.191),Vector3(0.019,0.123,0.013),dark)
			m.box(Vector3(0.039+j*0.026,0.214,s*0.199),Vector3(0.012,0.068,0.006),webbing)
		m.bar(Vector3(-0.157,0.401,s*0.129),Vector3(-0.097,0.494,s*0.130),0.041,0.076,webbing)
		m.bar(Vector3(-0.106,0.495,s*0.130),Vector3(0.079,0.511,s*0.130),0.042,0.076,webbing)
		m.bar(Vector3(0.080,0.510,s*0.130),Vector3(0.140,0.393,s*0.130),0.038,0.072,webbing)
		m.box(Vector3(0.112,0.466,s*0.129),Vector3(0.045,0.038,0.079),LEATHER,Basis(Vector3.BACK,0.43))
	if home:
		# Soft collar, narrow communication lead and shoulder radio.
		m.loft([[0.507,0.113,0.133,0.021],[0.518,0.117,0.127,0.024],[0.545,0.105,0.111,0.031],[0.564,0.081,0.093,0.042]],DARK,16,0.79,0.36)
		for s in [-1,1]:
			m.box(Vector3(-0.139,0.392,s*0.157),Vector3(0.058,0.166,0.046),LEATHER)
			m.bar(Vector3(-0.135,0.442,s*0.151),Vector3(-0.17,0.592,s*0.15),0.008,0.008,BLACK)
			m.bar(Vector3(-0.159,0.439,s*0.174),Vector3(-0.209,0.376,s*0.177),0.009,0.007,BLACK)
			m.bar(Vector3(-0.209,0.376,s*0.177),Vector3(-0.201,0.309,s*0.177),0.009,0.007,BLACK)
			m.bar(Vector3(-0.201,0.309,s*0.177),Vector3(-0.166,0.290,s*0.155),0.009,0.007,BLACK)
			m.box(Vector3(-0.143,0.426,s*0.184),Vector3(0.039,0.021,0.008),webbing)
	else:
		# Folded scarf, ochre ridges and dark seams.
		for i in 6:
			var y := 0.472 + 0.017 * i
			var x := 0.017 + i * 0.003
			var r := 0.155 - i * 0.009
			var stripe := Color("#a48459") if i%2 else Color("#80613d")
			m.loft([[y-0.018,r-0.019,r-0.024,x],[y,r,r-0.009,x],[y+0.013,r-0.002,r-0.013,x+0.002],[y+0.022,r-0.020,r-0.016,x]],stripe,14,0.96,1.3)
		m.bar(Vector3(0.169,0.332,0),Vector3(0.151,0.5,0),0.045,0.072,Color("#94744a"))
		for s in [-1,1]:
			for i in 6:
				m.bar(Vector3(-0.109+i*0.036,0.535,0.093*s),Vector3(-0.066+i*0.021,0.476,0.141*s),0.008,0.008,Color("#614429"))
			m.box(Vector3(-0.185,0.399,0.159*s),Vector3(0.034,0.092,0.012),Color("#a04635"))
			m.bar(Vector3(-0.145,0.390,0.195*s),Vector3(-0.091,0.251,0.224*s),0.029,0.009,webbing)
	return m.attach(self)


func _helmet() -> MeshInstance3D:
	var m := Geo.new()
	var lens := Geo.new()
	# Narrow chin, cheek, brow, forehead and rounded crown.
	var mask := Color("#222b33") if home else Color("#282725")
	m.loft([[-0.136,0.047,0.054,0.039],[-0.121,0.077,0.070,0.031],[-0.098,0.090,0.080,0.023],[-0.070,0.101,0.090,0.016],[-0.048,0.109,0.090,0.007],[-0.018,0.101,0.091],[0.031,0.104,0.091,-0.003],[0.076,0.101,0.089,-0.007],[0.111,0.085,0.071,-0.011],[0.136,0.046,0.039,-0.015],[0.143,0.012,0.011,-0.015]],mask,18,0.92,0.18)
	# Textile face covering, exposed upper cheeks behind shaded lenses.
	m.loft([[-0.049,0.071,0.084,0.036],[-0.022,0.066,0.088,0.045],[0.024,0.068,0.086,0.039],[0.039,0.060,0.079,0.036]],SKIN,14,0.82)
	m.loft([[-0.115,0.057,0.065,0.052],[-0.088,0.070,0.077,0.052],[-0.067,0.074,0.086,0.047],[-0.046,0.075,0.089,0.047],[-0.025,0.067,0.085,0.051],[-0.019,0.058,0.075,0.052]],mask,16,0.80,0.47)
	m.loft([[-0.062,0.020,0.024,0.117],[-0.033,0.023,0.019,0.119],[-0.006,0.012,0.011,0.105]],mask,9)
	m.loft([[0.026,0.104,0.091],[0.042,0.112,0.094,-0.001],[0.061,0.108,0.092,-0.004]], mask,18,1.0,0.39)
	if home:
		var paint := Color("#404d56")
		m.loft([[-0.028,0.078,0.093,-0.052],[0.011,0.109,0.113,-0.029],[0.061,0.126,0.116,-0.013],[0.100,0.113,0.106,-0.012],[0.133,0.083,0.081,-0.010],[0.150,0.049,0.047,-0.007],[0.156,0.014,0.016]],paint,18)
		m.loft([[0.026,0.136,0.118,-0.010],[0.044,0.138,0.119,-0.010],[0.053,0.125,0.115,-0.011]],LEATHER,18)
		m.box(Vector3(0.123,0.081,0),Vector3(0.018,0.046,0.063),LEATHER,Basis(Vector3.BACK,0.39))
		m.box(Vector3(0.118,0.049,0),Vector3(0.064,0.016,0.139),paint,Basis(Vector3.BACK,-0.13))
	else:
		m.loft([[0.039,0.107,0.095,-0.002],[0.062,0.108,0.097,-0.003],[0.103,0.091,0.078,-0.007],[0.132,0.058,0.051,-0.006],[0.143,0.014,0.014,-0.010]],Color("#242422"),18,1.0,0.37)
		m.loft([[0.039,0.113,0.096],[0.048,0.114,0.1],[0.056,0.108,0.098]],Color("#353532"),18,1.0,0.22)
		m.loft([[-0.129,0.052,0.056,0.023],[-0.116,0.085,0.074,0.021],[-0.104,0.092,0.076,0.020]],Color("#343432"),18,0.94,0.34)
	for s in [-1,1]:
		var ey := Basis(Vector3.UP, -s*0.42)
		m.box(Vector3(0.101,0.003,s*0.044),Vector3(0.038,0.053,0.088),BLACK,ey)
		lens.box(Vector3(0.117,0.002,s*0.046),Vector3(0.016,0.042,0.079),Color("#27363c") if home else Color("#513b27"),ey)
		lens.box(Vector3(0.125,0.014,s*0.049),Vector3(0.003,0.004,0.056),Color("#8f998b"),ey)
		m.bar(Vector3(0.087,0.012,0.084*s),Vector3(-0.034,0.026,0.096*s),0.012,0.014,BLACK)
		if home:
			m.loft([[-0.065,0.024,0.013,-0.006,s*0.104],[-0.039,0.045,0.021,-0.014,s*0.106],[0.021,0.043,0.018,-0.020,s*0.105],[0.049,0.024,0.013,-0.025,s*0.105]],LEATHER,12)
			m.box(Vector3(-0.01,-0.011,0.123*s),Vector3(0.057,0.061,0.012),Color("#414a48"),Basis(Vector3.BACK,0.13))
			m.bar(Vector3(-0.019,-0.034,0.128*s),Vector3(0.078,-0.085,0.084*s),0.007,0.006,BLACK)
			m.box(Vector3(0.084,-0.084,s*0.080),Vector3(0.023,0.013,0.015),LEATHER)
			m.box(Vector3(-0.007,0.074,0.109*s),Vector3(0.118,0.028,0.014),LEATHER)
			for i in 3:
				lens.box(Vector3(-0.042+i*0.034,0.075,0.118*s),Vector3(0.008,0.007,0.005),GUNMETAL)
		else:
			m.bar(Vector3(-0.068,0.031,0.078*s), Vector3(-0.094,-0.063,0.058*s),0.005,0.009,DARK)
			m.bar(Vector3(-0.035,-0.074,0.082*s),Vector3(0.062,-0.054,0.088*s),0.006,0.006,LEATHER)
	var piece := m.attach(self)
	lens.attach(piece,"chrome")
	return piece


func _arm() -> MeshInstance3D:
	var m := _uniform_piece(3)
	m.loft([[-0.09,0.052,0.052],[0,0.078,0.080],[0.098,0.075,0.073],[0.152,0.081,0.078],[0.181,0.073,0.070],[0.237,0.089,0.084],[0.30,0.078,0.075],[0.43,0.095,0.091],[0.55,0.094,0.095],[0.63,0.091,0.090],[0.68,0.099,0.097],[0.85,0.101,0.098],[0.98,0.103,0.099],[1.125,0.092,0.092],[1.235,0.063,0.060],[1.264,0.034,0.031]],shirt,12,0.91,0.77)
	# Folded sleeve or elbow reinforcement, woven armband and plain shoulder panel.
	if home:
		m.loft([[-0.065,0.068,0.071],[0.043,0.088,0.087],[0.119,0.087,0.084],[0.164,0.082,0.081]],vest,12,0.86,0.44)
	else:
		for i in 3:
			var y := -0.075 + 0.075 * i
			m.loft([[y,0.077,0.075],[y+0.025,0.086,0.085],[y+0.082,0.085,0.082]],shirt.lightened(0.12 if i%2 else 0.04),12,0.94,1.1)
	m.loft([[0.342,0.095,0.093],[0.410,0.097,0.095],[0.466,0.096,0.095]],band,12,0.88,0.24)
	for s in [-1,1]:
		var tint := Color("#313e48") if home else Color("#673e2f")
		m.box(Vector3(0,0.821,0.098*s),Vector3(0.107,0.287,0.018),tint)
		m.box(Vector3(-0.002,0.608,0.093*s),Vector3(0.084,0.041,0.014),shirt.darkened(0.35))
	return m.attach(self)


func _sleeve() -> MeshInstance3D:
	var m := _uniform_piece(4)
	if home:
		m.loft([[-0.065,0.048,0.047],[0.039,0.064,0.060],[0.176,0.069,0.062],[0.216,0.056,0.056],[0.268,0.072,0.069],[0.318,0.066,0.063],[0.462,0.077,0.068],[0.619,0.082,0.076],[0.714,0.076,0.070],[0.768,0.085,0.076],[0.857,0.078,0.072],[0.967,0.081,0.077],[1.143,0.060,0.062],[1.178,0.040,0.044]],shirt,12,0.95,0.72)
		m.loft([[0.76,0.086,0.079],[0.812,0.087,0.080]],vest,12)
	else:
		m.loft([[-0.086,0.035,0.036],[0.044,0.046,0.042],[0.218,0.046,0.045],[0.361,0.052,0.047],[0.571,0.067,0.056,-0.005],[0.728,0.069,0.061,-0.010],[0.825,0.068,0.063,-0.010],[0.934,0.060,0.058],[1.068,0.056,0.056],[1.192,0.038,0.035]],SKIN,14)
		m.loft([[0.876,0.073,0.073],[0.926,0.079,0.078],[0.974,0.077,0.075],[1.132,0.071,0.069]],shirt.darkened(0.15),12,0.94,0.67)
	m.loft([[0.018,0.059,0.058],[0.137,0.071,0.065],[0.164,0.069,0.066]],LEATHER,12)
	m.loft([[0.124,0.071,0.067],[0.150,0.072,0.068]],webbing,12)
	return m.attach(self)


func _glove() -> MeshInstance3D:
	var m := Geo.new()
	var shade := Color("#313235") if home else Color("#594a39")
	# The cuff, palm, knuckles and thumb belong to a single small rigid
	# mitten, its attachment expressed in model space of the handheld prop.
	m.loft([[-0.064,0.027,0.023,-0.022],[-0.050,0.042,0.028,-0.017],
		[-0.018,0.054,0.032,-0.004],[0.017,0.050,0.031,0.001],
		[0.041,0.039,0.026,0.002],[0.046,0.027,0.015,0.002]],shade,12,0.85)
	for i in 4:
		var y := 0.030 - 0.018*i
		var r := 0.044 - 0.001*i
		m.loft([[y-0.011,0.013,0.014,r],[y-0.006,0.018,0.022,r],
			[y+0.006,0.017,0.023,r],[y+0.009,0.013,0.017,r]],shade.lightened(0.069),8,0.81)
	for s in [-1,1]:
		m.box(Vector3(-0.001,0.005,0.029*s),Vector3(0.042,0.034,0.008),webbing,Basis(Vector3.BACK,0.17))
		m.bar(Vector3(-0.027,0.013,0.017*s),Vector3(0.003,0.043,0.012*s),0.020,0.023,shade.lightened(0.093))
		m.box(Vector3(-0.014,-0.029,0.031*s),Vector3(0.043,0.015,0.009),shade.darkened(0.28))
	return m.attach(self)


func _thigh() -> MeshInstance3D:
	var m := _uniform_piece(5)
	m.loft([[-0.112,0.055,0.058],[-0.052,0.087,0.075],[0.076,0.085,0.080],[0.143,0.092,0.082],[0.185,0.083,0.078],[0.253,0.104,0.088],[0.302,0.097,0.092],[0.412,0.108,0.087],[0.539,0.112,0.096],[0.771,0.128,0.106],[0.848,0.120,0.102],[0.917,0.127,0.106],[1.035,0.109,0.099],[1.124,0.074,0.071]],trousers,12,0.84,0.82)
	if home:
		m.loft([[0.176,0.102,0.090],[0.218,0.105,0.092]],LEATHER,12)
		m.loft([[0.691,0.126,0.111],[0.753,0.131,0.113]],LEATHER,12,0.88)
	for s in [-1,1]:
		m.box(Vector3(-0.016,0.507,0.097*s),Vector3(0.139,0.293,0.069),trousers.darkened(0.13),Basis(Vector3.BACK,0.043))
		m.box(Vector3(-0.017,0.608,0.129*s),Vector3(0.143,0.107,0.021),trousers.lightened(0.074),Basis(Vector3.BACK,-0.067))
		for j in 2:
			m.box(Vector3(-0.055+0.076*j,0.559,0.141*s),Vector3(0.019,0.105,0.007),webbing if home else trousers.darkened(0.21))
	return m.attach(self)


# The soft transition follows the calf, not the rigid shoe. In a deep
# bend this closes the gap at the front of the cuff without sliding a sole.
func _gaiter() -> MeshInstance3D:
	var m := _uniform_piece(8)
	var cuff := trousers.darkened(0.183)
	m.loft([[-0.27,0.053,0.049],[0.061,0.062,0.055],[0.237,0.066,0.057],
		[0.506,0.072,0.062],[0.721,0.077,0.071],[0.8,0.070,0.065],[0.938,0.076,0.067],
		[1.013,0.071,0.063],[1.106,0.059,0.053]],cuff,12,0.81,0.64)
	m.loft([[0.623,0.077,0.072],[0.718,0.079,0.074]],cuff.lightened(0.071),12,0.86)
	return m.attach(self)


func _shin() -> MeshInstance3D:
	var m := _uniform_piece(6)
	m.loft([[0.031,0.051,0.046],[0.154,0.057,0.052],[0.192,0.063,0.056],[0.248,0.071,0.068],[0.264,0.075,0.070],[0.303,0.083,0.076],[0.370,0.079,0.073,-0.008],[0.493,0.094,0.079,-0.014],[0.622,0.091,0.074,-0.014],[0.689,0.098,0.079,-0.011],[0.759,0.084,0.075,-0.007],[0.84,0.079,0.071],[0.947,0.082,0.078],[1.038,0.078,0.075],[1.123,0.057,0.058]],trousers,12,0.94,0.82)
	if home:
		m.loft([[0.743,0.093,0.084],[0.797,0.090,0.084]],LEATHER,12)
		m.loft([[0.786,0.028,0.043,0.067],[0.825,0.034,0.059,0.073],[0.946,0.047,0.073,0.066],[1.091,0.038,0.064,0.069],[1.142,0.025,0.049,0.066]],vest,12,0.66)
		for i in 3:
			m.bar(Vector3(0.107,0.892+i*0.064,-0.045),Vector3(0.107,0.892+i*0.064,0.045),0.010,0.020,webbing)
	return m.attach(self)


# A last swept from heel to toe, with a low curved toe, a recessed arch,
# a layered heel, ribbed side wall and a separate padded leather collar.
# Local origin is the centre of ground contact under the ankle.
func _shoe() -> MeshInstance3D:
	var m := Geo.new()
	var boot := Color("#363638") if home else Color("#72553f")
	var rubber := Color("#191b1d") if home else Color("#362e28")
	var lining := Color("#4b4c4a") if home else Color("#92745a")
	var facing := boot.darkened(0.17)
	var lace := Color("#70736d") if home else Color("#b49973")
	m.cross_sections([
		[-0.086, 0.006, 0.034, 0.028], [-0.079, 0.015, 0.049, 0.024],
		[-0.055, 0.017, 0.060, 0.024], [-0.012, 0.016, 0.061, 0.025],
		[0.015, 0.011, 0.057, 0.033], [0.040, 0.010, 0.056, 0.034],
		[0.073, 0.015, 0.062, 0.024], [0.126, 0.014, 0.067, 0.022],
		[0.174, 0.013, 0.062, 0.025], [0.203, 0.012, 0.044, 0.034],
		[0.215, 0.009, 0.021, 0.041]], rubber, 12, 0.55)
	# Tread ends meet the floor in two groups under the heel and forefoot.
	for x in [-0.065, -0.037, -0.013, 0.082, 0.108, 0.132, 0.156, 0.178]:
		var radius := 0.055 if x < 0 else (0.054 if x > 0.16 else 0.061)
		var rise := 0.005 if x > 0.16 else 0.0
		for s in [-1, 1]:
			m.box(Vector3(x,0.008+rise,s*radius*0.52),Vector3(0.018,0.016,radius),rubber.darkened(0.19),Basis(Vector3.UP,s*0.14))
	m.cross_sections([
		[-0.084,0.006,0.045,0.039],[-0.067,0.007,0.060,0.039],
		[-0.026,0.007,0.062,0.039],[0.033,0.007,0.060,0.044],
		[0.088,0.006,0.064,0.038],[0.134,0.006,0.068,0.034],
		[0.175,0.007,0.062,0.037],[0.203,0.008,0.045,0.044],
		[0.216,0.007,0.017,0.053]],lining.darkened(0.13),12,0.61)
	m.cross_sections([
		[-0.080,0.037,0.039,0.086],[-0.064,0.059,0.057,0.097],
		[-0.023,0.072,0.063,0.106],[0.018,0.072,0.061,0.105],
		[0.053,0.052,0.059,0.091],[0.086,0.038,0.059,0.074],
		[0.123,0.028,0.066,0.062],[0.173,0.024,0.061,0.062],
		[0.198,0.017,0.045,0.061],[0.211,0.008,0.022,0.057]],boot,14,0.77)
	m.cross_sections([
		[0.118,0.025,0.066,0.064],[0.136,0.027,0.068,0.063],
		[0.167,0.025,0.064,0.063],[0.195,0.020,0.051,0.063],
		[0.212,0.010,0.027,0.059]],facing,14,0.77)
	m.loft([[0.101,0.075,0.061,-0.009],[0.137,0.069,0.058,-0.007],[0.156,0.074,0.062,-0.013],
		[0.190,0.079,0.068,-0.015],[0.211,0.073,0.064,-0.012]],boot,14,0.81)
	m.loft([[0.166,0.074,0.064,-0.016],[0.175,0.084,0.071,-0.014],
		[0.198,0.083,0.072,-0.012],[0.208,0.075,0.066,-0.011]],facing,14,0.87)
	for s in [-1,1]:
		var z: float = s * 0.061
		m.bar(Vector3(-0.066,0.088,z*0.92),Vector3(-0.016,0.127,z),0.018,0.009,facing)
		m.bar(Vector3(-0.016,0.127,z),Vector3(0.059,0.061,z*0.95),0.016,0.008,facing)
		m.bar(Vector3(0.059,0.061,z*0.95),Vector3(0.086,0.101,z*0.87),0.015,0.008,lining)
		m.bar(Vector3(-0.071,0.055,z*0.96),Vector3(0.044,0.065,z),0.008,0.010,facing)
		for j in 3:
			m.box(Vector3(-0.043+j*0.015,0.089,z),Vector3(0.008,0.015,0.004),lining,Basis(Vector3.BACK,-0.67))
		for j in 5:
			var start := Vector3(0.110-0.013*j,0.096+j*0.017,z*0.49)
			var end := Vector3(0.097-0.013*j,0.109+j*0.017,-z*0.49)
			m.box(start,Vector3(0.012,0.010,0.012),GUNMETAL)
			m.bar(start,end,0.005,0.006,lace)
	return m.attach(self)


static func _shadow_mesh(size: Vector2, alpha: float) -> PlaneMesh:
	var key := Vector3(size.x, size.y, alpha)
	if _shadow_meshes.has(key):
		return _shadow_meshes[key]
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.43, 1.0])
	ramp.colors = PackedColorArray([Color(0, 0, 0.015, alpha), Color(0, 0, 0.015, alpha * 0.65), Color.TRANSPARENT])
	var gradient := GradientTexture2D.new()
	gradient.width = 64
	gradient.height = 64
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.5)
	gradient.fill_to = Vector2(1.0, 0.5)
	gradient.gradient = ramp
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = gradient
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = material
	_shadow_meshes[key] = plane
	return plane

func _shadow(size: Vector2, alpha: float) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	surface.mesh = _shadow_mesh(size, alpha)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	return surface


# Closed form pose, not a physics simulation. Both end points stay attached
# during the stagger and the knee drop, including at a low playback FPS.
static func _joint(a: Vector3, b: Vector3, pole: Vector3, length: float) -> Vector3:
	var d := a.direction_to(b)
	var radius := sqrt(maxf(0.0, length * length - 0.25 * a.distance_squared_to(b)))
	return (a + b) * 0.5 + pole.slide(d).normalized() * radius


static func _span(piece: MeshInstance3D, a: Vector3, b: Vector3, carried: bool=false, carry: Transform3D=Transform3D.IDENTITY) -> void:
	var y := a - b
	var x := Vector3.RIGHT.slide(y.normalized()).normalized()
	if x.length_squared() < 0.5:
		x = Vector3.UP
	var z := x.cross(y).normalized()
	var frame := Transform3D(Basis(x, y, z), b)
	piece.transform = carry*frame if carried else frame


func place(left: bool, distance: float) -> void:
	near_side = 1.0 if left else -1.0
	position.x = -near_side * distance
	rotation.y = 0.0 if left else PI


# Every pose is a function of the presentation clock, never an integration
# step. A missed display frame cannot make the feet drift or leave a hand
# behind. The variants are seeded by the visual round id, not match RNG.
func _local_axes() -> PoseAxes:
	if near_side == 1.0: return _positive_axes
	if near_side == -1.0: return _negative_axes
	return PoseAxes.new(near_side)


func pose(round_number: int, elapsed: float, approach: float, pulse: float, stagger: float, drop: float, relax: float, zone: String, mode: String) -> void:
	if not mode.is_empty() and mode != marker.mode:
		marker.show_class(mode, band)
	var t := round_number + elapsed
	var breath := sin(t * 4.55 + (0.0 if home else 2.4))
	var weight := sin(t * 3.14 + (0.0 if home else 1.3))
	var forward := home == (round_number % 4 >= 2)
	var crouch := 0.81 if forward else 0.12
	var style := posmod(round_number + (1 if home else 0), 3)
	# Only the normal, finite walking rig can bypass a zero-weight landing.
	# No epsilon: even the first nonzero phase retains its full fall solve.
	_upright_stride = (_carry_arms and drop==0.0 and stagger==0.0 and absf(near_side)==1.0
		and approach>=0.80 and approach<=0.93 and pulse>=0.0 and pulse<=1.0
		and relax>=0.0 and relax<=0.40 and is_finite(weight) and is_finite(breath))
	var hip := Vector3(0.006 + weight*0.014 + approach*(0.012+0.106*crouch),
		0.902 + breath*0.008 - approach*(0.019+0.124*crouch), 0.0)
	hip += Vector3(-0.027*pulse - 0.048*stagger, -0.023*stagger, 0)
	var lean := -0.121 - approach*(0.033+0.157*crouch) + pulse*0.044 + stagger*(0.123 if zone=="LEGS" else 0.225)
	var waist_turn := -near_side * (0.328+0.203*crouch+0.045*weight)
	var torso_pitch := lean
	var torso_yaw := waist_turn
	var fold := 0.0
	var pitch := 1.525
	var roll := near_side*1.375 if style==1 else 0.0
	var spring := 0.0
	var reaction := 0.0
	if not _upright_stride:
		var fall := smoothstep(0.01, 0.875, drop)
		fold = smoothstep(0.15, 0.926, drop)
		spring = sin(smoothstep(0.823, 1.0, drop) * PI)
		reaction = sin(smoothstep(0.0, 0.51, drop) * PI)
		var landing := Vector3(-0.235,0.146,0.004)
		match style:
			1: # Quarter turn onto the side.
				landing = Vector3(-0.157,0.197,0.012)
				pitch = 0.82
			2: # Knees fold first, then the upper body.
				landing = Vector3(-0.077,0.156,-0.012)
				pitch = -1.294
		var destination := landing + Vector3.UP*0.022*spring
		hip = hip.lerp(destination, fall) + Vector3.LEFT*reaction*0.042
		torso_pitch = lerpf(lean,pitch,fold) + 0.26*reaction - signf(pitch)*spring*0.057
		torso_yaw = lerpf(waist_turn, near_side*(0.22 if style==2 else -0.147), fold)
	# Keep both matrix multiplications, including the sign of a mirrored
	# zero. Only the known zero-angle matrix is shared between poses.
	var roll_frame: Basis
	if _upright_stride:
		roll_frame = _roll_negative_zero if style==1 and near_side<0.0 else _roll_positive_zero
	else:
		roll_frame = Basis(Vector3.RIGHT,roll*fold)
	var turn := Basis(Vector3.BACK,torso_pitch) * roll_frame * Basis(Vector3.UP,torso_yaw)
	_torso_local = Transform3D(turn,hip)
	if not _carry_arms: body.transform = _torso_local
	# Tilt, lag and a small landing settle are separate from torso travel.
	var neck := hip + turn*Vector3(0.059,0.679,0)
	neck.y = maxf(0.158, neck.y)
	var nod := -approach*(0.049+0.083*crouch) + pulse*0.031 + stagger*(0.29 if zone=="HEAD" else 0.115)
	if not _upright_stride:
		nod = lerpf(nod,pitch*0.97,fold) + 0.284*reaction - 0.061*spring
	_head_local = Transform3D(Basis(Vector3.BACK,nod) * roll_frame * _local_axes().neck,neck)
	if not _carry_arms: helmet.transform = _head_local
	_pose_prop(hip,turn,approach,crouch,pulse,stagger,relax,breath,fold,style)
	target = neck if zone=="HEAD" else (hip + turn*Vector3(0.112,0.321,0))
	for i in 2:
		_pose_leg(i,round_number,elapsed,hip,crouch,drop,style,zone)
		_pose_arm(i,hip,turn,fold)
	_upright_stride = false


func _pose_prop(hip: Vector3, turn: Basis, approach: float, crouch: float, pulse: float, stagger: float, relax: float, breath: float, fold: float, style: int) -> void:
	var short := marker.mode == "PISTOL"
	# One transform drives the decorative mesh, both wrist sockets and
	# the projected glint. The hands never chase a moving world position.
	var tilt := (0.0 if short else 0.019) + 0.014*breath + (0.098 if short else 0.049)*pulse + 0.044*stagger - 0.586*relax
	var forward := 0.542 if short else 0.497
	var shoulder := hip + turn * Vector3(0.013,0.451,0.0)
	var centre := shoulder + Vector3(forward + 0.042*approach - 0.038*pulse - 0.026*stagger,
		(0.068 if short else 0.048) + 0.035*approach - 0.026*crouch + 0.013*pulse, near_side*0.044)
	centre += Vector3(-0.087,-0.236,near_side*0.071) * relax
	if not _upright_stride:
		var low := Vector3(0.283 if style==2 else -0.162,0.153,near_side*(0.326 if style==2 else 0.367))
		if style == 1:
			low += Vector3(0.226,0.035,near_side*0.091)
		var inertia := sin(PI*fold)
		centre = centre.lerp(low,fold) + Vector3(0.015,0.085,near_side*0.082)*inertia
		tilt = lerpf(tilt,-0.114 if short else -0.089,fold) - 0.268*inertia
	var swivel: Basis
	if _upright_stride:
		swivel = _yaw_negative_zero if near_side>0.0 else _yaw_positive_zero
	else:
		var twist := -near_side*fold*(0.643 if style==1 else 0.387)
		swivel = Basis(Vector3.UP,twist)
	var axes := swivel * Basis(Vector3.BACK,tilt)
	centre.y = maxf(centre.y, 0.054 - (axes * marker.flash).y)
	_prop_local = Transform3D(axes,centre)
	if not _carry_arms: marker.transform = _prop_local
	tip = (_prop_local if _carry_arms else marker.transform) * marker.flash


func _pose_arm(i: int, hip: Vector3, turn: Basis, fold: float) -> void:
	var close := i == 0
	var side := near_side if close else -near_side
	var shoulder := hip + turn*Vector3(0.026,0.442,side*0.181)
	var axes := _local_axes()
	var socket := axes.compact[i] if marker.mode == "PISTOL" else axes.regular[i]
	var hand := (_prop_local if _carry_arms else marker.transform) * socket
	gloves[i].transform = _arm_carry*hand if _carry_arms else hand
	var wrist := hand * Vector3(-0.042,-0.026,0.004*side)
	var bend := Vector3(-0.296,-0.939,side*(0.455 if close else 0.235))
	if not _upright_stride:
		bend = bend.lerp(Vector3(0.041,-0.294,side*0.961),fold)
	var elbow := _joint(shoulder,wrist,bend,0.303 if close else 0.321)
	elbow.y = maxf(0.085,elbow.y)
	_span(arms[i],shoulder,elbow,_carry_arms,_arm_carry)
	_span(sleeves[i],elbow,wrist,_carry_arms,_arm_carry)


# The plant point is stationary while the sole is in contact; the slight
# roll pivots at the toe or heel. Horizontal travel is confined to a lift.
func _pose_leg(i: int, number: int, elapsed: float, hip: Vector3, crouch: float, drop: float, style: int, zone: String) -> void:
	var close := i == 0
	var side := near_side if close else -near_side
	var forward := (0.228 + 0.125*crouch) if not close else (-0.196-0.059*crouch)
	var mark := Vector3(forward,0,side*(0.129+0.024*crouch))
	var yaw := -side*(0.398 if close else 0.116)
	var angle := 0.0
	var lift := 0.0
	var stride := smoothstep(0.029,0.172,elapsed) if number>0 else 0.0
	if not close:
		var air := sin(PI*stride)
		mark.x -= (1.0-stride)*(0.042+0.075*crouch)
		lift = 0.041*air
		angle = sin(PI*2.0*stride)*0.065
	else:
		angle = -(0.027+0.081*crouch)*stride
	var move := smoothstep(0.22 if close else 0.31,0.91,drop)
	var swing := sin(PI*move)
	var destination := Vector3(-0.105 if close else 0.478,0,side*0.222)
	var foot_turn := 0.391 if close else 0.153
	match style:
		1:
			destination = Vector3(-0.467 if close else 0.395,0,side*0.265)
			foot_turn = -0.374 if close else 0.287
		2:
			destination = Vector3(-0.583 if close else 0.236,0,side*0.207)
			foot_turn = -0.348 if close else -0.109
	mark = mark.lerp(destination,move)
	angle = lerpf(angle,foot_turn,move)
	yaw += 0.308 * move * side
	lift += swing * (0.117 if close else 0.075)
	var swivel := Basis(Vector3.UP,yaw)
	var sole := swivel * Basis(Vector3.BACK,angle)
	var pivot := Vector3(0.159 if angle<0 else -0.071,0,0)
	var base := mark + Vector3.UP*lift + swivel*pivot - sole*pivot
	feet[i].transform = Transform3D(sole,base)
	var ankle := feet[i].transform*Vector3(-0.013,0.103,0)
	contacts[i].position = mark + swivel*Vector3(0.057,0.007,0)
	contacts[i].scale = Vector3(1,1,1)*(1.0-lift*2.7)
	var thigh := hip + Vector3(-side*near_side*0.034,0,side*0.094)
	var pole := Vector3(1.0,0.0,side*(0.29 + 0.28*crouch))
	var tucked := Vector3(0.23,1.0,side*0.55) if style==0 else Vector3(0.38,0.0,side)
	pole = pole.lerp(tucked,smoothstep(0.16,0.816,drop))
	var knee := _joint(thigh,ankle,pole,0.439)
	knee.y = maxf(knee.y,0.101)
	if not close and zone=="LEGS":
		target = knee
	_span(thighs[i],thigh,knee)
	_span(shins[i],knee,ankle)
	var edge := feet[i].transform*Vector3(-0.013,0.149,0)
	var shin := ankle.lerp(knee,0.327)
	_span(gaiters[i],shin,edge)
