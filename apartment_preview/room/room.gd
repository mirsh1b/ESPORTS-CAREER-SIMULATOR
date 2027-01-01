extends Node3D

## The modest first apartment. The body positions below share one coordinate
## contract with the player. No references to the career scene or game saves.
const Palette := preload("res://apartment_preview/room/surfaces.gd")
const Desk := preload("res://apartment_preview/room/desk.gd")
const CaseMotion := preload("res://apartment_preview/room/case_motion.gd")
const Computer := preload("res://apartment_preview/room/old_pc.gd")
const Textiles := preload("res://apartment_preview/room/textiles.gd")
const Storage := preload("res://apartment_preview/room/storage.gd")
const Dressing := preload("res://apartment_preview/room/decor.gd")
const Bed := preload("res://apartment_preview/room/bed.gd")
const Chair := preload("res://apartment_preview/room/chair.gd")
const Belongings := preload("res://apartment_preview/room/belongings.gd")

const Store=preload("res://scripts/pc_store.gd")
var _premium:Node3D
var _mats := Palette.new()
var _desk := Desk.new()
var _bed := Bed.new()
var _case := CaseMotion.new()
var _pc := Computer.new()
var _window := Textiles.new()
var _chair: Node3D
var _chair_art := Chair.new()
var _seated := 0.0
var _lamp_on := true
const LAMP_BUTTON := Vector3(.254,.789,1.684)

func _finish_interior(id:StringName) -> void:
	add_child(preload("res://apartment_preview/modules/fixtures.gd").bed_wall(id))
	var details:=preload("res://apartment_preview/room/interior_details.gd").new()
	details.tier=id
	details.assemble(self,_mats,"InteriorDetails",4251)
	var vanity:=preload("res://apartment_preview/room/vanity.gd").new()
	vanity.tier=id
	vanity.assemble(self,_mats,"VanityDetails",4261)
	var dining:=preload("res://apartment_preview/room/breakfast_details.gd").new()
	dining.tier=id
	dining.assemble(self,_mats,"BreakfastDetails",4271)

func _mount_tower(frame:Transform3D,keep_furniture:bool) -> void:
	var station:=preload("res://apartment_preview/tiers/high/pc/station.gd").new()
	station.name="HighWorkstation"
	station.fixture_frame=frame
	if keep_furniture:station.fit_furniture(_desk,_chair_art)
	_premium=station
	add_child(station)

func _ready() -> void:
	_mats.prepare()
	if Store.has_pc(get_parent().get_meta("pc_setup",{})):
		_mount_tower(Transform3D.IDENTITY,true)
	else:_starter_desk()
	_furnish_room()

func _starter_desk() -> void:
	_desk.assemble(self,_mats,"WritingDesk",5014)
	_pc.fit(self,_desk)
	_case.fit(self,_desk)
	_chair = _chair_art.assemble(self,_mats,"OfficeChair",9917)
	set_seated_weight(_seated)

func _furnish_room() -> void:
	_bed.training_top=true
	_bed.assemble(self,_mats,"Bedding",2716)
	_window.assemble(self,_mats,"CurtainsAndCarpet",6173)
	Storage.new().assemble(self,_mats,"WallUnit",1481)
	Dressing.new().assemble(self,_mats,"WallDetails",9027)
	Belongings.new().assemble(self,_mats,"Belongings",5143)
	_finish_interior(&"starter")
	_mats.finish()
	add_to_group("apt_station")
	set_physics_process(false)

func _physics_process(delta: float) -> void:
	advance_curtain(delta)
	advance_pc(delta)
	advance_case(delta)
	if not _window.moving and not _pc.ticking() and not _case.moving and not (_case.opened and _pc.state!="off"):
		set_physics_process(false)

func advance_case(delta: float) -> void:
	_case.advance(delta,_pc.state!="off")

func get_case_pose(t: float) -> Dictionary:
	return _case.sample(t)

func get_case_state() -> Dictionary:
	return _case.state()

func get_case_center() -> Vector3:
	return _case.state().center

func set_monitor_overlay(active: bool) -> void:
	_pc.set_overlay(active)

func set_browser_texture(texture:Texture2D) -> void:
	_pc.set_browser_texture(texture)

func set_side_texture(texture:Texture2D) -> void:
	_pc.set_side_texture(texture)

func get_desktop_texture() -> Texture2D:
	return _mats.get_surface("display").albedo_texture

func get_monitor_anchor() -> Dictionary:
	if is_instance_valid(_premium):return _premium.call("get_monitor_anchor")
	if _desk.gear.has("monitor"):return Desk.Upgrades.anchor(self,_desk.gear.monitor)
	return {
		"center":to_global(Vector3(.252,1.002,1.075)), "size":Vector2(.337,.2696),
		"right":-global_basis.z, "up":global_basis.y, "normal":global_basis.x
	}

func set_pc_power(enabled: bool) -> void:
	_pc.power(enabled)
	if _pc.ticking(): set_physics_process(true)

func advance_pc(delta: float) -> void:
	if _pc.ticking(): _pc.advance(maxf(0.,delta))

func get_pc_state() -> String:
	return _pc.state

func set_pc_working(enabled: bool) -> void:
	_pc.set_working(enabled)

func advance_curtain(delta: float) -> void:
	if not _window.moving: return
	if _window.advance(delta):
		var lighting := get_parent().get_node_or_null("Lighting")
		if lighting and lighting.has_method("set_curtain"):
			lighting.call("set_curtain","room",_window.closure)

func is_curtain_moving() -> bool:
	return _window.moving

func get_curtain_fraction() -> float:
	return _window.closure

func get_apt_stations() -> Array:
	var units := [
		{
			"id":"desk", "radius":1.75,
			"approach":to_global(_chair_art.approach()),
			"eye":to_global(Vector3(.963,1.176,1.075)),
			"focus":get_monitor_anchor().center,
			"target":to_global(Vector3(.74,.79,1.08)),
			"mouse":to_global(Vector3(.565,.789,.773)),
			"keyboard":to_global(Vector3(.573,.789,1.259))
		},
		{
			"id":"bed", "radius":1.75,
			"approach":to_global(Vector3(1.665,0,4.40)),
			"eye":to_global(Vector3(.67,.805,4.905)),
			"focus":to_global(Vector3(.66,1.38,3.54)),
			"target":to_global(Vector3(1.12,.52,4.46))
		},
		{
			"id":"light_desk", "radius":1.25, "target":to_global(LAMP_BUTTON),
			"label":"Выключить настольную лампу" if _lamp_on else "Включить настольную лампу"
		},
		{
			"id":"power_desk", "radius":1.15, "target":to_global(Computer.BUTTON),
			"label":"Включить ПК" if _pc.state=="off" else "Выключить ПК",
			"state":_pc.state, "working":_pc.working
		}
	]
	if _window.level==2: units.insert(3,_window.station())
	if is_instance_valid(_premium):
		return units.filter(func(entry):return entry.id in ["bed","curtain_room"])
	units.insert(units.size()-1,_case.station())
	return units

func set_sconce(enabled: bool) -> void:
	# The bracket, other enamel and the desk lamp are on separate materials.
	_mats.get_surface("opal").emission_energy_multiplier = 1.15 if enabled else 0.

func set_seated_weight(value: float) -> void:
	_seated = clampf(value,0,1)
	if not is_instance_valid(_chair):
		return
	_chair_art.pose(_seated)

func set_bed_weight(weight: float) -> void:
	_bed.fabric.body(weight)

## Pelvis, back, hands, heels, then optional left/right thighs. Each world
## XZ pair carries compression depth in metres in its positive Y component.
func set_bed_pressures(points:PackedVector3Array) -> void:
	_bed.fabric.field.press(points)

func bed_surface_at(x:float,z:float) -> float:
	return _bed.fabric.field.surface(x,z)

func set_pillow_weight(weight: float) -> void:
	_bed.fabric.head(weight)

func set_typing_weight(value: float) -> void:
	_pc.activity(value)

func set_key_weights(weights: Vector4) -> void:
	_desk.set_key_weights(weights)

func set_mouse_shift(offset: Vector3) -> void:
	_desk.set_mouse_shift(offset)

func set_mouse_down(weight: float) -> void:
	_desk.set_mouse_down(weight)

func set_pointer_uv(uv: Vector2) -> void:
	_desk.set_pointer_uv(uv)

func apt_interact(player: Node, station_id: String) -> bool:
	if station_id == "case_desk":
		if not _case.toggle(): return false
		set_physics_process(true)
		return true
	if station_id == "power_desk":
		if not _pc.push_switch(): return false
		set_physics_process(true)
		return true
	if station_id == "curtain_room":
		if not _window.draw_pair(): return false
		set_physics_process(true)
		if is_instance_valid(player) and player.has_method("sound_effect"):
			player.call("sound_effect","curtain",to_global(Vector3(1.96,2.14,.28)))
		return true
	if station_id != "light_desk":
		return false
	_lamp_on = not _lamp_on
	_desk.set_lamp(_lamp_on)
	var lighting := get_parent().get_node_or_null("Lighting")
	if lighting and lighting.has_method("refresh_lighting"):
		lighting.call("refresh_lighting","room")
	var sounds := get_node_or_null("../Lighting/RoomTone")
	if sounds and sounds.has_method("switch_click"):
		sounds.call("switch_click",to_global(LAMP_BUTTON),_lamp_on)
	return true


func get_tier_snapshot() -> Dictionary:
	if is_instance_valid(_premium):
		var snapshot:Dictionary=_premium.call("get_tier_snapshot")
		snapshot.curtain=_window.closed
		return snapshot
	return {"curtain":_window.closed,"pc_on":_pc.state!="off","lamp":_lamp_on,"case":_case.opened}

func restore_tier_snapshot(data:Dictionary) -> void:
	if data.is_empty():return
	if _window.level==2:
		_window.closed=bool(data.get("curtain",false))
		_window.moving=true
		advance_curtain(20.)
	if is_instance_valid(_premium):
		_premium.call("restore_tier_snapshot",data)
		return
	_lamp_on=bool(data.get("lamp",true))
	_desk.set_lamp(_lamp_on)
	set_pc_power(bool(data.get("pc_on",false)))
	if _pc.ticking():advance_pc(20.)
	if bool(data.get("case",false))!=_case.opened:
		_case.toggle()
		advance_case(20.)
	if _case.opened and _pc.state!="off":set_physics_process(true)
