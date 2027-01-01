extends RefCounted

const Atmosphere = preload("res://scripts/daylight.gdshader")

## Relative indoor photometric reference, not a promise of measured lux.
## Cycles reference: CC0 winter HDRI (6350 K), actual window apertures, opal
## 806 lm / 2700 K lamps. Keep local fixture ratios distinct from exposure.
const POWER := {&"day":1.0, &"dawn":0.57, &"sunset":0.46, &"evening":0.105, &"night":0.036}
const SKY := {&"day":"dbe6f5", &"dawn":"c6d6ef", &"sunset":"d6dbed", &"evening":"a9bfe1", &"night":"9eafcd"}
const RETURN := {&"day":"e4e6e5", &"dawn":"d8dfe9", &"sunset":"eadbcc", &"evening":"c4cfdf", &"night":"b6c1d2"}
const PRACTICAL_GAIN := {&"day":0.42, &"dawn":0.53, &"sunset":0.62, &"evening":0.80, &"night":0.85}
const TINT := {&"day":"ffffff", &"dawn":"ffd9e2", &"sunset":"ffb681", &"evening":"a1bdeb", &"night":"8199d3"}

static func install(env: Environment, panoramic: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Atmosphere
	mat.set_shader_parameter("city",panoramic)
	mat.set_shader_parameter("zenith",Color("5288bf"))
	mat.set_shader_parameter("horizon",Color("fce3cc") if panoramic else Color("dde9f6"))
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# ACES filmic shoulder, tested against AgX at several contrasts in
	# the actual rooms. Keep deep black fabrics and wood contrast while
	# retaining white wall and window highlights; no renderer-dependent look.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.fog_sky_affect = 0.0

static func phase(env: Environment, sun: DirectionalLight3D, tier: StringName, mode: StringName) -> void:
	if not POWER.has(mode):return
	var evening := mode in [&"evening",&"night"]
	var panoramic := tier == &"high"
	var mat := env.sky.sky_material as ShaderMaterial
	# Winter owns its sky and fog. Use the procedural fallback only when
	# the imported street is unavailable.
	if mat.shader == Atmosphere:
		mat.set_shader_parameter("evening",evening)
		mat.set_shader_parameter("solar_axis",sun.basis.z)
		env.fog_light_color = Color("182944" if evening else "a4b9cf")
	env.background_energy_multiplier = 1.0 if evening else (1.01 if panoramic else 1.06)
	# Neutral bounce in lit rooms, subdued blue-grey city spill at night.
	# No auto-exposure hunting: a switched-off room stays dark, and a
	# bright monitor or a window cannot suddenly brighten all other rooms.
	env.ambient_light_color = Color({&"day":"e4eaf0",&"dawn":"d5dfeb",&"sunset":"e0d9d4",&"evening":"bec9da",&"night":"b9c4d5"}[mode])
	env.ambient_light_energy = float({&"day":.145,&"dawn":.121,&"sunset":.111,&"evening":.064,&"night":.052}[mode])
	env.tonemap_exposure = 1.10 if evening else 1.04
	sun.light_cull_mask = 1
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.light_color = Color({&"day":"ffecd5",&"dawn":"ffdecb",&"sunset":"ffd4a7",&"evening":"b5c7e9",&"night":"a7b9d8"}[mode])
	# The two lower-floor windows are screened by neighbouring facades.
	# Cycles on the actual exterior geometry shows mostly diffuse winter
	# daylight there, while the top-floor panorama retains the strongest
	# direct sun. Transfer the missing energy through the broad aperture,
	# not an unlocalized increase in camera exposure.
	var solar_access := float({&"starter":.38,&"middle":.53,&"high":.78}.get(tier,.53))
	sun.light_energy = (2.06 if panoramic else 2.40) * float(POWER[mode]) * solar_access
	sun.light_specular = .45
	# Winter haze broadens the effective solar disc; preserve directional
	# shadows without the hard, duplicate-looking bands across the carpet.
	# High-wall PCSS leaked isolated direct-sun pins at 1.85 degrees. The 1.20-degree soft angular shadow retains the photographed gradient without bright perforations in fully occluded plaster.
	sun.light_angular_distance = 1.20 if panoramic else (1.85 if mode==&"day" else 1.55)
	# Evening light comes from the diffuse window lobes and local fixtures.
	# Parking the key also releases the interior directional shadow pass.
	sun.visible = not evening

static func aperture(source: Dictionary, mode: StringName) -> void:
	source.sky.light_color = Color(SKY[mode])
	source.wash.light_color = Color(RETURN[mode])
	# A broad diffuse aperture isn't a little specular light bulb.
	source.sky.light_specular = .055

# The low-frequency lobe is a directional approximation of reflected
# irradiance from a matte surface, not a visible bulb or another circuit.
static func _return_lobe(parent:Node3D,label:String,p:Vector3,axis:Vector3,colour:Color,reach:float,angle:float) -> SpotLight3D:
	var l:=SpotLight3D.new()
	l.name=label
	l.position=p
	l.basis=Basis.looking_at(axis.normalized(),Vector3.FORWARD if absf(axis.normalized().y)>.94 else Vector3.UP)
	l.light_cull_mask=1
	l.light_color=colour
	l.light_energy=.0
	l.light_specular=.0
	l.spot_range=reach
	l.spot_angle=angle
	l.spot_attenuation=.55
	l.spot_angle_attenuation=.38
	l.shadow_enabled=false
	l.visible=false
	parent.add_child(l)
	return l

# Build from the same layout contract as the apartment and its actual
# windows. One broad shadowed source represents an aperture's direct sky
# solid angle; warm floor and near-neutral ceiling exitance provide the
# low-order diffuse term. No new geometry, probe, GI volume or idle tick.
static func attach_transfer(parent:Node3D,tier:StringName,zone:String,spec:Dictionary) -> Dictionary:
	var opening:Dictionary=spec.windows[zone]
	var cell:Rect2=spec[zone]
	var width:float=opening.to-opening.from
	var height:float=opening.lintel-opening.sill
	var area:=width*height
	var relative:=sqrt(area/maxf(cell.size.x*cell.size.y,1.))
	var aperture_ratio:=sqrt(area/2.1)
	var ceiling_height:float=spec.ceiling
	var center:=Vector3((opening.from+opening.to)*.5,(opening.lintel+opening.sill)*.5,cell.position.y+.27)
	var aim:=Vector3((cell.get_center().x-center.x)*.18,-.045,1.)
	var prefix:=zone.capitalize()
	var broad:=_return_lobe(parent,prefix+"BroadWindowSky",center,aim,Color("e1e9f4"),cell.size.y+.8,67.)
	# On the two smaller apertures, sampled soft PCF reproduces the
	# area-shadow result with lower moving-camera GPU cost. The big
	# panoramic window retains the full PCSS source radius.
	var panoramic:=tier==&"high"
	broad.light_size=minf(width*.43,1.15) if panoramic else .0
	broad.spot_attenuation=.52
	broad.spot_angle_attenuation=.44
	broad.shadow_enabled=true
	broad.shadow_bias=.064
	broad.shadow_normal_bias=.85
	broad.shadow_blur=2.2 if panoramic else 3.2
	if not panoramic:
		# Only actual indoor cast geometry; the separately rendered street
		# and first-person/mirror-only proxy layers are not aperture casters.
		for prop:Dictionary in broad.get_property_list():
			if prop.name=="shadow_caster_mask":
				broad.set("shadow_caster_mask",1)
				break
	# Reflections are supplied by the actual rectangular window captured
	# in the local probe, not a circular specular highlight from this proxy.
	var return_angle:=clampf(rad_to_deg(atan(cell.size.x*.47/(ceiling_height*.48))),35.,58.)
	var floor_colour:=Color("e6cfae" if tier==&"starter" else "dfd6c6")
	var floor_point:=Vector3(lerpf(center.x,cell.get_center().x,.30),.13,cell.position.y+minf(cell.size.y*.32,1.05))
	var floor_return:=_return_lobe(parent,prefix+"FloorExitance",floor_point,Vector3(.0,1.,.28),
		floor_colour,minf(ceiling_height+.16,2.78),return_angle)
	var top_point:=Vector3(cell.get_center().x,ceiling_height-.145,cell.position.y+cell.size.y*.46)
	var ceiling_return:=_return_lobe(parent,prefix+"CeilingExitance",top_point,Vector3(.0,-1.,.13),
		Color("e8e7e4"),minf(ceiling_height+.25,2.87),return_angle)
	var far_angle:=clampf(rad_to_deg(atan(cell.size.x*.48/(cell.size.y*.79))),20.,35.)
	var far_point:=Vector3(center.x,center.y,cell.position.y+.38)
	var far_aim:=Vector3((cell.get_center().x-center.x)*.24,-.04,1.)
	var far:=_return_lobe(parent,prefix+"ApertureReturn",far_point,far_aim,
		Color("e2e8ee"),cell.size.y-.18,far_angle)
	return {"broad":broad,"floor":floor_return,"ceiling":ceiling_return,"far":far,
		"floor_colour":floor_colour,"area_ratio":aperture_ratio,"relative_area":relative,
		"broad_nominal":aperture_ratio*(.95 if tier==&"high" else .64)}

static func sky_gain(mode:StringName) -> float:
	return float({&"day":.91,&"dawn":.95,&"sunset":.96,&"evening":1.,&"night":1.}.get(mode,1.))

static func wash_gain(mode:StringName) -> float:
	return float({&"day":1.12,&"dawn":1.07,&"sunset":1.055,&"evening":1.,&"night":1.}.get(mode,1.))

# The curtains own transmission independently for each room. In the
# evening/night the original dim city-sky fills remain; the large daytime
# area source releases its shadow-atlas slot entirely.
static func transfer(source:Dictionary,mode:StringName,open:float,aperture_open:float) -> void:
	if not source.has("transfer") or not POWER.has(mode):return
	var t:Dictionary=source.transfer
	var irradiance:=float(POWER[mode]) if mode not in [&"evening",&"night"] else .0
	var direct:=irradiance*pow(open,1.14)*(1.+.041*aperture_open)
	var reflected:=irradiance*pow(open,1.31)*(1.+.023*aperture_open)
	t.broad.light_color=Color("e1e9f4").lerp(Color(SKY[mode]),.35 if mode!=&"day" else .0)
	t.floor.light_color=t.floor_colour.lerp(Color(RETURN[mode]),.28 if mode!=&"day" else .0)
	t.ceiling.light_color=Color("e8e7e4").lerp(Color(RETURN[mode]),.32 if mode!=&"day" else .0)
	t.far.light_color=Color("e2e8ee").lerp(Color(SKY[mode]),.35 if mode!=&"day" else .0)
	t.broad.light_energy=float(t.broad_nominal)*direct
	t.floor.light_energy=.64*float(t.relative_area)*reflected
	t.ceiling.light_energy=1.85*float(t.relative_area)*reflected
	t.far.light_energy=.18*float(t.area_ratio)*reflected
	for l:Light3D in [t.broad,t.floor,t.ceiling,t.far]:
		l.visible=l.light_energy>.0001

static func interior_quality(env:Environment,advanced:bool,tier:StringName) -> void:
	# Small-room contact occlusion and bounce: only local neighbours, not a
	# full-screen SDFGI volume. Light transfer is event-driven; the glazed
	# aperture can own one soft shadow map while it is transmitting daylight.
	env.adjustment_enabled=true
	env.adjustment_contrast=1.04
	env.adjustment_saturation=.975
	if not advanced:return
	env.ssao_enabled=true
	env.ssao_radius=.285 if tier==&"starter" else .25
	env.ssao_intensity=1.19
	env.ssao_power=1.18
	env.ssao_detail=.32
	env.ssao_horizon=.075
	env.ssao_sharpness=.905
	env.ssao_light_affect=.14
	env.ssao_ao_channel_affect=0.
	env.ssil_enabled=true
	env.ssil_radius=.68 if tier==&"high" else .61
	env.ssil_intensity=.43
	env.ssil_sharpness=.90
	env.ssil_normal_rejection=.975
	env.glow_enabled=true
	env.glow_normalized=true
	env.glow_intensity=.25
	env.glow_strength=.74
	env.glow_hdr_threshold=1.37
	env.glow_hdr_scale=1.13
	env.glow_bloom=0.

# The decorative pendant and string-lamp fills were authored as always-on
# spot accents, not electrical circuits. Their original nodes, meshes and
# interactions remain intact: adapt only their radiometric diffuse output.
# Recording nominal values once prevents repeated phase changes multiplying.
static func capture_practicals(room:Node) -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if room==null:return result
	for path:String in ["InteriorDetails","BreakfastDetails"]:
		var branch:=room.get_node_or_null(path)
		if branch==null:continue
		for light in branch.find_children("*","OmniLight3D",true,false):
			var source:=light as OmniLight3D
			if source.shadow_enabled:continue
			result.append({"light":source,"power":source.light_energy,"color":source.light_color})
			source.light_specular=.075
			source.omni_attenuation=maxf(source.omni_attenuation,1.05)
	return result

static func practical_phase(practicals:Array[Dictionary],mode:StringName) -> void:
	if not PRACTICAL_GAIN.has(mode):return
	for entry:Dictionary in practicals:
		var source:=entry.light as OmniLight3D
		if not is_instance_valid(source):continue
		source.light_energy=float(entry.power)*float(PRACTICAL_GAIN[mode])
		var nominal:Color=entry.color
		source.light_color=nominal.lerp(Color("ffe1c1"),.27)
