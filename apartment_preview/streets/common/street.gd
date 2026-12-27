extends Node3D
## The exterior is a child of the apartment's existing Lighting branch.
## Work parks this branch and the owning SubViewport; no second 3D world,
## no outside navigation, and no work while HOME owns the window.
const LAYER := 1 << 15
const NEAR_SHADOW_LAYER := 1 << 16
# Tags obtained from exact, native mesh inventories; all unlisted geometry,
# moving actors, trees, street furniture and far regions keep cast off.
const NEAR_CASTERS := {
	&"starter":["Starter exterior · band 04 zone +00","Starter exterior · band 04 zone +01"],
	&"middle":["M_exterior_Facade A _ ","M_exterior_Facade B _ "],
	&"high":["HighStreet_-1_1_48m","HighStreet_0_1_48m"]
}
const SHADOW_REACH := {&"starter":44.,&"middle":65.,&"high":112.}
const SHADOW_CAP := {&"starter":32000,&"middle":11500,&"high":53500}
const BASE := "res://apartment_preview/streets/"
const ART_SET := "b9c263863bbc7f491d339963bf2e3e077663f8a3a05918196d694cc3db60ab5a"
const SOURCES := {
	&"starter":"a172eefb6d3a7fd9e8af339bf1029baca2bbe4564aee5191920f6bc3b4df956a",
	&"middle":"5c75450872aef0902f71354c960782155b36d60de3d877fe014391b6c85389b6",
	&"high":"88fb9300da274095e6b90ba3928a90a6a118ea19c2260e9581fb86cdfa5cb345"
}
const MOUNTS := {&"starter":Vector3(1.95,-3.30,0.),&"middle":Vector3(2.255,0.,0.),&"high":Vector3(1.95,0.,0.)}
const LEVELS := {&"starter":-6.05,&"middle":-23.745,&"high":-42.825}
var tier_id := &"starter"
var phase := &"day"
var asset_path := ""
var _geometry: Node3D
var _street_key: DirectionalLight3D
var _street_fill: DirectionalLight3D
var _lights: Array[Dictionary] = []
var _triangles := 0
var _surfaces := 0
var _meshes := 0
var _load_us := 0
var _shadow_meshes: Array[MeshInstance3D] = []
var _shadow_triangles := 0
var _bounded_shadows := false
var _traffic: Node3D
var _kit: Node3D
var _district: Node3D
var _sky_phase:=&""
var _sun_energy := 0.
var _sun_colour := Color.WHITE
var _winter := preload("res://apartment_preview/streets/common/winter.gd").new()

static func install(lighting:Node3D,id:StringName) -> Node3D:
	if not MOUNTS.has(id):return null
	var folder:=BASE+String(id)+"/"
	var path:=folder+"street.scn" if ResourceLoader.exists(folder+"street.scn","PackedScene") else folder+"street.glb"
	# the explicit compare switch is confined to this standalone candidate;
	# the normal launcher never sets it and no user files are involved.
	if OS.get_environment("FTL_STREETS_LEGACY_A_B") == "1":return null
	if not ResourceLoader.exists(path,"PackedScene"):return null
	var started := Time.get_ticks_usec()
	var scene := ResourceLoader.load(path,"PackedScene") as PackedScene
	if scene==null:return null
	var imported:=scene.instantiate() as Node3D
	if imported==null:return null
	# Refuse executable, interactive, or rendering surfaces in a static import.
	var pending:Array[Node] = [imported]
	var real_meshes := 0
	while not pending.is_empty():
		var n:Node=pending.pop_back()
		if n.get_script()!=null or n is Camera3D or n is Light3D or n is Viewport or n is CollisionObject3D or n is AnimationMixer:
			imported.free()
			push_error("Bad static exterior content at "+path)
			return null
		if n is MeshInstance3D and (n as MeshInstance3D).mesh!=null:real_meshes+=1
		pending.append_array(n.get_children())
	if real_meshes<1:
		imported.free()
		return null
	var enclosure:=new()
	enclosure.name="Street"
	enclosure.tier_id=id
	enclosure.asset_path=path
	enclosure.phase=&"day" if id==&"middle" else &"evening"
	enclosure.position=MOUNTS[id]
	imported.name="OutdoorArchitecture"
	enclosure._geometry=imported
	enclosure.add_child(imported)
	lighting.add_child(enclosure)
	enclosure._load_us=Time.get_ticks_usec()-started
	return enclosure

func _ready() -> void:
	# Every child starts in INHERIT so that inherited pause modes stay exact.
	_prepare_surface(_geometry,true)
	if tier_id==&"high":
		_district=preload("res://apartment_preview/streets/high/business_district.gd").new()
		_district.name="BusinessDistrict"
		add_child(_district)
		_prepare_surface(_district,false)
	_winter.name = "Winter"
	add_child(_winter)
	var sky := get_parent().get_node("WinterSky" if tier_id==&"starter" else "NorthSky") as WorldEnvironment
	_winter.build(tier_id, LEVELS[tier_id]-position.y, _geometry, sky)
	_prepare_surface(_winter,false)
	_day_rig()
	_bind_near_shadows()
	_kit=_mount_optional("kit_mount.gd","StreetKit")
	_traffic=_mount_optional("traffic.gd","StreetTraffic")
	if _kit:_prepare_surface(_kit,false)
	if _traffic:
		_prepare_surface(_traffic,false)
		_traffic.call("set_evening",phase!=&"day")

func _mount_optional(script_name:String, node_name:String) -> Node3D:
	var p:=BASE+"common/"+script_name
	if not ResourceLoader.exists(p,"Script"):return null
	var f:=ResourceLoader.load(p,"Script") as Script
	if f==null or not f.can_instantiate():return null
	var n:Node3D=f.new() as Node3D
	if n==null:return null
	n.name=node_name
	if n.has_method("configure"):n.call("configure",tier_id)
	add_child(n)
	return n

func _prepare_surface(root:Node, count_static:bool) -> void:
	if root==null:return
	var pending:Array[Node]=[root]
	while not pending.is_empty():
		var n:Node=pending.pop_back()
		n.process_mode=Node.PROCESS_MODE_INHERIT
		if n is VisualInstance3D:
			(n as VisualInstance3D).layers=LAYER
		if n is MeshInstance3D:
			var m:=n as MeshInstance3D
			# Layer-local direct light outside never enters the interior shadow
			# atlas; no distant façade gets one more draw into apartment probes.
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if count_static and m.mesh is ArrayMesh:
				var mesh:=m.mesh as ArrayMesh
				_meshes+=1
				var once := 0
				for k in mesh.get_surface_count():
					_surfaces+=1
					var length:=mesh.surface_get_array_index_len(k)
					if length<1:length=mesh.surface_get_array_len(k)
					if mesh.surface_get_primitive_type(k)==Mesh.PRIMITIVE_TRIANGLES:once+=int(length/3.)
				_triangles+=once
				for allow:String in NEAR_CASTERS[tier_id]:
					if String(m.name).begins_with(allow) and _shadow_triangles+once<=int(SHADOW_CAP[tier_id]):
						_shadow_meshes.append(m)
						_shadow_triangles+=once
						break
		pending.append_array(n.get_children())

func _bind_near_shadows() -> void:
	if _street_key==null or _shadow_meshes.is_empty():return
	if RenderingServer.get_current_rendering_method()!="forward_plus":return
	if OS.get_environment("FTL_STREETS_NO_NEAR_SHADOWS")=="1":return
	var allowed:=false
	for property:Dictionary in _street_key.get_property_list():
		if property.name==&"shadow_caster_mask":
			allowed=true
			break
	if not allowed:return
	for mesh:MeshInstance3D in _shadow_meshes:
		mesh.layers=LAYER|NEAR_SHADOW_LAYER
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_street_key.set("shadow_caster_mask",NEAR_SHADOW_LAYER)
	_street_key.directional_shadow_max_distance=float(SHADOW_REACH[tier_id])
	_street_key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	_street_key.shadow_bias=.023
	_street_key.shadow_normal_bias=.67
	_street_key.shadow_enabled=true
	# The old inside fixtures keep their original luminance/shadow behavior.
	# Their caster masks explicitly exclude both layers of the new exterior.
	for n:Node in get_parent().get_children():
		if n is DirectionalLight3D:
			var lamp:=n as DirectionalLight3D
			if (lamp.light_cull_mask&1)!=0:
				lamp.set("shadow_caster_mask",int(lamp.get("shadow_caster_mask"))&~(LAYER|NEAR_SHADOW_LAYER))
	_bounded_shadows=true

func _outside_light(n:String, aim:Vector3, watt:float, colour:String) -> DirectionalLight3D:
	var l:=DirectionalLight3D.new()
	l.name=n
	l.basis=Basis.looking_at(aim.normalized(),Vector3.UP)
	l.light_cull_mask=LAYER
	l.light_energy=watt
	l.light_color=Color.html(colour)
	l.light_specular=.18
	l.shadow_enabled=false
	add_child(l)
	return l

func _bind_lamp(light:DirectionalLight3D,day_energy:float,evening_energy:float,day_color:String,evening_color:String) -> void:
	if light==null:return
	_lights.append({"node":light,
		"day_energy":day_energy,"evening_energy":evening_energy,
		"day_colour":Color.html(day_color),"evening_colour":Color.html(evening_color)})

func _day_rig() -> void:
	var inherited_key:=get_parent().get_node_or_null("OpenSkyOnNorthFacades") as DirectionalLight3D
	var inherited_fill:=get_parent().get_node_or_null("OpenSkyCrossFill") as DirectionalLight3D
	if tier_id==&"starter":
		_street_key=_outside_light("StreetKey",Vector3(-.26,-.64,-1.),1.10,"e3ebf2")
		_street_fill=_outside_light("StreetCrossFill",Vector3(.934,-.304,-.193),.25,"c3d6e8")
		_bind_lamp(_street_key,1.38,.165,"ffe2c5","91abeb")
		_bind_lamp(_street_fill,.35,.08,"c3d6e8","8195bf")
	else:
		_street_key=inherited_key
		_street_fill=inherited_fill
		_bind_lamp(inherited_key,1.28,.25 if _district else .16,"ffe4cd","8da4d7")
		_bind_lamp(inherited_fill,.30,.082,"cdd9e0","8aa2c1")
	# High also adjusts the sky and transmitted light at the glazing.
	set_preview_phase(phase)

static func phase_at(minute: int) -> StringName:
	var t := posmod(minute,1440)
	if t < 360 or t >= 1320: return &"night"
	if t < 480: return &"dawn"
	if t < 1020: return &"day"
	if t < 1140: return &"sunset"
	return &"evening"

func set_clock_minute(minute: int) -> bool:
	return set_preview_phase(phase_at(minute))

func set_preview_phase(mode:StringName) -> bool:
	const FADE := {&"day":0., &"dawn":.58, &"sunset":.72, &"evening":1., &"night":1.}
	if not FADE.has(mode):return false
	if not is_inside_tree() or not can_process():return false
	if _sky_phase==mode:return true
	_sky_phase=mode
	phase=mode
	var fade: float = FADE[mode]
	var lamps := mode != &"day"
	if _traffic: _traffic.call("set_evening",lamps)
	if _district:
		_district.call("set_phase",lamps,fade)
		get_parent().world.environment.ambient_light_color = Color("a7b3c5").lerp(Color("7386ac"),fade)
	sync_window_light()
	_winter.set_phase(mode,fade)
	for item:Dictionary in _lights:
		var light:=item.node as DirectionalLight3D
		if not is_instance_valid(light):continue
		light.light_energy = lerpf(item.day_energy,item.evening_energy,fade)
		light.light_color = item.day_colour.lerp(item.evening_colour,fade)
		if mode == &"night": light.light_energy *= .49
		if light == _street_key and lamps and fade < 1.:
			light.light_color = Color("ff975f" if mode == &"sunset" else "ffc4b2")
	return true

func sync_window_light() -> void:
	# The starter builds its windows after installing Street. Keep the rest
	# values so repeated curtain, window and clock changes never compound.
	var rig := get_parent()
	var windows: Dictionary = rig.daylight
	if windows.is_empty(): return
	var sun: DirectionalLight3D = rig.get_node("LowSun" if tier_id==&"starter" else "DiffuseWinterSun")
	var tint: String = {&"day":"ffffff",&"dawn":"ffd9e2",&"sunset":"ffb681",
		&"evening":"a1bdeb",&"night":"8199d3"}[phase]
	var power: float = {&"day":1.,&"dawn":.6,&"sunset":.51,&"evening":.21,&"night":.12}[phase]
	if _sun_energy == 0.:
		_sun_energy = sun.light_energy
		_sun_colour = sun.light_color
	sun.light_energy = _sun_energy*power
	sun.light_color = _sun_colour*Color(tint)
	for zone: String in windows:
		var source: Dictionary = windows[zone]
		var bounce := "bounce" if tier_id==&"starter" else "return_power"
		if not source.has("clear_sky"):
			source.clear_sky = source.sky.light_color
			source.clear_wash = source.wash.light_color
			source.clear_strength = source.strength
			source.clear_bounce = source[bounce]
		source.sky.light_color = source.clear_sky*Color(tint)
		source.wash.light_color = source.clear_wash*Color(tint)
		source.strength = source.clear_strength*power
		source[bounce] = source.clear_bounce*power
		rig.call("_transmission",zone)

func descriptor() -> Dictionary:
	return debug_status()

func debug_status() -> Dictionary:
	var ticks:int=0
	if is_instance_valid(_traffic) and _traffic.has_method("debug_tick_count"):
		ticks=int(_traffic.call("debug_tick_count"))
	var view:=get_viewport() if is_inside_tree() else null
	var draw:bool=is_instance_valid(view) and is_visible_in_tree() and not view.disable_3d
	if draw and view is SubViewport:draw=(view as SubViewport).render_target_update_mode!=SubViewport.UPDATE_DISABLED
	return {"id":tier_id,"native":true,"asset":asset_path,"asset_source_sha256":SOURCES[tier_id],
		"blender_pack_sha256":ART_SET,"mount_m":position,"road_y_m":LEVELS[tier_id],
		"mesh_instances":_meshes,"surfaces":_surfaces,"triangles":_triangles,"load_us":_load_us,
		"phase":phase,"native_render_permitted":draw,"process_permitted":can_process(),
		"traffic_live":is_instance_valid(_traffic),"traffic_ticks":ticks,"kit_live":is_instance_valid(_kit),
		"light_layer":LAYER,"physics":false,
		"near_shadow_active":_bounded_shadows,"near_shadow_mask":NEAR_SHADOW_LAYER,
		"near_shadow_chunks":_shadow_meshes.size() if _bounded_shadows else 0,
		"near_shadow_triangles":_shadow_triangles if _bounded_shadows else 0,
		"near_shadow_distance":float(SHADOW_REACH[tier_id]) if _bounded_shadows else 0.}
