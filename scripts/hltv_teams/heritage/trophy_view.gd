extends TextureRect
## The award is a real, isolated 3D scene. Render on demand, never an idle spinner.
const Design=preload("res://scripts/hltv_teams/heritage/award_design.gd")
const STUDIO_PATH:="res://assets/hltv_heritage/studio.hdr"
const H=preload("res://scripts/hltv_teams/heritage/kit.gd")
var stage:SubViewport
var turntable:Node3D
var camera:Camera3D
var yaw:=0.0
var pitch:=0.0
var dragging:=false
var finger:=-1
var current_key:=""
var shape:=""
var artwork:Node3D
var engraving:Label3D
func setup(row:Dictionary)->void:
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_SCALE
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_DRAG
	focus_mode=Control.FOCUS_ALL
	accessibility_name="Обзор турнирного трофея"
	stage=SubViewport.new()
	stage.name="AwardViewport"
	stage.own_world_3d=true
	stage.transparent_bg=true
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
	env.ambient_light_energy=.68
	env.tonemap_exposure=.86
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	we.environment=env
	stage.add_child(we)
	turntable=Node3D.new()
	turntable.name="AwardTurntable"
	stage.add_child(turntable)
	camera=Camera3D.new()
	camera.fov=35.0
	stage.add_child(camera)
	_camera_pose()
	# The photography behind the transparent viewport is the empty studio only.
	# All visible trophy pixels, including the moving reflection and engraving, are rendered geometry.
	var contact:=MeshInstance3D.new()
	var floor_shadow:=PlaneMesh.new()
	floor_shadow.size=Vector2(2.15,2.15)
	contact.mesh=floor_shadow
	contact.position=Vector3(-.02,-.006,.035)
	var shadow:=ShaderMaterial.new()
	shadow.shader=preload("res://assets/hltv_heritage/contact_shadow.gdshader")
	shadow.render_priority=-5
	contact.material_override=shadow
	stage.add_child(contact)
	_light(Vector3(-3,6,4),Color("#ffe0bb"),.58,false)
	_light(Vector3(4,5,-2),Color("#caddea"),.32,false)
	resized.connect(_redraw)
	visibility_changed.connect(_redraw)
	mouse_exited.connect(func():if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):dragging=false)
	focus_exited.connect(func():dragging=false;finger=-1)
	show_edition(row)

func show_edition(row:Dictionary)->void:
	if row.is_empty() or str(row.key)==current_key:return
	var next_shape:=Design.family(str(row.name))
	if shape!=next_shape or not is_instance_valid(artwork):
		if is_instance_valid(artwork):turntable.remove_child(artwork);artwork.queue_free()
		shape=next_shape
		artwork=Design.sculpture(shape)
		turntable.add_child(artwork)
		if shape=="heritage":
			_finish_metals(artwork)
		else:
			var plate:=BoxMesh.new();plate.size=Vector3(.79,.176,.025)
			var plaque:=MeshInstance3D.new();plaque.mesh=plate
			plaque.material_override=Design.metal(Color("#adaca1"),.34,.65)
			plaque.position=Vector3(0,.252,.663);artwork.add_child(plaque)
		engraving=Label3D.new();engraving.name="EditionEngraving"
		engraving.font=H.BOLD;engraving.font_size=44;engraving.modulate=Color("#161e29")
		if shape=="heritage":engraving.position=Vector3(.258,.361,.625);engraving.rotation.y=deg_to_rad(22.5)
		else:engraving.position=Vector3(0,.251,.679)
		artwork.add_child(engraving)
	current_key=str(row.key)
	set_meta("edition_key",current_key)
	engraving.text="%s · №%s"%[str(row.name),str(row.edition)]
	var ink:=H.BOLD.get_string_size(engraving.text,HORIZONTAL_ALIGNMENT_LEFT,-1,44).x
	engraving.pixel_size=minf(.00130,(.47 if shape=="heritage" else .69)/maxf(1,ink))
	accessibility_name="%s, выпуск №%s. 3D-трофей: потяните мышью или нажмите стрелки. Home — исходный ракурс."%[row.name,row.edition]
	tooltip_text=accessibility_name
	reset_pose()

func _finish_metals(node:Node)->void:
	if node is MeshInstance3D:
		var mi:=node as MeshInstance3D
		if mi.mesh!=null:
			for i in mi.mesh.get_surface_count():
				var source:=mi.get_active_material(i) as StandardMaterial3D
				if not source or source.metallic<.5:continue
				var clone:=source.duplicate() as StandardMaterial3D
				clone.roughness=clampf(source.roughness+.10,.30,.60)
				clone.normal_enabled=true
				clone.normal_texture=preload("res://assets/hltv_heritage/brushed_normal.png")
				clone.normal_scale=.14
				clone.uv1_triplanar=true
				clone.uv1_scale=Vector3(1.8,5.5,1.8)
				if "titanium" in source.resource_name.to_lower():
					clone.albedo_color=Color("#56606a")
					clone.metallic=.86
				mi.set_surface_override_material(i,clone)
	for c in node.get_children():_finish_metals(c)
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
	var target:=Vector3(0,1.87 if shape=="heritage" else 1.44,0)
	var base:=(Vector3(1.25,1.60,7.75) if shape=="heritage" else Vector3(1.00,1.18,6.02))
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
	var limit:=minf(1.0,640/maxf(1,maxf(pixels.x,pixels.y)))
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

