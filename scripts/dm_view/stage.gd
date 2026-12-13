extends SubViewport

const Flow = preload("res://scripts/dm_view/timeline.gd")
const Space = preload("res://scripts/dm_view/space.gd")
const Layout = preload("res://scripts/dm_view/layout.gd")
const Court = preload("res://scripts/dm_view/courtyard.gd")
const Sound = preload("res://scripts/dm_view/sound.gd")
const Runner = preload("res://scripts/dm_view/runner.gd")

var crowd := Space.new()
var audio := Sound.new()
var camera := Camera3D.new()
var listener := AudioListener3D.new()
var sun := DirectionalLight3D.new()
var _world := Node3D.new()
var _yaw := 0.0
var _life := -1
var _swing := 0.0
var _boom := 1.0
var _shoulder := 1.0
var _full := true
var _dynamic := true
var _pixel_budget := 1760.0
var _slow := 0.0
var _frame_seconds := 0.0
var _frames := 0
var _layout := Vector2.ZERO
var _density := 1.0
var spawn_cut := 0.0

func _init() -> void:
	world_3d = World3D.new()
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	audio_listener_enable_3d = true

func _ready() -> void:
	add_child(_world)
	_world.add_child(camera)
	camera.current = true
	_world.add_child(listener)
	listener.make_current()
	camera.near = 0.19
	camera.far = 85.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = 54.0
	var env := Environment.new()
	var sky := Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_horizon_color = Color("#e5d7ba")
	atmosphere.sky_top_color = Color("#5283ac")
	atmosphere.sky_curve = 0.194
	atmosphere.ground_horizon_color = Color("#ddcdab")
	sky.sky_material = atmosphere
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true
	env.fog_light_color = Color("#cad2ce")
	env.fog_density = 0.0032
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#deeaff")
	env.ambient_light_energy = 0.514
	world_3d.environment = env
	sun.rotation_degrees = Vector3(-48,-32,0)
	sun.light_color = Color("#ffe4bb")
	sun.light_energy = 1.04
	sun.light_specular = 0.47
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 36.0
	sun.shadow_bias = 0.043
	sun.shadow_normal_bias = 0.457
	_world.add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation_degrees = Vector3(-24,154,0)
	back.light_color = Color("#c4deee")
	back.light_energy = 0.32
	_world.add_child(back)
	var court := Court.new()
	_world.add_child(court)
	court.construct(crowd.plan)
	var dressing := preload("res://scripts/dm_view/dressing.gd").new()
	_world.add_child(dressing)
	dressing.tone(env,sun)
	dressing.decorate(crowd.plan)
	crowd.setup(_world)
	_world.add_child(audio)
	audio.setup(camera)
	quality(0)

func quality(index: int) -> void:
	_dynamic = index == 0
	var card := RenderingServer.get_video_adapter_name().to_lower()
	var software := card.contains("llvmpipe") or card.contains("swiftshader") or card.contains("software") or card.contains("softpipe")
	_full = index == 1 or (_dynamic and not software)
	_pixel_budget = (2048.0 if index == 1 else 1760.0) if _full else 960.0
	_slow = 0
	_frame_seconds = 0
	_frames = 0
	_resize()

func fit(logical: Vector2, factor: float) -> void:
	_layout = logical
	_density = factor
	_resize()

func _resize() -> void:
	if _layout.x < 2.0 or _layout.y < 2.0: return
	var scale_factor := minf(_density,minf(_pixel_budget/_layout.x,1110.0/_layout.y))
	var wanted := Vector2i(maxi(2,roundi(_layout.x*scale_factor)),maxi(2,roundi(_layout.y*scale_factor)))
	if size != wanted: size = wanted
	msaa_3d = Viewport.MSAA_2X if _full else Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_ONCE

func _adapt(delta: float) -> void:
	if not _dynamic or _pixel_budget <= 768.0: return
	_frame_seconds += delta
	_frames += 1
	if _frame_seconds < 1.2: return
	_slow = _slow+1 if _frame_seconds/_frames > 0.041 else maxf(0.0,_slow-1.0)
	_frame_seconds = 0.0
	_frames = 0
	if _slow >= 2.0:
		_pixel_budget = maxf(768.0,_pixel_budget*0.78)
		_full = false
		_slow = 0
		_resize()

func follow(flow: Flow, contacts: Array, elapsed: float, raw_delta: float, fast: bool) -> void:
	_adapt(raw_delta)
	audio.frame(raw_delta,fast)
	crowd.present(flow,contacts,elapsed,_full,audio)
	var player: Runner = crowd.players.get("you")
	if player and player.visible:
		_track(player,elapsed)
		listener.position = player.position+Vector3.UP*1.52
		listener.rotation.y = _yaw-PI*0.5
	render_target_update_mode = SubViewport.UPDATE_ONCE

func _track(player: Runner, dt: float) -> void:
	# The anchor is always our body, even while down. The lens never jumps
	# to the killer, an idle observer or an unrelated participant.
	if player.life != _life:
		_yaw = player.rotation.y
		spawn_cut = 0.16 if _life >= 0 else 0.0
		_life = player.life
		_swing = 0.0
		_boom = 1.0
		_shoulder = 1.0
	else:
		spawn_cut = maxf(0.0,spawn_cut-dt)
		if not player.falling:
			var diff := angle_difference(_yaw,player.rotation.y)
			var ceiling := 7.16 if player.engagement>0.0 or player.listening else 4.12
			var rate := clampf(diff*9.67,-ceiling,ceiling)
			_swing = move_toward(_swing,rate,dt*36.5)
			_yaw += clampf(_swing*dt,-absf(diff),absf(diff))
		else:
			_swing = 0.0
	var axis := Vector3(cos(_yaw),0,-sin(_yaw))
	var side := Vector3(-axis.z,0,axis.x)
	var narrow := clampf(1.82-float(size.x)/maxi(1,size.y),0.0,0.84)
	var anchor := player.position
	var falling := smoothstep(0.0,0.94,player.drop)
	var bounce := 0.025*sin(TAU*2.0*player.gait)*player.gait_vector.length()*(1.0-falling)
	var target := anchor+axis*(3.348-2.424*falling)+Vector3.UP*(0.824-0.62*falling)
	var eye := anchor-axis*(2.722+0.627*falling+0.593*narrow)+side*(1.307-0.438*narrow)
	eye.y = 2.086+bounce+0.642*falling
	# A wall behind the body shortens the boom. A rendered room is never
	# seen through its back wall; the anchor stays on our own player.
	var ground := Layout.ground(anchor)
	var wide := Layout.ground(eye-anchor)
	var central := Layout.ground(-axis*(2.722+0.627*falling+0.593*narrow))
	var forward := crowd.plan.fraction(ground,ground+wide)
	var adjusted := 1.0
	if forward<0.98:
		var centre := crowd.plan.fraction(ground,ground+central)
		adjusted = 1.0-smoothstep(0.03,0.44,centre-forward)
	_shoulder = move_toward(_shoulder,adjusted,dt*4.65)
	var travel := central.lerp(wide,_shoulder)
	var fraction := crowd.plan.fraction(ground,ground+travel) if _shoulder<0.999 else forward
	# A solid wall can shorten the arm immediately, but the lens eases
	# back out on leaving a corner rather than popping to full length.
	var limit := maxf(0.025,fraction-0.085) if fraction<1.0 else 1.0
	_boom = minf(limit,move_toward(_boom,limit,dt*2.20))
	var reach := _boom
	var p := ground+travel*reach
	eye.x = p.x
	eye.z = p.y
	eye.y += (1.0-reach)*0.524
	camera.position = eye
	camera.fov = 54.0+4.0*falling+7.0*narrow+(1.0-reach)*13.0
	camera.look_at(target,Vector3.UP)
