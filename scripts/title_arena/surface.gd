extends Control
## Reusable native Controls. The presenter is the only owner of the demo data.
const Arena = preload("res://scripts/title_arena/arena.gd")
const Glyph = preload("res://scripts/title_arena/glyph.gd")
const FACE = preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const REG = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_400Regular.ttf")
const BOLD = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const PAPER := Color("#f4f7fc")
const SUB := Color("#a5b3c9")
const HINT := Color("#889aae")
const EDGE := Color("#2d4056")
const FILL := Color("#151f2f")
const ORANGE := Color("#ff823d")
const INK := Color("#121314")
const GREEN := Color("#87d3ac")
const CLEAR := Color.TRANSPARENT
var board:Control

func request_initial_focus(target: Control) -> void:
	# Navigation can replace this whole title view before the next layout.
	# Do not call grab_focus on a detached widget or steal a user's choice.
	if is_instance_valid(target): _focus_if_current.call_deferred(weakref(target))

func _focus_if_current(target: WeakRef) -> void:
	if not is_inside_tree() or not is_visible_in_tree() or is_queued_for_deletion(): return
	var control := target.get_ref() as Control
	if not is_instance_valid(control) or not control.is_inside_tree() or not control.is_visible_in_tree(): return
	if not is_ancestor_of(control) or control.is_queued_for_deletion() or control.focus_mode==FOCUS_NONE: return
	if control is BaseButton and control.disabled: return
	var current := get_viewport().gui_get_focus_owner()
	if is_instance_valid(current) and is_ancestor_of(current): return
	control.grab_focus()

func begin(settings:bool) -> void:
	var local_theme := Theme.new()
	local_theme.default_font = REG
	local_theme.default_font_size = 21
	theme = local_theme
	var backdrop := Arena.new()
	backdrop.background_only = settings
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board = Control.new()
	board.name = "Composition"
	add_child(board)
	board.set_anchors_preset(PRESET_CENTER)
	board.offset_left = -1066.5
	board.offset_right = 1066.5
	board.offset_top = -600
	board.offset_bottom = 600
	board.mouse_filter = MOUSE_FILTER_IGNORE

func pos(c:Control,x:float,y:float,w:float,h:float) -> Control:
	board.add_child(c)
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)
	return c

func gap(parent:Control,w:int=0,h:int=0,expand:bool=false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w,h)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	if expand: c.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

func box(bg:Color, edge:Color=CLEAR, rounding:int=8,border:int=1, pad:int=0) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = edge
	if edge.a>0: st.set_border_width_all(border)
	st.set_corner_radius_all(rounding)
	st.content_margin_left = pad
	st.content_margin_right = pad
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	st.anti_aliasing = true
	return st

func outline() -> StyleBoxFlat:
	var st := box(CLEAR,Color("#ffc796"),9,2)
	st.set_expand_margin_all(4)
	return st

func hbox(sep:int=10) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation",sep)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c

func vbox(sep:int=8) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation",sep)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c

func cover(parent:Control,c:Control,l:int=0,t:int=0,r:int=0,b:int=0) -> void:
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = -r
	c.offset_bottom = -b

func rule(y:float,x:float=134,width:float=1865,color:Color=EDGE) -> void:
	var c := ColorRect.new()
	c.color=color
	c.mouse_filter = MOUSE_FILTER_IGNORE
	pos(c,x,y,width,1)

func label(caption:String,fs:int=22,col:Color=PAPER,font:Font=REG,alignment:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,tracking:int=0) -> Label:
	var c := Label.new()
	c.text = caption
	c.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	c.horizontal_alignment=alignment
	c.add_theme_color_override("font_color",col)
	if tracking:
		var variant := FontVariation.new()
		variant.base_font=font
		variant.spacing_glyph=tracking
		c.add_theme_font_override("font",variant)
	else:
		c.add_theme_font_override("font",font)
	c.add_theme_font_size_override("font_size",fs)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c

func button(id:String,action:Callable,alt:String,primary:bool=false,flat:bool=false) -> Button:
	var c := Button.new()
	c.name = id
	c.set_meta("ftl_label",alt)
	c.accessibility_name = alt
	c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	c.focus_mode = FOCUS_ALL
	c.add_theme_stylebox_override("normal",box(ORANGE if primary else CLEAR if flat else FILL,CLEAR if primary or flat else EDGE))
	c.add_theme_stylebox_override("hover",box(Color("#ff9d59") if primary else Color("#223049"),CLEAR if primary else Color("#486079")))
	c.add_theme_stylebox_override("pressed",box(Color("#e3692a") if primary else Color("#283b50"),CLEAR if primary else ORANGE))
	c.add_theme_stylebox_override("disabled",box(Color("#151f2d"),Color("#243349")))
	c.add_theme_stylebox_override("focus",outline())
	if action.is_valid(): c.pressed.connect(action)
	return c

func chip(parent:Control,word:String) -> void:
	var key := PanelContainer.new()
	key.add_theme_stylebox_override("panel",box(Color("#101a28"),Color("#44516a"),5,1,10))
	key.custom_minimum_size = Vector2(40,34)
	key.size_flags_vertical = SIZE_SHRINK_CENTER
	key.mouse_filter = MOUSE_FILTER_IGNORE
	key.add_child(label(word,16,Color("#d4ddeb"),BOLD,HORIZONTAL_ALIGNMENT_CENTER))
	parent.add_child(key)

func small_action(id:String,caption:String,icon:String,action:Callable,primary:bool=false,plain:bool=false) -> Button:
	var b := button(id,action,caption,primary,plain)
	var r := hbox(14)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	cover(b,r,12,0,12,0)
	if icon!="": r.add_child(Glyph.new(icon,INK if primary else PAPER,24))
	r.add_child(label(caption,21,INK if primary else PAPER,BOLD))
	return b

func radio_button(title:String,action:Callable) -> Button:
	var c:=button("MenuRadio",action,title,false,true)
	c.custom_minimum_size=Vector2(208 if title=="Мини-плеер" else 144,46)
	var r:=hbox(12)
	r.alignment=BoxContainer.ALIGNMENT_CENTER
	cover(c,r)
	chip(r,"F8")
	r.add_child(label(title,19,SUB,BOLD))
	return c
