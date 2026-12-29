extends Node3D
## Distance-driven biped. All movement is sampled on the parent traffic clock.
const STRIDE := 1.33
const STANCE := .601
const LIMB := .448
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

func pose_on_route(distance: float, pace: float, seconds: float) -> void:
	var phase := fposmod(distance/(scale.x*STRIDE)+.037*style,1.)
	var angle := phase*TAU
	var time := seconds+style*2.7
	var idle := 1.-pace
	var sway := .022*sin(angle)*pace+.012*sin(time*.89)*idle
	var hip := .958-pace*(.046+.023*cos(2.*angle-.36))
	var chest := .004*sin(3.21*time)
	body.position = Vector3(0,hip+chest,sway)
	body.rotation = Vector3(.031*sin(angle)*pace,-.114*cos(angle)*pace+.047*sin(time*.86)*idle,-.036-.035*pace-.012*cos(angle*2.))
	head.position = Vector3(.047,.682,0)
	head.rotation = Vector3(-body.rotation.x*.73,-body.rotation.y*.64+.216*sin(.81*time)*idle+.056*sin(time*.95),.024+.019*sin(time*1.28))
	for i in 2:
		var s := 1. if i==0 else -1.
		var swing := cos(angle-.093)*s*pace
		var loaded := bag!=null and i==0
		upper[i].position = Vector3(.002,.423,.203*s)
		upper[i].rotation = Vector3(-s*.104,0,-.153-(.128 if loaded else .362)*swing)
		fore[i].position = Vector3(0,-.311,0)
		fore[i].rotation = Vector3(.048*s,0,.209 if loaded else .411-.144*swing)
		if pram:
			var grip := body.transform.affine_inverse()*Vector3(.409,.996,.207*s)-upper[i].position
			var bend := acos(clampf(grip.length()/.622,0.,1.))
			upper[i].rotation = Vector3(0,0,atan2(grip.x,-grip.y)-bend)
			fore[i].rotation = Vector3(0,0,2.*bend)
		_leg(i,fposmod(phase+i*.5,1.),Vector3(0,hip,s*.091+sway),pace)
	if bag:
		bag.position = body.transform*upper[0].transform*fore[0].transform*Vector3(0,-.312,.044)
		bag.rotation.z = -.087*pace*cos(angle-.61)
		bag.rotation.y = .056*sin(angle)*pace

func _leg(i: int, t: float, pelvis: Vector3, pace: float) -> void:
	var side := 1. if i==0 else -1.
	var q := clampf((t-STANCE)/(1.-STANCE),0.,1.)
	# Backward motion cancels the root's travel for the entire contact
	# interval. Roll around the contacting edge rather than the ankle.
	var pitch := .16*(1.-smoothstep(0.,.104,t))-.374*smoothstep(.441,STANCE,t)
	if t>STANCE: pitch = -.374-.12*sin(PI*q)+.534*smoothstep(.21,.89,q)
	pitch *= pace
	var x := STRIDE*(.5*STANCE-t+q-sin(TAU*q)/TAU)
	var pivot := -.071 if pitch>=0. else .177
	var lift := .125*pow(maxf(0.,sin(PI*q)),1.52)*pace
	var sole := Vector3(lerpf(.067*side,x,pace)+pivot*(1.-cos(pitch))-.085*sin(pitch),
		.085*cos(pitch)-pivot*sin(pitch)+lift,side*(.099-.012*pace))
	# Analytic two-link solution. Bend towards local +X even on the way back.
	var delta := sole-pelvis
	var normal := delta.normalized()
	var knee := pelvis+delta*.5+Vector3.RIGHT.slide(normal).normalized()*sqrt(maxf(0.,LIMB*LIMB-delta.length_squared()*.25))
	thigh[i].transform = _bone(pelvis,knee)
	shin[i].transform = _bone(knee,sole)
	shoe[i].transform = Transform3D(Basis(Vector3.BACK,pitch),sole)
	contacts[i].position = Vector3(sole.x+.046,0,sole.z)
	contacts[i].scale = Vector3.ONE*(1.-lift*4.4)

func _bone(a: Vector3,b: Vector3) -> Transform3D:
	var up := (a-b).normalized()
	var forward := up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(forward,up,forward.cross(up)),a)
