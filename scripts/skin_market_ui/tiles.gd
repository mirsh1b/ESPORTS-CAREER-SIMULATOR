extends RefCounted

const State = preload("res://scripts/skin_market_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _style_market_action(button: Button, active: bool, radius: int, padding: int) -> void:
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y=maxf(33.0,button.custom_minimum_size.y)
	radius=maxi(5,radius)
	padding=mini(7,padding)
	var ink := Color("#092237") if active else State.INK
	button.add_theme_stylebox_override("normal",_surface(State.ACCENT if active else State.PANEL,State.ACCENT if active else State.EDGE,radius,padding))
	button.add_theme_stylebox_override("hover",_surface(State.ACCENT.lightened(0.10) if active else State.PANEL.lightened(0.10),State.ACCENT,radius,padding))
	var pressed := _surface(State.ACCENT.darkened(0.16) if active else Color("#34412a"),State.ACCENT,radius,padding)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	button.add_theme_stylebox_override("disabled",_surface(State.BG,State.EDGE,radius,padding))
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,ink)
	button.add_theme_color_override("font_disabled_color",State.MUTED)
	button.tooltip_text=button.text

func _surface(fill: Color,border: Color,radius: int,padding: int) -> StyleBoxFlat:
	if scene.embedded and scene.store:
		return scene.store.box(fill,border,radius,padding)
	var style := State.SharedUI.surface(fill,border,radius)
	style.content_margin_left=padding
	style.content_margin_right=padding
	style.content_margin_top=padding
	style.content_margin_bottom=padding
	return style

func _label(value: String,font_size: int,color: Color) -> Label:
	var label := Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",font_size)
	if font_size>=19: label.add_theme_font_override("font",State.HEADING_FONT)
	label.add_theme_color_override("font_color",color)
	return label

func _metric(parent: Container,title: String,color: Color) -> Label:
	var panel := PanelContainer.new()
	var metric_style := _surface(Color("#101c29"),Color("#30465a"),5,5)
	metric_style.content_margin_left=10
	metric_style.content_margin_right=10
	panel.add_theme_stylebox_override("panel",metric_style)
	parent.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",10)
	panel.add_child(line)
	var caption := _label(title,14,State.MUTED)
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.add_child(caption)
	var number := _label("—",19,color)
	number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.add_child(number)
	return number

func _rarity(value: String) -> String:
	return value

func _wear(value: String) -> String:
	if scene.ui.ui_language=="ru": return value
	return str({"После полевых":"Field-Tested","Немного поношен":"Minimal Wear","Прямо с завода":"Factory New"}.get(value,value))

func _price_input(node_name: String,amount: int) -> SpinBox:
	var field := SpinBox.new()
	field.name=node_name
	field.min_value=0
	field.max_value=1000000000
	field.step=1
	field.custom_minimum_size.x=110
	field.value=amount
	field.value_changed.connect(func(_value: float): _filter_changed())
	return field

func _filter_changed() -> void:
	scene.catalogue_scroll.scroll_vertical=0
	scene.page_index=0
	scene.refresh()

func _reset_filters() -> void:
	scene.query.text=""
	scene.category_picker.select(0)
	scene.rarity_picker.select(0)
	scene.price_min.set_value_no_signal(0)
	scene.price_max.set_value_no_signal(0)
	scene.stock_picker.set_pressed_no_signal(false)
	scene.affordable_picker.set_pressed_no_signal(false)
	scene.favorite_picker.set_pressed_no_signal(false)
	_filter_changed()

func _mark_selected(tile: Button,selected: bool) -> void:
	if scene.embedded and not scene.rows_mode: return
	var surface := tile.get_theme_stylebox("normal") as StyleBoxFlat
	if surface==null: return
	var accent := State.REGISTRY_ACCENT if scene.market_view=="owned" else State.ACCENT
	surface.set_border_width_all(2 if selected else 1)
	surface.border_color=accent if selected else State.EDGE
	surface.bg_color=Color("#254259") if selected else State.PANEL
	if scene.rows_mode: surface.border_width_left=4

# The inspector and hover text keep the complete item descriptions.
func _tile_condition(grade: String,wear: String) -> String:
	var condition := str({"После полевых":"Полевые","Немного поношен":"Мин. износ","Прямо с завода":"С завода"}.get(wear,wear))
	return grade.trim_suffix(" качество")+" · "+condition

func _cash(amount: int) -> String:
	var digits := str(absi(amount))
	for pos in range(digits.length()-3,0,-3):
		digits=digits.insert(pos,"\u00a0")
	return ("−$" if amount<0 else "$")+digits

func _tile_text(value: String,points: int,ink: Color) -> Label:
	var label := _label(value,points,ink)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func _tile_price(id: String,price: int,estimate: bool) -> String:
	if scene.market_view in ["market","peer"] and scene.current_offers.has(id):
		var ask:=int(scene.current_offers[id][0]["ask"])
		return "от "+_cash(ask if estimate or scene.market_view=="peer" else mini(price,ask))
	if scene.market_view=="my_listings": return _cash(int(State.Peer.player_listing(scene.ui.career,id).get("price",price)))
	return ("≈ " if estimate else "")+_cash(price)

func _tile(id: String,price: int,ids: Array) -> Button:
	var row := State.Market.item(id)
	var tile := Button.new()
	tile.name="SkinTile_"+id
	var registry := scene.market_view=="owned"
	var accent := State.REGISTRY_ACCENT if registry else State.ACCENT
	tile.custom_minimum_size=Vector2(State.TILE_WIDTH,64 if scene.rows_mode else (166 if registry else 148))
	tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var rarity_color := Color(str(row.get("color","#777777")))
	tile.add_theme_stylebox_override("normal",_surface(State.PANEL,State.EDGE,7,0))
	tile.add_theme_stylebox_override("hover",_surface(Color("#263c51"),accent,7,0))
	_mark_selected(tile,id==scene.selected_id)
	var title := str(row.get("name",id))
	var wear := _wear(str(row.get("wear","")))
	var grade := _rarity(str(row.get("rarity","")))
	tile.tooltip_text=title+"\n"+grade+" · "+wear
	var estimate_only := registry or (scene.market_view=="market" and int(scene.owned_index.get(id,{}).get("stock",0))==0)
	tile.accessibility_name=title+" · "+grade+" · "+_tile_price(id,price,estimate_only)
	tile.pressed.connect(scene._select_item.bind(id,ids))
	if scene.rows_mode:
		scene._market_row(tile,id,row,price,rarity_color)
	elif scene.embedded:
		scene.store.card(tile,id,ids,price,scene.market_view=="market" and State._registry_lots(scene.owned_index.get(id,{}))==0)
	else:
		var content := VBoxContainer.new()
		content.mouse_filter=Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation",2)
		tile.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left=7
		content.offset_right=-7
		content.offset_top=6
		content.offset_bottom=-6
		var picture := TextureRect.new()
		picture.custom_minimum_size.y=52
		picture.size_flags_vertical=Control.SIZE_EXPAND_FILL
		scene._show_art(picture,id,scene.owns())
		content.add_child(picture)
		if picture.texture==null: tile.tooltip_text+="\nПревью категории. Изображение недоступно."
		var stripe := ColorRect.new()
		stripe.custom_minimum_size.y=3
		stripe.color=rarity_color
		stripe.mouse_filter=Control.MOUSE_FILTER_IGNORE
		content.add_child(stripe)
		var item_title := _tile_text(title,16,State.INK)
		item_title.add_theme_font_override("font",State.HEADING_FONT)
		content.add_child(item_title)
		var status := _tile_text(_tile_condition(grade,wear),14,rarity_color.lightened(0.47))
		content.add_child(status)
		var footer := HBoxContainer.new()
		footer.mouse_filter=Control.MOUSE_FILTER_IGNORE
		content.add_child(footer)
		var record: Dictionary=scene.owned_index.get(id,{})
		var stock := int(record.get("stock",0))
		var cost := _label(_tile_price(id,price,estimate_only),17,State.MONEY)
		cost.mouse_filter=Control.MOUSE_FILTER_IGNORE
		cost.add_theme_font_override("font",State.HEADING_FONT)
		cost.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		footer.add_child(cost)
		tile.tooltip_text+="\n"+cost.text
		var caption := ""
		if registry:
			var owners: Array=record.get("owners",[])
			var copies := owners.size()+stock
			caption="×%d"%copies
			content.add_child(_tile_text("%d влад. · %d лот."%[owners.size(),State._registry_lots(record)],15 if scene.wide_layout else 13,State.REGISTRY_ACCENT))
			tile.tooltip_text+="\nЭкземпляров в открытом реестре: %d · владельцев: %d · лотов: %d"%[copies,owners.size(),State._registry_lots(record)]
		elif scene.market_view=="market":
			var offers := int(record.get("npc_listed",0))
			caption="%d лот."%(stock+offers) if stock>0 else "Игроки"
			if ids.has(id): caption="Есть"
			tile.tooltip_text+="\nНа площадке: %d · от игроков: %d"%[stock,offers]
			if stock==0: tile.tooltip_text+="\nМинимальная цена игроков. Оценка: "+_cash(price)
		elif scene.owns() and not State.Peer.player_listing(scene.ui.career,id).is_empty(): caption="В продаже"
		if not caption.is_empty():
			var count := _tile_text(caption,13,State.ACCENT)
			count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			count.size_flags_stretch_ratio=0.8
			count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			count.mouse_filter=Control.MOUSE_FILTER_IGNORE
			footer.add_child(count)
		# Anchored children are not measured by Button. Keep the compact
		# floor, but give larger fonts the room they actually request.
		content.minimum_size_changed.connect(scene._fit_tile_height.bind(tile,content))
		scene._fit_tile_height.call_deferred(tile,content)
	if scene.owns():
		var star := Button.new()
		star.name="SkinFavorite_"+id
		star.text="★" if State.History.favorite(scene.ui.career,id) else "☆"
		var favorite := State.History.favorite(scene.ui.career,id)
		star.tooltip_text="Убрать из избранного" if favorite else "В избранное"
		star.accessibility_name=star.tooltip_text+": "+title
		if State.AccountCases.account_uid(scene.ui.career)!="faceit_you_main":
			star.disabled=true
			star.tooltip_text="Избранное доступно на основном аккаунте."
		star.add_theme_color_override("font_color",Color("#ffcf72") if favorite else State.INK)
		star.add_theme_stylebox_override("normal",_surface(Color("#171e29d9"),State.EDGE,3,1))
		star.add_theme_stylebox_override("hover",_surface(Color("#345674"),State.ACCENT,3,1))
		star.add_theme_font_size_override("font_size",20)
		tile.add_child(star)
		star.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		star.offset_left=-40
		star.offset_right=-8
		star.offset_top=16 if scene.rows_mode else 6
		star.offset_bottom=star.offset_top+32
		if scene.embedded and not scene.rows_mode: scene.store.star(star,favorite)
		star.pressed.connect(scene._toggle_favorite.bind(id))
	return tile

func _fit_tile_height(tile: Button,content: Control) -> void:
	if not is_instance_valid(tile) or not is_instance_valid(content) or not tile.is_inside_tree(): return
	var min_height := 166.0 if scene.market_view=="owned" else 148.0
	tile.custom_minimum_size.y=maxf(min_height,content.get_combined_minimum_size().y+12.0)

func _toggle_favorite(id: String) -> void:
	if not scene.owns() or not scene._peer_allowed() or State.Market.item(id).is_empty(): return
	var market := State.Market.state(scene.ui.career)
	var before: Array = market["favorites"].duplicate()
	if not State.History.toggle(market,id): return
	if not scene.ui.get_node("/root/SaveManager").stage_career(scene.ui.career):
		market["favorites"]=before
		scene._feedback("Не удалось сохранить избранное.")
	scene.refresh()
