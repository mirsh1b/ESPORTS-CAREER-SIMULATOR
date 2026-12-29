extends CanvasLayer
var hosted_mode := false
## Hand-off between the seat and the standalone 2D desktop. The apartment
## is retained, not destructively freed/reloaded. Only this dedicated view
## and its own World3D are gated. No SceneTree.pause or engine-wide throttle.
const Desktop = preload("res://apartment_preview/shell/desktop.gd")
const HISTORY := 48
var phase := "room"
var events: Array[Dictionary] = []
var suspended := false
var desktop: Desktop
var _branches: Array[Node] = []
var _bodies: Array[CollisionObject3D] = []
var _speakers: Array[Node] = []
var _mirrors: Array[SubViewport] = []
var _saved: Array[Array] = []
var _space := RID()
var _map := RID()
var _space_active := false
var _map_active := false
var _was_2d := false
var _weight := .0
var _fade: Tween
var _turn := 0

@onready var _apartment:Node3D=get_parent()
@onready var _player:Node=get_node("../Player")
@onready var _room:Node=get_node("../Room")
@onready var _view:Viewport=get_viewport()

func _ready() -> void:
	layer=55
	visible=false
	desktop=Desktop.new()
	desktop.name="Desktop"
	desktop.hosted_transition=hosted_mode
	add_child(desktop)
	var desk_entry:Dictionary=_player.call("station","desk")
	var source:=desk_entry.get("_owner",_room) as Node
	if is_instance_valid(source) and source.has_method("get_desktop_texture"):
		desktop.attach(source.call("get_desktop_texture"))
	elif not hosted_mode:
		desktop.attach(_room.call("get_desktop_texture"))
	else:
		desktop.attach(null)
	if is_instance_valid(source) and source.has_method("get_monitor_anchor"):
		var metric:Dictionary=source.call("get_monitor_anchor")
		var aperture:Vector2=metric.get("size",Vector2(.337,.2696))
		if aperture.x>.05 and aperture.y>.035:desktop.glass_aspect=aperture.aspect()
	desktop.return_requested.connect(_return)

func _collect() -> void:
	# Some batch builders retire their empty bodies on the first idle frame.
	# Snapshot live nodes on hand-off, not stale constructor references.
	_branches.clear()
	_speakers.clear()
	_bodies.clear()
	_mirrors.clear()
	for label in ["Shell","Room","Kitchen","Lighting"]:
		_branches.append(_apartment.get_node(label))
	if hosted_mode:
		_branches.append(_player)
	else:
		for child:Node in _player.get_children():
			if child.name in ["Body","Sound"]:
				_branches.append(child)
	for n:Node in _apartment.find_children("*","CollisionObject3D",true,false):
		_bodies.append(n)
	for type in ["AudioStreamPlayer3D","AudioStreamPlayer2D","AudioStreamPlayer"]:
		_speakers.append_array(_apartment.find_children("*",type,true,false))
	for surface:Node in _apartment.find_children("*","SubViewport",true,false):
		_mirrors.append(surface)

func _stash(node:Node,key:StringName,value:Variant) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion(): return
	_saved.append([node.get_instance_id(),key,node.get(key)])
	node.set(key,value)

func _mark(id:String) -> void:
	if events.size()>=HISTORY: events.pop_front()
	events.append({"event":id,"us":Time.get_ticks_usec(),"physics":Engine.get_physics_frames(),
		"frame":Engine.get_process_frames(),"turn":_turn,"source":DisplayServer.get_name()})

func _return() -> void:
	if phase=="asleep":
		_player.call("perform","work")

func _indicator(active:bool) -> void:
	var desk:Dictionary=_player.call("station","desk")
	var source:=desk.get("_owner",_room) as Node
	if is_instance_valid(source) and source.has_method("set_monitor_overlay"):
		source.call("set_monitor_overlay",active)

# The career has its own full-screen UI. Reuse the world suspension without
# the standalone desktop's camera move, cover tween or warm-up frames.
func suspend_for_career() -> void:
	if not hosted_mode or phase!="room":return
	phase="covering"
	_suspend()

func resume_from_career() -> void:
	if not hosted_mode or phase!="asleep":return
	_resume()
	phase="room"

func enter_work() -> bool:
	if phase!="room" or not is_instance_valid(_player): return false
	if not _player.get("working") or not _player.call("work_view_settled"): return false
	if _player.call("pc_state")!="on": return false
	_turn+=1
	phase="covering"
	_mark("overlay_enter")
	_indicator(true)
	desktop.dismiss()
	_cover(.0)
	visible=true
	_fade=create_tween()
	_fade.tween_method(_cover,.0,1.,.207)
	_fade.tween_callback(_opaque)
	return true

func _cover(amount:float) -> void:
	_weight=amount
	desktop.cover(amount)

func is_opaque_cover() -> bool:
	return visible and _weight>=.99999

func _opaque() -> void:
	if phase!="covering": return
	_cover(1.)
	_mark("overlay_opaque")
	# Do not hide a single 3D frame before the overlying screen is complete.
	# In headless mode no pixels are presented; exercise only the lifecycle.
	if DisplayServer.get_name()=="headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if is_inside_tree() and phase=="covering":
		_suspend.call_deferred()

func _suspend() -> void:
	if phase!="covering" or suspended: return
	_collect()
	suspended=true
	# Disable only this prototype's own 3D World. Never suspend global servers,
	# other windows or an unrelated world if the scene is inspected elsewhere.
	var world:=_apartment.get_world_3d()
	var dedicated:=_apartment.get_parent()==_view
	if dedicated:
		for n:Node in _view.get_children():
			if n!=_apartment and n is Node3D:
				dedicated=false
				break
	_space=world.space if dedicated else RID()
	_map=world.navigation_map if dedicated and not NavigationServer3D.get_maps().is_empty() else RID()
	_space_active=_space.is_valid() and PhysicsServer3D.space_is_active(_space)
	_map_active=_map.is_valid() and NavigationServer3D.map_is_active(_map)
	if _space_active: PhysicsServer3D.space_set_active(_space,false)
	if _map_active: NavigationServer3D.map_set_active(_map,false)
	_was_2d=_view.disable_3d
	if dedicated: _view.disable_3d=true
	for v:SubViewport in _mirrors:
		_stash(v,&"render_target_update_mode",SubViewport.UPDATE_DISABLED)
	for speaker:Node in _speakers:
		_stash(speaker,&"stream_paused",true)
	# The bodies stay registered in an inactive space: no broad-phase rebuild
	# or dynamic collider reshuffle on either side of the hand-off.
	for body:CollisionObject3D in _bodies:
		_stash(body,&"disable_mode",CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE)
	for branch:Node in _branches:
		_stash(branch,&"process_mode",Node.PROCESS_MODE_DISABLED)
	phase="asleep"
	_mark("world_suspended")

func leave_work() -> bool:
	if phase!="asleep" and phase!="covering": return false
	phase="waking"
	_mark("return_requested")
	if _fade and _fade.is_valid(): _fade.kill()
	# The request may originate from a physics tick. Wake after its flush.
	_wake.call_deferred()
	return true

func _resume() -> void:
	if not suspended: return
	# Entries are self-contained; a transient speaker or body may retire
	# while the cover is up. Restore only survivors, in reverse order.
	for i in range(_saved.size()-1,-1,-1):
		var entry:=_saved[i]
		var node:=instance_from_id(entry[0]) as Node
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.set(entry[1],entry[2])
	if _space_active: PhysicsServer3D.space_set_active(_space,true)
	if _map_active: NavigationServer3D.map_set_active(_map,true)
	if is_instance_valid(_view): _view.disable_3d=_was_2d
	_saved.clear()
	_branches.clear()
	_bodies.clear()
	_speakers.clear()
	_mirrors.clear()
	suspended=false

func _wake() -> void:
	if not is_inside_tree() or phase!="waking": return
	_resume()
	if is_instance_valid(_player) and _player.has_method("reframe_parked_monitor"):
		_player.call("reframe_parked_monitor")
	_mark("world_resumed")
	# The same actor and camera hold their exact last pose until two completed
	# renders behind the cover. Headless checks use a separate event barrier.
	for i in 2:
		if DisplayServer.get_name()=="headless":
			await get_tree().process_frame
		else:
			await RenderingServer.frame_post_draw
		if not is_inside_tree() or phase!="waking": return
	_mark("world_frame_ready")
	phase="uncovering"
	if is_instance_valid(_player): _player.call("exit_work")
	_fade=create_tween()
	_fade.tween_method(_cover,_weight,.0,.163*_weight+.01)
	_fade.tween_callback(_finish)

func _finish() -> void:
	visible=false
	desktop.dismiss()
	_indicator(false)
	phase="room"
	_mark("overlay_revealed")

func _exit_tree() -> void:
	if _fade and _fade.is_valid(): _fade.kill()
	_resume()
	if phase!="room" and is_instance_valid(_apartment) and not _apartment.is_queued_for_deletion():
		_indicator(false)
		if is_instance_valid(_player) and _player.is_inside_tree() and not _player.is_queued_for_deletion():
			_player.call("exit_work")
