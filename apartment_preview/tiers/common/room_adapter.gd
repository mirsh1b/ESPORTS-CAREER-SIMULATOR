extends "res://apartment_preview/room/room.gd"
## Fixtures keep their original, calibrated proportion and collider. Their
## local design coordinates are distinct from the new floor plan. Architecture,
## passive interiors and high-tier electronics are authored independently.
const Spec := preload("res://apartment_preview/tiers/spec.gd")
const WindowFit := preload("res://apartment_preview/tiers/common/room_window.gd")
var tier_id := Spec.MIDDLE
var _rules:Dictionary
var _desk_frame:Node3D
var _bed_frame:Node3D
var _window_frame:Node3D
var _medial:=false
var _bed_mats:Palette

func _fixture(label:String,matrix:Transform3D) -> Node3D:
	var root:=Node3D.new()
	root.name=label
	root.transform=matrix
	add_child(root)
	return root

func _bring(name_path:String) -> Script:
	if ResourceLoader.exists(name_path,"Script"):
		return ResourceLoader.load(name_path,"Script") as Script
	return null

func _ready() -> void:
	_rules=Spec.get_spec(tier_id)
	_medial=tier_id==Spec.MIDDLE
	if _medial:
		var material_code:=_bring("res://apartment_preview/tiers/middle/workstation_materials.gd")
		if is_instance_valid(material_code) and material_code.can_instantiate():
			var palette:Variant=material_code.new()
			if palette is Palette:_mats=palette
	_mats.prepare()
	_style()
	if _medial:
		var design:=_bring("res://apartment_preview/tiers/middle/workstation.gd")
		if is_instance_valid(design) and design.can_instantiate():
			var candidate:Variant=design.new()
			if candidate is Desk:_desk=candidate
		var chair_style:=_bring("res://apartment_preview/tiers/middle/chair_style.gd")
		if is_instance_valid(chair_style) and chair_style.can_instantiate():
			var seat:Variant=chair_style.new()
			if seat is Chair:_chair_art=seat
	if not _medial or Store.has_pc(get_parent().get_meta("pc_setup",{})):
		_mount_tower(_rules.frames.desk,_medial)
	if _premium==null:
		_desk_frame=_fixture("DeskFixture",_rules.frames.desk)
		_desk.assemble(_desk_frame,_mats,"WritingDesk",5014)
		_pc.fit(_desk_frame,_desk)
		if _medial:
			var case_style:=_bring("res://apartment_preview/tiers/middle/case_style.gd")
			if is_instance_valid(case_style) and case_style.can_instantiate():
				_case._art=case_style.new()
		_case.fit(_desk_frame,_desk)
		_chair=_chair_art.assemble(_desk_frame,_mats,"OfficeChair",9917)
		set_seated_weight(0.)
	_bed_frame=_fixture("BedFixture",_rules.frames.bed)
	_bed_mats=_mats
	if _medial:
		var variant:=_bring("res://apartment_preview/tiers/middle/bed_style.gd")
		if is_instance_valid(variant) and variant.can_instantiate():
			var art:Variant=variant.new()
			if art is Bed:_bed=art
	else:
		var bed_design:=_bring("res://apartment_preview/tiers/high/bed_art.gd")
		var bed_finish:=_bring("res://apartment_preview/tiers/high/bed_palette.gd")
		if is_instance_valid(bed_design) and is_instance_valid(bed_finish) and bed_design.can_instantiate() and bed_finish.can_instantiate():
			var frame:Variant=bed_design.new()
			var finish:Variant=bed_finish.new()
			if frame is Bed and finish is Palette:
				_bed=frame
				_bed_mats=finish
				_bed_mats.prepare()
	_bed.assemble(_bed_frame,_bed_mats,"Bedding",2716)
	var aperture:Dictionary=_rules.windows.room
	var scale_x:float=(float(aperture.to)-float(aperture.from))/1.70
	_window_frame=_fixture("WindowFixture",Transform3D(Basis.from_scale(Vector3(scale_x,1,1)),
		Vector3(float(aperture.from)-1.10*scale_x,0.,float(aperture.z))))
	var window:=WindowFit.new()
	if _medial and _desk.gear.get("desk")==4:
		# The wall ends at x=2.025. Fit the rail, moving pleats and both
		# hand targets to the remaining window as one rigid fixture.
		var left:=2.04
		var right:=float(aperture.to)+.07
		var span:=(right-left)/2.16
		_window_frame.transform=Transform3D(Basis.from_scale(Vector3(span,1.,1.)),
			Vector3(left-.84*span,0.,aperture.z))
	if not _medial:
		# The stock panel spans 1.086 m from centre to outer hem.
		var width:float=(aperture.to-aperture.from)/(2.*1.086)
		_window_frame.transform=Transform3D(Basis.from_scale(Vector3(width,1.064,1.)),
			Vector3((aperture.from+aperture.to)*.5-1.96*width,0.,aperture.z))
		window.panoramic=true
	window.narrow_right=_medial
	window.assemble(_window_frame,_mats if _medial else _bed_mats,"Curtains",6173)
	if _bed_mats!=_mats:_bed_mats.finish()
	_window=window
	var script:=_bring("res://apartment_preview/tiers/%s/interior.gd"%tier_id)
	if is_instance_valid(script) and script.can_instantiate():
		var design:Variant=script.new()
		if design is Node3D:
			design.name="Interior"
			design.set_meta("tier_spec",_rules)
			add_child(design)
		elif design.has_method("build"):
			design.call("build",self,_mats,_rules)
	_finish_interior(tier_id)
	_mats.finish()
	add_to_group("apt_station")
	set_physics_process(false)

func _style() -> void:
	var scale:=1.0 if _medial else .87
	for label:String in ["chair_twill","cotton","linen","plaid","drape","gauze","worktop","walnut"]:
		var material:StandardMaterial3D=_mats.get_surface(label)
		if material==null:continue
		var tint:=Color("d4deed") if _medial else Color("deccba")
		if label in ["drape","chair_twill"]:
			tint=Color("acc8dc") if _medial else Color("a69790")
		material.albedo_color=material.albedo_color.lerp(material.albedo_color*tint,.64)
		material.roughness=clampf(material.roughness*scale,.18,1.)
		if label=="drape" and _medial:
			material.albedo_texture=null
			material.albedo_color=Color("f9e6cd")

func _desk_owner() -> Node:
	return _premium if is_instance_valid(_premium) else self

func get_monitor_anchor() -> Dictionary:
	if is_instance_valid(_premium):return _premium.call("get_monitor_anchor")
	if _desk.has_method("monitor_anchor"):
		return _desk.call("monitor_anchor")
	if _desk.has_method("monitor_fixture"):
		var preset:Dictionary=_desk.call("monitor_fixture")
		preset["center"]=_desk_frame.to_global(preset.get("center",Vector3(.252,1.002,1.075)))
		preset["right"]=-_desk_frame.global_basis.z
		preset["up"]=_desk_frame.global_basis.y
		preset["normal"]=_desk_frame.global_basis.x
		return preset
	return {"center":_desk_frame.to_global(Vector3(.252,1.002,1.075)),"size":Vector2(.337,.2696),
		"right":-_desk_frame.global_basis.z,"up":_desk_frame.global_basis.y,"normal":_desk_frame.global_basis.x}

func get_apt_stations() -> Array:
	var bed:Transform3D=_bed_frame.global_transform
	var units: Array = [{
		"id":"bed", "radius":1.75,"fixture_frame":bed,
		"approach":bed*Vector3(1.665,0,4.40),
		"eye":bed*Vector3(.67,.805,4.905),"focus":bed*Vector3(.66,1.38,3.54),
		"target":bed*Vector3(1.12,.52,4.46)
	}]
	if _window.level==2:units.append(_window.station())
	if is_instance_valid(_premium):return units
	var desk:Transform3D=_desk_frame.global_transform
	var approach:=desk*_chair_art.approach()
	var anchor:=get_monitor_anchor()
	units.append({
		"id":"desk","radius":1.75,"fixture_frame":desk,"approach":approach,
		"eye":desk*Vector3(.963,1.176,1.075),"focus":anchor.center,
		"target":desk*Vector3(.74,.79,1.08),"mouse":desk*Vector3(.565,.789,.773),
		"keyboard":desk*Vector3(.573,.789,1.259)
	})
	units.append({
		"id":"light_desk","radius":1.25,"fixture_frame":desk,"target":desk*LAMP_BUTTON,
		"label":"Выключить настольную лампу" if _lamp_on else "Включить настольную лампу",
		"on":_lamp_on
	})
	units.append({
		"id":"power_desk","radius":1.15,"fixture_frame":desk,"target":desk*Computer.BUTTON,
		"label":"Включить ПК" if _pc.state=="off" else "Выключить ПК",
		"state":_pc.state,"working":_pc.working
	})
	var panel:Dictionary=_case.station()
	panel["fixture_frame"]=desk
	if _medial:panel["approach"]=Vector3(1.78,0,1.80)
	units.append(panel)
	return units

func set_bed_pressures(points:PackedVector3Array) -> void:
	var local:=PackedVector3Array()
	for p:Vector3 in points:
		var point:=_bed_frame.to_local(Vector3(p.x,0.,p.z))
		local.append(Vector3(point.x,p.y,point.z))
	_bed.fabric.field.press(local)

func bed_surface_at(x:float,z:float) -> float:
	var p:=_bed_frame.to_local(Vector3(x,0.,z))
	var h:=_bed.fabric.field.surface(p.x,p.z)
	if not is_finite(h):return h
	return _bed_frame.to_global(Vector3(p.x,h,p.z)).y

func apt_interact(player:Node, station_id:String) -> bool:
	match station_id:
		"curtain_room":
			if not _window.draw_pair():return false
			set_physics_process(true)
			if is_instance_valid(player) and player.has_method("sound_effect"):
				player.call("sound_effect","curtain",_window_frame.to_global(Vector3(1.96,2.14,.28)))
			return true
		"light_desk":
			_lamp_on=not _lamp_on
			_desk.set_lamp(_lamp_on)
			var lighting:=get_parent().get_node_or_null("Lighting")
			if lighting and lighting.has_method("refresh_lighting"):lighting.call("refresh_lighting","room")
			var sound:=get_node_or_null("../Lighting/RoomTone")
			if sound and sound.has_method("switch_click"):
				sound.call("switch_click",_desk_frame.to_global(LAMP_BUTTON),_lamp_on)
			return true
	return super.apt_interact(player,station_id)

func get_tier_snapshot() -> Dictionary:
	if is_instance_valid(_premium):
		var state:Dictionary=_premium.call("get_tier_snapshot") if _premium.has_method("get_tier_snapshot") else {
			"pc_on":_premium.call("get_pc_state")!="off"
		}
		state["curtain"]=_window.closed
		return state
	var case_state:=_case.state()
	return {"curtain":_window.closed,"pc_on":_pc.state!="off","lamp":_lamp_on,"case":case_state.get("opened",false)}

func restore_tier_snapshot(data:Dictionary) -> void:
	if data.is_empty():return
	(_window as WindowFit).restore_stop(bool(data.get("curtain",false)))
	var light:=get_parent().get_node_or_null("Lighting")
	if light and light.has_method("set_curtain"):light.call("set_curtain","room",_window.closure)
	if is_instance_valid(_premium):
		if _premium.has_method("restore_tier_snapshot"):_premium.call("restore_tier_snapshot",data)
		elif _premium.has_method("set_pc_power"):_premium.call("set_pc_power",bool(data.get("pc_on",false)))
		return
	_lamp_on=bool(data.get("lamp",true))
	_desk.set_lamp(_lamp_on)
	set_pc_power(bool(data.get("pc_on",false)))
	if _pc.ticking():advance_pc(20.)
	if bool(data.get("case",false))!=bool(_case.state().get("opened",false)):
		_case.toggle()
		advance_case(20.)
	if _case.opened and _pc.state!="off":set_physics_process(true)

func set_sconce(enabled:bool) -> void:
	super.set_sconce(enabled)
	if is_instance_valid(_bed_mats) and _bed_mats!=_mats:
		_bed_mats.get_surface("opal").emission_energy_multiplier=1.15 if enabled else 0.
	var decor:=get_node_or_null("Interior")
	if is_instance_valid(decor) and decor.has_method("set_sconce"):decor.call("set_sconce",enabled)
