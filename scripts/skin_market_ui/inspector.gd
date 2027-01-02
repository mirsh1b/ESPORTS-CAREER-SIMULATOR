extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")

const State = preload("res://scripts/skin_market_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _select_item(id: String,ids: Array) -> void:
	if scene.selected_id!=id: scene.owner_page=0
	scene.selected_id=id
	(scene.inspector.get_parent() as ScrollContainer).scroll_vertical=0
	# Selecting a skin only updates two small UI regions, not the whole catalogue.
	if is_instance_valid(scene.page_grid):
		for tile in scene.page_grid.get_children():
			if tile is Button:
				scene._mark_selected(tile,tile.name=="SkinTile_"+id)
	_show_item(ids)
	if scene.embedded: scene.store.show_item()
	scene._remember()

func _show_art(target: TextureRect,id: String,has_star: bool=false) -> void:
	target.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	target.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	target.mouse_filter=Control.MOUSE_FILTER_IGNORE
	target.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	target.texture=_skin_texture(id)
	if target.texture!=null: return
	var badge := State.InventoryArt.new(State.Market.item(id),has_star)
	target.add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _inspection_header(id: String,row: Dictionary,source: String) -> void:
	var tint := Color(str(row.get("color","#8994a1")))
	if scene.embedded:
		scene.store.item_header(id,row,source)
		return
	var heading: Label = scene._label(str(row.get("name",id)),21 if scene.wide_layout else 18,State.INK)
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	scene.inspector.add_child(heading)
	var stage := PanelContainer.new()
	stage.name="SkinMarketInspectionStage"
	stage.clip_contents=true
	var backdrop: StyleBoxFlat = scene._surface(Color("#0c1723").lerp(tint,0.09),tint,6,0)
	backdrop.set_border_width_all(0)
	backdrop.border_width_bottom=3
	backdrop.content_margin_bottom=3
	stage.add_theme_stylebox_override("panel",backdrop)
	scene.inspector.add_child(stage)
	var image := TextureRect.new()
	image.custom_minimum_size.y=(104 if scene.market_view=="owned" else 128) if scene.wide_layout else 88
	_show_art(image,id)
	if image.texture==null: stage.tooltip_text="Изображение недоступно. Цвет карточки показывает редкость."
	stage.add_child(image)
	var detail: Label = scene._label(scene._rarity(str(row.get("rarity","")))+"   ·   "+scene._wear(str(row.get("wear",""))),16 if scene.wide_layout else 13,tint.lightened(0.38))
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	scene.inspector.add_child(detail)
	if not source.is_empty():
		var origin: Label = scene._label(source,15 if scene.wide_layout else 13,State.MUTED)
		origin.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		scene.inspector.add_child(origin)

# The installed catalogue is immutable. Index it once rather than probing
# three files on disk for every missing item on every catalogue rebuild.
const SKINS:="res://assets/skins/"
static var _texture_paths: Dictionary={}

static func _skin_path(id: String) -> String:
	if _texture_paths.is_empty():
		var files:=ResourceLoader.list_directory(SKINS)
		for extension in ["png","jpg","webp"]:
			for file in files:
				if file.get_extension()==extension and not _texture_paths.has(file.get_basename()):
					_texture_paths[file.get_basename()]=SKINS+file
	return _texture_paths.get(id,"")

func _skin_texture(id: String) -> Texture2D:
	if not scene.art_cache.has(id):
		var path:=_skin_path(id)
		if path.is_empty(): return null
		scene.art_cache[id]=preload("res://scripts/career_ui/site_art_warmup.gd").skin_texture(scene.ui,path)
	return scene.art_cache[id]

func _show_item(ids: Array) -> void:
	for target in [scene.inspector,scene.inspector_footer]:
		for child in target.get_children():
			target.remove_child(child)
			child.queue_free()
	if scene.selected_id.is_empty():
		scene.inspector.add_child(scene._label("Выбери предмет",16,State.MUTED))
		return
	if scene.market_view=="owned":
		scene._show_registry_item()
		return
	var id := scene.selected_id
	var row := State.Market.item(id)
	var source := ""
	var stock := 0 if scene.market_view=="peer" else State.Market.stock(scene.ui.career,id)
	if scene.market_view=="inventory":
		source="В твоём инвентаре" if scene.owns() else "Владелец: "+str(scene.person.get("name","—"))
		if scene.owns() and not State.Peer.player_listing(scene.ui.career,id).is_empty(): source+="   ·   Выставлен на продажу"
	elif scene.market_view=="market":
		var peers := int(scene.owned_index.get(id,{}).get("npc_listed",0))
		source="На площадке: %d    ·    Лоты игроков: %d"%[stock,peers]
		if ids.has(id): source+="    ·    В инвентаре"
	_inspection_header(id,row,source)
	var price := State.Market.price(scene.ui.career,id)
	var cost_caption := "Цена площадки" if scene.market_view=="market" and stock>0 else "Оценка"
	var samples := State.History.quotes(scene.ui.career,id)
	if scene.embedded:
		scene.store.price_history(price,cost_caption,samples)
	else:
		var price_row := HBoxContainer.new()
		scene.inspector.add_child(price_row)
		var cost: Label = scene._label(cost_caption,16 if scene.wide_layout else 13,State.MUTED)
		cost.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		cost.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cost.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		price_row.add_child(cost)
		price_row.add_child(scene._label(scene._cash(price),23 if scene.wide_layout else 19,State.MONEY))
		scene.inspector.add_child(HSeparator.new())
		scene.inspector.add_child(scene._label("История цены · 30 дней",17 if scene.wide_layout else 14,State.INK))
		if samples.size()>=2:
			var first := int(samples[0][1])
			var last := int(samples[-1][1])
			var change := (float(last)-first)/maxf(1.0,float(first))*100.0
			scene.inspector.add_child(scene._label("%s → %s · %+.1f%%"%[scene._cash(first),scene._cash(last),change],15,State.MONEY if change>=0 else Color("#f08484")))
			var chart := State.PriceChart.new()
			chart.name="SkinMarketPriceChart"
			chart.setup(samples)
			chart.custom_minimum_size.y=91 if scene.wide_layout else 82
			scene.inspector.add_child(chart)
		else:
			var note: Label = scene._label("Для графика нужны цены за два игровых дня.",14,State.MUTED)
			note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			scene.inspector.add_child(note)
	if scene.embedded and scene.market_view=="my_listings":
		scene.store.my_lot(id)
		return
	if scene.embedded and scene.market_view=="peer":
		scene.store.offers(id,ids,0)
		return
	if scene.owns():
		var action := Button.new()
		action.name="SkinMarketTradeAction"
		action.text="Купить · "+scene._cash(price) if scene.market_view=="market" else "Продать · "+scene._cash(State.Market.sell_price(id,scene.ui.career))
		if scene.market_view=="market" and stock==0: action.text="У площадки нет в наличии"
		action.custom_minimum_size.y=40 if scene.wide_layout else 36
		scene._style_market_action(action,true,3,7)
		action.add_theme_stylebox_override("normal",scene._surface(State.MONEY,State.MONEY,6,6))
		action.add_theme_stylebox_override("hover",scene._surface(State.MONEY.lightened(0.13),State.MONEY,6,6))
		action.add_theme_font_size_override("font_size",State.SharedUI.TextReadability.CONTROL_TEXT)
		for state in ["font_color","font_hover_color","font_focus_color"]:
			action.add_theme_color_override(state,Color("#0d2b24"))
		action.disabled=scene.market_view=="market" and (ids.has(id) or ids.size()>=State.Market.MAX_ITEMS or State.Market.wallet(scene.ui.career)<price or stock<=0)
		if scene.market_view=="inventory" and (not State.Catalog.is_marketable(id) or not State.Supply.has(scene.ui.career.get("skin_market",{}),State.SupplyCases.account_uid(scene.ui.career),id)):
			action.disabled=true
			action.tooltip_text="Предмет остаётся в коллекции. Продажа недоступна."
		action.pressed.connect(scene._confirm.bind(id))
		if scene.embedded:
			scene.store.style(action,scene.store.box(State.ACCENT,Color.TRANSPARENT,12,12),Color("#14220c"))
			action.add_theme_font_override("font",scene.store.BOLD)
			action.custom_minimum_size.y=50
		scene.inspector_footer.add_child(action)
		if scene.market_view=="inventory":
			var sale_note := "Мгновенная продажа · комиссия 5%" if not action.disabled else action.tooltip_text
			var sale_detail: Label = scene._label(sale_note,14 if scene.wide_layout else 12,State.MUTED)
			sale_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			scene.inspector_footer.add_child(sale_detail)
			if bool(row.get("archived",false)):
				var archived_note: Label = scene._label(scene._rarity(str(row.get("rarity","")))+" предмет. Выставить лот нельзя.",14,State.MUTED)
				archived_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				scene.inspector_footer.add_child(archived_note)
				return
			var lot := State.Peer.player_listing(scene.ui.career,id)
			var listing_button := Button.new()
			listing_button.name="SkinMarketListAction"
			listing_button.text="Выставить на продажу" if lot.is_empty() else "Снять лот · "+scene._cash(int(lot["price"]))
			listing_button.custom_minimum_size.y=36 if scene.wide_layout else 34
			scene._style_market_action(listing_button,false,3,7)
			listing_button.disabled=not State.Supply.has(scene.ui.career.get("skin_market",{}),State.SupplyCases.account_uid(scene.ui.career),id)
			if listing_button.disabled: listing_button.tooltip_text="Можно продавать только скины из кейсов и дропов."
			if State.AccountCases.account_uid(scene.ui.career)!="faceit_you_main":
				listing_button.disabled=true
				listing_button.tooltip_text="Лоты игроков доступны на основном аккаунте."
			if lot.is_empty(): listing_button.pressed.connect(scene._open_listing.bind(id))
			else: listing_button.pressed.connect(scene._cancel_listing.bind(id))
			scene.inspector_footer.add_child(listing_button)
		elif action.disabled and not scene.embedded:
			var reason: String = "Не хватает "+scene._cash(maxi(0,price-State.Market.wallet(scene.ui.career)))
			if ids.has(id): reason="Уже в коллекции"
			elif ids.size()>=State.Market.MAX_ITEMS: reason="Инвентарь заполнен"
			elif stock==0: reason="Сравни цены игроков" if scene.current_offers.has(id) else "Нет активных предложений"
			State.SharedUI.set_button_hint(action,reason)
			scene.inspector_footer.add_child(scene._label(reason,14,State.MUTED))
	if scene.market_view=="market":
		if scene.embedded:
			scene.store.offers(id,ids,stock)
			return
		var record: Dictionary=scene.owned_index.get(id,{})
		if scene.embedded and not record.is_empty():
			var owners_button := Button.new()
			owners_button.name="SkinMarketViewOwners"
			owners_button.text="Владельцы · %d"%record["owners"].size()
			owners_button.custom_minimum_size.y=35 if scene.wide_layout else 32
			owners_button.icon=State.InventoryArt.icon("owned")
			owners_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
			scene._style_market_action(owners_button,false,3,7)
			owners_button.pressed.connect(scene._browse_registry.bind(id))
			scene.inspector_footer.add_child(owners_button)
		scene.inspector.add_child(HSeparator.new())
		var offers: Array = scene.current_offers.get(id,[])
		if not offers.is_empty():
			var browse := Button.new()
			browse.name="SkinMarketBrowseOffers"
			browse.text="Лоты от "+scene._cash(int(offers[0]["ask"]))
			scene._style_market_action(browse,stock==0,6,6)
			browse.disabled=not scene.owns() or State.AccountCases.account_uid(scene.ui.career)!="faceit_you_main"
			if browse.disabled: browse.tooltip_text="Торг доступен с основного аккаунта."
			browse.pressed.connect(scene._browse_offers.bind(id))
			scene.inspector_footer.add_child(browse)
		scene.inspector.add_child(scene._label("Предложения от игроков · %d"%offers.size(),16,State.INK))
		for q in offers.slice(0,3):
			var offer := HBoxContainer.new()
			scene.inspector.add_child(offer)
			var seller: Label = scene._label(str(q["name"]),16 if scene.wide_layout else 13,State.INK)
			seller.mouse_filter=Control.MOUSE_FILTER_PASS
			seller.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			seller.tooltip_text=seller.text
			seller.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			seller.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			offer.add_child(seller)
			var asking: Label = scene._label(scene._cash(int(q["ask"])),17 if scene.wide_layout else 13,State.MONEY)
			asking.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			offer.add_child(asking)
		if offers.is_empty(): scene.inspector.add_child(scene._label("Нет активных лотов",15 if scene.wide_layout else 12,State.MUTED))

func _confirm(id: String) -> void:
	if not scene._cases_allowed(): return
	scene.pending_uid=State.AccountCases.account_uid(scene.ui.career)
	scene.ui._pause_clock(false)
	scene.pending_peer={}
	scene.pending = id
	scene.pending_mode=scene.market_view
	scene.pending_amount=State.Market.price(scene.ui.career,id) if scene.pending_mode=="market" else State.Market.sell_price(id,scene.ui.career)
	var row := State.Market.item(id)
	var caption := "Купить %s за %s?" if scene.market_view=="market" else "Продать %s за %s?\nКомиссия 5%% учтена."
	scene.confirm.dialog_text=caption%[row["name"],scene._cash(scene.pending_amount)]
	DecisionUI.ask(scene.confirm,"SKIN MARKET",DecisionUI.LIME,"Купить" if scene.market_view=="market" else "Продать")

func _trade() -> void:
	if not scene.pending_peer.is_empty():
		scene._settle_peer()
		return
	if scene.pending_uid!=State.AccountCases.account_uid(scene.ui.career):
		scene.pending=""
		return
	if not scene.owns() or scene.pending.is_empty() or scene.ui.match_busy or scene.ui.activity_busy or scene.ui.room_open or scene.ui.planner_running: return
	if scene.market_view!=scene.pending_mode or scene.pending_amount!=(State.Market.price(scene.ui.career,scene.pending) if scene.pending_mode=="market" else State.Market.sell_price(scene.pending,scene.ui.career)):
		scene.pending=""
		scene._feedback("Цена изменилась. Подтверди новую цену.")
		scene.refresh()
		return
	var market := State.Market.state(scene.ui.career)
	State.AccountCases.account_inventory(scene.ui.career)
	var previous := {"account_items":market.get("account_items",{}).duplicate(true),"earned_skin_owners":market.get("earned_skin_owners",{}).duplicate(true)}
	for key in ["own","stock","flow","recent","player_history","player_listings"]:
		previous[key] = market[key].duplicate(true)
	for key in ["treasury","volume","transactions"]:
		previous[key] = market[key]
	var cash := State.Market.wallet(scene.ui.career)
	var ok := State.Market.buy(scene.ui.career,scene.pending) if scene.market_view=="market" else State.Market.sell(scene.ui.career,scene.pending)
	scene.pending = ""
	if ok and not scene.ui.get_node("/root/SaveManager").stage_career(scene.ui.career):
		for key in previous: market[key] = previous[key]
		scene.ui.career["pro_career"]["balance"] = cash
		ok = false
	scene._feedback("Операция выполнена." if ok else "Операция не выполнена или сохранение недоступно.")
	if ok and is_instance_valid(scene.ui.browser_shell): scene.ui.browser_shell.refresh_status()
	scene.refresh()

func _page(count: int) -> void:
	var pages := maxi(1,ceili(float(count)/State.PAGE_SIZE))
	scene.page_index=clampi(scene.page_index,0,pages-1)
	scene.page_label.text="%d–%d из %d  ·  %d / %d"%[scene.page_index*State.PAGE_SIZE+1 if count>0 else 0,mini((scene.page_index+1)*State.PAGE_SIZE,count),count,scene.page_index+1,pages]
	scene.section_count.text="Всего: %d"%count if scene.market_view!="cases" else ""
	scene.paging_bar.visible=pages>1
	if scene.page_picker.item_count!=pages:
		scene.page_picker.clear()
		for i in range(pages): scene.page_picker.add_item("№ %d"%(i+1))
	scene.page_picker.select(scene.page_index)
	scene.prev_button.disabled=scene.page_index==0
	scene.next_button.disabled=scene.page_index+1>=pages
