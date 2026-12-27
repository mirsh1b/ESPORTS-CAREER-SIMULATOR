extends SceneTree

const Desk := preload("res://apartment_preview/room/desk.gd")
const Computer := preload("res://apartment_preview/room/old_pc.gd")
const Finish := preload("res://apartment_preview/tiers/high/pc/finish.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var host := Node3D.new()
	root.add_child(host)
	host.set_meta("pc_setup", {"desk":2, "keyboard":2, "mouse":2, "monitor":2})
	var desk := Desk.new()
	var finish := Finish.new()
	desk.assemble(host, finish, "WritingDesk", 5014)
	var pc := Computer.new()
	pc.fit(host, desk)
	var cap: ArrayMesh = desk.moving_parts.Rocker.get_node("Rocker_Solid").mesh
	var rocker := cap.surface_get_material(cap.surface_find_by_name("mono_led")) as StandardMaterial3D
	var equipment: ArrayMesh = desk.root.get_node("WritingDesk_Solid").mesh
	var backlight := equipment.surface_get_material(equipment.surface_find_by_name("tournament_light")) as ShaderMaterial
	assert(is_zero_approx(backlight.get_shader_parameter("circuit")))
	assert(rocker.emission_energy_multiplier > 0.0)

	desk.set_lamp(false)
	pc.power(true)
	assert(is_equal_approx(backlight.get_shader_parameter("circuit"), 1.0))
	assert(not desk.desk_light.visible and is_zero_approx(rocker.emission_energy_multiplier))
	desk.set_lamp(true)
	assert(is_equal_approx(backlight.get_shader_parameter("circuit"), 1.0))
	pc.power(false)
	assert(is_zero_approx(backlight.get_shader_parameter("circuit")))
	assert(desk.desk_light.visible and rocker.emission_energy_multiplier > 0.0)
	host.free()
	print("PASS: Mono keyboard and speakers follow PC power independently of the wall panels")
	quit()
