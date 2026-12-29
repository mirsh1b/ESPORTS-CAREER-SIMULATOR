## Shared first-person arm, with a deformable 15-bone finger rig.
## Origin is the wrist, palm down, fingers toward -Z, dimensions in metres.
## In a right arm the thumb is on the -X side. Local +Z points up the sleeve.
## The apartment body uses remapped HM08 hands. The kitchen keeps its
## calibrated grip surfaces and separate nail plates on the same bones.
extends Node3D

# Anatomical measurements in mm. X (right-hand frame), Z from wrist, base
# half-width and lengths of the three finger segments. Thumb is handled last.
const Art = preload("res://apartment_preview/art/materials.gd")
const SkinMaps = preload("res://apartment_preview/player/skin.gd")
const Nails = preload("res://apartment_preview/player/nail.gd")
const PcHands = preload("res://apartment_preview/player/pc_hands.gd")
const DIGITS := [
	[-28.7, 83., 10.1, 43., 26., 21.],
	[ -9.0, 87., 10.4, 45., 29., 22.],
	[ 10.7, 84., 9.9, 43., 27., 21.],
	[ 28.5, 76., 8.6, 34., 22., 18.],
	[-27.0, 32., 13., 39., 34., 28.]
]
const SLEEVE_LENGTH := .36
const FOREARM_BONE := 16
const FIRST_PERSON_LAYER := 1 << 18
const SKIN := Color("#b98976")
const RED := Color("#aa6e60")
const LIGHT := Color("#cd9e87")
const PAD := Color("#c5917f")
const CUTICLE := Color("#a9705f")
const CREASE := Color("#77483d")
const COOL := Color("#807f78")
# Dorsal height/relief of the metacarpal heads and the offsets of the
# extensor hoods. A middle knuckle is not an enlarged little knuckle.
const HEAD_HEIGHT := [2.67,3.54,2.38,1.58]
const TENDON_ROOT := [-8.7,-2.8,5.9,12.2]
const CREST_SHIFT := [-1.25,1.65,-1.13,.77]
const NAIL_ROWS := 11
# Broad, substantially different high points from index to little finger.
const CONDYLE := [Vector2(-1.32,.61),Vector2(.28,1.),Vector2(.66,.79),Vector2(1.48,.57)]

# The fridge and the standing body use the same immutable right-hand
# sculpt and knit. Never share Skin bindings, a pose or a scene node.
# Weak references cannot keep a previous apartment or its textures alive.
enum Template { LEFT, RIGHT, PRECISION, KNIT, CUFF }
static var _templates:Dictionary = {}

var right: bool
const RIGHT_SKIN = preload("res://apartment_preview/player/right.res")
const LEFT_SKIN = preload("res://apartment_preview/player/left.res")
var body_sleeve := false
var _precision := false
var _web_row := 0
var _nail_profiles: Array[PackedVector3Array] = []
var _nail_specs: Array = []
var _sign: float
var _grip_radius := .032
var _grip := 0.
var _thumb_out := 0.
var _pinch := 0.
var _tap := 0.
var _fingers := Vector4.ZERO
var _desk_contact := 0.
var _pointing := 0.
var _skeleton: Skeleton3D
var _sweatshirt: MeshInstance3D
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _tangents := PackedFloat32Array()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()

func _init(is_right: bool=true, precision:bool=false) -> void:
	_precision = precision and not is_right
	right = is_right
	_sign = 1. if right else -1.

func _ready() -> void:
	_skeleton = Skeleton3D.new()
	_skeleton.name = "Digits"
	add_child(_skeleton)
	_add_bone("Wrist", Vector3.ZERO)
	for i in DIGITS.size():
		var base := _base(i)
		var first:float = DIGITS[i][3]
		var second:float = first + DIGITS[i][4]
		_add_bone("Digit%d_A" % i,base)
		_add_bone("Digit%d_B" % i,base+Vector3.FORWARD*(first*.001))
		_add_bone("Digit%d_C" % i,base+Vector3.FORWARD*(second*.001))
	_add_bone("Forearm",Vector3.ZERO)
	_skeleton.reset_bone_poses()
	var form := Template.RIGHT if right else (Template.PRECISION if _precision else Template.LEFT)
	var skin_mesh := MeshInstance3D.new() if body_sleeve else _piece(form)
	if body_sleeve:
		skin_mesh.mesh = RIGHT_SKIN if right else LEFT_SKIN
		skin_mesh.material_override = SkinMaps.hand()
		skin_mesh.layers = FIRST_PERSON_LAYER
		skin_mesh.extra_cull_margin = .3
	skin_mesh.name = "Hand"
	skin_mesh.skeleton = NodePath("..")
	skin_mesh.skin = _skeleton.create_skin_from_rest_transforms()
	_skeleton.add_child(skin_mesh)
	_sweatshirt = _piece(Template.CUFF if body_sleeve else Template.KNIT)
	_sweatshirt.name = "Sweatshirt"
	add_child(_sweatshirt)
	_apply_pose()

## grip=1 wraps around a local X cylinder, axis through (0,-.047,-.076)
## at the default 32 mm radius. pinch=1 brings thumb and index together.
## tap controls just the index finger, for the mouse at the desk.
func pose(grip: float=0., pinch: float=0., tap: float=0.) -> void:
	if is_equal_approx(_grip,grip) and is_equal_approx(_pinch,pinch) and is_equal_approx(_tap,tap) and _fingers == Vector4.ZERO and _desk_contact == 0. and _thumb_out == 0. and _pointing == 0.:
		return
	_desk_contact = 0.
	_pointing = 0.
	_thumb_out = 0.
	_grip = clampf(grip,0.,1.)
	_pinch = clampf(pinch,0.,1.)
	_tap = clampf(tap,0.,1.)
	_fingers = Vector4.ZERO
	_apply_pose()

## Reach around the bottle first, then close the thumb after the fingers
## have taken the weight. This avoids sweeping a pad through the cylinder.
func grasp(grip:float, spread_thumb:float) -> void:
	var g := clampf(grip,0.,1.)
	var u := clampf(spread_thumb,0.,1.)
	if _grip == g and _thumb_out == u and _desk_contact == 0. and _pinch == 0. and _tap == 0. and _fingers == Vector4.ZERO and _pointing == 0.:
		return
	_desk_contact = 0.
	_pointing = 0.
	_thumb_out = u
	_grip = g
	_pinch = 0.
	_tap = 0.
	_fingers = Vector4.ZERO
	_apply_pose()

## Lifting a pull tab is not a two-finger pinch. The thumb opposes the rolled
## rim and the proximal phalanx extends as the index hooks under the ring.
## Angles are absolute flexion and abduction in the plane of the hand. The
## slightly staggered release of the unused fingers keeps them off the lid.
func tab_pose(weight:float, pull:float) -> Dictionary:
	var w := clampf(weight,0.,1.)
	var u := clampf(pull,0.,1.)
	var correction := 4.*u*(1.-u)
	var flex := [
		Vector3(.71,27.17,60.31).lerp(Vector3(-11.95,30.31,73.18),u) + correction*Vector3(-.30,-2.05,-2.02),
		Vector3(-6.,15.,36.) + Vector3(-3.,-1.,2.)*u,
		Vector3(-3.,23.,43.) + Vector3(-2.,1.,3.)*u,
		Vector3(2.,33.,56.) + Vector3(-1.,2.,4.)*u,
		Vector3(20.96,13.94,3.8).lerp(Vector3(21.48,12.64,3.83),u)+correction*Vector3(-.02,-.23,.045)]
	var lateral := [
		Vector3(1.67,.94,.04).lerp(Vector3(7.25,3.36,.54),u)+correction*Vector3(.03,.29,.29),
		Vector3(-1.,-.7,1.),Vector3(-4.,-2.,1.),Vector3(-9.,-5.,-1.),
		Vector3(33.52,10.93,-6.92).lerp(Vector3(32.81,6.27,-12.33),u)+correction*Vector3(.875,-.13,-.825)]
	var loose := [Vector3(2.,16.,31.),Vector3(1.,11.,22.),Vector3(4.,18.,35.),Vector3(6.,25.,42.),Vector3(18.,11.,5.)]
	for i in 5:
		var point := _base(i)
		var blend := smoothstep(float(i)*.032,1.,w) if i<4 else w
		for j in 3:
			var a := deg_to_rad(lerpf(loose[i][j],flex[i][j],blend))
			var b := deg_to_rad(lateral[i][j])*(-_sign)
			var direction := Vector3(sin(b)*cos(a),-sin(a),-cos(b)*cos(a))
			var dorsal := Vector3(-.836*_sign,.45,.30) if i==4 else Vector3.RIGHT.cross(direction)
			_set_segment(i,j,point,direction,dorsal)
			point += direction*(float(DIGITS[i][3+j])*.001)
	# Invalidate the standard pose cache when returning to the bottle.
	_tap = -1.
	return {
		"index": _skeleton.get_bone_global_pose(3)*Vector3(0.,-.00236,-.02058),
		"thumb": _skeleton.get_bone_global_pose(15)*Vector3(-_sign*.0053,-.0048,-.0259)}

## Loose fingers have a cascade from the index to the little finger.
## A resting hand does not wrap around the cylinder used for props.
func relaxed(curl:float) -> void:
	_desk_contact = 0.
	_pointing = 0.
	_thumb_out = 0.
	_grip = 0.
	_pinch = 0.
	_tap = 0.
	_fingers = Vector4.ZERO
	_apply_thumb()
	var amount := clampf(curl/.325,0.,1.4)
	for i in 4:
		var point := _base(i)
		var flex:Vector3 = [Vector3(10,26,34),Vector3(13,33,45),Vector3(17,42,56),Vector3(22,49,66)][i]
		for j in 3:
			var pitch := deg_to_rad(flex[j]*amount)
			var spread:float = [-.047,-.009,.028,.082][i]*_sign
			var axis := Vector3(spread,-sin(pitch),-cos(pitch)).normalized()
			_set_segment(i,j,point,axis,Vector3.RIGHT.cross(axis))
			point += axis*float(DIGITS[i][3+j])*.001
	_grip = -2.

# Lift from the knuckle, keeping each joint connected. The next desk
# sample restores the calibrated pose before applying any new offset.
func ease_fingers(weights:Vector4) -> void:
	if weights == Vector4.ZERO:
		return
	for i in 4:
		if weights[i]<=0.:
			continue
		var point := _base(i)
		for j in 3:
			var frame := _skeleton.get_bone_pose(1+i*3+j).basis
			frame = Basis(Vector3.RIGHT,weights[i]*(.082+.034*j))*frame
			_set_segment(i,j,point,-frame.z,frame.y)
			point -= frame.z*float(DIGITS[i][3+j])*.001
	_grip = -2.

## Independent tap weights on index, middle, ring and little fingers.
func type_keys(taps: Vector4) -> void:
	desk_pose(1.,taps,0.)

## A thumb at the space bar sits higher than one wrapped around a mouse.
## Ring and little fingers cradle the side rather than hovering over it.
func desk_pose(contact:float,taps:Vector4,click:float) -> void:
	PcHands.desk_pose(self,contact,taps,click)

## Brace on a soft mattress. The heel of the hand takes load before the
## fingertips flatten out. Thumb opens to the side instead of going through
## the bedding, while each finger spreads and straightens at its own rate.
func plant(weight:float,curl:float) -> void:
	relaxed(curl)
	_support_pose(weight,false)

## Press into the desk from the live seated/free pose. Only the heel of
## the palm and one row of fingers are loaded; don't flatten the whole
## hand before it leaves the keyboard or under its previous fingertip.
func table_press(weight:float) -> void:
	if weight>.00001:
		_support_pose(weight,true)

func _support_pose(weight:float,on_table:bool) -> void:
	var w := clampf(weight,0.,1.)
	for i in 5:
		var point := _base(i)
		var travel := Vector3.ZERO
		for j in 3:
			var current := _skeleton.get_bone_global_pose(1+i*3+j).basis
			var target:Vector3
			var up:Vector3
			if i==4:
				target = [Vector3(-.84*_sign,.172,-.52),Vector3(-.39*_sign,.048,-.92),Vector3(.059*_sign,.011,-.998)][j]
				up = Vector3(-.630*_sign,.82,.22).normalized()
			else:
				var spread:float = [-.097,-.026,.047,.142][i]
				var lift:float = [.101,.080,.031][j]
				target = Vector3(_sign*spread,lift,-1.).normalized()
				up = Vector3.UP
			if on_table:
				# Metacarpals over the hard edge, loosely arched DIP.
				# Independent lengths and spread are preserved under load.
				if i<4:
					target.y = [.094,-.033,-.116][j]+[.008,.0,-.005,.014][i]
				else:
					target.y += [.021,.012,.001][j]
			var load := smoothstep(float(i)*.041,.87+float(i)*.032,w)
			travel = _arc_mix(-current.z,target.normalized(),load)
			_set_segment(i,j,point,travel,_arc_mix(current.y,up,load))
			point += travel*float(DIGITS[i][3+j])*.001
	_tap = -1.

## Extend the index toward a small switch, curling the remaining digits.
## Returns the animated contact pad in wrist space, not a guessed hand offset.
func indicate(amount:float, pressure:float) -> Vector3:
	_desk_contact = 1.
	_pointing = amount
	_thumb_out = 0.
	_grip = 0.
	_pinch = 0.
	_tap = pressure*.19
	_fingers = Vector4.ZERO
	_apply_pose()
	return _skeleton.get_bone_global_pose(3)*Vector3(0.,-.0054,-.017)

## The pad follows the final phalanx while the hand relaxes at the case.
func middle_pad() -> Vector3:
	return _skeleton.get_bone_global_pose(6)*Vector3(0.,-.002,-.021)

func set_grip_radius(value: float) -> void:
	var r := clampf(value,.016,.045)
	if not is_equal_approx(r, _grip_radius):
		_grip_radius = r
		_apply_pose()

## Keep the sleeve connected even as the wrist turns to open the fridge.
func set_elbow(world: Vector3, supported_knit:float=0.) -> void:
	if _sweatshirt == null or not is_inside_tree():
		return
	var arm := to_local(world)
	var axis := arm.normalized()
	if arm.length_squared() < .000001:
		return
	# Rotate the proximal wrist rings with the cuff. Otherwise a sharply
	# bent hand would push its flat cut end through the upper sleeve.
	if _precision:
		# The elbow follows the hand instead of kinking the wrist at the cuff.
		var arc := Vector3.BACK.angle_to(axis)
		var limit := deg_to_rad(31.)
		if arc > limit:
			axis = Vector3.BACK.slerp(axis,limit/arc).normalized()
	var rotation_to_arm := Quaternion(Vector3.BACK,axis)
	var frame := Basis(rotation_to_arm)
	_skeleton.set_bone_pose_rotation(FOREARM_BONE,rotation_to_arm)
	# The cloth (not the arm or contact pad) flattens slightly against
	# the edge of the table as weight settles onto the mouse.
	var knit_scale := lerpf(1.,.79,clampf(supported_knit,0.,1.))
	_sweatshirt.basis = Basis(frame.x,frame.y*knit_scale,axis*clampf(arm.length()/SLEEVE_LENGTH,.30,2.1))

func _apply_pose() -> void:
	if _skeleton == null:
		return
	for i in 4:
		var digit: Array = DIGITS[i]
		var point := _base(i)
		var direction_offset: float = [-.042,-.011,.036,.115][i] * _sign
		if not right and i==2:
			direction_offset += .072*_desk_contact
		if right and i==2:
			direction_offset += .041*_desk_contact
		var tap := clampf(_fingers[i] + (_tap if i == 0 else 0.),0.,1.)
		var relaxed: float = [1.,2.,4.,8.][i]
		var previous := 0.
		# Solve contact against the can, then blend with relaxed and pinch
		# poses. Normalise after interpolation so no phalanx changes length.
		var cylinder := Vector3(0.,-.015 - _grip_radius,-.076)
		var wrap_point := point
		var pinch_points := _index_pinch() if i == 0 and _pinch > 0. else PackedVector3Array()
		for j in 3:
			var segment_length: float = digit[3 + j] * .001
			var relaxed_angle: float = [relaxed - 2.,relaxed + 6.,relaxed + 10.][j]
			if _pointing > 0. and i>0:
				relaxed_angle += ([25.,88.,137.][j] + (i-1)*3.)*_pointing
			if right and _desk_contact > 0. and i>=2:
				var curve:float = [6.,21.,24.][j] if i==2 else [20.,49.,51.][j]
				relaxed_angle += curve*_desk_contact*(1.-_pointing)
			var pitch := deg_to_rad(relaxed_angle + tap * [9.,11.,8.][j])
			var forward := Vector3(direction_offset,-sin(pitch),-cos(pitch)).normalized()
			if _grip > 0.:
				var dv := wrap_point - cylinder
				var distance_from_axis := Vector2(dv.y,dv.z).length()
				var contact_radius := _grip_radius + float(digit[2]) * (.00091 - j * .000075)
				var arc := atan2(-dv.z,dv.y)
				var tangent := arc + acos(clampf(contact_radius / maxf(.001,distance_from_axis),-1.,1.))
				tangent = clampf(tangent,previous,previous + 1.59)
				previous = tangent
				var direction := Vector3(0.,-sin(tangent),-cos(tangent))
				wrap_point += direction * segment_length
				forward = _arc_mix(forward, direction, _grip)
			if _pinch > 0.:
				var pinched: Vector3
				if i == 0:
					pinched = (pinch_points[j + 1] - pinch_points[j]).normalized()
				else:
					var tuck_angle: float = deg_to_rad([12.,53.,84.][j] + (i - 1) * 9.)
					pinched = Vector3(direction_offset,-sin(tuck_angle),-cos(tuck_angle)).normalized()
				forward = _arc_mix(forward, pinched, _pinch)
			var up := Vector3.RIGHT.cross(forward).normalized()
			_set_segment(i,j,point,forward,up)
			point += forward * segment_length
	_apply_thumb()

func _apply_thumb() -> void:
	var point := _base(4)
	var open := PackedVector3Array([
		point,
		Vector3(-.052*_sign,-.018,-.060),
		Vector3(-.062*_sign,-.023,-.092),
		Vector3(-.064*_sign,-.026,-.119)])
	if _desk_contact > 0.:
		var bent := PackedVector3Array([
			point,
			Vector3(-.051*_sign,-.020 if right else -.011,-.060),
			Vector3((-.061 if right else -.057)*_sign,-.025 if right else -.010,-.092),
			Vector3((-.061 if right else -.054)*_sign,-.033 if right else -.011,-.119)])
		for j in range(1,4):
			open[j] = open[j].lerp(bent[j],_desk_contact)
	var spread := PackedVector3Array([
		point,
		Vector3(-.046*_sign,-.036,-.006),
		Vector3(-.055*_sign,-.065,.003),
		Vector3(-.053*_sign,-.090,.009)])
	var r := _grip_radius
	var grip := PackedVector3Array([
		point,
		Vector3(-.044*_sign,-.014-r*.63,-.068+r),
		Vector3(-.041*_sign,-.022-r*1.50,-.071+r),
		Vector3(-.025*_sign,-.036-r*1.66,-.057)])
	var pinch := PackedVector3Array([
		point,
		Vector3(-.044*_sign,-.022,-.063),
		Vector3(-.046*_sign,-.043,-.092),
		Vector3(-.030*_sign,-.048,-.118)])
	for j in 3:
		var axis := (open[j+1] - open[j]).normalized()
		var wrap := (grip[j+1] - grip[j]).normalized()
		var pull := (pinch[j+1] - pinch[j]).normalized()
		axis = _arc_mix(_arc_mix(axis,wrap,_grip),pull,_pinch)
		if _thumb_out > 0.:
			axis = _arc_mix(axis,(spread[j+1]-spread[j]).normalized(),_thumb_out)
		var outward := Vector3(-_sign, .15, .16)
		outward = _arc_mix(outward.normalized(), Vector3(-_sign * .5,-.4,.78).normalized(),_grip)
		outward = _arc_mix(outward,Vector3(-_sign*.63,-.78,.05).normalized(),_pinch)
		if _thumb_out > 0.:
			outward = _arc_mix(outward,Vector3(-_sign,.1,.25).normalized(),_thumb_out)
		_set_segment(4,j,point,axis,outward)
		point += axis * (float(DIGITS[4][3+j]) * .001)

func _index_pinch() -> PackedVector3Array:
	# Two-link IK plus a terminal pad. Aim at the thumbnail, not its joint.
	var a := _base(0)
	var tip := Vector3(-.031*_sign,-.035,-.122)
	var end := Vector3(0.,-.95,.312).normalized()
	var c := tip - end * .021
	var to_c := c - a
	var reach := to_c.length()
	var u := to_c.normalized()
	var v := (Vector3.UP - u*u.y).normalized()
	var h := (.043*.043 - .026*.026 + reach*reach) / (2.*reach)
	var b := a + h*u + sqrt(maxf(0., .043 * .043 - h*h)) * v
	return PackedVector3Array([a,b,c,tip])

func _arc_mix(a: Vector3, b: Vector3, t: float) -> Vector3:
	if t <= .00001:
		return a
	if t >= .99999:
		return b
	return a.slerp(b,t).normalized()

func _set_segment(i: int, j: int, start: Vector3, direction: Vector3, dorsal: Vector3) -> void:
	var z := -direction
	var x := dorsal.cross(z).normalized()
	if x.length_squared() < .1:
		x = Vector3.RIGHT
	var y := z.cross(x).normalized()
	_skeleton.set_bone_pose(1+i*3+j, Transform3D(Basis(x,y,z),start))

func _base(i: int) -> Vector3:
	var digit: Array = DIGITS[i]
	return Vector3(float(digit[0]) * _sign, -9. if i == 4 else -1., -float(digit[1])) * .001

func _add_bone(id: String, origin: Vector3) -> void:
	var n := _skeleton.add_bone(id)
	_skeleton.set_bone_rest(n, Transform3D(Basis.IDENTITY,origin))

## The palm loft terminates in four separate arches instead
## of a flat cap. Adjacent arches share their outer vertices in wrist space,
## including skin weight, so flexing one digit never opens a crack in the web.
func _web(i:int, k:int) -> Array:
	var a := TAU*float(k%20)/20.
	var side := cos(a)
	var y := sin(a)
	var d:Array = DIGITS[i]
	var other := i+(1 if side*_sign>0. else -1)
	var half_width:float = d[2]*.94
	var depth := float(d[1])+5.
	var center := _base(i)*1000.
	var edge := pow(absf(side),4.)
	if other>=0 and other<4:
		half_width = absf(center.x-_base(other).x*1000.)*.5
		depth = lerpf(depth,(float(d[1])+float(DIGITS[other][1]))*.5+3.1,edge)
	var p := Vector3(center.x+side*half_width,-1.+float(d[2])*y*(1.025 if y>0. else 1.10),-depth)
	var warm := SKIN.lerp(RED,.19+.21*edge)
	var shade := warm.lerp(CREASE,.18*edge).lerp(LIGHT,maxf(y,0.)*.19)
	var normal := Vector3(side,y,.02).normalized()
	if other>=0 and other<4 and absf(y)<.0001:
		normal = Vector3.FORWARD
	if y>0.:
		var hood:float = HEAD_HEIGHT[i]*.32*pow(y,2.)
		p.y += hood
		p.z += .27*side*CREST_SHIFT[i]*y
		shade = shade.lerp(RED,.13*y)
		shade = shade.lerp(LIGHT,hood*.092)
	return [p,normal,shade,1+3*i,.57*(1.-edge)]

func _sculpt_hand() -> void:
	# Z, centre X, centre Y, half width, half height, warmth.
	# Explicit wrist, metacarpals and arched knuckle line, rather than a box.
	var cross_sections := [
		[ 45.,  1.,  0.,  1.,  1.,.04],
		[ 41.,  1.,  0., 29., 21.,.07],
		[ 31.,  1.,  0., 31., 23.,.07],
		[ 21.,  1.,  1., 30.1, 21.7,.07],
		[ 14.,  1.,  1., 29.8, 20.6,.04],
		[ 10.,  1.,  1., 29.4, 19.8,.12],
		[  7., .3, .6, 29.5, 19.1,.18],
		[  4., .1, .2, 29.7, 18.5,.09],
		[  1.,  0.,  0., 30., 18.,.03],
		[ -.5,  0.,  0., 30.4, 17.8,.08],
		[ -2.,  0.,  0., 31., 18.,.20],
		[ -5.,  0.,  0., 31.4, 17.8,.07],
		[ -9.,  0.,  0., 32., 18.,.05],
		[-13., -.5,  0., 33.2, 18.5,.01],
		[-17., -1.,  0., 35., 19.,.00],
		[-22.,-1.6, -.4, 36.3, 19.1,.01],
		[-27., -2., -1., 38., 19.,.00],
		[-32.,-2.7,-1.5, 39.2, 18.6,.02],
		[-37., -3., -2., 40., 18.,.04],
		[-42., -3., -2., 41.1, 17.5,.05],
		[-48., -3., -2., 42., 17.,.06],
		[-52.,-2.5, -2., 42., 16.4,.07],
		[-56., -2., -2., 42., 16.,.07],
		[-65., -1., -1., 41., 15.,.11],
		[-72.,  0.,  0., 40., 14.,.24],
		[-78.,  0.,  0., 39., 13.,.32],
		[-82.,  0.,  0., 36., 10.,.15],
		[-86., -1., -1., 32.,  5.,.04],
		[-87., -2., -1., 27., .2,.05]
	]
	var loops := 80
	var begin := _vertices.size()
	for j in cross_sections.size():
		var p: Array = cross_sections[j]
		for k in loops+1:
			var a := TAU*float(k%loops) / loops
			var side := cos(a)
			var n := sin(a)
			var x := float(p[1]) * _sign + signf(side) * pow(absf(side),.84) * float(p[3])
			var y := float(p[2]) + signf(n) * pow(absf(n),.72) * float(p[4])
			var z: float = p[0]
			var end := smoothstep(52.,82.,-z)
			var crest := 0.
			for i in 4:
				var dx := x - float(DIGITS[i][0]) * _sign * (.75 + .25 * end)
				crest += exp(-.014*dx*dx)
			if n > 0.:
				y += crest * smoothstep(5.,58.,-z) * (1.1 + 1.0 * end) * n
				y -= 2. * n * absf(side) * (1.-smoothstep(41.,45.,z))
			if n < 0.:
				y -= 3.2 * exp(-.005*pow(x*_sign+21.,2.)) * -n * smoothstep(9.,36.,-z)
			z += end * (maxf(0.,x*_sign) * .28 + maxf(0.,-x*_sign) * .135)
			var normal := Vector3(side *.60, n, 0.).normalized()
			var color := SKIN.lerp(RED,float(p[5]))
			color = color.lerp(LIGHT,clampf(crest*n*.28 + n*.10,0.,1.))
			if n < -.2:
				color = color.lerp(PAD,.38)
			var taper := smoothstep(5.,30.,-z)*(1.-smoothstep(49.,71.,-z))
			var lateral := x*_sign
			if n>0.:
				# The top of the wrist is a shallow saddle, with higher
				# styloid toward the little finger and a soft hollow
				# beside the thumb. Keep the seam and contact pads intact.
				var distal := smoothstep(13.,29.,-z)*(1.-smoothstep(53.,64.,-z))
				var hollow := exp(-.009*pow(lateral+21.+.085*z,2.))
				var bank := exp(-.008*pow(lateral-22.+.105*z,2.))
				var wrist_fade := (1.-smoothstep(4.,12.,z))*smoothstep(-15.,-2.,z)
				y += n*n*(1.12*bank*distal-1.08*hollow*distal-.68*wrist_fade*hollow)
				# Small variation along the extensors. Broken, desaturated
				# strands fade under the knuckles instead of painted lines.
				var depth := sin(z*.18)*1.6 + sin(z*.047)*3.2
				var strand := exp(-.033*pow(lateral-6.+z*.116-depth,2.))
				var branch := exp(-.074*pow(lateral+15.-z*.081+depth,2.))
				color = color.lerp(COOL,(strand*.30+branch*.13)*taper*n)
				y += (.47*strand+.24*branch)*taper*n
				color = color.lerp(RED,.30*crest*end*n)
				# Small hollows flanking, not covering, the bone ridges.
				var channel := clampf((1.-crest)*smoothstep(27.,69.,-z),0.,1.)
				color = color.lerp(CREASE,.164*n*channel)
				color = color.lerp(LIGHT,.21*n*taper*crest)
				# Uneven cool border where the knit touches the wrist.
				var edge := smoothstep(-13.+4.*side,16.+2.5*side,z)
				color = color.lerp(COOL,.17*edge)
				var warmth := exp(-.005*pow(lateral+22.,2.)-.002*pow(z+27.,2.))
				var near_tendon := exp(-.042*pow(lateral+9.5+z*.091,2.))
				color = color.lerp(RED,.13*n*distal*warmth)
				color = color.lerp(COOL,.10*n*distal*near_tendon)
			elif n<-.23:
				var arch := exp(-.028*pow(z+54.+lateral*.14+sin(lateral*.075)*4.,2.))
				var fold := exp(-.018*pow(z+26.-lateral*.32,2.))
				color = color.lerp(CREASE,-n*(.22*arch+.21*fold))
			# Ulnar styloid on the little-finger side, a shallow saddle beside
			# the thumb and a soft crease on the palm side of the wrist.
			var styloid := exp(-.009*pow(z+5.0,2.))*pow(maxf(0.,side*_sign),5.)
			y += 2.98*styloid*n
			x += 1.83*_sign*styloid
			if n<0.:
				var joint := exp(-.37*pow(z-1.4-lateral*.118,2.))
				var line := exp(-.19*pow(z+6.6+sin(lateral*.12)*1.8,2.))
				color = color.lerp(CREASE,-n*(.29*joint+.22*line))
				y += -n*(.6*joint+.4*line)
			else:
				var draw := smoothstep(9.,68.,-z)
				var stand := smoothstep(24.,63.,-z)
				# Bony dorsum under the skin, four cords slightly diverging
				# from the wrist beneath the knuckles instead of flat stripes.
				for i in 4:
					var centre := lerpf(TENDON_ROOT[i],DIGITS[i][0]+CREST_SHIFT[i],draw)
					var dx := lateral-centre
					var strand := exp(-.095*dx*dx)
					var flank := exp(-.041*pow(dx+4.3,2.))
					y += n*stand*(2.18*strand-1.11*flank)
					color = color.lerp(LIGHT,.19*n*stand*strand)
					color = color.lerp(COOL,.17*n*stand*flank)
				# The first dorsal interosseous is visible between the web
				# and the index, with a depression on its ulnar side.
				var root := exp(-.0038*pow(z+43.,2.)-.0064*pow(lateral+27.,2.))
				y += 2.7*root*n
				color = color.lerp(LIGHT,.12*root*n)
			var bend := smoothstep(-27.,17.,z)
			color = _skin_tone(color,lateral,z,n,.53+.4*end)
			# Thenar pad on the radial (thumb) edge, mirrored in the left hand.
			var pad := exp(-.0022*pow(z+46.,2.))*pow(maxf(0.,-side*_sign),3.)
			x -= 5.4*_sign*pad
			y -= 6.8*pad
			var portion := 1.+j-cross_sections.size()
			if portion>=-5:
				var m := k if k<=40 else 80-k
				var part := mini(3,m/10)
				var finger := 3-part if right else part
				var arc := m-part*10
				var arch := _web(finger,arc if k<=40 else 20-arc)
				var u:float = [.09,.21,.38,.53,.74,1.][5+portion]
				var v := Vector3(x,y,z).lerp(arch[0],u)
				v.z = lerpf(-58.,arch[0].z,u)
				var ridge := pow(maxf(0.,sin(PI*float(arc)/10.)),1.6) if k<40 else 0.
				var peak := sin(PI*u)
				var head := peak*ridge
				var hollow := peak*(1.-ridge)*maxf(0.,n)
				v.y += 1.37*HEAD_HEIGHT[finger]*head - 1.78*hollow
				v.y += .94*maxf(0.,n)*peak
				var tint := color.lerp(arch[2],u).lerp(RED,.53*head)
				tint = tint.lerp(LIGHT,.16*head).lerp(COOL,.30*hollow)
				var flexion := exp(-178.*pow(u-.74,2.))*ridge
				v.y -= .35*flexion
				tint = tint.lerp(CREASE,.31*flexion)
				_vert(v*.001,normal.lerp(arch[1],u).normalized(),tint,0,arch[3],u*u*arch[4])
				continue
			# On the precision grip, the thenar web follows the metacarpal.
			# Its radial half moves as the thumb opposes the index. The
			# inner palm, wrist and all calibrated pads remain independent.
			var base_hill := smoothstep(13.,31.,-z)*(1.-smoothstep(40.,58.,-z))
			var radial := maxf(-side*_sign,0.)
			var web := pow(radial,3.8)*base_hill*smoothstep(-1.,-.12,n) if _precision else 0.
			if web>.0001:
				var tuck := exp(-.005*pow(z+46.,2.))*pow(radial,5.3)
				x += _sign*4.38*tuck
				y += 1.65*tuck
				color = color.lerp(RED,.083*tuck)
				var weight := web*(.48+.071*smoothstep(.15,.64,n))
				_vert(Vector3(x,y,z)*.001,normal,color,0,13,weight)
			else:
				_vert(Vector3(x,y,z)*.001,normal,color,0,FOREARM_BONE,bend)
	_web_row = begin+(cross_sections.size()-1)*(loops+1)
	_connect(begin,loops,cross_sections.size(),8.,.024,.68)

func _sculpt_finger(i: int) -> void:
	var d: Array = DIGITS[i]
	var base := _base(i)
	var first: float = d[3]
	var second: float = first + d[4]
	var tip: float = second + d[5]
	var r: float = d[2]
	var bone := 1+i*3
	# Extra rings either side of the PIP/DIP joints keep the silhouette
	# round while the underlying soft weights compress the inside crease.
	var sections := [
		[-11.,.69,.69,.1],[-8.,1.,.95,.15],[-3.,1.05,1.,.25],[0.,1.05,1.05,.43],
		[5.,1.,1.,.32],[10.,.97,.954,.18],[first*.50,.92,.89,.06],
		[first-11.,.93,.90,.16],[first-7.,.94,.92,.24],
		[first-4.8,.956,.93,.26],[first-3.,.97,.94,.44],
		[first-1.8,.978,.928,.42],[first-1.,.98,.93,.58],
		[first,.98,.90,.70],[first+1.,.98,.93,.46],[first+2.5,.956,.91,.26],
		[first+4.,.93,.89,.35],[first+9.,.87,.85,.15],
		[second-8.,.83,.81,.12],[second-5.,.81,.80,.21],[second-2.,.84,.83,.44],
		[second,.85,.81,.62],[second+2.,.84,.83,.47],[second+4.,.79,.79,.24],
		[lerpf(second+4.,tip-10.,.6),.789,.786,.245],
		[tip-10.,.79,.78,.28],[tip-6.,.76,.70,.34],[tip-3.,.65,.59,.42],
		[tip-1.2,.46,.39,.45],[tip-.36,.226,.217,.34],[tip,.001,.001,.26]]
	var loops := 20
	var begin := _vertices.size()
	var skip := 4 if i<4 else 0
	var guide := PackedVector3Array()
	# Several narrow secondary folds move with the skin, not the texture.
	# Refine only around the two bending lines. Keep the original dorsal
	# samples as the guide for the five plates, independent of resolution.
	var refined := []
	var in_guide := []
	for j in range(skip,sections.size()):
		var a:Array = sections[j]
		refined.append(a)
		in_guide.append(j>=sections.size()-NAIL_ROWS)
		if j==sections.size()-1:
			continue
		var b:Array = sections[j+1]
		var close_pip:bool = a[0]>=first-4.81 and b[0]<=first+4.01
		var close_dip:bool = a[0]>=second-5.01 and b[0]<=second+4.01
		if not (close_pip or close_dip):
			continue
		var count := ceili((float(b[0])-float(a[0]))/.53)
		for j2 in range(1,count):
			var q:float = float(j2)/count
			refined.append([lerpf(a[0],b[0],q),lerpf(a[1],b[1],q),
					lerpf(a[2],b[2],q),lerpf(a[3],b[3],q)])
			in_guide.append(false)
	sections = refined
	for j in sections.size():
		var p: Array = sections[j]
		var z: float = p[0]
		var t: int = 0
		var blend: float
		if z < (first + second)*.5:
			blend = smoothstep(first-7.,first+7.,z)
		else:
			t = 1
			blend = smoothstep(second-5.,second+5.,z)
		for k in loops+1:
			var a := TAU*float(k%loops) / loops
			var side := cos(a)
			var y := sin(a)
			if i<4 and j==0:
				var arch := _web(i,k)
				_vert(arch[0]*.001,arch[1],arch[2],0,arch[3],arch[4])
				continue
			var pad := (1. if y >= 0. else 1.08)
			var radius := r
			# Narrow the lateral silhouette between joints while retaining
			# the underside used by the mouse and keyboard contact tracks.
			if not _precision:
				var shaft := smoothstep(5.,first-9.,z)*(1.-smoothstep(first-9.,first,z))
				var distal := smoothstep(first+1.,second-3.,z)
				radius *= 1.-(.064*shaft+.078*distal)*side*side
			if _precision:
				# Tighter distal phalanges and asymmetric articular ridges.
				var pip := exp(-.04*pow(z-first,2.))
				var dip := exp(-.052*pow(z-second,2.))
				var taper := smoothstep(0.,tip-15.,z)
				radius *= 1.-taper*(.095 if i==4 else .126)+.052*pip+.037*dip
				if y < 0. and (i == 0 or i == 4):
					var press := smoothstep(second+3.,tip-4.,z)
					pad *= 1.-press*.047*pow(-y,4.)
			# A digit tapers continuously. The old row-by-row profile put a
			# dark collar around the whole joint at the flexion hinge. Instead
			# keep the solved contact pad, rounding the two lateral condyles
			# through the dorsal half. Keep the final tip and seat of the nail.
			var xr := float(p[1])
			var yr := float(p[2])
			var surround := smoothstep(-.86,.13,y)
			var smooth_zone := smoothstep(5.,first-9.,z)*(1.-smoothstep(second+2.,tip-10.,z))*surround
			var knuckle_shape := exp(-.014*pow(z-first,2.))
			var distal_shape := exp(-.032*pow(z-second,2.))
			var tapering := smoothstep(7.,tip-10.,z)
			xr = lerpf(xr,.961-.179*tapering+.068*knuckle_shape+.044*distal_shape,smooth_zone)
			yr = lerpf(yr,.939-.164*tapering+.047*knuckle_shape+.035*distal_shape,smooth_zone)
			var point := base + Vector3(radius*xr*side, radius*yr*pad*y, -z) * .001
			var normal := Vector3(side,y,-1.7*smoothstep(tip-7.,tip,z)).normalized()
			if z >= tip-.01:
				normal = Vector3.FORWARD
			var warm := .141+.202*knuckle_shape+.217*distal_shape
			var color := SKIN.lerp(RED,lerpf(float(p[3]),warm,.93*smoothstep(5.,first-9.,z)*(1.-smoothstep(second+3.,tip-9.,z))))
			if y > 0.:
				color = color.lerp(LIGHT,y*.23)
			else:
				color = color.lerp(PAD,-y*.59)
			var knuckle := minf(absf(z-first),absf(z-second))
			var loose_fold := knuckle+.39*sin(a*3.1+float(i)*.78)+.196*side
			var detail := exp(-1.21*loose_fold*loose_fold)
			var bend := exp(-.051*knuckle*knuckle)
			var underside := maxf(-y,0.)
			var top := maxf(y,0.)
			color = color.lerp(RED,bend*(.135+.048*side))
			color = color.lerp(CREASE,detail*(.049+.302*underside+.021*side))
			color = color.lerp(LIGHT,(1.-exp(-.51*knuckle*knuckle))*bend*top*.174)
			# Contact shadows in the webbing are deliberately asymmetric;
			# fingers read separately in the pale fridge light.
			var web := 1.-smoothstep(-2.,first*.70,z)
			color = color.lerp(CREASE,web*(.19+.129*absf(side)))
			color = color.lerp(RED,.103*smoothstep(tip-15.,tip,z))
			color = color.lerp(CUTICLE,smoothstep(tip-16.,tip-13.,z)*(1.-smoothstep(tip-12.,tip-10.,z))*maxf(0.,y)*.39)
			# Preserve the actual contact pads and joint centres of the solved
			# grasp. All dorsal relief dies out before the start of the nail.
			var crease_shift := side*float(CREST_SHIFT[i if i<4 else 0])*.48
			var z1 := z-first+crease_shift
			var z2 := z-second-crease_shift
			var crease_a := exp(-1.72*z1*z1)
			var crease_b := exp(-.92*pow(absf(z1)-2.51,2.))
			var crease_c := exp(-.46*z2*z2)
			var fold := crease_a+.51*crease_b+.78*crease_c
			var hood := exp(-.034*z1*z1)
			var tendon := exp(-.057*z2*z2)
			var extensor := exp(-.121*pow(side*r-crease_shift,2.))
			var free := smoothstep(5.,12.,z)*(1.-smoothstep(tip-21.,tip-15.,z))
			var profile := free*top
			var thick := 1.04*knuckle_shape+.78*distal_shape+.39*extensor-.12*fold
			if i<4 and top>.0:
				# Each extensor hood thickens unevenly into two small
				# condyles. Fade long before the nail seating and leave
				# the palmar vertex envelope used by all contact IK exact.
				var bias:Vector2 = CONDYLE[i]
				var width := .44+.14*bias.y
				var torso := exp(-pow((side*_sign-bias.x*.12)/width,2.))
				var far_side := exp(-pow((side*_sign+bias.x*.21+.38)/.323,2.))
				var midstep := exp(-.030*pow(z1-.44*bias.x,2.))
				var ripple := exp(-.052*pow(z2+.61*bias.x,2.))
				var no_nail_overlap := 1.-smoothstep(second-8.,second-2.,z)
				thick += (.59*torso*midstep+.21*far_side*ripple)*bias.y*no_nail_overlap
				color = color.lerp(LIGHT,top*.108*midstep*torso)
				color = color.lerp(RED,top*.087*midstep*(1.-torso*.7))
			point.y += .001*profile*thick
			point.x += .001*profile*(.15*side-.83*side*smoothstep(8.,first-10.,z)+crease_shift*.44)
			# Warmer blood supply over both articulations; paler compressed
			# skin on the crown. Never a single dark stripe around a digit.
			color = color.lerp(CREASE,clampf(fold*(.045*top+.18*underside),0.,.39))
			color = color.lerp(RED,.20*maxf(hood,tendon)*top)
			color = color.lerp(LIGHT,maxf(hood,tendon)*(.32-fold*.09)*top)
			color = color.lerp(LIGHT,.17*extensor*profile)
			# Hand-specific arcs and variable-depth furrows over each knuckle.
			# The inner surface retains the calibrated curve of a gripping pad.
			if top>.0 and z<second+4. and z>first-10.:
				var distal := z>(first+second)*.5
				var distance := z-(second if distal else first)
				var end_blend := (1.-smoothstep(2.5,4.,distance)) if distal else (1.-smoothstep(3.,6.,distance))
				var source := smoothstep(-6.,-3.,distance)*end_blend
				if source>0.:
					var v := side*_sign
					var arch := (v*v-.26)*.94+v*float(CREST_SHIFT[mini(i,3)])*.33
					var shift := .17*sin(5.*v+2.17*i)+.11*sin(10.*v+distance)
					point.z += source*top*(arch+shift)*.001
					var middle := distance+.17*sin(i*1.73)
					var left := distance+(1.77 if distal else 2.24)+v*.41
					var rightfold := distance-(1.79 if distal else 2.11)+v*.29
					var trough := exp(-4.2*middle*middle)
					var accent := exp(-4.7*left*left)*(.62+.26*v)
					accent += exp(-5.3*rightfold*rightfold)*(.69-.24*v)
					var line := (trough+accent*.67)*source*pow(top,2.14)*(.49+.17*sin(v*4.+distance+float(i)*.83))
					if i==4:
						line *= .51+.195*cos(v*5.8+distance)
					elif distal:
						line *= .71+.17*sin(v*3.7+float(i))
					var lip := exp(-5.4*pow(middle+.63,2.))+.67*exp(-4.7*pow(left+.58,2.))+.6*exp(-6.*pow(rightfold-.57,2.))
					lip *= source*pow(top,1.69)*(.49 if i==4 or distal else .86)
					point.y += (.046*lip-.111*line)*.001
					color = color.lerp(Color("#65362d"),minf(.42,.382*line))
					color = color.lerp(Color("#e1ac8e"),minf(.23,.135*lip))
			color = _skin_tone(color,(base.x*1000.+side*radius)*_sign,base.z*1000.-z,y,.18+.57*free)
			if in_guide[j] and k<=10:
				guide.append(point)
			if i==4 and z<26.:
				# The thenar transition widens gradually into the base of the
				# thumb. The terminal pad/ring anchors stay untouched.
				var base_blend := smoothstep(-8.,24.,z)
				var saddle := exp(-.005*pow(z-13.,2.))*(1.-smoothstep(20.,26.,z))
				point.x += .0096*_sign*(1.-base_blend)+.0026*side*saddle
				point.y += .004*(1.-base_blend)+.0033*y*saddle
				color = color.lerp(SKIN,.37*saddle)
				_vert(point,normal,color,0,bone,base_blend)
			elif z < 5.:
				_vert(point, normal, color, 0, bone, smoothstep(-10.,5.,z))
			else:
				_vert(point, normal, color, bone+t, bone+t+1, blend)
	_nail_profiles.append(guide)
	if i<4:
		var web := begin
		_connect(web,loops,sections.size(),3.,.024,.79)
		for k in loops+1:
			var arc := (3-i if right else i)*10+mini(k,20-k)
			var palm := _web_row+(arc if k<=10 else 80-arc)
			var finger := web+k
			var shared := _normals[palm].lerp(_normals[finger],.67).normalized()
			_normals[palm] = shared
			_normals[finger] = shared
			_uv[finger] = _uv[palm]
			for l in 4:
				_tangents[finger*4+l] = _tangents[palm*4+l]
	else:
		_connect(begin,loops,sections.size(),3.,.024,.63)
	var tip_size := r*((.905 if i==4 else .874) if _precision else 1.)
	_nail_specs.append([base,tip,tip_size,bone+2])

## Dorsal samples for the nail artist. Each row has eleven points,
## from radial edge through the ridge to the opposite edge.
func _nail_guide(index:int) -> PackedVector3Array:
	return _nail_profiles[index]

# Fine, uneven tones in bind coordinates, not broad bands wrapped
# around each finger. These move with the skin but do not alter IK.
func _skin_tone(base:Color,x:float,z:float,outer:float,strength:float) -> Color:
	var a := sin(x*.23+z*.19+.54)*sin(z*.141-x*.17)
	var b := sin(x*.147-z*.071-.64)*sin(x*.078+z*.098+1.81)
	var tau := (.66*a+.34*b)*(.0092+.003*maxf(0.,outer))*strength
	var saturated := base.lerp(RED,.05*maxf(0.,b*outer)*strength)
	return Color(saturated.r+tau*1.08,saturated.g+tau*.87,saturated.b+tau*.78,saturated.a)

func _sculpt_sleeve() -> void:
	# Gentle twist and irregular loose folds transition to a close ribbed cuff.
	var n := 88
	var base_color := Color("#3e4e63")
	var cuff_color := Color("#324358")
	var folds := [
		[382.,2.,.2],[380.,62.,.6],[340.,62.,1.],[290.,59.,.85],[250.,62.,1.],
		[222.,56.,.9],[214.,54.,.77],[209.,54.,.82],[199.,57.,1.07],[178.,55.,1.1],
		[152.,48.,.7],[142.,54.,1.06],[131.,51.,1.],[118.,45.,.8],[111.,49.,1.],
		[103.,49.,.99],[91.,43.,.76],[85.,45.,1.05],[75.,46.,1.05],[67.,44.,.81],
		[63.,41.,.69],[62.,40.,.6],[60.,39.5,.9],[58.,39.,1.1],[55.,38.,1.],
		[53.,38.,.89],[24.,37.,1.],[21.,36.,.79],[18.,36.,.9],[16.,36.,1.06],
		[14.,35.,1.],[13.,34.,.64],[15.,30.,.62],[18.,26.,.51],
		[19.3,23.,.47],[20.6,18.3,.40],[21.5,12.,.31],[22.,2.,.29]]
	if body_sleeve:
		# The continuous garment already covers the elbow and forearm.
		folds = [[79.,21.,.64],[76.,39.,.86],[68.,41.,.93]]+folds.slice(19)
		base_color = Color("233c3e")
		cuff_color = Color("1e3437")
	for j in folds.size():
		var p: Array = folds[j]
		var z: float = p[0]
		var t := smoothstep(54.,99.,z)
		for k in n+1:
			var a := TAU*float(k%n)/n
			var u := cos(a)
			var v := sin(a)
			var rib := 1. if k % 2 == 0 else -1.
			var wrinkle := sin(3.*a+z*.023)*1.6 + cos(7.*a-z*.031)*1.35 + sin(11.*a+z*.022)*.59
			var radius := float(p[1]) + wrinkle*t + rib*.39*(1.-t)
			var point := Vector3(u*radius,v*radius*.91,z + (v*7.+u*5.+sin(2.*a-z*.045)*6.)*t+1.5*u)
			var lean := 0.
			if j>0 and j<folds.size()-1:
				lean = clampf((float(folds[j+1][1]) - float(folds[j-1][1])) / maxf(1.,float(folds[j-1][0]) - float(folds[j+1][0])),-1.35,1.35)
			var normal := Vector3(u,v*1.07,lean).normalized()
			if j>=folds.size()-7:
				# The knitted hem rolls under itself. A cotton gusset
				# closes the wrist even in a deeply flexed supporting pose.
				normal = Vector3(-u*.46,-v*.5,-1.).normalized()
			var color := base_color if z >= 62. else cuff_color
			# The sewn seam travels up the inner sleeve and fades just
			# before the ribbing. One material with a continuous weave.
			var seam := exp(-42.*(1.-cos(a+1.79+.234*t)))
			var bright := float(p[2]) + .035*wrinkle*t + rib*.133*(1.-t) - .133*seam*t
			bright += .028*sin(3.*a+z*.13)*smoothstep(19.,48.,z)
			# The pair of narrow, worn cover stitches dies out at the cuff.
			var thread := exp(-232.*(1.-cos(a+1.886+.234*t)))
			thread += exp(-232.*(1.-cos(a+1.701+.234*t)))
			bright += thread*(.27+.045*cos(z*.63))*smoothstep(59.,75.,z)
			if j==folds.size()-13 or j==folds.size()-10:
				bright += .214+.042*cos(5.*a+.9)
			color = Color(color.r*bright,color.g*bright,color.b*bright)
			_vert(.001*point,normal,color,0)
	_connect(0,n,folds.size(),1.,.254,.49)

func _vert(pos: Vector3, normal: Vector3, tint: Color, a: int, b: int=0, w: float=0.) -> void:
	_vertices.append(pos)
	_normals.append(normal)
	_tangents.append_array(PackedFloat32Array([1.,0.,0.,1.]))
	_uv.append(Vector2.ZERO)
	_colors.append(tint)
	_bones.append_array(PackedInt32Array([a,b,0,0]))
	_weights.append_array(PackedFloat32Array([1.-w,w,0.,0.]))

func _tangent(i:int, axis:Vector3, chirality:float) -> void:
	var normal := _normals[i]
	var projected := axis-normal*axis.dot(normal)
	var tangent := projected.normalized()
	if tangent.length_squared() < .5:
		tangent = normal.cross(Vector3.UP).normalized()
		if tangent.length_squared() < .5:
			tangent = normal.cross(Vector3.RIGHT).normalized()
	_tangents[i*4] = tangent.x
	_tangents[i*4+1] = tangent.y
	_tangents[i*4+2] = tangent.z
	_tangents[i*4+3] = chirality

func _connect(start:int, sides:int, rows:int, repeat:float, period:float, softness:float) -> void:
	# Round lofts carry a duplicate seam vertex so the knitted warp and
	# skin grain never jump backwards on the final triangle of a ring.
	var step := sides+1
	for j in rows:
		var row := start+j*step
		for k in step:
			var index := row+k
			var across := _vertices[row+((k+1)%sides)]-_vertices[row+((k+sides-1)%sides)]
			var along := _vertices[index+step if j<rows-1 else index]-_vertices[index-step if j>0 else index]
			var surface := along.cross(across).normalized()
			if surface.dot(_normals[index])>0.:
				var slope := softness
				if repeat>=3.:
					# Creases and tiny dorsal terraces carry their
					# geometry normals; the underside contact mask stays
					# matte and unaltered.
					slope = lerpf(softness,minf(.94,softness+.148),smoothstep(.2,.87,_normals[index].y))
				_normals[index] = _normals[index].lerp(surface,slope).normalized()
			_tangent(index,across,-1.)
			_uv[index] = Vector2(float(k)*repeat/sides,-_vertices[index].z/period)
			if j<rows-1 and k<sides:
				_indices.append_array(PackedInt32Array([index,index+1,index+1+step,index,index+1+step,index+step]))

func _take_arrays(skinned:bool) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	if skinned:
		arrays[Mesh.ARRAY_BONES] = _bones
		arrays[Mesh.ARRAY_WEIGHTS] = _weights
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_tangents = PackedFloat32Array()
	_uv = PackedVector2Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()
	_weights = PackedFloat32Array()
	_bones = PackedInt32Array()
	return arrays

func _finish_mesh(skinned:bool) -> ArrayMesh:
	var sculpt := ArrayMesh.new()
	sculpt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_take_arrays(skinned))
	if skinned:
		sculpt.surface_set_material(0,SkinMaps.hand())
		for entry in _nail_specs:
			Nails.build(self,entry[0],entry[1],entry[2],entry[3])
		if not _indices.is_empty():
			sculpt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_take_arrays(true))
			sculpt.surface_set_material(1,SkinMaps.nail())
		_nail_profiles.clear()
		_nail_specs.clear()
	else:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .845
		mat.metallic_specular = .216
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var cotton := Art.get_mat("cotton")
		mat.albedo_texture = cotton.albedo_texture
		mat.normal_texture = cotton.normal_texture
		mat.normal_scale = .36
		mat.normal_enabled = mat.normal_texture != null
		sculpt.surface_set_material(0,mat)
	return sculpt

func _piece(form:Template) -> MeshInstance3D:
	var known:WeakRef = _templates.get(form)
	var sculpt:ArrayMesh = known.get_ref() if known else null
	if sculpt == null:
		if form in [Template.KNIT,Template.CUFF]:
			_sculpt_sleeve()
		else:
			_sculpt_hand()
			for i in DIGITS.size():
				_sculpt_finger(i)
		sculpt = _finish_mesh(form not in [Template.KNIT,Template.CUFF])
		_templates[form] = weakref(sculpt)
	var result := MeshInstance3D.new()
	result.mesh = sculpt
	result.layers = FIRST_PERSON_LAYER
	result.extra_cull_margin = .22
	return result
