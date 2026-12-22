extends SceneTree

const Player=preload("res://apartment_preview/player/player.gd")

func _initialize() -> void:
	call_deferred("_run")

func _key(code:Key,pressed:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	# Leave the player outside the scene tree to reproduce the first event
	# being consumed by the outgoing viewport before the room has focus.
	var actor:=Player.new()
	actor.mode="walk"
	actor._release_mouse()
	for key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		_key(key,true)
		assert(actor._movement_input().length()>0.0 and actor._mouse_lock)
		actor.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		assert(actor._movement_input().is_zero_approx())
		actor.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		assert(actor._movement_input().is_zero_approx())
		_key(key,false)
		assert(actor._movement_input().is_zero_approx())
		actor.set_apartment_input_owner(false)
		_key(key,true)
		assert(actor._movement_input().is_zero_approx())
		actor.set_apartment_input_owner(true)
		assert(actor._movement_input().is_zero_approx())
		_key(key,false)
		assert(actor._movement_input().is_zero_approx())
		actor._release_mouse()
	actor.free()
	print("Apartment walk input OK")
	quit()
