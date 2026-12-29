extends SceneTree

const Store:=preload("res://scripts/pc_store.gd")
const Apartment:=preload("res://apartment_preview/room/room.gd")
const Adapter:=preload("res://apartment_preview/tiers/common/room_adapter.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gear:={}
	for id in Store.PACKAGE_ITEMS:gear[id]=1
	for tier in [&"starter",&"middle",&"high"]:
		var host:=Node3D.new()
		host.set_meta("pc_setup",gear)
		root.add_child(host)
		var room:=Apartment.new() if tier==&"starter" else Adapter.new()
		if room is Adapter:room.tier_id=tier
		host.add_child(room)
		var station:=room.get_node("HighWorkstation")
		var parts:Dictionary=station._desk.moving_parts
		assert(not parts.CaseGlow.visible and not parts.Wallpaper.visible)
		var vents:ShaderMaterial=station._desk.mats.circuits["starter_vent"]
		var glass:ShaderMaterial=station._desk.mats.side_glass
		assert(glass.get_shader_parameter("wallpaper") is Texture2D)
		assert(is_zero_approx(glass.get_shader_parameter("screen_lit")))
		assert(is_zero_approx(vents.get_shader_parameter("circuit")))
		var lcd:ShaderMaterial=station._desk.mats.finish_material("starter_photo")
		assert(lcd.get_shader_parameter("photo") is Texture2D)
		var legends:ShaderMaterial=station._desk.mats.circuits["starter_keys"]
		assert(is_zero_approx(legends.get_shader_parameter("circuit")))
		station.set_pc_power(true)
		station.advance_pc(3.)
		assert(station.get_pc_state()=="on")
		assert(is_equal_approx(legends.get_shader_parameter("circuit"),1.))
		assert(is_equal_approx(vents.get_shader_parameter("circuit"),1.))
		assert(parts.Wallpaper.visible and parts.CaseGlow.visible and not parts.Desktop.visible)
		assert(is_equal_approx(glass.get_shader_parameter("screen_lit"),1.))
		assert(station.get_monitor_anchor().size.is_equal_approx(Vector2(.527,.2964)))
		station.set_desk_lamp(false)
		assert(not station._desk.desk_light.visible and parts.CaseGlow.visible)
		station.set_seated_weight(1.)
		assert(parts.Desktop.visible and not parts.Wallpaper.visible)
		assert(is_zero_approx(glass.get_shader_parameter("screen_lit")))
		station.set_key_weights(Vector4.ONE)
		station.set_mouse_shift(Vector3(.003,0,.002))
		station.set_mouse_down(1.)
		assert(parts.W.position.y<0 and not parts.Mouse.position.is_zero_approx())
		station.set_seated_weight(0.)
		station.set_case_open(true)
		assert(station.get_case_state().opened and parts.MicArm.rotation.y>1.)
		assert(is_equal_approx(glass.get_shader_parameter("hinge"),station.get_case_state().angle))
		station.set_case_open(false)
		assert(is_zero_approx(glass.get_shader_parameter("hinge")))
		assert(parts.MicArm.transform.is_equal_approx(Transform3D.IDENTITY))
		station.set_pc_power(false)
		assert(is_zero_approx(glass.get_shader_parameter("screen_lit")))
		assert(is_zero_approx(vents.get_shader_parameter("circuit")))
		assert(is_zero_approx(legends.get_shader_parameter("circuit")))
		assert(not parts.Wallpaper.visible and not parts.CaseGlow.visible)
		host.free()
		print("PASS: T1 controls, monitor, power, mic and panel in ",tier)
	for equipment:Dictionary in [{},{"mouse":1},{"desk":1},{"monitor":1},{"desk":1,"monitor":2,"secondary":1}]:
		var host:=Node3D.new()
		root.add_child(host)
		host.set_meta("pc_setup",equipment)
		var desk:=Apartment.Desk.new()
		desk.assemble(host,Apartment.Palette.new(),"WritingDesk",5014)
		assert(not desk.mats.circuits.has("starter_vent"))
		assert(not desk.mats.circuits.has("starter_keys"))
		assert(desk.moving_parts.has("MicArm")==equipment.has("desk"))
		assert(desk.moving_parts.has("Wallpaper")==equipment.has("monitor"))
		desk.set_lamp(false)
		assert(not desk.desk_light.visible)
		host.free()
	print("PASS: baseline and separate desk/display upgrades")
	quit()
