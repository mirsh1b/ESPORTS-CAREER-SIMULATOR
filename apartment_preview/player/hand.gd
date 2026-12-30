## Shared first-person arm, with a deformable 15-bone finger rig.
## Origin is the wrist, palm down, fingers toward -Z, dimensions in metres.
## In a right arm the thumb is on the -X side. Local +Z points up the sleeve.
## The kitchen and body share HM08 meshes and keep separate poses.
extends Node3D

# Anatomical measurements in mm. X (right-hand frame), Z from wrist, base
# half-width and lengths of the three finger segments. Thumb is handled last.
const Art = preload("res://apartment_preview/art/materials.gd")
const SkinMaps = preload("res://apartment_preview/player/skin.gd")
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
enum Template { KNIT, CUFF }
static var _templates:Dictionary = {}

var right: bool
const RIGHT_SKIN = preload("res://apartment_preview/player/right.res")
const LEFT_SKIN = preload("res://apartment_preview/player/left.res")
var body_sleeve := false
var _precision := false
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
	var skin_mesh := MeshInstance3D.new()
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

func _sculpt_sleeve() -> void:
	# Gentle twist and irregular loose folds transition to a close ribbed cuff.
	var n := 88
	var base_color := Color("275052")
	var cuff_color := Color("1e3437")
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
			_vert(.001*point,normal,color)
	_connect(0,n,folds.size(),1.,.254,.49)

func _vert(pos: Vector3, normal: Vector3, tint: Color) -> void:
	_vertices.append(pos)
	_normals.append(normal)
	_tangents.append_array(PackedFloat32Array([1.,0.,0.,1.]))
	_uv.append(Vector2.ZERO)
	_colors.append(tint)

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

func _take_arrays() -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_tangents = PackedFloat32Array()
	_uv = PackedVector2Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()
	return arrays

func _finish_mesh() -> ArrayMesh:
	var sculpt := ArrayMesh.new()
	sculpt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_take_arrays())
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
		_sculpt_sleeve()
		sculpt = _finish_mesh()
		_templates[form] = weakref(sculpt)
	var result := MeshInstance3D.new()
	result.mesh = sculpt
	result.layers = FIRST_PERSON_LAYER
	result.extra_cull_margin = .22
	return result
