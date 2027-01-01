extends SceneTree

const Chair := preload("res://apartment_preview/room/chair.gd")
const Finish := preload("res://apartment_preview/tiers/high/pc/finish.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(30.).timeout.connect(func():quit(1))
	var host := Node3D.new()
	root.add_child(host)
	var finish := Finish.new()
	for tier in [1, 2, 3, 4]:
		host.set_meta("pc_setup", {"chair":tier})
		var chair := Chair.new()
		var base := chair.assemble(host, finish, "Chair", 9917)
		var seat := base.get_node("Swivel/Seat_centre") as Marker3D
		var hardware := base.get_node("Swivel/Armrests/arms_%d" % tier) as MeshInstance3D
		var bounds := hardware.get_aabb()
		assert(bounds.position.x < -.28 and bounds.end.x > .28)
		assert(bounds.position.y < .36 and bounds.end.y > .80)
		assert(bounds.position.z > -.15 and bounds.end.z < .32)
		var foam := base.get_node("Swivel/FoamCushion") as Node3D
		var start := seat.global_transform
		var wheel := base.get_node("Axle_00") as Node3D
		var axle := wheel.transform
		var back := base.get_node("Swivel/Upholstery_Solid") as MeshInstance3D
		var hide:int=back.mesh.surface_find_by_name("starter_hide")
		assert((hide >= 0) == (tier == 1))
		if tier==1:
			var upholstery:=back.mesh.surface_get_material(hide) as ShaderMaterial
			assert(upholstery!=null)
			var grain:=upholstery.get_shader_parameter("hide") as Texture2D
			assert(grain!=null and grain.get_width()>0 and grain.get_height()>0)
		assert((back.mesh.surface_find_by_name("mono_suede") >= 0) == (tier == 2))
		assert((back.mesh.surface_find_by_name("eclipse_nappa") >= 0) == (tier == 4))
		if tier==4:
			var pad:=foam.get_node("SeatTextile_Solid") as MeshInstance3D
			assert(pad.mesh.surface_find_by_name("eclipse_nappa")>=0)
			assert(pad.mesh.surface_find_by_name("starter_thread")>=0)
		assert(base.has_node("Swivel/NeckPillow")==(tier==4))
		assert(base.has_node("Swivel/LumbarPillow")==(tier==4))
		if tier==4:
			for id in ["NeckPillow","LumbarPillow"]:
				var p:=base.get_node("Swivel/"+id)
				var cover:MeshInstance3D=p.get_node(id+"_Solid")
				assert(cover.mesh.surface_find_by_name("eclipse_suede")>=0)
				assert(cover.mesh.surface_find_by_name("starter_thread")>=0)
				assert(p.scale.is_equal_approx(Vector3.ONE))
		chair.pose(.5)
		assert(not wheel.basis.is_equal_approx(axle.basis))
		assert(wheel.position.is_equal_approx(axle.origin))
		chair.pose(1.0)
		# Different parked angles must converge on the same player contact point.
		assert(seat.global_position.is_equal_approx(Vector3(1.03, .463, 1.075)))
		assert(seat.global_basis.z.is_equal_approx(Vector3.RIGHT))
		assert(foam.scale.y < 1.0)
		if tier==4:
			assert(chair._lumbar.scale.z<chair._neck.scale.z and chair._neck.scale.z<1.)
		chair.pose(0.0)
		assert(seat.global_transform.is_equal_approx(start))
		assert(wheel.transform.is_equal_approx(axle))
		assert(foam.scale.is_equal_approx(Vector3.ONE))
		if tier==4:
			assert(chair._lumbar.scale.is_equal_approx(Vector3.ONE))
			assert(chair._neck.scale.is_equal_approx(Vector3.ONE))
		base.free()
		print("PASS: chair pose and cushion travel T", tier)
	host.free()
	quit()
