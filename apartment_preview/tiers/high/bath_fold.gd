extends "res://apartment_preview/shell/fold.gd"
## Same proven fold mechanism in a shorter architectural reveal, with a
## rigid translation. Both the prompt and the occupied rectangle follow it.

func apt_interact(player:Node3D)->void:
	if moving or not is_instance_valid(player):
		return
	if not closed:
		var p:=to_local(player.global_position)
		var x:=clampf(p.x,5.149,5.339)
		var z:=clampf(p.z,3.515,4.269)
		if Vector2(p.x-x,p.z-z).length_squared()<.245*.245:
			player.notice("Сделай шаг от проёма")
			return
		_reserve(1.)
	closed=not closed
	moving=true
	_clock=0.
	if player.has_method("sound_effect"):
		player.call("sound_effect","bath_fold",_pull.global_position,0.,.985 if closed else .957)
	set_physics_process(true)

# Tier switching never runs a visible hinge tween off screen.
func restore_stop(value:bool):
	closed=value
	moving=false
	_clock=TIME
	_place(1. if value else 0.)
	_reserve(1. if value else 0.)
	set_physics_process(false)

func get_tier_snapshot()->Dictionary:
	return {"closed":closed}

func restore_tier_snapshot(state:Dictionary):
	restore_stop(bool(state.get("closed",false)))
