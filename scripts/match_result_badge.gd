extends RefCounted

# Shared, presentation-only final result. No round or career mutation.
const WIN := Color("#91e6ad")
const LOSS := Color("#f39aa5")
const DRAW := Color("#c2ccda")
static var _icons: Dictionary = {}
static var _font: SystemFont

static func outcome(score: int,other: int) -> String:
	if score<0 or other<0: return ""
	if score==other: return "DRAW"
	return "WON" if score>other else "LOSE"

static func tint(state: String) -> Color:
	return WIN if state=="WON" else LOSS if state=="LOSE" else DRAW

static func _icon(state: String) -> Texture2D:
	if _icons.has(state): return _icons[state]
	var shape: String
	if state=="WON":
		shape='<path d="M7 3h10v6a5 5 0 0 1-10 0V3ZM7 5H3v2a4 4 0 0 0 4 4m10-6h4v2a4 4 0 0 1-4 4M12 14v4m-4 3h8m-7-3h6v3"/><path d="m10 8 1.3 1.4L14 6.7" stroke-width="1.4"/>'
	elif state=="LOSE":
		shape='<path d="m12 2 9 4v6c0 5-4 8-9 10-5-2-9-5-9-10V6l9-4Z"/><path d="m8 10 4 4 4-4M12 8v6"/>'
	else:
		shape='<path d="m12 2 9 4v6c0 5-4 8-9 10-5-2-9-5-9-10V6l9-4Z"/><path d="M8 10h8m-8 4h8"/>'
	var svg: String='<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24"><g fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'+shape+'</g></svg>'
	var image:=Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var texture:=ImageTexture.create_from_image(image)
	_icons[state]=texture
	return texture

static func make(parent: Control,score: int=-1,other: int=-1,ru: bool=true) -> PanelContainer:
	var panel:=PanelContainer.new()
	panel.name="MatchOutcomeBadge"
	panel.custom_minimum_size=Vector2(82,26)
	panel.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	panel.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(panel)
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",5)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var icon:=TextureRect.new()
	icon.custom_minimum_size=Vector2(18,18)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var title:=Label.new()
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size",13)
	if _font==null:
		_font=SystemFont.new()
		_font.font_names=PackedStringArray(["Segoe UI","Noto Sans","DejaVu Sans"])
		_font.font_weight=800
	title.add_theme_font_override("font",_font)
	row.add_child(title)
	panel.set_meta("icon",icon)
	panel.set_meta("title",title)
	panel.set_meta("ru",ru)
	update(panel,score,other)
	return panel

static func update(panel: PanelContainer,score: int,other: int,finished: bool=true) -> void:
	var state:=outcome(score,other) if finished else ""
	if panel.get_meta("outcome","_")==state: return
	panel.set_meta("outcome",state)
	panel.visible=not state.is_empty()
	if state.is_empty(): return
	var ink:=tint(state)
	var fill:=Color("#173329") if state=="WON" else Color("#39222b") if state=="LOSE" else Color("#28313d")
	var skin:=StyleBoxFlat.new()
	skin.bg_color=fill
	skin.border_color=ink.darkened(0.35)
	skin.set_border_width_all(1)
	skin.border_width_left=3
	skin.set_corner_radius_all(5)
	skin.content_margin_left=7
	skin.content_margin_right=7
	skin.content_margin_top=3
	skin.content_margin_bottom=3
	panel.add_theme_stylebox_override("panel",skin)
	var icon:=panel.get_meta("icon") as TextureRect
	icon.texture=_icon(state)
	icon.modulate=ink
	var title:=panel.get_meta("title") as Label
	title.add_theme_color_override("font_color",ink)
	var ru:=bool(panel.get_meta("ru",true))
	panel.tooltip_text=("Победа" if state=="WON" else "Поражение" if state=="LOSE" else "Ничья") if ru else ("Victory" if state=="WON" else "Defeat" if state=="LOSE" else "Draw")
	title.text=panel.tooltip_text.to_upper() if ru else state
