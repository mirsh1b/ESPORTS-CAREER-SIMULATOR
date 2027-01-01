extends SceneTree
const Station=preload("res://apartment_preview/tiers/high/pc/station.gd")
func _initialize():call_deferred("_run")
func _run():
	var host:=Node3D.new();root.add_child(host);host.set_meta("pc_setup",{"desk":4,"monitor":4,"case":4,"secondary":4,"chair":4,"keyboard":4,"mouse":4})
	var f:=Station.new();host.add_child(f);f.set_physics_process(false)
	var shader:ShaderMaterial=f._desk.mats.circuits.get("volt_carbon")
	if not shader or not shader.get_shader_parameter("use_surface_pbr"):
		printerr("FAIL actual composite shader not bound");quit(1);return
	var n=0
	var art:=host.find_child("DeskRealism",true,false)
	for item:MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		for i in item.mesh.get_surface_count():
			if item.get_surface_override_material(i)==shader:n+=1
	if n<1 or shader.get_shader_parameter("pbr_albedo")==null:
		printerr("FAIL no actual mesh surface using original dynamic PBR");quit(1);return
	f.set_pc_power(true);f.advance_pc(3.)
	if not is_equal_approx(shader.get_shader_parameter("circuit"),1.) or not f._desk.moving_parts.Desktop.visible:
		printerr("FAIL power on");quit(1);return
	f._pc.remote.restore_stop(false)
	if not is_zero_approx(shader.get_shader_parameter("circuit")) or not f._desk.moving_parts.Desktop.visible:
		printerr("FAIL independent remote off");quit(1);return
	f._pc.remote.restore_stop(true)
	if not is_equal_approx(shader.get_shader_parameter("circuit"),1.):
		printerr("FAIL independent remote on");quit(1);return
	f.set_pc_power(false)
	if not is_zero_approx(shader.get_shader_parameter("circuit")):
		printerr("FAIL power off");quit(1);return
	print("PASS: dynamic imported composite mesh surfaces=",n,", original shader, all power and remote states")
	host.free();quit()
