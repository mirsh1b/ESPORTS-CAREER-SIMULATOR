extends RefCounted

const State = preload("res://scripts/skin_market_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _view(next: String) -> void:
	if scene.market_view==next: return
	_store_view()
	scene.market_view=next
	var memory: Dictionary=scene.view_memory.get(next,{})
	var offset := maxi(0,int(memory.get("scroll",0)))
	_restore_view(memory)
	scene._feedback("")
	refresh()
	scene.catalogue_scroll.set_deferred("scroll_vertical",offset)
	if State.Motion.enabled(scene.ui):
		State.Motion.reveal(scene.list,0.12,0.86)
		if is_instance_valid(scene.inspector) and scene.inspector.is_visible_in_tree():
			State.Motion.reveal(scene.inspector,0.12,0.86)

func _update_balances(collection_total: int) -> void:
	if not scene.embedded: return
	scene.wallet_value.text=scene._cash(State.Market.wallet(scene.ui.career)) if scene.owns() else "—"
	scene.collection_value.text="Коллекция    "+scene._cash(collection_total)

func refresh() -> void:
	scene.last_day=int(scene.ui.career.get("day",1))
	if scene.embedded: scene.last_clock_refresh_stamp=scene.ui._live_page_stamp()
	for mode in scene.view_buttons: scene._style_tab(mode,scene.view_buttons[mode])
	scene.owned_index=State.build_owned_index(scene.ui.career) if scene.market_view in ["owned","market","peer"] else {}
	scene.current_offers.clear()
	if scene.market_view in ["market","peer"]:
		# Use public asks only. Never display an NPC's private minimum.
		for id in scene.owned_index:
			var asks: Array=[]
			for seller in scene.owned_index[id]["owners"]:
				if not seller["self"] and int(seller["ask"])>0: asks.append(seller)
			if not asks.is_empty():
				asks.sort_custom(func(a,b): return int(a["ask"])<int(b["ask"]))
				scene.current_offers[id]=asks
	var ids := State.Market.inventory(scene.ui.career,scene.person)
	var collection_total := State.Market.value(ids,scene.ui.career)
	_update_section()
	if scene.embedded:
		_update_balances(collection_total)
		scene.activity_value.text=str(State.Peer.listings(scene.ui.career).size()+State.Peer.player_listings(scene.ui.career).size())
	scene.summary.text = "Предметов: %d · Стоимость: %s · Уважение: +%.1f" % [ids.size(),scene._cash(collection_total),State.Market.respect_value(collection_total)]
	if scene.owns() and not scene.embedded: scene.summary.text += " · Баланс: "+scene._cash(State.Market.wallet(scene.ui.career))
	scene.summary.visible=not scene.embedded or scene.market_view=="inventory"
	var f := State.Market.finance(scene.ui.career,scene.person)
	scene.finance_label.text = ""
	if not f.is_empty() and f.has("finance_version"):
		var styles := {"SAVER":"Экономный","COLLECTOR":"Коллекционер","BALANCED":"Умеренный","TRADER":"Трейдер","SPENDER":"Транжира","FAMILY":"Семьянин","GRINDER":"Хардворкер"}
		var goals := {"PC":"Обновить ПК","HOME":"Дом / быт","TRAVEL":"Путешествие","RESERVE":"Накопления"}
		var wish := State.Market.item(str(f.get("wish","")))
		scene.finance_label.text = "Свободные деньги: $%d · %s · Цель: %s\nМечтает о: %s · Доходы: $%d · Расходы: $%d" % [int(f["balance"]),styles.get(f["style"],""),goals.get(f["life_goal"],""),wish.get("name","—"),int(f["salary"])+int(f["prizes"])+int(f["other_income"])+int(f["sold_skin"]),int(f["living"])+int(f["goals_spent"])+int(f["spent_skin"])]
		if int(f.get("case_count",0))>0:
			scene.finance_label.text+="\nОткрыто кейсов: %d · Потрачено: $%d"%[int(f["case_count"]),int(f.get("case_spent",0))]
		if f.has("collection_goal"):
			scene.finance_label.text += "\nЦель: $%d · Желанный размер коллекции: %d" % [int(f["goal_cost"]),int(f["collection_goal"])]
	elif scene.owns() and scene.market_view=="market":
		var market: Dictionary = scene.ui.career.get("skin_market",{})
		scene.finance_label.text = "Общий рынок игроков и NPC   ·   Сделок: %d   ·   Оборот: %s" % [int(market.get("transactions",0)),scene._cash(int(market.get("volume",0)))]
	scene.finance_label.visible = not scene.finance_label.text.is_empty()
	if scene.embedded and scene.market_view=="market" and scene.finance_label.visible:
		scene.activity_value.tooltip_text=scene.finance_label.text
		scene.activity_value.mouse_filter=Control.MOUSE_FILTER_PASS
		scene.finance_label.hide()
	scene.page_grid=null
	scene.list.size_flags_vertical=Control.SIZE_FILL
	for child in scene.list.get_children():
		scene.list.remove_child(child)
		child.queue_free()
	if is_instance_valid(scene.inbox_button): scene.inbox_button.text="Предложения (%d)" % (0 if State.Peer.friend_offer(scene.ui.career).is_empty() else 1)
	if scene.view_buttons.has("my_listings"): scene.view_buttons["my_listings"].text="Мои лоты (%d)"%State.Peer.player_listings(scene.ui.career).size()
	scene.catalogue_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var peer_grid: bool=scene.embedded and scene.market_view=="peer" and scene._peer_allowed()
	var my_grid: bool=scene.embedded and scene.market_view=="my_listings" and scene._peer_allowed()
	var catalogue_view: bool = scene.market_view in ["inventory","market","owned"] or peer_grid or my_grid
	var registry := scene.market_view=="owned"
	scene.query.placeholder_text="Поиск скина или ника владельца" if registry else "Поиск по названию предмета"
	if scene.market_view=="peer": scene.query.placeholder_text="Предмет или ник продавца"
	scene.sort_picker.set_item_text(3,"Больше владельцев" if registry else "Популярные")
	scene.stock_picker.text="Есть лоты" if registry else "Только у площадки"
	scene.inspection_panel.add_theme_stylebox_override("panel",scene._surface(Color("#152b34") if registry else Color("#162333"),Color("#365b67") if registry else State.EDGE,8,10 if scene.wide_layout else 7))
	if scene.embedded:
		scene.display_switch.visible=catalogue_view
		scene.display_switch.text="Сетка" if scene.rows_mode else "Список"
		scene.display_switch.icon=State.InventoryArt.icon("grid" if scene.rows_mode else "list")
		scene.display_switch.tooltip_text="Показать карточки" if scene.rows_mode else "Показать список"
	scene.filter_switch.visible=catalogue_view
	var applied := int(scene.price_min.value>0)+int(scene.price_max.value>0)+int(scene.favorite_picker.button_pressed and scene.owns())
	if scene.market_view in ["market","owned"]: applied+=int(scene.stock_picker.button_pressed)
	if scene.market_view in ["market","peer"]: applied+=int(scene.affordable_picker.button_pressed)
	applied+=int(scene.category_picker.selected>0)+int(scene.rarity_picker.selected>0)
	scene.reset_filters_button.visible=catalogue_view and (applied>0 or not scene.query.text.is_empty())
	scene.section_strip.visible=scene.market_view!="cases"
	scene.filter_switch.text="Фильтры" if applied==0 else "Фильтры · %d"%applied
	scene.filter_switch.tooltip_text="Свернуть фильтры" if scene.filter_switch.button_pressed else "Цена, наличие и избранное"
	if scene.wide_layout:
		scene.category_picker.visible=catalogue_view
		scene.rarity_picker.visible=catalogue_view
	scene.inspection_panel.visible=catalogue_view
	scene.facet_panel.visible=catalogue_view and scene.filter_switch.button_pressed
	scene.sort_picker.visible=catalogue_view
	scene.query.visible=scene.market_view not in ["offers","history","my_listings","cases"]
	scene.query.visible=scene.query.visible or my_grid
	scene.toolbar.visible=scene.query.visible or scene.sort_picker.visible
	scene.stock_picker.visible=scene.market_view in ["market","owned"]
	scene.affordable_picker.visible=scene.market_view=="market"
	scene.favorite_picker.visible=scene.owns()
	if scene.embedded and not scene.owns():
		scene.finance_label.text="Кейсы и инвентарь текущего аккаунта. Торговля пока доступна с основного."
		scene.finance_label.visible=true
	if scene.embedded: scene.store.update(catalogue_view)
	if scene.market_view=="cases":
		scene._page(0)
		if scene._cases_allowed():
			var cases := State.CasePanel.new()
			scene.list.add_child(cases)
			cases.setup(scene.ui,scene)
		else: scene._empty_peer("Войди в Steam-аккаунт и заверши текущую активность.")
		_remember()
		return
	if scene.market_view=="my_listings" and not my_grid:
		scene._refresh_my_listings()
		_remember()
		return
	if scene.market_view=="history":
		scene._refresh_history()
		_remember()
		return
	if scene.market_view=="offers" or (scene.market_view=="peer" and (not peer_grid or scene.rows_mode)):
		if peer_grid:
			scene.store.rail.hide()
			scene.sort_picker.hide()
			scene.rarity_picker.hide()
			scene.filter_switch.hide()
			scene.store.favorites.hide()
			scene.facet_panel.hide()
		scene._refresh_peer()
		_remember()
		return
	var shown: Array = ids
	if peer_grid:
		shown=scene.current_offers.keys()
	elif my_grid:
		shown=[]
		for lot in State.Peer.player_listings(scene.ui.career): shown.append(lot.id)
	elif registry:
		if scene.embedded:
			for item in State.Catalog.MARKET_ITEMS: State._registry_entry(scene.owned_index,item.id)
		shown=scene.owned_index.keys()
		if not scene.embedded: scene._add_registry_overview()
	elif scene.market_view=="market":
		shown=[]
		for key in scene.owned_index:
			var item: Dictionary=scene.owned_index[key]
			if int(item["stock"])+int(item["npc_listed"])>0: shown.append(key)
	var needle := scene.query.text.strip_edges().to_lower()
	var filtered: Array = shown.filter(func(key): return scene._registry_matches(str(key),needle)) if registry else State.filter_items(shown,needle)
	if peer_grid and not needle.is_empty():
		for key in shown:
			if not filtered.has(key) and scene.current_offers[key].any(func(o): return str(o.name).to_lower().contains(needle)):
				filtered.append(key)
	var kind := "" if scene.embedded else str(State.KINDS[scene.category_picker.selected])
	if not kind.is_empty(): filtered=filtered.filter(func(key): return str(State.Market.item(str(key)).get("kind",""))==kind)
	var quotes := {}
	var low := roundi(scene.price_min.value)
	var high := roundi(scene.price_max.value)
	var rarity := scene.rarity_options[scene.rarity_picker.selected]
	var favorites: Array = scene.ui.career.get("skin_market",{}).get("favorites",[])
	var final_ids: Array = []
	var available_ids: Array = []
	for key in filtered:
		var price := State.Market.price(scene.ui.career,str(key))
		if my_grid:
			price=int(State.Peer.player_listing(scene.ui.career,key).price)
		if scene.market_view in ["market","peer"]:
			var stock := 0 if peer_grid else State.Market.stock(scene.ui.career,key)
			if scene.current_offers.has(key):
				var ask := int(scene.current_offers[key][0]["ask"])
				price=mini(price,ask) if stock>0 else ask
			if scene.affordable_picker.button_pressed:
				if ids.has(key) or price>State.Market.wallet(scene.ui.career): continue
				if stock==0 and not scene._peer_allowed(): continue
		if price<low or (high>0 and price>high): continue
		if not rarity.is_empty() and str(State.Market.item(str(key)).get("rarity",""))!=rarity: continue
		if scene.owns() and scene.favorite_picker.button_pressed and not key in favorites: continue
		if scene.market_view=="market" and scene.stock_picker.button_pressed and State.Market.stock(scene.ui.career,str(key))<=0: continue
		if registry and scene.stock_picker.button_pressed and State._registry_lots(scene.owned_index[key])<=0: continue
		if scene.embedded:
			available_ids.append(key)
			if scene.category_picker.selected>0 and scene.store.category(State.Market.item(key))!=scene.category_picker.selected: continue
		quotes[key]=price
		final_ids.append(key)
	filtered=final_ids
	var mode := scene.sort_picker.selected
	var popular := State.History.popularity(scene.ui.career) if mode==3 and not registry else {}
	filtered.sort_custom(func(a,b):
		if mode==0:
			var an := str(State.Market.item(str(a)).get("name",""))
			var bn := str(State.Market.item(str(b)).get("name",""))
			return str(a)<str(b) if an==bn else an<bn
		if mode==3 and registry:
			var ac: int=scene.owned_index[a]["owners"].size()
			var bc: int=scene.owned_index[b]["owners"].size()
			if ac!=bc: return ac>bc
		if mode==3 and not registry and int(popular.get(a,0))!=int(popular.get(b,0)): return int(popular.get(a,0))>int(popular.get(b,0))
		if quotes[a]==quotes[b]: return str(a)<str(b)
		return quotes[a]>quotes[b] if mode==1 else quotes[a]<quotes[b])
	scene._page(filtered.size())
	if scene.embedded: scene.store.counts(available_ids,filtered)
	var visible_ids := filtered.slice(scene.page_index*State.PAGE_SIZE,(scene.page_index+1)*State.PAGE_SIZE)
	if not scene.selected_id in visible_ids:
		scene.selected_id = str(visible_ids[0]) if not visible_ids.is_empty() else ""
		scene.owner_page=0
	var grid := GridContainer.new()
	grid.name="SkinMarketGrid"
	var available := scene.layout_width-(scene.inspection_panel.custom_minimum_size.x+30.0 if not scene.compact_layout else 0.0)
	grid.columns=_columns(available)
	scene.page_grid=grid
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",State.TILE_GAP)
	grid.add_theme_constant_override("v_separation",5 if scene.rows_mode else State.TILE_GAP)
	scene.list.add_child(grid)
	for raw in visible_ids:
		var id := str(raw)
		grid.add_child(scene._tile(id,State.Market.price(scene.ui.career,id),ids))
	if scene.embedded and not scene.rows_mode:
		grid.add_theme_constant_override("h_separation",scene.store.GAP)
		grid.add_theme_constant_override("v_separation",scene.store.GAP)
		scene.list.add_theme_constant_override("separation",14)
		scene.store.fill_sparse(ids,shown)
	scene._fit_grid.call_deferred()
	scene._show_item(ids)
	if filtered.is_empty():
		scene.inspection_panel.hide()
		if scene.embedded: scene.store.empty(shown.is_empty(),low>high and high>0)
		else: scene._empty_catalogue(shown.is_empty(),low>high and high>0)
	_remember()

func _fit_grid() -> void:
	if not is_instance_valid(scene.page_grid) or not is_instance_valid(scene.catalogue_scroll): return
	var available := scene.catalogue_scroll.size.x
	if available<=0: return
	var scrollbar := scene.catalogue_scroll.get_v_scroll_bar()
	# Reserve the scrollbar even when it is hidden: row count must not oscillate.
	available-=maxf(14.0,scrollbar.get_combined_minimum_size().x)+4.0
	if scene.embedded and not scene.rows_mode:
		scene.store.fit(available)
		return
	scene.page_grid.columns=_columns(available)
	# A last page with a single item is still an inventory tile, never a banner.
	var short_page := scene.page_grid.get_child_count()<scene.page_grid.columns
	scene.page_grid.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if short_page else Control.SIZE_EXPAND_FILL
	var cell_width: float = floorf((available+State.TILE_GAP)/scene.page_grid.columns)-State.TILE_GAP if short_page else State.TILE_WIDTH
	for tile in scene.page_grid.get_children(): tile.custom_minimum_size.x=maxf(State.TILE_WIDTH,cell_width)

func _columns(available: float) -> int:
	if scene.rows_mode: return 1
	return clampi(floori((available+State.TILE_GAP)/float(State.TILE_WIDTH+State.TILE_GAP)),1,8)

func _update_section() -> void:
	var titles := {"owned":"Коллекции игроков","market":"Предметы в продаже","inventory":"Инвентарь","peer":"Лоты игроков","offers":"Входящие предложения","history":"История операций","my_listings":"Мои объявления","cases":"Кейсы и коллекции"}
	var descriptions := {"owned":"Реестр открытых коллекций · выбери предмет, чтобы увидеть владельцев","market":"Цены в игровых долларах. Предложения игроков смотри в карточке предмета.","inventory":"Выбери предмет, чтобы продать его сразу или выставить свой лот.","peer":"Сравни цены, договаривайся с продавцами","offers":"Личные предложения от знакомых игроков","history":"Последние операции с предметами и игровыми деньгами","my_listings":"Активные лоты, срок действия и спрос","cases":"Игровые предметы · случайный результат"}
	scene.section_title.text=str(titles.get(scene.market_view,""))
	scene.section_detail.text=str(descriptions.get(scene.market_view,""))
	if scene.market_view=="inventory" and str(scene.person.get("id",""))!="you":
		scene.section_detail.text="Предметы и стоимость коллекции игрока"
	scene.section_count.text=""
	if not scene.embedded:
		scene.section_title.tooltip_text=scene.section_detail.text
		scene.section_title.mouse_filter=Control.MOUSE_FILTER_PASS
		scene.section_detail.hide()

func _remember() -> void:
	_store_view()
	if not scene.embedded: return
	var memory: Dictionary=scene.view_memory[scene.market_view].duplicate()
	memory["views"]=scene.view_memory
	memory["case_catalog"]=scene.get_meta("skin_case_catalog_state",{})
	scene.ui.set_meta("skin_market_view_state",memory)

# Views only retain controls and scroll offsets, never prices, owners or actions.
func _store_view() -> void:
	scene.view_memory[scene.market_view]={
		"rows":scene.rows_mode,"expanded":scene.filter_switch.button_pressed,"view":scene.market_view,
		"selected":scene.selected_id,"page":scene.page_index,"query":scene.query.text,"sort":scene.sort_picker.selected,
		"category":scene.category_picker.selected,"affordable":scene.affordable_picker.button_pressed,
		"rarity":scene.rarity_picker.selected,"min_price":roundi(scene.price_min.value),"max_price":roundi(scene.price_max.value),
		"in_stock":scene.stock_picker.button_pressed,"favorites_only":scene.favorite_picker.button_pressed,
		"scroll":scene.catalogue_scroll.scroll_vertical
	}

func _restore_view(memory: Dictionary) -> void:
	scene._sync_inventory_filter()
	if scene.embedded: scene.rows_mode=bool(memory.get("rows",false))
	scene.selected_id=str(memory.get("selected",""))
	scene.page_index=maxi(0,int(memory.get("page",0)))
	scene.owner_page=0
	scene.query.set_block_signals(true)
	scene.query.text=str(memory.get("query",""))
	scene.query.set_block_signals(false)
	scene.sort_picker.select(clampi(int(memory.get("sort",3 if scene.embedded else 0)),0,3))
	scene.category_picker.select(clampi(int(memory.get("category",0)),0,scene.category_picker.item_count-1))
	scene.rarity_picker.select(clampi(int(memory.get("rarity",0)),0,scene.rarity_options.size()-1))
	scene.price_min.set_value_no_signal(int(memory.get("min_price",0)))
	scene.price_max.set_value_no_signal(int(memory.get("max_price",0)))
	scene.stock_picker.set_pressed_no_signal(bool(memory.get("in_stock",false)))
	scene.favorite_picker.set_pressed_no_signal(bool(memory.get("favorites_only",false)))
	scene.affordable_picker.set_pressed_no_signal(bool(memory.get("affordable",false)))
	scene.filter_switch.set_pressed_no_signal(bool(memory.get("expanded",false)))
	scene.catalogue_scroll.scroll_vertical=0
	(scene.inspector.get_parent() as ScrollContainer).scroll_vertical=0
