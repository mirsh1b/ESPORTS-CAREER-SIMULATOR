extends Node3D
## North-facing flat in winter, with broad sky light and a weak bright patch beyond the courtyard.
## Sun, window fill and PC spill are independent of the four ceiling switches.
const Fixture := preload("res://apartment_preview/art/fixtures.gd")
const Courtyard := preload("res://apartment_preview/art/courtyard.gd")
const ExteriorStreet := preload("res://apartment_preview/streets/common/street.gd")
const Soundscape := preload("res://apartment_preview/art/soundscape.gd")
const FloorContacts := preload("res://apartment_preview/art/floor_contacts.gd")
const ReadingLight := preload("res://apartment_preview/art/reading_light.gd")
const CIRCUITS := {
	"room": {"name":"комната", "base":Vector3(1.95,2.50,2.75), "switch":Vector3(3.90,1.45,3.155),
		"normal":Vector3.LEFT, "drop":.290, "color":"ffce9d", "power":2.87,"range":4.45,"angle":76.},
	"kitchen": {"name":"кухня", "base":Vector3(5.4,2.50,1.20), "switch":Vector3(5.37,1.45,2.45),
		"normal":Vector3.FORWARD, "drop":.414, "color":"ffdaa9", "power":2.08,"range":3.35,"angle":73.},
	"hall": {"name":"прихожая", "base":Vector3(4.59,2.50,3.8), "switch":Vector3(4.0,1.45,5.215),
		"normal":Vector3.RIGHT,"drop":.128,"color":"ffcb8b", "power":2.04,"range":3.45,"angle":72.},
	"bath": {"name":"ванная", "base":Vector3(6.,2.50,4.2), "switch":Vector3(5.18,1.45,4.53),
		"normal":Vector3.LEFT,"drop":.128,"color":"f9edcf","power":1.84,"range":3.15,"angle":71.}
}
var circuits: Dictionary = {}
var switches: Dictionary = {}
var sounds: Node3D
var curtains := {"room":0.0, "kitchen":0.0}
var windows := {"room":0.0, "kitchen":0.0}
var daylight: Dictionary = {}
var reflections: Dictionary = {}
var lcd: SpotLight3D
var case_bounce: SpotLight3D
var case_amount := .0
var case_center := Vector3(.4,.2755,.509)
var pc_active := false
var display_fraction := 0.0
var refresh_pending := {}
var settle_timers := {}
var advanced := false
const SPRING_STRIKE := .053
const SPRING_SETTLE := .041
var moving_rockers: Dictionary = {}

func _ready() -> void:
	# The hand reads the switch in its own physics update at priority 0.
	# No per-frame work is left active while every rocker is at rest.
	process_physics_priority = -16
	set_physics_process(false)
	advanced = RenderingServer.get_current_rendering_method() == "forward_plus"
	_environment()
	var street := ExteriorStreet.install(self,&"starter")
	if street==null:
		Courtyard.new().build(self)
	sounds = Soundscape.new()
	sounds.name = "RoomTone"
	add_child(sounds)
	_daylight()
	if street: street.call("sync_window_light")
	_reflections()
	set_pc_power(pc_active)
	set_monitor_output(display_fraction)
	FloorContacts.build(self,get_node_or_null("../Kitchen/Breakfast") as Node3D)
	_kitchen_contact()
	for id: String in CIRCUITS:
		_install(id, CIRCUITS[id])
	var bedside := ReadingLight.new()
	bedside.name = "Bedside"
	add_child(bedside)
	add_to_group("apt_station")

func _environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "WinterSky"
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color.html("7d96ad")
	atmosphere.sky_horizon_color = Color.html("d9e0e5")
	atmosphere.sky_curve = .27
	atmosphere.ground_bottom_color = Color.html("606c7a")
	atmosphere.ground_horizon_color = Color.html("ccd6e0")
	atmosphere.sun_angle_max = 4.
	var sky := Sky.new()
	sky.sky_material = atmosphere
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = .93
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.html("a0afc3")
	env.ambient_light_energy = .147
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.tonemap_white = 4.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color.html("90a2b3")
	env.fog_depth_begin = 7.6
	env.fog_depth_end = 50.0
	env.fog_depth_curve = 1.02
	env.fog_sky_affect = .25
	# Full-resolution High is set in project.godot. Use a short contact radius
	# for a small interior: broad halos would darken the entire window reveal.
	if advanced:
		env.ssao_enabled = true
		env.ssao_radius = .163
		env.ssao_intensity = 1.51
		env.ssao_power = 1.37
		env.ssao_detail = .52
		env.ssao_horizon = .081
		env.ssao_sharpness = .956
		env.ssao_light_affect = .068
		env.ssao_ao_channel_affect = .0
		# Indirect screen-space colour complements short contact shadows.
		# Restrict the gather to furniture-scale neighbours: a broad radius
		# would smear the sunlit curtain across fingers and window reveals.
		env.ssil_enabled = true
		env.ssil_radius = .631
		env.ssil_intensity = .58
		env.ssil_sharpness = .958
		env.ssil_normal_rejection = .97
		# Soft bloom only above display white. A lamp should keep its shape.
		env.glow_enabled = true
		env.glow_normalized = true
		env.glow_intensity = .27
		env.glow_strength = .87
		env.glow_hdr_threshold = 1.22
		env.glow_hdr_scale = 1.20
		env.glow_bloom = .0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.046
	env.adjustment_saturation = .986
	world.environment = env
	add_child(world)

func _daylight() -> void:
	# Projection through both openings. As in the original floor plan, only
	# the glazing and tulle pass light; wood mullions and walls cast shadows.
	var sun := DirectionalLight3D.new()
	sun.name = "LowSun"
	sun.light_color = Color.html("d5e0ec")
	sun.light_energy = .64
	sun.light_angular_distance = 2.88 if advanced else 1.27
	sun.light_specular = .24
	sun.shadow_enabled = true
	sun.shadow_normal_bias = .64
	sun.shadow_bias = .021
	sun.shadow_blur = 1.16
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 11.
	sun.basis = Basis.looking_at(Vector3(-.57,-.62,1.).normalized(),Vector3.UP)
	add_child(sun)
	# The sun stays fixed. Opaque folds / raised roller physically intercept
	# it. These per-window sources model diffuse sky and one soft interior
	# bounce, independently of the direct shadows and electrical circuits.
	# These weak fills have no shadow map. Their spheres must die inside
	# the divider at x=3.90..4.00 and the kitchen return at z=2.45..2.55.
	# Otherwise a blind in one room would visibly dim its neighbour.
	_window("room",Vector3(1.60,1.66,.51),Vector3(1.56,1.48,1.93),1.10,2.38,.358,2.39)
	_window("kitchen",Vector3(5.441,1.58,.575),Vector3(5.391,1.366,1.016),.914,1.525,.366,1.48)
	# A broad forward lobe approximates emission from the screen, not an
	# omnidirectional bulb that shines through its shell onto the paper.
	# It lives on the same electrical channel, has no shadow atlas and is
	# completely invisible at zero output. No extra light / process pass.
	lcd = SpotLight3D.new()
	lcd.name = "LCD"
	lcd.position = Vector3(.335,1.056,1.075)
	lcd.basis = Basis.looking_at(Vector3(1.,-.37,.0).normalized(),Vector3.UP)
	lcd.light_color = Color.html("9ec4ed")
	lcd.light_specular = .237
	lcd.light_energy = .0
	lcd.spot_range = .92
	lcd.spot_angle = 69.
	lcd.spot_attenuation = .71
	lcd.spot_angle_attenuation = .68
	lcd.shadow_enabled = false
	lcd.visible = false
	add_child(lcd)
	# Weak, short skylight return onto the parts that were hidden under
	# the desk. Unlike the LCD this can never light a blacked-out room.
	case_bounce = SpotLight3D.new()
	case_bounce.name = "BoardRebound"
	case_bounce.light_color = Color.html("c8dcec")
	case_bounce.basis = Basis.looking_at(Vector3(-.301,-.083,-.061).normalized(),Vector3.UP)
	case_bounce.spot_range = .817
	case_bounce.spot_angle = 72.
	case_bounce.spot_attenuation = .64
	case_bounce.spot_angle_attenuation = .52
	add_child(case_bounce)
	case_bounce.light_specular = .11
	set_case_position(case_center)

# Approximate a diffuse secondary lobe reflected by a wall patch already
# receiving light. No player tracking, specular bulb or extra shadow map:
# the cone is aimed across its room, not through the partition. Its power
# below is driven solely by the opening or circuit illuminating that wall.
func _surface_return(parent:Node3D, label:String, origin:Vector3, axis:Vector3,
		energy:float, colour:String, reach:float, half_angle:float) -> SpotLight3D:
	var lobe := SpotLight3D.new()
	lobe.name = label
	lobe.position = parent.to_local(origin)
	lobe.basis = Basis.looking_at(axis.normalized(), Vector3.UP)
	lobe.light_color = Color.html(colour)
	lobe.light_energy = energy
	lobe.light_specular = .0
	lobe.spot_range = reach
	lobe.spot_angle = half_angle
	lobe.spot_attenuation = .186
	lobe.spot_angle_attenuation = .64
	lobe.shadow_enabled = false
	parent.add_child(lobe)
	return lobe

func _window(id: String,p: Vector3,b: Vector3,power: float,distance: float,
		spill: float,span: float) -> void:
	var sky := _fill(self,id.capitalize()+"Sky",p,Color.html("badbfb"),
		power,distance,.73)
	var wash := _fill(self,id.capitalize()+"Rebound",b,Color.html("a7bdd5"),
		spill,span,.26)
	wash.light_specular = .0
	daylight[id] = {"sky":sky,"wash":wash,"strength":power,"bounce":spill}
	if id == "kitchen":
		# The west wall receives the blue-gray window wash above the table.
		# Equivalent aperture is entirely inside z<2.55, even at full range.
		daylight[id].plaster = _surface_return(self,"LimewashReturn",
				Vector3(4.036,1.88,1.86),Vector3(1.,-.28,-.19),
				.0,"b8d7f0",2.57,24.)
	else:
		# The white ceiling between the two panels re-radiates a broad
		# north-light lobe. At its outer edge x stays below 3.70, so
		# opening this pair can never brighten the kitchen or corridor.
		daylight[id].plaster = _surface_return(self,"TransomReturn",
				Vector3(1.94,1.874,.25),Vector3(-.128,-.046,1.),
				.0,"b9d8fa",7.49,20.5)
	_transmission(id)

func set_curtain(id: String,closed_fraction: float) -> void:
	if not curtains.has(id) or not is_finite(closed_fraction):
		return
	var covered := clampf(closed_fraction,.0,1.)
	var old: float = curtains[id]
	if old == covered:
		return
	curtains[id] = covered
	_transmission(id)
	if covered <= .0001 or covered >= .9999:
		_refresh_probe(id)

func set_window(id: String, opening: float) -> void:
	if not windows.has(id) or not is_finite(opening):
		return
	var old: float = windows[id]
	var fraction := clampf(opening,.0,1.)
	if old == fraction:
		return
	windows[id] = fraction
	_transmission(id)
	if fraction <= .0001 or fraction >= .9999:
		_refresh_probe(id)

func _transmission(id: String) -> void:
	var covered: float = curtains[id]
	var aperture := sin(float(windows[id])*PI*.5)
	if is_instance_valid(sounds):
		sounds.call("set_window",id,aperture,covered)
	if not daylight.has(id):
		return
	var source: Dictionary = daylight[id]
	# The two windows do not share an exposure control. Neither operation
	# touches WorldEnvironment, the ceiling circuit, the PC, or the other sky.
	var open := 1.-covered
	# The little vent bypasses one pane, not the blind. Once the curtain
	# reaches the sill there is no direct transmission through its fabric.
	source.sky.light_energy = source.strength*(.005+.995*pow(open,1.12)*(1.+.046*aperture))
	source.wash.light_energy = source.bounce*(.003+.997*pow(open,1.31)*(1.+.023*aperture))
	if source.has("plaster"):
		# The wall is already dim when the fabric reaches the sill.
		var strength := .363 if id == "kitchen" else .19
		source.plaster.light_energy = strength * source.bounce / source.get("clear_bounce",source.bounce) * maxf(
				source.wash.light_energy / source.bounce - .003,.0)
		source.plaster.visible = source.plaster.light_energy > .0001
	if id == "room":
		_board_light()

func set_case_position(center: Vector3) -> void:
	if not center.is_finite():
		return
	case_center = center
	case_amount = smoothstep(.615,.998,center.x)
	if is_instance_valid(sounds):
		sounds.call("position_fan",center)
	_board_light()

func _board_light() -> void:
	if not is_instance_valid(case_bounce) or not daylight.has("room"):
		return
	case_bounce.global_position = case_center + Vector3(.301,.083,.061)
	var sky: float = maxf(daylight.room.sky.light_energy/daylight.room.strength-.005,.0)
	case_bounce.light_energy = .329*case_amount*sky
	case_bounce.visible = case_bounce.light_energy > .0001

func set_pc_power(enabled: bool) -> void:
	pc_active = enabled
	if not enabled:
		set_monitor_output(.0)
	if is_instance_valid(sounds):
		sounds.call("set_running",enabled)

func set_monitor_output(weight: float) -> void:
	var previous := display_fraction
	display_fraction = clampf(weight,.0,1.) if is_finite(weight) else .0
	if is_instance_valid(lcd):
		lcd.light_energy = .340*display_fraction if pc_active else .0
		lcd.visible = lcd.light_energy > .0001
	# Don't capture the transient boot screens in the room reflections.
	if (previous>=.999)!=(display_fraction>=.999):
		_refresh_probe("room")

func _reflections() -> void:
	# Two windowed rooms. The probes deliberately ignore first-person limbs,
	# the mirror's subviewport and all other camera-only layers.
	_probe("room",Vector3(1.95,1.25,2.75),Vector3(4.05,2.65,5.65),Vector3(-.14,.04,-.66))
	_probe("kitchen",Vector3(5.40,1.25,1.225),Vector3(2.94,2.65,2.63),Vector3(-.09,.04,-.09))
	# Chrome without a window should reflect the tiles and towel, not an
	# outdoor sky. This short probe never includes the mirror viewport or
	# the player's forearms. No per-frame recapture: only the bath switch.
	if advanced:
		_probe("bath",Vector3(6.04,1.25,4.37),Vector3(1.67,2.65,2.41),Vector3(-.171,.09,.062))

func _probe(id: String,center: Vector3,extent: Vector3,offset: Vector3) -> void:
	var probe := ReflectionProbe.new()
	probe.name = id.capitalize()+"Interior"
	probe.position = center
	probe.size = extent
	probe.origin_offset = offset
	probe.max_distance = 7.3 if id == "bath" else 36.
	probe.box_projection = true
	probe.interior = true
	probe.cull_mask = 1
	probe.intensity = {"room":.72,"kitchen":.85,"bath":.74}[id]
	probe.blend_distance = .14
	probe.enable_shadows = advanced
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	reflections[id] = probe
	var settle := Timer.new()
	settle.name = id.capitalize()+"ExposureSettle"
	settle.one_shot = true
	settle.timeout.connect(_finish_refresh.bind(id))
	add_child(settle)
	settle_timers[id] = settle

func refresh_lighting(id: String) -> void:
	# Called by the furniture module when a local practical lamp changes.
	_refresh_probe(id)

func _refresh_probe(id: String) -> void:
	if not reflections.has(id):
		return
	# Never render six faces on every frame of a sliding blind. Restart the
	# same debounce timer for a rapid double tap, so the final state wins.
	refresh_pending[id] = true
	settle_timers[id].start(.25)

func _finish_refresh(id: String) -> void:
	if not is_inside_tree() or not reflections.has(id):
		return
	refresh_pending[id] = false
	var probe: ReflectionProbe = reflections[id]
	# Request a one-shot refresh by re-entering the scenario. The node stays
	# UPDATE_ONCE and never captures a moving arm or jams the normal viewport.
	remove_child(probe)
	add_child(probe)

func _fill(parent: Node3D, label: String, p: Vector3, color: Color, strength: float,
		radius: float, falloff: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = label
	lamp.position = p
	lamp.light_color = color
	lamp.light_energy = strength
	lamp.light_specular = .0 if label.ends_with("Sky") else .15
	lamp.omni_range = radius
	lamp.omni_attenuation = falloff
	lamp.shadow_enabled = false
	parent.add_child(lamp)
	return lamp

func _install(id: String, info: Dictionary) -> void:
	var circuit := Node3D.new()
	circuit.name = id.capitalize()
	add_child(circuit)
	circuit.position = info.base
	var fixture := Fixture.new()
	var warm := Color.html(info.color)
	var state := fixture.build(circuit,id,warm)
	# Wide, shadowed downlight and a short soft ceiling bounce. The latter is
	# intentionally local to the shade so the glow doesn't light the next room.
	var down := SpotLight3D.new()
	down.name = "PooledLight"
	down.position = Vector3.DOWN * float(info.drop)
	down.basis = Basis.looking_at(Vector3.DOWN,Vector3.FORWARD)
	down.light_color = warm
	down.light_energy = info.power
	down.light_size = .113 if id=="room" else (.076 if id=="kitchen" else .053)
	down.light_specular = .47
	down.spot_range = info.range
	down.spot_angle = info.angle
	down.spot_attenuation = .96
	down.spot_angle_attenuation = .97
	down.shadow_enabled = true
	down.shadow_normal_bias = .48
	down.shadow_bias = .019
	down.shadow_blur = 1.16
	circuit.add_child(down)
	state["key"] = down
	# Diffuse return off the whitewashed ceiling: the upper cupboard should
	# still catch warm light above the soft boundary of the pendant's shade.
	# Non-shadowing return volumes stop inside their own wall. The cloakroom
	# has a particularly narrow, 1.18m-wide corridor between two partitions.
	var reach:float = {"room":2.036,"kitchen":1.336,"bath":.806,"hall":.669}[id]
	var return_energy := .37 if id=="room" else (.285 if id=="kitchen" else .19)
	state["spill"] = _fill(circuit,"CeilingBounce",Vector3.DOWN*maxf(info.drop,.23),
		warm,return_energy,reach,.43)
	state.spill.light_specular = .0
	state["spill_power"] = state.spill.light_energy
	if id == "hall":
		state["door_spill"] = _fill(circuit,"DoorBounce",Vector3(.0,-.993,1.283),
			Color.html("f4d0a6"),.344,.676,.22)
		state.door_spill.light_specular = .0
		# The entrance has a permanent doorless opening. Its painted west
		# jamb sends a diffuse return into that aperture. It fades with
		# the hall light, leaving both blackout curtains fully independent.
		state["passage"] = _surface_return(circuit,"DoorwayReturn",
				Vector3(4.172,1.891,2.493),Vector3(1.,-.59,-.193),
				.478,"f6e8d6",.924,57.)
	if id=="room" or id=="kitchen":
		var living := id=="room"
		var bounce := _fill(circuit,"PlasterReturn",
			Vector3(-1.206,-.829,2.104) if living else Vector3(.135,-.797,.063),
			Color.html("f8e3d3" if living else "f4d4b8"),.433 if living else .106,1.914 if living else 1.276,.244)
		bounce.light_specular = .0
		state["rebound"] = bounce
		state["return_power"] = bounce.light_energy
	if id == "room":
		# The parquet between bed and ceiling fixture returns a weak,
		# warm wash into the shaded half of the papered wall. Its cone
		# never reaches the divider on the east side of the room.
		state["floor_bounce"] = _surface_return(circuit,"OakReturn",
				Vector3(1.823,.203,3.478),Vector3(-.57,1.,1.02),
				.283,"ffd4a5",3.3,42.)
	var plate := Node3D.new()
	plate.name = "Switch" + id.capitalize()
	plate.position = info.switch
	plate.basis = Basis.looking_at(-Vector3(info.normal),Vector3.UP)
	add_child(plate)
	state["rocker"] = fixture.wall_switch(plate)
	state["locator"] = fixture.locator
	state["target"] = plate.position + plate.basis.z*.029
	state["id"] = "light_" + id
	switches[state.id] = id
	circuits[id] = state
	state["on"] = true
	state["filament"] = 1.
	state["light_group"] = []
	for key in ["key","spill","door_spill","rebound","passage","floor_bounce"]:
		if state.has(key):
			var source:Light3D = state[key]
			state.light_group.append({"source":source,"power":source.light_energy,"colour":source.light_color})
	state.rocker.rotation.x = -.168
	_feed(1.,id)

func _feed(fraction: float, id: String) -> void:
	# A cooling filament loses its short wavelengths before going dark.
	# Keep the latch independent from its measured optical response.
	var s:Dictionary = circuits[id]
	var heat := clampf(fraction,.0,1.)
	var level := heat*heat
	s.filament = heat
	for entry:Dictionary in s.light_group:
		var light:Light3D = entry.source
		var nominal:Color = entry.colour
		light.light_color = nominal*Color(1.,.69+.31*heat,.46+.54*heat)
		light.light_energy = entry.power*level
		light.visible = level>.0001
	# Milk glass cools more slowly than the floor loses illumination.
	s.shade.emission_energy_multiplier = 1.12*heat
	s.bulb.emission_energy_multiplier = 1.92*lerpf(heat,level,.57)
	s.locator.emission_energy_multiplier = .38*(1.-smoothstep(.0,.23,heat))

func get_apt_stations() -> Array:
	var result := []
	for id: String in circuits:
		var state: Dictionary = circuits[id]
		var action := "Выключить" if state.on else "Включить"
		# The aim point stays fixed on the wall.  The hand follows the real
		# rocker in local space as it snaps through the centre of its travel.
		var normal: Vector3 = CIRCUITS[id].normal
		var approach: Vector3 = CIRCUITS[id].switch + normal * .56
		approach.y = .0
		# Keep the entire free left hand clear of the cabinet end panel
		# even when the actor starts diagonally behind the switch.
		if id == "room":
			approach.z += .160
		elif id == "hall":
			# Reach obliquely: the coat hangs to the right of this key,
			# and the entrance handle is behind the actor's left elbow.
			approach.z -= .200
		result.append({"id":state.id,"kind":"switch","radius":1.35,"target":state.target,
			"normal":normal,"approach":approach,"rocker":state.rocker,"on":state.on,
			"label":"%s свет • %s" % [action, CIRCUITS[id].name]})
	return result

func apt_interact(_player: Node, station_id: String) -> void:
	if not switches.has(station_id):
		return
	var id: String = switches[station_id]
	# Mechanical latch snaps through centre and settles against the stop.
	# Preserve the immediate logical state even on two very fast presses.
	var circuit: Dictionary = circuits[id]
	if circuit.has("transition") and circuit.transition.is_valid():
		circuit.transition.kill()
	circuit.on = not circuit.on
	var settled := -.168 if circuit.on else .168
	var snap := create_tween().set_parallel(true)
	circuit["transition"] = snap
	moving_rockers[id] = {"t":.0,"start":float(circuit.rocker.rotation.x),"finish":settled}
	set_physics_process(true)
	# Delay until the toggle passes the contact. On a quick second tap
	# the new tween begins at the actual current temperature, not 0/1.
	var duration := .098 if circuit.on else .175
	snap.tween_method(_feed.bind(id),float(circuit.filament),1. if circuit.on else .0,duration) \
		.set_delay(.025).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_refresh_probe(id)
	if sounds:
		sounds.call("switch_click", circuits[id].target, circuits[id].on)

# The actuator and its resting fingertip are sampled on the same physics
# clock, even at 30, 60 or 120 Hz display rates. A rapid reversal starts from
# the *current* angle; the glowing filament retains its independent smooth tween.
func _physics_process(delta:float) -> void:
	for id:String in moving_rockers.keys():
		var stroke:Dictionary = moving_rockers[id]
		var key:Node3D = circuits[id].rocker
		var age:float = stroke.t + delta
		stroke.t = age
		var overshoot:float = 1.11 * stroke.finish
		if age < SPRING_STRIKE:
			var u := .5 - .5 * cos(PI * age / SPRING_STRIKE)
			key.rotation.x = lerpf(stroke.start,overshoot,u)
		elif age < SPRING_STRIKE + SPRING_SETTLE:
			var v := (age - SPRING_STRIKE) / SPRING_SETTLE
			key.rotation.x = lerpf(overshoot,stroke.finish,v)
		else:
			key.rotation.x = stroke.finish
			moving_rockers.erase(id)
	if moving_rockers.is_empty():
		set_physics_process(false)

# A pair of clipped penumbrae, one on the plaster and one on the backsplash.
# These receive only ambient contact, not a directional shadow from the sun.
# Y/Z bounds follow Kitchen's real kitchen cabinets, stove and refrigerator.
func _kitchen_contact() -> void:
	var spans: Array[Vector4] = [
		Vector4(.175,1.480,1.041,2.180), Vector4(1.038,1.546,1.602,1.886),
		Vector4(.101,.005,1.604,.860), Vector4(1.657,.024,2.263,1.636)
	]
	var fade := PackedFloat32Array([.183,.143,.120,.178])
	var weight := PackedFloat32Array([.445,.332,.388,.411])
	for tiled: bool in [false,true]:
		var origin := Vector2(.044,.765) if tiled else Vector2(.001,.001)
		var bounds := Vector2(1.638,1.81) if tiled else Vector2(2.449,2.496)
		var size := bounds-origin
		var nw := 78 if tiled else 106
		var nh := 52 if tiled else 108
		var src := Image.create(nw,nh,false,Image.FORMAT_RGBA8)
		for j in nh:
			var y := bounds.y-size.y*(j+.5)/nh
			for i in nw:
				var z := origin.x+size.x*(i+.5)/nw
				var shade := .0
				for k in spans.size():
					var box := spans[k]
					var dz := maxf(box.x-z,z-box.z)
					var dy := maxf(box.y-y,y-box.w)
					if maxf(dz,dy)>fade[k]:
						continue
					var d := Vector2(maxf(dz,0.),maxf(dy,0.)).length()+minf(maxf(dz,dy),0.)
					shade = maxf(shade,weight[k]*(1.-smoothstep(-fade[k]*.29,fade[k],d)))
				# An ambient contact decal attenuates its receiver; it never
				# acts as a flat area light when the kitchen is blacked out.
				src.set_pixel(i,j,Color(.0,.0,.0,.858*shade))
		src.generate_mipmaps()
		var finish := StandardMaterial3D.new()
		finish.resource_name = "lamp/Cabinet ambient edge"
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		finish.albedo_texture = ImageTexture.create_from_image(src)
		finish.texture_repeat = false
		finish.render_priority = -7
		finish.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var surface := QuadMesh.new()
		surface.size = size
		var part := MeshInstance3D.new()
		part.name = "Cabinet contact tile" if tiled else "Cabinet contact wall"
		var center := (origin+bounds)*.5
		part.position = Vector3(6.7701 if tiled else 6.7982,center.y,center.x)
		part.rotation.y = -PI*.5
		part.mesh = surface
		part.material_override = finish
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)

func get_tier_snapshot() -> Dictionary:
	var switches_on:Dictionary={}
	for id:String in circuits:
		switches_on[id]=bool(circuits[id].on)
	var bed:=get_node_or_null("Bedside")
	return {"switches":switches_on,"sconce":is_instance_valid(bed) and bool(bed.get("lit"))}

func restore_tier_snapshot(data:Dictionary) -> void:
	var requested:Dictionary=data.get("switches",{})
	for id:String in circuits:
		if not requested.has(id):continue
		var circuit:Dictionary=circuits[id]
		var on:bool=bool(requested[id])
		circuit.on=on
		circuit.rocker.rotation.x=-.168 if on else .168
		_feed(1. if on else 0.,id)
		if not on:_refresh_probe(id)
	var bed:=get_node_or_null("Bedside")
	if is_instance_valid(bed) and bed.has_method("restore_stop"):
		bed.call("restore_stop",bool(data.get("sconce",false)))
