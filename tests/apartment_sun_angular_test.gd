extends SceneTree
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const WindowLight=preload("res://apartment_preview/art/window_light.gd")
var checks:=0
var failed:Array[String]=[]
func _initialize():call_deferred("_run")
func ck(x:bool,label:String):
	checks+=1
	if not x:failed.append(label);printerr("FAIL "+label)
func _run():
	var args:=OS.get_cmdline_user_args()
	var result:Dictionary={}
	for tier:String in ["starter","middle","high"]:
		var vp:=SubViewport.new();vp.disable_3d=true;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;root.add_child(vp)
		var a:=Assembly.create(StringName(tier));a.set_meta("pc_setup",{})
		for label:String in ["Player","Work"]:
			var n:=a.get_node_or_null(label)
			if n:a.remove_child(n);n.free()
		vp.add_child(a);await process_frame
		var lighting:=a.get_node("Lighting")
		var street:=lighting.get_node("Street")
		var sun:=lighting.get_node("LowSun" if tier=="starter" else "DiffuseWinterSun") as DirectionalLight3D
		var report:Dictionary={}
		for phase:StringName in [&"dawn",&"day",&"sunset",&"evening",&"night"]:
			street.set_preview_phase(phase)
			var expected:=1.20 if tier=="high" else (1.85 if phase==&"day" else 1.55)
			ck(absf(sun.light_angular_distance-expected)<.00001,tier+"/"+str(phase)+" high-only soft angle")
			ck(sun.shadow_enabled,tier+"/"+str(phase)+" shadows retained")
			ck(sun.visible==(phase not in [&"evening",&"night"]),tier+"/"+str(phase)+" sun phase visibility")
			var solar_access:=float({"starter":.38,"middle":.53,"high":.78}[tier])
			var energy:float=(2.06 if tier=="high" else 2.40)*float(WindowLight.POWER[phase])*solar_access
			ck(absf(sun.light_energy-energy)<.00001,tier+"/"+str(phase)+" unchanged direct sun energy")
			report[str(phase)]={"angle":sun.light_angular_distance,"energy":sun.light_energy,"visible":sun.visible,"shadows":sun.shadow_enabled}
		result[tier]=report
		vp.remove_child(a);a.free();root.remove_child(vp);vp.free();await process_frame;await process_frame
	if not args.is_empty():
		var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failed,"data":result},"\t"));f.close()
	await create_timer(.55).timeout
	print("SUN ANGLE ",checks-failed.size(),"/",checks," passed")
	quit(0 if failed.is_empty() else 2)
