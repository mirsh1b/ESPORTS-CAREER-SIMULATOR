extends Node3D
## True window-local lighting for both private upgraded apartments. The view
## is lit where the real glazing is, not by a camera rig or an exposure filter.
const WindowLight := preload("res://apartment_preview/art/window_light.gd")
const CeilingFixtures := preload("res://apartment_preview/art/ceiling_fixtures.gd")
const WallFixtures := preload("res://apartment_preview/art/wall_fixtures.gd")
var sky_phase := &"day"
var practicals:Array[Dictionary]=[]
const Contract := preload("../spec.gd")
const District := preload("city.gd")
const ExteriorStreet := preload("res://apartment_preview/streets/common/street.gd")
const STRIKE := .053
const SETTLE := .041
@export var profile: StringName = &"middle"
var specification: Dictionary = {}
var windows := {"room":.0,"kitchen":.0}
var curtains := {"room":.0,"kitchen":.0}
var daylight := {}
var circuits := {}
var switches := {}
var moving := {}
var reflections := {}
var pending := {}
var timers := {}
var lcd: SpotLight3D
var case_bounce: SpotLight3D
var city: Node3D
var world: WorldEnvironment
var sounds: Node3D
var pc_active := false
var display_fraction := .0
var case_center := Vector3.ZERO
var case_amount := .0
var advanced := false
var night := false
var bed_pull: Node3D
var bed_approach: Vector3
var _bed_tween: Tween

func _ready() -> void:
	specification=Contract.get_spec(profile)
	night=profile==&"high"
	advanced=RenderingServer.get_current_rendering_method()=="forward_plus"
	process_physics_priority=-16
	set_physics_process(false)
	_environment()
	practicals=WindowLight.capture_practicals(get_node_or_null("../Room"))
	city=ExteriorStreet.install(self,profile)
	if city==null:
		city=District.new()
		add_child(city)
		city.call("build",str(profile),float(specification.outside_ground))
		set_sky_phase(&"evening" if night else &"day")
	_audio()
	_windows()
	_electric()
	_reflections()
	_panel()
	_board()
	set_pc_power(pc_active)
	set_monitor_output(display_fraction)
	add_to_group("apt_station")

func _environment() -> void:
	world=WorldEnvironment.new()
	world.name="NorthSky"
	var env:=Environment.new()
	WindowLight.install(env,night)
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_light_color=Color.html("9aa9bd" if night else "a0b1bc")
	env.fog_depth_begin=39. if night else 17.
	env.fog_depth_end=568. if night else 188.
	env.fog_depth_curve=.94 if night else 1.09
	WindowLight.interior_quality(env,advanced,profile)
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.name="DiffuseWinterSun"
	sun.basis=Basis.looking_at((Vector3(.36,-.62,1.) if night else Vector3(-.38,-.65,1.)).normalized(),Vector3.UP)
	sun.light_cull_mask=1
	sun.shadow_enabled=true
	sun.shadow_bias=.016
	sun.shadow_normal_bias=.44
	sun.shadow_blur=1.22
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=12.4
	add_child(sun)
	# Exterior-only hemispheric sky bounce. One unshadowed source lets matte
	# facades facing north retain diffuse midtones without lighting the room.
	# Architectural venetians and walls still cast with the local soft sun.
	var facing:=DirectionalLight3D.new()
	facing.name="OpenSkyOnNorthFacades"
	facing.basis=Basis.looking_at(Vector3(-.26,-.64,-1.).normalized(),Vector3.UP)
	facing.light_cull_mask=District.DISTRICT_LAYER
	facing.light_energy=.94 if night else 1.14
	facing.light_color=Color.html("becce2" if night else "e5ebef")
	facing.light_specular=.19 if night else .20
	facing.shadow_enabled=false
	add_child(facing)
	# Cool reflection from neighbouring blocks, on their unlit side only.
	var return_sky:=DirectionalLight3D.new()
	return_sky.name="OpenSkyCrossFill"
	return_sky.basis=Basis.looking_at(Vector3(.934,-.304,-.193).normalized(),Vector3.UP)
	return_sky.light_cull_mask=District.DISTRICT_LAYER
	return_sky.light_energy=.166 if night else .232
	return_sky.light_color=Color.html("afc0d0" if night else "cdd9e0")
	return_sky.light_specular=.0
	return_sky.shadow_enabled=false
	add_child(return_sky)

func _audio() -> void:
	const AUDIO="res://apartment_preview/art/soundscape.gd"
	if not ResourceLoader.exists(AUDIO):return
	var resource:Script=load(AUDIO)
	sounds=resource.new() as Node3D
	if not sounds: return
	sounds.name="RoomTone"
	add_child(sounds)
	for zone:String in ["room","kitchen"]:
		var o:Dictionary=specification.windows[zone]
		var voice:AudioStreamPlayer3D=sounds.street.get(zone)
		if voice:
			voice.position=Vector3(.5*(o.from+o.to),1.96,-.24)

func _spot(parent: Node3D,label:String,point:Vector3,axis:Vector3,colour:Color,strength:float,
		reach:float,angle:float,size:float,shadows:bool) -> SpotLight3D:
	var l:=SpotLight3D.new()
	l.name=label
	l.position=point
	l.basis=Basis.looking_at(axis.normalized(),Vector3.FORWARD if absf(axis.normalized().y)>.94 else Vector3.UP)
	l.light_color=colour
	l.light_energy=strength
	l.light_size=size
	l.light_specular=.38
	l.spot_range=reach
	l.spot_angle=angle
	l.spot_attenuation=1.13
	l.spot_angle_attenuation=.91
	l.shadow_enabled=shadows
	l.shadow_bias=.06 if shadows and parent.name==&"CircuitBath" else .044
	l.shadow_normal_bias=.85 if shadows and parent.name==&"CircuitBath" else .74
	l.shadow_blur=1.65
	parent.add_child(l)
	return l

func _omni(parent:Node3D,label:String,point:Vector3,colour:Color,strength:float,reach:float,fall:float) -> OmniLight3D:
	var l:=OmniLight3D.new()
	l.name=label
	l.position=point
	l.light_color=colour
	l.light_energy=strength
	l.light_specular=.0
	l.omni_range=reach
	l.omni_attenuation=fall
	l.shadow_enabled=false
	parent.add_child(l)
	return l

func set_sky_phase(mode:StringName) -> void:
	if not WindowLight.POWER.has(mode):return
	sky_phase=mode
	WindowLight.practical_phase(practicals,mode)
	WindowLight.phase(world.environment,$DiffuseWinterSun,profile,mode)
	for zone:String in daylight:
		WindowLight.aperture(daylight[zone],mode)
		_transmission(zone)
		refresh_lighting(zone)

func _windows() -> void:
	for zone:String in ["room","kitchen"]:
		var o:Dictionary=specification.windows[zone]
		var area:Rect2=specification[zone]
		var aperture_width:float=o.to-o.from
		var aperture_area:float=aperture_width*(o.lintel-o.sill)
		var point:=Vector3(.5*(o.to+o.from),.5*(o.lintel+o.sill)+.15,.22)
		# Near aperture irradiance follows its measured width AND height. Cap
		# the local sphere at its partition; the soft return lights the far wall.
		var reach:=minf(minf(point.x-area.position.x,area.end.x-point.x)+.18,1.93)
		var strength:float=clampf(.96*sqrt(aperture_area/2.1),.68,1.42)
		var sky:=_omni(self,zone.capitalize()+"Skylight",point,Color("dbe6f5"),strength,reach,.88)
		var point_bounce:=Vector3(area.get_center().x,minf(specification.ceiling-.29,o.lintel+.07),.38)
		var bounce_reach:=minf(area.size.y-.25,3.85)
		var angle:=clampf(rad_to_deg(atan(area.size.x*.59/bounce_reach)),25.,39.)
		var bounce:=_spot(self,zone.capitalize()+"CeilingReturn",point_bounce,Vector3(.0,-.23,1.),
			Color("e4e6e5"),.0,bounce_reach,angle,.0,false)
		bounce.light_specular=.0
		bounce.spot_attenuation=.50
		bounce.spot_angle_attenuation=.70
		daylight[zone]={"sky":sky,"wash":bounce,"strength":strength,"return_power":clampf(.47*sqrt(aperture_area/2.1),.39,.62),
			"transfer":WindowLight.attach_transfer(self,profile,zone,specification)}
		WindowLight.aperture(daylight[zone],sky_phase)
		_transmission(zone)

func _transmission(zone: String) -> void:
	if not daylight.has(zone):return
	var x: float=1.-curtains[zone]
	var aperture:=sin(float(windows[zone])*PI*.5)
	var a:Dictionary=daylight[zone]
	var scale_factor:=1.57*float(WindowLight.POWER[sky_phase])
	a.sky.light_energy=scale_factor*float(a.strength)*WindowLight.sky_gain(sky_phase)*(.004+.996*pow(x,1.14)*(1.+.041*aperture))
	a.wash.light_energy=scale_factor*a.return_power*WindowLight.wash_gain(sky_phase)*pow(x,1.31)*(1.+.020*aperture)
	WindowLight.transfer(a,sky_phase,x,aperture)
	a.wash.visible=a.wash.light_energy>.0001
	_board()
	if sounds and sounds.has_method("set_window"):
		sounds.call("set_window",zone,aperture,1.-x)
		var voice:AudioStreamPlayer3D=sounds.street.get(zone)
		if night and voice:
			voice.volume_db-=4.9
			voice.max_db-=4.9

func set_curtain(zone:String,fraction:float) -> void:
	if not curtains.has(zone) or not is_finite(fraction):return
	var x:=clampf(fraction,.0,1.)
	if curtains[zone]==x:return
	curtains[zone]=x
	_transmission(zone)
	if x<=.0001 or x>=.9999:refresh_lighting(zone)

func set_window(zone:String,fraction:float) -> void:
	if not windows.has(zone) or not is_finite(fraction):return
	var x:=clampf(fraction,.0,1.)
	if windows[zone]==x:return
	windows[zone]=x
	_transmission(zone)
	if x<=.0001 or x>=.9999:refresh_lighting(zone)

func _reflections() -> void:
	for zone:String in ["room","kitchen","bath"]:
		if zone=="bath" and not advanced:continue
		var cell:Rect2=specification[zone]
		var c:=cell.get_center()
		var p:=ReflectionProbe.new()
		p.name=zone.capitalize()+"Interior"
		p.position=Vector3(c.x,1.321,c.y)
		p.size=Vector3(cell.size.x+.082,2.704,cell.size.y+.107)
		p.origin_offset=Vector3(.055,.014,-.15 if zone!="bath" else -.06)
		p.interior=true
		p.box_projection=true
		p.cull_mask=1 | District.DISTRICT_LAYER
		p.enable_shadows=advanced
		p.intensity=.80 if zone=="bath" else (.78 if night and zone=="room" else .70)
		p.max_distance=42. if zone!="bath" else 7.4
		p.update_mode=ReflectionProbe.UPDATE_ONCE
		p.blend_distance=.23
		add_child(p)
		reflections[zone]=p
		var delay:=Timer.new()
		delay.name=zone.capitalize()+"ProbeSettle"
		delay.one_shot=true
		delay.timeout.connect(_refresh_now.bind(zone))
		add_child(delay)
		timers[zone]=delay

func refresh_lighting(zone:String) -> void:
	if zone=="bed" or zone=="hall":zone="room"
	if not timers.has(zone):return
	pending[zone]=true
	timers[zone].start(float({"room":.23,"kitchen":.35,"bath":.47}.get(zone,.25)))

func _refresh_now(zone:String) -> void:
	if not is_inside_tree() or not reflections.has(zone):return
	var p: ReflectionProbe=reflections[zone]
	pending[zone]=false
	remove_child(p)
	add_child(p)

func _surface(colour:Color,rough:float,metal:float=.0,glow:bool=false) -> StandardMaterial3D:
	var out:=StandardMaterial3D.new()
	out.resource_name="TierLight "+str(profile)
	out.albedo_color=colour
	out.roughness=rough
	out.metallic=metal
	out.metallic_specular=.36
	out.emission_enabled=glow
	if glow:out.emission=colour
	return out

func _piece(parent:Node3D,n:String,p:Vector3,m:Mesh,tint:Material,cast:bool=false) -> MeshInstance3D:
	var q:=MeshInstance3D.new()
	q.name=n
	q.position=p
	q.mesh=m
	q.material_override=tint
	q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(q)
	return q

func _box(parent:Node3D,n:String,p:Vector3,size:Vector3,tint:Material) -> MeshInstance3D:
	var m:=BoxMesh.new()
	m.size=size
	return _piece(parent,n,p,m,tint)

func _disc(parent:Node3D,n:String,p:Vector3,radius:float,height:float,tint:Material) -> MeshInstance3D:
	var m:=CylinderMesh.new()
	m.top_radius=radius
	m.bottom_radius=radius
	m.height=height
	m.radial_segments=24
	m.rings=1
	return _piece(parent,n,p,m,tint)

func _panel() -> void:
	var position:Vector3=specification.frames.desk*Vector3(.368,1.036,1.072) if night else Vector3(1.105,1.007,.461)
	var axis:=Vector3(1.,-.37,.0) if night else Vector3(.0,-.33,1.)
	lcd=_spot(self,"LCD",position,axis,Color.html("a7c7f5"),.0,.925,68.,.0,false)
	lcd.light_specular=.243
	lcd.visible=false
	case_bounce=_spot(self,"BoardRebound",Vector3(.2,.48,.65),Vector3(-.58,-.32,-.13),
		Color.html("b8cadb"),.0,.81,64.,.0,false)
	case_bounce.light_specular=.055
	case_bounce.visible=false

func set_pc_power(p:bool) -> void:
	pc_active=p
	if not p:set_monitor_output(.0)
	if sounds:sounds.call("set_running",p)

func set_monitor_output(amount:float) -> void:
	var was:=display_fraction
	display_fraction=clampf(amount,.0,1.) if is_finite(amount) else .0
	if lcd:
		lcd.light_energy=.347*display_fraction if pc_active else .0
		lcd.visible=lcd.light_energy>.0001
	if (was>=.999)!=(display_fraction>=.999):refresh_lighting("room")

func set_case_position(p:Vector3) -> void:
	if not p.is_finite():return
	case_center=p
	var local_spec:Dictionary=specification if not specification.is_empty() else Contract.get_spec(profile)
	var rest:Transform3D=local_spec.frames.desk
	var local:=rest.affine_inverse()*p
	case_amount=smoothstep(.57,.98,local.x)
	if sounds:sounds.call("position_fan",p)
	_board()

func _board() -> void:
	if not case_bounce or not daylight.has("room"):return
	var desk:Transform3D=specification.frames.desk
	case_bounce.position=case_center+desk.basis*Vector3(.288,.098,.061)
	case_bounce.basis=desk.basis*Basis.looking_at(Vector3(-.58,-.32,-.13).normalized(),Vector3.UP)
	case_bounce.light_energy=.34*float(WindowLight.POWER[sky_phase])*case_amount*pow(1.-float(curtains.room),1.32)
	case_bounce.visible=case_bounce.light_energy>.0001

func _rocker(zone:String,at:Vector3,normal:Vector3) -> Dictionary:
	var plate:=Node3D.new()
	plate.name="Switch"+zone.capitalize()
	plate.position=at
	plate.basis=Basis.looking_at(-normal,Vector3.UP)
	add_child(plate)
	var locator:=_surface(Color.html("f2aa66"),.51,.0,true)
	var imported:=WallFixtures.mount_switch(plate,str(profile),locator)
	if imported:
		return {"rocker":imported,"target":(at+normal*.029),"approach":(at+normal*.56)*Vector3(1.,.0,1.),
			"normal":normal,"locator":locator}
	var face:=_surface(Color.html("dbd6ca" if not night else "47463f"),.61 if not night else .54)
	var bevel:=_surface(Color.html("f4eee2" if not night else "676357"),.72,.13 if night else .0)
	var seat:=_surface(Color.html("aaa49a" if not night else "393630"),.78)
	_box(plate,"Backing",Vector3(.0,.0,.0045),Vector3(.081,.087,.009),seat)
	_box(plate,"Face",Vector3(.0,.0,.012),Vector3(.078,.084,.013),bevel)
	_box(plate,"Recess",Vector3(.0,.0,.020),Vector3(.039,.058,.0058),seat)
	var key:=_box(plate,"Rocker",Vector3(.0,.0,.024),Vector3(.032,.050,.011),face)
	for j:int in 3:
		_box(key,"Land%d"%j,Vector3(.0,-.0155-.002*j,.0057),Vector3(.020,.0012,.0014),bevel)
	_box(key,"Indicator",Vector3(.0,.015,.006),Vector3(.0076,.0017,.00057),locator)
	return {"rocker":key,"target":(at+normal*.029),"approach":(at+normal*.56)*Vector3(1.,.0,1.),
		"normal":normal,"locator":locator}

func _electric() -> void:
	var ceiling:float=specification.ceiling
	for zone:String in ["room","kitchen","hall","bath"]:
		var cell:Rect2=specification[zone]
		var c:=cell.get_center()
		var p:=Vector3(c.x,ceiling,c.y+.082)
		var group:=Node3D.new()
		group.name="Circuit"+zone.capitalize()
		add_child(group)
		var colour:Color=Color.html({"room":"ffd7b3","kitchen":"ffebd4","hall":"ffdfbf","bath":"fff2e5"}[zone])
		var shade:=_surface(colour,.51,.0,true)
		var trim:=_surface(Color.html("8e775e" if night else "e0d9ca"),.53,.39 if night else .0)
		var lamp:SpotLight3D
		var list:Array[Light3D]=[]
		var height:float=.20 if zone=="room" and not night else .068
		if night and zone=="room":
			lamp=_spot(group,"MainDiffuse",p-Vector3.UP*.51,Vector3(-.134,-1.,.15),colour,1.16,4.36,74.,.15,true)
			list.append(_spot(group,"SecondRecess",p+Vector3(.81,-.094,-.76),Vector3(.086,-1.,.12),
				Color.html("ffe0bf"),.61,3.9,69.,.15,true))
			# One cove diffuser and diffuse return; not a row of punctual bulbs.
			var recess:=Vector3(.48,ceiling-.12,cell.end.y-.62)
			_box(group,"SoftCove",recess,Vector3(.035,.023,.82),shade)
			var bounce:=_spot(group,"WallWash",recess,Vector3(.72,.08,.56),Color.html("ffdbb6"),.58,2.58,58.,.0,false)
			# Aim the existing cove return across the upper rear wall, not only along the ceiling. This removes the dark isolated lobe above the desk. No extra light.
			bounce.spot_attenuation=.70
			bounce.light_specular=.0
			list.append(bounce)
		else:
			var radius:=.183 if zone=="room" or zone=="kitchen" else .105
			if not CeilingFixtures.mount(group,str(profile)+"_"+zone,p,shade):
				_disc(group,"CeilingCap",p-Vector3.UP*.017,radius*.53,.037,trim)
				if height>.11:_disc(group,"PendantStem",p-Vector3.UP*.081,.016,.147,trim)
				_disc(group,"Shade",p-Vector3.UP*(height-.031),radius,.048,trim)
				_disc(group,"LightDiffuser",p-Vector3.UP*(height+.002),radius*.86,.019,shade)
			lamp=_spot(group,"MainDiffuse",p-Vector3.UP*(height+.024),Vector3.DOWN,colour,
				float({"room":2.22,"kitchen":1.34 if night else 1.88,"hall":1.70,"bath":1.84}[zone]),4.1 if zone=="room" else 3.17,72.,
				float({"room":.18,"kitchen":.24 if night else .17,"hall":.12,"bath":.13}[zone]),true)
			if night and zone=="kitchen":lamp.shadow_blur=2.2
			if night and zone=="kitchen":
				var cove:=Vector3(cell.end.x-.24,1.53,.84)
				_box(group,"UnderCabinetOpal",cove,Vector3(.018,.012,.67),shade)
				var counter:=_spot(group,"CounterTask",cove,Vector3(-.57,-1.,.28),Color.html("fff0d9"),.44,1.58,51.,.035,false)
				counter.light_specular=.23
				list.append(counter)
		if zone=="kitchen":
			var x:=5.605 if night else 5.38
			for z in [.48,1.27]:
				list.append(_omni(group,"CounterWash",Vector3(x,1.443,z),Color("ffe0b9" if night else "ffdfb8"),.3864 if night else .25,1.06 if night else .984,.65 if night else .83))
			if not night:
				list.append(_omni(group,"SunReturn",Vector3(3.88,1.69,.874),Color("f5e8d7"),.46,1.68,.86))
		list.push_front(lamp)
		list.append(_omni(group,"CeilingReturn",p-Vector3.UP*.24,colour.lerp(Color("fff1e0"),.27),.25 if night else .29,minf(cell.size.x*.53,1.7),.65))
		var a:=Vector3.ZERO
		var normal:=Vector3.LEFT
		if zone=="room":
			a=Vector3(cell.end.x,1.45,2.47 if night else 2.887)
		elif zone=="kitchen":
			a=Vector3(cell.position.x+1.214,1.45,cell.end.y)
			normal=Vector3.FORWARD
		elif zone=="hall":
			# High's full-width living passage has no mounting surface on
			# its west edge. Place this on the solid bath nib instead.
			a=Vector3(cell.end.x,1.45,2.683) if night else Vector3(cell.position.x,1.45,cell.end.y-.141)
			normal=Vector3.LEFT if night else Vector3.RIGHT
		else:
			a=Vector3(cell.position.x,1.45,cell.end.y-.151)
		var state:=_rocker(zone,a,normal)
		if zone=="room" and night:
			state.approach.z=2.76
		if zone=="room" and not night:
			# Keeping the real fixed plate, route the body around the
			# wardrobe edge to the clear side of the door opening.
			state.approach=Vector3(2.55,.0,3.255)
		if zone=="hall" and not night:
			state.approach.z-=.234
		if zone=="bath":
			state.approach.z-=.212 if night else .252
		state["shade"]=shade
		state["key"]=lamp
		state["power"]=[]
		for light:Light3D in list:
			state.power.append({"light":light,"energy":light.light_energy,"colour":light.light_color})
		state["filament"]=1.
		state["on"]=true
		state["rocker"].rotation.x=-.168
		circuits[zone]=state
		switches["light_"+zone]=zone
		_feed(1.,zone)
	var desk_applique:Transform3D=specification.frames.bed
	var reading_point:=desk_applique*Vector3(1.545,1.312,5.279)
	var lamp_point:=reading_point
	var beam:=desk_applique.basis*Vector3(-.205,-.826,-.51)
	if profile==&"middle":
		reading_point=Vector3(1.655,1.253,4.053)
		lamp_point=Vector3(1.655,1.253,4.043)
		beam=Vector3(.80,.55,3.54)-lamp_point
	var bulb:=_spot(self,"ReadingLight",lamp_point,beam,Color.html("ffdfba"),.66,2.21,60.,.052,true)
	var blank:=_surface(Color.html("ffe1b9"),.74,.0,true)
	var pull_mat:=_surface(Color.html("8d7359"),.56,.42 if night else .12)
	bed_pull=Node3D.new()
	bed_pull.name="ReadingPull"
	bed_pull.position=reading_point+desk_applique.basis*Vector3(0,-.315,.021)
	add_child(bed_pull)
	_disc(bed_pull,"Cord",Vector3(.0,.062,.0),.003,.179,pull_mat)
	_disc(bed_pull,"Stop",Vector3(.0,-.033,.0),.012,.025,pull_mat)
	bed_approach=Vector3(1.905,0.,3.47) if profile==&"middle" else desk_applique*Vector3(1.815,.0,4.49)
	circuits["bed"]={"shade":blank,"key":bulb,"power":[{"light":bulb,"energy":bulb.light_energy,"colour":bulb.light_color}],
		"on":false,"filament":.0,"target":bed_pull.position}
	switches["light_bed"]="bed"
	_feed(.0,"bed")

func _feed(x:float,zone:String) -> void:
	var state:Dictionary=circuits[zone]
	var fraction:=clampf(x,.0,1.)
	state.filament=fraction
	var gain:=fraction*fraction
	for item:Dictionary in state.power:
		var l:Light3D=item.light
		l.light_energy=item.energy*gain
		l.light_color=item.colour*Color(1.,.72+.28*fraction,.50+.50*fraction)
		l.visible=gain>.0001
	state.shade.emission_energy_multiplier=1.14*fraction
	if state.has("locator"):state.locator.emission_energy_multiplier=.235*(1.-fraction)

func set_circuit(zone:String,on:bool) -> void:
	if not circuits.has(zone):return
	var state:Dictionary=circuits[zone]
	if state.on==on:return
	if state.has("transition") and state.transition.is_valid():state.transition.kill()
	state.on=on
	var phase:=create_tween()
	state["transition"]=phase
	phase.tween_method(_feed.bind(zone),float(state.filament),1. if on else .0,.105 if on else .168) \
		.set_delay(.025).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if state.has("rocker"):
		moving[zone]={"t":.0,"from":state.rocker.rotation.x,"to":-.168 if on else .168}
		set_physics_process(true)
	else:
		var room:=get_node_or_null("../Room")
		if room and room.has_method("set_sconce"):room.call("set_sconce",on)
		if _bed_tween and _bed_tween.is_valid():_bed_tween.kill()
		bed_pull.position=state.target
		_bed_tween=create_tween()
		_bed_tween.tween_property(bed_pull,"position:y",state.target.y-.024,.08)
		_bed_tween.tween_property(bed_pull,"position:y",state.target.y,.124)
	refresh_lighting(zone)

func get_apt_stations() -> Array:
	var result := []
	for zone:String in circuits:
		var state:Dictionary=circuits[zone]
		var sample:Dictionary={"id":"light_"+zone,"kind":"switch","target":to_global(state.target),"radius":1.37,
			"on":state.on,"label":("Выключить" if state.on else "Включить")+" свет"}
		if zone=="bed":
			sample["kind"]="light"
			sample["approach"]=to_global(bed_approach)
			sample["radius"]=1.49
			sample["label"]=("Погасить" if state.on else "Зажечь")+" бра"
		else:
			sample["approach"]=to_global(state.approach)
			sample["rocker"]=state.rocker
			sample["normal"]=global_basis*Vector3(state.normal)
		result.append(sample)
	return result

func apt_interact(_player:Node,id:String) -> bool:
	if not switches.has(id):return false
	var zone:String=switches[id]
	var state:Dictionary=circuits[zone]
	set_circuit(zone,not state.on)
	if sounds and sounds.has_method("switch_click"):sounds.call("switch_click",to_global(state.target),state.on)
	return true

func _physics_process(delta:float) -> void:
	for zone:String in moving.keys():
		var s:Dictionary=moving[zone]
		var key:Node3D=circuits[zone].rocker
		s.t+=delta
		var peak:float=s.to*1.11
		if s.t<STRIKE:
			key.rotation.x=lerpf(s.from,peak,.5-.5*cos(PI*s.t/STRIKE))
		elif s.t<STRIKE+SETTLE:
			key.rotation.x=lerpf(peak,s.to,(s.t-STRIKE)/SETTLE)
		else:
			key.rotation.x=s.to
			moving.erase(zone)
	if moving.is_empty():set_physics_process(false)

func descriptor() -> Dictionary:
	return {"profile":profile,"advanced":advanced,"outdoors":city.call("descriptor"),
		"window_count":daylight.size(),"light_count":find_children("*","Light3D",true,false).size(),
		"native_ao":world.environment.ssao_enabled,"native_gi_gather":world.environment.ssil_enabled,
		"reflection_boxes":reflections.size(),"shadow_max_distance":12.4,
		"local_tweens_only":true}

func get_tier_snapshot() -> Dictionary:
	# World scoping is owned by the host. A snapshot is just the five latch
	# values, never a reference to a Light, Viewport, or running animation.
	var result := {}
	for f:String in circuits:
		result[f]=bool(circuits[f].on)
	return result

func restore_tier_snapshot(snapshot:Dictionary) -> void:
	for f:String in circuits:
		if typeof(snapshot.get(f))!=TYPE_BOOL:continue
		var state:Dictionary=circuits[f]
		var on:bool=snapshot[f]
		if state.has("transition") and state.transition.is_valid():state.transition.kill()
		var changed:bool=on!=state.on
		state.on=on
		_feed(1. if on else .0,f)
		if state.has("rocker"):
			state.rocker.rotation.x=-.168 if on else .168
			moving.erase(f)
		elif f=="bed":
			if _bed_tween and _bed_tween.is_valid():_bed_tween.kill()
			bed_pull.position=state.target
			var room:=get_node_or_null("../Room")
			if room and room.has_method("set_sconce"):room.call("set_sconce",on)
		if changed:refresh_lighting(f)
	if moving.is_empty():set_physics_process(false)

func restore(snapshot:Dictionary) -> void:
	restore_tier_snapshot(snapshot)
