extends RefCounted

const Art = preload("res://scripts/visual_assets.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const Kit = preload("res://scripts/hltv_teams/kit.gd")
const SKY := Kit.SKY
const ORANGE := Kit.GOLD
const INK := Kit.WHITE
const MUTED := Kit.MUTED
const PANEL := Kit.CARD
const EDGE := Kit.LINE
const MAPS := {"SCENE":"MIRAGE","CLUBS":"ANCIENT","CAREER":"INFERNO","ROSTER":"NUKE","TOURNAMENTS":"ANUBIS","MARKET":"MIRAGE","PRO_STATS":"NUKE"}
static var shade: GradientTexture2D

static func surface(fill: Color, edge: Color=EDGE, pad: int=0) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(8 if pad>3 else 5)
	s.set_content_margin_all(pad)
	return s

static func tab_skin(active: bool, hover: bool=false) -> StyleBoxFlat:
	var fill := Kit.SELECTED if active else Kit.DARK
	var s:=surface(fill.lightened(0.06) if hover else fill, Kit.SKY if active else Kit.LINE,9)
	s.set_corner_radius_all(6)
	if active: s.border_width_bottom=3
	s.content_margin_left=19
	s.content_margin_right=19
	return s

static func tab(b: Button, active: bool) -> void:
	b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	b.clip_text=false
	b.add_theme_font_override("font",Kit.BOLD if active else Kit.REG)
	b.add_theme_stylebox_override("normal",tab_skin(active))
	b.add_theme_stylebox_override("hover",tab_skin(active,true))
	b.add_theme_stylebox_override("pressed",tab_skin(true))
	b.add_theme_stylebox_override("hover_pressed",tab_skin(true))
	b.add_theme_color_override("font_color",INK if active else MUTED)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.add_theme_stylebox_override("focus",Kit.skin(Kit.CLEAR,Kit.SKY,6,2))

static func theme_tabs(t: Theme) -> void:
	t.default_font=Kit.REG
	for kind in ["TabContainer","TabBar"]:
		t.set_stylebox("tab_selected",kind,tab_skin(true))
		t.set_stylebox("tab_unselected",kind,tab_skin(false))
		t.set_stylebox("tab_hovered",kind,tab_skin(false,true))
		t.set_color("font_selected_color",kind,INK)
		t.set_color("font_unselected_color",kind,MUTED)
		t.set_font_size("font_size",kind,15)
	t.set_stylebox("panel","TabContainer",surface(Kit.BG,EDGE,10))

# Shared gradient, cropped photos, no shader or per-frame updates.
static func photo(frame: Control, map_name: String) -> void:
	if shade==null:
		shade=GradientTexture2D.new()
		shade.width=256
		shade.height=1
		shade.fill_to=Vector2.RIGHT
		shade.gradient=Gradient.new()
		shade.gradient.offsets=PackedFloat32Array([0.0,0.46,1.0])
		shade.gradient.colors=PackedColorArray([Color("#101e2efa"),Color("#13253bea"),Color("#13283e55")])
	for tex in [Art.map_art(map_name),shade]:
		var image:=TextureRect.new()
		image.texture=tex
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_SCALE if tex==shade else TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(image)
	Kit.SiteArt.band(frame,Kit.BLUE)

static func banner(ui,parent: Control,title: String,detail: String,page: String) -> PanelContainer:
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",surface(PANEL))
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	photo(frame,MAPS.get(page,"MIRAGE"))
	var inset:=MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		inset.add_theme_constant_override("margin_"+side,20 if side in ["top","bottom"] else 26)
	frame.add_child(inset)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",3)
	inset.add_child(col)
	var kicker: Label=ui._label("HLTV    /    COUNTER-STRIKE 2",12,SKY,true)
	Kit.SiteArt.heading(kicker,Kit.BLUE)
	col.add_child(kicker)
	for spec in [[title,38,INK],[detail,18,MUTED]]:
		if str(spec[0]).is_empty(): continue
		var l: Label=ui._label(spec[0],spec[1],spec[2],spec[1]>20)
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	return frame

static func portrait(ui,id: String) -> Texture2D:
	if id=="you":
		var chosen:=Art.Portraits.texture(Art.Portraits.choice(ui.career))
		if chosen!=null: return chosen
	# Use only the selected account: owner() also resolves hidden aliases.
	return Art.account_avatar(ui.career,id)

static func picture(parent: Control,texture: Texture2D,height: float,width: float=0,cover: bool=true) -> TextureRect:
	var img:=TextureRect.new()
	img.texture=texture
	if texture!=null and texture.has_meta(&"portrait_mips"):
		img.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size=Vector2(width,height)
	img.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if width<=0: img.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(img)
	return img

static func section(ui,parent: Control,title: String,accent: Color=SKY) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",surface(PANEL))
	parent.add_child(panel)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",0)
	panel.add_child(stack)
	if not title.is_empty():
		var head:=PanelContainer.new()
		var skin:=surface(Kit.HIGH,accent,13)
		skin.set_border_width_all(0)
		skin.border_width_bottom=1
		head.add_theme_stylebox_override("panel",skin)
		var caption: Label=ui._label(title,21,INK,true)
		Kit.SiteArt.heading(caption,accent)
		head.add_child(caption)
		stack.add_child(head)
	var inset:=MarginContainer.new()
	for side in ["top","bottom","left","right"]: inset.add_theme_constant_override("margin_"+side,14)
	stack.add_child(inset)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	inset.add_child(body)
	return body

static func split(parent: Control,wide: bool,ratio: float=2.15) -> Array:
	var row: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	parent.add_child(row)
	var result: Array=[]
	for i in range(2):
		var col:=VBoxContainer.new()
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio=ratio if i==0 else 1.0
		col.add_theme_constant_override("separation",12)
		row.add_child(col)
		result.append(col)
	return result

static func pair(ui,parent: Control,key: String,value: String,tint: Color=INK) -> void:
	var row:=HBoxContainer.new()
	var label: Label=ui._label(key,16,MUTED,false)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var number: Label=ui._label(value,19,tint,true)
	number.autowrap_mode=TextServer.AUTOWRAP_OFF
	number.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	number.tooltip_text=value
	number.custom_minimum_size.x=125
	number.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	parent.add_child(row)

static func heading(parent: Control, title: String, compact: bool=false) -> Label:
	var label := Label.new()
	label.text=title
	label.add_theme_font_override("font",Kit.BOLD)
	label.add_theme_font_size_override("font_size",32 if compact else 47)
	label.add_theme_color_override("font_color",Kit.WHITE)
	label.custom_minimum_size.y=58 if compact else 81
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Kit.SiteArt.heading(label,Kit.BLUE)
	parent.add_child(label)
	return label

static func hero_body(parent: Control, map_name: String, inset: int=22) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",Kit.skin(Kit.CARD,Kit.LINE,14))
	panel.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	parent.add_child(panel)
	var art:=Control.new()
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(art)
	Kit.backdrop(art,Art.map_art(map_name))
	var margin:=MarginContainer.new()
	for edge in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+edge,inset)
	panel.add_child(margin)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",14)
	margin.add_child(body)
	return body
