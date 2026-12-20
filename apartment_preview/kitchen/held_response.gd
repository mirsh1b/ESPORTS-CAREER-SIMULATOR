## Tiny position lag derived from the actual travel and turning of the
## camera. No alternating sine walk and no second update loop. The filter
## is clocked only while the drink belongs to the free-moving player.
extends RefCounted

const REST:=Vector3(.080,-.092,-.30)
const MAX_AGE:=.235
var _point:=Vector3.ZERO
var _lag:=Vector3.ZERO
var _last:=0.
var _reach_at:=-1.
var _extension:=1.

func start(view:Transform3D):
	_point=view*REST
	_lag=Vector3.ZERO
	_last=0.
	_reach_at=-1.
	_extension=1.

func sample(view:Transform3D,age:float) -> Vector3:
	var tip:=view*REST
	var dt:=age-_last
	if dt<0. or dt>MAX_AGE or tip.distance_squared_to(_point)>.0576:
		# Non-sequential director seek or a teleport: don't carry a
		# fictitious velocity into a newly sampled body pose.
		_lag=Vector3.ZERO
	elif dt>.000001:
		var local:=view.basis.inverse()*((tip-_point)/dt)
		var drift:=Vector3(-local.x*.0074,-local.y*.0112,clampf(-local.z*.0078,-.0012,.011))
		_lag=_lag.lerp(drift.limit_length(.012),1.-exp(-dt*13.4))
	_last=age
	_point=tip
	return _lag*smoothstep(.058,.339,age)

## Hard contact wins immediately. When a corner clears, let the arm
## gradually extend instead of snapping the can away from the torso.
func reach(available:float,age:float)->float:
	var target:=clampf(available,.62,1.)
	var dt:=age-_reach_at
	if _reach_at<0. or dt<0. or dt>MAX_AGE or target<_extension:
		_extension=target
	elif dt>.000001:
		_extension=lerpf(_extension,target,1.-exp(-dt*14.))
	_reach_at=age
	return _extension
