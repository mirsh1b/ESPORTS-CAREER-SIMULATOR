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
	for tier in [&"starter",&"middle"]:
		var apt:=Assembly.create(tier)
		apt.set_meta("pc_setup",{})
		for name in ["Player","Work"]:
			var n:=apt.get_node_or_null(name)
			if n!=null:apt.remove_child(n);n.free()
		root.add_child(apt);await process_frame
		var kettle:=apt.find_child("VintageEnamelKettleVisual",true,false) as Node3D
		ck(kettle!=null,String(tier)+" Blender kettle present")
		if kettle:
			var mesh_bounds:=bounds_of(kettle,kettle)
			ck(mesh_bounds.position.x>=-.135 and mesh_bounds.end.x<=.155 and mesh_bounds.position.z>=-.12 and mesh_bounds.end.z<=.127 and mesh_bounds.end.y<.28,String(tier)+" kettle original envelope "+str(mesh_bounds))
			var body:=kettle.find_child("KettleBody",true,false) as MeshInstance3D
			var lid:=kettle.find_child("KettleLid",true,false) as MeshInstance3D
			var knob:=kettle.find_child("KettleBakeliteKnob",true,false) as MeshInstance3D
			var screw:=kettle.find_child("KettleKnobScrew",true,false) as MeshInstance3D
			ck(body!=null and lid!=null and knob!=null and screw!=null,"body, lid, knob and screw separate")
			if body and lid and knob and screw:
				var box:=bounds_of(body,kettle)
				ck(absf(box.position.y+.874-.875)<.0003,String(tier)+" kettle flat base on actual grate height")
				# Every active body surface maps to a real compatible game material.
				var palette:=[]
				for j in body.mesh.get_surface_count():
					var m:=body.get_active_material(j)
					ck(m!=null,"kettle real material slot")
					if m:palette.append(String(m.resource_name))
					if m is StandardMaterial3D and String(m.resource_name).begins_with("Kettle enamel/"):ck(m.clearcoat_enabled and m.metallic<.1,"enamel is dielectric coat")
					if m is BaseMaterial3D and String(m.resource_name)=="Kettle enamel/berry" and tier==&"middle":ck(m.albedo_color.is_equal_approx(Color("392d57")),"Middle original purple colour exact")
				ck("Kettle enamel/bone" in palette and "Kettle enamel/berry" in palette,"original tier cream and accent retained "+str(palette))
				print("KETTLE ",tier," materials=",palette," bounds=",mesh_bounds)
				lid.hide();knob.hide();screw.hide()
				for x in [-.025,0.,.025]:
					for z in [-.025,0.,.025]:
						var hit:=hit_dist(body,kettle,Vector3(x,.24,z),Vector3.DOWN,.27)
						ck(hit.label=="KettleBody" and float(hit.d)>.216 and float(hit.d)<.242,"true kettle inner cavity "+str(hit))
				lid.show();knob.show();screw.show()
				var spout:=kettle.find_child("KettleSpout",true,false) as MeshInstance3D
				var axis:=Vector3(.003,.016,.001).normalized()
				var opening:=Vector3(.135,.178,.091)
				for side in [-.006,0.,.006]:
					var hit:=hit_dist(spout,kettle,opening+axis*.008+Vector3(side,0,0),-axis,.023)
					ck(hit.label.is_empty(),"real spout opening "+str(hit))
		if tier==&"starter":
			var acc:=apt.find_child("StarterWCAccessoriesVisual",true,false) as Node3D
			ck(acc!=null,"starter accessories present")
			if acc:
				for name in ["AccessoryHolderBackplate","AccessoryRollRod","AccessoryWoundPaper","AccessoryCardboardCore","AccessoryHangingPaper","AccessoryBrushCup","AccessoryBrushHandle","AccessoryBrushTuftArray"]:ck(acc.find_child(name,true,false)!=null,"physical "+name)
				var cup:=acc.find_child("AccessoryBrushCup",true,false)
				var plate:=acc.find_child("AccessoryHolderBackplate",true,false)
				ck(absf(bounds_of(cup,acc).position.y+.884-.001)<.0003,"cup real floor contact")
				ck(bounds_of(plate,acc).end.x>=.110,"holder seats against actual wall")
				for x in [-.014,.014]:
					var hit:=hit_dist(acc,acc,Vector3(x,0,-.051),Vector3.BACK,.102)
					ck(hit.label.is_empty(),"hollow roll core real opening "+str(hit))
				var paper:=acc.find_child("AccessoryHangingPaper",true,false) as MeshInstance3D
				ck(bounds_of(paper,acc).position.y<-.11,"real hanging paper tongue")
				var pm:=paper.get_active_material(0) as BaseMaterial3D
				ck(pm!=null and pm.roughness>.80 and not pm.normal_enabled,"actual matte paper, no former towel texture")
			var shower:=apt.find_child("StarterBathShowerVisual",true,false) as Node3D
			ck(shower!=null,"starter Blender bath mixer and shower")
			if shower:
				var shell_box:=bounds_of(shower,shower)
				ck(shell_box.position.x>-.40 and shell_box.end.x<.15 and shell_box.position.y>-.25 and shell_box.end.y<1.04 and shell_box.end.z<.101,"shower original physical envelope "+str(shell_box))
				for name in ["StarterShowerMixerBody","StarterShowerBathSpout","StarterShowerFlexibleHose","StarterShowerHolderRosette","StarterShowerHandsetGrip","StarterShowerSprayFace","StarterShowerNozzleArray","StarterShowerSprayShell"]:ck(shower.find_child(name,true,false)!=null,"physical "+name)
				var wall:=shower.find_child("StarterShowerWallRosette",true,false)
				var holder:=shower.find_child("StarterShowerHolderRosette",true,false)
				ck(absf(bounds_of(wall,shower).end.z-.099)<.001,"mixer wall contact")
				ck(absf(bounds_of(holder,shower).end.z-.099)<.001,"holder wall contact")
				var hose:=shower.find_child("StarterShowerFlexibleHose",true,false)
				var hose_box:=bounds_of(hose,shower)
				ck(hose_box.position.y<-.205 and hose_box.end.y>.775,"hose reaches both actual fittings")
				var fa:=Vector3(0,-.57,-.82).normalized()
				var center:=Vector3(-.31,.967,-.071)+fa*.065
				var uu:=Vector3.RIGHT
				var vv:=fa.cross(uu).normalized()
				for row in [[1,0.],[6,.012],[12,.024],[24,.037]]:
					for j in int(row[0]):
						var angle:=TAU*float(j)/float(row[0])+.19*float(int(row[0])%2)
						var nozzle:Vector3=center+uu*(float(row[1])*cos(angle))+vv*(float(row[1])*sin(angle))
						var hit:=hit_dist(shower,shower,nozzle+fa*.009,-fa,.017)
						ck(hit.label.is_empty(),"true spray bore through nozzle and plate "+str(row)+"/"+str(j)+" "+str(hit))
		root.remove_child(apt);apt.free();await process_frame;await process_frame
	await create_timer(.30).timeout
	print("SMALL PROPS QA ",checks-failed,"/",checks," passed")
	quit(1 if failed>0 else 0)


