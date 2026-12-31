extends RefCounted

const State = preload("res://scripts/skin_market_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func setup(host: Control,p: Dictionary,in_browser: bool = false) -> void:
	scene.ui = host
	scene.theme = State.platform_theme()
	scene.person = p
	scene.embedded = in_browser
	scene.root = scene
	scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not scene.embedded: scene.ui._pause_clock(false)
	var memory: Dictionary = scene.ui.get_meta("skin_market_view_state",{}) if scene.embedded else {}
	scene.market_view = str(memory.get("view","market" if scene.embedded else "inventory"))
	if not scene.market_view in ["market","inventory","peer","offers","history","my_listings","cases","owned"]: scene.market_view="market"
	if not scene.embedded and scene.market_view=="owned": scene.market_view="inventory"
	scene.view_memory=memory.get("views",{}).duplicate(true)
	scene.set_meta("skin_case_catalog_state",memory.get("case_catalog",{}).duplicate(true))
	scene._prepare_rarity_options()
	scene.layout_width = State.SharedUI.workspace_size(scene.ui).x if scene.embedded else minf(scene.ui.get_viewport_rect().size.x,1080.0)
	scene.wide_layout = scene.embedded and scene.layout_width>=1200.0
	scene.compact_layout = scene.layout_width<840.0
	scene.selected_id = str(memory.get("selected",""))
	scene.page_index = maxi(0,int(memory.get("page",0)))
	scene.rows_mode = bool(memory.get("rows",false))
	scene.root.add_theme_constant_override("separation",6)
	# A single low masthead leaves room for browsing even with facets open.
	var header_row := HFlowContainer.new()
	header_row.add_theme_constant_override("h_separation",12)
	header_row.add_theme_constant_override("v_separation",4)
	var banner: PanelContainer = scene._panel(scene.root,Color("#152333"),State.EDGE,6)
	banner.name="SkinMarketMasthead"
	banner.add_child(header_row)
	if scene.wide_layout:
		var mark := TextureRect.new()
		mark.texture=State.InventoryArt.icon("market",28)
		mark.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
		mark.self_modulate=State.ACCENT
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		header_row.add_child(mark)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	brand.alignment=BoxContainer.ALIGNMENT_CENTER
	brand.add_theme_constant_override("separation",0)
	header_row.add_child(brand)
	var title := "Торговая площадка" if scene.embedded else str(scene.person.get("name",""))+" / Коллекция"
	var heading: Label = scene._label(title,22 if scene.embedded else 19,State.INK)
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.tooltip_text=title
	heading.mouse_filter=Control.MOUSE_FILTER_PASS
	brand.custom_minimum_size.x=238 if scene.embedded else 140
	brand.add_child(heading)
	if scene.embedded:
		scene.wallet_value=scene._metric(header_row,"Кошелёк",State.MONEY)
		scene.collection_value=scene._metric(header_row,"Коллекция",State.INK)
		scene.activity_value=scene._metric(header_row,"Лоты игроков",State.INK)
	var nav := HFlowContainer.new()
	nav.name="SkinMarketNavigation"
	nav.add_theme_constant_override("h_separation",4)
	nav.add_theme_constant_override("v_separation",4)
	scene.root.add_child(nav)
	if scene.owns() or scene.embedded:
		var own_button := Button.new()
		own_button.text = "Инвентарь"
		own_button.pressed.connect(func(): scene._view("inventory"))
		own_button.name="SkinMarketInventory"
		scene.view_buttons["inventory"]=own_button
		nav.add_child(own_button)
		var market_button := Button.new()
		market_button.text = "Рынок"
		market_button.pressed.connect(func(): scene._view("market"))
		market_button.name="SkinMarketCatalog"
		scene.view_buttons["market"]=market_button
		nav.add_child(market_button)
		if scene.embedded:
			nav.move_child(market_button,0)
			var registry_button := Button.new()
			registry_button.name="SkinMarketOwned"
			registry_button.text="Коллекции"
			registry_button.pressed.connect(func(): scene._view("owned"))
			scene.view_buttons["owned"]=registry_button
			nav.add_child(registry_button)
			nav.move_child(registry_button,1)
		var peer_button := Button.new()
		peer_button.text = "От игроков"
		peer_button.pressed.connect(func(): scene._view("peer"))
		peer_button.name="SkinMarketPeer"
		scene.view_buttons["peer"]=peer_button
		nav.add_child(peer_button)
		var my_lots := Button.new()
		my_lots.name="SkinMarketMyListings"
		my_lots.pressed.connect(func(): scene._view("my_listings"))
		scene.view_buttons["my_listings"]=my_lots
		nav.add_child(my_lots)
		var cases_button := Button.new()
		cases_button.name="SkinMarketCases"
		cases_button.text="Кейсы"
		cases_button.pressed.connect(func(): scene._view("cases"))
		scene.view_buttons["cases"]=cases_button
		nav.add_child(cases_button)
		nav.move_child(cases_button,1 if scene.embedded else 2)
		scene.inbox_button = Button.new()
		scene.inbox_button.pressed.connect(func(): scene._view("offers"))
		scene.inbox_button.name="SkinMarketOffers"
		scene.view_buttons["offers"]=scene.inbox_button
		nav.add_child(scene.inbox_button)
		var history_button := Button.new()
		history_button.text="История"
		history_button.name="SkinMarketHistory"
		history_button.pressed.connect(func(): scene._view("history"))
		scene.view_buttons["history"]=history_button
		nav.add_child(history_button)
	elif str(scene.person.get("id",""))!="you" and not bool(scene.person.get("is_alias",false)) and str(scene.ui.career.get("faceit_accounts",{}).get("active","main"))=="main":
		var own_button := Button.new()
		own_button.text="Инвентарь"
		own_button.pressed.connect(func(): scene._view("inventory"))
		nav.add_child(own_button)
		var peer_button := Button.new()
		peer_button.text="Лоты игрока"
		peer_button.pressed.connect(func(): scene._view("peer"))
		scene.view_buttons["inventory"]=own_button
		scene.view_buttons["peer"]=peer_button
		nav.add_child(peer_button)
	scene.summary = scene._label("",14,State.INK)
	scene.finance_label = scene._label("",14,State.MUTED)
	for note in [scene.summary,scene.finance_label]:
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if scene.embedded and scene.wide_layout: brand.add_child(note)
		else: scene.root.add_child(note)
	scene.query = LineEdit.new()
	scene.query.name="SkinMarketSearch"
	scene.query.placeholder_text = "Поиск: оружие или название скина"
	scene.query.clear_button_enabled=true
	scene.query.text = str(memory.get("query",""))
	scene.query.text_changed.connect(func(_value: String):
		scene.catalogue_scroll.scroll_vertical=0
		scene.page_index = 0
		scene.refresh()
	)
	var filters := HFlowContainer.new()
	scene.toolbar=filters
	filters.add_theme_constant_override("h_separation",7)
	filters.add_theme_constant_override("v_separation",4)
	scene.root.add_child(filters)
	scene.query.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene.query.custom_minimum_size.x = 250 if scene.embedded else 160
	scene.query.right_icon=State.InventoryArt.icon("search")
	filters.add_child(scene.query)
	scene.sort_picker = OptionButton.new()
	for caption in ["Название A–Z","Цена ↓","Цена ↑","Популярные"]: scene.sort_picker.add_item(caption)
	scene.sort_picker.tooltip_text="Сортировка каталога"
	scene.sort_picker.item_selected.connect(func(_index: int):
		scene.catalogue_scroll.scroll_vertical=0
		scene.page_index=0
		scene.refresh())
	scene.sort_picker.name="SkinMarketSort"
	scene.sort_picker.select(clampi(int(memory.get("sort",3 if scene.embedded else 0)),0,3))
	filters.add_child(scene.sort_picker)
	if scene.embedded:
		scene.query.custom_minimum_size.y=36
		scene.query.add_theme_font_size_override("font_size",16)
		scene.query.add_theme_stylebox_override("normal",scene._surface(Color("#0b141f"),State.EDGE,6,6))
		scene.query.add_theme_color_override("font_placeholder_color",State.MUTED)
		scene.sort_picker.custom_minimum_size=Vector2(158,36)
	scene.filter_switch=Button.new()
	scene.filter_switch.name="SkinMarketFilterToggle"
	scene.filter_switch.toggle_mode=true
	scene.filter_switch.icon=State.InventoryArt.icon("filter")
	scene.filter_switch.set_pressed_no_signal(bool(memory.get("expanded",false)))
	scene.filter_switch.toggled.connect(func(open: bool):
		scene.facet_panel.visible=open
		scene.filter_switch.tooltip_text="Свернуть фильтры" if open else "Цена, наличие и избранное"
		scene._remember())
	filters.add_child(scene.filter_switch)
	if scene.embedded:
		scene.display_switch=Button.new()
		scene.display_switch.name="SkinMarketLayout"
		scene.display_switch.custom_minimum_size=Vector2(105,36)
		scene.display_switch.pressed.connect(func():
			scene.rows_mode=not scene.rows_mode
			scene.catalogue_scroll.scroll_vertical=0
			scene.refresh())
		filters.add_child(scene.display_switch)
	scene.category_picker=OptionButton.new()
	scene.category_picker.name="SkinMarketCategory"
	for caption in ["Все предметы","Винтовки","AWP","Пистолеты","SMG","Тяжёлое","Ножи","Перчатки"]: scene.category_picker.add_item(caption)
	scene.category_picker.select(clampi(int(memory.get("category",0)),0,State.KINDS.size()-1))
	scene.category_picker.item_selected.connect(func(_index: int):
		scene.catalogue_scroll.scroll_vertical=0
		scene.page_index=0
		scene.refresh())

	scene.affordable_picker=CheckButton.new()
	scene.affordable_picker.name="SkinMarketAffordable"
	scene.affordable_picker.text="По карману"
	scene.affordable_picker.tooltip_text="Доступно для прямой покупки у площадки"
	scene.affordable_picker.button_pressed=bool(memory.get("affordable",false))
	scene.affordable_picker.toggled.connect(func(_pressed: bool):
		scene.catalogue_scroll.scroll_vertical=0
		scene.page_index=0
		scene.refresh())

	var body := HBoxContainer.new()
	scene.workspace=body
	body.add_theme_constant_override("separation",9)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.custom_minimum_size.y=260 if scene.embedded else 236
	scene.root.add_child(body)
	if scene.embedded:
		scene.sort_children.connect(scene._fit_workspace,CONNECT_DEFERRED)
		scene.ui.page_scroll.resized.connect(scene._fit_workspace,CONNECT_DEFERRED)
	scene.facet_panel=PanelContainer.new()
	scene.facet_panel.name="SkinMarketFilters"
	scene.facet_panel.add_theme_stylebox_override("panel",scene._surface(State.PANEL,State.EDGE,3,7))
	var facets := HFlowContainer.new()
	scene.facet_panel.add_child(facets)
	facets.add_theme_constant_override("h_separation",10)
	facets.add_theme_constant_override("v_separation",4)
	scene.root.add_child(scene.facet_panel)
	scene.root.move_child(scene.facet_panel,body.get_index())
	if scene.wide_layout:
		filters.add_child(scene.category_picker)
		filters.move_child(scene.category_picker,1)
	else: facets.add_child(scene.category_picker)
	scene.rarity_picker=OptionButton.new()
	scene.rarity_picker.name="SkinMarketRarity"
	for rarity in scene.rarity_options: scene.rarity_picker.add_item("Любая редкость" if str(rarity).is_empty() else scene._rarity(str(rarity)))
	scene._sync_inventory_filter()
	scene.rarity_picker.select(clampi(int(memory.get("rarity",0)),0,scene.rarity_options.size()-1))
	scene.rarity_picker.item_selected.connect(func(_value: int): scene._filter_changed())
	if scene.wide_layout:
		filters.add_child(scene.rarity_picker)
		filters.move_child(scene.rarity_picker,2)
	else: facets.add_child(scene.rarity_picker)
	var min_label: Label = scene._label("Цена от, $",15,State.MUTED)
	min_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	facets.add_child(min_label)
	scene.price_min=scene._price_input("SkinMarketMinPrice",int(memory.get("min_price",0)))
	facets.add_child(scene.price_min)
	var max_label: Label = scene._label("до, $",15,State.MUTED)
	max_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	max_label.tooltip_text="0 — без ограничения"
	facets.add_child(max_label)
	scene.price_max=scene._price_input("SkinMarketMaxPrice",int(memory.get("max_price",0)))
	facets.add_child(scene.price_max)
	scene.stock_picker=CheckBox.new()
	scene.stock_picker.name="SkinMarketInStock"
	scene.stock_picker.text="В наличии"
	scene.stock_picker.button_pressed=bool(memory.get("in_stock",false))
	scene.stock_picker.toggled.connect(func(_value: bool): scene._filter_changed())
	facets.add_child(scene.stock_picker)
	facets.add_child(scene.affordable_picker)
	scene.favorite_picker=CheckBox.new()
	scene.favorite_picker.name="SkinMarketFavorites"
	scene.favorite_picker.text="Избранное"
	scene.favorite_picker.button_pressed=bool(memory.get("favorites_only",false))
	scene.favorite_picker.toggled.connect(func(_value: bool): scene._filter_changed())
	facets.add_child(scene.favorite_picker)
	var reset := Button.new()
	scene.reset_filters_button=reset
	reset.name="SkinMarketReset"
	reset.text="Сбросить"
	reset.pressed.connect(scene._reset_filters)
	filters.add_child(reset)
	if scene.wide_layout:
		for field in [scene.category_picker,scene.rarity_picker,scene.filter_switch,scene.display_switch,scene.sort_picker]:
			field.custom_minimum_size.y=36
			field.add_theme_font_size_override("font_size",16)
		for field in [scene.stock_picker,scene.affordable_picker,scene.favorite_picker,scene.price_min,scene.price_max]:
			field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			field.custom_minimum_size.y=36
	scene._style_market_action(reset,false,3,8)
	reset.icon=State.InventoryArt.icon("clear",16)
	var center := VBoxContainer.new()
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(center)
	center.add_theme_constant_override("separation",5)
	var section: PanelContainer = scene._panel(center,Color("#152130"),Color("#24374a"),5)
	scene.section_strip=section
	var section_row := HBoxContainer.new()
	section_row.add_theme_constant_override("separation",15)
	section.add_child(section_row)
	var section_copy: BoxContainer = HBoxContainer.new() if scene.wide_layout else VBoxContainer.new()
	section_copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	section_copy.add_theme_constant_override("separation",16 if scene.wide_layout else 2)
	section_row.add_child(section_copy)
	scene.section_title=scene._label("",17,State.INK)
	scene.section_title.add_theme_font_override("font",State.HEADING_FONT)
	section_copy.add_child(scene.section_title)
	scene.section_detail=scene._label("",14,State.MUTED)
	scene.section_detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scene.section_detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	scene.section_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	section_copy.add_child(scene.section_detail)
	scene.section_count=scene._label("",15,State.ACCENT)
	scene.section_count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	section_row.add_child(scene.section_count)
	var scroll := ScrollContainer.new()
	scene.catalogue_scroll=scroll
	scroll.follow_focus=true
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	center.add_child(scroll)
	scroll.resized.connect(scene._fit_grid)
	scene.inspection_panel=PanelContainer.new()
	scene.inspection_panel.name="SkinMarketInspectorPanel"
	scene.inspection_panel.custom_minimum_size.x=0 if scene.compact_layout else (clampf(scene.layout_width*0.235,330,446) if scene.wide_layout else 281)
	if scene.compact_layout:
		scene.inspection_panel.custom_minimum_size.y=350
		scene.root.add_child(scene.inspection_panel)
	else: body.add_child(scene.inspection_panel)
	var inspect_scroll := ScrollContainer.new()
	inspect_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	inspect_scroll.follow_focus=true
	inspect_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var inspect_stack := VBoxContainer.new()
	inspect_stack.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scene.inspection_panel.add_child(inspect_stack)
	inspect_stack.add_child(inspect_scroll)
	scene.inspector=VBoxContainer.new()
	scene.inspector.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scene.inspector.add_theme_constant_override("separation",6)
	inspect_scroll.add_child(scene.inspector)
	scene.inspector_footer=VBoxContainer.new()
	scene.inspector_footer.add_theme_constant_override("separation",6)
	inspect_stack.add_child(scene.inspector_footer)
	scene.list=VBoxContainer.new()
	scene.list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scene.list.add_theme_constant_override("separation",5)
	scroll.add_child(scene.list)
	var paging := HBoxContainer.new()
	scene.paging_bar=paging
	center.add_child(paging)
	scene.prev_button = Button.new()
	scene.prev_button.icon=State.InventoryArt.icon("previous")
	scene.prev_button.custom_minimum_size=Vector2(60,34)
	scene.prev_button.tooltip_text="Предыдущая страница"
	scene.prev_button.accessibility_name=scene.prev_button.tooltip_text
	scene.prev_button.pressed.connect(func():
		scene.catalogue_scroll.scroll_vertical=0
		scene.page_index = maxi(0,scene.page_index-1)
		scene.refresh()
	)
	paging.add_child(scene.prev_button)
	scene.page_label = Label.new()
	scene.page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene.page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scene.page_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	scene.page_label.add_theme_font_size_override("font_size",16)
	paging.add_child(scene.page_label)
	scene.next_button = Button.new()
	scene.next_button.icon=State.InventoryArt.icon("next")
	scene.next_button.custom_minimum_size=Vector2(60,34)
	scene.next_button.tooltip_text="Следующая страница"
	scene.next_button.accessibility_name=scene.next_button.tooltip_text
	scene.next_button.pressed.connect(func():
		scene.catalogue_scroll.scroll_vertical=0
		scene.page_index += 1
		scene.refresh()
	)
	paging.add_child(scene.next_button)
	scene.page_picker=OptionButton.new()
	scene.page_picker.name="SkinMarketPageJump"
	scene.page_picker.tooltip_text="Перейти на страницу"
	scene.page_picker.custom_minimum_size=Vector2(91,34)
	scene.page_picker.item_selected.connect(func(index: int):
		if scene.page_index==index: return
		scene.page_index=index
		scene.catalogue_scroll.scroll_vertical=0
		scene.refresh())
	paging.add_child(scene.page_picker)
	scene.resized.connect(scene._fit_detail_panel,CONNECT_DEFERRED)
	scene.message = Label.new()
	scene.message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scene.message.visible=false
	scene.message.name="SkinMarketFeedback"
	scene.message.add_theme_font_size_override("font_size",15)
	scene.message.add_theme_color_override("font_color",State.ACCENT)
	scene.root.add_child(scene.message)
	scene.root.move_child(scene.message,body.get_index())
	scene.confirm = ConfirmationDialog.new()
	scene.confirm.title="Подтверждение сделки"
	scene.confirm.ok_button_text="Подтвердить"
	scene.confirm.cancel_button_text="Отмена"
	scene.confirm.confirmed.connect(scene._trade)
	scene.add_child(scene.confirm)
	scene.listing_dialog=ConfirmationDialog.new()
	scene.listing_dialog.title="Выставить предмет"
	scene.listing_dialog.ok_button_text="Выставить"
	scene.listing_dialog.cancel_button_text="Отмена"
	scene.listing_dialog.confirmed.connect(scene._post_listing)
	scene.add_child(scene.listing_dialog)
	var listing_box := VBoxContainer.new()
	scene.listing_dialog.add_child(listing_box)
	listing_box.add_child(scene._label("Цена лота, $ · 14 игровых дней",14,State.INK))
	scene.listing_price=SpinBox.new()
	scene.listing_price.name="SkinMarketListingPrice"
	scene.listing_price.step=1
	scene.listing_price.custom_minimum_size.x=290
	listing_box.add_child(scene.listing_price)
	scene.listing_demand=scene._label("",12,State.ACCENT)
	scene.listing_demand.custom_minimum_size.y=48
	scene.listing_demand.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	listing_box.add_child(scene.listing_demand)
	scene.listing_price.value_changed.connect(func(_value: float): scene._update_listing_demand())
	var listing_note: Label = scene._label("Предмет останется в инвентаре до покупки. Продажа не гарантирована.",12,State.MUTED)
	listing_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	listing_box.add_child(listing_note)
	if scene.embedded:
		scene.store=preload("res://scripts/skin_market_ui/storefront.gd").new(scene)
		scene.store.setup(banner,nav,center,memory)
	var saved_scroll := maxi(0,int(memory.get("scroll",0)))
	scene.refresh()
	scene._fit_detail_panel.call_deferred()
	if saved_scroll>0: scene.catalogue_scroll.set_deferred("scroll_vertical",saved_scroll)
	scene.set_process(scene.embedded)

# Detached profile windows can shrink independently from the game viewport.
# Reflow only the detail pane; never rebuild an active edit or confirmation.
func _fit_detail_panel() -> void:
	if not scene.is_inside_tree() or not is_instance_valid(scene.inspection_panel) or scene.size.x<=0: return
	if scene.embedded:
		scene._fit_grid()
		return
	var stacked := scene.size.x<840
	if stacked!=scene.compact_layout:
		scene.compact_layout=stacked
		scene.inspection_panel.reparent(scene if stacked else scene.workspace,false)
		if stacked: scene.move_child(scene.inspection_panel,scene.workspace.get_index()+1)
	scene.inspection_panel.custom_minimum_size=Vector2(0,320) if stacked else Vector2(clampf(scene.size.x*0.235,330,446) if scene.wide_layout else 281,0)
	scene._fit_grid()

# The site occupies a non-expanding browser page; only scroll its content panes.
func _fit_workspace() -> void:
	if not scene.is_inside_tree() or not scene.embedded: return
	var other_sections := scene.get_combined_minimum_size().y-scene.workspace.get_combined_minimum_size().y
	var target := maxf(260.0,floorf(scene.ui.page_scroll.size.y-other_sections-38.0))
	if not is_equal_approx(target,scene.workspace.custom_minimum_size.y):
		scene.workspace.custom_minimum_size.y=target

func _style_tab(mode: String,button: Button) -> void:
	var active := mode==scene.market_view
	if scene.embedded:
		scene.store.tab(button,active)
		return
	var tint := State.REGISTRY_ACCENT if mode=="owned" else State.ACCENT
	if mode=="cases": tint=Color("#efc979")
	if scene.embedded: button.icon=State.InventoryArt.icon(mode,18)
	button.alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y=37 if scene.embedded else 34
	button.add_theme_constant_override("h_separation",7)
	button.add_theme_font_size_override("font_size",State.SharedUI.TextReadability.CONTROL_TEXT)
	var tab: StyleBoxFlat = scene._surface(Color("#263c51") if active else Color("#182636"),tint if active else State.EDGE,6,6)
	tab.content_margin_left=10 if scene.wide_layout else 6
	tab.content_margin_right=tab.content_margin_left
	tab.border_width_bottom=2 if active else 1
	button.add_theme_stylebox_override("normal",tab)
	var hover := tab.duplicate() as StyleBoxFlat
	hover.bg_color=Color("#294057")
	hover.border_color=tint
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_color_override("font_hover_color",State.INK)
	button.add_theme_color_override("font_color",tint if active else State.MUTED)
	button.add_theme_color_override("icon_normal_color",tint if active else State.MUTED)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
