extends RefCounted

# Embedded trading site. The profile window keeps the compact split layout.
const State = preload("res://scripts/skin_market_ui/state.gd")
static var _model_ink: ShaderMaterial
const INTER = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const MODELS := ["Все предметы","AK-47","M4A1-S","M4A4","AWP","Desert Eagle","USP-S","Glock-18","Ножи","Перчатки"]
const ART := ["","Neon Revolution","Printstream","The Emperor","Asiimov","Ocean Drive","Kill Confirmed","Vogue","Fade","Vice"]
const LOGO := "M12 2 2 7l10 5 10-5z M2 12l10 5 10-5M2 17l10 5 10-5"
const WALLET := "M20 7V4H5a2 2 0 0 0 0 4h16v12H5q-2 0-2-2V6m18 6h-6v4h6"
const STAR := "M12 2l3 6.5 7 1-5 5 1.2 7L12 18l-6.2 3.5L7 14.5l-5-5 7-1z"
const ARROW := "M5 19 18 6M6 6h12v12"
const STAGE = preload("res://scripts/skin_market_ui/showcase.gdshader")
const PRODUCT = preload("res://scripts/skin_market_ui/product.gdshader")
const ALL := "M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z"
const CLOSE := "M6 6l12 12M6 18 18 6"
const INK := State.INK
const MUTED := State.MUTED
const LIME := State.ACCENT
const PANEL := State.PANEL
const EDGE := State.EDGE
const HOVER := Color("#222831")
const NONE := Color.TRANSPARENT
const EXPAND := Control.SIZE_EXPAND_FILL
const IGNORE := Control.MOUSE_FILTER_IGNORE
const GAP := 13
const WIDTH := 236
const HEIGHT := 338
var scene: State
var rail: ScrollContainer
var model_buttons: Array[Button]=[]
var grade_buttons: Array[Button]=[]
var model_counts: Array[Label]=[]
var shade: ColorRect
var drawer: PanelContainer
var affordable: Button
var favorites: Button
var total: Label
var no_lots: GridContainer
var saved_focus: WeakRef
var icons := {}
var stages := {}
var product:=ShaderMaterial.new()

func _init(page: State) -> void:
	scene=page
	product.shader=PRODUCT

func icon(path: String,px: int=20,fill: bool=false) -> Texture2D:
	var key:=path+str(px)+str(fill)
	if not icons.has(key):
		var img:=Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24" fill="%s" stroke="white" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="%s"/></svg>'%[px,px,"white" if fill else "none",path])
		icons[key]=ImageTexture.create_from_image(img)
	return icons[key]

func box(fill: Color,border: Color=NONE,radius: int=0,padding: int=0) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(0 if border==NONE else 1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(padding)
	return s

func text(parent: Control,caption: String,points: int=15,tint: Color=INK,bold: bool=false) -> Label:
	var label:=Label.new()
	label.text=caption
	label.add_theme_font_override("font",BOLD if bold else INTER)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=IGNORE
	parent.add_child(label)
	return label

func line(parent: Control) -> void:
	var sep:=ColorRect.new()
	sep.custom_minimum_size.y=1
	sep.color=EDGE
	sep.mouse_filter=IGNORE
	parent.add_child(sep)

func row(parent: Control,gap: int=10) -> HBoxContainer:
	var result:=HBoxContainer.new()
	result.add_theme_constant_override("separation",gap)
	result.mouse_filter=IGNORE
	parent.add_child(result)
	return result

func column(parent: Control,gap: int=8) -> VBoxContainer:
	var result:=VBoxContainer.new()
	result.add_theme_constant_override("separation",gap)
	result.mouse_filter=IGNORE
	parent.add_child(result)
	return result

func button(parent: Control,caption: String,callback: Callable) -> Button:
	var b:=Button.new()
	b.text=caption
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",14)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func style(b: Button,normal: StyleBoxFlat,ink: Color=INK,hover: Color=LIME) -> void:
	b.begin_bulk_theme_override()
	b.add_theme_stylebox_override("normal",normal)
	var over:=normal.duplicate() as StyleBoxFlat
	var primary:=normal.bg_color==LIME
	if primary: hover=ink
	over.bg_color=LIME.lightened(.18) if primary else HOVER
	if normal.border_width_top>0: over.border_color=Color("#545e6d") if not primary else LIME
	var focus:=box(NONE,Color(LIME,.78),maxi(6,normal.corner_radius_top_left))
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_stylebox_override("hover",over)
	b.add_theme_stylebox_override("pressed",over)
	b.add_theme_color_override("font_color",ink)
	b.add_theme_color_override("font_hover_color",hover)
	b.add_theme_color_override("font_pressed_color",hover)
	b.add_theme_color_override("font_focus_color",ink)
	b.end_bulk_theme_override()
	b.add_theme_color_override("icon_normal_color",ink)
	b.add_theme_color_override("icon_hover_color",hover)

func tab(b: Button,active: bool) -> void:
	var normal:=box(Color("#c2f77b0b") if active else NONE)
	normal.content_margin_left=12
	normal.content_margin_right=12
	normal.border_width_bottom=2
	normal.border_color=LIME if active else NONE
	b.add_theme_font_override("font",BOLD if active else INTER)
	b.add_theme_font_size_override("font_size",15)
	b.custom_minimum_size.y=68
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	style(b,normal,LIME if active else MUTED)

func setup(banner: PanelContainer,nav: HFlowContainer,center: VBoxContainer,memory: Dictionary) -> void:
	scene.draw.connect(func(): scene.draw_rect(Rect2(Vector2.ZERO,scene.size),State.BG))
	scene.add_theme_constant_override("separation",0)
	banner.get_child(0).hide()
	var header:=row(banner,24)
	var bar_style:=box(Color("#111419"))
	bar_style.content_margin_left=24
	bar_style.content_margin_right=24
	bar_style.border_width_bottom=1
	bar_style.border_color=EDGE
	banner.add_theme_stylebox_override("panel",bar_style)
	var brand:=row(header,12)
	var logo:=TextureRect.new()
	logo.texture=icon(LOGO,33)
	logo.self_modulate=LIME
	logo.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	brand.add_child(logo)
	text(brand,"Торговая площадка",20,INK,true)
	var divider:=ColorRect.new()
	divider.color=EDGE
	divider.custom_minimum_size=Vector2(1,28)
	divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	header.add_child(divider)
	nav.reparent(header,false)
	nav.size_flags_horizontal=EXPAND
	nav.add_theme_constant_override("h_separation",2)
	scene.collection_value=text(header,"",14,MUTED)
	var wallet:=PanelContainer.new()
	wallet.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	wallet.add_theme_stylebox_override("panel",box(Color("#20291b"),Color("#405332"),10,12))
	header.add_child(wallet)
	var balance:=row(wallet)
	var badge:=TextureRect.new()
	badge.texture=icon(WALLET)
	badge.self_modulate=LIME
	balance.add_child(badge)
	scene.wallet_value=text(balance,"",17,LIME,true)
	scene.workspace.add_theme_constant_override("separation",23)
	rail=ScrollContainer.new()
	rail.name="MarketFacets"
	rail.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	rail.custom_minimum_size.x=238
	rail.follow_focus=true
	scene.workspace.add_child(rail)
	scene.workspace.move_child(rail,0)
	var stack:=column(rail,6)
	stack.size_flags_horizontal=EXPAND
	text(stack,"    ОРУЖИЕ",13,MUTED,true).custom_minimum_size.y=42
	for n in MODELS.size():
		if n==8:
			line(stack)
			stack.get_child(-1).custom_minimum_size.y=1
			var spacer:=Control.new()
			spacer.custom_minimum_size.y=12
			stack.add_child(spacer)
		var b:=button(stack,"",_model.bind(n))
		b.name="MarketModel%d"%n
		b.custom_minimum_size.y=43
		var content:=row(b,12)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left=13
		content.offset_right=-13
		var art:=TextureRect.new()
		art.mouse_filter=IGNORE
		art.custom_minimum_size.x=46 if n>0 else 21
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.texture=icon(ALL)
		content.add_child(art)
		if n>0:
			for item in State.Catalog.MARKET_ITEMS:
				if category(item)==n and str(item.name).ends_with(ART[n]):
					scene._show_art(art,item.id)
					break
			if _model_ink==null:
				_model_ink=ShaderMaterial.new()
				_model_ink.shader=Shader.new()
				_model_ink.shader.code="shader_type canvas_item; void fragment(){ COLOR.rgb=vec3(dot(COLOR.rgb,vec3(0.35,0.5,0.15))*1.65); }"
			art.material=_model_ink
		else: art.self_modulate=LIME
		text(content,MODELS[n],15,MUTED).size_flags_horizontal=EXPAND
		model_counts.append(text(content,"",13,MUTED))
		model_buttons.append(b)
	line(stack)
	text(stack,"    РЕДКОСТЬ",13,MUTED,true).custom_minimum_size.y=43
	for n in State.Catalog.RARITIES.size():
		var b:=button(stack,"  "+str(State.Catalog.RARITIES[n]),_grade.bind(n+1))
		b.custom_minimum_size.y=42
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font",INTER)
		b.icon=icon("M12 8a4 4 0 1 1 0 8 4 4 0 1 1 0-8",19,true)
		grade_buttons.append(b)
	scene.category_picker.clear()
	for label in MODELS: scene.category_picker.add_item(label)
	scene.category_picker.select(clampi(int(memory.get("category",0)),0,MODELS.size()-1))
	scene.section_strip.add_theme_stylebox_override("panel",box(State.BG))
	scene.section_strip.custom_minimum_size.y=41
	scene.section_strip.size_flags_horizontal=Control.SIZE_FILL
	scene.section_title.add_theme_font_override("font",BOLD)
	scene.section_title.add_theme_font_size_override("font_size",26)
	scene.section_title.add_theme_color_override("font_color",INK)
	total=text(scene.section_title.get_parent(),"",14,Color("#c1c9d4"),true)
	total.add_theme_stylebox_override("normal",box(Color("#1c2028"),EDGE,7,6))
	total.visible=false
	total.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	total.get_parent().move_child(total,1)
	scene.section_detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	scene.section_count.add_theme_color_override("font_color",MUTED)
	scene.toolbar.reparent(center,false)
	center.move_child(scene.toolbar,1)
	scene.facet_panel.reparent(center,false)
	center.move_child(scene.facet_panel,2)
	center.add_theme_constant_override("separation",13)
	scene.toolbar.add_theme_constant_override("h_separation",9)
	scene.toolbar.move_child(scene.rarity_picker,1)
	scene.toolbar.move_child(scene.sort_picker,2)
	affordable=button(scene.toolbar,"По карману",_toggle.bind(scene.affordable_picker))
	favorites=button(scene.toolbar,"",_toggle.bind(scene.favorite_picker))
	favorites.tooltip_text="Избранное"
	favorites.icon=icon(STAR)
	for b in [affordable,favorites]:
		b.custom_minimum_size.y=45
	scene.toolbar.move_child(affordable,3)
	scene.toolbar.move_child(favorites,4)
	for field in [scene.query,scene.rarity_picker,scene.sort_picker,scene.filter_switch,scene.reset_filters_button,scene.display_switch]:
		field.custom_minimum_size.y=45
		field.add_theme_font_override("font",INTER)
		field.add_theme_font_size_override("font_size",15)
		field.add_theme_stylebox_override("normal",box(PANEL,EDGE,10,12))
		field.add_theme_stylebox_override("hover",box(HOVER,Color("#48515e"),10,12))
	scene.sort_picker.set_item_text(1,"Сначала дороже")
	scene.sort_picker.set_item_text(2,"Сначала дешевле")
	scene.rarity_picker.set_item_text(0,"Все редкости")
	scene.query.right_icon=null
	scene.query.add_theme_stylebox_override("normal",_search_style())
	var search_focus:=_search_style()
	search_focus.border_color=Color(LIME,.7)
	scene.query.add_theme_stylebox_override("focus",search_focus)
	var magnifier:=TextureRect.new()
	magnifier.texture=State.InventoryArt.icon("search",19)
	magnifier.self_modulate=MUTED
	magnifier.position=Vector2(14,13)
	magnifier.mouse_filter=IGNORE
	scene.query.add_child(magnifier)
	var shortcut:=text(scene.query,"/",13,MUTED)
	shortcut.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	shortcut.add_theme_stylebox_override("normal",box(PANEL,EDGE,4))
	shortcut.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	shortcut.offset_top=-11
	shortcut.offset_bottom=11
	shortcut.offset_left=-38
	shortcut.offset_right=-16
	scene.query.focus_entered.connect(shortcut.hide)
	scene.query.focus_exited.connect(shortcut.show)
	scene.display_switch.reparent(scene.price_max.get_parent(),false)
	scene.affordable_picker.hide()
	scene.favorite_picker.hide()
	scene.workspace.draw.connect(func(): scene.workspace.draw_rect(Rect2(Vector2.ZERO,scene.workspace.size),State.BG))
	var margin:=MarginContainer.new()
	for side in ["top","left","right","bottom"]: margin.add_theme_constant_override("margin_"+side,21 if side=="top" else 24)
	scene.root.add_child(margin)
	margin.size_flags_vertical=EXPAND
	scene.workspace.reparent(margin,false)
	_build_drawer()
	scene.resized.connect(_resize)
	_resize()

func _search_style() -> StyleBoxFlat:
	var search:=box(Color("#12151b"),EDGE,10,12)
	search.content_margin_left=44
	search.content_margin_right=46
	return search

func _resize() -> void:
	var width:=scene.size.x if scene.size.x>0 else scene.layout_width
	scene.collection_value.visible=width>1720
	rail.custom_minimum_size.x=238 if width>1720 else 205
	scene.category_picker.visible=width<1150 and scene.sort_picker.visible
	rail.visible=width>=1150 and scene.sort_picker.visible

func _toggle(field: BaseButton) -> void:
	field.button_pressed=not field.button_pressed

func _model(index: int) -> void:
	scene.category_picker.select(index)
	scene._filter_changed()

func _grade(index: int) -> void:
	scene.rarity_picker.select(index if scene.rarity_picker.selected!=index else 0)
	scene._filter_changed()

static func category(item: Dictionary) -> int:
	match str(item.get("kind","")):
		"knife": return 8
		"gloves": return 9
	return MODELS.find(str(item.get("weapon","")))

func update(catalogue: bool) -> void:
	close()
	scene.inspection_panel.show()
	scene.inspection_panel.add_theme_stylebox_override("panel",box(PANEL,NONE,0,19))
	scene.collection_value.tooltip_text=scene.summary.text if scene.market_view=="inventory" else scene.activity_value.tooltip_text
	scene.collection_value.mouse_filter=Control.MOUSE_FILTER_PASS
	scene.affordable_picker.hide()
	scene.favorite_picker.hide()
	var trading_list: bool=scene.market_view=="peer" and scene.rows_mode
	var switch_parent: Node=scene.toolbar if trading_list else scene.price_max.get_parent()
	if scene.display_switch.get_parent()!=switch_parent:
		scene.display_switch.reparent(switch_parent,false)
	affordable.visible=scene.market_view in ["market","peer"] and not trading_list
	favorites.visible=catalogue and scene.owns()
	scene.filter_switch.text=""
	scene.filter_switch.custom_minimum_size.x=45
	scene.reset_filters_button.text=""
	scene.query.placeholder_text="Найти оружие или скин" if scene.market_view=="market" else scene.query.placeholder_text
	total.text=""
	total.hide()
	scene.section_detail.text=""
	_resize()
	for b in [affordable,favorites]:
		var on: bool=scene.affordable_picker.button_pressed if b==affordable else scene.favorite_picker.button_pressed
		style(b,box(Color("#25301d") if on else PANEL,LIME if on else EDGE,10,13),LIME if on else INK)
	for i in model_buttons.size():
		var active:=scene.category_picker.selected==i
		var b:=model_buttons[i]
		var label:=b.get_child(0).get_child(1) as Label
		label.add_theme_color_override("font_color",LIME if active else MUTED)
		label.add_theme_font_override("font",BOLD if active else INTER)
		model_counts[i].add_theme_color_override("font_color",LIME if active else Color("#8791a0"))
		var rail_item:=box(Color("#20291b") if active else NONE,NONE,8)
		rail_item.border_width_left=3 if active else 0
		rail_item.border_color=LIME
		style(b,rail_item)
	for i in grade_buttons.size():
		var active:=scene.rarity_picker.selected==i+1
		var b:=grade_buttons[i]
		style(b,box(Color("#20291b") if active else NONE,NONE,8,10),LIME if active else MUTED)
		for state in ["icon_normal_color","icon_hover_color","icon_pressed_color"]: b.add_theme_color_override(state,Color(State.Catalog.RARITY_COLORS[i]))

func counts(ids: Array,filtered: Array) -> void:
	var amounts: Array[int]=[]
	amounts.resize(MODELS.size())
	amounts.fill(0)
	for id in ids:
		var n:=category(State.Market.item(id))
		if n>0: amounts[n]+=1
	amounts[0]=ids.size()
	for n in amounts.size(): model_counts[n].text=str(amounts[n])
	total.text=str(filtered.size())
	total.show()
	scene.section_count.text=""
	if scene.market_view in ["market","peer"]:
		var lots:=0
		for id in filtered:
			var r: Dictionary=scene.owned_index[id]
			lots+=int(r.npc_listed)+(int(r.stock) if scene.market_view=="market" else 0)
		scene.section_count.text=lot_count(lots)+"    ·    Игровые доллары"

static func lot_count(n: int) -> String:
	var suffix:="лотов"
	if n%100<11 or n%100>14:
		if n%10==1: suffix="лот"
		elif n%10 in [2,3,4]: suffix="лота"
	return "%d %s"%[n,suffix]

func _build_drawer() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=3
	scene.add_child(layer)
	shade=ColorRect.new()
	shade.name="MarketShade"
	shade.color=Color("#05070bc9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	shade.hide()
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed: close())
	scene.visibility_changed.connect(func():
		if not scene.is_visible_in_tree(): close())
	drawer=PanelContainer.new()
	drawer.name="MarketDrawer"
	shade.add_child(drawer)
	drawer.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	drawer.offset_left=-494
	var frame:=box(PANEL,EDGE)
	frame.shadow_color=Color("#00000085")
	frame.shadow_size=28
	drawer.add_theme_stylebox_override("panel",frame)
	var panel:=column(drawer,0)
	var top:=row(panel,16)
	top.custom_minimum_size.y=70
	text(top,"     Обзор предмета",18,INK,true).size_flags_horizontal=EXPAND
	var dismiss:=button(top,"",close)
	dismiss.alignment=HORIZONTAL_ALIGNMENT_CENTER
	dismiss.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	dismiss.name="MarketDrawerClose"
	dismiss.icon=icon(CLOSE)
	dismiss.tooltip_text="Закрыть"
	dismiss.custom_minimum_size=Vector2(36,36)
	dismiss.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	style(dismiss,box(HOVER,EDGE,10),INK)
	top.add_child(Control.new())
	line(panel)
	scene.inspection_panel.reparent(panel,false)
	scene.inspection_panel.custom_minimum_size=Vector2.ZERO
	scene.inspection_panel.size_flags_vertical=EXPAND
	scene.inspector.add_theme_constant_override("separation",13)
	scene.inspector_footer.add_theme_constant_override("separation",10)

func show_item() -> void:
	var owner:=scene.get_viewport().gui_get_focus_owner()
	if owner: saved_focus=weakref(owner)
	shade.show()
	drawer.find_child("MarketDrawerClose",true,false).grab_focus()

func close() -> void:
	if not is_instance_valid(shade) or not shade.visible: return
	shade.hide()
	if saved_focus:
		var old:=saved_focus.get_ref() as Control
		if old and old.is_visible_in_tree(): old.grab_focus()
	saved_focus=null

func stage_light(parent: Control,tint: Color,height: float=0.0) -> void:
	if not stages.has(tint):
		var mat:=ShaderMaterial.new()
		mat.shader=STAGE
		mat.set_shader_parameter("accent",tint)
		stages[tint]=mat
	var rect:=ColorRect.new()
	rect.material=stages[tint]
	rect.mouse_filter=IGNORE
	parent.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if height>0:
		rect.anchor_bottom=0
		rect.offset_left=1
		rect.offset_right=-1
		rect.offset_top=1
		rect.offset_bottom=height

func _product_image(parent: Control,id: String,has_star: bool=false) -> TextureRect:
	var pic:=TextureRect.new()
	scene._show_art(pic,id,has_star)
	if pic.texture: pic.material=product
	parent.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return pic

func card(tile: Button,id: String,ids: Array,price: int,suggestion: bool=false) -> void:
	var item:=State.Market.item(id)
	var tint:=Color(item.color)
	var record: Dictionary=scene.owned_index.get(id,{})
	var stock:=0 if scene.market_view=="peer" else int(record.get("stock",0))
	var lots:=stock+int(record.get("npc_listed",0))
	var amount:=price
	if scene.market_view=="my_listings": amount=int(State.Peer.player_listing(scene.ui.career,id).get("price",price))
	if scene.market_view in ["market","peer"] and scene.current_offers.has(id):
		var ask:=int(scene.current_offers[id][0].ask)
		amount=mini(ask,price) if stock>0 else ask
	var height:=246 if suggestion else HEIGHT
	tile.custom_minimum_size=Vector2(WIDTH,height)
	var body:=box(PANEL,Color("#303641"),14)
	body.shadow_size=4
	body.shadow_offset=Vector2(0,2)
	body.shadow_color=Color("#00000025")
	tile.add_theme_stylebox_override("normal",body)
	tile.add_theme_stylebox_override("hover",box(HOVER,tint.lerp(INK,.24),14))
	tile.add_theme_stylebox_override("focus",box(NONE,LIME,14))
	tile.add_theme_stylebox_override("pressed",box(HOVER,LIME,14))
	stage_light(tile,tint,158 if suggestion else 224)
	var stack:=column(tile,0)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left=15
	stack.offset_right=-15
	stack.offset_top=11
	stack.offset_bottom=-10
	var top:=row(stack,6)
	top.custom_minimum_size.y=27
	var wear:=str(item.wear)
	var short_wear:=str({"После полевых":"Полевые","Немного поношен":"Мин. износ"}.get(wear,wear))
	var condition:=text(top,str(item.weapon) if suggestion else short_wear,13,Color("#c5ccd6"))
	var badge:=box(Color("#0b0e1499"),Color("#ffffff14"),6,4)
	badge.content_margin_left=8
	badge.content_margin_right=8
	condition.add_theme_stylebox_override("normal",badge)
	condition.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var art:=Control.new()
	art.mouse_filter=IGNORE
	art.size_flags_vertical=EXPAND
	stack.add_child(art)
	var pic:=_product_image(art,id,true)
	pic.offset_bottom=-3
	if not suggestion:
		var weapon:=row(stack,8)
		weapon.custom_minimum_size.y=23
		var stripe:=ColorRect.new()
		stripe.custom_minimum_size=Vector2(17,3)
		stripe.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		stripe.mouse_filter=IGNORE
		stripe.color=tint
		weapon.add_child(stripe)
		text(weapon,item.weapon,14,tint.lerp(INK,.43))
	var label:=text(stack,str(item.name).get_slice(" | ",1),19,INK,true)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size.y=41
	label.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	line(stack)
	var foot:=row(stack)
	foot.custom_minimum_size.y=59 if not suggestion else 46
	var meta:=column(foot,1)
	meta.alignment=BoxContainer.ALIGNMENT_CENTER
	meta.size_flags_horizontal=EXPAND
	var available:=scene.market_view in ["inventory","my_listings"] or lots>0
	text(meta,scene._cash(amount) if available or suggestion else "Нет лотов",22 if available else 18,INK if available else MUTED,true)
	var status:=lot_count(lots)
	if suggestion: status="Оценка"
	elif scene.market_view=="my_listings": status="В продаже"
	elif scene.market_view=="owned": status="Владельцев · %d"%record.get("owners",[]).size()
	elif scene.market_view=="inventory": status="В продаже" if not State.Peer.player_listing(scene.ui.career,id).is_empty() else str(item.rarity)
	elif id in ids: status="В инвентаре"
	text(meta,status,13,MUTED)
	var arrow:=PanelContainer.new()
	arrow.mouse_filter=IGNORE
	arrow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var idle:=box(Color("#232830"),Color("#353c47"),10,8)
	arrow.add_theme_stylebox_override("panel",idle)
	var mark:=TextureRect.new()
	mark.mouse_filter=IGNORE
	mark.texture=icon(ARROW)
	mark.self_modulate=LIME
	arrow.add_child(mark)
	foot.add_child(arrow)
	tile.mouse_entered.connect(func():
		arrow.add_theme_stylebox_override("panel",box(LIME,LIME,10,8))
		mark.self_modulate=State.BG
		_zoom(pic,1.06))
	tile.mouse_exited.connect(func():
		arrow.add_theme_stylebox_override("panel",idle)
		mark.self_modulate=LIME
		_zoom(pic,1.0))

func _zoom(pic: TextureRect,factor: float) -> void:
	if not State.Motion.enabled(scene.ui): return
	pic.pivot_offset=pic.size*0.5
	var previous: Tween=pic.get_meta("zoom") if pic.has_meta("zoom") else null
	if previous and previous.is_valid(): previous.kill()
	var zoom:=pic.create_tween()
	pic.set_meta("zoom",zoom)
	zoom.tween_property(pic,"scale",Vector2.ONE*factor,0.21).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func star(b: Button,active: bool) -> void:
	b.text=""
	b.icon=icon(STAR,20,active)
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	style(b,box(Color("#342b1faa") if active else Color("#0b0e1466"),Color("#ffd67940") if active else Color("#ffffff14"),10),Color("#ffd679") if active else Color("#c1c8d3"),Color("#ffd679"))
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

func fill_sparse(ids: Array,shown: Array) -> void:
	if scene.market_view!="market" or scene.rows_mode or shown.is_empty() or shown.size()>4: return
	if scene.reset_filters_button.visible: return
	var extra: Array=[]
	for item in State.Catalog.MARKET_ITEMS:
		if not item.id in shown and not item.id in ids: extra.append(item.id)
		if extra.size()==6: break
	if extra.is_empty(): return
	line(scene.list)
	var head:=row(scene.list)
	text(head,"Сейчас без лотов",17,INK,true).size_flags_horizontal=EXPAND
	var all:=button(head,"Все коллекции   →",scene._view.bind("owned"))
	style(all,box(PANEL,EDGE,12,12))
	no_lots=GridContainer.new()
	no_lots.name="MarketUnlisted"
	no_lots.add_theme_constant_override("h_separation",GAP)
	no_lots.add_theme_constant_override("v_separation",GAP)
	no_lots.columns=6
	scene.list.add_child(no_lots)
	for id in extra:
		var b: Button=scene._tile(id,State.Market.price(scene.ui.career,id),ids)
		no_lots.add_child(b)

func fit(available: float) -> void:
	for grid in [scene.page_grid,no_lots]:
		if not is_instance_valid(grid) or not grid.is_inside_tree(): continue
		var width:=WIDTH if grid==scene.page_grid else 187
		var n:=maxi(1,floori((available+GAP)/(width+GAP)))
		if grid==no_lots: n=mini(6,n)
		grid.columns=n
		var short_page: bool=grid.get_child_count()<n
		grid.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if short_page else EXPAND
		var size_x:=floorf((available+GAP)/n)-GAP
		for tile in grid.get_children(): tile.custom_minimum_size.x=size_x if short_page else width

func item_header(id: String,item: Dictionary,source: String) -> void:
	var stack:=scene.inspector
	var tint:=Color(item.color)
	var heading:=row(stack)
	var caption:=column(heading,2)
	caption.size_flags_horizontal=EXPAND
	text(caption,item.weapon,15,tint.lerp(INK,.43),true)
	var title:=text(caption,str(item.name).get_slice(" | ",1),25,INK,true)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if scene._peer_allowed():
		var b:=button(heading,"",scene._toggle_favorite.bind(id))
		star(b,State.History.favorite(scene.ui.career,id))
		b.custom_minimum_size=Vector2(40,40)
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.tooltip_text="Избранное"
	var stage:=Control.new()
	stage.name="SkinMarketInspectionStage"
	stage.custom_minimum_size.y=251
	stack.add_child(stage)
	stage_light(stage,tint)
	var pic:=_product_image(stage,id)
	pic.offset_left=15
	pic.offset_right=-15
	pic.offset_top=9
	pic.offset_bottom=-9
	var meta:=row(stack)
	text(meta,"●  "+str(item.rarity),14,tint).size_flags_horizontal=EXPAND
	text(meta,item.wear,14,MUTED)
	if not source.is_empty() and scene.market_view!="market": text(stack,source,14,MUTED)
	if item.has("usd_cents"):
		var quote:=row(stack,12)
		text(quote,"%s   ·   %s"%[item.price_source,State.Catalog.Quotes.DATE],14,MUTED).size_flags_horizontal=EXPAND
		text(quote,"$%.2f"%(float(item.usd_cents)/100.0),15,INK,true)
	line(stack)

func price_history(amount: int,caption: String,samples: Array) -> void:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",box(Color("#101319"),EDGE,13,15))
	scene.inspector.add_child(panel)
	var stack:=column(panel,12)
	var cost:=row(stack)
	text(cost,caption,16,INK,true).size_flags_horizontal=EXPAND
	text(cost,scene._cash(amount),24,LIME,true)
	line(stack)
	var heading:=row(stack)
	text(heading,"История цены",16,INK,true).size_flags_horizontal=EXPAND
	text(heading,"30 дней",14,MUTED)
	if samples.size()<2:
		var hint:=text(stack,"График появится через два игровых дня.",14,MUTED)
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		return
	var first:=int(samples[0][1])
	var last:=int(samples[-1][1])
	var change:=float(last-first)/maxf(1.0,first)*100.0
	var delta:=row(stack)
	text(delta,"%s   →   %s"%[scene._cash(first),scene._cash(last)],15,MUTED).size_flags_horizontal=EXPAND
	var tint:=LIME if change>0 else (Color("#ff9096") if change<0 else MUTED)
	var chip:=text(delta,("%+.1f%%"%change).replace(".",","),14,tint,true)
	chip.add_theme_stylebox_override("normal",box(Color(tint,.09),NONE,6,5))
	var chart:=State.PriceChart.new()
	chart.name="SkinMarketPriceChart"
	chart.setup(samples)
	chart.custom_minimum_size.y=128
	stack.add_child(chart)

func offers(id: String,ids: Array,stock: int) -> void:
	var record: Dictionary=scene.owned_index.get(id,{})
	var asks: Array=scene.current_offers.get(id,[])
	var foot:=scene.inspector_footer
	var action:=foot.get_node_or_null("SkinMarketTradeAction") as Button
	var cash:=State.Market.wallet(scene.ui.career)
	var price:=State.Market.price(scene.ui.career,id)
	var owned:=ids.has(id)
	var count:=asks.size()+stock
	var head:=row(scene.inspector)
	text(head,"Предложения",18,INK,true).size_flags_horizontal=EXPAND
	text(head,lot_count(count),15,MUTED)
	if count==0: text(scene.inspector,"Сейчас нет активных лотов",15,MUTED)
	if stock>0:
		_offer_line("Площадка   ×%d"%stock,price,scene._confirm.bind(id),action==null or action.disabled)
	for q in asks:
		var ask:=int(q.ask)
		var denied: bool=not scene._peer_allowed() or owned or ids.size()>=State.Market.MAX_ITEMS or ask>cash
		_offer_line(q.name,ask,_peer_buy.bind(q,id),denied)
	if action:
		if stock>0: action.text="Купить за "+scene._cash(price)
		if owned:
			action.text="Уже в инвентаре"
		elif ids.size()>=State.Market.MAX_ITEMS:
			action.text="Инвентарь заполнен"
		elif not asks.is_empty() and (stock==0 or int(asks[0].ask)<price) and scene._peer_allowed():
			price=int(asks[0].ask)
			action.pressed.disconnect(scene._confirm.bind(id))
			action.pressed.connect(_peer_buy.bind(asks[0],id))
			action.disabled=cash<price
			action.text="Купить за "+scene._cash(price)
		if not owned and (stock>0 or (not asks.is_empty() and scene._peer_allowed())) and price>cash: action.text="Не хватает "+scene._cash(price-cash)
		if count==0: action.hide()
	if not record.get("owners",[]).is_empty():
		var owners:=button(foot,"Владельцы · %d"%record.owners.size(),scene._browse_registry.bind(id))
		owners.name="SkinMarketViewOwners"
		style(owners,box(HOVER,EDGE,10,9))
	if not asks.is_empty() and scene._peer_allowed():
		var browse:=button(foot,"Перейти к торгу",scene._browse_offers.bind(id))
		browse.name="SkinMarketBrowseOffers"
		style(browse,box(HOVER,EDGE,10,9))
	if action: foot.move_child(action,-1)

func _offer_line(seller: String,amount: int,callback: Callable,disabled: bool) -> void:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",box(Color("#1b1f26"),EDGE,11,10))
	scene.inspector.add_child(panel)
	var offer:=row(panel,15)
	var label:=text(offer,seller,15)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal=EXPAND
	text(offer,scene._cash(amount),15,INK,true)
	var buy:=button(offer,"Купить",callback)
	buy.name="MarketBuyOffer"
	style(buy,box(Color("#273122"),Color("#425532"),8,9),LIME)
	buy.disabled=disabled

func _peer_buy(q: Dictionary,id: String) -> void:
	var data:={"action":"buy","owner":q.id,"id":id,"amount":int(q.ask),"expected_ask":int(q.ask)}
	scene.exchange_controller._confirm_peer(data,"Купить %s у %s за %s?"%[State.Market.item(id).name,q.name,scene._cash(q.ask)])

func my_lot(id: String) -> void:
	var lot:=State.Peer.player_listing(scene.ui.career,id)
	if lot.is_empty(): return
	var demand:=State.Peer.demand(scene.ui.career,id,int(lot.price))
	line(scene.inspector)
	text(scene.inspector,"До конца торгов · %d дн."%maxi(0,int(lot.expires)-int(scene.ui.career.day)),15,MUTED)
	text(scene.inspector,"Ищут этот скин · %d    По карману · %d"%[demand.wanted,demand.affordable],15,MUTED)
	var cancel:=button(scene.inspector_footer,"Снять лот · "+scene._cash(lot.price),scene._cancel_listing.bind(id))
	cancel.name="SkinCancel_"+id
	style(cancel,box(PANEL,EDGE,13,14),LIME)

func empty(no_supply: bool,invalid_range: bool) -> void:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",box(PANEL,EDGE,13,58))
	scene.list.add_child(panel)
	var stack:=column(panel,14)
	var heading:="Ничего не найдено"
	var reason:="Измени условия поиска или сбрось фильтры."
	var caption:="Сбросить фильтры"
	var action: Callable=scene._reset_filters
	if invalid_range:
		heading="Проверь диапазон цен"
		reason="Минимальная цена выше максимальной."
	elif no_supply:
		match scene.market_view:
			"inventory":
				heading="Инвентарь пуст"
				reason="Здесь появятся предметы из кейсов, дропов и с рынка."
				caption="На рынок"
				action=scene._view.bind("market")
			"my_listings":
				heading="Нет активных лотов"
				reason="Выбери предмет в инвентаре и укажи цену."
				caption="В инвентарь"
				action=scene._view.bind("inventory")
			_:
				heading="Сейчас нет лотов"
				reason="Все предметы можно посмотреть в коллекциях."
				caption="Смотреть коллекции"
				action=scene._view.bind("owned")
	var symbol:=TextureRect.new()
	symbol.texture=icon(LOGO,40)
	symbol.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	symbol.self_modulate=MUTED
	stack.add_child(symbol)
	for label in [text(stack,heading,22,INK,true),text(stack,reason,16,MUTED)]:
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var next:=button(stack,caption,action)
	next.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	style(next,box(LIME,NONE,12,14),Color("#16210d"))
