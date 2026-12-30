extends SubViewport
## Two private worlds share the same fixed camera. The hall is rendered once,
## again only for a resize. Posing the actors never redraws
## the steelwork or its lighting. No always-on viewport, physics or input.

const Hall = preload("res://scripts/aim_arena/hall.gd")
const Lighting = preload("res://scripts/arena_lighting.gd")
const Athlete = preload("res://scripts/aim_arena/athlete.gd")
const Playback = preload("res://scripts/aim_arena/playback.gd")
const DESIGN_ASPECT := 3.25

var backdrop := SubViewport.new()
var hall := Hall.new()
var camera: Camera3D
var players: Array[Athlete] = []
var _aspect := DESIGN_ASPECT
var _span := 0.5
var _dirty := true
var _swapped := false


func _init() -> void:
	for viewport: SubViewport in [self, backdrop]:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport.world_3d = World3D.new()
		viewport.gui_disable_input = true
		viewport.audio_listener_enable_3d = false
	transparent_bg = true


var _initial_mode := "RIFLE"
const SUN := Color("#ffdfae")
const CLOUD := Color("#dfebff")
const EYE := 1.01
const AZIMUTH := -43.0


func set_map(mode: String, map_name: String) -> void:
	_initial_mode = mode
	hall.select(mode, map_name)


func _ready() -> void:
	camera = _camera(self, 0.56)
	_light(self, Vector3(-38, AZIMUTH, 0), SUN, 1.32)
	_light(self, Vector3(-23, 154, 0), Color("#e7f2ff"), 1.84)
	for i in 2:
		var actor := Athlete.new()
		add_child(actor)
		actor.build(i == 0, _initial_mode)
		players.append(actor)
	add_child(backdrop)
	_camera(backdrop, 0.48)
	Lighting.contact_shadows(backdrop.world_3d.environment, backdrop.msaa_3d != Viewport.MSAA_DISABLED)
	_light(backdrop, Vector3(-42, AZIMUTH, 0), SUN, 0.70, true)
	_light(backdrop, Vector3(-51, 166, 0), CLOUD, 0.18)
	backdrop.add_child(hall)
	hall.build()


func _camera(viewport: SubViewport, ambient: float) -> Camera3D:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9ab9d1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = CLOUD
	env.ambient_light_energy = ambient
	viewport.world_3d.environment = env
	if viewport == backdrop and RenderingServer.get_current_rendering_method() == "forward_plus":
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.04
		env.tonemap_white = 4.5
		env.ambient_light_energy = 0.29
		env.ambient_light_color = Color("#adcdfa")
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.075
		env.adjustment_contrast = 1.045
		env.fog_enabled = true
		env.fog_light_color = Color("#b2ccdf")
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 11.0
		env.fog_depth_end = 42.0
		env.fog_depth_curve = 1.65
	var lens := Camera3D.new()
	viewport.add_child(lens)
	lens.keep_aspect = Camera3D.KEEP_HEIGHT
	lens.fov = 17.35
	lens.near = 0.5
	lens.far = 34.0
	lens.position = Vector3(0, EYE, 8.58)
	lens.look_at(Vector3(0, 0.922, 0))
	lens.current = true
	return lens


func _light(viewport: SubViewport, angles: Vector3, color: Color, strength: float, shade := false) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = 1.48 if shade and RenderingServer.get_current_rendering_method() == "forward_plus" else strength
	light.light_specular = 0.15 if viewport == backdrop else 0.45
	if shade:
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		light.directional_shadow_max_distance = 17.0
		light.shadow_bias = 0.045
		light.shadow_normal_bias = 0.36
		light.shadow_blur = 1.4
		light.shadow_enabled = true
	viewport.add_child(light)


func fit(screen: Vector2, density: float) -> void:
	# Atlas: render the two moving figures into adjacent squares instead of
	# clearing and resolving a wide empty gap between them on every frame.
	var cap := 390.0 if density < 1.0 else 570.0
	var pixels := clampi(roundi(minf(screen.y, cap) * density), 2, 570)
	var smoothing := Viewport.MSAA_DISABLED if density < 1 else Viewport.MSAA_2X
	msaa_3d = smoothing
	if size != Vector2i(pixels * 2, pixels):
		size = Vector2i(pixels * 2, pixels)
	var factor := minf(1.0, 1920.0 / maxf(1, screen.x)) * density
	var background_size := Vector2i((screen * factor).round().max(Vector2(2, 2)))
	if backdrop.size != background_size or backdrop.msaa_3d != smoothing:
		backdrop.msaa_3d = smoothing
		Lighting.contact_shadows(backdrop.world_3d.environment, density >= 1.0)
		backdrop.size = background_size
		_aspect = float(background_size.x) / background_size.y
		_span = minf(0.47, 1.0 / _aspect)
		# The hall stretches in the shorter cup panel, never the characters.
		hall.scale.x = _aspect / DESIGN_ASPECT
		_dirty = true


func _panel(left: bool) -> Rect2:
	return Rect2((0.24 if left else 0.76) - _span * 0.5, 0, _span, 1.0)


func draw_players(ui: Control, opacity: float) -> void:
	for id in 2:
		_draw_shadow(ui, id, opacity)
	var texture := get_texture()
	for i in 2:
		var region := Rect2(i * size.y, 0, size.y, size.y)
		var lane := _panel(i == 0)
		var dest := Rect2(lane.position * ui.size, lane.size * ui.size)
		ui.draw_texture_rect_region(texture, dest, region, Color(Color.WHITE, opacity))


func pause_drawing() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if backdrop.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		backdrop.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_dirty = true


func pose(frame: Playback) -> void:
	_swapped = frame.swapped
	if _dirty:
		_dirty = false
		backdrop.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 2:
		var actor: Athlete = players[i]
		var attacking := frame.winner == i
		actor.place((i == 0) != frame.swapped, 1.33)
		actor.pose(frame.round_number, frame.time, frame.approach, maxf(frame.pulse,frame.miss_pose) if attacking else frame.reply_pose,
				frame.flinch if attacking else frame.stagger, 0.0 if attacking else frame.drop,
				frame.relax, "BODY" if attacking else frame.zone, frame.mode)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func projected(id: int, is_tip: bool) -> Vector2:
	var actor: Athlete = players[id]
	return projected_point(id,actor.to_global(actor.tip if is_tip else actor.target))


# Both lanes use an atlas square. Keep its exact transform when a free-air
# tracer is reprojected from its captured world-space points.
func projected_point(id: int,point: Vector3) -> Vector2:
	var left := (id == 0) != _swapped
	var uv := camera.unproject_position(point) / float(size.y)
	if not left:
		uv.x -= 1.0
	var lane := _panel(left)
	return lane.position + uv * lane.size


func airshot_world_points(id: int,end: Vector2) -> PackedVector3Array:
	var actor: Athlete = players[id]
	var source := actor.to_global(actor.tip)
	var depth := -camera.to_local(source).z
	if depth<=camera.near: return PackedVector3Array()
	var left := (id == 0) != _swapped
	var lane := _panel(left)
	var uv := (end-lane.position)/lane.size
	if not left: uv.x += 1.0
	var free_point := camera.project_position(uv*float(size.y),depth)
	return PackedVector3Array([source,free_point])


# Draw a camera-projected, articulated contact shadow on the floor plane.
# Its silhouette bends with the body; no animated shadow maps are needed.
func _ground_point(actor: Athlete, p: Vector3, left: bool, canvas: Vector2) -> Vector2:
	var world := actor.to_global(p)
	world += Vector3(-sin(deg_to_rad(AZIMUTH)), -1, -cos(deg_to_rad(AZIMUTH))) * (world.y - 0.007)
	var uv := camera.unproject_position(world) / float(size.y)
	if not left:
		uv.x -= 1.0
	var lane := _panel(left)
	return (lane.position + uv * lane.size) * canvas


func _draw_shadow(ui: Control, id: int, opacity: float) -> void:
	var actor: Athlete = players[id]
	var left := (id == 0) != _swapped
	var hip := _ground_point(actor,actor.body.position,left,ui.size)
	var shoulder := _ground_point(actor,actor.body.transform * Vector3(0,0.44,0),left,ui.size)
	var head := _ground_point(actor,actor.helmet.position,left,ui.size)
	var hand := _ground_point(actor,actor.marker.position,left,ui.size)
	var end := _ground_point(actor,actor.tip,left,ui.size)
	var shade := Color(0.09,0.12,0.18,0.32*opacity)
	var u := minf(ui.size.y,ui.size.x*0.47)
	for i in 2:
		var ankle := _ground_point(actor,actor.feet[i].position,left,ui.size)
		var knee := _ground_point(actor,actor.thighs[i].position,left,ui.size)
		_soft_strip(ui, ankle, knee, hip, u*0.024, u*0.022, u*0.017, shade)
	_soft_strip(ui, hip, shoulder, head, u*0.026, u*0.022, u*0.018, Color(shade,0.31*opacity))
	_soft_strip(ui, shoulder, hand, end, u*0.013, u*0.011, u*0.005, Color(shade,0.184*opacity))


func _soft_strip(ui: Control, a: Vector2, b: Vector2, c: Vector2, waist: float, mid: float, edge: float, tint: Color) -> void:
	var rise := Vector2(0, 0.53)
	for k in 3:
		var grow := 1.0 + k*0.33
		var cloud := PackedVector2Array()
		for q in 7:
			var sample := Vector2.RIGHT.rotated(TAU*q/7.0) * Vector2(1.0,rise.y) * grow
			cloud.append(a+sample*waist)
			cloud.append(b+sample*mid)
			cloud.append(c+sample*edge)
		var outline := Geometry2D.convex_hull(cloud)
		if outline.size() > 3:
			outline.resize(outline.size()-1)
			ui.draw_colored_polygon(outline, Color(tint,tint.a * (0.63 if k==0 else 0.31)))
