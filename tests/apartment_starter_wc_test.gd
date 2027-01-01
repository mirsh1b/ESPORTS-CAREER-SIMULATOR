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
	var apt:=Assembly.create(&"starter")
	apt.set_meta("pc_setup",{})
	for name in ["Player","Work"]:
		var n:=apt.get_node_or_null(name)
		if n!=null:apt.remove_child(n);n.free()
	root.add_child(apt);await process_frame
	var wc:=require(apt,"StarterWCVisual",Vector3(6.10,.0,3.966),Vector3(6.795,.86,4.38),["StarterWCCeramic","StarterWCRearShelf","StarterWCSeat","StarterWCLid","StarterWCLidHinge","StarterWCWater","StarterWCTrap","StarterCisternShell","StarterCisternLid","StarterFlushKnobCap"])
	if wc:
		var ceramic:=wc.find_child("StarterWCCeramic",true,false)
		ck(absf(mesh_bounds(ceramic).position.y-.002)<.001,"pedestal sits at floor")
		var lid:=wc.find_child("StarterWCLid",true,false) as MeshInstance3D
		for x in [-.09,-.03,.03,.09]:
			for z in [-.06,0.,.06]:
				var hit:=ray_hit(wc,Vector3(6.373+x,.68,4.173+z))
				ck(hit.label=="StarterWCLid" and float(hit.y)>.424,"real closed lid "+str(hit))
		lid.hide()
		for x in [-.09,-.03,.03,.09]:
			for z in [-.06,0.,.06]:
				var hit:=ray_hit(wc,Vector3(6.373+x,.68,4.173+z))
				ck(String(hit.label).begins_with("StarterWCCeramic") or String(hit.label).begins_with("StarterWCWater") or String(hit.label).begins_with("StarterWCTrap"),"real cavity "+str(hit))
				ck(float(hit.y)<.394 and float(hit.y)>.15,"true cavity depth "+str(hit))
		lid.show()
		var tank:=wc.find_child("StarterCisternShell",true,false)
		var tanklid:=wc.find_child("StarterCisternLid",true,false) as MeshInstance3D
		ck(mesh_bounds(tank).position.y<.401 and mesh_bounds(tank).end.y>.77,"cistern sits on shelf")
		for z in [-.10,.0,.10]:
			var hit:=ray_hit(wc,Vector3(6.69,.99,4.173+z))
			ck(hit.label=="StarterCisternLid" or String(hit.label).begins_with("StarterFlushKnob"),"cistern closed cover "+str(hit))
		tanklid.hide()
		for z in [-.10,-.05,.05,.10]:
			var hit:=ray_hit(wc,Vector3(6.69,.99,4.173+z))
			ck(float(hit.y)<.74 and float(hit.y)>.4,"true cistern cavity "+str(hit))
		tanklid.show()
		var found:=0
		for node:CollisionShape3D in apt.find_children("*","CollisionShape3D",true,false):
			if String(node.name) in ["WC","Cistern"] and node.shape is BoxShape3D:found+=1
		ck(found==2,"both existing exact WC collisions preserved "+str(found))
	root.remove_child(apt);apt.free();await process_frame;await process_frame;await create_timer(.30).timeout
	print("STARTER WC QA ",checks-failed,"/",checks," passed")
	quit(1 if failed>0 else 0)
