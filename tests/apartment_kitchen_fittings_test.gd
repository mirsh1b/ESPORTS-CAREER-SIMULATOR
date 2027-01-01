extends SceneTree
# Source-based audit of Blender kettle and starter WC accessories.
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
var checks:=0
var failed:=0
func _initialize():call_deferred("_run")
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:failed+=1;printerr("FAIL ",msg)
func meshes(node:Node)->Array[Node]:
	var nodes:=node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D:nodes.append(node)
	return nodes
func bounds_of(node:Node,frame:Node3D)->AABB:
	var found:=false
	var out:=AABB()
	for mesh:MeshInstance3D in meshes(node):
		var b:=(frame.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
		if not found:out=b;found=true
		else:out=out.merge(b)
	return out
func hit_dist(node:Node,frame:Node3D,origin:Vector3,direction:Vector3,cutoff:float=1.)->Dictionary:
	var distance:=cutoff
	var label:=""
	for mesh:MeshInstance3D in meshes(node):
		if mesh.mesh==null or not mesh.is_visible_in_tree():continue
		var tr:=frame.global_transform.affine_inverse()*mesh.global_transform
		for surf in mesh.mesh.get_surface_count():
			var a:Array=mesh.mesh.surface_get_arrays(surf)
			var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var count:=idx.size() if not idx.is_empty() else verts.size()
			for i in range(0,count,3):
				var aa:=tr*verts[idx[i] if not idx.is_empty() else i]
				var bb:=tr*verts[idx[i+1] if not idx.is_empty() else i+1]
				var cc:=tr*verts[idx[i+2] if not idx.is_empty() else i+2]
				var hit:Variant=Geometry3D.ray_intersects_triangle(Vector3.ZERO,direction,(aa-origin)*1000.,(bb-origin)*1000.,(cc-origin)*1000.)
				if hit is Vector3 and hit.length()/1000.<distance:distance=hit.length()/1000.;label=String(mesh.name)
	return {"d":distance,"label":label}
func _run():
	for tier in [&"middle",&"high"]:
		var apt:=Assembly.create(tier);apt.set_meta("pc_setup",{})
		for name in ["Player","Work"]:
			var n:=apt.get_node_or_null(name)
			if n!=null:apt.remove_child(n);n.free()
		root.add_child(apt);await process_frame
		var sc:=apt.get_node("Kitchen/Scullery") as Node3D
		if tier==&"middle":
			var mixer:=sc.find_child("MiddleKitchenWallMixerVisual",true,false) as Node3D
			ck(mixer!=null,"actual Middle wall-mounted mixer")
			var tile:=hit_dist(sc,sc,Vector3(.34,1.30,.24),Vector3.FORWARD,.13)
			ck(absf(.24-float(tile.d)-.12725)<.001,"tile is exposed in front of actual wall "+str(tile))
			if mixer:
				for name in ["KitchenWallMixerBody","KitchenHotWallEscutcheon","KitchenColdWallEscutcheon","KitchenSwivelSpout","KitchenOutletAerator","KitchenHotGripKnob","KitchenColdGripKnob"]:ck(mixer.find_child(name,true,false)!=null,"physical "+name)
				for name in ["KitchenHotWallEscutcheon","KitchenColdWallEscutcheon"]:
					var f:=mixer.find_child(name,true,false)
					ck(absf(bounds_of(f,sc).position.z-.1265)<.0003,"physical wall seating .75mm")
				var e:=mixer.find_child("KitchenOutletAerator",true,false)
				var b:=bounds_of(e,sc);ck(absf(b.get_center().x-.483)<.003 and absf(b.get_center().z-.300)<.003,"outlet above original basin "+str(b))
				var stream:=hit_dist(sc,sc,Vector3(.483,.974,.300),Vector3.DOWN,.4)
				ck(String(stream.label).begins_with("LowKitchenBasin") or String(stream.label).begins_with("LowKitchenDrain"),"stream into real new basin, not cabinet "+str(stream))
			for label in ["MiddleVesselGlazedBody","MiddleRainSprayFace","MiddleRainSiliconeNozzles"]:ck(apt.find_child(label,true,false)!=null,"Middle imported sanitary geometry "+label)
		else:
			var tap:=sc.find_child("HighKitchenTapVisual",true,false) as Node3D
			ck(tap!=null,"actual High deck-mounted kitchen mixer")
			if tap:
				var foot:=tap.find_child("HighKitchenTapBase",true,false)
				var fb:=bounds_of(foot,sc)
				ck(absf(fb.position.y-.8905)<.0003,"High faucet exact deck contact")
				ck(fb.position.z>.027 and fb.end.z<.081,"faucet base clear of backsplash and sink flange "+str(fb))
				for name in ["HighKitchenTapBody","HighKitchenTapHollowSpout","HighKitchenTapControlLever","HighKitchenTapAeratorSleeve"]:ck(tap.find_child(name,true,false)!=null,"physical "+name)
				var axis:=Vector3(0,-.9094253,.4158672).normalized()
				var end:=Vector3(0,.17986856,.20726028)
				var sleeve:=tap.find_child("HighKitchenTapAeratorSleeve",true,false)
				for x in [-.006,0.,.006]:
					var bore:=hit_dist(sleeve,tap,end+axis*.008+Vector3(x,0,0),-axis,.015)
					ck(bore.label.is_empty(),"true High spout aperture "+str(bore))
				var stream:=hit_dist(sc,sc,Vector3(.466,1.045,.256),Vector3.DOWN,.4)
				ck(String(stream.label).begins_with("KitchenBasin") or String(stream.label).begins_with("KitchenDrain"),"High outlet over true graphite basin "+str(stream))
			var oven:=sc.find_child("HighBuiltInOvenVisual",true,false) as Node3D
			ck(oven!=null,"actual High built-in oven (not façade sticker)")
			if oven:
				var box:=bounds_of(oven,sc)
				ck((box.position-Vector3(.9935,.1955,.065)).length()<.001 and (box.end-Vector3(1.4765,.7065,.648)).length()<.001,"oven exact original visual envelope "+str(box))
				for name in ["HighOvenChassisShell","HighOvenCavityLiner","HighOvenCavityBack","HighOvenDoorHinge","HighOvenDoorOuterGlass","HighOvenDoorInnerGlass","HighOvenRackWireArray","HighOvenFanBladeArray","HighOvenTimeSegmentArray","HighOvenDoorBrushedHandle"]:ck(oven.find_child(name,true,false)!=null,"actual oven "+name)
				for data in [["HighOvenDoorOuterGlass",.43],["HighOvenDoorInnerGlass",.19]]:
					var glass:=oven.find_child(data[0],true,false) as MeshInstance3D
					var m:=glass.get_active_material(0) as BaseMaterial3D
					ck(m!=null and m.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED and absf(m.albedo_color.a-float(data[1]))<.01,"native true transparent oven safety pane "+str(data[0]))
				var back:=oven.find_child("HighOvenCavityBack",true,false) as MeshInstance3D
				for x in [-.08,0.,.08]:
					for y in [-.06,0.,.06]:
						var ray:=hit_dist(back,sc,Vector3(1.235+x,.433+y,.67),Vector3.FORWARD,.65)
						ck(ray.label=="HighOvenCavityBack" and absf(.67-float(ray.d)-.110)<.01,"true deep oven cavity "+str(ray))
				for skid:Node in oven.find_children("HighOvenChassisMountingSkid*","MeshInstance3D",true,false):ck(absf(bounds_of(skid,sc).position.y-.1955)<.0003,"physical installation pad alignment")
		root.remove_child(apt);apt.free();await process_frame;await process_frame
	await create_timer(.30).timeout
	print("KITCHEN FITTINGS QA ",checks-failed,"/",checks," passed")
	quit(1 if failed>0 else 0)
