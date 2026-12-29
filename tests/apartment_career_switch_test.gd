extends SceneTree

const CareerRoom := preload("res://apartment_preview/career_room.gd")

class Career extends Control:
	var career := {"role_choice_confirmed":true, "preferred_role":"ENTRY"}
	var clock_step_active := false
	var busy := false
	var pauses := 0
	var stamp := 480

	func _can_start_rest() -> bool:
		return not busy

	func _pause_clock(_save:bool) -> void:
		pauses+=1

	func _live_page_stamp() -> int:
		return stamp

	func _calendar_sleep() -> void:
		await get_tree().process_frame
		stamp+=1440

func _initialize() -> void:
	call_deferred("_run")

func _key(code:Key,echo:=false) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	event.echo=echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event=event.duplicate()
	event.pressed=false
	event.echo=false
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	create_timer(60.).timeout.connect(func():quit(1))
	var game:=Career.new()
	root.add_child(game)
	var layer:=CanvasLayer.new()
	layer.process_mode=Node.PROCESS_MODE_PAUSABLE
	game.add_child(layer)
	var host:=CareerRoom.new()
	layer.add_child(host)
	await process_frame
	assert(host.state=="computer" and game.can_process() and host.back.visible)
	assert(not host.room_panel and not host.apartment and game.pauses==0)
	game.busy=true
	_key(KEY_F6)
	game.busy=false
	game.clock_step_active=true
	_key(KEY_F6)
	game.clock_step_active=false
	_key(KEY_F6,true)
	assert(host.state=="computer" and not host.room_panel and game.pauses==0)
	print("PASS: direct career start and action guards")

	var start:=Time.get_ticks_usec()
	host.back.pressed.emit()
	while host.state=="return_wait":await process_frame
	print("First apartment setup (us): ",Time.get_ticks_usec()-start)
	await physics_frame
	assert(host.state=="room" and host.actor.get("mode")=="walk")
	assert(not game.can_process() and host.room_panel.visible and host.clock.visible)
	var first:=host.apartment
	var player:=host.actor
	for i in 3:
		start=Time.get_ticks_usec()
		_key(KEY_F6)
		var enter_us:=Time.get_ticks_usec()-start
		assert(host.state=="computer" and game.can_process() and host.back.visible)
		assert(host.work.get("suspended") and not player.can_process())
		assert(host.room_view.render_target_update_mode==SubViewport.UPDATE_DISABLED)
		assert(not player.is_processing_unhandled_input() and host.room_view.gui_disable_input)
		await process_frame
		start=Time.get_ticks_usec()
		_key(KEY_F6)
		print("Switch ",i+1," (us) computer=",enter_us," apartment=",Time.get_ticks_usec()-start)
		assert(host.state=="room" and host.apartment==first and host.actor==player)
		assert(not host.work.get("suspended") and player.can_process())
		assert(player.is_processing_unhandled_input() and not host.room_view.gui_disable_input)
		assert(host.room_view.render_target_update_mode==SubViewport.UPDATE_ALWAYS)
		await physics_frame
	print("PASS: repeated F6 switches retain the world and restore controls")

	assert(player.call("perform","desk"))
	_key(KEY_F6)
	assert(host.state=="room" and player.get("mode")=="busy")
	for i in 300:
		if player.get("mode")=="desk":break
		await physics_frame
	assert(player.get("mode")=="desk" and player.call("perform","work"))
	await process_frame
	assert(host.state=="computer")
	_key(KEY_F6)
	assert(host.state=="room" and player.get("mode")=="walk")
	print("PASS: desk work returns directly to career and exits standing")

	host._sleep()
	assert(host.state=="sleep")
	await process_frame
	await process_frame
	assert(host.state=="computer" and host.back.visible and game.can_process())
	game.career.housing={"home":"middle","owned":["middle"]}
	_key(KEY_F6)
	while host.state!="room":await process_frame
	assert(host.current_tier==&"middle" and not is_instance_valid(first))
	_key(KEY_F6)
	assert(host.state=="computer" and game.can_process())
	print("PASS: sleep stays on computer and moving home refreshes the room")
	game.career.housing={"home":"high","owned":["middle","high"]}
	game.career.pc_setup_version=2
	game.career.pc_setup={"desk":4,"chair":4,"monitor":4,"case":4}
	_key(KEY_F6)
	while host.state!="room":await process_frame
	assert(host.current_tier==&"high" and host.installed.desk==4)
	var high:=host.apartment
	_key(KEY_F6)
	assert(host.state=="computer")
	_key(KEY_F6)
	assert(host.state=="room" and host.apartment==high)
	print("PASS: high apartment with upgraded PC")
	game.queue_free()
	await create_timer(.35).timeout
	quit()
