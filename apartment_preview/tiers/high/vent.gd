extends "res://apartment_preview/shell/vent.gd"

func restore_stop(value:bool):
	open=value
	moving=false
	fraction=1. if value else 0.
	_clock=DURATION
	_handle.rotation.z=-PI*.5*fraction
	_pose(fraction)
	if is_instance_valid(_owner):
		_light=_owner.get_node_or_null("Lighting")
	if is_instance_valid(_light) and _light.has_method("set_window"):
		_light.call("set_window",zone,fraction)
	set_physics_process(false)
