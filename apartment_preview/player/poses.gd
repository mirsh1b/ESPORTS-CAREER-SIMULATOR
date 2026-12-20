## First-person animation tracks. Distances are real metres; keyframe angles
## are in degrees for readability here. The runtime view uses Euler radians.
## Position and orientation are sampled together, so turning to sit never
## snaps the horizon or takes the long arc through a wall.
extends RefCounted

const Fixture = preload("res://apartment_preview/player/fixture_frame.gd")

const STANDING_EYE := 1.63
const STANDING_FOV := 66.0
const DESK_FOV := 65.0
const BED_FOV := 66.0
const FRIDGE_FOV := 65.0

static func direction(eye:Vector3, focus:Vector3) -> Vector3:
	var d := focus - eye
	var flat := Vector2(d.x,d.z).length()
	if flat < .00001:
		return Vector3(signf(d.y)*PI*.49,0.,0.)
	return Vector3(atan2(d.y,flat),atan2(-d.x,-d.z),0.)

static func seated_view(station:Dictionary) -> Vector3:
	var aim := direction(station.eye,station.focus)
	if station.id == "desk":
		# Frame the screen and both hands, not just the wallpaper above.
		aim.x -= .147
	elif station.id=="bed":
		# The pillow props the head just enough to see the socks and knees.
		aim.x -= .160
	return aim

static func blend_angles(a:Vector3,b:Vector3,w:float) -> Vector3:
	return Vector3(lerpf(a.x,b.x,w),lerp_angle(a.y,b.y,w),lerpf(a.z,b.z,w))

static func calm(t:float) -> float:
	var x := clampf(t,0.,1.)
	return x*x*x*(x*(x*6.-15.)+10.)

static func span(a:float,b:float,t:float) -> float:
	return calm((t-a)/(b-a))

## Each station declares its safe approach, final eye position and focus.
## Offsets below follow the designed clearance above the chair and mattress.
## Leaving and arriving use different head tracks, not simply reverse playback.
static func track(station:Dictionary, leaving:bool, start:Vector3, rotation:Vector3, fov:float) -> Array:

	var frame:=Fixture.read(station)
	if frame==Transform3D.IDENTITY:
		return _canonical_track(station,leaving,start,rotation,fov)
	var keys:=_canonical_track(Fixture.local_entry(station,frame),leaving,frame.affine_inverse()*start,Fixture.local_angles(rotation,frame),fov)
	for key:Array in keys:
		key[1]=frame*Vector3(key[1])
		key[2]=Fixture.world_angles(key[2],frame)
	return keys

static func _canonical_track(station:Dictionary, leaving:bool, start:Vector3, rotation:Vector3, fov:float) -> Array:
	var base:Vector3 = station.approach + Vector3.UP*STANDING_EYE
	var eye:Vector3 = station.eye
	var eyes := seated_view(station)
	var begin := [0.,start,rotation,fov]
	if station.id == "desk":
		if leaving:
			return [
				begin,
				[.14,eye+Vector3(.048,-.015,.031),_r(-24.,99.,-.40),65.2],
				[.31,eye+Vector3(.129,.038,.070),_r(-29.,118.,.75),65.4],
				[.47,eye+Vector3(.078,.219,.190),_r(-36.,146.,2.15),65.7],
				[.66,eye+Vector3(.144,.414,.424),_r(-25.,175.,-.75),65.9],
				[.84,base+Vector3(-.072,.013,-.092),_r(-11.,202.,-.47),66.],
				[1.,base,_r(-7.,207.,0.),STANDING_FOV]
			]
		# The gaze already follows the seat on approach. Bend from the
		# incoming heading, avoiding a left-right head flick at the chair.
		var enter := _r(-43.,37.,.05)
		enter.y = lerp_angle(rotation.y,deg_to_rad(43.),.35)
		return [
			begin,
			[.16,base+Vector3(-.082,.011,-.120),enter,66.],
			[.33,eye+Vector3(.191,.388,.385),_r(-47.,49.,.86),65.8],
			[.54,eye+Vector3(.099,.140,.196),_r(-38.,70.,.48),65.5],
			[.68,eye+Vector3(.129,-.009,.066),_r(-24.,86.,-.72),65.3],
			[.86,eye+Vector3(.035,.005,.014),_r(-23.45,90.7,.17),65.],
			[1.,eye,eyes,DESK_FOV]
		]
	if station.id == "bed":
		# BedMotion drives the ocular origin from the spine. These are gaze
		# keys only. Turn the neck before the torso; never spin 180 degrees
		# with the legs. Coming up, see the floor before pressing off.
		if leaving:
			return [
				begin,
				[.08,eye,_r(9.,-1.6,-.6),66.],
				[.21,eye,_r(-11.,-2.7,-1.7),66.],
				[.36,eye,_r(-31.,-19.,-2.27),65.8],
				[.51,eye,_r(-43.,-41.,.4),65.8],
				[.63,eye,_r(-57.,-59.,1.41),65.8],
				[.696,eye,_r(-60.,-70.,1.04),65.8],
				[.79,eye,_r(-45.,-81.,-.45),66.],
				[.91,base,_r(-16.,-78.,-.60),66.],
				[1.,base,_r(-7.,-74.,0.),STANDING_FOV]]
		return [
			begin,
			[.074,base,_r(-58.,71.,-.28),66.],
			[.197,base,_r(-57.,37.,-1.31),66.],
			[.283,base,_r(-61.,5.,-1.09),65.8],
			[.37,base,_r(-60.,-21.,.6),65.8],
			[.503,base,_r(-48.,-37.,1.72),65.7],
			[.61,base,_r(-32.,-29.,2.55),65.75],
			[.721,base,_r(-19.,-11.,2.1),65.9],
			[.841,eye,_r(1.,-2.,.90),66.],
			[.941,eye,eyes+_r(.51,.28,-.35),66.],
			[1.,eye,eyes,BED_FOV]]
	if leaving:
		return [begin,[.48,base+Vector3(.110,-.043,.005),eyes+_r(3.,.4,-.9),65.4],[1.,base,_r(-8.,-95.,0.),STANDING_FOV]]
	return [begin,[.52,eye+Vector3(-.082,.033,-.006),eyes+_r(1.7,-1.,-.58),65.72],[1.,eye,eyes,FRIDGE_FOV]]

static func _r(pitch:float,yaw:float,roll:float) -> Vector3:
	return Vector3(deg_to_rad(pitch),deg_to_rad(yaw),deg_to_rad(roll))

static func _unwrap(value:Vector3,reference:Vector3) -> Vector3:
	return Vector3(value.x,reference.y + wrapf(value.y-reference.y,-PI,PI),value.z)

## C1 time-weighted cubic with zero start and end velocity. Each segment
## gets the neighbouring tangent in seconds, even with uneven key spacing.
static func _curve(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ta:float,tb:float,tc:float,td:float,w:float) -> Vector3:
	var h := tc-tb
	var u := Vector3.ZERO if is_equal_approx(ta,tb) else (c-a)*(h/(tc-ta))
	var v := Vector3.ZERO if is_equal_approx(tc,td) else (d-b)*(h/(td-tb))
	var q := w*w
	return (1.-3.*q+2.*q*w)*b + (w-2.*q+q*w)*u + (3.*q-2.*q*w)*c + (q*w-q)*v

static func sample(keys:Array,t:float) -> Array:
	var i := 1
	while i < keys.size()-1 and t > keys[i][0]:
		i += 1
	var before:Array = keys[maxi(0,i-2)]
	var a:Array = keys[i-1]
	var b:Array = keys[i]
	var after:Array = keys[mini(keys.size()-1,i+1)]
	var w := clampf((t-float(a[0]))/(float(b[0])-float(a[0])),0.,1.)
	var p := _curve(before[1],a[1],b[1],after[1],before[0],a[0],b[0],after[0],w)
	var y := _unwrap(b[2],a[2])
	var z := _curve(_unwrap(before[2],a[2]),a[2],y,_unwrap(after[2],y),before[0],a[0],b[0],after[0],w)
	var fov := lerpf(a[3],b[3],smoothstep(0.,1.,w))
	return [p,z,fov]

static func work_lean(t:float) -> float:
	return .87 + .095*sin(t*.71) + .035*sin(t*1.23)

static func glance_down(t:float) -> float:
	# Two short looks at the keyboard per work cycle.
	var beat := fposmod(t,19.5)
	return (span(3.43,4.2,beat)-span(4.52,5.14,beat))*.88 + span(11.9,12.58,beat)-span(12.86,13.61,beat)
