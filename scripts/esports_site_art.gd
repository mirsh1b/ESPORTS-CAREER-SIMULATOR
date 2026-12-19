extends RefCounted

## Static graphics for FACEIT and HLTV. No processing, input or page traversal.
const HEADING = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const DISPLAY = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")

static func _slash(view: Control, x: float, y: float, width: float, height: float, ink: Color) -> void:
	var skew := height*0.32
	view.draw_colored_polygon(PackedVector2Array([
		Vector2(x+skew,y),Vector2(x+skew+width,y),
		Vector2(x+width,y+height),Vector2(x,y+height)
	]),ink)

static func _draw_mark(label: Label, tint: Color) -> void:
	var h := minf(21.0,label.size.y*0.68)
	if h<1.0: return
	var top := (label.size.y-h)*0.5
	_slash(label,1,top,5,h,tint)
	_slash(label,9,top,3,h,Color(tint,0.6))

# Keep the original label, wrapping, tooltip and place in its container.
static func heading(label: Label, tint: Color) -> void:
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left=26
	label.add_theme_stylebox_override("normal",inset)
	label.add_theme_font_override("font",HEADING)
	label.draw.connect(_draw_mark.bind(label,tint))

static func _draw_band(view: Control, tint: Color) -> void:
	var w := view.size.x
	var h := view.size.y
	if w<80 or h<8: return
	var unit := minf(h,w*0.4)
	var x := w-h*0.32-unit*0.54
	if x<w*0.25: return
	_slash(view,x-unit*0.9,0,unit*0.75,h,Color(tint,0.07))
	_slash(view,x-unit*0.12,0,2,h,Color(tint,0.32))
	_slash(view,x,0,unit*0.28,h,Color(tint,0.20))
	_slash(view,x+unit*0.33,0,unit*0.12,h,Color(tint,0.44))
	view.draw_line(Vector2(0,h-1),Vector2(w,h-1),Color(tint,0.28),2)

# Add above the photo and below the labels. PanelContainer sizes this layer.
static func band(parent: Control, tint: Color) -> Control:
	var layer := Control.new()
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	if not parent is Container: layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.draw.connect(_draw_band.bind(layer,tint))
	layer.resized.connect(layer.queue_redraw)
	return layer
