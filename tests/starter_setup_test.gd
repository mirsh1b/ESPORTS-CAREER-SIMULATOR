extends SceneTree

const Store:=preload("res://scripts/pc_store.gd")
const Apartment:=preload("res://apartment_preview/room/room.gd")
const Adapter:=preload("res://apartment_preview/tiers/common/room_adapter.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check_headset() -> void:
	var portrait:=preload("res://apartment_preview/player/portrait.gd").new()
	root.add_child(portrait)
	portrait.hanger=true
	for tier in range(1,5):
		var host:=Node3D.new()
		host.set_meta("pc_setup",{"case":tier,"desk":tier,"monitor":tier,"secondary":5-tier})
		root.add_child(host)
		var rig:=preload("res://apartment_preview/tiers/high/pc/station.gd").new()
		rig.fixture_frame=Transform3D(Basis(Vector3.UP,tier*.7),Vector3(.32,0,-.8))
		host.add_child(rig)
		portrait.desk_frame=rig.global_transform
		portrait.accessories(false,"",0.)
		var saddle:=rig.find_child("HeadbandContact",true,false) as Marker3D
		assert(saddle)
		# Measure the real underside of the imported band above the rubber pad.
		var closest:=INF
		var mesh:=portrait.headset.mesh
		for surface in mesh.get_surface_count():
			for point:Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var offset:=saddle.to_local(portrait.headset.to_global(point))
				if absf(offset.x)<.024 and absf(offset.z)<.01:
					closest=minf(closest,offset.y)
		assert(absf(closest)<.001,"T%d headset contact error %f m"%[tier,closest])
		host.free()
	portrait.free()
	print("PASS: headset contact and mixed displays T1-T4")

func _run() -> void:
	create_timer(50.).timeout.connect(func():quit(1))
	_check_headset()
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
		assert(not parts.CaseGlow.visible and not parts.Desktop.visible)
		var vents:ShaderMaterial=station._desk.mats.circuits["starter_vent"]
		var glass:ShaderMaterial=station._desk.mats.side_glass
		assert(glass.get_shader_parameter("browser")==station.get_desktop_texture())
		assert(is_zero_approx(glass.get_shader_parameter("screen_lit")))
		assert(is_zero_approx(vents.get_shader_parameter("circuit")))
		var lcd:StandardMaterial3D=station._desk.mats.get_surface("display")
		assert(lcd.albedo_texture.get_width()>=1920 and lcd.albedo_texture==lcd.emission_texture)
		var legends:ShaderMaterial=station._desk.mats.circuits["starter_keys"]
		assert(is_zero_approx(legends.get_shader_parameter("circuit")))
		station.set_pc_power(true)
		station.advance_pc(3.)
		assert(station.get_pc_state()=="on")
		assert(is_equal_approx(legends.get_shader_parameter("circuit"),1.))
		assert(is_equal_approx(vents.get_shader_parameter("circuit"),1.))
		assert(parts.Desktop.visible and parts.CaseGlow.visible and not parts.has("Wallpaper"))
		assert(is_equal_approx(glass.get_shader_parameter("screen_lit"),1.))
		assert(station.get_monitor_anchor().size.is_equal_approx(Vector2(.527,.2964)))
		station.set_desk_lamp(false)
		assert(not station._desk.desk_light.visible and parts.CaseGlow.visible)
		station.set_seated_weight(1.)
		assert(parts.Desktop.visible and not parts.has("Wallpaper"))
		assert(is_equal_approx(glass.get_shader_parameter("screen_lit"),1.))
		var frame:=ImageTexture.create_from_image(Image.create(32,18,false,Image.FORMAT_RGB8))
		station.set_browser_texture(frame)
		assert(glass.get_shader_parameter("browser")==frame and lcd.emission_texture==frame)
		station.set_key_weights(Vector4.ONE)
		station.set_mouse_shift(Vector3(.003,0,.002))
		station.set_mouse_down(1.)
		assert(parts.W.position.y<0 and not parts.Mouse.position.is_zero_approx())
		station.set_seated_weight(0.)
		assert(not parts.has("MicArm"))
		assert(station._desk.root.has_node("StarterMonitorStand"))
		var mic:Transform3D=parts.DeskMicrophone.global_transform
		station.set_case_open(true)
		assert(station.get_case_state().opened and parts.DeskMicrophone.global_transform.is_equal_approx(mic))
		assert(is_equal_approx(glass.get_shader_parameter("hinge"),station.get_case_state().angle))
		station.set_case_open(false)
		assert(is_zero_approx(glass.get_shader_parameter("hinge")))
		assert(parts.DeskMicrophone.global_transform.is_equal_approx(mic))
		station.set_pc_power(false)
		assert(is_zero_approx(glass.get_shader_parameter("screen_lit")))
		assert(is_zero_approx(vents.get_shader_parameter("circuit")))
		assert(is_zero_approx(legends.get_shader_parameter("circuit")))
		assert(not parts.Desktop.visible and not parts.CaseGlow.visible)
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
		assert(desk.moving_parts.has("DeskMicrophone")==equipment.has("desk"))
		assert(desk.root.has_node("StarterSideStand")==(equipment.get("secondary")==1))
		assert(not desk.moving_parts.has("Wallpaper") and desk.moving_parts.has("Desktop"))
		desk.set_lamp(false)
		assert(not desk.desk_light.visible)
		host.free()
	print("PASS: baseline and separate desk/display upgrades")
	quit()
