extends TextureRect
## The award is a real, isolated 3D scene. Render on demand, never an idle spinner.
const MODEL_PATH:="res://assets/hltv_heritage/championship.glb"
const STUDIO_PATH:="res://assets/hltv_heritage/studio.hdr"
const H=preload("res://scripts/hltv_teams/heritage/kit.gd")
var stage:SubViewport
var turntable:Node3D
var camera:Camera3D
var yaw:=0.0
var pitch:=0.0
var dragging:=false
var finger:=-1
var team_name:=""
var metal_tier:=""
func setup(club:String,tier:String)->void:
	team_name=club
	metal_tier=tier
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_SCALE
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_DRAG
	focus_mode=Control.FOCUS_ALL
	accessibility_name="Трёхмерный трофей "+club+". Вращение: тянуть мышью или использовать стрелки. Клавиша Home возвращает исходный ракурс."
	tooltip_text=accessibility_name
	stage=SubViewport.new()
	stage.name="AwardViewport"
	stage.own_world_3d=true
	stage.transparent_bg=false
	stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
	stage.msaa_3d=Viewport.MSAA_2X
	add_child(stage)
	texture=stage.get_texture()
	var we:=WorldEnvironment.new()
	var env:=Environment.new()
	var sky:=Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	var pano:=PanoramaSkyMaterial.new()
	pano.panorama=load(STUDIO_PATH) as Texture2D
	sky.sky_material=pano
	env.sky=sky
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#241d23")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy=.8
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	we.environment=env
	stage.add_child(we)
	turntable=Node3D.new()
	turntable.name="AwardTurntable"
	stage.add_child(turntable)
	var sculpture:Node=(load(MODEL_PATH) as PackedScene).instantiate()
	turntable.add_child(sculpture)
	if metal_tier in ["T2","T3"]:_tint(sculpture,metal_tier)
	var plate:=Label3D.new()
	plate.name="ClubEngraving"
	plate.text=team_name.left(22)
	plate.font=H.BOLD
	plate.font_size=40
	plate.pixel_size=.00087*minf(1.0,8.0/maxi(1,plate.text.length()))
	plate.modulate=Color("#251e19")
	plate.position=Vector3(.258,.361,.624)
	plate.rotation.y=deg_to_rad(22.5)
	turntable.add_child(plate)
	camera=Camera3D.new()
	camera.fov=28.5
	stage.add_child(camera)
	_camera_pose()
	var floor_mesh:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(90,90)
	floor_mesh.mesh=plane
	var floor_mat:=StandardMaterial3D.new()
	floor_mat.albedo_color=Color("#30242b")
	floor_mat.roughness=.82
	floor_mesh.material_override=floor_mat
	floor_mesh.position.y=-.008
	stage.add_child(floor_mesh)
	# A calm wall and actual soft shadow put the cast object on a studio surface.
	var wall:=MeshInstance3D.new()
	var wb:=BoxMesh.new()
	wb.size=Vector3(28,14,.1)
	wall.mesh=wb
	var wm:=StandardMaterial3D.new()
	wm.albedo_color=Color("#291d24")
	wm.roughness=.95
	wall.material_override=wm
	wall.position=Vector3(0,5,-6.0)
	stage.add_child(wall)
	_light(Vector3(-3,6,4),Color("#ffe0bb"),1.6,true)
	_light(Vector3(4,5,-2),Color("#caddea"),0.75,false)
	resized.connect(_redraw)
	visibility_changed.connect(_redraw)
	mouse_exited.connect(func():if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):dragging=false)
	focus_exited.connect(func():dragging=false;finger=-1)
	_redraw.call_deferred()

func _tint(node:Node,tier:String)->void:
	if node is MeshInstance3D:
		var mi:=node as MeshInstance3D
		if mi.mesh!=null:
			for i in mi.mesh.get_surface_count():
				var source:=mi.get_active_material(i) as StandardMaterial3D
				if source and ("Champagne" in source.resource_name or "silver-gold" in source.resource_name):
					var clone:=source.duplicate() as StandardMaterial3D
					clone.albedo_color=Color("#ccd0d5") if tier=="T2" else Color("#b38263")
					mi.set_surface_override_material(i,clone)
	for child in node.get_children():_tint(child,tier)
func _light(at:Vector3,tint:Color,power:float,shadow:bool)->void:
	var lamp:=DirectionalLight3D.new()
	stage.add_child(lamp)
	lamp.position=at
	lamp.look_at(Vector3(0,1.4,0))
	lamp.light_color=tint
	lamp.light_energy=power
	lamp.shadow_enabled=shadow
	lamp.directional_shadow_max_distance=16
func _camera_pose()->void:
	var target:=Vector3(0,1.78,0)
	var base:=Vector3(4.8,3.47,7.2)-target
	var side:=base.normalized().cross(Vector3.UP).normalized()
	camera.position=target+base.rotated(side,pitch)
	camera.look_at(target)
func turn(horizontal:float,vertical:float=0.0)->void:
	yaw=wrapf(yaw+horizontal,-PI,PI)
	pitch=clampf(pitch+vertical,-.10,.40)
	turntable.rotation.y=yaw
	_camera_pose()
	_redraw()
func reset_pose()->void:
	yaw=0;pitch=0
	turn(0)
func _redraw()->void:
	if not is_instance_valid(stage):return
	var win:=get_window()
	if not is_visible_in_tree() or (win!=null and not win.visible):
		stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
		dragging=false;finger=-1
		return
	var pixels:=size*get_global_transform_with_canvas().get_scale().abs()
	var limit:=minf(1.0,1152/maxf(1,maxf(pixels.x,pixels.y)))
	stage.size=Vector2i((pixels*limit).round().max(Vector2(2,2)))
	stage.render_target_update_mode=SubViewport.UPDATE_ONCE
func _gui_input(e:InputEvent)->void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		dragging=e.pressed
		if dragging:grab_focus()
		accept_event()
	elif e is InputEventMouseMotion and dragging:
		if (e.button_mask & MOUSE_BUTTON_MASK_LEFT)==0:dragging=false;return
		turn(e.relative.x*.009,-e.relative.y*.004)
		accept_event()
	elif e is InputEventScreenTouch:
		if e.pressed and finger<0:finger=e.index;grab_focus();accept_event()
		elif not e.pressed and e.index==finger:finger=-1;accept_event()
	elif e is InputEventScreenDrag and e.index==finger:
		turn(e.relative.x*.009,-e.relative.y*.004)
		accept_event()
	elif e is InputEventKey and e.pressed and e.keycode==KEY_HOME:
		reset_pose();accept_event()
	elif e.is_action_pressed("ui_left",true) or e.is_action_pressed("ui_right",true):
		turn(.18 if e.is_action_pressed("ui_right",true) else -.18);accept_event()

