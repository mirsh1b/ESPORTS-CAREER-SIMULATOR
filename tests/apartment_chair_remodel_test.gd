extends SceneTree

const Chair=preload("res://apartment_preview/room/chair.gd")
const Finish=preload("res://apartment_preview/tiers/high/pc/finish.gd")
const Remodel=preload("res://apartment_preview/room/chair_remodel.gd")
var checks:=0
var errors:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,desc:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL: ",desc)

func _near(a: Vector3,b: Vector3) -> bool:
	return a.distance_to(b)<.000015

func _neutral(chair,base:Node3D) -> void:
	chair.pose(0.)
	base.transform=Transform3D.IDENTITY
	chair._swivel.transform=Transform3D.IDENTITY
	chair._foam.transform=Transform3D.IDENTITY
	for i in 5:chair._wheels[i].transform=chair._wheel_origins[i]

func _visible_draws(base:Node3D) -> int:
	var count:=0
	for n:Node in base.find_children("*","MeshInstance3D",true,false):
		var m:=n as MeshInstance3D
		if m.is_visible_in_tree() and m.mesh!=null:count+=m.mesh.get_surface_count()
	return count

func _mesh_stats(base:Node3D) -> Dictionary:
	var vertices:=0
	var tris:=0
	var surfaces:=0
	var objects:=0
	for n:Node in base.find_children("Remodeled_*","MeshInstance3D",true,false):
		var m:=n as MeshInstance3D
		objects+=1
		if m.mesh==null:continue
		for i in m.mesh.get_surface_count():
			surfaces+=1
			var a:Array=m.mesh.surface_get_arrays(i)
			vertices+=a[Mesh.ARRAY_VERTEX].size()
			tris+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
	return {"objects":objects,"vertices":vertices,"triangles":tris,"merged_surfaces":surfaces,"actual_visible_surfaces":_visible_draws(base)}

func _geometry_report(base:Node3D,chair) -> Dictionary:
	var foam:=base.get_node("Swivel/FoamCushion/Remodeled_FoamCushion") as MeshInstance3D
	# All merged vertices are in canonical neutral chair coordinates. Sample
	# actual upholstered surface height at the gameplay avatar's seat centre.
	var top:float=-1.
	for s in foam.mesh.get_surface_count():
		var a:Array=foam.mesh.surface_get_arrays(s)
		var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		for i in range(0,idx.size(),3):
			var hit:Variant=Geometry3D.segment_intersects_triangle(Vector3(0,.65,0),Vector3(0,.34,0),p[idx[i]],p[idx[i+1]],p[idx[i+2]])
			if hit is Vector3:top=maxf(top,hit.y)
	var arm:=base.get_node("Swivel/Armrests/Remodeled_Armrests") as MeshInstance3D
	var arm_aabb:=arm.mesh.get_aabb()
	var pad_heights:Array=[]
	for sign:float in [-1.,1.]:
		var top_pad:float=-1.
		for sample_x:float in [.265,.285]:
			for sample_z:float in [-.10,-.06,-.02,.02,.06]:
				var a0:=Vector3(sample_x*sign,.95,sample_z)
				var b0:=Vector3(sample_x*sign,.50,sample_z)
				for surf in arm.mesh.get_surface_count():
					var arr:Array=arm.mesh.surface_get_arrays(surf)
					var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
					var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
					for j in range(0,ids.size(),3):
						var hit:Variant=Geometry3D.segment_intersects_triangle(a0,b0,pts[ids[j]],pts[ids[j+1]],pts[ids[j+2]])
						if hit is Vector3:top_pad=maxf(top_pad,hit.y)
		pad_heights.append(snappedf(top_pad*1000,.1))
	var wheel_data:Array=[]
	for i in 5:
		var wheel:=chair._wheels[i].get_node("Remodeled_Axle_%02d"%i) as MeshInstance3D
		var box:=AABB()
		var has:=false
		var inv:Transform3D=chair._wheel_origins[i].affine_inverse()
		for s in wheel.mesh.get_surface_count():
			var a:Array=wheel.mesh.surface_get_arrays(s)
			for v:Vector3 in a[Mesh.ARRAY_VERTEX]:
				var q:=inv*v
				if not has:
					box=AABB(q,Vector3.ZERO)
					has=true
				else:box=box.expand(q)
		var centre:=box.get_center()
		wheel_data.append({"wheel":i,"floor_mm":snappedf(wheel.mesh.get_aabb().position.y*1000,.01),"radial_centre_error_mm":snappedf(Vector2(centre.y,centre.z).length()*1000,.01),"radial_y_mm":snappedf(box.size.y*1000,.01),"radial_z_mm":snappedf(box.size.z*1000,.01),"width_along_axle_mm":snappedf(box.size.x*1000,.01)})
	var degenerate:=0
	var reversed:=0
	var texture_albedo:=0
	var texture_normal:=0
	var texture_roughness:=0
	var materials:Dictionary={}
	for n:Node in base.find_children("Remodeled_*","MeshInstance3D",true,false):
		var m:=n as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat:=m.mesh.surface_get_material(s)
			if mat is StandardMaterial3D and not materials.has(mat.get_instance_id()):
				materials[mat.get_instance_id()]=true
				if mat.albedo_texture!=null:texture_albedo+=1
				if mat.normal_texture!=null and mat.normal_enabled:texture_normal+=1
				if mat.roughness_texture!=null:texture_roughness+=1
			var a:Array=m.mesh.surface_get_arrays(s)
			var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			for i in range(0,idx.size(),3):
				var i0:=idx[i]
				var i1:=idx[i+1]
				var i2:=idx[i+2]
				var n_cross:Vector3=(verts[i1]-verts[i0]).cross(verts[i2]-verts[i0])
				if n_cross.length_squared()<.00000000000000000001:
					degenerate+=1
				else:
					# Clockwise is front-facing in Godot. Positive dot is reversed.
					var ave:Vector3=(normals[i0]+normals[i1]+normals[i2]).normalized()
					if n_cross.normalized().dot(ave)>.2:reversed+=1
	return {"seat_top_neutral_mm":snappedf(top*1000,.01),"seat_top_anchor_delta_mm":snappedf((top-.463)*1000,.01),"arm_pad_top_mm":pad_heights,"armrest_min_mm":[snappedf(arm_aabb.position.x*1000,.1),snappedf(arm_aabb.position.y*1000,.1),snappedf(arm_aabb.position.z*1000,.1)],"armrest_max_mm":[snappedf(arm_aabb.end.x*1000,.1),snappedf(arm_aabb.end.y*1000,.1),snappedf(arm_aabb.end.z*1000,.1)],"casters":wheel_data,"degenerate_triangles":degenerate,"possible_reversed_normal_faces":reversed,"standard_materials":materials.size(),"albedo_mapped_materials":texture_albedo,"normal_mapped_materials":texture_normal,"roughness_mapped_materials":texture_roughness}
func _label_rays(base:Node3D,marker:Marker3D) -> int:
	var samples:Array[Vector3]=[Vector3.ZERO,Vector3(-.043,-.010,0),Vector3(-.043,.010,0),Vector3(.043,-.010,0),Vector3(.043,.010,0)]
	var hits:=0
	var meshes:Array[Node]=base.find_children("Remodeled_*","MeshInstance3D",true,false)
	for offset in samples:
		var end:=marker.to_global(offset)+marker.global_basis.z.normalized()*.00025
		var start:=end+marker.global_basis.z.normalized()*.3
		var blocked:=false
		for node in meshes:
			var m:=node as MeshInstance3D
			if not m.is_visible_in_tree():continue
			var inv:=m.global_transform.affine_inverse()
			var a0:=inv*start
			var b0:=inv*end
			if m.mesh.get_aabb().intersects_segment(a0,b0)==null:continue
			for s in m.mesh.get_surface_count():
				var arr:Array=m.mesh.surface_get_arrays(s)
				var p:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
				var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
				for i in range(0,idx.size(),3):
					if Geometry3D.segment_intersects_triangle(a0,b0,p[idx[i]],p[idx[i+1]],p[idx[i+2]])!=null:
						blocked=true
						break
				if blocked:break
			if blocked:break
		if blocked:hits+=1
	return hits

func _run() -> void:
	var host:=Node3D.new()
	root.add_child(host)
	var finish:=Finish.new()
	var fallback_tiers:Array[int]=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("fallback="):
			for value in arg.get_slice("=",1).split(","):fallback_tiers.append(int(value))
	for tier:int in [1,2,3,4]:
		host.set_meta("pc_setup",{"chair":tier})
		var chair:=Chair.new()
		var started:=Time.get_ticks_usec()
		var base:Node3D=chair.assemble(host,finish,"Chair",9917)
		var load_ms:float=(Time.get_ticks_usec()-started)/1000.
		var attached:bool=base.get_meta("chair_remodeled",false)
		if tier in fallback_tiers:
			check(not attached,"T%d declined intentionally invalid/absent asset"%tier)
			check((base.get_node("RunningGear_Solid") as MeshInstance3D).visible,"T%d fallback art visible"%tier)
			print("FALLBACK T",tier," visible draws=",_visible_draws(base)," ms=",load_ms)
			base.free()
			continue
		check(attached,"T%d attaches valid GLB"%tier)
		if not attached:
			base.free()
			continue
		var targets:Dictionary={"RunningGear":base,"Swivel":base.get_node_or_null("Swivel"),"FoamCushion":base.get_node_or_null("Swivel/FoamCushion"),"Armrests":base.get_node_or_null("Swivel/Armrests")}
		for i in 5:targets["Axle_%02d"%i]=base.get_node_or_null("Axle_%02d"%i)
		if tier==4:
			for key in ["NeckPillow","LumbarPillow"]:targets[key]=base.get_node_or_null("Swivel/"+key)
		var local_transforms:Dictionary={}
		for key:String in targets:
			var part:Node3D=targets[key].get_node_or_null("Remodeled_"+key)
			check(part is MeshInstance3D and part.is_visible_in_tree(),"T%d visible group %s"%[tier,key])
			if part:local_transforms[key]=part.transform
		check(not (base.get_node("RunningGear_Solid") as MeshInstance3D).visible,"T%d hides original gear mesh"%tier)
		check(not (base.get_node("Swivel/Upholstery_Solid") as MeshInstance3D).visible,"T%d hides original upholstery mesh"%tier)
		var stats:=_mesh_stats(base)
		check(stats["triangles"]==base.get_meta("chair_remodeled_triangles"),"T%d all merged geometry triangles accounted"%tier)
		check(stats["merged_surfaces"]==base.get_meta("chair_remodeled_surface_draws"),"T%d all merged material surfaces accounted"%tier)
		var wheel_start:Array[Transform3D]=[]
		for w in chair._wheels:wheel_start.append(w.transform)
		var foam:=chair._foam as Node3D
		var foam_part:=foam.get_node("Remodeled_FoamCushion") as MeshInstance3D
		var seat:=base.get_node("Swivel/Seat_centre") as Marker3D
		for weight:float in [0.,.25,.5,.75,1.]:
			chair.pose(weight)
			for key:String in targets:
				var part:=targets[key].get_node("Remodeled_"+key) as Node3D
				check(part.transform.is_equal_approx(local_transforms[key]),"T%d pose %.2f keeps %s rest-local mount"%[tier,weight,key])
			for i in 5:
				var wheel:=chair._wheels[i] as Node3D
				var part:=wheel.get_node("Remodeled_Axle_%02d"%i) as MeshInstance3D
				check(_near(part.to_global(chair._wheel_origins[i].origin),wheel.global_position),"T%d pose %.2f wheel %d no axis drift"%[tier,weight,i])
			var mount_point:=foam_part.to_global(Vector3(0,.4109,0))
			check(_near(mount_point,chair._swivel.to_global(Vector3(0,.4109,0))),"T%d pose %.2f foam underside still anchored"%[tier,weight])
			if weight==1.:
				check(_near(seat.global_position,Vector3(1.03,.463,1.075)),"T%d exact avatar seat anchor"%tier)
				check(foam.scale.y<.94,"T%d foam compression"%tier)
				for i in 5:check(not chair._wheels[i].basis.is_equal_approx(wheel_start[i].basis),"T%d wheel roll visibly changed %d"%[tier,i])
				if tier==4:
					check(chair._lumbar.scale.z<chair._neck.scale.z and chair._neck.scale.z<1.,"T4 independent pillow compression")
		chair.pose(0.)
		for i in 5:check(chair._wheels[i].transform.is_equal_approx(wheel_start[i]),"T%d wheel %d rest pose exact"%[tier,i])
		if tier==4:
			var marker:=base.get_node_or_null("Swivel/EclipseChairName") as Marker3D
			check(marker!=null and base.find_children("EclipseChairName","",true,false).size()==1,"T4 single canonical dynamic name marker")
			_neutral(chair,base)
			if marker:
				var occluded:=_label_rays(base,marker)
				print("T4 label occlusion sampled centre + 4 corners: ",occluded,"/5 blocked; marker=",marker.position," basis=",marker.basis)
				check(occluded==0,"T4 dynamic name plane unobstructed")
		print("GEOMETRY T",tier," ",JSON.stringify(_geometry_report(base,chair)))
		print("REMODEL T",tier," ",JSON.stringify(stats)," cold_load_ms=",load_ms)
		base.free()
		var again:=Chair.new()
		started=Time.get_ticks_usec()
		var second:=again.assemble(host,finish,"Chair",9917)
		var cache_ms:float=(Time.get_ticks_usec()-started)/1000.
		check(second.get_meta("chair_remodeled",false),"T%d cached repeat instance attaches"%tier)
		print("CACHED T",tier," load_ms=",cache_ms)
		second.free()
	host.free()
	print("REMODEL QA checks=",checks," failed=",errors)
	quit(0 if errors==0 else 1)
