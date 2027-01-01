extends SceneTree
# Loaded scene geometry and physical mounting envelopes of Blender fittings.
# Does not change a user save or start a career.
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
var checks:=0
var failed:=0
func _initialize():call_deferred("_run")
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",msg)
func mesh_bounds(node:Node)->AABB:
	var found:=false
	var out:=AABB()
	var nodes:Array[Node]=node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D:nodes.append(node)
	for mesh:MeshInstance3D in nodes:
		if mesh.mesh==null:continue
		var b:=mesh.global_transform*mesh.get_aabb()
		if not found:out=b;found=true
		else:out=out.merge(b)
	return out
func require(apt:Node3D,label:String,minimum:Vector3,maximum:Vector3,required:Array)->Node:
	var node:=apt.find_child(label,true,false)
	ck(node!=null,label+" imported and visible")
	if node==null:return null
	var bound:=mesh_bounds(node)
	ck(bound.size.length()>.02,label+" real mesh envelope")
	ck(bound.position.x>=minimum.x and bound.position.y>=minimum.y and bound.position.z>=minimum.z,label+" lower bound "+str(bound))
	var end:=bound.end
	ck(end.x<=maximum.x and end.y<=maximum.y and end.z<=maximum.z,label+" upper bound "+str(bound))
	for x in required:ck(node.find_child(x,true,false)!=null,label+" contains "+x)
	for mesh:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		ck(mesh.mesh!=null and mesh.is_visible_in_tree() and mesh.get_active_material(0)!=null,label+" surface "+str(mesh.name))
	print("FITTING ",label," bounds=",bound)
	return node
func ray_hit(node:Node,origin:Vector3)->Dictionary:
	var y:float=-INF
	var label:=""
	for mesh:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or not mesh.is_visible_in_tree():continue
		for surf in mesh.mesh.get_surface_count():
			var a:Array=mesh.mesh.surface_get_arrays(surf)
			var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var n:=idx.size() if not idx.is_empty() else verts.size()
			for i in range(0,n,3):
				var aa:=mesh.global_transform*verts[idx[i] if not idx.is_empty() else i]
				var bb:=mesh.global_transform*verts[idx[i+1] if not idx.is_empty() else i+1]
				var cc:=mesh.global_transform*verts[idx[i+2] if not idx.is_empty() else i+2]
				if origin.x<minf(aa.x,minf(bb.x,cc.x))-.00001 or origin.x>maxf(aa.x,maxf(bb.x,cc.x))+.00001 or origin.z<minf(aa.z,minf(bb.z,cc.z))-.00001 or origin.z>maxf(aa.z,maxf(bb.z,cc.z))+.00001:continue
				var hit:Variant=Geometry3D.ray_intersects_triangle(Vector3.ZERO,Vector3.DOWN,(aa-origin)*1000.,(bb-origin)*1000.,(cc-origin)*1000.)
				if hit is Vector3 and origin.y+hit.y/1000.>y:y=origin.y+hit.y/1000.;label=String(mesh.name)
	return {"y":y,"label":label}
func _run():
	for tier in ["middle","high"]:
		var apt:=Assembly.create(StringName(tier))
		apt.set_meta("pc_setup",{})
		for name in ["Player","Work"]:
			var n:=apt.get_node_or_null(name)
			if n!=null:apt.remove_child(n);n.free()
		root.add_child(apt)
		await process_frame
		if tier=="middle":
			var wc:=require(apt,"CompactWCVisual",Vector3(4.32,.17,3.54),Vector3(4.70,.96,4.163),["WCCeramic","WCLid","WCSeat","WCWater","WCFlushPlate"])
			if wc:
				var lid:=wc.find_child("WCLid",true,false) as MeshInstance3D
				for x in [-.065,0.,.065]:
					for z in [-.04,.02,.08]:
						var hit:=ray_hit(wc,Vector3(4.51+x,.65,3.855+z))
						ck(hit.label=="WCLid" and float(hit.y)>.46,"middle closed lid "+str(hit))
				lid.hide()
				for x in [-.06,0.,.06]:
					for z in [-.035,.035,.095]:
						var hit:=ray_hit(wc,Vector3(4.51+x,.62,3.855+z))
						ck(String(hit.label).begins_with("WCCeramic") or String(hit.label).begins_with("WCWater") or String(hit.label).begins_with("WCTrap"),"middle true cavity "+str(hit))
						ck(float(hit.y)<.441 and float(hit.y)>.18,"middle cavity depth "+str(hit))
				lid.show()
			var mixer:=require(apt,"MiddleThermostaticMixer",Vector3(5.43,.956,3.54),Vector3(5.59,1.05,3.84),["MiddleMixerBody","MiddleMixerGrip","MiddleMixerRosette","MiddleTopSupply"])
			if mixer:
				var inlet:=mixer.find_child("MiddleMixerRosette",true,false)
				ck(mesh_bounds(inlet).end.x>=5.57,"mixer rear rosette seats on wall")
		else:
			var shower:=require(apt,"high_shower_handset",Vector3(5.53,.56,2.50),Vector3(5.74,1.96,2.70),["HighSlideRail","HighHandsetHandle","HighBraidedHose","HighSprayHeadCase","HighSprayFace","HighHandsetHoseUnion"])
			if shower:
				var hose:=shower.find_child("HighBraidedHose",true,false)
				ck(mesh_bounds(hose).position.y<.61 and mesh_bounds(hose).end.y>1.50,"full hose loop attached ends")
				var mount:=shower.find_child("HighRailWallRosette",true,false)
				ck(mesh_bounds(mount).position.z<=2.514,"rail rear mounts against tile")
			var towel:=require(apt,"high_folded_towel",Vector3(4.50,.90,2.53),Vector3(4.83,1.28,2.61),["HighTerryTowel"])
			if towel:
				var cloth:=towel.find_child("HighTerryTowel",true,false) as MeshInstance3D
				ck(mesh_bounds(cloth).position.z<2.553 and mesh_bounds(cloth).end.z>2.573,"fold wraps around rail")
				var m:=cloth.get_active_material(0) as BaseMaterial3D
				ck(m!=null and m.albedo_texture!=null and m.normal_enabled,"actual terry PBR")
				var contact:=ray_hit(towel,Vector3(4.665,1.31,2.563))
				ck(float(contact.y)>=1.267 and float(contact.y)<=1.271,"fold crown contacts rail "+str(contact))
			var pillows:=apt.find_child("BlenderDecorativePillows",true,false) as Node3D
			ck(pillows!=null,"high Blender decorative pillows")
			if pillows:
				var bedding:=pillows.get_parent() as Node3D
				var rig:=bedding.get_node_or_null("Fabric") as Skeleton3D
				ck(rig!=null and rig.get_bone_count()>8,"original pillow and duvet skeleton present")
				var central:=bedding.get_node_or_null("Fabric/Pillowcase_Solid") as MeshInstance3D
				ck(central!=null and central.skin!=null and central.mesh!=null,"original central pressure pillow stays skinned")
				for name in ["CreamUprightLeft","CreamUprightRight","GraphiteThrowLeft","GraphiteThrowRight"]:
					var item:=pillows.find_child(name,true,false) as MeshInstance3D
					ck(item!=null,name+" imported")
					if item:
						var bound: AABB=(bedding.global_transform.affine_inverse()*item.global_transform)*item.get_aabb()
						var end:=bound.end
						ck(bound.position.x>.10 and end.x<1.22 and bound.position.y>.43 and end.y<.89 and bound.position.z>4.94 and end.z<5.29,name+" envelope "+str(bound))
						ck(end.x<.39 if name.ends_with("Left") else bound.position.x>.94,name+" clear of deforming centre")
						var mat:=item.get_active_material(0) as BaseMaterial3D
						ck(mat!=null and mat.albedo_texture!=null and mat.normal_enabled,name+" actual fabric PBR")
						ck(pillows.find_child(name+"Piping",true,false)!=null,name+" separate sewn edge")

		root.remove_child(apt);apt.free()
		await process_frame;await process_frame
	await create_timer(.55).timeout
	print("FITTING QA ",checks-failed,"/",checks," passed")
	quit(1 if failed>0 else 0)
