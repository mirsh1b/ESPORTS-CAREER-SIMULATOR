extends SceneTree
# Confirm actual loaded ceramics cover their open cavity, not cabinetry.
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
var checks:=0
var failures:=0
var triangles:Array=[]
func _initialize():call_deferred("_run")
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func collect(root_node:Node):
	for mesh:MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or not mesh.is_visible_in_tree():continue
		for surf in mesh.mesh.get_surface_count():
			var a:Array=mesh.mesh.surface_get_arrays(surf)
			var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var mat:=mesh.get_active_material(surf)
			var label:=str(mesh.name)+"/"+(mat.resource_name if mat else "")
			var n:=idx.size() if not idx.is_empty() else verts.size()
			for i in range(0,n,3):
				var aa:=mesh.global_transform*verts[idx[i] if not idx.is_empty() else i]
				var bb:=mesh.global_transform*verts[idx[i+1] if not idx.is_empty() else i+1]
				var cc:=mesh.global_transform*verts[idx[i+2] if not idx.is_empty() else i+2]
				if maxf(aa.y,maxf(bb.y,cc.y))<.25 or minf(aa.y,minf(bb.y,cc.y))>1.05:continue
				triangles.append([aa,bb,cc,label,minf(aa.x,minf(bb.x,cc.x)),maxf(aa.x,maxf(bb.x,cc.x)),minf(aa.z,minf(bb.z,cc.z)),maxf(aa.z,maxf(bb.z,cc.z))])
func hit(ray:Vector3)->Dictionary:
	var y:float=-INF
	var label:=""
	for t:Array in triangles:
		if ray.x<t[4]-.00001 or ray.x>t[5]+.00001 or ray.z<t[6]-.00001 or ray.z>t[7]+.00001:continue
		var point:Variant=Geometry3D.ray_intersects_triangle(Vector3.ZERO,Vector3.DOWN,(t[0]-ray)*1000.,(t[1]-ray)*1000.,(t[2]-ray)*1000.)
		if point is Vector3 and ray.y+point.y/1000.>y:
			y=ray.y+point.y/1000.
			label=t[3]
	return {"y":y,"label":label}
func _run():
	var apt:=Assembly.create(&"high")
	ck(apt!=null,"high real assembly")
	apt.set_meta("pc_setup",{})
	for label in ["Player","Work"]:
		var x:=apt.get_node_or_null(label)
		if x!=null:apt.remove_child(x);x.free()
	root.add_child(apt)
	var wet:=apt.get_node("Shell/WetRoom")
	ck(wet.has_node("BlenderVanityBasin"),"actual imported sink")
	ck(wet.has_node("BlenderWallHungWC"),"actual imported toilet")
	for data in [["Vanity",Vector3(.580,.583,.380),Vector3(4.778,.501,3.892)],["Toilet",Vector3(.428,.580,.538),Vector3(5.608,.322,3.792)]]:
		var body:=wet.get_node(data[0]) as StaticBody3D
		var shape:=body.get_child(0) as CollisionShape3D
		ck(body.position.is_equal_approx(data[2]) and (shape.shape as BoxShape3D).size.is_equal_approx(data[1]),data[0]+" original collar exact")
	collect(wet)
	var lid:=wet.find_child("WCLid",true,false) as MeshInstance3D
	ck(lid!=null and lid.is_visible_in_tree(),"WC separate lid closed in gameplay")
	for x in [-.08,0.,.08]:
		for z in [-.06,.02,.10]:
			var closed_hit:=hit(Vector3(5.608+x,.625,3.771+z))
			ck(String(closed_hit.label).contains("WCLid") and float(closed_hit.y)>.48,"closed lid covers ceramic "+str(closed_hit))
	# Test actual underlying ceramic cavity separately, after hiding only
	# the lid on this disposable QA instance. No gameplay change.
	if lid:lid.hide()
	triangles.clear()
	collect(wet)
	for xi in range(-4,5):
		for zi in range(-3,4):
			if pow(xi/4.5,2)+pow(zi/3.5,2)>.8:continue
			var x:=float(xi)*.037
			var z:=float(zi)*.033
			var h:=hit(Vector3(4.791+x,.835,3.856+z))
			var label:String=h.label
			ck(label.contains("BasinCeramic") or label.contains("BasinDrain"),"sink ray "+str([xi,zi])+" "+label)
			ck(float(h.y)<.8265 and float(h.y)>.640,"sink depth "+str(h))
	for xi in range(-3,4):
		for zi in range(-4,5):
			if pow(xi/3.5,2)+pow(zi/4.5,2)>.7:continue
			var h:=hit(Vector3(5.608+float(xi)*.034,.58,3.771+float(zi)*.036))
			var label:String=h.label
			ck(label.contains("WCCeramic") or label.contains("WCWater") or label.contains("WCTrap"),"WC cavity ray "+str([xi,zi])+" "+label)
			ck(float(h.y)<.456 and float(h.y)>.19,"WC depth "+str(h))
	print("VANITY + WC QA ",checks," checks, ",failures," failures, ",triangles.size()," inspected triangles")
	apt.free()
	quit(1 if failures>0 else 0)

