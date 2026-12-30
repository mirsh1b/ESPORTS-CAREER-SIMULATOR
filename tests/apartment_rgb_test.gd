extends SceneTree

const Station:=preload("res://apartment_preview/tiers/high/pc/station.gd")
const Store:=preload("res://scripts/pc_store.gd")

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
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
		assert(parts.has("EdgeLights")==(level>=2))
		assert(parts.has("RGBRemote")==(level==4))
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
