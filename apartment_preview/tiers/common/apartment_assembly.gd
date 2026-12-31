extends RefCounted
const Spec:=preload("res://apartment_preview/tiers/spec.gd")
const Initial:=preload("res://apartment_preview/main.tscn")
const Street:=preload("res://apartment_preview/streets/common/street.gd")
const StarterDoor:=preload("res://apartment_preview/tiers/common/door.gd")
const NativePlayer:=preload("res://apartment_preview/player/player.gd")
const NativeWork:=preload("res://apartment_preview/shell/work.gd")
const Fittings:=preload("res://apartment_preview/tiers/common/window_mount.gd")
const RoomFit:=preload("res://apartment_preview/tiers/common/room_adapter.gd")
const KitchenFit:=preload("res://apartment_preview/tiers/common/kitchen_adapter.gd")
const Fold:=preload("res://apartment_preview/shell/fold.gd")
const Palette:=preload("res://apartment_preview/shell/palette.gd")

static func _script(path:String) -> Script:
	if not ResourceLoader.exists(path,"Script"):return null
	var script:=ResourceLoader.load(path,"Script") as Script
	return script if script!=null and script.can_instantiate() else null

static func _raw(path:String, id:StringName) -> Script:
	return _script("res://apartment_preview/tiers/%s/%s.gd"%[id,path])

static func is_ready(id:StringName) -> bool:
	if not Spec.valid(id):return false
	if id==Spec.STARTER:return true
	if _raw("shell",id)==null or _raw("light",id)==null:return false
	if id==Spec.HIGH:
		return _raw("pc/station",id)!=null and _raw("high_kitchen",id)!=null and _raw("bed_art",id)!=null
	return (_raw("workstation",id)!=null and _raw("interior",id)!=null
		and _raw("galley_style",id)!=null and _raw("dining_style",id)!=null)

static func _make(script:Script,name_path:String) -> Node:
	var n:Node=script.new()
	n.name=name_path
	return n

static func create(id:StringName) -> Node3D:
	if not is_ready(id):return null
	var rules:=Spec.get_spec(id)
	var result:Node3D
	if id==Spec.STARTER:
		result=Initial.instantiate()
	else:
		result=Node3D.new()
		result.name="Apartment"
		var shell:=_make(_raw("shell",id),"Shell") as Node3D
		shell.set_meta("tier_spec",rules)
		result.add_child(shell)
		# The owner may supply independently designed frames and vents. The
		# common assembly only mounts fittings in deliberately unfilled bays.
		var fittings:=Fittings.new()
		fittings.name="SharedWindowMount"
		fittings.rules=rules
		result.add_child(fittings)
		if id==Spec.MIDDLE:
			var door:=Fold.new()
			door.name="BathFold"
			door.finishes=Palette.make()
			door.position=Vector3(float(rules.links.hall_bath.at)-Fold.X,0.,
				float(rules.links.hall_bath.from)+.041-Fold.Z)
			# Child ready runs before Shell; no Shell module also owns it in
			# this room. It shares the original moving-geometry safety guard.
			shell.add_child(door)
		var room:=RoomFit.new()
		room.name="Room"
		room.tier_id=id
		result.add_child(room)
		var variant:=KitchenFit if id!=Spec.HIGH else _raw("high_kitchen",id)
		var kitchen:=_make(variant,"Kitchen")
		kitchen.set("tier_id",id)
		result.add_child(kitchen)
		var lighting:=_make(_raw("light",id),"Lighting")
		lighting.set_meta("tier_spec",rules)
		result.add_child(lighting)
		result.add_child(_make(NativePlayer,"Player"))
		result.add_child(_make(NativeWork,"Work"))
	var chooser:=StarterDoor.new()
	chooser.name="TierDoor"
	chooser.rules=rules
	result.add_child(chooser)
	# Player collects its group once in _ready; the passive door must
	# already be registered in the same world on that first frame.
	result.move_child(chooser,result.get_node("Player").get_index())
	result.set_meta("tier_id",id)
	result.set_meta("tier_spec",rules)
	return result

static func mount(parent:Node,room:Node3D) -> void:
	var pending:=Street.prepare(room.get_meta("tier_id"))
	parent.add_child(room)
	# Consume every request even when a tier skips an optional street asset.
	for path in pending: ResourceLoader.load_threaded_get(path)

static func stations(n:Node3D) -> Array[Node]:
	var matched:Array[Node]=[]
	for e:Node in n.get_tree().get_nodes_in_group("apt_station"):
		if n.is_ancestor_of(e):matched.append(e)
	return matched

static func snapshot(n:Node3D) -> Dictionary:
	var states:Dictionary={}
	for label:String in ["Room","Kitchen","Lighting"]:
		var branch:=n.get_node_or_null(label)
		if is_instance_valid(branch) and branch.has_method("get_tier_snapshot"):
			states[label]=branch.call("get_tier_snapshot")
	for fixture:Node in stations(n):
		if not fixture.has_method("get_apt_station") or not fixture.has_method("restore_stop"):continue
		var metadata:Dictionary=fixture.call("get_apt_station")
		var id:String=metadata.get("id","")
		if id.begins_with("window_"):
			states[id]=bool(metadata.get("open",false))
		elif id=="rgb_desk":
			states[id]=metadata.enabled
		elif id=="bath_fold":
			states[id]=bool(fixture.get("closed"))
	return states

static func restore(n:Node3D,states:Dictionary) -> void:
	if states.is_empty():return
	for label:String in ["Room","Kitchen","Lighting"]:
		var branch:=n.get_node_or_null(label)
		if states.has(label) and is_instance_valid(branch) and branch.has_method("restore_tier_snapshot"):
			branch.call("restore_tier_snapshot",states[label])
	for fixture:Node in stations(n):
		if not fixture.has_method("get_apt_station") or not fixture.has_method("restore_stop"):continue
		var metadata:Dictionary=fixture.call("get_apt_station")
		var id:String=metadata.get("id","")
		if states.has(id):fixture.call("restore_stop",states[id])
	var actor:=n.get_node_or_null("Player")
	if is_instance_valid(actor) and actor.has_method("_collect_stations"):actor.call("_collect_stations")
