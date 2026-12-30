## Full first-person body. Hands are the very same rig used by the fridge.
## Feet, hem and wrists live in world space, not pasted over the camera.
extends Node3D

const Fixture = preload("res://apartment_preview/player/fixture_frame.gd")
const Poses = preload("res://apartment_preview/player/poses.gd")
const BedMotion = preload("res://apartment_preview/player/bed_motion.gd")
const DeskMotion = preload("res://apartment_preview/player/desk_motion.gd")
const PcHands = preload("res://apartment_preview/player/pc_hands.gd")
const Cloth = preload("res://apartment_preview/player/clothing.gd")
const Hand = preload("res://apartment_preview/player/hand.gd")
const Clearance = preload("res://apartment_preview/player/clearance.gd")
const CaseAction = preload("res://apartment_preview/player/case_action.gd")
const Reach = preload("res://apartment_preview/player/reach.gd")

var portrait:=preload("res://apartment_preview/player/portrait.gd").new()
var bed_motion := BedMotion.new()
var desk_motion := DeskMotion.new()
var _desk_transition := false
var reach_action:Reach
var movement := Vector3.ZERO
var eye_position := Vector3.ZERO
var keyboard_shift := Vector3.ZERO
var mouse_shift := Vector3.ZERO
var lamp_target := Vector3.ZERO
var lamp_clock := 0.
var _lamp_lean := 0.
var _space := Clearance.new()
var _cloth := Cloth.new()
var _sides:Array[Dictionary] = []
var _look_yaw := 0.
var _previous_time := 0.
var _body_yaw := 0.
var _waist := Vector3.ZERO
var _collar := Vector3.ZERO
var _shoulder := Vector3.ZERO
var _side := Vector3.ZERO
var _forward := Vector3.ZERO
var _hip_side:=Vector3.RIGHT
var _walk_forward := Vector3.FORWARD
var _walk_side := Vector3.RIGHT
var _feet := Vector3.ZERO
var _gait := 0.
var _speed_weight := 0.
var _desk := 0.
var _at_bed := 0.
var _station:Dictionary
var _elapsed := 0.
var _work := 0.
var _work_t := 0.
var _hand_desk := 0.
var _tap := Vector4.ZERO
var _mouse := 0.
var parcel:Node3D
var _lift_from_floor:=Transform3D.IDENTITY
var _lift_progress:=1.
var _using_fridge := false
var _first := true
var _fixture:=Transform3D.IDENTITY

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_child(_cloth)
	add_child(portrait)
	for n in [-1,1]:
		var pieces := {}
		var side := "Left" if n < 0 else "Right"
		var wrist := Hand.new(n>0)
		wrist.body_sleeve = true
		wrist.name = side+"Hand"
		add_child(wrist)
		pieces["hand"]=wrist
		_sides.append(pieces)

func apply_pose(kind:String,phase:String,progress:float,station:Dictionary,feet:Vector3,angles:Vector3,elapsed:float,work:float,work_t:float,gait:float,walk_weight:float,taps:Vector4,mouse:float) -> void:
	_station = station
	_fixture=Fixture.read(station)
	_lamp_lean = Poses.span(.005,.407,lamp_clock)-Poses.span(.59,.99,lamp_clock)
	_feet = feet
	_look_yaw = angles.y
	_elapsed = elapsed
	_work = work
	_work_t = work_t
	_gait = gait
	_speed_weight = minf(1.,walk_weight)
	_tap = taps
	_mouse = mouse
	_using_fridge = kind=="fridge" or phase in ["open","close","garage","flash","ultra"]
	# Keep authored contact poses exact. Ease out the free gait as soon
	# as the player reaches the handhold, chair or mattress.
	var freedom := 1. if kind=="walk" or phase=="approach" else 0.
	if phase in ["sit","lie","reach"]:
		freedom = 1.-Poses.span(.0,.14,progress)
	elif phase in ["stand","retreat"]:
		freedom = Poses.span(.85,1.,progress)
	_space.gather(get_world_3d(),feet,freedom)
	_stage_weights(kind,phase,progress)
	_posture()
	var recline := _at_bed*Poses.span(2.4,3.8,bed_motion.clock)
	portrait.follow(_collar,(_collar-_waist).normalized(),angles,elapsed,elapsed-_previous_time,recline,atan2(-_side.z,_side.x))
	portrait.accessories(kind=="desk",phase,progress)
	for i in 2:
		var sign_side := 1. if i==1 else -1.
		_leg(_sides[i],sign_side)
		_arm(_sides[i],sign_side)
	_previous_time = elapsed
	_first = false

func _stage_weights(kind:String,phase:String,t:float) -> void:
	_desk = 0.
	_hand_desk = 0.
	_at_bed = 0.
	_desk_transition = phase in ["stand","sit"] and _station.get("id","")=="desk"
	if kind=="desk":
		_desk = 1.
		_hand_desk = 1.
	elif kind=="bed":
		_at_bed = 1.
	elif _desk_transition:
		_desk = desk_motion.kin
		_hand_desk = desk_motion.arm
	elif phase=="stand" and _station.get("id","")=="bed":
		_at_bed = bed_motion.amount
	elif phase=="lie" and t>0.:
		_at_bed = bed_motion.amount

func _posture() -> void:
	var dt := _elapsed-_previous_time
	var target_yaw := _look_yaw
	if _desk > 0.:
		target_yaw = lerp_angle(target_yaw,PI*.5+Fixture.yaw(_fixture),_desk)
	elif _at_bed > 0.:
		target_yaw = lerp_angle(target_yaw,bed_motion.y_turn,_at_bed)
	if _first or _desk>0. or _at_bed>0.:
		_body_yaw = target_yaw
	else:
		var gap := wrapf(target_yaw-_body_yaw,-PI,PI)
		_body_yaw += clampf(gap,-9.*dt,9.*dt)
		_body_yaw = target_yaw-clampf(wrapf(target_yaw-_body_yaw,-PI,PI),-.40,.40)
	var basis_walk := Basis(Vector3.UP,_body_yaw)
	_walk_forward = -basis_walk.z
	_walk_side = basis_walk.x
	_forward = _walk_forward
	_side = _walk_side
	var stride := sin(_gait)*_speed_weight
	var rise := sin(2.*_gait-.77)*_speed_weight
	var breathing := .0027*sin(1.52*_elapsed)
	# Opposing hip and shoulder rotations unwind when feet settle.
	var free:=1.-maxf(_desk,_at_bed)
	if reach_action or _desk_transition: free=0.
	var swing:=cos(_gait)*_speed_weight*free
	_side=Basis(Vector3.UP,-.094*swing)*_walk_side
	_hip_side=Basis(Vector3.UP,.055*swing)*_walk_side
	_waist = _feet- _walk_forward*.069 + Vector3.UP*(.846+.016*rise) + _walk_side*.019*stride
	_collar = _feet- _walk_forward*.102 + Vector3.UP*(1.404+.011*rise+breathing) + _walk_side*.011*stride
	if _desk>0.:
		var eye:Vector3 = _station.eye
		var offset := 1.-Poses.span(.16,1.,_hand_desk)
		var lean := Poses.work_lean(_work_t)*_work
		var hips := eye+_fixture.basis*Vector3(.059+offset*.091,-.625,.008)
		var upper := eye+_fixture.basis*Vector3(.071+offset*.091-lean*.037,-.183+breathing-lean*.020,.006)
		upper += _fixture.basis*Vector3(-.134,-.046,.110)*_lamp_lean
		# The back of the trousers rests on the foam. Keep the hips over
		# the front of the loaded seat; lean across the planted hand on
		# departure so the sweater clears the rising backrest.
		if _desk_transition:
			hips.y-=desk_motion.compression
			upper.y-=desk_motion.compression*.86
			upper+=_fixture.basis*Vector3(-.011,0,.016)*desk_motion.brace
		else:
			upper += desk_motion.shift
		hips.y += .011
		_waist = _waist.lerp(hips,_desk)
		_collar = _collar.lerp(upper,_desk)
		if _desk_transition and desk_motion.departing:
			var t := desk_motion.clock
			var shift := Poses.span(.238,.369,t)-Poses.span(.461,.597,t)
			_waist += _fixture.basis*Vector3(-.052,.014,-.006)*shift
			_collar += _fixture.basis*Vector3(-.047,.005,-.013)*shift
			# As the head turns, leave room for the chin ahead of the chest.
			var turn := DeskMotion.pressure(.04,.36,.72,t)
			_collar -= _walk_forward*.092*turn
			_collar.y -= .028*turn
	elif _at_bed>0.:
		_waist = _waist.lerp(bed_motion.waist,_at_bed)
		_collar = _collar.lerp(bed_motion.collar,_at_bed)
		_side = _side.lerp(bed_motion.side,_at_bed).normalized()
		_forward = _forward.lerp(bed_motion.forward,_at_bed).normalized()
		_collar += Vector3.UP*breathing*.84*Poses.span(3.64,3.91,bed_motion.clock)
	if reach_action:
		_collar = reach_action.collar(_collar)
		_side = reach_action.side(_side)
		if reach_action is CaseAction:
			_waist = reach_action.waist(_waist)
	if _space.active():
		_waist = _space.fit(_waist,.180,_feet.y+.35,_feet.y+1.29,_side,.126)
		_collar = _space.fit(_collar,.211,_feet.y+.87,_feet.y+1.53,_side,.118)
	_shoulder = _collar.lerp(_waist,.064)
	_cloth.fit(0,_waist,_collar,_side)

func _leg(pieces:Dictionary,n:float) -> void:
	var hip := _waist+(_hip_side if _at_bed==0. and not reach_action else _side)*(.086*n)
	var sole_side := _side
	var phase := fposmod(_gait+(PI if n < 0. else 0.),TAU)
	var lift := sin(maxf(0.,phase-PI))*_speed_weight
	var push := smoothstep(PI-.30,PI+.15,phase)*(1.-smoothstep(PI+.15,PI+.86,phase))*_speed_weight
	var travel := cos(phase)*_speed_weight
	var pace := movement.normalized()
	var along := pace.dot(_walk_forward)
	var cross := pace.dot(_walk_side)
	var lateral := _walk_side*(.094*n + .084*travel*cross)
	var ankle := _feet+lateral + _walk_forward*(.269*travel*along - .070) + Vector3.UP*(.076+.067*lift+.022*push)
	var knee := hip.lerp(ankle,.5) + _walk_forward*(.082+.11*lift)
	var toes := (_walk_forward+_walk_side*(.095*n)).normalized()
	var heel := ankle-toes*.066-Vector3.UP*(.021-.028*push)
	var toe := ankle+toes*.191+Vector3.UP*(-.039-.016*lift)
	if _desk>0.:
		var eye:Vector3 = _station.eye
		var k := eye+_fixture.basis*Vector3(-.368,-.626,-n*.128)
		var a := eye+_fixture.basis*Vector3(-.333,-1.107,-n*.122)
		knee = knee.lerp(k,_desk)
		ankle = ankle.lerp(a,_desk)
		toe = toe.lerp(a+_fixture.basis*Vector3(-.190,-.037,-n*.028),_desk)
		heel = heel.lerp(a+_fixture.basis*Vector3(.066,-.021,.009*n),_desk)
	elif _at_bed>0.:
		var points:Array = bed_motion.legs[1 if n>0. else 0]
		hip = hip.lerp(points[0],_at_bed)
		knee = knee.lerp(points[1],_at_bed)
		ankle = ankle.lerp(points[2],_at_bed)
		heel = heel.lerp(points[3],_at_bed)
		toe = toe.lerp(points[4],_at_bed)
		sole_side = sole_side.lerp(points[5],_at_bed).normalized()
	if _desk_transition:
		var planted := desk_motion.guide_leg(n,knee,ankle,heel,toe)
		knee = planted[0]
		ankle = planted[1]
		heel = planted[2]
		toe = planted[3]
	if reach_action is CaseAction:
		var folded:Array = reach_action.fold_leg(n,knee,ankle,heel,toe)
		knee = folded[0]
		ankle = folded[1]
		heel = folded[2]
		toe = folded[3]
	if _space.active():
		var shift := _space.foot_shift(heel,toe,ankle)
		heel += shift
		toe += shift
		ankle += shift
		knee = _space.fit(knee+shift*.41,.095,_feet.y+.075,_feet.y+.92)
	pieces.contact = heel.lerp(toe,.31)
	_cloth.legs(n,hip,knee,ankle,heel,toe,_side,sole_side)

func lift_parcel(bag:Node3D) -> void:
	parcel=bag
	_lift_from_floor=bag.global_transform
	_lift_progress=0.
	var lift:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lift.tween_property(self,"_lift_progress",1.,.29)

func _arm(pieces:Dictionary,n:float) -> void:
	var hand:Hand = pieces.hand
	# During a fridge action, the kitchen owns the animated hand pair, not us.
	if _using_fridge:
		hand.hide()
		_cloth.stow(n,_shoulder+_side*(.14*n))
		return
	hand.show()
	var shoulder := _shoulder+_side*(.194*n)
	var forward := _walk_forward
	var right := _walk_side
	var hand_side := n*.277
	var swing := -.155*cos(_gait-.16)*_speed_weight*n
	var arm_wave := sin(_elapsed*1.35+n)*.003
	var wrist := _feet+right*(hand_side+arm_wave)+forward*(.015+swing)+Vector3.UP*(.829+.030*absf(swing))
	var elbow := _feet+right*(n*.302)+forward*(-.125+swing*.54)+Vector3.UP*(1.119+.020*absf(swing))
	var palm_z := (Vector3.UP-forward*(.095+swing)).normalized()
	var dorsal := right*n
	var angle := Basis(dorsal.cross(palm_z).normalized(),dorsal,palm_z)
	var finger_curl := .325+.045*_speed_weight*sin(_gait*n-.55)
	var plant := 0.
	var grasp := 0.
	if _desk_transition or _hand_desk>0. or _desk>0.:
		var reach := desk_motion.hand_progress(n>0.) if _desk_transition else _hand_desk
		# Rotate out of the hanging pose before the knuckles cross the lip.
		# Close onto the peripherals only during the last part of the reach.
		grasp = smoothstep(.49,.998,reach)
		var sweep:=sin(PI*reach) if _desk_transition else 0.
		if _desk_transition:
			if desk_motion.take == DeskMotion.Motion.Take.SWING:
				sweep *= 1.08
			elif desk_motion.take == DeskMotion.Motion.Take.SPRING:
				sweep *= 1.11 if n>0. else 1.04
		var k:Vector3 = _station.get("keyboard",_station.target)
		var m:Vector3 = _station.get("mouse",_station.target)
		var typing := _work*reach
		var desk_frame := PcHands.anchor(n>0.,_tap,_mouse)
		var desk_wrist := _fixture*(desk_frame.origin+(mouse_shift if n>0. else keyboard_shift))
		var desk_elbow := k + _fixture.basis*(Vector3(.416,.026,.067)+keyboard_shift*.30)
		if n>0.:
			desk_elbow = m + _fixture.basis*(Vector3(.414,.053,-.009)+mouse_shift*.24)
		var desk_roll := 0.
		if _desk_transition:
			match desk_motion.take:
				DeskMotion.Motion.Take.SWING:
					desk_wrist += _fixture.basis*Vector3(0.,0.,.054*n)*sweep
					desk_roll += .22*n*sweep
				DeskMotion.Motion.Take.DRIVE:
					desk_elbow += _fixture.basis*Vector3(-.046,.043,.018*n)*sweep
					desk_roll -= .17*n*sweep
		# The fingers settle in sequence as the player leans toward the LCD.
		# The motion is reversible; no click or key event precedes the UI.
		if typing > 0. and typing < 1.:
			var start := .002 if n>0. else .017
			var apex := .086 if n>0. else .164
			var ready := Poses.span(start,apex,typing)-Poses.span(apex,.41,typing)
			desk_wrist += _fixture.basis*Vector3(.009,.013,.008*n)*ready
			desk_elbow += _fixture.basis*Vector3(.012,.006,.014*n)*ready
			desk_roll += .057*n*ready
		var strike := _mouse if n>0. else maxf(maxf(_tap.x,_tap.y),maxf(_tap.z,_tap.w))
		var lift := .00027*typing*(1.+sin(_work_t*3.4+n))*(1.-smoothstep(0.,.47,strike))
		desk_wrist.y += lift
		wrist = wrist.lerp(desk_wrist,reach) + _fixture.basis*Vector3(.002,.134,.021*n)*sweep
		if n>0.:
			# Bring the mouse hand around the knee instead of across the chest.
			var lead := smoothstep(.08,.58,reach)-smoothstep(.59,.98,reach)
			if _desk_transition:
				# Keep the releasing hand on its own side as the torso pivots.
				var outside := (wrist-shoulder).dot(right)
				wrist += right*maxf(0.,.068-outside)*smoothstep(.0,.27,_desk)*(1.-smoothstep(.52,.92,reach))
			wrist += _fixture.basis*Vector3(-.052,-.015,-.058)*lead
			var inv:=_fixture.affine_inverse()
			wrist += _fixture.basis*PcHands.clearance(inv*wrist,inv*desk_wrist,reach,typing)
		elbow = elbow.lerp(desk_elbow,reach) + _fixture.basis*Vector3(.005,.102,-.019*n)*sweep
		var sit_orientation := _fixture.basis*desk_frame.basis*Basis(Vector3.BACK,desk_roll)
		var ready_hand := smoothstep(.03,.70,reach)
		var hover := _fixture.basis*Basis.from_euler(Vector3(-.14,1.49+.12*n,.14*n))
		angle = angle.slerp(hover,ready_hand).slerp(sit_orientation,smoothstep(.57,1.,reach))
		if _desk_transition:
			wrist += _fixture.basis*Vector3(.022,.038,-.014*n)*sin(PI*ready_hand)
		finger_curl = lerpf(finger_curl,0.,reach)
	elif _at_bed > 0.:
		var points:Array = bed_motion.arms[1 if n>0. else 0]
		wrist = wrist.lerp(points[0],_at_bed)
		elbow = elbow.lerp(points[1],_at_bed)
		angle = angle.slerp(points[2],_at_bed).orthonormalized()
		finger_curl = lerpf(finger_curl,points[3],_at_bed)
		plant = points[4]
		if n<0.:
			wrist.y += .0021*sin(_elapsed*1.52)*Poses.span(3.39,3.87,bed_motion.clock)
	if _space.active():
		# Brush past a cabinet with the elbow tucked and the hand raised
		# a little in front of the hip, never shrinking the mesh itself.
		var tucked := _space.fit(elbow,.087,_feet.y+.79,_feet.y+1.42)
		var squeeze := minf(1.,tucked.distance_to(elbow)/.17)
		shoulder = _space.fit(shoulder,.093,_feet.y+.955,_feet.y+1.53)
		elbow += forward*(.054-swing*.46)*squeeze
		elbow = _space.fit(elbow,.087,_feet.y+.79,_feet.y+1.42)
		wrist += (forward*(.136-swing*.9)+Vector3.UP*.093)*squeeze
		wrist = _space.fit(wrist,.070,_feet.y+.593,_feet.y+1.156,_side,.098)
	if lamp_clock > 0. and n < 0.:
		var reach := Poses.span(.082,.42,lamp_clock)-Poses.span(.57,.949,lamp_clock)
		var click := Poses.span(.423,.49,lamp_clock)-Poses.span(.509,.569,lamp_clock)
		var pad := hand.indicate(reach,click)
		# Uncurl only once the palm clears the physical keycaps. Starting
		# the lean must not replace the entire finger pose in one tick.
		if reach<.22:
			PcHands.desk_pose(hand,1.-smoothstep(.028,.22,reach),_tap,_mouse,true)
			wrist.y += .011*smoothstep(0.,.061,reach)*(1.-smoothstep(.100,.22,reach))
		var contact_frame := _fixture.basis*Basis.from_euler(Vector3(-.69,2.073,-.073))
		var goal := lamp_target+_fixture.basis*Vector3(.0024,0.,-.0011)+Vector3.UP*(.0124-.014*click)-contact_frame*pad
		var curve := sin(PI*reach)
		wrist = wrist.lerp(goal,reach)+_fixture.basis*Vector3(-.018,.113,-.035)*curve
		elbow = elbow.lerp(goal+_fixture.basis*Vector3(.255,.033,-.074),reach)+_fixture.basis*Vector3(0.,.042,.016)*curve
		angle = angle.slerp(contact_frame,reach)
	elif _desk_transition and n<0. and desk_motion.brace>0.:
		if grasp>0.:
			hand.desk_pose(grasp,_tap,_mouse)
		else:
			hand.relaxed(.325)
		var supported := desk_motion.table_hand(hand,wrist,elbow,angle)
		wrist = supported[0]
		elbow = supported[1]
		angle = supported[2]
	elif not reach_action or not reach_action.drives_fingers(n):
		if grasp > 0.:
			hand.desk_pose(grasp,_tap,_mouse)
		elif plant>0.:
			hand.plant(plant,finger_curl)
		else:
			hand.relaxed(.325 if _desk_transition else finger_curl)
	if reach_action:
		shoulder += reach_action.shoulder_offset(n)
		var result := reach_action.arm(hand,n,shoulder,wrist,elbow,angle)
		wrist = result[0]
		elbow = result[1]
		angle = result[2]
	if n>0. and portrait.hold>0.:
		var weight := portrait.hold
		wrist = wrist.lerp(portrait.grip.origin,weight)
		wrist.y += .068*sin(PI*weight)
		angle = angle.slerp(portrait.grip.basis,weight)
		hand.grasp(.56*weight,.56*weight)
	if not reach_action:
		if _desk_transition or _desk>0.:
			var influence := maxf(_desk,desk_motion.brace if _desk_transition and n<0. else 0.)
			var pole := _fixture.basis*Vector3(.82,-.65,-.50*n)
			pole += (elbow-shoulder)*.38
			var solved := BedMotion._joint(shoulder,wrist,.303,.288,pole,true)
			var free := 1.-_lamp_lean if n<0. else 1.
			elbow = elbow.lerp(solved,smoothstep(.0,.48,influence)*free)
		if _desk_transition or _at_bed>0. or _desk>0.:
			var support := plant if _at_bed>0. else maxf(grasp,desk_motion.brace if n<0. and _desk_transition else 0.)
			if lamp_clock<=0. or n>0.:
				angle = align_wrist(angle,elbow-wrist,support)
	if not _desk_transition and _desk==1. and _work==0. and lamp_clock<=0. and not reach_action and _tap==Vector4.ZERO and _mouse==0. and portrait.hold==0.:
		hand.ease_fingers(desk_motion.finger_lift(n>0.))
	if n>0. and is_instance_valid(parcel):
		var raised:=smoothstep(.0,.82,_lift_progress)
		var carry_at:=_feet+right*.246+forward*(.49+swing*.14)+Vector3.UP*(1.297+arm_wave)
		wrist=wrist.lerp(carry_at,raised)
		elbow=BedMotion._joint(shoulder,wrist,.303,.288,right*.42-Vector3.UP,true)
		angle=Basis(right,Vector3.UP,-forward)
		hand.set_grip_radius(.016)
		hand.grasp(1.,.05)
		var grip:=wrist+angle*Vector3(0.,-.031,-.076)
		var handle:=angle*Basis.from_euler(Vector3(-.38+swing*.47,-.28,.035*sin(_elapsed*3.)))
		var held:=Transform3D(handle,grip-handle.y*.385)
		parcel.global_transform=_lift_from_floor.interpolate_with(held,_lift_progress) if _lift_progress<1. else held
	elif n>0.:
		hand.set_grip_radius(.032)
	hand.global_transform = Transform3D(angle,wrist)
	var cuff_on_desk := 0.
	if n>0. and _hand_desk>0.:
		var rest := _fixture*(PcHands.anchor(true,_tap,_mouse).origin+mouse_shift)
		var distance := wrist.distance_to(rest)
		cuff_on_desk = Poses.span(.78,.975,_hand_desk)*(1.-smoothstep(.013,.072,distance))
	hand.set_elbow(elbow,cuff_on_desk)
	_cloth.arms(n,shoulder,elbow,wrist,_side)

# Correct only excess wrist bend, preserving the roll of the palm.
static func align_wrist(frame:Basis,arm:Vector3,support:float) -> Basis:
	if arm.length_squared()<.000001:
		return frame
	var axis := arm.normalized()
	var bend := frame.z.angle_to(axis)
	var limit := deg_to_rad(lerpf(29.,76.,support))
	if bend <= limit:
		return frame
	return Basis(Quaternion(frame.z,axis).slerp(Quaternion.IDENTITY,limit/bend))*frame

## Actual heel strike after the elbows and socks have cleared the doorway.
func contact_foot(n:float) -> Vector3:
	return _sides[1 if n>0. else 0].get("contact",_feet)
