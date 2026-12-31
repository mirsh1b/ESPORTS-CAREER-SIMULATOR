extends Control
const ApartmentAssembly := preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const ApartmentSpec := preload("res://apartment_preview/tiers/spec.gd")
const TierSheet := preload("res://apartment_preview/tiers/common/tier_sheet.gd")
const Housing = preload("res://scripts/housing.gd")
var _honors:Script
const Store=preload("res://scripts/pc_store.gd")
var installed:Dictionary={}
const BrowserCapture=preload("res://apartment_preview/room/browser_capture.gd")
var browser_frame:ImageTexture
var work:CanvasLayer
var room_panel:SubViewportContainer
var room_view:SubViewport
const RenderBudget := preload("res://apartment_preview/art/render_budget.gd")
var render_budget:RenderBudget
var apartment:Node3D
var actor:CharacterBody3D
var state:="boot"
var resuming_slot:=false
var _pending_role:Window
var _actor_unhandled:=false
var _actor_input:=false
var current_tier:=ApartmentSpec.STARTER
var tier_saves:Dictionary={}
var tier_sheet:TierSheet
var _select_physics:=false
var _tier_changed_at:=0

var game
const Orders=preload("res://scripts/delivery/orders.gd")
const Delivery=preload("res://apartment_preview/kitchen/delivery.gd")
var courier:Delivery
var back:Button
var prior_mode:int
var _room_clock:=false
var _computer_speed:=1.0
var _last_stamp:=-1
const CareerModal = preload("res://scripts/career_modal.gd")
var _prompts:Array[Node]=[]
var clock:Label
const Role = preload("res://scripts/role_choice.gd")

func _ready() -> void:
	game=get_parent().get_parent()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	prior_mode=game.process_mode
	game.child_entered_tree.connect(_watch_prompt)
	if game.get("clock_advance"):
		game.clock_advance.live_match_started.connect(_enter_live_match)
	set_process(true)
	clock=Label.new()
	clock.mouse_filter=Control.MOUSE_FILTER_IGNORE
	clock.add_theme_font_size_override("font_size",19)
	clock.add_theme_color_override("font_color",Color("d9fff3"))
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color("091523d9")
	bg.set_corner_radius_all(9)
	bg.content_margin_left=16
	bg.content_margin_right=16
	bg.content_margin_top=9
	bg.content_margin_bottom=9
	clock.add_theme_stylebox_override("normal",bg)
	clock.position=Vector2(22,20)
	clock.hide()
	add_child(clock)
	back=Button.new()
	back.text="  F6   ·   В квартиру  "
	back.add_theme_font_size_override("font_size",17)
	back.tooltip_text="Выйти в квартиру. Нажми F6 ещё раз, чтобы вернуться за компьютер."
	back.pressed.connect(_return_to_room)
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	back.position.y-=12
	if resuming_slot:
		# Loading a save is a visual wake-up only. Never run calendar sleep.
		# A legacy slot can already have an exclusive role picker. Keep it
		# with the computer so it cannot block movement or capture F6.
		_pending_role=game.get_node_or_null("PlayerRoleChoice") as Window
		if _pending_role:_pending_role.hide()
		game._pause_clock(false)
		game.process_mode=Node.PROCESS_MODE_DISABLED
		back.hide()
		_room_setup()
		_tier_controls()
		_take_room()
	else:
		state="computer"

func _desktop() -> Node:
	return actor.call("station","desk").get("_owner")

func _refresh_honors() -> void:
	if installed.get("desk")!=4 and installed.get("chair")!=4 and installed.get("case")!=4:return
	if not _honors:_honors=load("res://apartment_preview/room/volt_honors.gd")
	_honors.refresh(apartment,game.career)

func _capture_browser() -> void:
	if DisplayServer.get_name()=="headless": return
	var frame:=await BrowserCapture.main_frame(self)
	if frame:browser_frame=frame

func _apply_browser() -> void:
	if not browser_frame:return
	_desktop().call("set_browser_texture",browser_frame)
	work.desktop.set_browser_frame(browser_frame)

func _monitor_images() -> void:
	if DisplayServer.get_name()=="headless":return
	var room:=apartment
	if not browser_frame:
		var frame:=await BrowserCapture.main_frame(self)
		if room!=apartment or not is_inside_tree() or state!="room":return
		if not browser_frame:
			browser_frame=frame
			_apply_browser()
	if installed.has("secondary"):
		var portrait:=await BrowserCapture.portrait(self,game.career)
		if portrait and is_inside_tree() and room==apartment and state=="room":
			_desktop().call("set_side_texture",portrait)

func _mark(value:String) -> void:
	state=value

func _take_room() -> void:
	room_panel.show()
	room_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_actor_input_owned(true)
	room_panel.grab_focus()
	state="room"
	_monitor_images()
	_start_room_clock()
	_sync_time()

# Only the normal idle coordinator runs under the suspended desktop.
# It owns step admission, autosaves, live events and the calendar boundary.
func _start_room_clock() -> void:
	if _room_clock or not game.get("clock_idle") or not game._can_start_rest(): return
	_computer_speed=game.clock_speed
	game.clock_speed=1.0
	game.clock_accumulator=0.
	game.clock_running=true
	game.clock_idle.apartment_clock=true
	game.clock_idle.process_mode=Node.PROCESS_MODE_PAUSABLE
	_room_clock=true

func _stop_room_clock() -> void:
	if not _room_clock: return
	_room_clock=false
	await game.clock_idle.await_idle_clock_boundary()
	if not is_inside_tree() or state=="computer": return
	_restore_computer_clock()

func _restore_computer_clock() -> void:
	game.clock_idle.apartment_clock=false
	game.clock_idle.process_mode=Node.PROCESS_MODE_INHERIT
	game.clock_speed=_computer_speed
	game._pause_clock(false)

func _enter_live_match() -> void:
	if state not in ["room","leaving","tier_wait","fall"]: return
	# The calendar is awaiting this very match. Waiting for the idle
	# boundary here would deadlock the check-in and the broadcast.
	_room_clock=false
	_restore_computer_clock()
	if state=="tier_wait": actor.set_physics_process(_select_physics)
	_show_career(true)

# Interactive calendar events can arrive even with the PC turned off.
func _watch_prompt(node:Node) -> void:
	if state not in ["room","leaving","tier_wait","fall"]: return
	if node is Window and node.exclusive:
		node.process_mode=Node.PROCESS_MODE_PAUSABLE
	elif not node is CareerModal: return
	node.visibility_changed.connect(_prompt_visibility.bind(node))
	node.tree_exiting.connect(_release_prompt.bind(node))

func _prompt_visibility(dialog:Node) -> void:
	if not dialog.visible:
		_release_prompt(dialog)
		return
	if dialog in _prompts or state not in ["room","leaving","tier_wait","fall"]: return
	_prompts.append(dialog)
	_actor_input_owned(false)
	room_view.process_mode=Node.PROCESS_MODE_DISABLED
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _release_prompt(dialog:Node) -> void:
	if dialog not in _prompts: return
	_prompts.erase(dialog)
	if not _prompts.is_empty(): return
	room_view.process_mode=Node.PROCESS_MODE_INHERIT
	# A successful check-in switches to the desktop in the same frame.
	_resume_room_input.call_deferred()

func _resume_room_input() -> void:
	if state=="room" and _prompts.is_empty() and is_inside_tree():
		_actor_input_owned(true)
		room_panel.grab_focus()

func _room_stamp() -> int:
	if _room_clock:
		var settled:int=game.clock_idle.visible_idle_stamp()
		if settled>=0: return settled
	return game._live_page_stamp()

func _sync_time() -> void:
	var stamp:=_room_stamp()
	_last_stamp=stamp
	var minute:=posmod(stamp,1440)
	clock.text="День %d   ·   %02d:%02d%s     |     F6  За компьютер     ·     E  Действие     ·     WASD / стрелки  ·  Идти" % [stamp/1440+1,minute/60,minute%60,"  ×0,2" if _room_clock else ""]
	if installed.has("secondary"):
		var side_clock:=apartment.find_child("SideClock",true,false) as Label3D
		if side_clock:side_clock.text="%02d:%02d"%[minute/60,minute%60]
	courier.intoxication=Orders.alcohol_level(game.career)
	if courier.intoxication>0: clock.text+="     |     Опьянение  %d / 6"%courier.intoxication
	var alert:=int(game.career.get("calendar",{}).get("alert_minutes",0))
	if alert>0: clock.text+="     |     Бодрость  %d мин"%alert
	clock.reset_size()
	clock.show()
	var street:=apartment.get_node_or_null("Lighting/Street")
	if street:street.call("set_clock_minute",minute)

func _open_computer() -> void:
	if state!="room" or actor.get("mode")=="busy" or not _prompts.is_empty():return
	if actor.get("mode")=="fridge" or courier.carrying():
		actor.call("notice","Сначала распакуй пакет и закрой холодильник")
		return
	var power:String=actor.call("pc_state")
	if power!="on":
		actor.call("notice","Компьютер запускается…" if power=="boot" else "Сначала включи компьютер за столом  ·  P")
		return
	state="leaving"
	_actor_input_owned(false)
	await _stop_room_clock()
	if is_inside_tree() and state=="leaving": _show_career()

func _show_career(move_to_desk:=false) -> void:
	state="computer"
	_actor_input_owned(false)
	clock.hide()
	room_panel.hide()
	room_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	actor.call("leave_career_desk",move_to_desk)
	work.call("suspend_for_career")
	game.process_mode=prior_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	back.show()
	if is_instance_valid(_pending_role):
		_pending_role.popup_centered(_pending_role.size)
		_pending_role=null

func _return_to_room() -> void:
	if state!="computer":return
	if not game._can_start_rest() or game.clock_step_active:
		back.text="  Сначала выбери роль  " if Role.needs_choice(game.career) else "  Заверши текущее действие  "
		await get_tree().create_timer(1.6).timeout
		if is_instance_valid(back):back.text="  F6   ·   В квартиру  "
		return
	state="return_wait"
	game._pause_clock(false)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	back.hide()
	back.text="  F6   ·   В квартиру  "
	# Only read the browser while the apartment and the F6 button are hidden.
	await _capture_browser()
	if not is_inside_tree():return
	if not room_panel:
		clock.text="Загружаем квартиру…"
		clock.show()
		if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
		if not is_inside_tree():return
		_room_setup()
		_tier_controls()
		_take_room()
		return
	work.call("resume_from_career")
	var destination:=StringName(Housing.current(game.career))
	if destination!=current_tier or installed!=Store.installed(game.career):
		var next_room:=ApartmentAssembly.create(destination)
		if is_instance_valid(next_room):
			room_panel.show()
			_swap_room(next_room,destination)
			return
		actor.call("notice","Не удалось загрузить квартиру. Повтори вход в карьеру.")
	_apply_browser()
	_refresh_honors()
	_take_room()

func _blackout() -> void:
	if state!="room": return
	state="fall"
	_actor_input_owned(false)
	await _stop_room_clock()
	if not is_inside_tree() or state!="fall": return
	clock.hide()
	courier.panel.hide()
	var player=actor
	player.set_physics_process(false)
	player._hud.hide()
	player._actor.hide()
	var camera:Camera3D=player.camera
	var feet:Vector3=player.global_position
	var yaw:float=player._angles.y
	var ground:=Transform3D(Basis.from_euler(Vector3(.08,yaw+.48,1.31)),feet+Vector3.UP*.15)
	var standing:=Transform3D(Basis(Vector3.UP,yaw),feet+Vector3.UP*player.Poses.STANDING_EYE)
	var shade:=ColorRect.new()
	shade.color=Color(0,0,0,0)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fall:=create_tween()
	fall.tween_property(camera,"global_transform",Transform3D(Basis.from_euler(Vector3(-.55,yaw-.15,-.19)),feet+Vector3.UP*1.18),.38).set_trans(Tween.TRANS_SINE)
	fall.tween_property(camera,"global_transform",ground,.47).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(player.sound_effect.bind("cloth",feet,1.))
	fall.tween_property(camera,"global_position:y",feet.y+.20,.07)
	fall.tween_property(camera,"global_transform",ground,.13)
	fall.tween_property(shade,"color:a",1.,.34)
	await fall.finished
	state="blackout"
	# Settle the fridge latch out of sight, without the walk-away track.
	var door:float=courier.kitchen.apt_action("close",camera,true)
	if door>0: courier.kitchen.apt_seek(door)
	player._finish_walk()
	player._angles=Vector3(0,yaw,0)
	player._eye=standing.origin
	room_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	clock.text="Потеря сознания  ·  8 часов"
	clock.show()
	move_child(clock,-1)
	game.process_mode=prior_mode
	await game._blackout_sleep()
	if not is_inside_tree(): return
	game._pause_clock(false)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	room_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	state="waking"
	_sync_time()
	clock.text=clock.text.get_slice("     |",0)+"     |     На полу  ·  Прошло 8 часов"
	var wake:=create_tween()
	wake.tween_property(shade,"color:a",0.,.66)
	await wake.finished
	state="floor"
	await get_tree().create_timer(1.05).timeout
	if not is_inside_tree(): return
	var rise:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_property(camera,"global_transform",Transform3D(Basis.from_euler(Vector3(-.48,yaw+.16,.17)),feet+Vector3.UP*.78),.61)
	rise.tween_property(camera,"global_transform",standing,.68)
	await rise.finished
	shade.queue_free()
	player._actor.show()
	player._hud.show()
	player.set_physics_process(true)
	_take_room()

func _sleep() -> void:
	if not game._can_start_rest():
		actor.call("notice","Сначала выбери роль за компьютером" if Role.needs_choice(game.career) else "Сначала заверши дела за компьютером")
		return
	state="leaving"
	_actor_input_owned(false)
	await _stop_room_clock()
	if not is_inside_tree() or state!="leaving":return
	_show_career()
	state="sleep"
	back.hide()
	await game._calendar_sleep()
	if not is_inside_tree():return
	state="computer"
	back.show()

func _input(event:InputEvent) -> void:
	if not _prompts.is_empty() or not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode==KEY_F6 or event.physical_keycode==KEY_F6:
		get_viewport().set_input_as_handled()
		if state=="computer":_return_to_room()
		elif state=="room":_open_computer()
	elif state=="room" and actor.get("mode")=="bed" and (event.physical_keycode==KEY_F or event.keycode==KEY_F):
		get_viewport().set_input_as_handled()
		_sleep()

func _exit_tree() -> void:
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _room_setup() -> void:
	room_panel=SubViewportContainer.new()
	room_panel.name="ApartmentOnlyView"
	room_panel.stretch=true
	room_panel.focus_mode=Control.FOCUS_ALL
	add_child(room_panel)
	move_child(room_panel,0)
	room_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	room_view=SubViewport.new()
	room_view.name="ApartmentWorld"
	room_view.size=Vector2i(1280,720)
	room_view.own_world_3d=true
	room_view.msaa_3d=Viewport.MSAA_2X
	room_view.use_occlusion_culling=true
	room_view.positional_shadow_atlas_size=int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size",4096))
	room_view.positional_shadow_atlas_16_bits=bool(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_16_bits",false))
	for i in 4:
		var key:="rendering/lights_and_shadows/positional_shadow/atlas_quadrant_%d_subdiv"%i
		room_view.set("positional_shadow_atlas_quad_%d"%i,int(ProjectSettings.get_setting(key,2)))
	room_view.audio_listener_enable_3d=true
	room_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	room_panel.add_child(room_view)
	if RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless":
		render_budget=RenderBudget.new()
		RenderingServer.viewport_set_measure_render_time(room_view.get_viewport_rid(),true)
		room_view.size_changed.connect(render_budget.apply.bind(room_view))
		set_process(true)
	resized.connect(_fit_room_pixels)
	get_viewport().size_changed.connect(_fit_room_pixels)
	_fit_room_pixels()
	current_tier=StringName(Housing.current(game.career))
	var initial:=ApartmentAssembly.create(current_tier)
	if not is_instance_valid(initial):
		current_tier=ApartmentSpec.STARTER
		initial=ApartmentAssembly.create(current_tier)
	assert(is_instance_valid(initial),"The original first apartment is required")
	_attach_apartment(initial,current_tier,false,resuming_slot)

func _attach_apartment(next_room:Node3D,id:StringName,arrive_at_door:bool,rise_from_bed:=false) -> void:
	apartment=next_room
	installed=Store.installed(game.career)
	apartment.set_meta("pc_setup",installed)
	work=apartment.get_node("Work")
	work.set("hosted_mode",true)
	apartment.get_node("TierDoor").connect("choose_from_door",_tier_selector_requested)
	var spawn:=apartment.get_node("Player")
	spawn.set("stand_by_desk_on_start",true)
	spawn.set("furniture_speed",1.3)
	if rise_from_bed:
		spawn.set("rise_on_start",true)
	elif id==ApartmentSpec.HIGH and not arrive_at_door:
		# From the desk aisle, open on the view while leaving the player free to walk.
		spawn.call("set_tier_spawn",Vector3(1.75,0.,3.46) if installed.get("chair")==4 else Vector3(1.38,0.,3.825),Vector3(1.712,1.19,.25))
	elif arrive_at_door and spawn.has_method("set_tier_spawn"):
		var rules:=ApartmentSpec.get_spec(id)
		var feet:Vector3=rules.front_approach
		spawn.call("set_tier_spawn",feet,feet+Vector3(0.,1.40,-1.30))
	ApartmentAssembly.mount(room_view,apartment)
	if render_budget: render_budget.apply(room_view)
	_refresh_honors()
	actor=apartment.get_node("Player")
	courier=Delivery.new()
	apartment.add_child(courier)
	courier.setup(apartment,game.career)
	courier.blackout.connect(_blackout)
	courier.condition_changed.connect(_sync_time)
	actor.connect("career_requested",_open_computer,CONNECT_DEFERRED)
	# Group order is not the authoring order of a packed scene. Register
	# every live fitting once after the complete room has entered the tree.
	actor.call("_collect_stations")
	var desktop:=_desktop()
	_apply_browser()
	desktop.call("set_pc_power",true)
	desktop.call("advance_pc",3.)
	var camera:=actor.get("camera") as Camera3D
	if camera and id!=ApartmentSpec.STARTER:camera.far=260. if id==ApartmentSpec.MIDDLE else 650.
	_actor_input=actor.is_processing_input()
	_actor_unhandled=actor.is_processing_unhandled_input()

func _tier_controls() -> void:
	tier_sheet=TierSheet.new()
	tier_sheet.name="ApartmentTierSheet"
	add_child(tier_sheet)
	tier_sheet.selected.connect(_tier_chosen)
	tier_sheet.backed_out.connect(_tier_back)

func _tier_selector_requested(request_actor:CharacterBody3D) -> void:
	if state!="room" or request_actor!=actor:return
	if actor.get("mode")!="walk" or work.get("phase")!="room" or bool(work.get("suspended")):return
	# Let the E action finish dispatching before taking input from the world.
	_show_tiers.call_deferred(request_actor.get_instance_id())

func _show_tiers(actor_id:int) -> void:
	if state!="room" or not _prompts.is_empty() or not is_instance_valid(actor) or actor.get_instance_id()!=actor_id:return
	if actor.get("mode")!="walk" or work.get("phase")!="room":return
	_select_physics=actor.is_physics_processing()
	_actor_input_owned(false)
	actor.set_physics_process(false)
	state="tier_wait"
	await _stop_room_clock()
	if not is_inside_tree() or state!="tier_wait": return
	tier_sheet.open_here(current_tier,game.career)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	_mark("tier_choose")

func _tier_back() -> void:
	if state!="tier_choose":return
	tier_sheet.close()
	actor.set_physics_process(_select_physics)
	_actor_input_owned(true)
	room_panel.grab_focus()
	_mark("room")
	_start_room_clock()
	_sync_time()

func _tier_chosen(id:StringName) -> void:
	if state!="tier_choose" or id==current_tier or not ApartmentSpec.valid(id):return
	var next_room:=ApartmentAssembly.create(id)
	if not is_instance_valid(next_room):
		tier_sheet.status.text="Не удалось загрузить квартиру."
		return
	if not Housing.move_in(game.career,id,"move",get_node("/root/SaveManager").stage_career):
		next_room.free()
		tier_sheet.status.text="Переезд недоступен. Проверь условия на сайте."
		return
	_swap_room(next_room,id)

func _swap_room(next_room:Node3D,id:StringName) -> void:
	_mark("tier_moving")
	tier_sheet.cover(id)
	_tier_changed_at+=1
	var ticket:=_tier_changed_at
	# The black cover is set before this frame boundary. No synchronous
	# swap under the user-controlled camera.
	await get_tree().process_frame
	if not is_inside_tree() or ticket!=_tier_changed_at:
		next_room.free()
		return
	var prior:=current_tier
	tier_saves[prior]=ApartmentAssembly.snapshot(apartment)
	var retired:=apartment
	room_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	room_view.remove_child(retired)
	retired.queue_free()
	apartment=null
	actor=null
	work=null
	# Only one Apartment can ever be in this one World3D. Dropped drawables,
	# physics shapes and speakers are never kept with their lightweight state.
	await get_tree().process_frame
	if not is_inside_tree() or ticket!=_tier_changed_at:
		next_room.free()
		return
	current_tier=id
	_attach_apartment(next_room,id,id!=prior)
	var incoming_physics:=actor.is_physics_processing()
	_actor_input_owned(false)
	actor.set_physics_process(false)
	ApartmentAssembly.restore(apartment,tier_saves.get(id,{}))
	room_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await get_tree().process_frame
	if DisplayServer.get_name()=="headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if not is_inside_tree() or ticket!=_tier_changed_at:return
	_mark("tier_ready")
	var fade:=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	fade.tween_method(tier_sheet.update_cover_alpha,1.,0.,.29).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fade.finished
	if not is_inside_tree() or ticket!=_tier_changed_at:return
	tier_sheet.close()
	actor.set_physics_process(incoming_physics)
	_take_room()

func _delivery_tick() -> void:
	if game.clock_step_active: return
	var c:Dictionary=game.career
	if not Orders.pending(c): return
	var order:Dictionary=c.delivery_order
	if Orders.remaining(c)>0: return
	if not order.get("rang",false):
		order.rang=true
		var bell:=AudioStreamPlayer.new()
		bell.stream=load("res://apartment_preview/kitchen/audio/doorbell.wav")
		bell.volume_db=-5.
		add_child(bell)
		bell.finished.connect(bell.queue_free)
		bell.play()
	if state=="room" and is_instance_valid(courier): courier.sync_bag()

func _process(_delta:float) -> void:
	if state=="blackout":
		var minute:int=posmod(game._live_page_stamp(),1440)
		clock.text="Потеря сознания  ·  %02d:%02d"%[minute/60,minute%60]
		return
	if state=="room" and _room_clock:
		game.clock_idle.paint(_delta)
		if _last_stamp!=_room_stamp(): _sync_time()
	if state in ["room","computer"]: _delivery_tick()
	if not render_budget:return
	if state!="room" or room_view.render_target_update_mode==SubViewport.UPDATE_DISABLED:return
	if render_budget.sample(RenderingServer.viewport_get_measured_render_time_gpu(room_view.get_viewport_rid())):
		render_budget.apply(room_view)

func _fit_room_pixels() -> void:
	# FTL's native UI keeps its 2133×1200 logical design space. The 3D
	# SubViewport instead allocates one sample footprint per *presented*
	# window pixel before adaptive 3D scaling. This avoids silent 2.78× shading
	# at 720p and upscaling blocks at 1440p. Mouse events still traverse
	# a normal SubViewportContainer and its inverse canvas transform.
	if not is_instance_valid(room_panel):return
	var logical:=size
	if logical.x<1. or logical.y<1.:logical=get_viewport().get_visible_rect().size
	var sample_factor:=get_viewport().get_final_transform().get_scale().abs()
	var physical:=(logical*sample_factor).round().max(Vector2.ONE)
	room_panel.position=Vector2.ZERO
	if room_panel.size!=physical:room_panel.size=physical
	room_panel.scale=logical/physical
func _actor_input_owned(active:bool) -> void:
	if not is_instance_valid(actor):return
	if actor.has_method("set_apartment_input_owner"):
		actor.call("set_apartment_input_owner",active)
	actor.set_process_input(active and _actor_input)
	actor.set_process_unhandled_input(active and _actor_unhandled)
	room_view.gui_disable_input=not active
	if not active:room_panel.release_focus()
