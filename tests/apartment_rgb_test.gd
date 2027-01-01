extends SceneTree

const Station:=preload("res://apartment_preview/tiers/high/pc/station.gd")
const Store:=preload("res://scripts/pc_store.gd")

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	create_timer(45.).timeout.connect(func():quit(1))
	for level in [1,2,3,4]:
		var host:=Node3D.new()
		root.add_child(host)
		var gear:={}
		for key in Store.PRO_ITEMS if level==4 else Store.PACKAGE_ITEMS:
			gear[key]=level
		host.set_meta("pc_setup",gear)
		host.set_meta("tier_id",&"middle" if level==3 else &"starter")
		var station:=Station.new()
		host.add_child(station)
		var parts:=station._desk.moving_parts
		station.set_key_weights(Vector4.ONE)
		station.set_mouse_shift(Vector3(.004,0,.002))
		station.set_mouse_down(1.)
		for key in ["W","A","S","D"]:assert(parts[key].position.y<0.)
		assert(not parts.Mouse.position.is_zero_approx())
		assert(parts.MouseTrim.get_parent()==parts.Mouse and parts.LeftClick.get_parent()==parts.Mouse)
		var rotors:=station._desk.tower.rotors
		var vents:=station._desk.tower.root.get_node("AirIntake/chassis_%d"%level) as MeshInstance3D
		var bounds:=vents.get_aabb()
		assert(is_equal_approx(bounds.position.y,.755))
		assert(bounds.end.y>1.25 and bounds.end.y<1.27)
		assert((vents.mesh.surface_get_material(0) as BaseMaterial3D).vertex_color_use_as_albedo)
		assert(not rotors.is_empty())
		var poses:=[]
		for fan in rotors:poses.append(fan.basis)
		station._desk.tower.animate_fans(1.,.04)
		for i in rotors.size():assert(not rotors[i].basis.is_equal_approx(poses[i]))
		assert(parts.has("EdgeLights")==(level>=2))
		assert(parts.has("RGBRemote")==(level==4))
		assert(not parts.has("Wallpaper") and not parts.Desktop.visible)
		station.set_pc_power(true)
		station.advance_pc(3.)
		if level==2:
			var panels:ShaderMaterial=station._mats.finishes.mono_frost
			for enabled in [false,true]:
				station.set_desk_lamp(enabled)
				assert(is_equal_approx(panels.get_shader_parameter("lamp"),float(enabled)))
				assert(parts.Desktop.visible and parts.EdgeLights.visible)
		var frame:=ImageTexture.create_from_image(Image.create(32,18,false,Image.FORMAT_RGB8))
		station.set_browser_texture(frame)
		for weight in [0.,1.,0.]:
			station.set_seated_weight(weight)
			assert(parts.Desktop.visible and station.get_desktop_texture()==frame)
			assert(station._mats.get_surface("display").emission_texture==frame)
		if level==4:
			var portrait:=ImageTexture.create_from_image(Image.create(18,32,false,Image.FORMAT_RGB8))
			station.set_side_texture(portrait)
			assert(parts.Portrait.visible and station._mats.get_surface("browser_side").albedo_texture==portrait)
			assert(station.get_desktop_texture()==frame)
		station.set_pc_power(false)
		assert(not parts.Desktop.visible)
		if level>=2:
			assert(parts.EdgeLights.get_child_count()==2)
			var edge:ShaderMaterial=station._desk.mats.circuits.edge_rgb
			for enabled in [false,true,false]:
				station.set_pc_power(enabled)
				assert(parts.EdgeLights.visible==enabled)
				assert(is_equal_approx(edge.get_shader_parameter("circuit"),float(enabled)))
		host.free()
		print("PASS: RGB desk T",level)
	quit()
