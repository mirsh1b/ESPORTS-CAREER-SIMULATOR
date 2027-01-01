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

func _release_mouse() -> void:
	_request = ""
	_mouse_lock = false
	_guard_held_keys()
	_wait_initial_click_release = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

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

# Same collision mask, actor exclusion and synchronously evaluated ray.
# Reuse this per-player query across the 60 Hz reticle scan and interactions.
var _station_visibility_query:PhysicsRayQueryParameters3D

func _can_see(entry:Dictionary,destination:Vector3=Vector3.INF) -> bool:
	if destination == Vector3.INF:
		destination = entry.target
	if _station_visibility_query==null:
		_station_visibility_query=PhysicsRayQueryParameters3D.create(_eye,destination,1,[get_rid()])
	else:
		_station_visibility_query.from=_eye
		_station_visibility_query.to=destination
	var hit := get_world_3d().direct_space_state.intersect_ray(_station_visibility_query)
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
		var radius:=float(s.get("radius",1.75))
		var radius_squared:=(radius+.0001)*(radius+.0001)
		var bonus := .026 if precise else (.012 if curtain else (.20 if toggle else 0.))
		for point:Vector3 in s._aim:
			var diff := point - _eye
			# Reject distant points without sqrt. The extra margin preserves
			# the original floating-point threshold at the exact boundary.
			if diff.length_squared()>radius_squared:continue
			var distance := diff.length()
			if distance > radius or distance < .001:
				continue
			var alignment := forward.dot(diff/distance)
			var flat_dot := 1.
			# Tight controls require >.936 alignment; the final .88 test
			# can never reject them. Only drapes and broad targets need XZ.
			if curtain or not toggle:
				flat_dot=flat_forward.dot(Vector2(diff.x,diff.z).normalized())
			# Narrow picks at the actual drape edges or pull chain. Never
			# materialise an interaction over the entire window wall.
			if precise:
				var minimum:=.984 if kind=="window" else (.994 if s.get("panel_profile","")=="premium_hinge" else .988)
				if alignment < minimum:
					continue
			elif id=="rgb_desk":
				# The remote and lamp switch share a narrow corner of the desk.
				if alignment<.996:continue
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

func _mouse_depth() -> float:
	return clampf((_mouse_press-MOUSE_TOUCH)/(1.-MOUSE_TOUCH),0.,1.)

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
