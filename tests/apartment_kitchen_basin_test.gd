extends SceneTree
# Real downward rays on the kitchen basin geometry, in Scullery-local
# coordinates; no collision surrogate and no camera illusion.
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
var triangles:Array=[]
var checks:=0
var failed:=0
var enforce:=true
func _initialize():call_deferred("_run")
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",msg)
func collect(root_node:Node3D):
	triangles.clear()
	var inv:=root_node.global_transform.affine_inverse()
	for mesh:MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or not mesh.is_visible_in_tree():continue
		var tf:=inv*mesh.global_transform
		for surf in mesh.mesh.get_surface_count():
			var a:Array=mesh.mesh.surface_get_arrays(surf)
			var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var mat:=mesh.get_active_material(surf)
			var label:=str(mesh.name)+"/"+(mat.resource_name if mat else "")
			var n:=idx.size() if not idx.is_empty() else verts.size()
			for i in range(0,n,3):
				var aa:=tf*verts[idx[i] if not idx.is_empty() else i]
				var bb:=tf*verts[idx[i+1] if not idx.is_empty() else i+1]
				var cc:=tf*verts[idx[i+2] if not idx.is_empty() else i+2]
				if maxf(aa.y,maxf(bb.y,cc.y))<.64 or minf(aa.y,minf(bb.y,cc.y))>.92:continue
				triangles.append([aa,bb,cc,label,minf(aa.x,minf(bb.x,cc.x)),maxf(aa.x,maxf(bb.x,cc.x)),minf(aa.z,minf(bb.z,cc.z)),maxf(aa.z,maxf(bb.z,cc.z))])
func hit(ray:Vector3)->Dictionary:
	var y:float=-INF
	var label:=""
	for t:Array in triangles:
		if ray.x<t[4]-.00001 or ray.x>t[5]+.00001 or ray.z<t[6]-.00001 or ray.z>t[7]+.00001:continue
		# Scale the local test to millimetres: the engine epsilon otherwise
		# skips genuine millimetre-sized steel perforation triangles.
		var point:Variant=Geometry3D.ray_intersects_triangle(Vector3.ZERO,Vector3.DOWN,(t[0]-ray)*1000.,(t[1]-ray)*1000.,(t[2]-ray)*1000.)
		if point is Vector3 and ray.y+point.y/1000.>y:y=ray.y+point.y/1000.;label=t[3]
	return {"y":y,"label":label}
func _run():
	var args:=OS.get_cmdline_user_args()
	enforce=not args.has("diagnostic")
	var report:Dictionary={}
	for tier:String in ["starter","middle","high"]:
		var apt:=Assembly.create(StringName(tier));apt.set_meta("pc_setup",{})
		for name in ["Player","Work"]:
			var n:=apt.get_node_or_null(name)
			if n!=null:apt.remove_child(n);n.free()
		root.add_child(apt);await process_frame
		var sc:=apt.get_node("Kitchen/Scullery") as Node3D
		collect(sc)
		var center:=Vector3(.498,.91,.306) if tier=="high" else Vector3(.455,.885,.328)
		var summary:Dictionary={}
		var bad:Array=[]
		var rays:=0
		for x in range(-4,5):
			for z in range(-4,5):
				var h:=hit(center+Vector3(x*.038,0,z*.033))
				rays+=1
				var label:=String(h.label)
				summary[label]=int(summary.get(label,0))+1
				var acceptable:=label.contains("basin") or label.contains("nickel") or label.contains("brushed") or label.contains("drain") or label.contains("steel") or label.contains("Basin") or label.contains("Strainer") or label.contains("Drain")
				var depth:float=float(h.y)
				var good:=acceptable and depth>.665 and depth<(.892 if tier=="high" else .866)
				if not good:bad.append({"x":x,"z":z,"hit":h})
				if enforce:ck(good,tier+" cavity "+str([x,z])+" "+str(h))

		var strainer_checks:=0
		if tier=="high" and enforce:
			var sink:=sc.find_child("BlenderKitchenCompositeSink",true,false)
			ck(sink!=null,"high actual Blender composite sink")
			if sink:
				var body:=sink.find_child("KitchenBasinComposite",true,false) as MeshInstance3D
				ck(body!=null and body.mesh!=null,"closed composite shell")
				if body:
					var mat:=body.get_active_material(0) as BaseMaterial3D
					ck(mat!=null and mat.albedo_texture!=null and mat.normal_enabled,"actual composite PBR")
				var basket:=sink.find_child("KitchenDrainStrainer",true,false) as MeshInstance3D
				ck(basket!=null and basket.mesh!=null,"separate perforated strainer")
				for j in 12:
					var slot:=TAU*(j*10.+3.5)/120.
					var solid:=TAU*(j*10.+.73)/120.
					for sample_data in [[slot,true],[solid,false]]:
						var angle:float=sample_data[0]
						var open_slot:bool=sample_data[1]
						var pos:=Vector3(.498+.0163*cos(angle),.91,.306+.012+.0163*sin(angle))
						var h:=hit(pos)
						if open_slot:
							ck(String(h.label).contains("KitchenDrainRecess") and float(h.y)<.704,"true strainer perforation "+str(h))
						else:
							ck(String(h.label).contains("KitchenDrainStrainer") and float(h.y)>.708,"metal strainer solid share "+str(h))
						strainer_checks+=1
		elif enforce:
			var sink:=sc.find_child("BlenderLowerStainlessSink",true,false)
			ck(sink!=null,tier+" actual Blender pressed stainless sink")
			if sink:
				var body:=sink.find_child("LowKitchenBasinStainless",true,false) as MeshInstance3D
				ck(body!=null and body.mesh!=null,"closed thin stainless shell")
				if body:
					var mat:=body.get_active_material(0) as BaseMaterial3D
					ck(mat!=null and mat.normal_enabled and mat.normal_texture!=null and mat.metallic>.65,"actual brushed metal surface")
				var basket:=sink.find_child("LowKitchenDrainStrainer",true,false) as MeshInstance3D
				ck(basket!=null and basket.mesh!=null,"separate 12-slot perforated strainer")
				for j in 12:
					var slot:=TAU*(j*10.+3.5)/120.
					var solid:=TAU*(j*10.+.73)/120.
					for sample_data in [[slot,true],[solid,false]]:
						var angle:float=sample_data[0]
						var open_slot:bool=sample_data[1]
						var pos:=Vector3(.455+.017+.019*cos(angle),.885,.328-.024+.019*sin(angle))
						var h:=hit(pos)
						if open_slot:ck(String(h.label).contains("LowKitchenDrainRecess") and float(h.y)<.713,tier+" true strainer perforation "+str(h))
						else:ck(String(h.label).contains("LowKitchenDrainStrainer") and float(h.y)>.715,tier+" strainer metal "+str(h))
						strainer_checks+=1

		report[tier]={"rays":rays,"hit_distribution":summary,"blocked_or_invalid":bad,"triangles_scanned":triangles.size(),"strainer_checks":strainer_checks}

		print("KITCHEN BASIN ",tier," rays=",rays," invalid=",bad.size()," hits=",summary," first_invalid=",bad.slice(0,5))
		root.remove_child(apt);apt.free();await process_frame;await process_frame
	if not args.is_empty() and args[0]!="enforce":
		var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	await create_timer(.55).timeout
	print("KITCHEN QA ",checks-failed,"/",checks," checks")
	quit(1 if failed>0 else 0)
