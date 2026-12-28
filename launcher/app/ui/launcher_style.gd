extends RefCounted
## Shared design tokens and static decorative elements. No input or timers.
const Glyph = preload("res://ui/launcher_home/glyphs.gd")
const REG = preload("res://ui/launcher_home/fonts/Inter_400Regular.ttf")
const BOLD = preload("res://ui/launcher_home/fonts/Inter_700Bold.ttf")
const DISPLAY = preload("res://ui/launcher_home/fonts/BarlowCondensed_700Bold_Italic.ttf")
const CREST = preload("res://ftl-icon.svg")
const INK := Color("090e19")
const SHEET := Color("111b2b")
const EDGE := Color("283a51")
const WHITE := Color("f4f8ff")
const MUTED := Color("abbed5")
const DIM := Color("859bb6")
const ACCENT := Color("56f5c5")
const BLUE := Color("74a8ff")
const GREEN := Color("6bdf9f")
const VIOLET := Color("c3a9ff")
# Leave room for layout, drawing and input instead of spending a whole
# display frame on every small group of controls.
const BUILD_BUDGET_USEC := 3000

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = REG
	theme.set_font("font","Button",BOLD)
	for kind in ["Button","LineEdit","CheckButton","Label"]:
		theme.set_color("font_color",kind,WHITE)
		theme.set_color("font_disabled_color",kind,DIM)
		theme.set_color("font_hover_color",kind,ACCENT)
		theme.set_color("font_focus_color",kind,WHITE)
		theme.set_color("font_pressed_color",kind,ACCENT)
	theme.set_color("caret_color","LineEdit",ACCENT)
	theme.set_color("font_placeholder_color","LineEdit",DIM)
	theme.set_color("selection_color","LineEdit",Color("31537c"))
	theme.set_color("button_checked_color","CheckButton",ACCENT)
	var focus := StyleBoxFlat.new()
	focus.draw_center=false
	focus.border_color=BLUE
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(8)
	for kind in ["Button","CheckButton"]:
		theme.set_stylebox("focus",kind,focus)
	return theme

static func arena(parent: Control, rect: Rect2) -> TextureRect:
	var art := TextureRect.new()
	# Only the manual login and screenshot pages use this second backdrop.
	const PATH := "res://ui/launcher_home/arena.svg"
	var boot:=parent.get_node_or_null("/root/LauncherBoot") if parent.is_inside_tree() else null
	if boot!=null: boot.bind_art(art,PATH)
	else: art.texture=load(PATH) as Texture2D
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_SCALE
	art.position=rect.position
	art.size=rect.size
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var grade := ShaderMaterial.new()
	grade.shader=load("res://ui/launcher_home/grade.gdshader") as Shader
	art.material=grade
	parent.add_child(art)
	return art

static func slashes(parent: Control, origin: Vector2, height: float = 18.0) -> void:
	for index in 3:
		var line := ColorRect.new()
		line.size=Vector2(height*0.32,height)
		line.rotation=0.36
		line.position=origin+Vector2(height*(0.36+index*0.53),0)
		line.color=ACCENT if index==0 else (BLUE if index==1 else Color("385881"))
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		parent.add_child(line)

static func icon(parent: Control, glyph: String, rect: Rect2, tint: Color) -> void:
	var image := TextureRect.new()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture=Glyph.get_icon(glyph)
	image.position=rect.position
	image.size=rect.size
	image.modulate=tint
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
