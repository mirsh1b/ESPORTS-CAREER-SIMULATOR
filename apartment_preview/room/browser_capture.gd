extends RefCounted

## Capture only the game's 2D browser canvas. The apartment and the F6 hint
## are separate CanvasLayers. Never sample the 3D view back into itself.
const Home=preload("res://scripts/career_home_view.gd")
const Summary=preload("res://scripts/start_page_summary.gd")
const Rank=preload("res://scripts/faceit_level_badge.gd")
const Kit=preload("res://scripts/career_home_kit.gd")
const Mipmaps=preload("res://apartment_preview/room/capture_mipmaps.gd")

static func _view(parent:Node,logical:Vector2i,pixels:Vector2i) -> SubViewport:
	var view:=SubViewport.new()
	view.disable_3d=true
	view.gui_disable_input=true
	view.size=pixels
	view.size_2d_override=logical
	view.size_2d_override_stretch=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	parent.add_child(view)
	return view

static func _read(view:SubViewport) -> ImageTexture:
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view):return null
	var tree:=view.get_tree()
	var pixels:=view.get_texture().get_image()
	view.queue_free()
	if not pixels or pixels.is_empty():return null
	await Mipmaps.prepare(tree,pixels)
	return ImageTexture.create_from_image(pixels)

static func main_frame(parent:Node) -> ImageTexture:
	var source:=parent.get_viewport()
	var logical:=Vector2i(source.get_visible_rect().size)
	var width:=clampi(source.size.x,2560,3840)
	var height:=roundi(float(width)*logical.y/logical.x)
	if height>3840:
		width=roundi(3840.*logical.x/logical.y)
		height=3840
	var view:=_view(parent,logical,Vector2i(width,height))
	view.world_2d=source.world_2d
	return await _read(view)

## Reflow the actual overview for a portrait LCD. Use the same read-only
## career data as the browser, without another session, timers or navigation.
static func portrait(parent:Node,career:Dictionary) -> ImageTexture:
	var view:=_view(parent,Vector2i(1200,2133),Vector2i(1440,2560))
	var bg:=Kit.panel(view,Kit.BG)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar:=Kit.panel(bg,Kit.PANEL)
	Kit.place(bar,0,0,1200,108)
	Kit.place(Kit.label(bar,"+ Сайты",24,Kit.INK,true),20,4,125,48)
	Kit.place(Kit.label(bar,"Обзор",24,Kit.ACCENT,true),170,4,140,48)
	Kit.place(Kit.label(bar,"esports-career-simulator.local/home",21,Kit.MUTED),20,54,680,46)
	Kit.place(Kit.label(bar,str(career.get("player_name","")),22,Kit.INK,true,HORIZONTAL_ALIGNMENT_RIGHT),720,54,455,46)
	var home:=Home.new()
	bg.add_child(home)
	Kit.place(home,0,108,1200,1850)
	var data:=Summary.snapshot(career)
	var elo:=int(data.get("elo",-1))
	home.present(data,Rank.texture(elo) if elo>=0 else null)
	# Paint the arena subviewport before baking its parent.
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view):return null
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	return await _read(view)
