extends SceneTree
## Native apartment lighting regression. No career/save, UI, street simulation,
## extra fixture or replacement geometry. Production Assembly and light API.
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const Spec=preload("res://apartment_preview/tiers/spec.gd")
const WindowLight=preload("res://apartment_preview/art/window_light.gd")
var checks:=0
var failed:=0
var results:Dictionary={}
func _initialize():call_deferred("_run")
func _check(ok:bool,label:String):
	checks+=1
	if not ok:failed+=1;printerr("FAIL ",label)
func _near(a:float,b:float,tol:=.00001)->bool:return absf(a-b)<=tol
func _sky(lighting:Node,zone:String)->float:return (lighting.daylight[zone].sky as Light3D).light_energy
func _wash(lighting:Node,zone:String)->float:return (lighting.daylight[zone].wash as Light3D).light_energy
func _phase(lighting:Node,phase:StringName):
	var street:=lighting.get_node_or_null("Street")
	if street:street.set_preview_phase(phase)
	else:lighting.set_sky_phase(phase)
func _lamps(lighting:Node,zone:String)->Array[Light3D]:
	var out:Array[Light3D]=[]
	var state:Dictionary=lighting.circuits[zone]
	if state.has("light_group"):
		for entry in state.light_group:out.append(entry.source)
	else:
		for entry in state.power:out.append(entry.light)
	return out
func _nominal(lighting:Node,zone:String)->Array[float]:
	var out:Array[float]=[]
	var state:Dictionary=lighting.circuits[zone]
	if state.has("light_group"):
		for entry in state.light_group:out.append(entry.power)
	else:
		for entry in state.power:out.append(entry.energy)
	return out
func _verify_circuit(lighting:Node,zone:String,on:bool,label:String):
	var state:Dictionary=lighting.circuits[zone]
	_check(state.on==on,label+" latch")
	_check(_near(state.filament,1. if on else 0.),label+" settled filament")
	var lamps:=_lamps(lighting,zone)
	var nom:=_nominal(lighting,zone)
	for i in lamps.size():
		_check(_near(lamps[i].light_energy,nom[i] if on else 0.),label+" nominal energy "+str(i))
		_check(lamps[i].visible==on,label+" independent visibility "+str(i))
func _run():
	var args:=OS.get_cmdline_user_args()
	for tier in [&"starter",&"middle",&"high"]:
		var pre:=checks
		var vp:=SubViewport.new();vp.disable_3d=true;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;root.add_child(vp)
		var a:=Assembly.create(tier)
		if a==null:_check(false,str(tier)+" assembly");vp.queue_free();continue
		a.set_meta("pc_setup",{})
		for label in ["Player","Work"]:
			var n:=a.get_node_or_null(label)
			if n:a.remove_child(n);n.free()
		vp.add_child(a)
		await process_frame
		var light:=a.get_node("Lighting")
		var street:=light.get_node_or_null("Street")
		_check(street!=null,str(tier)+" production exterior")
		_check(light.daylight.size()==2,str(tier)+" exactly two aperture controls")
		var sun:=light.get_node("LowSun" if tier==&"starter" else "DiffuseWinterSun") as DirectionalLight3D
		_phase(light,&"day")
		light.set_curtain("room",0.);light.set_curtain("kitchen",0.);light.set_window("room",0.);light.set_window("kitchen",0.)
		var noon:float=_sky(light,"room")
		var other:float=_sky(light,"kitchen")
		var noon_wash:float=_wash(light,"room")
		var t:Dictionary=light.daylight.room.transfer
		var other_t:Dictionary=light.daylight.kitchen.transfer
		var transfer_names:=["broad","floor","ceiling","far"]
		var noon_transfer:Dictionary={}
		var other_transfer:Dictionary={}
		for key:String in transfer_names:
			var l:Light3D=t[key]
			noon_transfer[key]=l.light_energy
			other_transfer[key]=other_t[key].light_energy
			_check(l.light_energy>0. and l.visible,str(tier)+" physical transfer "+key)
			_check(l.light_specular==0. and l.light_cull_mask==1,str(tier)+" diffuse-only indoor transfer "+key)
			_check(l.shadow_enabled==(key=="broad"),str(tier)+" one area shadow map "+key)
		_check(t.broad.shadow_bias>=.06 and t.broad.shadow_normal_bias>=.8,str(tier)+" stable area shadow bias")
		_check(t.broad.light_size>.0 and _near(t.broad.shadow_blur,2.2) if tier==&"high" else _near(t.broad.light_size,0.) and _near(t.broad.shadow_blur,3.2),str(tier)+" measured aperture shadow filter")
		if tier!=&"high":
			for prop:Dictionary in t.broad.get_property_list():
				if prop.name=="shadow_caster_mask":
					_check(int(t.broad.get("shadow_caster_mask"))==1,str(tier)+" indoor aperture caster mask")
					break
		_check(noon>0. and other>0. and noon_wash>0.,str(tier)+" day aperture positive")
		_check(sun.visible,str(tier)+" direct daytime sun")
		# Every time boundary and exact reopening. These are native street controls.
		for value in [[720,&"day"],[1019,&"day"],[1020,&"sunset"],[1139,&"sunset"],[1140,&"evening"],[1319,&"evening"],[1320,&"night"],[1440,&"night"],[359,&"night"],[360,&"dawn"],[479,&"dawn"],[480,&"day"]]:
			if street:street.set_clock_minute(value[0]);_check(street.phase==value[1],str(tier)+" clock phase "+str(value[0]))
			else:_phase(light,value[1])
			var power:=_sky(light,"room")
			_check(_near(power,noon) if value[1]==&"day" else power>0. and power<noon,str(tier)+" clock irradiance "+str(value[0]))
			_check(sun.visible==(value[1] not in [&"night",&"evening"]),str(tier)+" sun phase "+str(value[0]))
			for key:String in transfer_names:
				var l:Light3D=t[key]
				var daylight_phase:bool=value[1] not in [&"night",&"evening"]
				_check(l.visible==daylight_phase,str(tier)+" local return phase "+key+" "+str(value[0]))
				_check(_near(l.light_energy,float(noon_transfer[key])) if value[1]==&"day" else (l.light_energy>0. and l.light_energy<float(noon_transfer[key]) if daylight_phase else _near(l.light_energy,0.)),str(tier)+" local return power "+key+" "+str(value[0]))
		_phase(light,&"day")
		light.set_curtain("room",1.)
		_check(_sky(light,"room")<noon*.02,str(tier)+" closed curtain <=2%")
		_check(_wash(light,"room")<noon_wash*.02,str(tier)+" closed bounce <=2%")
		_check(_near(_sky(light,"kitchen"),other),str(tier)+" no leakage into other zone state")
		for key:String in transfer_names:
			_check(_near(t[key].light_energy,0.) and not t[key].visible,str(tier)+" closed curtain shuts transfer "+key)
			_check(_near(other_t[key].light_energy,other_transfer[key]),str(tier)+" closed room does not dim kitchen transfer "+key)
		light.set_window("room",1.)
		_check(_sky(light,"room")<noon*.02,str(tier)+" open pane behind closed curtain does not leak")
		for key:String in transfer_names:_check(_near(t[key].light_energy,0.),str(tier)+" closed fabric masks aperture "+key)
		light.set_curtain("room",0.)
		_check(_sky(light,"room")>noon,str(tier)+" open pane adds only local daylight")
		light.set_window("room",0.)
		_check(_near(_sky(light,"room"),noon),str(tier)+" exact reopening")
		for key:String in transfer_names:_check(_near(t[key].light_energy,noon_transfer[key]),str(tier)+" exact transfer reopening "+key)
		light.set_curtain("room",NAN);light.set_window("room",INF)
		_check(_near(_sky(light,"room"),noon),str(tier)+" invalid fractions ignored")
		light.set_curtain("unknown",.8);light.set_window("unknown",.8)
		_check(_near(_sky(light,"kitchen"),other),str(tier)+" unknown zone ignored")
		# Decorative fills are phase-coupled once, not multiplied on each revisit.
		var day_practical:Array[float]=[]
		for entry in light.practicals:day_practical.append(entry.light.light_energy)
		_check(day_practical.size()>=2,str(tier)+" existing decorative practicals captured")
		for phase in [&"night",&"day",&"sunset",&"dawn",&"day"]:_phase(light,phase)
		for i in day_practical.size():_check(_near(light.practicals[i].light.light_energy,day_practical[i]),str(tier)+" non-cumulative decorative gain "+str(i))
		# Verify native latch API, animation settlement, and every circuit light.
		var snap:Dictionary=light.get_tier_snapshot()
		var off:Dictionary=snap.duplicate(true)
		if off.has("switches"):
			for zone in off.switches:off.switches[zone]=false
			off.sconce=false
		else:
			for zone in off:off[zone]=false
		light.restore_tier_snapshot(off)
		for zone in ["room","kitchen","hall","bath"]:_verify_circuit(light,zone,false,str(tier)+" snapshot off "+zone)
		light.apt_interact(null,"light_room")
		await create_timer(.30).timeout
		_verify_circuit(light,"room",true,str(tier)+" interact room on")
		for zone in ["kitchen","hall","bath"]:_verify_circuit(light,zone,false,str(tier)+" room independent "+zone)
		light.apt_interact(null,"light_room")
		await create_timer(.35).timeout
		_verify_circuit(light,"room",false,str(tier)+" interact room off")
		_check(not light.is_physics_processing(),str(tier)+" no idle per-frame rocker")
		_phase(light,&"night")
		for zone in ["room","kitchen","hall","bath"]:_verify_circuit(light,zone,false,str(tier)+" night no forced switch "+zone)
		light.restore_tier_snapshot(snap)
		for zone in ["room","kitchen","hall","bath"]:
			_verify_circuit(light,zone,true,str(tier)+" restored "+zone)
			for lamp in _lamps(light,zone):
				if lamp is SpotLight3D and lamp.shadow_enabled:
					_check(lamp.shadow_bias>=(.0599 if zone=="bath" else .0399) and lamp.shadow_normal_bias>=(.80 if zone=="bath" else .70),str(tier)+" stable fixture shadow "+zone)
					_check(lamp.light_size>=.1199,str(tier)+" real diffuser soft shadow "+zone)
		_check(light.get_tier_snapshot()==snap,str(tier)+" snapshot exact roundtrip")
		# PC light remains entirely gated by power/output, not room brightness.
		light.set_pc_power(false);light.set_monitor_output(1.)
		_check(not light.lcd.visible and _near(light.lcd.light_energy,0.),str(tier)+" monitor dark while off")
		light.set_pc_power(true);light.set_monitor_output(.5)
		var half:float=light.lcd.light_energy
		_check(half>0. and light.lcd.visible,str(tier)+" display half output")
		light.set_monitor_output(1.)
		_check(_near(light.lcd.light_energy,2.*half),str(tier)+" display proportional output")
		light.set_pc_power(false)
		_check(_near(light.lcd.light_energy,0.) and not light.lcd.visible,str(tier)+" power off clears spill")
		for probe in light.reflections.values():_check(probe.update_mode==ReflectionProbe.UPDATE_ONCE,str(tier)+" no continuous probe")
		var env:Environment=light.get_node("WinterSky" if tier==&"starter" else "NorthSky").environment
		_check(not env.sdfgi_enabled and not env.volumetric_fog_enabled,str(tier)+" no new costly GI/fog")
		_check(env.tonemap_mode==Environment.TONE_MAPPER_ACES and _near(env.tonemap_white,6.),str(tier)+" contrast-calibrated tonemap")
		results[str(tier)]={"checks":checks-pre,"day_room":noon,"day_kitchen":other,"day_bounce":noon_wash,"phase_count":12,"decoratives":day_practical.size(),"probes":light.reflections.size()}
		root.remove_child(vp);vp.free();await process_frame;await process_frame
		print("PHOTOMETRIC ",tier," checks=",checks-pre," cumulative_failed=",failed)
	results["total"]={"checks":checks,"failed":failed}
	if not args.is_empty():
		var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(results,"\t"))
	await create_timer(.55).timeout
	print("PHOTOMETRIC TEST ",checks-failed,"/",checks," passed")
	quit(0 if failed==0 else 1)
