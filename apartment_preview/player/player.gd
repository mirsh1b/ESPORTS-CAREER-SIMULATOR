## First-person controller for the standalone apartment.
## The playable and capture paths share the same collision body, state
## machine, interaction tracks, sound cues and prop animations.
extends CharacterBody3D

signal mode_changed(value:String)
signal phase_changed(value:String)
signal acted(action:String)
signal route_ended(arrived:bool)

const Fixture = preload("res://apartment_preview/player/fixture_frame.gd")
const BedMotion = preload("res://apartment_preview/player/bed_motion.gd")
const DeskMotion = preload("res://apartment_preview/player/desk_motion.gd")
const Poses = preload("res://apartment_preview/player/poses.gd")
const Hints = preload("res://apartment_preview/player/hints.gd")
const Monitor = preload("res://apartment_preview/player/monitor.gd")
const WindowAction = preload("res://apartment_preview/player/window_action.gd")
const SwitchCue = preload("res://apartment_preview/kitchen/switch_cue.gd")
const CaseAction = preload("res://apartment_preview/player/case_action.gd")
const Actor = preload("res://apartment_preview/player/actor.gd")
const Reach = preload("res://apartment_preview/player/reach.gd")
const Foley = preload("res://apartment_preview/player/foley.gd")
const WALK_SPEED := 1.43
const BODY_RADIUS := .218
const SENSITIVITY := .00196
const FOOT_CLEARANCE := .033
const DEFAULT_START := Vector3(1.34,0.,1.80)
const GOAL_TOLERANCE := .0015
const FOOT_STEP := .663
# W, A, S, D. Middle finger reaches two rows, index and ring stay near
# their home keys. Wrist offsets follow the actual 18.7 mm key pitch.
const PRESS_ORDER := [0,1,0,3,2,0,0,1,3,1,0,3,2,3,0]
const PRESS_FINGER := [1,2,1,0]
const KEYCAPS := [KEY_W,KEY_A,KEY_S,KEY_D]
const ARROWS := [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]
# Finger travel through air before this keycap moves. The S row needs a
# slightly lower wrist than W although both use the same middle finger.
const TOUCH_AT := Vector4(.511,.515,.511,.651)
const PRESS_DROP := Vector4(0.,.000381,.001085,.000269)
const MOUSE_TOUCH := .484
const WRIST_OFFSETS := [
	Vector3(-.008,0.,.002),Vector3(.001,0.,-.001),
	Vector3(.011,0.,-.002),Vector3(.0005,0.,.002)
]
# Local hand and prop actions are keyed to the same phase clock.
const CASE_OPEN := [[.16,"case_slide",0.],[1.29,"case_land",0.],[1.74,"case_clip",0.],[2.34,"panel_lay",0.]]
const HINGE_OPEN := [[.121,"case_clip",-3.],[.211,"hinge",-7.]]
const HINGE_CLOSE := [[.148,"hinge",-8.],[1.56,"case_clip",-3.]]
const CASE_CLOSE := [[.11,"panel_lay",-5.],[.71,"case_clip",0.],[1.16,"case_land",-4.],[1.54,"case_slide",0.]]
const SOUND_TRACKS := {
	"stand_desk": [[.10,"cloth",-4.],[.62,"touch",-8.],[.74,"seat",-4.],[.91,"chair",-2.],[1.49,"step_wood",-1.],[1.69,"step_wood",-2.]],
	"stand_bed": [[.18,"pillow",-4.],[.47,"cloth",-4.],[.94,"blanket",-1.],[1.56,"bed",-.5],[1.82,"step_wood",0.],[2.12,"step_wood",-2.],[2.38,"cloth",-2.],[3.26,"step_wood",-1.]],
	"sit": [[.47,"step_wood",-2.],[.83,"cloth",-2.],[1.05,"touch",-8.],[1.41,"step_wood",-3.],[1.66,"seat",0.],[1.81,"chair",-2.],[2.28,"cloth",-5.]],
	"lie": [[.56,"step_wood",-1.],[.86,"step_wood",-3.],[1.06,"blanket",-3.],[1.21,"bed",1.],[1.68,"cloth",-.5],[2.41,"bed",-5.],[3.03,"blanket",-1.5],[3.39,"pillow",-2.]],
	"open": [[.35,"touch",0.],[.48,"fridge_open",1.],[.56,"hinge",-1.],[1.336,"fridge_tray",0.]],
	"close": [[.16,"touch",-3.],[.265,"hinge",-3.],[.905,"fridge_close",1.],[.94,"fridge_tray",1.5]],
	"garage": [[.50,"bottle",0.],[2.20,"crown",0.],[3.35,"drink",0.],[4.74,"cloth",-3.],[5.67,"bottle",-3.]],
	"flash": [[.50,"can",0.],[2.20,"tab",0.],[3.35,"drink",0.],[4.74,"cloth",-3.],[5.67,"can",-3.]]
}

@export var stand_by_desk_on_start := false

var mode := ""
var phase := ""
var camera:Camera3D
var working := false
var _gesture:Reach
var _actor:Actor
var _foley:Foley
var _hud:Hints
var _stations:Dictionary = {}
var _station:Dictionary = {}
var _hover := ""
var _angles := Vector3.ZERO
var _eye := Vector3.ZERO
var _fov := Poses.STANDING_FOV
var _manual_look := Vector3.ZERO
var _seated_gaze_end := Vector3.ZERO
var _seated_gaze_velocity := Vector3.ZERO
var _seated_gaze_pending := false
var _driven := false
var _show_ui := true
var _mouse_lock := false
var _notice := ""
var _notice_time := 0.
var _walk_help := 0.
var _first_walk := true
var _clock := 0.
var _phase_clock := 0.
var _phase_length := 0.
var _track:Array = []
var _align_from := Vector3.ZERO
var _align_to := Vector3.ZERO
var _align_elapsed := 0.
var _align_duration := 0.
var _sound_index := 0
var _carry_active := false
var _carry_start := 0.
var _carry_origin := Vector3.ZERO
var _carry_look := Vector3.ZERO
var _carry_pitch := 0.
var _carry_latch := 0
var _carry_space := preload("res://apartment_preview/player/clearance.gd").new()
var _speed_weight := 0.
var _gait := 0.
var _footfall := Vector2.ZERO
var _walk_velocity := Vector3.ZERO
var _monitor := Monitor.new()
var _overlay_active := false
var _parked_monitor_size := Vector2.ZERO
var _return_action := ""
var _restore_mouse := false
# The embedding title may own the active Viewport even after the 3D
# reveal clock has begun. This flag gates local input, not controller ticks.
var _apartment_input_owned := true
var _return_capture_due := false
var _mouse_return_guard := 0.
var _wait_initial_click_release := false
var _held_return_axes := 0
var _resume_on_focus:=false
var _focus_lost:=false
var _world_ticks := 0
var _after_withdraw := ""
var _resume_after_lamp := false
var _pointer_click := 0.
var _work_clock := 0.
var _work_look_pause := 0.
var _work_weight := 0.
var _taps := Vector4.ZERO
var _key_depth := Vector4.ZERO
var _desk_dirty := false
var _seat_key := -1
var _next_keys:Array[int] = []
var _lift_time := -1.
var _lift_from := Vector4.ZERO
var _stroke_time := 0.
var _button_time := -1.
var _mouse_press := 0.
var _tap_index := -1
var _click_index := -1
var _goal:Vector3 = Vector3.INF
var _waypoints:Array[Vector3] = []
var _goal_facing:Vector3 = Vector3.INF
var _route_speed := 1.35
var _turn_rate := Vector3.ZERO
var _route_blocked := 0.
var _arrived := true
var _look_clock := 0.
var _look_duration := 0.
var _look_origin := Vector3.ZERO
var _look_target := Vector3.INF
var _look_held := false
var _request := ""
var _lamp_entry:Dictionary = {}
var _lamp_eye := Vector3.ZERO
var _lamp_angles := Vector3.ZERO
var _lamp_fov := 0.
var _lamp_pressed := false
var _spawn_entrance:=Vector3.INF
var _spawn_focus:=Vector3.INF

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
	if _spawn_entrance!=Vector3.INF:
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

func _release_mouse() -> void:
	_request = ""
	_mouse_lock = false
	_guard_held_keys()
	_wait_initial_click_release = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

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

func _capture_after_return(by_pointer:bool=false,from_movement:bool=false) -> void:
	_return_capture_due = false
	if _driven or _focus_lost:
		return
	_mouse_lock = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# A fullscreen control, captured cursor warp or a key held by the
	# other Viewport is not a new mouse gesture or a first movement.
	_mouse_return_guard = .082
	_wait_initial_click_release = by_pointer or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not from_movement:_guard_held_keys()

func _guard_held_keys() -> void:
	_held_return_axes = 0
	for i in KEYCAPS.size():
		if _held(i):
			_held_return_axes |= 1<<i

func _collect_stations() -> void:
	_stations.clear()
	for node in get_tree().get_nodes_in_group("apt_station"):
		if node is Node3D and node.get_world_3d()!=get_world_3d():
			continue
		if node.has_method("get_apt_stations"):
			for d in node.get_apt_stations():
				_register(node,d,true)
		elif node.has_method("get_apt_station"):
			_register(node,node.get_apt_station(),false)

func _register(owner_node:Node, raw:Dictionary, multiple:bool) -> void:
	if not raw.has("id") or not raw.has("target"):
		return
	var d := raw.duplicate(false)
	var anchors:Array[Vector3] = [d.target]
	if str(d.id).begins_with("curtain_"):
		d["kind"] = "curtain"
	if d.get("kind","") in ["curtain","panel"]:
		for point in d.get("targets",[]):
			if point is Vector3 and not anchors.has(point):
				anchors.append(point)
		for point in d.get("edges",[]):
			if point is Vector3 and not anchors.has(point):
				anchors.append(point)
	d["_aim"] = anchors
	d["_owner"] = owner_node
	d["_multiple"] = multiple
	_stations[str(d.id)] = d

func station(id:String) -> Dictionary:
	return _stations.get(id,{}).duplicate(false)

## The seat is an interaction space, not an automatic computer session.
## This preserves the public 'desk' mode used by the camera director.
func pc_state() -> String:
	var room:Node = _stations.get("desk",{}).get("_owner")
	if is_instance_valid(room) and room.has_method("get_pc_state"):
		return str(room.get_pc_state())
	return "off"

func seat_state() -> String:
	if mode!="desk":
		return ""
	return "WORK" if working else "SEATED"

func work_view_weight() -> float:
	return _monitor.weight

func work_view_settled() -> bool:
	return _monitor.settled(working)

func work_world_ticks() -> int:
	return _world_ticks

func work_overlay_active() -> bool:
	return _overlay_active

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

func _set_live_screen(live:bool) -> void:
	if _monitor.active==live:
		return
	_monitor.active = live
	var room:Node = _stations.get("desk",{}).get("_owner")
	if is_instance_valid(room) and room.has_method("set_pc_working"):
		room.set_pc_working(live)
	if not live:
		_release_devices()
		_pointer_click = 0.
		_monitor.pointer_input = false

func _set_working(value:bool) -> void:
	if working == value:
		return
	working = value
	_work_look_pause = 0.
	if not value:
		_set_live_screen(false)
		_release_devices()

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

func _typing(weight:float) -> void:
	var room:Node = _stations.get("desk",{}).get("_owner")
	if is_instance_valid(room) and room.has_method("set_typing_weight"):
		room.set_typing_weight(weight)

func _desk_devices() -> void:
	var room:Node = _stations.get("desk",{}).get("_owner")
	if not is_instance_valid(room):
		return
	if room.has_method("set_key_weights"):
		room.set_key_weights(_key_depth)
	if room.has_method("set_mouse_shift"):
		room.set_mouse_shift(_actor.mouse_shift)
	if room.has_method("set_mouse_down"):
		# The first part of the finger's travel covers the air gap.
		room.set_mouse_down(_mouse_depth())
	_desk_dirty = true

func _release_devices() -> void:
	# Leave the destination free to start immediately, but finish the last
	# millimetres of release on the first frames of the next gesture.
	if _seat_key >= 0 or _button_time >= 0.:
		if _lift_time < 0.:
			var pressure := _taps[PRESS_FINGER[_seat_key]] if _seat_key>=0 else 0.
			_lift_from = Vector4(_actor.keyboard_shift.x,_actor.keyboard_shift.z,pressure,_mouse_press)
			_lift_time = 0.
		return
	_next_keys.clear()
	_lift_time = -1.
	_stroke_time = 0.
	if not _desk_dirty:
		return
	_key_depth = Vector4.ZERO
	_taps = Vector4.ZERO
	_mouse_press = 0.
	_actor.keyboard_shift = Vector3.ZERO
	_actor.mouse_shift = Vector3.ZERO
	_desk_devices()
	_typing(0.)
	_desk_dirty = false

func _set_mode(next:String) -> void:
	if mode == next:
		return
	mode = next
	if next == "walk" and _first_walk:
		_first_walk = false
		_walk_help = 9.
	mode_changed.emit(mode)

func _set_phase(next:String,duration:float=0.) -> void:
	_phase_clock = 0.
	_phase_length = duration
	_sound_index = 0
	phase = next
	phase_changed.emit(phase)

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
	if k == KEY_E:
		_request = "use"
	elif k == KEY_F and mode == "desk":
		_request = "work"
	elif k == KEY_G and mode == "desk":
		_request = "light_desk"
	elif k == KEY_P and mode == "desk":
		_request = "power_desk"
	elif k in [KEY_1,KEY_KP_1] and mode == "fridge":
		_request = "garage"
	elif k in [KEY_2,KEY_KP_2] and mode == "fridge":
		_request = "flash"
	elif k in [KEY_3,KEY_KP_3] and mode == "fridge":
		_request = "ultra"
	elif k in KEYCAPS and _can_touch_keys() and (_held_return_axes & (1<<KEYCAPS.find(k)))==0:
		# A W→S change must lift the middle finger before moving it.
		# Preserve the following physical stroke, not OS auto-repeat.
		var cap := KEYCAPS.find(k)
		if _seat_key < 0:
			_seat_key = cap
		elif cap not in _next_keys:
			_next_keys.append(cap)

func _limit_walk(rot:Vector3) -> Vector3:
	return Vector3(clampf(rot.x,-1.47,1.42),wrapf(rot.y,-PI,PI),0.)

func _rest_limit(rot:Vector3) -> Vector3:
	if mode=="case":
		return Vector3(clampf(rot.x,-.42,.39),clampf(rot.y,-.615,.615),0.)
	var h := 1.28 if mode == "desk" else 1.17
	var y_min := -.93 if mode == "desk" else -.86
	return Vector3(clampf(rot.x,y_min,.95),clampf(rot.y,-h,h),0.)

func _settle_seated_look() -> void:
	_seated_gaze_pending = false
	_seated_gaze_velocity = Vector3.ZERO
	_seated_gaze_end = _manual_look

func _seated_gaze_step(delta:float) -> void:
	if not _seated_gaze_pending:
		return
	# Exact critically damped step (twice the damping of the walking
	# head). Little flicks still feel immediate; one big event cannot
	# rotate the camera in a single frame when sitting next to the desk.
	var error := _manual_look-_seated_gaze_end
	var slope := _seated_gaze_velocity+error*64.
	var decay := exp(-64.*delta)
	_manual_look = _rest_limit(_seated_gaze_end+(error+slope*delta)*decay)
	_seated_gaze_velocity = (_seated_gaze_velocity-slope*64.*delta)*decay
	if _manual_look.distance_squared_to(_seated_gaze_end)<.0000000064:
		_manual_look = _seated_gaze_end
		_settle_seated_look()

func _can_see(entry:Dictionary,destination:Vector3=Vector3.INF) -> bool:
	if destination == Vector3.INF:
		destination = entry.target
	var query := PhysicsRayQueryParameters3D.create(_eye,destination,1,[get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	if entry.get("kind","")=="panel":
		# The broad physics box deliberately fills the PC niche. Only
		# that box counts as the handle, never the desk or chair above.
		var fixture := hit.collider as CollisionObject3D
		if fixture:
			var shape_owner := fixture.shape_owner_get_owner(fixture.shape_find_owner(hit.shape)) as Node
			if shape_owner and shape_owner.name=="System_unit_bay":
				return true
		return hit.position.distance_to(destination)<.026
	var who:Node = entry._owner
	if entry.get("kind","") not in ["curtain","window"] and (hit.collider == who or who.is_ancestor_of(hit.collider)):
		return true
	return hit.position.distance_to(destination) < .080

func _within_reach(entry:Dictionary) -> bool:
	for point in entry._aim:
		if _eye.distance_to(point) <= float(entry.get("radius",1.75))+.025 and _can_see(entry,point):
			return true
	return false

## An open vent and an opaque drape are mechanically interlocked. The
## labels and runtime guard are driven from the same station state.
func _guard(entry:Dictionary) -> String:
	var kind:String = entry.get("kind","")
	if kind=="window":
		if entry._owner.has_method("window_block_reason"):
			return str(entry._owner.window_block_reason(self))
	elif kind=="curtain" and not entry.get("closed",false):
		var vent:Dictionary = _stations.get(str(entry.id).replace("curtain_","window_"),{})
		if vent.get("open",false) or vent.get("moving",false):
			return "Сначала закрой форточку"
	if entry.get("moving",false):
		return "Дождись остановки"
	if entry.get("blocked",false):
		return entry.get("reason","Сейчас недоступно")
	return ""

func _candidate() -> String:
	var forward := -camera.global_basis.z
	var flat_forward := Vector2(forward.x,forward.z).normalized()
	var best := ""
	var score := -INF
	for id in _stations:
		if id == "power_desk":
			continue # Only from the chair, with the dedicated P gesture.
		var s:Dictionary = _stations[id]
		var kind:String = s.get("kind","")
		var curtain:bool = kind=="curtain"
		var precise := kind in ["window","panel"]
		if precise and s.get("blocked",false):
			continue
		var toggle:bool = id not in ["desk","bed","fridge"]
		for point:Vector3 in s._aim:
			var diff := point - _eye
			var distance := diff.length()
			if distance > float(s.get("radius",1.75)) or distance < .001:
				continue
			var alignment := forward.dot(diff/distance)
			var flat_dot := flat_forward.dot(Vector2(diff.x,diff.z).normalized())
			# Narrow picks at the actual drape edges or pull chain. Never
			# materialise an interaction over the entire window wall.
			if precise:
				var minimum:=.984 if kind=="window" else (.994 if s.get("panel_profile","")=="premium_hinge" else .988)
				if alignment < minimum:
					continue
			elif id == "light_bed":
				# The pull cord shares the field of view with the bed. The
				# whole pillow remains a "lie down" target, not a light switch.
				if alignment < .991:
					continue
			elif curtain:
				if alignment < .963 or flat_dot < .935:
					continue
			elif toggle:
				if alignment < .936:
					continue
			elif alignment < .54 and not (flat_dot > .82 and forward.y < .17):
				continue
			if flat_dot < .34 and alignment < .88:
				continue
			var bonus := .026 if precise else (.012 if curtain else (.20 if toggle else 0.))
			var s_score := alignment - .106*distance + bonus
			# When the reticle is on a small object, choose the actual
			# aim vector rather than the nearest broad desk/bed volume.
			if alignment>=.985:
				s_score = 2.+alignment
			if s_score > score and _can_see(s,point):
				score = s_score
				best = str(id)
	return best

func _available(item:String) -> bool:
	var kitchen:Node = _station.get("_owner")
	if not is_instance_valid(kitchen):
		return false
	return not kitchen.has_method("apt_available") or bool(kitchen.apt_available(item))

func notice(text:String, seconds:float=2.2) -> void:
	_notice = text
	_notice_time = seconds

## Narrow hooks for interactive fittings, e.g. the folding bathroom door.
func sound_effect(id:String,where:Vector3,gain:float=0.,pitch:float=1.) -> void:
	_foley.cue(id,where,gain,pitch)

## Input-independent action entry, also used to record the native tour.
func perform(action:String) -> bool:
	if _overlay_active:
		return _request_return(action)
	if mode == "busy":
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
		_set_phase("stand",DeskMotion.STAND_SECONDS if _station.id == "desk" else BedMotion.RISE_SECONDS)
		acted.emit(action)
		return true
	if mode == "fridge" and action in ["garage","flash","ultra","close"]:
		if action != "close" and not _available(action):
			notice("Этого напитка больше нет")
			return false
		return _start_kitchen(action)
	if mode != "walk" or not _stations.has(action):
		return false
	var entry:Dictionary = station(action)
	if not _within_reach(entry):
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
	_route_speed = 1.31
	_arrived = false
	_set_mode("busy")
	_set_phase("approach")
	acted.emit(action)
	return true

func _toggle_fitting(entry:Dictionary) -> bool:
	var owner_node:Node = entry._owner
	if not is_instance_valid(owner_node) or not owner_node.has_method("apt_interact"):
		return false
	var accepted:Variant
	if entry._multiple:
		accepted = owner_node.apt_interact(self,entry.id)
	else:
		accepted = owner_node.apt_interact(self)
	_collect_stations()
	if accepted is bool:
		return accepted
	if entry.id=="bath_fold":
		# Older folding panels return void, even when safely blocked.
		return _stations.get(entry.id,{}).get("target")==null or _stations[entry.id].target!=entry.target
	return true

func _begin_reach(entry:Dictionary) -> void:
	var home := global_position+Vector3.UP*Poses.STANDING_EYE
	var aim := Poses.direction(home,entry.target)
	var lens := Poses.STANDING_FOV
	if entry.id=="power_desk":
		_settle_seated_look()
		home = _station.eye
		aim = Poses.seated_view(_station)
		lens = Poses.DESK_FOV
		acted.emit("power_desk")
		# Do not route a turned-away seated head through the table.
		_manual_look = Vector3.ZERO
		_look_target = Vector3.INF
		_look_held = false
	# Keep the final fraction of arm swing while the last footfall settles.
	# _animate eases it into the authored grip rather than snapping it off.
	match entry.get("kind",""):
		"window": _gesture = WindowAction.new()
		"switch": _gesture = SwitchCue.new()
		"panel": _gesture = CaseAction.new()
		_: _gesture = Reach.new()
	_gesture.configure(entry,_eye,_angles,_fov,home,aim,lens)
	_actor.reach_action = _gesture
	_set_mode("busy")
	_set_phase(entry.id,_gesture.duration)

func _reach_view() -> void:
	if not _gesture.fired and _phase_clock>=_gesture.trigger:
		_gesture.fired = true
		_gesture.contact_start = _phase_clock
		if _toggle_fitting(_gesture.station):
			if phase == "power_desk":
				_foley.cue("power",_gesture.station.target)
		else:
			if _notice_time<=0.:
				notice("Сейчас недоступно")
			if _gesture is WindowAction or _gesture is CaseAction:
				_actor.reach_action = null
				_gesture = null
				_finish_walk()
				return
	if _gesture is CaseAction and _gesture.fired:
		var hinged:bool=_gesture.station.get("panel_profile","")=="premium_hinge"
		var sounds := (HINGE_OPEN if _gesture.opening else HINGE_CLOSE) if hinged else (CASE_OPEN if _gesture.opening else CASE_CLOSE)
		if _sound_index < sounds.size() and _phase_clock-_gesture.contact_start>=float(sounds[_sound_index][0]):
			var sound:Array = sounds[_sound_index]
			var origin:Vector3 = _gesture.pose.panel if sound[1] in ["case_clip","panel_lay","hinge"] else _gesture.pose.center
			_foley.cue(sound[1],origin,float(sound[2]))
			_sound_index+=1
	_gesture.sample(_phase_clock)
	_eye = _gesture.eye
	_angles = _gesture.angles
	_fov = _gesture.fov
	if _phase_clock < _phase_length:
		return
	if _gesture is CaseAction and _gesture.opening:
		_collect_stations()
		_station = station("case_desk")
		_finish_seated("case")
		return
	var seated := phase=="power_desk"
	_gesture = null
	_actor.reach_action = null
	_collect_stations()
	if seated:
		_finish_seated("desk")
	else:
		_finish_walk()

func _begin_lamp() -> void:
	_settle_seated_look()
	_release_devices()
	_lamp_entry = station("light_desk")
	_lamp_eye = _eye
	_lamp_angles = _angles
	_align_elapsed = 0.
	_align_duration = 0.
	if _manual_look.length()>.32:
		_align_from = _angles
		_align_to = _angles-_manual_look
		_align_duration = .12+.53*_manual_look.length()
		_lamp_angles = _align_to
		_manual_look = Vector3.ZERO
		_look_target = Vector3.INF
		_look_held = false
	_lamp_fov = _fov
	_lamp_pressed = false
	_actor.lamp_target = _lamp_entry.target
	_set_mode("busy")
	_set_phase("switch_lamp",1.61)

func _lamp_view(t:float) -> void:
	_actor.lamp_clock = t
	var amount := Poses.span(.005,.407,t)-Poses.span(.59,.99,t)
	var look := Poses.span(0.,.369,t)-Poses.span(.631,.999,t)
	_eye = _lamp_eye+Fixture.read(_lamp_entry).basis*Vector3(-.145,-.057,.126)*amount
	var angle := Poses.direction(_eye,_lamp_entry.target)+Vector3(.038,0.,-.048)
	_angles = Poses.blend_angles(_lamp_angles,angle,look)
	_fov = _lamp_fov-1.1*amount
	if t>=.483 and not _lamp_pressed:
		_lamp_pressed = true
		_toggle_fitting(_lamp_entry)
	if t>=1.:
		_actor.lamp_clock = 0.
		_lamp_entry.clear()
		_set_phase("")
		_set_mode("desk")
		if _resume_after_lamp:
			_resume_after_lamp = false
			if pc_state()=="on":
				_set_working(true)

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

func _reset_motion() -> void:
	_align_elapsed = 0.
	_align_duration = 0.
	_goal = Vector3.INF
	_goal_facing = Vector3.INF
	_waypoints.clear()
	_arrived = true
	_route_blocked = 0.
	_turn_rate = Vector3.ZERO
	_look_target = Vector3.INF
	_look_held = false
	_walk_velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	_manual_look = Vector3.ZERO
	_settle_seated_look()
	_hover = ""

func _prepare_track(leaving:bool) -> void:
	# A player may be looking back over their shoulder when pressing E.
	# Let the head reorient first instead of turning 150° in the first few
	# chair/mattress keyframes. This does not bypass the approach capsule.
	_align_elapsed = 0.
	_align_duration = 0.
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

func _finish_seated(next:String) -> void:
	_manual_look = Vector3.ZERO
	_settle_seated_look()
	_speed_weight = 0.
	_track.clear()
	_set_phase("")
	_set_mode(next)

func _finish_walk() -> void:
	_speed_weight = 0.
	_work_weight = 0.
	_taps = Vector4.ZERO
	_mouse_press = 0.
	_work_clock = 0.
	_walk_velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	_station.clear()
	_track.clear()
	_set_phase("")
	_set_mode("walk")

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
	if _align_elapsed < _align_duration:
		_align_elapsed = minf(_align_elapsed+delta,_align_duration)
		var aim := Poses.calm(_align_elapsed/_align_duration)
		_angles = Poses.blend_angles(_align_from,_align_to,aim)
		return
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
		"sit": _finish_seated("desk")
		"lie": _finish_seated("bed")
		"reach":
			if not _start_kitchen("open"):
				_track = Poses.track(_station,true,_eye,_angles,_fov)
				_set_phase("retreat",.57)
				notice("Не удалось открыть дверцу")
		"open","garage","flash","ultra":
			if _carry_active:
				_release_carry()
			else:
				_finish_seated("fridge")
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
		_angles = Poses.direction(_eye,_station.focus)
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
	var seated_eye:Vector3 = _station.eye+Vector3.UP*breath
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

func _mouse_depth() -> float:
	return clampf((_mouse_press-MOUSE_TOUCH)/(1.-MOUSE_TOUCH),0.,1.)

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
	camera.global_transform = Transform3D(Basis.from_euler(_angles),_eye)
	camera.fov = _fov

func _draw_player() -> void:
	var progress := clampf(_phase_clock/maxf(.001,_phase_length),0.,1.)
	_actor.movement = _walk_velocity
	_actor.eye_position = _eye
	# After first contact only the hinged flap's 1.4 mm travel remains.
	var click := minf(_mouse_press,MOUSE_TOUCH)+.289*_mouse_depth()
	var stance := "walk" if _carry_active else mode
	_actor.apply_pose("desk" if phase in ["switch_lamp","power_desk","withdraw"] else stance,phase,progress,_station,global_position,_angles,_clock,_work_weight,_work_clock,_gait,_speed_weight,_taps,click)
	if _footfall.x!=0.:
		_foley.step(_actor.contact_foot(_footfall.x),_footfall.y,_footfall.x)
		_footfall = Vector2.ZERO

func _show_controls() -> void:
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
			if _available("garage"):
				row.append(["1","Garage"])
			if _available("flash"):
				row.append(["2","Flash Ultra Energy · синий"])
			if _available("ultra"):
				row.append(["3","Flash Up Ultra · чёрно-золотой"])
			if row.is_empty() and note.is_empty():
				note = "На полке больше нет напитков"
			row.append(["E","Закрыть"])
		"walk":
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

func _clear_leg(from:Vector3,to:Vector3) -> bool:
	if from.distance_squared_to(to) < .00004:
		return true
	return not test_move(Transform3D(global_basis,from),to-from,null,.004)

## Test only on an interaction request, never each frame. Direct travel is
## preferred; a short lateral step avoids the back of the desk chair. No
## path is accepted unless every leg fits a full capsule without teleporting.
func _find_path(destination:Vector3) -> Array[Vector3]:
	var origin := global_position
	var dest := Vector3(destination.x,origin.y,destination.z)
	var route:Array[Vector3] = []
	if _clear_leg(origin,dest):
		route.append(dest)
		return route
	var candidates := PackedVector3Array([Vector3(origin.x,origin.y,dest.z),Vector3(dest.x,origin.y,origin.z)])
	var normal := (dest-origin).normalized().cross(Vector3.UP)
	for offset in [.26,.48,.69,.88]:
		for side in [-1.,1.]:
			var shift := normal*float(offset)*float(side)
			candidates.append(origin.lerp(dest,.48)+shift)
			candidates.append(origin.lerp(dest,.79)+shift)
	var best := origin.distance_to(dest)+1.4
	for corner in candidates:
		var length := origin.distance_to(corner)+corner.distance_to(dest)
		if length < best and _clear_leg(origin,corner) and _clear_leg(corner,dest):
			route.assign([corner,dest])
			best = length
	if not route.is_empty():
		return route
	return _around_corner(origin,dest)

## A player may be wedged between the desk, radiator and angled seat.
## In this narrow case one diagonal step is not enough. Back the capsule
## out of the pocket first, then side-step round the obstruction. This
## bounded search is used only when an explicit E action had no simple path.
func _around_corner(origin:Vector3,dest:Vector3) -> Array[Vector3]:
	var route:Array[Vector3] = []
	var delta := dest-origin
	var longitudinal := Vector3.RIGHT if absf(delta.x)>absf(delta.z) else Vector3.BACK
	longitudinal *= signf(delta.dot(longitudinal))
	var lateral := longitudinal.cross(Vector3.UP)
	var best := delta.length()+2.1
	for sign_side:float in [-1.,1.]:
		for margin:float in [1.50,2.18,3.12]:
			var end_turn := dest+lateral*sign_side*margin*BODY_RADIUS
			if not _clear_leg(end_turn,dest):
				continue
			for back:float in [0.,.63,1.04]:
				var retreat := origin-longitudinal*back*BODY_RADIUS
				var side_turn := retreat+lateral*(end_turn-retreat).dot(lateral)
				var length := origin.distance_to(retreat)+retreat.distance_to(side_turn)+side_turn.distance_to(end_turn)+end_turn.distance_to(dest)
				if length>=best:
					continue
				if not _clear_leg(origin,retreat) or not _clear_leg(retreat,side_turn) or not _clear_leg(side_turn,end_turn):
					continue
				best = length
				route.clear()
				if back>0.:
					route.append(retreat)
				route.append(side_turn)
				route.append(end_turn)
				route.append(dest)
	return route

func _held(i:int) -> bool:
	return Input.is_physical_key_pressed(KEYCAPS[i]) or Input.is_key_pressed(ARROWS[i])

func _walk_axis(i:int) -> float:
	var held := _held(i)
	var mask := 1<<i
	if (_held_return_axes & mask) != 0:
		if not held:
			_held_return_axes &= ~mask
		return 0.
	return float(held)

func _movement_input() -> Vector3:
	if _driven or not _apartment_input_owned or _overlay_active or _focus_lost:
		return Vector3.ZERO
	var x := _walk_axis(3)-_walk_axis(1)
	var z := _walk_axis(2)-_walk_axis(0)
	# A SubViewport may miss the first key event while the browser releases
	# focus. Poll fresh axes here, keeping the held-key guard from the handoff.
	if not _mouse_lock:
		if mode!="walk" or (x==0. and z==0.):return Vector3.ZERO
		_capture_after_return(false,true)
	var speed := WALK_SPEED
	if Input.is_key_pressed(KEY_SHIFT):
		speed = 2.26
	if Input.is_key_pressed(KEY_CTRL):
		speed = .77
	return Basis(Vector3.UP,_angles.y) * Vector3(x,0.,z).normalized() * speed

func _walk(delta:float) -> void:
	if _goal != Vector3.INF:
		_route(delta)
	else:
		_move(_movement_input(),delta)
	_step_view(delta)

func _move(desired:Vector3,delta:float) -> void:
	var start := global_position
	var accel := 10.1 if desired.length_squared() > .001 else 13.2
	velocity = _walk_velocity.move_toward(desired,delta*accel)
	if velocity.length_squared() > .000001:
		move_and_slide()
	var travelled := global_position-start
	_walk_velocity = travelled/maxf(delta,.000001)
	_walk_velocity.y = 0.
	var before := floori(_gait/PI)
	_gait += PI*travelled.length()/FOOT_STEP
	var after := floori(_gait/PI)
	if after != before and _walk_velocity.length() > .24:
		var side := 1. if after%2==0 else -1.
		_footfall = Vector2(side,_walk_velocity.length())

func _step_view(delta:float) -> void:
	_speed_weight = lerpf(_speed_weight,clampf(_walk_velocity.length()/WALK_SPEED,0.,1.24),1.-exp(-delta*11.))
	var stride := sin(_gait)*_speed_weight
	var rise := sin(2.*_gait-.77)*_speed_weight
	var side := Basis(Vector3.UP,_angles.y).x
	var breath := sin(_clock*1.52)*.00265*(1.-minf(1.,_speed_weight))
	_eye = global_position + Vector3.UP*(Poses.STANDING_EYE+.011*rise+breath) + side*.013*stride
	if _look_target != Vector3.INF:
		_drive_look(delta,Vector3.ZERO)
	elif _goal != Vector3.INF and not _look_held:
		var aim := _goal_facing
		if aim == Vector3.INF:
			aim = _goal + Vector3.UP*(_eye.y-.022)
		var desired := Poses.direction(_eye,aim)
		desired.x = clampf(desired.x,-.77,.56)
		# Bounded head acceleration, even when two route legs turn sharply.
		var gap := Vector3(desired.x-_angles.x,wrapf(desired.y-_angles.y,-PI,PI),0.)
		var target_rate := (gap*5.1).limit_length(2.56)
		_turn_rate = _turn_rate.move_toward(target_rate,delta*10.4)
		_angles += (_turn_rate*delta).limit_length(gap.length())
	else:
		_turn_rate = Vector3.ZERO
	_angles.z = -.0064*stride
	_fov = Poses.STANDING_FOV

func _drive_look(delta:float,local_base:Vector3) -> void:
	_look_clock = minf(_look_duration,_look_clock+delta)
	var desired := Poses.direction(_eye,_look_target)
	if mode in ["desk","bed","case"]:
		desired = local_base+_rest_limit(Vector3(desired.x-local_base.x,wrapf(desired.y-local_base.y,-PI,PI),0.))
	else:
		desired = _limit_walk(desired)
	_angles = Poses.blend_angles(_look_origin,desired,Poses.calm(_look_clock/maxf(.001,_look_duration)))
	if _look_clock >= _look_duration:
		_look_target = Vector3.INF
		_look_held = true

func _route(delta:float) -> void:
	var diff := _goal-global_position
	diff.y = 0.
	var distance := diff.length()
	if distance < GOAL_TOLERANCE:
		if _waypoints.is_empty():
			_goal = Vector3.INF
			_walk_velocity = Vector3.ZERO
			velocity = Vector3.ZERO
			_arrived = true
			route_ended.emit(true)
			return
		_goal = _waypoints.pop_front()
		diff = _goal-global_position
		distance = diff.length()
		_walk_velocity = Vector3.ZERO
	var speed := minf(_route_speed,sqrt(maxf(0.,2.*7.5*distance)))
	var desired := diff.normalized()*minf(speed,distance/maxf(delta,.001))
	if distance < GOAL_TOLERANCE + _walk_velocity.length()*delta:
		_walk_velocity = desired
	_move(desired,delta)
	var closing := _walk_velocity.dot(diff.normalized())
	if closing < .035 and distance > GOAL_TOLERANCE:
		_route_blocked += delta
	else:
		_route_blocked = 0.
	if _route_blocked > .65:
		_reset_motion()
		_arrived = false
		notice("Проход занят. Подойди с другой стороны")
		route_ended.emit(false)

## Optional choreography. No alternate physics or replacement camera.
func director_mode(enabled:bool,show_ui:bool=false) -> void:
	_driven = enabled
	_show_ui = show_ui if enabled else true
	if _hud:
		_hud.visible = _show_ui
	if enabled:
		if _mouse_lock:
			_release_mouse()
		_request = ""
	elif DisplayServer.get_name() != "headless":
		_mouse_lock = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func go_to(point:Vector3,look:Vector3=Vector3.INF,speed:float=1.35) -> bool:
	if mode != "walk" or not point.is_finite():
		return false
	_goal = Vector3(point.x,global_position.y,point.z)
	_goal_facing = look
	_route_speed = clampf(speed,.18,2.26)
	_waypoints.clear()
	_arrived = false
	_route_blocked = 0.
	_look_held = false
	return true

func at_goal() -> bool:
	return _arrived and _goal == Vector3.INF

func look_at_smooth(point:Vector3,duration:float=.95) -> bool:
	if _overlay_active or working or not point.is_finite() or mode not in ["walk","desk","bed","case"]:
		return false
	_settle_seated_look()
	_look_origin = _angles
	_look_target = point
	_look_clock = 0.
	_look_duration = maxf(.001,duration)
	_look_held = false
	return true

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
