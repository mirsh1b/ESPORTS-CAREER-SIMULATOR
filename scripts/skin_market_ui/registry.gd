extends RefCounted

const State = preload("res://scripts/skin_market_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _registry_matches(id: String,needle: String) -> bool:
	if needle.is_empty() or str(State.Market.item(id).get("name","")).to_lower().contains(needle): return true
	var record: Dictionary=scene.owned_index.get(id,{})
	for owner in record.get("owners",[]):
		if str(owner.get("name","")).to_lower().contains(needle): return true
	return false

func _registry_stat(parent: Container,title: String,value: String,tint: Color) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x=113
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = scene._surface(State.PANEL,State.EDGE,5,5)
	style.border_width_left=3
	style.border_color=tint.darkened(0.56)
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	var column: BoxContainer=HBoxContainer.new() if scene.wide_layout else VBoxContainer.new()
	column.add_theme_constant_override("separation",10 if scene.wide_layout else 1)
	panel.add_child(column)
	var caption: Label = scene._label(title,14 if scene.wide_layout else 11,State.MUTED)
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_child(caption)
	column.add_child(scene._label(value,19,tint))

func _add_registry_overview() -> void:
	var all_owners := {}
	var copies := 0
	var lots := 0
	for entry in scene.owned_index.values():
		var owners: Array=entry["owners"]
		copies+=owners.size()
		lots+=State._registry_lots(entry)
		for owner in owners: all_owners[str(owner["id"])]=true
	var metrics := HFlowContainer.new()
	metrics.name="SkinOwnedOverview"
	metrics.add_theme_constant_override("h_separation",6)
	metrics.add_theme_constant_override("v_separation",6)
	scene.list.add_child(metrics)
	_registry_stat(metrics,"ВИДОВ СКИНОВ",str(scene.owned_index.size()),State.REGISTRY_ACCENT)
	_registry_stat(metrics,"В КОЛЛЕКЦИЯХ",str(copies),State.INK)
	_registry_stat(metrics,"ВЛАДЕЛЬЦЕВ",str(all_owners.size()),State.INK)
	_registry_stat(metrics,"В ПРОДАЖЕ",str(lots),State.ACCENT)
	var note: Label = scene._label("Открытые коллекции и текущий аккаунт · один лот не увеличивает число экземпляров.",14,State.MUTED)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	scene.list.add_child(note)

func _browse_registry(id: String) -> void:
	if not scene.embedded or State.Market.item(id).is_empty(): return
	_open_catalogue_item("owned",id)

func _open_catalogue_item(mode: String,id: String) -> void:
	scene._store_view()
	scene.market_view=mode
	scene._restore_view({"selected":id,"query":str(State.Market.item(id).get("name",id))})
	scene._feedback("")
	scene.refresh()
	if scene.embedded and scene.selected_id==id: scene.store.show_item()

func _show_registry_item() -> void:
	var id := scene.selected_id
	var record: Dictionary=scene.owned_index.get(id,{})
	if record.is_empty():
		scene.inspector.add_child(scene._label("Предмет больше не доступен в реестре",14,State.MUTED))
		return
	var item := State.Market.item(id)
	scene._inspection_header(id,item,"")
	var estimate: Label = scene._label("Оценка: ≈ "+scene._cash(State.Market.price(scene.ui.career,id)),18,State.REGISTRY_ACCENT)
	scene.inspector.add_child(estimate)
	var owners: Array=record["owners"].duplicate()
	var totals := HFlowContainer.new()
	totals.add_theme_constant_override("h_separation",6)
	totals.add_theme_constant_override("v_separation",6)
	scene.inspector.add_child(totals)
	_registry_stat(totals,"ЭКЗЕМПЛЯРОВ",str(owners.size()+int(record["stock"])),State.INK)
	_registry_stat(totals,"ЛОТОВ",str(State._registry_lots(record)),State.ACCENT)
	if int(record["stock"])>0:
		var stock_note: Label = scene._label("На площадке без владельца: %d"%int(record["stock"]),15 if scene.wide_layout else 12,State.MUTED)
		stock_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		scene.inspector.add_child(stock_note)
	scene.inspector.add_child(HSeparator.new())
	scene.inspector.add_child(scene._label("Владельцы · %d"%owners.size(),17,State.INK))
	var owner_query := scene.query.text.strip_edges().to_lower()
	var prioritize_owner := not owner_query.is_empty() and not str(item.get("name",id)).to_lower().contains(owner_query)
	owners.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if prioritize_owner:
			var am := str(a["name"]).to_lower().contains(owner_query)
			var bm := str(b["name"]).to_lower().contains(owner_query)
			if am!=bm: return am
		if int(a["ask"])>0 and int(b["ask"])<=0: return true
		if int(a["ask"])<=0 and int(b["ask"])>0: return false
		if bool(a["self"])!=bool(b["self"]): return bool(a["self"])
		if bool(a["archived"])!=bool(b["archived"]): return not bool(a["archived"])
		var an := str(a["name"]).to_lower()
		var bn := str(b["name"]).to_lower()
		return str(a["id"])<str(b["id"]) if an==bn else an<bn)
	if owners.is_empty():
		var empty: Label = scene._label("В открытых коллекциях владельцев нет.",15 if scene.wide_layout else 12,State.MUTED)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		scene.inspector.add_child(empty)
	var pages := maxi(1,ceili(float(owners.size())/State.OWNER_PAGE_SIZE))
	scene.owner_page=clampi(scene.owner_page,0,pages-1)
	if pages>1:
		var nav := HBoxContainer.new()
		scene.inspector.add_child(nav)
		var previous := Button.new()
		previous.text="‹"
		previous.tooltip_text="Предыдущие владельцы"
		previous.custom_minimum_size=Vector2(50,36) if scene.wide_layout else Vector2(34,30)
		previous.disabled=scene.owner_page==0
		previous.pressed.connect(scene._step_owner_page.bind(-1))
		nav.add_child(previous)
		var indicator: Label = scene._label("%d–%d / %d"%[scene.owner_page*State.OWNER_PAGE_SIZE+1,mini((scene.owner_page+1)*State.OWNER_PAGE_SIZE,owners.size()),owners.size()],15 if scene.wide_layout else 12,State.MUTED)
		indicator.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		indicator.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		indicator.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		nav.add_child(indicator)
		var next := Button.new()
		next.text="›"
		next.tooltip_text="Следующие владельцы"
		next.custom_minimum_size=previous.custom_minimum_size
		next.disabled=scene.owner_page>=pages-1
		next.pressed.connect(scene._step_owner_page.bind(1))
		nav.add_child(next)
	for owner in owners.slice(scene.owner_page*State.OWNER_PAGE_SIZE,(scene.owner_page+1)*State.OWNER_PAGE_SIZE):
		_add_registry_owner(owner)
	var offers := int(record["stock"])+int(record["npc_listed"])
	var browse := Button.new()
	browse.name="SkinOwnedGoToMarket"
	browse.text="На торговую площадку · %d"%offers if offers>0 else "Нет доступных предложений"
	browse.custom_minimum_size.y=38
	browse.disabled=offers<=0
	scene._style_market_action(browse,offers>0,7,7)
	browse.pressed.connect(scene._open_catalogue_item.bind("market",id))
	scene.inspector_footer.add_child(browse)
	if int(record["own_listed"])>0:
		var my_lot := Button.new()
		my_lot.text="Мой выставленный лот"
		my_lot.pressed.connect(scene._view.bind("my_listings"))
		scene.inspector_footer.add_child(my_lot)

func _step_owner_page(direction: int) -> void:
	scene.owner_page=maxi(0,scene.owner_page+direction)
	scene._show_item([])

func _add_registry_owner(owner: Dictionary) -> void:
	var ask := int(owner.get("ask",0))
	var personal := bool(owner.get("self",false))
	var legacy := not bool(owner.get("earned",false))
	var archived := bool(owner.get("archived",false))
	var tint := State.ACCENT if ask>0 else (Color("#d5aa73") if legacy else State.REGISTRY_ACCENT)
	var panel := PanelContainer.new()
	var style: StyleBoxFlat = scene._surface(State.PANEL,State.EDGE,6,4)
	style.border_width_left=3
	style.border_color=tint.darkened(0.52)
	panel.add_theme_stylebox_override("panel",style)
	scene.inspector.add_child(panel)
	var column: BoxContainer=HBoxContainer.new() if scene.wide_layout else VBoxContainer.new()
	column.add_theme_constant_override("separation",10 if scene.wide_layout else 3)
	panel.add_child(column)
	var nickname := str(owner["name"])
	var button: Button=scene.ui._profile_button(str(owner["id"]),nickname,32,104,"FACEIT")
	button.custom_minimum_size.y=36
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",State.SharedUI.TextReadability.CONTROL_TEXT)
	column.add_child(button)
	var status: String = "На продаже · "+scene._cash(ask) if ask>0 else ("Старый предмет · не для торговли" if legacy else ("Архивная коллекция" if archived else "В личной коллекции"))
	if personal: status="Мой скин · "+status
	var caption: Label = scene._label(status,15 if scene.wide_layout else 12,tint)
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if scene.wide_layout:
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	column.add_child(caption)

func _market_row(tile: Button,id: String,item: Dictionary,price: int,tint: Color) -> void:
	for state in ["normal","hover"]:
		var skin := tile.get_theme_stylebox(state) as StyleBoxFlat
		skin.border_width_top=1
		skin.border_width_left=4
		skin.set_corner_radius_all(6)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",14)
	tile.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left=14
	line.offset_right=-49 if scene.owns() else -14
	line.offset_top=4
	line.offset_bottom=-4
	var art := TextureRect.new()
	art.custom_minimum_size.x=96 if scene.wide_layout else 64
	scene._show_art(art,id)
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	line.add_child(art)
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	line.add_child(info)
	var heading: Label = scene._label(str(item.get("name",id)),16,State.INK)
	heading.add_theme_font_override("font",State.HEADING_FONT)
	var sub: Label = scene._label(scene._rarity(str(item.get("rarity","")))+"   ·   "+scene._wear(str(item.get("wear",""))),14,tint.lightened(0.25))
	for text in [heading,sub]:
		text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(text)
	if scene.market_view!="inventory" and not scene.compact_layout:
		var record: Dictionary=scene.owned_index.get(id,{})
		var amount := State._registry_lots(record) if scene.market_view=="owned" else int(record.get("stock",0))+int(record.get("npc_listed",0))
		if scene.market_view=="my_listings": amount=1
		var count: Label = scene._label("Лотов   %d"%amount,15,State.MUTED)
		count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		line.add_child(count)
	var estimate := scene.market_view=="owned" or scene.market_view=="market" and int(scene.owned_index.get(id,{}).get("stock",0))==0
	var value: Label = scene._label(scene._tile_price(id,price,estimate),18,State.MONEY)
	value.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x=86
	line.add_child(value)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in line.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	State.SharedUI.fit_anchored_button(tile,line,Vector2(0,8))

func _empty_catalogue(no_supply: bool,invalid_range: bool) -> void:
	var panel: PanelContainer = scene._panel(scene.list,State.PANEL,State.EDGE,16 if scene.wide_layout else 10)
	scene.list.size_flags_vertical=Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",36)
	panel.add_child(row)
	if scene.wide_layout:
		var art := TextureRect.new()
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if no_supply and not invalid_range and ResourceLoader.exists(State.CasePanel.ART_PATH):
			art.texture=load(State.CasePanel.ART_PATH) as Texture2D
			art.custom_minimum_size=Vector2(clampf(scene.layout_width*0.34,230,640),150)
			art.tooltip_text="Кейсы в игре. Это не выставленные на продажу лоты."
		else:
			art.texture=State.InventoryArt.icon("search",44)
			art.self_modulate=State.MUTED
			art.custom_minimum_size=Vector2(100,94)
		row.add_child(art)
	var box := VBoxContainer.new()
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",14)
	row.add_child(box)
	var title := "Ничего не найдено"
	var reason := "Измени запрос или сбрось фильтры, чтобы увидеть все предметы."
	if invalid_range:
		title="Проверь диапазон цен"
		reason="Минимальная цена выше максимальной. Укажи 0 в верхней границе, чтобы снять ограничение."
	elif no_supply:
		title="Пока нет лотов для покупки"
		reason="Здесь появятся предметы, когда игроки выставят их на продажу. Пополнить инвентарь можно через дропы CYBERSHOKE и игровые кейсы."
		if scene.market_view=="inventory":
			title="Инвентарь пуст"
			reason="Здесь появятся предметы из покупок, кейсов и дропов CYBERSHOKE."
		elif scene.market_view=="owned":
			title="Публичных коллекций пока нет"
			reason="Когда появятся предметы, здесь можно будет посмотреть их владельцев и предложения."

	for text in [scene._label(title,23 if scene.wide_layout else 20,State.INK),scene._label(reason,16 if scene.wide_layout else 15,State.MUTED)]:
		text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		box.add_child(text)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",10)
	box.add_child(actions)
	if invalid_range or not no_supply:
		_empty_action(actions,"Сбросить фильтры",scene._reset_filters)
	elif scene.embedded or scene.owns():
		_empty_action(actions,"Перейти к кейсам",scene._view.bind("cases"))
		if scene.market_view=="market":
			_empty_action(actions,"Мой инвентарь",scene._view.bind("inventory"))
			if scene.embedded: _empty_action(actions,"Коллекции",scene._view.bind("owned"))
		else: _empty_action(actions,"На рынок",scene._view.bind("market"))

func _empty_action(parent: Container,caption: String,callback: Callable) -> void:
	var button := Button.new()
	button.text=caption
	button.custom_minimum_size.y=37
	button.add_theme_font_size_override("font_size",State.SharedUI.TextReadability.CONTROL_TEXT)
	scene._style_market_action(button,parent.get_child_count()==0,3,12)
	button.pressed.connect(callback)
	parent.add_child(button)
