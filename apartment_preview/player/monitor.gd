## Reversible dolly to the physical monitor, without a camera cut. The
## fullscreen desktop takes over only at the end of the actual 3D track.
extends RefCounted

const Poses = preload("res://apartment_preview/player/poses.gd")
const TRAVEL := .354
const DESK_SCREEN := Vector2(.337,.2696)
var eye := Vector3.ZERO
var angles := Vector3.ZERO
var fov := Poses.DESK_FOV
var weight := 0.
var active := false
var center := Vector3(.252,1.002,1.075)
var dimensions := DESK_SCREEN
var normal := Vector3.RIGHT
var cursor := Vector2(.65,.44)
var pointer_input := false
var _rate := 0.
var _progress := 0.
var _height := .2925
var _pixels := 720.

func bind(room:Node) -> void:
	if not room or not room.has_method("get_monitor_anchor"):
		return
	var anchor:Dictionary = room.get_monitor_anchor()
	center = anchor.center
	normal = anchor.normal.normalized()
	dimensions = anchor.size

func settled(goal:bool) -> bool:
	return _progress == (1. if goal else 0.)

func move_cursor(delta:Vector2) -> void:
	var over := delta*_height/maxf(1.,_pixels)
	cursor = (cursor+over/dimensions).clamp(Vector2(.04,.04),Vector2(.94,.94))
	pointer_input = true

func integrate(delta:float,goal:bool) -> void:
	# Bounded momentum survives a reversal halfway through the track.
	# At either stop the quintic has zero velocity and acceleration.
	if settled(goal):
		_rate = 0.
		return
	_rate = move_toward(_rate,1./1.435 if goal else -1./1.227,8.35*delta)
	_progress = clampf(_progress+_rate*delta,0.,1.)
	if settled(goal):
		_rate = 0.
	weight = Poses.calm(_progress)

func compose(seated_eye:Vector3,seated_angles:Vector3,resolution:Vector2) -> void:
	_pixels = maxf(1.,resolution.y)
	var aspect := maxf(.45,resolution.x/_pixels)
	# Frame every active pixel of the 5:4 LCD. On a narrow viewport back
	# away naturally rather than cropping its sides or stretching the glass.
	_height = maxf(dimensions.y*1.085,dimensions.x*1.076/aspect)
	# Wider panels in portrait would otherwise ask the eye to dolly
	# *behind* its own seated position. Widen the lens instead, and retain
	# the near-plane/edge fit without passing through the chair back.
	var seated_distance:float=(seated_eye-center).dot(normal)
	var forward_limit:=maxf(TRAVEL,seated_distance-.042)
	var distance := minf(forward_limit,maxf(TRAVEL,.5*_height/tan(deg_to_rad(Poses.DESK_FOV)*.5)))
	var goal_lens := rad_to_deg(2.*atan(.5*_height/distance))
	var travel := Poses.span(.10,.99,_progress)
	var turn := Poses.span(0.,.71,_progress)
	var lens := Poses.span(.265,1.,_progress)
	# First the gaze finds the display, then the back bows forward. A tiny
	# vertical arc keeps this recognisably a person rather than a rail zoom.
	eye = seated_eye.lerp(center+normal*distance,travel)
	eye.y += .011*sin(PI*travel)
	angles = Poses.blend_angles(seated_angles,Poses.direction(eye,center),turn)
	angles.z = 0.
	fov = lerpf(Poses.DESK_FOV,goal_lens,lens)
