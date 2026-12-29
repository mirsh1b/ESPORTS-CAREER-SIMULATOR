extends Node3D
## Distance-driven biped. All movement is sampled on the parent traffic clock.
const STRIDE := 1.33
const STANCE := .601
const LIMB := .448
# Coat load and build change cadence without sliding the planted foot.
const STEPS := [1.,.915,.987,.951,.978]
const ARM_ARC := [.265,.297,.222,.251,.235]
var style: int
var body: MeshInstance3D
var head: MeshInstance3D
var upper: Array[MeshInstance3D] = []
var fore: Array[MeshInstance3D] = []
var thigh: Array[MeshInstance3D] = []
var shin: Array[MeshInstance3D] = []
var shoe: Array[MeshInstance3D] = []
var contacts: Array[Node3D] = []
var pram := false
var bag: MeshInstance3D
var shadow: ShaderMaterial

func pose_on_route(distance: float, pace: float, seconds: float) -> void:
	var stride: float = STRIDE*STEPS[style]
	var phase := fposmod(distance/(scale.x*stride)+.037*style,1.)
	var angle := phase*TAU
	var time := seconds+style*2.7
	var idle := 1.-pace
	var lean := sin(.82*time)+.34*sin(time*1.41)
	var sway := .028*sin(angle-.26)*pace+.013*lean*idle
	var hip := .966-pace*(.034+.029*cos(2.*angle-.44))
	var twist := .064*cos(angle-.22)*pace
	# Constrain the pelvis using both ground contacts before solving the knees.
	# Smooth the limit near heel strike to avoid locking a leg straight.
	for i in 2:
		_foot(i,fposmod(phase+i*.5,1.),pace,stride)
		var offset := _socket(i,sway,twist)-shoe[i].position
		var limit := sqrt(maxf(0.,pow(2.*LIMB-.002,2.)-offset.x*offset.x-offset.z*offset.z))-offset.y
		var overlap := maxf(.012-absf(hip-limit),0.)
		hip = minf(hip,limit)-overlap*overlap/.048
	var chest := .004*sin(3.21*time)
	body.position = Vector3(0,hip+chest,sway)
	body.rotation = Vector3(.032*sin(angle-.38)*pace,-.099*cos(angle-.19)*pace+.043*lean*idle,
		-.033-(.054 if style in [2,4] else .025)*pace-.011*cos(angle*2.))
	# Keep the eyes level as weight shifts, with short, occasional glances.
	var glance := smoothstep(.58,.93,sin(.71*time))*.214*sin(time*.45+.63)
	head.position = Vector3(.037,.695-.01*cos(angle*2.+PI-.44)*pace,0)
	head.rotation = Vector3(-body.rotation.x*.87,-body.rotation.y*.75+glance+.037*sin(time*.95),
		.018+.016*sin(time*1.28)-.012*pace*sin(2.*angle-.31))
	for i in 2:
		var s := 1. if i==0 else -1.
		var swing := (cos(angle-.27)+.052*sin(2.*angle-.2))*s*pace
		var loaded := bag!=null and i==0
		upper[i].position = Vector3(.002,.423,.203*s)
		var arc: float = .093 if loaded else ARM_ARC[style]
		upper[i].rotation = Vector3(-s*(.124+.031*swing),.074*s*swing,-.139-arc*swing+.013*sin(time*1.58)*idle)
		fore[i].position = Vector3(0,-.311,0)
		fore[i].rotation = Vector3(.048*s,0,.199 if loaded else .325-.128*swing+.06*s*pace*sin(angle-.43))
		if pram:
			var grip := body.transform.affine_inverse()*Vector3(.409,.996,.207*s)-upper[i].position
			var bend := acos(clampf(grip.length()/.622,0.,1.))
			upper[i].rotation = Vector3(0,0,atan2(grip.x,-grip.y)-bend)
			fore[i].rotation = Vector3(0,0,2.*bend)
		_leg(i,_socket(i,sway,twist)+Vector3.UP*hip)
	var cloth := body.material_override as ShaderMaterial
	cloth.set_shader_parameter("drape",Vector2(-thigh[0].basis.y.x,-thigh[1].basis.y.x))
	shadow.set_shader_parameter("feet",Vector4(shoe[0].position.x,shoe[0].position.z,shoe[1].position.x,shoe[1].position.z))
	if bag:
		bag.position = body.transform*upper[0].transform*fore[0].transform*Vector3(0,-.312,.044)
		bag.rotation.z = -.087*pace*cos(angle-.61)
		bag.rotation.y = .056*sin(angle)*pace

func _socket(i: int, sway: float, twist: float) -> Vector3:
	var side := 1. if i==0 else -1.
	return Vector3(.091*twist*side,0.,sway+.09*side)

func _foot(i: int, t: float, pace: float, stride: float) -> void:
	var side := 1. if i==0 else -1.
	var q := clampf((t-STANCE)/(1.-STANCE),0.,1.)
	# Backward motion cancels the root's travel for the entire contact
	# interval. Roll around the contacting edge rather than the ankle.
	var pitch := .16*(1.-smoothstep(0.,.104,t))-.374*smoothstep(.441,STANCE,t)
	if t>STANCE: pitch = -.374-.12*sin(PI*q)+.534*smoothstep(.21,.89,q)
	pitch *= pace
	var x := stride*(.5*STANCE-t+q-sin(TAU*q)/TAU)
	var pivot := -.071 if pitch>=0. else .177
	# The heel rises early, then the foot skims forward before contact.
	var lift := .112*pow(maxf(0.,sin(PI*q)),1.45)*(1.+.38*cos(PI*q))*pace
	var sole := Vector3(lerpf(.067*side,x,pace)+pivot*(1.-cos(pitch))-.085*sin(pitch),
		.085*cos(pitch)-pivot*sin(pitch)+lift,side*(.097-.025*pace+.012*sin(PI*q)*pace))
	shoe[i].transform = Transform3D(Basis(Vector3.BACK,pitch),sole)
	contacts[i].position = Vector3(sole.x+.046,0,sole.z)
	contacts[i].scale = Vector3.ONE*(1.-lift*4.4)

func _leg(i: int, pelvis: Vector3) -> void:
	var sole := shoe[i].position
	# Analytic two-link solution. Bend towards local +X even on the way back.
	var delta := sole-pelvis
	var normal := delta.normalized()
	var knee := pelvis+delta*.5+Vector3.RIGHT.slide(normal).normalized()*sqrt(maxf(0.,LIMB*LIMB-delta.length_squared()*.25))
	thigh[i].transform = _bone(pelvis,knee)
	shin[i].transform = _bone(knee,sole)

func _bone(a: Vector3,b: Vector3) -> Transform3D:
	var up := (a-b).normalized()
	var forward := up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(forward,up,forward.cross(up)),a)
