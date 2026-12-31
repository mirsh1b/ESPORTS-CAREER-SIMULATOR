extends SceneTree

const Assembly:=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const Store:=preload("res://scripts/pc_store.gd")
const Station:=preload("res://apartment_preview/tiers/high/pc/station.gd")
const Player:=preload("res://apartment_preview/player/player.gd")

# Let the dummy mixer finish the switch click before its player leaves the tree.
func _finish_click(player:Player) -> void:
	for voice:AudioStreamPlayer3D in player._foley._voices:
		while voice.playing:await process_frame

func _initialize() -> void:
	call_deferred("_check")

func _press(player:Player,code:Key) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	player._unhandled_input(event)

func _check() -> void:
	create_timer(35.).timeout.connect(func():quit(1))
	var host:=Node3D.new()
	root.add_child(host)
	var gear:={}
	for key in Store.PRO_ITEMS:gear[key]=4
	host.set_meta("pc_setup",gear)
	var station:=Station.new()
	host.add_child(station)
	station.set_pc_power(true)
	station.advance_pc(3.)
	var parts:=station._desk.moving_parts
	var seated:=Player.new()
	host.add_child(seated)
	seated._mouse_lock=true
	assert(seated.mode=="desk" and seated.station("rgb_desk").enabled)
	_press(seated,KEY_R)
	await physics_frame
	await physics_frame
	assert(not seated.station("rgb_desk").enabled)
	assert(station.get_pc_state()=="on" and parts.Desktop.visible and parts.Portrait.visible)
	assert(station.is_desk_lamp_on() and parts.ShelfLight.visible)
	for key in ["CaseLight","BiasLight","EdgeLights","Underlight"]:assert(not parts[key].visible)
	for shader in station._mats.circuits.values():assert(is_zero_approx(shader.get_shader_parameter("circuit")))
	var saved:=Assembly.snapshot(host)
	assert(saved.rgb_desk==false)
	station.set_pc_power(false)
	station.set_pc_power(true)
	station.advance_pc(3.)
	assert(not parts.EdgeLights.visible and parts.Desktop.visible)
	_press(seated,KEY_R)
	await physics_frame
	await physics_frame
	assert(parts.EdgeLights.visible and parts.CaseLight.visible)
	Assembly.restore(host,saved)
	assert(not parts.EdgeLights.visible)
	await _finish_click(seated)
	seated.free()
	print("PASS: seated R, independent lamp, displays, reboot and snapshot")
	var standing:=Player.new()
	var dest:Vector3=parts.RGBRemote.global_position
	standing.set_tier_spawn(station.to_global(Vector3(1.38,0.,1.41)),dest)
	host.add_child(standing)
	standing._mouse_lock=true
	await physics_frame
	await physics_frame
	assert(standing.mode=="walk" and standing._candidate()=="rgb_desk")
	_press(standing,KEY_E)
	await physics_frame
	await physics_frame
	assert(standing.mode=="walk" and parts.EdgeLights.visible and parts.Desktop.visible)
	assert(standing.station("rgb_desk").label=="Выключить RGB")
	station.set_desk_lamp(false)
	assert(not parts.ShelfLight.visible and parts.EdgeLights.visible)
	assert(standing.perform("rgb_desk"))
	assert(not parts.EdgeLights.visible and not station.is_desk_lamp_on())
	await _finish_click(standing)
	host.free()
	print("PASS: standing E, matching aim point, lamp independent from RGB")
	quit()
