## First-person controller for the standalone apartment.
## The playable and capture paths share the same collision body, state
## machine, interaction tracks, sound cues and prop animations.
extends "res://apartment_preview/player/movement.gd"

var delivery
var _unpack_on_open:=false
signal career_requested

var rise_on_start:=false
var furniture_speed:=1.0
var _motion := preload("res://apartment_preview/player/furniture_motion.gd").new()

## Called by the isolated tier host before this viewport's player is added.
## F5 in the Starter still respects stand_by_desk_on_start.
func set_tier_spawn(feet:Vector3,focus:Vector3)->void:
	if is_node_ready() or not feet.is_finite() or not focus.is_finite():
		return
	_spawn_entrance=feet
	_spawn_focus=focus

func _ready() -> void:
	add_to_group("apt_player")
	# Flat, threshold-free apartment. Leave a small sole clearance for the
	# rug/door strips; use the actual walls, chair and fixtures for collision.
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	safe_margin = .002
	wall_min_slide_angle = .035
	collision_layer = 2
	collision_mask = 1
	var hull := CollisionShape3D.new()
	hull.name = "Shoulders"
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = 1.72
	hull.position = Vector3.UP*(FOOT_CLEARANCE+.5*capsule.height)
	hull.shape = capsule
	add_child(hull)
	camera = Camera3D.new()
	camera.name = "View"
	camera.near = .021
	camera.far = 105.
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	# 19 is the first-person body; 20 is the bathroom silver. External
	# composition cameras and the mirror can omit the former independently.
	camera.set_cull_mask_value(18,false) # Reflected head and neck
	camera.set_cull_mask_value(19,true)
	camera.set_cull_mask_value(20,true)
	add_child(camera)
	camera.make_current()
	_actor = Actor.new()
	_actor.name = "Body"
	add_child(_actor)
	_foley = Foley.new()
	_foley.name = "Sound"
	add_child(_foley)
	_foley.tier_spec=get_parent().get_meta("tier_spec",{})
	var ui := CanvasLayer.new()
	ui.name = "Controls"
	ui.layer = 15
	add_child(ui)
	_hud = Hints.new()
	_hud.name = "Actions"
	ui.add_child(_hud)
	_collect_stations()
	_station = station("desk")
	if not _station.is_empty():
		_monitor.bind(_station._owner)
		_actor.portrait.desk_frame = Fixture.read(_station)
		_actor.portrait.hanger = station("power_desk").get("power_profile")=="tabletop"
	if rise_on_start and _stations.has("bed"):
		# The body stays on the walkable side of this apartment's bed.
		# The regular rising track places the camera and limbs on the pillow.
		_station=station("bed")
		global_position=_station.approach
		_eye=_station.eye
		_angles=Poses.seated_view(_station)
		_fov=Poses.BED_FOV
		_chair(0.)
		_set_mode("bed")
		perform("stand")
		_animate(0.)
	elif _spawn_entrance!=Vector3.INF:
		global_position=_spawn_entrance
		_eye=global_position+Vector3.UP*Poses.STANDING_EYE
		_angles=Poses.direction(_eye,_spawn_focus)
		_chair(0.)
		_station.clear()
		_set_mode("walk")
	elif not _station.is_empty():
		global_position = _station.approach
		if stand_by_desk_on_start:
			_eye = global_position+Vector3.UP*Poses.STANDING_EYE
			_angles = Poses.direction(_eye,_station.target)
			_chair(0.)
			_station.clear()
			_set_mode("walk")
		else:
			_eye = _station.eye
			_angles = Poses.seated_view(_station)
			_fov = Poses.DESK_FOV
			_chair(1.)
			_set_mode("desk")
	else:
		global_position = DEFAULT_START
		_eye = global_position + Vector3.UP*Poses.STANDING_EYE
		_angles = Vector3(-.12,deg_to_rad(207.),0.)
		_set_mode("walk")
	_mouse_lock = DisplayServer.get_name() != "headless"
	if _mouse_lock:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_view()
	_draw_player()
	_show_controls()

func _exit_tree() -> void:
	if _mouse_lock and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(what:int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus_lost=false
		if _resume_on_focus and _apartment_input_owned and not _overlay_active:
			_capture_after_return()
		_resume_on_focus=false
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focus_lost=true
		_resume_on_focus=_mouse_lock and _apartment_input_owned
		_held_return_axes = 0
		if _mouse_lock:
			_release_mouse()

## The embedding title calls this only when ownership actually changes.
## A stand-alone apartment has no competing input owner and needs no call.
func set_apartment_input_owner(receives:bool) -> void:
	if _apartment_input_owned == receives:
		if receives and not _mouse_lock and not _overlay_active and not _driven and DisplayServer.get_name()!="headless":
			_capture_after_return()
		return
	_apartment_input_owned = receives
	_request = ""
	if not receives:
		_next_keys.clear()
		if _mouse_lock:
			_return_capture_due = true
			_release_mouse()
	elif _return_capture_due and not _overlay_active:
		_capture_after_return()

## Work owns the opaque Canvas and suspension. The actor never asks the
## apartment to rebuild itself. Keep this final rendered pose until Work
## confirms the first restored 3D frame is ready behind its cover.
func _offer_screen() -> void:
	var service := get_node_or_null("../Work")
	if not service or not service.has_method("enter_work"):
		return
	if not service.call("enter_work"):
		return
	_overlay_active = true
	_parked_monitor_size = get_viewport().get_visible_rect().size
	# Keep unhandled input event-driven, but do not poll a hidden world.
	# Work restores this actor only after the retained view is ready.
	set_physics_process(false)
	_return_action = ""
	_hud.visible = false
	_restore_mouse = _mouse_lock or _return_capture_due
	_return_capture_due = false
	if _mouse_lock:
		_release_mouse()

func _request_return(command:String) -> bool:
	if not _return_action.is_empty():
		return false
	if command=="use":
		command = "stand"
	if command not in ["stand","work","power_desk","light_desk"]:
		return false
	_return_action = command
	var service := get_node_or_null("../Work")
	if not service or not service.has_method("leave_work"):
		exit_work()
		return true
	if service.call("leave_work"):
		return true
	_return_action = ""
	return false

## Refresh only the held lens behind a fully opaque cover. Work may call
## this before waiting for its two presented room frames. The fallback in
## exit_work also keeps older and stand-alone Work controllers safe.
func reframe_parked_monitor() -> bool:
	if not _overlay_active or not working or not work_view_settled():
		return false
	var now := get_viewport().get_visible_rect().size
	if now==_parked_monitor_size or now.x<1. or now.y<1.:
		return false
	_parked_monitor_size = now
	_monitor.compose(_station.eye,Poses.seated_view(_station)+_manual_look,now)
	_eye = _monitor.eye
	_angles = _monitor.angles
	_fov = _monitor.fov
	_update_view()
	return true

func exit_work() -> void:
	if not _overlay_active:
		return
	reframe_parked_monitor()
	var next_action := _return_action
	_return_action = ""
	_overlay_active = false
	set_physics_process(true)
	_return_capture_due = _restore_mouse and not _driven
	_restore_mouse = false
	if _return_capture_due and _apartment_input_owned:
		_capture_after_return()
	_hud.visible = _show_ui
	if next_action in ["stand","power_desk","light_desk"]:
		_withdraw(next_action)
	else:
		_set_working(false)
		acted.emit("work")

func _withdraw(action:String) -> bool:
	_after_withdraw = action
	_resume_after_lamp = action=="light_desk" and working
	_set_working(false)
	_notice_time = 0.
	_set_mode("busy")
	_set_phase("withdraw",1.48)
	return true

func _chair(weight:float) -> void:
	var room:Node = _stations.get("desk",{}).get("_owner")
	if is_instance_valid(room) and room.has_method("set_seated_weight"):
		room.set_seated_weight(weight)

func _bedding(t:float,leaving:bool) -> void:
	_actor.bed_motion.update(t,leaving,_station,_angles.y)
	_eye = _eye.lerp(_actor.bed_motion.head,_actor.bed_motion.amount)

func _unhandled_input(event:InputEvent) -> void:
	if _driven or not _apartment_input_owned:
		return
	if _overlay_active:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode if event.physical_keycode else event.keycode:
				KEY_F,KEY_ESCAPE: _request_return("work")
				KEY_E: _request_return("stand")
				KEY_P: _request_return("power_desk")
				KEY_G: _request_return("light_desk")
		return
	if mode=="fridge" and delivery and _mouse_lock and event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_request="next_item" if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else "prev_item"
			return
	if event is InputEventMouseMotion:
		if _mouse_return_guard>0.:
			return
		if _mouse_lock and (mode in ["walk","desk","bed","case"] or _carry_active):
			var v := Vector3(-event.screen_relative.y,-event.screen_relative.x,0.) * SENSITIVITY
			if mode=="desk" and (working or work_view_weight()>0.):
				if _monitor.active:
					_monitor.move_cursor(event.screen_relative)
					_work_look_pause = 1.65
				return
			if _carry_active:
				_carry_look = _limit_walk(_carry_look+v)
			elif mode == "walk":
				_angles = _limit_walk(_angles+v)
			elif mode=="desk":
				if not _seated_gaze_pending:
					_seated_gaze_end = _manual_look
					_seated_gaze_velocity = Vector3.ZERO
					_seated_gaze_pending = true
				_look_target = Vector3.INF
				_look_held = false
				_seated_gaze_end = _rest_limit(_seated_gaze_end+v)
			else:
				_manual_look = _rest_limit(_manual_look+v)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_wait_initial_click_release = false
			return
		# Suppress only the press that belonged to recapture or to the
		# other Viewport. A real release and second click is not a warp.
		if _wait_initial_click_release:
			return
		if not _mouse_lock:
			_capture_after_return(true)
		elif mode=="desk" and _monitor.active:
			_pointer_click = .14
			_work_look_pause = 1.65
		elif _can_touch_keys() and _button_time < 0.:
			_button_time = 0.
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var k:int = event.physical_keycode if event.physical_keycode else event.keycode
	if k == KEY_H:
		_show_ui = not _show_ui
		_hud.visible = _show_ui
		return
	if k == KEY_ESCAPE:
		if _mouse_lock and mode=="desk" and working:
			_request = "work"
		elif _mouse_lock and mode=="desk" and not work_view_settled():
			# A second Escape during the reverse dolly is not a cursor toggle.
			pass
		elif _mouse_lock and phase=="withdraw":
			_after_withdraw = ""
			_resume_after_lamp = false
		elif mode=="fridge":
			_request = "close"
		elif mode=="case" and _mouse_lock:
			_request = "case_close"
		elif _mouse_lock:
			_release_mouse()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_mouse_lock = true
		return
	if not _mouse_lock:
		return
	if k==KEY_F and mode=="busy" and delivery and delivery.carrying():
		_request="unpack"
		return
	if k==KEY_G and mode=="walk" and delivery and delivery.carrying():
		_request="bring_bag"
		return
	if k == KEY_E:
		_request = "use"
	elif mode=="fridge" and k in [KEY_F,KEY_R,KEY_X,KEY_Q,KEY_T,KEY_B,KEY_SPACE] and delivery:
		_request = {KEY_F:"unpack",KEY_R:"next_item",KEY_X:"take_item",KEY_Q:"park",KEY_T:"move_item",KEY_B:"swap_door",KEY_SPACE:"consume"}[k]
	elif k == KEY_F and mode == "desk":
		_request = "work"
	elif k==KEY_R and mode=="desk" and _stations.has("rgb_desk"):
		_request="rgb_desk"
	elif k == KEY_G and mode == "desk":
		_request = "light_desk"
	elif k == KEY_P and mode == "desk":
		_request = "power_desk"
	elif k in [KEY_1,KEY_KP_1] and mode == "fridge" and not delivery:
		_request = "garage"
	elif k in [KEY_2,KEY_KP_2] and mode == "fridge" and not delivery:
		_request = "flash"
	elif k in [KEY_3,KEY_KP_3] and mode == "fridge" and not delivery:
		_request = "ultra"
	elif k in KEYCAPS and _can_touch_keys() and (_held_return_axes & (1<<KEYCAPS.find(k)))==0:
		# A W→S change must lift the middle finger before moving it.
		# Preserve the following physical stroke, not OS auto-repeat.
		var cap := KEYCAPS.find(k)
		if _seat_key < 0:
			_seat_key = cap
		elif cap not in _next_keys:
			_next_keys.append(cap)

## The walk to the chair ended at the clear approach point. Return control
## there while the career hides the room, without a second camera sequence.
func leave_career_desk(move_to_desk:=false) -> void:
	if move_to_desk:
		# A calendar match may interrupt a walk, a reach or a furniture
		# animation. Restore the same standing pose as a normal desk exit.
		if _station.get("id")=="bed" and (mode=="bed" or phase in ["lie","stand"]):
			_bedding(1.,true)
		if _station.get("id")=="fridge" and delivery:
			delivery.finish_transfer()
			delivery.kitchen._abort()
		_carry_active=false
		_unpack_on_open=false
		_gesture=null
		_actor.reach_action=null
		_actor.lamp_clock=0.
		_lamp_entry.clear()
		_resume_after_lamp=false
		_after_withdraw=""
		_request=""
		_seat_key=-1
		_button_time=-1.
		_set_working(false)
		_station=station("desk")
		global_position=_station.approach
		_station._owner.set_pc_power(true)
		_station._owner.advance_pc(3.)
	elif mode!="desk":return
	_release_devices()
	_reset_motion()
	_chair(0.)
	_eye=global_position+Vector3.UP*Poses.STANDING_EYE
	_angles=Poses.direction(_eye,_station.target)
	_fov=Poses.STANDING_FOV
	_finish_walk()
	_update_view()
	_draw_player()
	_show_controls()

## Input-independent action entry, also used to record the native tour.
func perform(action:String) -> bool:
	if _overlay_active:
		return _request_return(action)
	if mode == "busy":
		if action=="unpack" and phase in ["approach","reach","open"] and _station.get("id")=="fridge" and delivery and delivery.carrying():
			_unpack_on_open=true
			notice("Распакую, когда откроется дверца",.55)
			return true
		return false
	if action == "use":
		match mode:
			"walk": action = _candidate()
			"desk","bed": action = "stand"
			"fridge": action = "close"
			"case": action = "case_close"
	if mode=="case" and action in ["case_close","case_desk","close"]:
		var panel := station("case_desk")
		if not panel.get("opened",false) or not _guard(panel).is_empty():
			notice("Дождись остановки крышки")
			return false
		_look_target = Vector3.INF
		_look_held = false
		_manual_look = Vector3.ZERO
		_begin_reach(panel)
		acted.emit("case_close")
		return true
	if action == "":
		return false
	if mode=="desk" and action in ["power_desk","light_desk","stand"] and (working or work_view_weight()>0.):
		return _withdraw(action)
	if action=="rgb_desk" and mode=="desk" and _stations.has(action):
		if not _toggle_fitting(station(action)):return false
		acted.emit(action)
		return true
	if action == "light_desk" and mode == "desk" and _stations.has(action):
		_begin_lamp()
		acted.emit(action)
		return true
	if action == "power_desk":
		if mode!="desk" or not _stations.has(action):
			return false
		_set_working(false)
		_release_devices()
		_work_weight = 0.
		_notice_time = 0.
		_begin_reach(station(action))
		return true
	if action == "work" and mode == "desk":
		_settle_seated_look()
		if not working and pc_state()!="on":
			notice("Компьютер запускается…" if pc_state()=="boot" else "Сначала включи компьютер  ·  P")
			return false
		if career_requested.has_connections():
			career_requested.emit()
			return true
		_release_devices()
		_set_working(not working)
		_look_target = Vector3.INF
		_look_held = false
		if working:
			_work_clock = 0.
			_notice_time = 0.
			_tap_index = -1
			_click_index = -1
		acted.emit("work")
		return true
	if action == "stand" and mode in ["desk","bed"]:
		_set_working(false)
		_release_devices()
		_reset_motion()
		_prepare_track(true)
		_set_mode("busy")
		if _station.id == "desk":
			_set_phase("headset_off",.97)
		else:
			_set_phase("stand",BedMotion.RISE_SECONDS)
		acted.emit(action)
		return true
	if mode=="fridge" and delivery:
		if delivery.serving or action in ["garage","flash","ultra"]: return false
		if action=="close": delivery.finish_transfer()
		if action!="take_item": delivery.confirm_until=0
	if mode=="fridge" and delivery and action in ["unpack","next_item","prev_item","take_item","consume","park","move_item","swap_door"]:
		delivery.interact(action)
		return true
	var bring:bool=action=="bring_bag" and mode=="walk" and delivery!=null and delivery.carrying()
	if bring: action="fridge"
	if delivery and delivery.carrying() and action not in ["fridge","close"]:
		notice("Сначала отнеси пакет в холодильник")
		return false
	if mode == "fridge" and action in ["garage","flash","ultra","close"]:
		if action != "close" and not _available(action):
			notice("Этого напитка больше нет")
			return false
		return _start_kitchen(action)
	if mode != "walk" or not _stations.has(action):
		return false
	var entry:Dictionary = station(action)
	if not bring and not _within_reach(entry):
		notice("Подойди поближе")
		return false
	var reach:bool = entry.get("kind","") in ["curtain","window","panel","switch"]
	if reach:
		var reason := _guard(entry)
		if not reason.is_empty():
			notice(reason)
			return false
	if not reach and action not in ["desk","bed","fridge"]:
		var interacted := _toggle_fitting(entry)
		if interacted:
			acted.emit(action)
		return interacted
	if not entry.has("approach") or (not reach and not entry.has_all(["eye","focus"])):
		return false
	var path := _find_path(entry.approach)
	if path.is_empty():
		notice("Освободи подход к окну" if entry.get("kind","")=="window" else "Подойди к свободной стороне")
		return false
	_reset_motion()
	_station = entry
	_waypoints = path
	_goal = _waypoints.pop_front()
	_goal_facing = entry.target
	_route_speed = 1.95 if bring else 1.31
	_unpack_on_open=false
	_arrived = false
	_set_mode("busy")
	_set_phase("approach")
	acted.emit(action)
	return true

func is_carrying() -> bool:
	return _carry_active

## Input is sampled only while a can is clear of the shelf, and before the
## empty has been handed to the return animation. The kitchen acknowledges
## the transfer before we move the camera. A refused transfer stays anchored.
func _try_carry(kitchen:Node) -> void:
	if _carry_active or phase not in ["flash","ultra"] or _phase_clock<1.57 or _phase_clock>4.66:
		return
	if _movement_input().is_zero_approx() or not kitchen.has_method("apt_carry"):
		return
	if not kitchen.apt_carry(_carry_space):
		return
	_carry_active = true
	_carry_start = _phase_clock
	_carry_latch = 0
	_carry_origin = _eye-global_position
	var aim := Poses.direction(_eye,_station.focus)
	_carry_pitch = aim.x
	_carry_look = Vector3(0.,aim.y,0.)

func _carry_step(delta:float,nod:float) -> void:
	var age := _phase_clock-_carry_start
	var local_door := _kitchen_door_foley()
	# The auto-return spring starts only once the drink is clear.
	# These emitters stay at the door, even during a step away from it.
	if _carry_latch==0 and age>=.084:
		if not local_door:
			_foley.cue("hinge",_station.target,-6.,1.43)
		_carry_latch = 1
	if _carry_latch==1 and age>=.56:
		if not local_door:
			_foley.cue("fridge_close",_station.target,-2.)
		_carry_latch = 2
	if _carry_latch==2 and age>=.58:
		if not local_door:
			_foley.cue("fridge_tray",_station.target,-2.,1.03)
		_carry_latch = 3
	var upright := Poses.span(0.,.61,age)
	_angles = _carry_look
	_angles.x += lerpf(_carry_pitch,-.092,Poses.span(0.,.83,age))+deg_to_rad(12.)*nod
	_angles = _limit_walk(_angles)
	# Same capsule, input, pace, step length and collision as ordinary WASD.
	# Fade only the initial reach out of the walk, never the displacement.
	_walk(delta)
	_eye = (global_position+_carry_origin).lerp(_eye,upright)
	# The extended head is not the collision capsule. Tuck it in as the
	# player steps forward against the swinging door, with no view snap.
	var retract := Poses.span(0.,.231,age)
	var clear := Poses.span(.394,.72,age)
	var back := 5.53-.241*retract
	var frame:=Fixture.read(_station)
	var inverse:=frame.affine_inverse()
	var eye_local:=inverse*_eye
	var foot_local:=inverse*global_position
	if eye_local.x>back:
		var tucked := back+.012*(1.-exp(-(eye_local.x-back)/.012))
		eye_local.x = lerpf(tucked,eye_local.x,clear)
		# Do not leave the eyes behind the torso on a diagonal sidestep
		# that has already cleared the hinge.
		eye_local.x = maxf(foot_local.x-.108,eye_local.x)
		_eye=frame*eye_local
	# Withdraw the face rather than adding an invisible collision barrier:
	# WASD still reaches the same points with or without a can. Release this
	# clearance after the empty passes below view, before the free-walk tick.
	# The elbow clears a jamb earlier than the head. One live set of
	# contact planes is shared with the can hand on this same tick.
	_carry_space.gather(get_world_3d(),global_position,retract*(1.-Poses.span(5.46,5.84,_phase_clock)))
	# Side clearance starts before the closer has settled. Keep the
	# longitudinal spring blend unchanged so its disappearing sweep
	# volume cannot tug the camera when the latch drops.
	var inset := inverse*_carry_space.fit(_eye,.323,1.19,1.71)
	var side := Poses.span(.135,.335,age)
	var behind_door := smoothstep(5.014,5.155,foot_local.x)
	eye_local.z = lerpf(eye_local.z,inset.z,side)
	# Never blend into the temporary sweep just before it disappears.
	# The capsule and the upper x bound already clear the moving door.
	var latched := Poses.span(.58,.765,age)
	eye_local.x = lerpf(eye_local.x,inset.x,lerpf(side,latched,behind_door))
	_eye=frame*eye_local
	_fov = lerpf(Poses.FRIDGE_FOV,_fov,upright)

func _release_carry() -> void:
	# CharacterBody3D velocity and gait deliberately continue on the next step.
	_carry_active = false
	_station.clear()
	_track.clear()
	_set_phase("")
	_set_mode("walk")

func _start_kitchen(action:String) -> bool:
	var kitchen:Node = _station._owner
	if not kitchen.has_method("apt_action"):
		return false
	_update_view()
	var external := kitchen.has_method("apt_seek")
	var duration := float(kitchen.apt_action(action,camera,true) if external else kitchen.apt_action(action,camera))
	if duration <= .001:
		return false
	_set_mode("busy")
	_set_phase(action,duration)
	acted.emit(action)
	return true

func _prepare_track(leaving:bool) -> void:
	# A player may be looking back over their shoulder when pressing E.
	# Let the head reorient first instead of turning 150° in the first few
	# chair/mattress keyframes. This does not bypass the approach capsule.
	_align_elapsed = 0.
	_align_duration = 0.
	if _station.id in ["desk","bed"]:
		_motion.begin(_station.id + ("_out" if leaving else "_in"))
		_actor.desk_motion.take = _motion.take
		_actor.bed_motion.take = _motion.take
	if _station.id == "desk":
		_actor.desk_motion.configure(_station,leaving,_eye,_angles,_fov)
		return
	_align_from = _angles
	_align_to = Poses.seated_view(_station) if leaving else Poses.direction(_eye,_station.target)
	var gap := Vector2(_align_to.x-_angles.x,wrapf(_align_to.y-_angles.y,-PI,PI)).length()
	if gap > (.145 if _station.id=="bed" else .43):
		_align_duration = .145+gap*.52
		_track = Poses.track(_station,leaving,_eye,_align_to,_fov)
	else:
		_track = Poses.track(_station,leaving,_eye,_angles,_fov)

func _arrival() -> void:
	if _station.get("kind","") in ["curtain","window","panel","switch"]:
		var reason := _guard(_station)
		if not reason.is_empty():
			notice(reason)
			_finish_walk()
			return
		_begin_reach(_station)
		return
	_prepare_track(false)
	match _station.id:
		"desk": _set_phase("sit",DeskMotion.SIT_SECONDS)
		"bed": _set_phase("lie",BedMotion.LIE_SECONDS)
		"fridge": _set_phase("reach",.57)

func _animate(delta:float) -> void:
	if phase == "withdraw":
		_phase_clock += delta
		_seat(delta)
		if work_view_settled():
			var next_action := _after_withdraw
			_after_withdraw = ""
			_set_phase("")
			_set_mode("desk")
			if not next_action.is_empty():
				perform(next_action)
		return
	if phase == "approach":
		_route(delta)
		_step_view(delta)
		if _goal == Vector3.INF:
			if _arrived:
				_arrival()
			else:
				_finish_walk()
		return
	# Let the last footfall settle while turning toward the chair or bed.
	if not _carry_active:
		_speed_weight *= exp(-delta*11.)
	# Pose, camera and foley all sample the same authored timeline.
	if phase in ["lie","sit","stand"]:
		delta*=furniture_speed
	elif delivery and _station.get("id")=="fridge" and phase in ["open","close","reach","retreat"]:
		delta*=1.46
	if _align_elapsed < _align_duration:
		_align_elapsed = minf(_align_elapsed+delta,_align_duration)
		var aim := Poses.calm(_align_elapsed/_align_duration)
		_angles = Poses.blend_angles(_align_from,_align_to,aim)
		return
	if phase in ["lie","sit","stand"]:
		_phase_clock = _motion.advance(delta,_phase_length)
	else:
		_phase_clock = minf(_phase_clock+delta,_phase_length)
	if _phase_length-_phase_clock < .00001:
		_phase_clock = _phase_length
	var w := _phase_clock/maxf(.001,_phase_length)
	if _gesture:
		_reach_view()
		return
	if phase == "switch_lamp":
		_lamp_view(w)
		return
	_play_cues()
	if phase in ["stand","sit","lie","reach","retreat"]:
		if _station.id=="desk":
			var breath := sin(_clock*1.52)*.00265
			if phase=="sit":
				breath = sin(_clock*1.52)*.0026 + sin(_clock*2.88)*.00057
			_actor.desk_motion.sample(w,breath)
			_eye = _actor.desk_motion.eye
			_angles = _actor.desk_motion.angles
			_fov = _actor.desk_motion.fov
			_chair(_actor.desk_motion.chair)
		else:
			var pose := Poses.sample(_track,w)
			_eye = pose[0]
			_angles = pose[1]
			_fov = pose[2]
			if _station.id == "bed":
				_bedding(w,phase=="stand")
	elif phase in ["open","close","garage","flash","ultra"]:
		var lean := 1.
		var nod := 0.
		if phase == "open":
			lean = Poses.span(1.10,1.65,_phase_clock)
		elif phase == "close":
			lean = 1.-Poses.span(0.,.35,_phase_clock)
		else:
			nod = Poses.span(2.80,3.80,_phase_clock)-Poses.span(4.5,5.50,_phase_clock)
			# One small reaction to the throat sound of each sip, timed
			# independently of the bottle's larger lift.
			for beat:float in [3.456,3.772,4.14]:
				var u := _phase_clock-beat
				nod += .028*(Poses.span(-.076,.006,u)-Poses.span(.011,.163,u))
		var kitchen:Node = _station._owner
		_try_carry(kitchen)
		if _carry_active:
			_carry_step(delta,nod)
		else:
			_eye = _station.eye+_station.get("lean",Fixture.read(_station).basis*Vector3(.18,-.045,0.))*lean
			_angles = Poses.direction(_eye,_station.focus) + Vector3(deg_to_rad(12.)*nod,0.,0.)
		_update_view()
		if kitchen.has_method("apt_seek"):
			kitchen.apt_seek(_phase_clock)
	if _phase_clock < _phase_length-.00001:
		return
	match phase:
		"stand","retreat": _finish_walk()
		"sit": _set_phase("headset_on",.97)
		"headset_on": _finish_seated("desk")
		"headset_off": _set_phase("stand",DeskMotion.STAND_SECONDS)
		"lie": _finish_seated("bed")
		"reach":
			if not _start_kitchen("open"):
				_unpack_on_open=false
				_track = Poses.track(_station,true,_eye,_angles,_fov)
				_set_phase("retreat",.57)
				notice("Не удалось открыть дверцу")
		"open","garage","flash","ultra":
			var completed:=phase
			if _carry_active:
				_release_carry()
			else:
				_finish_seated("fridge")
				if _unpack_on_open:
					_unpack_on_open=false
					_request="unpack"
			if delivery and completed!="open": delivery.finish_consumption(completed)
		"close":
			_track = Poses.track(_station,true,_eye,_angles,_fov)
			_set_phase("retreat",.58)

func _kitchen_door_foley() -> bool:
	var owner_node:Node = _station.get("_owner")
	return is_instance_valid(owner_node) and owner_node.has_method("apt_has_door_foley") and bool(owner_node.call("apt_has_door_foley"))

func _play_cues() -> void:
	var key := phase if phase != "stand" else "stand_"+str(_station.id)
	var entries:Array = SOUND_TRACKS.get("flash" if key=="ultra" else key,[])
	if key in ["open","close"] and _kitchen_door_foley():
		return
	while _sound_index < entries.size() and _phase_clock+.000001 >= float(entries[_sound_index][0]):
		var cue:Array = entries[_sound_index]
		var sound:String = cue[1]
		var at:Vector3 = _station.target
		if sound in ["bottle","can"] and float(cue[0])>5.:
			if _carry_active:
				_sound_index += 1
				continue
			at = _station.get("bin",Fixture.read(_station)*Vector3(5.62,.29,2.29))
		elif sound=="touch" and key in ["sit","stand_desk"]:
			at = _station.get("brace",_station.eye+Fixture.read(_station).basis*Vector3(-.263,-.42083,.395))
		elif sound == "step_wood":
			at = (_actor.contact_foot(-1. if _sound_index%2==0 else 1.)
				if key in ["sit","stand_desk"] else global_position)
		elif sound in ["cloth","drink","tab","crown"]:
			at = _eye-Vector3.UP*.16
		elif sound in ["chair","seat","bed","blanket","pillow"]:
			at = _station.eye-Vector3.UP*.52
			if key in ["sit","stand_desk"]:
				at.y = _station.approach.y+(.16 if sound=="chair" else .461)
		var held := phase in ["flash","ultra"] and sound in ["tab","drink","cloth"]
		var pitch := 1. if _sound_index%2==0 else .96
		if sound=="hinge" and key=="close":
			pitch = 1.171
		elif sound=="touch" and key in ["sit","stand_desk"]:
			pitch = .87
		_foley.cue(sound,at,float(cue[2]),pitch,held)
		_sound_index += 1

func _rest(delta:float) -> void:
	if mode == "fridge":
		_eye = _station.eye+_station.get("lean",Fixture.read(_station).basis*Vector3(.18,-.045,0.))
		var focus:Vector3=_station.focus
		if delivery:
			# Frame the entire open door to the left of the inventory panel.
			var aspect:=camera.get_viewport().get_visible_rect().size.aspect()
			focus+=delivery.chamber.global_basis.x*clampf(.15+(1.78-aspect)*.28,.08,.28)
			focus.y-=.19
		_angles = _angles.lerp(Poses.direction(_eye,focus),minf(delta*8.,1.))
		return
	var breath := sin(_clock*1.52)*.0026 + sin(_clock*2.88)*.00057
	var anchor:Vector3 = _station.eye
	var base := Poses.seated_view(_station)
	_eye = anchor + Vector3(0.,breath,0.)
	if mode == "desk":
		_seat(delta)
		return
	elif mode == "case":
		_fov = float(_station.fov)
		base.x += breath*.45
	elif mode == "bed":
		base.x += breath*.82
		base.z = -.012*sin(_clock*.73)
	if _look_target != Vector3.INF:
		_drive_look(delta,base)
		if _look_target == Vector3.INF:
			_manual_look = _rest_limit(Vector3(_angles.x-base.x,wrapf(_angles.y-base.y,-PI,PI),0.))
	else:
		_angles = base + _manual_look

func _seat(delta:float) -> void:
	_seated_gaze_step(delta)
	if working and pc_state()!="on":
		_set_working(false)
	_monitor.integrate(delta,working)
	_work_weight = _monitor.weight
	_set_live_screen(working and work_view_settled())
	if _monitor.active:
		_work(delta)
	var breath := sin(_clock*1.52)*.0026 + sin(_clock*2.88)*.00057
	_actor.desk_motion.rest(delta,working or _monitor.active or _look_target!=Vector3.INF)
	var seated_eye:Vector3 = _station.eye+Vector3.UP*breath+_actor.desk_motion.shift
	var base := Poses.seated_view(_station)
	if _look_target != Vector3.INF and not working:
		_eye = seated_eye
		_drive_look(delta,base)
		_manual_look = _rest_limit(Vector3(_angles.x-base.x,wrapf(_angles.y-base.y,-PI,PI),0.))
	var seated_angles := base+_manual_look
	if working or _work_weight>0.:
		_monitor.compose(seated_eye,seated_angles,get_viewport().get_visible_rect().size)
		_eye = _monitor.eye
		_angles = _monitor.angles
		_fov = _monitor.fov
	else:
		_eye = seated_eye
		_angles = seated_angles
		_fov = Poses.DESK_FOV

func _press_key(key:int,pressure:float) -> void:
	_taps[PRESS_FINGER[key]] = pressure
	_actor.keyboard_shift.y -= PRESS_DROP[key]*smoothstep(.12,.48,pressure)
	_key_depth[key] = clampf((pressure-TOUCH_AT[key])/(1.-TOUCH_AT[key]),0.,1.)

# When looking down at the powered desk, mirror the existing movement
# keys and mouse physically. This is only a local gesture. It does not
# enter WORK, move the player or screen cursor, or forward any UI action.
func _can_touch_keys() -> bool:
	return mode=="desk" and _apartment_input_owned and _mouse_lock and not _driven and not working and _work_weight==0. and _lift_time<0. and pc_state()=="on"

func _touch_keys(delta:float) -> void:
	if not _can_touch_keys():
		_release_devices()
		_lift_time += delta
		# Release pressure before traversing the adjacent row. Only the
		# hand eases out; power, standing, focus and F are never delayed.
		var release := 1.-smoothstep(0.,.047,_lift_time)
		if _seat_key >= 0:
			var travel := 1.-Poses.span(.027,.084,_lift_time)
			_actor.keyboard_shift = Vector3(_lift_from.x,0.,_lift_from.y)*travel
			_press_key(_seat_key,_lift_from.z*release)
		_mouse_press = _lift_from.w*(1.-smoothstep(0.,.030,_lift_time))
		if _lift_time>=.084:
			_seat_key = -1
			_button_time = -1.
			_release_devices()
		else:
			_desk_devices()
		return
	if _seat_key >= 0:
		var i := _seat_key
		var depressed := _key_depth[i]>0.
		var before := _stroke_time
		_stroke_time += delta*(1. if _next_keys.is_empty() else 1.37)
		if before < .095 and _stroke_time > .101:
			_stroke_time = .101
		if before <= .107 and _next_keys.is_empty() and Input.is_physical_key_pressed(KEYCAPS[i]):
			_stroke_time = minf(_stroke_time,.101)
		var t := _stroke_time
		var travel := Poses.span(0.,.047,t)-Poses.span(.154,.204,t)
		_actor.keyboard_shift = WRIST_OFFSETS[i]*travel
		_press_key(i,Poses.span(.040,.095,t)-Poses.span(.107,.161,t))
		if _key_depth[i]>0. and not depressed:
			_foley.cue("key",_station.get("keyboard",_station.target),-1.,.96+.026*i)
		if t>=.204:
			_stroke_time = 0.
			_seat_key = -1 if _next_keys.is_empty() else _next_keys.pop_front()
	if _button_time>=0.:
		var depressed := _mouse_press>MOUSE_TOUCH
		_button_time += delta
		if _button_time-delta <= .077 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_button_time = minf(_button_time,.069)
		_mouse_press = Poses.span(0.,.063,_button_time)-Poses.span(.077,.143,_button_time)
		if _mouse_press>MOUSE_TOUCH and not depressed:
			_foley.cue("mouse",_station.get("mouse",_station.target))
		if _button_time>=.143:
			_button_time = -1.
	if _seat_key<0 and _button_time<0.:
		_release_devices()
	else:
		_desk_devices()

func _work(delta:float) -> void:
	_work_look_pause = maxf(0.,_work_look_pause-delta)
	_taps = Vector4.ZERO
	_mouse_press = 0.
	if _work_look_pause>0.:
		_point_at_lcd(delta)
		return
	_work_clock += delta
	var t := _work_clock
	var tap_index := floori(t/.191)
	var tap_window := fposmod(t,.191)
	var key:int = PRESS_ORDER[tap_index%PRESS_ORDER.size()]
	var after:int = PRESS_ORDER[(tap_index+1)%PRESS_ORDER.size()]
	var sequence := fposmod(t,7.53)
	var typing := Poses.span(.29,.48,sequence)-Poses.span(1.98,2.25,sequence)
	typing += Poses.span(3.21,3.39,sequence)-Poses.span(5.86,6.12,sequence)
	_actor.keyboard_shift = WRIST_OFFSETS[key].lerp(WRIST_OFFSETS[after],Poses.span(.102,.19,tap_window))*typing
	_key_depth = Vector4.ZERO
	if _work_weight > .6 and typing > .93:
		var pressure := sin(PI*clampf(tap_window/.15,0.,1.))
		_press_key(key,pressure)
		if tap_window > .055 and _tap_index != tap_index:
			_tap_index = tap_index
			_foley.cue("key",_station.get("keyboard",_station.target),-2.+float(tap_index%4),.96 + float(tap_index%5)*.026)
	var drag := Poses.span(1.51,2.24,sequence)-Poses.span(2.69,3.41,sequence)
	var reset := Poses.span(5.75,6.42,sequence)-Poses.span(6.7,7.39,sequence)
	_actor.mouse_shift = Vector3(.0033,0.,-.0063)*drag + Vector3(-.0043,0.,.0057)*reset
	var click_index := floori(t/7.53)*3
	for peak in [2.28,2.60,6.51]:
		var d := sequence-float(peak)
		if d >= 0. and d < .14:
			_mouse_press = sin(PI*d/.14)
			if _click_index != click_index and d > .035:
				_foley.cue("mouse",_station.get("mouse",_station.target))
				_click_index = click_index
		click_index += 1
	_desk_devices()
	_typing(maxf(maxf(_taps.x,_taps.y),maxf(maxf(_taps.z,_taps.w),_mouse_press)))

func _point_at_lcd(delta:float) -> void:
	var room:Node = _station._owner
	if _monitor.pointer_input:
		var offset := _monitor.cursor-Vector2(.65,.44)
		var desired := Vector3(offset.y/28.,0.,-offset.x/22.).limit_length(.007)
		_actor.mouse_shift = _actor.mouse_shift.lerp(desired,1.-exp(-delta*21.))
	_actor.keyboard_shift = _actor.keyboard_shift.move_toward(Vector3.ZERO,delta*.11)
	_key_depth = Vector4.ZERO
	if _pointer_click>0.:
		var before := _pointer_click
		_pointer_click = maxf(0.,before-delta)
		_mouse_press = sin(PI*_pointer_click/.14)
		if before>.105 and _pointer_click<=.105:
			_foley.cue("mouse",_station.get("mouse",_station.target))
	_desk_devices()
	_typing(_mouse_press)
	if _monitor.pointer_input and room.has_method("set_pointer_uv"):
		room.set_pointer_uv(_monitor.cursor)

func _update_view() -> void:
	# A sip may begin at the shelf and end several steps away. Only held
	# voices inherit this origin, even when the hinge plays simultaneously.
	if phase in ["flash","ultra"]:
		_foley.global_position = _eye
	var view := _angles
	if phase in ["headset_on","headset_off"]:
		var t := _phase_clock/_phase_length
		if phase=="headset_on": t=1.-t
		var glance := smoothstep(.27,.65,t)*(1.-smoothstep(.76,1.,t))
		var target := _actor.portrait.rest.origin+Vector3.UP*.072
		view = Poses.blend_angles(view,Poses.direction(_eye,target),glance*.64)
	if delivery and delivery.intoxication>0:
		var sway:=pow(delivery.intoxication/5.,1.4)
		view.z+=sway*(.085*sin(_clock*1.72)+.036*sin(_clock*.73))
		view.x+=sway*.029*sin(_clock*1.91)
		view.y+=sway*.045*cos(_clock*1.28)
	camera.global_transform = Transform3D(Basis.from_euler(view),_eye)
	camera.fov = _fov

func _draw_player() -> void:
	var progress := clampf(_phase_clock/maxf(.001,_phase_length),0.,1.)
	_actor.movement = _walk_velocity
	_actor.eye_position = _eye
	# After first contact only the hinged flap's 1.4 mm travel remains.
	var click := minf(_mouse_press,MOUSE_TOUCH)+.289*_mouse_depth()
	var stance := "walk" if _carry_active else mode
	_actor.apply_pose("desk" if phase in ["switch_lamp","power_desk","withdraw","headset_on","headset_off"] else stance,phase,progress,_station,global_position,_angles,_clock,_work_weight,_work_clock,_gait,_speed_weight,_taps,click)
	if delivery: delivery.update_bag_pose()
	if _footfall.x!=0.:
		_foley.step(_actor.contact_foot(_footfall.x),_footfall.y,_footfall.x)
		_footfall = Vector2.ZERO

func _show_controls() -> void:
	if delivery:
		var show_bag:bool=mode=="walk" and delivery.carrying()
		delivery.panel.visible=_show_ui and (mode=="fridge" or show_bag) and _mouse_lock and not delivery.serving
	if not _show_ui:
		return
	var row := []
	var note := _notice if _notice_time > 0. else ""
	if not _mouse_lock and not _driven and DisplayServer.get_name()!="headless":
		_hud.update([["ЛКМ","Вернуться к управлению"]],false,false)
		return
	match mode:
		"desk":
			var state := pc_state()
			row = [["E","Встать"]]
			if _stations.has("power_desk"):
				row.append(["P","Включить ПК" if state=="off" else "Выключить ПК"])
			if state=="on":
				row.append(["F","Закончить работу" if working else "Работать за ПК"])
			elif state=="boot" and note.is_empty():
				note = "Компьютер запускается…"
			if _stations.has("light_desk"):
				row.append(["G",_stations["light_desk"].get("label","Лампа")])
			if _stations.has("rgb_desk"):
				row.append(["R",_stations.rgb_desk.label])
			if _monitor.active and note.is_empty():
				note = "Мышь  ·  курсор на экране       ЛКМ  ·  щелчок"
			if _clock < 8. and note.is_empty():
				note = "Мышь  ·  осмотреться       H  ·  подсказки       Esc  ·  курсор"
		"case":
			row = [["E","Закрыть системник"]]
			if note.is_empty():
				note = "Мышь  ·  осмотреть комплектующие"
		"bed":
			row = [["E","Подняться"],["F","Спать до утра"]]
		"busy":
			if not _carry_active and phase in ["flash","ultra"] and _phase_clock>=1.57 and _phase_clock<=4.66:
				row = [["W A S D","Отойти с банкой"]]
		"fridge":
			if delivery and note.is_empty(): note=delivery.hint()
			if delivery and delivery.serving:
				_hud.update([],false,false,note)
				return
			if _available("garage") and not (delivery and delivery.carrying()):
				row.append(["1","Garage"])
			if _available("flash") and not (delivery and delivery.carrying()):
				row.append(["2","Flash Ultra Energy · синий"])
			if _available("ultra") and not (delivery and delivery.carrying()):
				row.append(["3","Flash Up Ultra · чёрно-золотой"])
			if not delivery and row.is_empty() and note.is_empty():
				note = "На полке больше нет напитков"
			row.append(["E","Закрыть"])
		"walk":
			if delivery and delivery.carrying() and note.is_empty(): note="G  Донести до холодильника    ·    F  Распаковать после открытия"
			if not _hover.is_empty():
				var labels := {"desk":"Сесть в кресло","bed":"Лечь на кровать","fridge":"Открыть холодильник"}
				var reason := _guard(_stations[_hover])
				if reason.is_empty():
					row = [["E",labels.get(_hover,_stations[_hover].get("label","Использовать"))]]
				else:
					note = reason
			elif _walk_help > 0. and note.is_empty():
				note = "W A S D  /  стрелки  ·  идти       Shift  ·  быстрее       Ctrl  ·  медленно       E  ·  действие"
	_hud.update(row,mode=="walk",not _hover.is_empty(),note,1 if _notice_time>0. else 0)

func _physics_process(delta:float) -> void:
	if _overlay_active:
		return
	_world_ticks += 1
	_clock += delta
	_mouse_return_guard = maxf(0.,_mouse_return_guard-delta)
	if _wait_initial_click_release and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_wait_initial_click_release = false
	if _held_return_axes!=0:
		for i in KEYCAPS.size():
			if not _held(i):
				_held_return_axes &= ~(1<<i)
	_notice_time = maxf(0.,_notice_time-delta)
	if _request != "":
		var command := _request
		_request = ""
		perform(command)
	match mode:
		"busy": _animate(delta)
		"walk":
			_walk_help = maxf(0.,_walk_help-delta)
			_walk(delta)
		"desk","bed","fridge","case":
			_rest(delta)
	if _seat_key >= 0 or _button_time >= 0.:
		_touch_keys(delta)
	_update_view()
	_draw_player()
	if mode == "walk":
		_hover = _candidate()
	_show_controls()
	if mode=="desk" and working and work_view_settled():
		_offer_screen()
