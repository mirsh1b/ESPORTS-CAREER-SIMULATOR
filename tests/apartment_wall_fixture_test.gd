extends SceneTree
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
var checks:=0
var failures:Array[String]=[]
var out:= {}
func _initialize():call_deferred("_run")
func ck(x:bool,label:String):
	checks+=1
	if not x:failures.append(label);printerr("FAIL "+label)
func _material_roles(root_node:Node,material:Material)->int:
	var count:=0
	for child:Node in root_node.find_children("*","MeshInstance3D",true,false):
		var m:=child as MeshInstance3D
		for i:int in m.mesh.get_surface_count():
			if m.get_active_material(i)==material:count+=1
	return count
func _fixture_no_new_physics(root_node:Node)->bool:
	return root_node.find_children("*","CollisionShape3D",true,false).is_empty() and root_node.find_children("*","Light3D",true,false).is_empty()
func _run():
	var args:=OS.get_cmdline_user_args()
	for tier:String in ["middle","high"]:
		var vp:=SubViewport.new();vp.disable_3d=true;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;root.add_child(vp)
		var a:=Assembly.create(StringName(tier));a.set_meta("pc_setup",{})
		for label:String in ["Player","Work"]:
			var n:=a.get_node_or_null(label)
			if n:a.remove_child(n);n.free()
		vp.add_child(a);await process_frame
		var l:=a.get_node("Lighting")
		var result:Dictionary={}
		for zone:String in ["room","kitchen","hall","bath"]:
			var state:Dictionary=l.circuits[zone]
			var key:=state.rocker as Node3D
			var plate:=key.get_parent()
			var frame:=plate.get_node_or_null("AuthoredSwitchFrame")
			ck(key.has_meta("wall_fixture") and frame!=null,tier+"/"+zone+" authored moving switch and frame")
			ck(key.name=="Rocker",tier+"/"+zone+" existing rocker node identity")
			ck(key.position.distance_to(Vector3(0,0,.024))<.000001,tier+"/"+zone+" exact rotation pivot")
			ck(_fixture_no_new_physics(key) and _fixture_no_new_physics(frame),tier+"/"+zone+" no added collider or light")
			ck(_material_roles(key,state.locator)>0,tier+"/"+zone+" exact original locator material")
			var position:Vector3=state.target
			var approach:Vector3=state.approach
			var normal:Vector3=state.normal
			for desired:bool in [false,true,false,true]:
				l.set_circuit(zone,desired)
				await create_timer(.28).timeout
				await physics_frame
				ck(state.on==desired,tier+"/"+zone+" latch")
				ck(absf(state.filament-(1. if desired else 0.))<.001,tier+"/"+zone+" settled filament")
				ck(absf(key.rotation.x-(-.168 if desired else .168))<.001,tier+"/"+zone+" original rocker movement")
				ck(absf(state.locator.emission_energy_multiplier-(0. if desired else .235))<.001,tier+"/"+zone+" original locator state")
				ck(key.position.distance_to(Vector3(0,0,.024))<.000001 and state.target==position and state.approach==approach and state.normal==normal,tier+"/"+zone+" original interaction anchor unchanged")
			result[zone]={"pivot":[key.position.x,key.position.y,key.position.z],"target":[position.x,position.y,position.z],"role":_material_roles(key,state.locator)}
		var room:=a.get_node("Room")
		var sconce:=a.find_child("AuthoredWallFixture_"+tier+"_reading_sconce",true,false) as Node3D
		ck(sconce!=null,tier+" installed original sconce visual")
		if sconce:
			var material:StandardMaterial3D=room.get_node("Interior").palette.get_surface("bulb") if tier=="middle" else room._mats.get_surface("opal")
			var anchor:=Vector3(1.655,1.31,4.105) if tier=="middle" else Vector3(3.496,1.32,.825)
			ck(sconce.global_position.distance_to(anchor)<.00001,tier+" exact original sconce anchor")
			ck(_material_roles(sconce,material)>0,tier+" exact original dynamic opal material")
			ck(_fixture_no_new_physics(sconce),tier+" sconce no new collider/light")
			for desired:bool in [true,false,true,false]:
				l.set_circuit("bed",desired)
				await create_timer(.27).timeout
				ck(l.circuits.bed.on==desired,tier+" reading latch")
				ck(absf(material.emission_energy_multiplier-(1.36 if tier=="middle" else 1.15))<.001 if desired else material.emission_energy_multiplier<.001,tier+" opal emission follows bed switch")
				ck(l.circuits.bed.key.visible==desired,tier+" original reading light visibility")
			result["sconce"]={"anchor":[anchor.x,anchor.y,anchor.z],"roles":_material_roles(sconce,material)}
		out[tier]=result
		vp.remove_child(a);a.free();root.remove_child(vp);vp.free();await process_frame;await process_frame
	if not args.is_empty():
		var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures,"data":out},"\t"));f.close()
	await create_timer(.55).timeout
	print("WALL FIXTURE ",checks-failures.size(),"/",checks," passed")
	quit(0 if failures.is_empty() else 2)
