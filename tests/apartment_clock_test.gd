extends SceneTree
const Clock = preload("res://scripts/career_calendar.gd")
const Data = preload("res://scripts/game_data.gd")
const Choice = preload("res://scripts/role_choice.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(110.).timeout.connect(func():quit(1))
	var saves := root.get_node("SaveManager")
	var path := "user://qa_room_clock_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	seed(714735201)
	var fresh := Data.fresh_career()
	Choice.choose(fresh,"RIFLER")
	fresh["player_name"] = "RoomClockQA"
	fresh["day"] = 7
	Clock.state(fresh)["minute"] = 1140
	assert(saves.call("save_career",fresh))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	root.add_child(game)
	await process_frame
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))

	var c:Dictionary=game.career
	var layer:=CanvasLayer.new()
	layer.process_mode=Node.PROCESS_MODE_PAUSABLE
	game.add_child(layer)
	var host:=preload("res://apartment_preview/career_room.gd").new()
	layer.add_child(host)
	# Prime the actual evening queue with the same polls used by LIVE.
	game.live_world.ensure(c,c.day,19,[],1140)
	c.calendar.minute=1143
	game.live_world.ensure(c,c.day,19,[],1143)
	var before:Array=game.live_world.top_games(c)
	assert(not before.is_empty())
	var watched:Dictionary=before[0]
	var start:int=game._live_page_stamp()
	var awake:int=c.calendar.awake_minutes
	c.calendar.alert_minutes=120
	const Orders=preload("res://scripts/delivery/orders.gd")
	var arrival:int=Orders.stamp(c)+10
	c.delivery_order={"place":"Разряд","contents":{"energy":1},"arrival":arrival}
	game.clock_speed=5.
	host.back.pressed.emit()
	while host.state=="return_wait": await process_frame
	assert(host.state=="room" and game.clock_running and game.clock_speed==1. and game.clock_idle.apartment_clock)
	assert(not game.can_process() and game.clock_idle.can_process())
	var began:=Time.get_ticks_msec()
	print("ROOM CLOCK START ",start," NPC ",c.faceit_players.size())
	while not is_instance_valid(host.courier.bag):
		if Time.get_ticks_msec()-began>30000:
			push_error("Delivery did not arrive during the apartment simulation")
			quit(1)
			return
		await process_frame
	var elapsed:=Time.get_ticks_msec()-began
	var advanced:int=game._live_page_stamp()-start
	assert(advanced==12 and elapsed>=11500)
	assert(c.calendar.awake_minutes==awake+advanced and c.calendar.alert_minutes==120-advanced)
	assert(c.delivery_order.arrival==arrival and c.delivery_order.rang and not c.delivery_order.has("waited"))
	var rounds:=int(c.live_faceit.completed_rounds)
	for match_room in c.live_faceit.active:
		rounds+=int(match_room.rounds)
	print("ROOM CLOCK delivery at +",advanced," minutes, elapsed_ms=",elapsed," live rounds=",rounds," rooms=",c.live_faceit.active.size())
	assert(rounds>0 and watched.rounds==4 and game.live_world.match_result(watched).rounds.size()==4)
	while not game.clock_step_active and Time.get_ticks_msec()-began<30000: await process_frame
	assert(game.clock_step_active)
	host._open_computer()
	while host.state=="leaving": await process_frame
	assert(host.state=="computer" and not game.clock_step_active and not game.clock_running and game.clock_speed==5.)
	assert(not game.clock_idle.apartment_clock)
	var end:int=game._live_page_stamp()
	assert(end==start+15)
	await create_timer(.8).timeout
	assert(game._live_page_stamp()==end)
	print("PASS apartment 1 min/s simulation, courier and F6 boundary, stamp=",end)
	await _mix_at_fridge(game,host)
	game.queue_free()
	await process_frame
	quit()

func _mix_at_fridge(game,host) -> void:
	host._return_to_room()
	var player=host.actor
	var fridge:Dictionary=player.station("fridge")
	player.global_position=fridge.approach
	player._eye=player.global_position+Vector3.UP*1.6
	player._angles=player.Poses.direction(player._eye,fridge.target)
	player._update_view()
	assert(player.perform("fridge"))
	for i in 200:
		if player.phase=="open": break
		await physics_frame
	assert(player.phase=="open")
	var fixture:={"team":"Микс","title":"Прак","details":"Одна карта","maps":1,"cup":false,"energy":80,"cost":20}
	game.clock_advance._mix_prompt(fixture,true,"")
	var dialog=game.get_node("MixMatchPrompt")
	host.CareerModal.notice(game,"Проверка","Второе окно")
	await process_frame
	game.get_node("CareerNotice")._confirm()
	await process_frame
	assert(dialog._owns_modal_input() and not player.can_process())
	dialog.find_child("MixMatchPromptAcknowledge",true,false).pressed.emit()
	await process_frame
	assert(host.state=="room" and player.can_process())
	game.clock_advance._mix_prompt(fixture,false,"Мало энергии")
	game.get_node("MixMatchPrompt").find_child("MixMatchPromptContinue",true,false).pressed.emit()
	await process_frame
	assert(host.state=="room" and not host.room_view.gui_disable_input)
	print("PASS apartment stacked dialogs, mix reminder and blocked match")
	game.clock_advance._mix_prompt(fixture,false,"")
	game.get_node("MixMatchPrompt").find_child("MixMatchPromptJoin",true,false).pressed.emit()
	assert(host.state=="computer" and player.mode=="walk" and player.phase.is_empty())
	assert(host.courier.kitchen.apt_available("open") and game.clock_speed==5.)
	assert(player.global_position.is_equal_approx(player.station("desk").approach))
	host._return_to_room()
	await physics_frame
	assert(player.can_process() and not host.room_view.gui_disable_input and player.perform("desk"))
	print("PASS mix check-in interrupts fridge safely and restores desk interaction")
