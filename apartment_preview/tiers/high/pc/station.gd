extends Node3D
## Standalone High workstation. Its rigid transform is the shared fixture
## frame; nothing here owns beds, ceilings, saves or simulation/game time.
const Desk := preload("res://apartment_preview/tiers/high/pc/desk.gd")
const Finish := preload("res://apartment_preview/tiers/high/pc/finish.gd")
const Chair := preload("res://apartment_preview/tiers/high/pc/chair.gd")
const Computer := preload("res://apartment_preview/room/old_pc.gd")
const OPEN_TIME := 1.65
const LIMIT := deg_to_rad(-72.)
const STAND := Vector3(1.34,0,1.80)
const SEAT := Vector3(.963,1.176,1.075)
const CASE_FEET := Vector3(1.465,0,.572)
const CASE_VIEW := Vector3(1.030,1.175,.972)
const CASE_FOCUS := Vector3(.506,1.058,.529)

@export var fixture_frame := Transform3D(Basis.IDENTITY,Vector3(.04,0.,-.10))
var _mats := Finish.new()
const BaseDesk:=preload("res://apartment_preview/room/desk.gd")
const BaseChair:=preload("res://apartment_preview/room/chair.gd")
var _desk:BaseDesk=Desk.new()
var _pc := Computer.new()
var _chair:BaseChair=Chair.new()
var _lamp_on := true
var _moving := false
var _opened := false
var _open_clock := 0.
var _spin := 0.
var _seat := 0.
var _angle := 0.

# Retain the apartment's own furniture when upgrading only the PC.
func fit_furniture(desk:BaseDesk,chair:BaseChair) -> void:
	_desk=desk
	_desk.top_case=true
	_chair=chair
	if _desk.has_method("monitor_anchor"):
		_mats=preload("res://apartment_preview/tiers/middle/workstation_materials.gd").new()

func _ready() -> void:
	global_transform=fixture_frame
	_mats.prepare()
	_desk.assemble(self,_mats,"StudioDesk",5014)
	_pc.fit(get_parent(),_desk)
	_chair.assemble(self,_mats,"StudioChair",9917)
	_chair.pose(_seat)
	_mats.finish()
	add_to_group("apt_station")
	set_physics_process(false)

func _physics_process(delta:float) -> void:
	advance_pc(delta)
	advance_case(delta)
	if not _moving and not _pc.ticking() and _spin<=.00001 and _pc.state=="off":
		set_physics_process(false)

func _anchor(point:Vector3) -> Vector3:
	return global_transform*point

func get_apt_stations() -> Array:
	var base := global_transform
	var grip:Vector3 = get_case_pose(_open_clock).right
	return [
		{
			"id":"desk","radius":1.75,"fixture_frame":base,
			"approach":_anchor(STAND),"eye":_anchor(SEAT),"focus":get_monitor_anchor().center,
			"target":_anchor(Vector3(.74,.79,1.08)),"mouse":_anchor(Vector3(.565,.789,.773)),
			"keyboard":_anchor(Vector3(.573,.789,1.259)),"brace":_anchor(Vector3(.700,.75517,1.470))
		},
		{
			"id":"case_desk","kind":"panel","panel_profile":"premium_hinge","fixture_frame":base,
			"radius":1.90,"target":_anchor(Vector3(.762,1.009,.619)),"targets":[grip],
			"approach":_anchor(CASE_FEET),"eye":_anchor(CASE_VIEW),"focus":_anchor(CASE_FOCUS), "fov":57.,
			"opened":_opened,"moving":_moving,"blocked":_moving,"duration":OPEN_TIME,
			"label":"Закрыть стеклянную панель" if _opened else "Открыть стеклянную панель"
		},
		{
			"id":"light_desk","radius":1.25,"target":_anchor(Desk.LAMP),"fixture_frame":base,
			"label":"Выключить настольную лампу" if _lamp_on else "Включить настольную лампу"
		},
		{
			"id":"power_desk","radius":1.42,"target":_anchor(_desk.tower.BUTTON),"fixture_frame":base,
			"power_profile":"tabletop","label":"Включить ПК" if _pc.state=="off" else "Выключить ПК",
			"state":_pc.state,"working":_pc.working
		}
	]

func get_monitor_anchor() -> Dictionary:
	if _desk.gear.has("monitor"):return Desk.Upgrades.anchor(self,_desk.gear.monitor)
	if _desk.has_method("monitor_anchor"):return _desk.call("monitor_anchor")
	if not _desk is Desk:
		return {"center":_anchor(Vector3(.252,1.002,1.075)),"size":Vector2(.337,.2696),
			"right":-global_basis.z,"up":global_basis.y,"normal":global_basis.x}
	return {
		"center":_anchor(Desk.LCD),"size":Desk.DISPLAY,"normal":global_basis.x,
		"right":-global_basis.z,"up":global_basis.y
	}

func set_browser_texture(texture:Texture2D) -> void:
	var lcd:StandardMaterial3D=_mats.get_surface("display")
	lcd.albedo_texture=texture
	lcd.emission_texture=texture

func get_desktop_texture() -> Texture2D:
	return _mats.get_surface("display").albedo_texture

func set_monitor_overlay(active:bool) -> void:
	_pc.set_overlay(active)

func advance_pc(delta:float) -> void:
	if _pc.ticking():
		_pc.advance(maxf(0.,delta))

func get_pc_state() -> String:
	return _pc.state

func set_pc_power(enabled:bool) -> void:
	_pc.power(enabled)
	if enabled or _spin>.00001 or _pc.ticking():
		set_physics_process(true)

func set_pc_working(enabled:bool) -> void:
	_pc.set_working(enabled)

func set_typing_weight(value:float) -> void:
	_pc.activity(value)

func set_seated_weight(value:float) -> void:
	_pc.set_seated(value)
	_seat=clampf(value,0.,1.)
	if is_instance_valid(_chair.root):
		_chair.pose(_seat)

func set_key_weights(weights:Vector4) -> void:
	_desk.set_key_weights(weights)

func set_mouse_shift(offset:Vector3) -> void:
	_desk.set_mouse_shift(offset)

func set_mouse_down(weight:float) -> void:
	_desk.set_mouse_down(weight)

func set_pointer_uv(uv:Vector2) -> void:
	_desk.set_pointer_uv(uv)

func is_desk_lamp_on() -> bool:
	return _lamp_on

func set_desk_lamp(value:bool) -> void:
	_lamp_on=value
	_desk.set_lamp(value)

func _hinge_pose(seconds:float) -> float:
	var t:=clampf(seconds,0.,OPEN_TIME)
	var flex:=.013*sin(PI*smoothstep(0.,.115,t))*(1.-smoothstep(.10,.211,t))
	return -flex+LIMIT*(smoothstep(.115,1.571,t)+.007*sin(PI*smoothstep(1.375,OPEN_TIME,t)))

func get_case_pose(opening_seconds:float) -> Dictionary:
	var a:=_hinge_pose(opening_seconds)
	var basis:=Basis(Vector3.UP,a)
	var hinge:Vector3=_desk.tower.HINGE
	var hinge_frame:=global_transform*Transform3D(basis,hinge)
	return {
		"left":_anchor(_desk.tower.BRACE), "right":hinge_frame*_desk.tower.PANEL_GRIP,
		"panel":hinge_frame*Vector3(.198,.214,.006),"center":_anchor(_desk.tower.CENTRE),
		"yaw":a,"flat":0.,"normal":hinge_frame.basis.z,"body_transform":global_transform
	}

func get_case_state() -> Dictionary:
	return {"opened":_opened,"moving":_moving,"center":get_case_center(),"angle":_angle,"fraction":_open_clock/OPEN_TIME}

func get_case_center() -> Vector3:
	return _anchor(_desk.tower.CENTRE)

func set_case_open(opened:bool) -> void:
	_opened=opened
	_moving=false
	_open_clock=OPEN_TIME if opened else 0.
	_apply_panel(_hinge_pose(_open_clock))

func _apply_panel(angle:float)->void:
	_angle=angle
	_desk.tower.panel_hinge.rotation.y=angle
	if _mats.side_glass:_mats.side_glass.set_shader_parameter("hinge",angle)
	if _desk.moving_parts.has("MicArm"):
		BaseDesk.Upgrades.Starter.swing(_desk,angle/LIMIT)

func advance_case(delta:float) -> void:
	if _moving:
		var limit:=OPEN_TIME if _opened else 0.
		_open_clock=move_toward(_open_clock,limit,maxf(delta,0.))
		_apply_panel(_hinge_pose(_open_clock))
		_moving=_open_clock!=limit
	var powered:=_pc.state!="off"
	_spin=move_toward(_spin,1. if powered else 0.,delta*(1.12 if powered else .81))
	if _spin>.00001:
		_desk.tower.animate_fans(_spin,delta)

func apt_interact(player:Node,id:String) -> bool:
	match id:
		"case_desk":
			if _moving: return false
			_opened=not _opened
			_moving=true
			set_physics_process(true)
		"power_desk":
			if not _pc.push_switch(): return false
			set_physics_process(true)
		"light_desk":
			set_desk_lamp(not _lamp_on)
			var room:=get_parent()
			var ambient:=room.get_parent().get_node_or_null("Lighting/RoomTone") if room.get_parent() else null
			if ambient and ambient.has_method("switch_click"):
				ambient.call("switch_click",_anchor(Desk.LAMP),_lamp_on)
			elif is_instance_valid(player) and player.has_method("sound_effect"):
				player.call("sound_effect","power",_anchor(Desk.LAMP),-8.)
		_:
			return false
	return true


func get_tier_snapshot()->Dictionary:
	return {"lamp":_lamp_on,"case":_opened,"pc_on":_pc.state!="off"}

func restore_tier_snapshot(saved:Dictionary)->void:
	if saved.has("lamp"):
		set_desk_lamp(bool(saved.lamp))
	if saved.has("case"):
		set_case_open(bool(saved["case"]))
	if saved.has("pc_on"):
		set_pc_power(bool(saved.pc_on))
		if _pc.ticking():
			advance_pc(2.6)
