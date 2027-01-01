extends "res://scripts/skin_case_ui/catalog.gd"


const DUPLICATE_NOTICE := "Дубликат автоматически продаётся за 95% оценки, минимум за $1. Результат случайный, прибыль не гарантирована."

var standalone := false
var shelf: RefCounted
var result_panel: PanelContainer
var average_value: Label
var loss_value: Label
var available_value: Label
var npc_value: Label
var odds_badges: Array[PanelContainer]=[]

func loc(ru: String,_en: String) -> String:
	return ru

func setup(ui: Control,page: Control) -> void:
	host=ui
	page_ui=page
	name="SkinCasesPanel"
	add_theme_constant_override("separation",16 if standalone else 7)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var top := HFlowContainer.new()
	top.name="SkinCaseNavigation"
	top.add_theme_constant_override("h_separation",6)
	top.add_theme_constant_override("v_separation",4)
	add_child(top)
	opening_tab=_section_button(top,"SkinCaseJumpTop","Открытие",-1)
	contents_tab=_section_button(top,"SkinCaseContents","Состав кейса",1)
	all_tab=_section_button(top,"SkinCaseJumpCatalog","Все предметы",0)
	var notice := _label("Цена выше средней стоимости приза.",14,MUTED)
	notice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	notice.custom_minimum_size.x=238
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(notice)
	picker=OptionButton.new()
	picker.name="SkinCasePicker"
	for i in (Cases.LABELS.size() if standalone else Cases.CLASSIC_COUNT): picker.add_item(Cases.LABELS[i])
	picker.item_selected.connect(_select)
	add_child(picker)
	picker.hide()
	if standalone:
		top.hide()
	elif page_ui.embedded:
		shelf=preload("res://scripts/skin_case_ui/shelf.gd").new(self,top)
	else:
		_build_cases()
	opening_area=VBoxContainer.new()
	opening_area.name="SkinCaseOpening"
	opening_area.add_theme_constant_override("separation",7)
	add_child(opening_area)
	var memory: Dictionary=page_ui.get_meta("skin_case_catalog_state",{})
	choice=clampi(int(memory.get("choice",0)),0,picker.item_count-1)
	picker.select(choice)
	if standalone:
		_build_rush_header()
	else:
		_build_market_header()
	if page_ui.embedded and not standalone:
		open_button.hide()
		triple_button.hide()
	reels_box=HBoxContainer.new()
	reels_box.add_theme_constant_override("separation",8)
	reels_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	opening_area.add_child(reels_box)
	reel=Control.new()
	reel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	reel.custom_minimum_size=Vector2(0,REEL_HEIGHT)
	reel.clip_contents=true
	reel.resized.connect(_center_last)
	reels_box.add_child(reel)
	var bg := ColorRect.new()
	bg.color=Color("#151a23")
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	reel.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip=HBoxContainer.new()
	strip.add_theme_constant_override("separation",8)
	reel.add_child(strip)
	_add_edge_fade(reel)
	reel_marker=_add_marker(reel,choice)
	extra_box=HBoxContainer.new()
	extra_box.add_theme_constant_override("separation",8)
	extra_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	extra_box.size_flags_stretch_ratio=2.0
	reels_box.add_child(extra_box)
	extra_box.hide()
	result_panel=PanelContainer.new()
	result_panel.add_theme_stylebox_override("panel",Look.box(CASE_BG,CASE_EDGE,12))
	opening_area.add_child(result_panel)
	var result_body := VBoxContainer.new()
	result_body.add_theme_constant_override("separation",6)
	result_panel.add_child(result_body)
	result_title=_label("Последнее открытие",15,CASE_ACTIVE)
	result_title.add_theme_font_override("font",HEADER_FONT)
	result_body.add_child(result_title)
	result_label=_label("",16)
	result_body.add_child(result_label)
	result_metrics=HFlowContainer.new()
	result_metrics.add_theme_constant_override("h_separation",7)
	result_metrics.add_theme_constant_override("v_separation",5)
	result_body.add_child(result_metrics)
	for caption in ["Потрачено","Получено","Разница"]:
		var metric := PanelContainer.new()
		metric.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		metric.custom_minimum_size.x=180
		metric.add_theme_stylebox_override("panel",page_ui._surface(Color("#101c29"),CASE_EDGE,5,6))
		result_metrics.add_child(metric)
		var stack := HBoxContainer.new()
		metric.add_child(stack)
		var label := _label(caption,14,MUTED)
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stack.add_child(label)
		var value := _label("—",18)
		value.autowrap_mode=TextServer.AUTOWRAP_OFF
		stack.add_child(value)
		result_values.append(value)
	result_metrics.hide()
	_build_catalog()
	item_dialog=AcceptDialog.new()
	item_dialog.name="SkinCaseItemDetails"
	item_dialog.title="Информация о предмете"
	item_dialog.ok_button_text="Закрыть"
	add_child(item_dialog)
	item_body=VBoxContainer.new()
	item_body.custom_minimum_size.x=390
	item_body.add_theme_constant_override("separation",8)
	item_dialog.add_child(item_body)
	catalog_page=maxi(0,int(memory.get("page",0)))
	catalog_search.set_block_signals(true)
	catalog_search.text=str(memory.get("query",""))
	catalog_search.set_block_signals(false)
	catalog_scope.select(clampi(int(memory.get("scope",0)),0,1))
	catalog_rarity.select(clampi(int(memory.get("rarity",0)),0,catalog_rarity.item_count-1))
	catalog_sort.select(clampi(int(memory.get("sort",0)),0,catalog_sort.item_count-1))
	catalog_weapon.select(clampi(int(memory.get("weapon",0)),0,catalog_weapon.item_count-1))
	confirmation=ConfirmationDialog.new()
	confirmation.title="Подтверждение открытия"
	confirmation.ok_button_text="Открыть"
	confirmation.cancel_button_text="Отмена"
	confirmation.confirmed.connect(_open)
	confirmation.canceled.connect(_cancel_confirmation)
	add_child(confirmation)
	batch=Cases.account_results(host.career).duplicate(true)
	last=batch[-1] if not batch.is_empty() else {}
	if batch.is_empty() and not last.is_empty(): batch=[last]
	if not batch.is_empty() and (not standalone or int(last.get("case",-1))==choice):
		_populate_tracks(false)
	elif standalone:
		reels_box.hide()
	else:
		_idle_reel()
	_update()
	_refresh_catalog()
	_show_last()
	_set_section(catalog_scope.selected if bool(memory.get("catalog_open",false)) else -1,false)

func _build_market_header() -> void:
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel",Look.box(CASE_BG,CASE_EDGE,14))
	opening_area.add_child(info_panel)
	info_panel.visible=not page_ui.embedded
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation",10)
	info_panel.add_child(info)
	var overview := HFlowContainer.new()
	overview.add_theme_constant_override("h_separation",15)
	overview.add_theme_constant_override("v_separation",4)
	info.add_child(overview)
	cost_label=_label("",16,INK)
	cost_label.custom_minimum_size.x=280
	cost_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	overview.add_child(cost_label)
	odds_label=_label("",15,MUTED)
	odds_label.custom_minimum_size.x=300
	odds_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	odds_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	overview.add_child(odds_label)
	_build_odds(info)
	info.add_child(_label(DUPLICATE_NOTICE,14,MUTED))
	_build_opening_controls(opening_area)

func _build_rush_header() -> void:
	var tint := Color(Cases.COLORS[choice])
	var hero := PanelContainer.new()
	hero.name="CaseRushHero"
	hero.add_theme_stylebox_override("panel",Look.box(Look.PANEL,Look.EDGE,0,14))
	opening_area.add_child(hero)
	Look.spotlight(hero,tint,true,.10)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation",24)
	hero.add_child(body)
	var art := CenterContainer.new()
	art.custom_minimum_size.x=344
	body.add_child(art)
	page_ui.case_cover(art,choice)
	var content := VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.alignment=BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation",13)
	body.add_child(content)
	var heading := HFlowContainer.new()
	heading.add_theme_constant_override("h_separation",24)
	heading.add_theme_constant_override("v_separation",8)
	content.add_child(heading)
	var name_label := _label(str(Cases.LABELS[choice]),36,INK)
	name_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	name_label.add_theme_font_override("font",Look.BOLD)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(name_label)
	available_value=_stat(heading,"Доступно сегодня",Look.FIRE)
	average_value=_stat(heading,"Средняя цена приза",ACCENT)
	loss_value=_stat(heading,"Шанс приза дешевле кейса",Color("#ffac98"))
	loss_value.tooltip_text="Шанс получить предмет дешевле стоимости открытия"
	npc_value=_stat(heading,"Открытия NPC",INK)
	_build_odds(content)
	_build_opening_controls(content)
	content.add_child(_label(DUPLICATE_NOTICE,15,MUTED))
	body.add_child(Control.new())
	hero.custom_minimum_size.y=236

func _stat(row: Container,caption: String,ink: Color) -> Label:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation",2)
	row.add_child(block)
	var label := _label(caption,15,MUTED)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	block.add_child(label)
	var number := _label("",22,ink)
	number.autowrap_mode=TextServer.AUTOWRAP_OFF
	number.add_theme_font_override("font",Look.BOLD)
	block.add_child(number)
	return number

func _section_button(parent: Container,id: String,caption: String,scope: int) -> Button:
	var button := Button.new()
	button.name=id
	button.text=caption
	button.custom_minimum_size=Vector2(133,35)
	button.add_theme_font_size_override("font_size",15)
	button.pressed.connect(_set_section.bind(scope))
	parent.add_child(button)
	return button

# The same selector and data back both catalog views. No second catalog is
# instantiated, and opening a catalog never touches the roll or the wallet.
func _set_section(scope: int,reset_scroll: bool=true) -> void:
	if busy: return
	var browsing := scope>=0
	opening_area.visible=not browsing
	catalog_panel.visible=browsing or standalone
	if browsing and catalog_scope.selected!=scope:
		catalog_scope.select(scope)
		catalog_page=0
		_refresh_catalog()
	if reset_scroll and is_instance_valid(page_ui.catalogue_scroll):
		page_ui.catalogue_scroll.scroll_vertical=0
	_sync_sections()
	_remember_catalog()
	if shelf: shelf.update()
	if browsing: _fit_catalog.call_deferred()

func _build_odds(parent: Container) -> void:
	var odds_row := HFlowContainer.new()
	odds_row.name="SkinCaseOdds"
	odds_row.add_theme_constant_override("h_separation",6)
	odds_row.add_theme_constant_override("v_separation",5)
	parent.add_child(odds_row)
	var metadata: Dictionary=page_ui._catalog_constants()
	var names: Array=metadata.get("CASE_TIER_LABELS",[])
	var colors: Array=metadata.get("RARITY_COLORS",[])
	for tier in range(Cases.ODDS[0].size()):
		# Older catalogs only have labels and colors on the item rows.
		var sample: Dictionary={}
		if tier>=names.size() or tier>=colors.size():
			var group := Cases.pool(choice,tier)
			if not group.is_empty(): sample=Market.item(str(group[0]))
		var grade := str(names[tier]) if tier<names.size() else str(sample.get("rarity","—"))
		var tint := Color(str(colors[tier]) if tier<colors.size() else str(sample.get("color","#9daec0")))
		var badge := PanelContainer.new()
		badge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		badge.custom_minimum_size.x=192
		var style := page_ui._surface(Color("#101b27").lerp(tint,0.09),tint,5,6) as StyleBoxFlat
		style.set_border_width_all(0)
		style.border_width_left=3
		style.content_margin_left=11
		badge.add_theme_stylebox_override("panel",style)
		odds_row.add_child(badge)
		odds_badges.append(badge)
		var line := HBoxContainer.new()
		badge.add_child(line)
		var caption := _label(grade,14,tint.lightened(0.35))
		caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption.custom_minimum_size.x=103
		line.add_child(caption)
		var value := _label("—",17,INK)
		value.autowrap_mode=TextServer.AUTOWRAP_OFF
		value.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		value.add_theme_font_override("font",HEADER_FONT)
		line.add_child(value)
		odds_values.append(value)

func _build_opening_controls(parent: Container) -> void:
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",16 if standalone else 8)
	actions.add_theme_constant_override("v_separation",4)
	parent.add_child(actions)
	open_button=Button.new()
	open_button.name="SkinCaseOpen"
	open_button.custom_minimum_size=Vector2(250,52)
	Look.action(open_button,true,true)
	open_button.add_theme_font_size_override("font_size",16)
	if standalone:
		open_button.icon=page_ui.store.icon("M14 2 3 14h7l-1 8 12-13h-8z",21,true)
		open_button.add_theme_constant_override("h_separation",9)
	open_button.pressed.connect(_confirm.bind(1))
	actions.add_child(open_button)
	triple_button=Button.new()
	triple_button.name="SkinCaseOpenTriple"
	triple_button.custom_minimum_size=Vector2(250,52)
	Look.action(triple_button,true)
	triple_button.add_theme_font_size_override("font_size",16)
	triple_button.pressed.connect(_confirm.bind(3))
	actions.add_child(triple_button)
	skip_button=Button.new()
	skip_button.text="Пропустить анимацию"
	Look.action(skip_button)
	skip_button.pressed.connect(_finish)
	actions.add_child(skip_button)
	opening_status=_label("",15,MUTED)
	opening_status.name="SkinCaseOpeningStatus"
	opening_status.custom_minimum_size.x=220
	opening_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	opening_status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	actions.add_child(opening_status)

func _center_last() -> void:
	if busy: return
	if is_instance_valid(winning_card): strip.position.x=_target()
	for track in extra_tracks:
		var lane: Control=track["reel"]
		var belt: HBoxContainer=track["strip"]
		var winner: Control=track["winner"]
		if is_instance_valid(winner): belt.position.x=lane.size.x*0.5-winner.position.x-winner.size.x*0.5

func _target() -> float:
	if not is_instance_valid(winning_card): return 0.0
	return reel.size.x*0.5-winning_card.position.x-winning_card.size.x*0.5

func _select(index: int) -> void:
	if busy or index<0 or index>=picker.item_count: return
	var changed := choice!=index
	choice=index
	picker.select(index)
	_update()
	if last.is_empty(): _idle_reel()
	catalog_page=0
	_refresh_catalog()
	if changed and catalog_panel.visible and Motion.enabled(host): Motion.reveal(catalog_grid,0.12,0.86)

func _update() -> void:
	var s: Dictionary=host.career.get("skin_market",{})
	var price := Cases.price(s,choice)
	if standalone:
		available_value.text="%d из %d"%[Cases.remaining(host.career),Cases.MAX_DAILY]
		average_value.text=page_ui._cash(roundi(Cases.expected_value(s,choice)))
		loss_value.text=("%.1f%%"%(Cases.loss_probability(s,choice)*100.0)).replace(".",",")
		npc_value.text=str(int(s.get("case_npc",0)))
	else:
		cost_label.text="Цена открытия  %s     ·     Доступно сегодня  %d из %d     ·     Открытия NPC  %d"%[page_ui._cash(price),Cases.remaining(host.career),Cases.MAX_DAILY,int(s.get("case_npc",0))]
	open_button.text="Открыть ×1 · "+str(page_ui._cash(price))
	open_button.tooltip_text=open_button.text
	triple_button.text="Открыть ×3 · "+str(page_ui._cash(price*3))
	var odds: Array=Cases.ODDS[choice]
	for tier in range(odds_values.size()):
		odds_values[tier].text=("%.2f%%"%(float(odds[tier])/100.0)).replace(".",",")
		odds_badges[tier].visible=int(odds[tier])>0
	if not standalone:
		odds_label.text=("Средняя цена приза  %s     ·     Шанс получить предмет дешевле кейса  %.1f%%"%[page_ui._cash(roundi(Cases.expected_value(s,choice))),Cases.loss_probability(s,choice)*100.0]).replace(".",",")
	for i in range(case_cards.size()):
		case_prices[i].text=page_ui._cash(Cases.price(s,i))
		var total := 0
		for tier in range(5): total+=Cases.pool(i,tier).size()
		case_details[i].text="%d предметов%s"%[total," · Выбран" if i==choice else ""]
		case_cards[i].tooltip_text="%s · %s · %s"%[Cases.LABELS[i],case_prices[i].text,case_details[i].text]
		case_cards[i].accessibility_name=case_cards[i].tooltip_text
		case_cards[i].disabled=busy
		var tint := Color(Cases.COLORS[i])
		var skin := SharedUI.surface(CASE_BG.lerp(tint,0.15 if i==choice else 0.035),tint if i==choice else CASE_EDGE,8)
		skin.border_width_left=4 if i==choice else 1
		Look.tile(case_cards[i],tint)
		case_cards[i].add_theme_stylebox_override("normal",skin)
		case_cards[i].add_theme_stylebox_override("hover",SharedUI.surface(Color("#223448").lerp(tint,0.1),tint,8))
	var cash := Market.wallet(host.career)
	var remaining := Cases.remaining(host.career)
	var inventory_size := Cases.account_inventory(host.career).size()
	open_button.disabled=busy or not page_ui._cases_allowed() or remaining<=0 or cash<price or inventory_size>=Cases.MAX_ITEMS or price<=0
	triple_button.disabled=open_button.disabled or remaining<3 or cash<price*3 or inventory_size+3>Cases.MAX_ITEMS
	picker.disabled=busy
	skip_button.visible=busy
	if busy: opening_status.text="Показываем сохранённый результат…"
	elif not page_ui._cases_allowed(): opening_status.text="Заверши текущую активность и войди в аккаунт."
	elif price<=0: opening_status.text="Кейс недоступен."
	elif remaining<=0: opening_status.text="Дневной лимит исчерпан."
	elif inventory_size>=Cases.MAX_ITEMS: opening_status.text="Инвентарь заполнен."
	elif cash<price: opening_status.text="Не хватает "+str(page_ui._cash(price-cash))
	elif standalone: opening_status.text="Свободно мест в инвентаре  %d из %d"%[Cases.MAX_ITEMS-inventory_size,Cases.MAX_ITEMS]
	else: opening_status.text="Баланс: %s · Свободно мест: %d · Осталось открытий: %d"%[page_ui._cash(cash),Cases.MAX_ITEMS-inventory_size,remaining]
	open_button.tooltip_text=opening_status.text if open_button.disabled else open_button.text
	if triple_button.disabled and not open_button.disabled:
		triple_button.tooltip_text="Для ×3 нужны три свободных места, три открытия и %s."%page_ui._cash(price*3)
	else: triple_button.tooltip_text=opening_status.text if triple_button.disabled else triple_button.text
	opening_status.add_theme_color_override("font_color",Color("#ffb391") if open_button.disabled and not busy else MUTED)
	_sync_sections()
	if shelf: shelf.update()

# Static examples only, no roll and no winning marker.
func _idle_reel() -> void:
	for child in strip.get_children():
		strip.remove_child(child)
		child.queue_free()
	winning_card=null
	reel_marker.hide()
	strip.position=Vector2.ZERO
	var examples := []
	for tier in 5: examples.append_array(Cases.pool(choice,tier))
	if examples.is_empty(): return
	for slot in range(18):
		strip.add_child(_card(str(examples[slot%examples.size()]),true))

func _show_last() -> void:
	if standalone and int(last.get("case",-1))!=choice:
		result_panel.hide()
		return
	if last.is_empty():
		result_metrics.hide()
		result_title.text="Примеры предметов"
		result_label.text="Открытий ещё не было. Посмотри состав кейса, чтобы узнать шанс для каждого предмета."
		return
	var last_index := int(last.get("case",-1))
	result_title.text="Последнее открытие"
	if last_index>=0 and last_index<Cases.LABELS.size(): result_title.text+=" · "+str(Cases.LABELS[last_index])
	# Receipts identify a catalog entry, not an individual copy. A player
	# may have sold it, lost it to a migration, or acquired another one.
	var signed_in := not Cases.account_uid(host.career).is_empty()
	var current_ids := Market.inventory(host.career,page_ui.person) if signed_in else []
	var lines: PackedStringArray=[]
	var spent := 0
	var returned := 0
	for result in batch:
		var id := str(result["id"])
		var value := int(result.get("payout",0)) if bool(result.get("duplicate",false)) else int(result.get("value",0))
		spent+=int(result["cost"])
		returned+=value
		var item := Market.item(id)
		var receipt := "Дубликат продан" if bool(result.get("duplicate",false)) else "Скин получен"
		if signed_in:
			receipt+=" · Есть в инвентаре" if current_ids.has(id) else " · Уже нет в инвентаре"
		lines.append("Выпало: %s · %s · %s"%[str(item.get("name",id)),page_ui._cash(value),receipt])
	result_values[0].text=page_ui._cash(spent)
	result_values[1].text=page_ui._cash(returned)
	result_values[2].text=("+" if returned>spent else "")+str(page_ui._cash(returned-spent))
	result_values[2].add_theme_color_override("font_color",ACCENT if returned>=spent else Color("#ff8b89"))
	result_metrics.show()
	result_label.text="\n".join(lines)
	result_label.add_theme_color_override("font_color",ACCENT if returned>=spent else Color("#e5edf6"))

func _confirm(count: int = 1) -> void:
	if busy or not page_ui._cases_allowed() or count not in [1,3]: return
	if Cases.remaining(host.career)<count: return
	host._pause_clock(false)
	confirmed_uid=Cases.account_uid(host.career)
	confirmed_index=choice
	confirmed_count=count
	confirmed_price=Cases.price(host.career.get("skin_market",{}),choice)*count
	confirmation.dialog_text="Открыть «%s» ×%d за %s?\nРезультат каждого открытия случаен."%[Cases.LABELS[choice],count,page_ui._cash(confirmed_price)]
	DecisionUI.ask(confirmation,"CASE RUSH",Look.FIRE,"Открыть",504)
	Look.action(confirmation.get_ok_button(),true,true)
	Look.action(confirmation.get_cancel_button())

func _cancel_confirmation() -> void:
	confirmed_index=-1
	confirmed_price=0
	confirmed_count=0
	confirmed_uid=""

func _opening_error(text: String) -> void:
	result_panel.show()
	result_title.text="Открытие отменено"
	result_metrics.hide()
	result_label.text=text
	result_label.add_theme_color_override("font_color",Color("#ffb391"))
	_update()

func _open() -> void:
	if busy or confirmed_index<0 or confirmed_price<=0: return
	var index := confirmed_index
	var expected := confirmed_price
	var count := confirmed_count
	var uid := confirmed_uid
	_cancel_confirmation()
	if uid!=Cases.account_uid(host.career): return
	if not page_ui._cases_allowed(): return
	var market := Market.state(host.career)
	Cases.account_inventory(host.career)
	var before := {}
	for key in ["own","stock","flow","case_minted","case_last","case_last_batch","case_feed","player_history"]: before[key]=market[key].duplicate(true)
	for key in ["treasury","case_total","case_npc","case_spent","case_player_day","case_player_count","case_player_total","case_player_spent"]: before[key]=market[key]
	for key in ["account_items","account_case_results","earned_skin_owners"]: before[key]=market.get(key,{}).duplicate(true)
	var cash := Market.wallet(host.career)
	var results := Cases.open_batch(host.career,index,count,expected)
	if results.is_empty():
		_opening_error("Проверь баланс, цену кейса и дневной лимит.")
		return
	if not host.get_node("/root/SaveManager").stage_career(host.career):
		for key in before: market[key]=before[key]
		host.career["pro_career"]["balance"]=cash
		_opening_error("Не удалось сохранить. Деньги возвращены.")
		return
	batch=results
	last=results[-1]
	if is_instance_valid(host.browser_shell): host.browser_shell.refresh_status()
	busy=true
	_update()
	result_metrics.hide()
	result_panel.show()
	result_title.text="Открытие · "+str(Cases.LABELS[index])
	result_label.add_theme_color_override("font_color",INK)
	result_label.text="Результат сохранён. Анимацию можно пропустить."
	_animate()


func _build_cases() -> void:
	var cards := HFlowContainer.new()
	cards.add_theme_constant_override("h_separation",10)
	cards.add_theme_constant_override("v_separation",8)
	add_child(cards)
	var art: Texture2D=load(ART_PATH) as Texture2D if ResourceLoader.exists(ART_PATH) else null
	for i in range(3):
		var button := Button.new()
		button.name="SkinCaseCard_%d"%i
		button.custom_minimum_size=Vector2(246,102 if page_ui.wide_layout else 96)
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(_select.bind(i))
		cards.add_child(button)
		case_cards.append(button)
		var layout := HBoxContainer.new()
		layout.mouse_filter=Control.MOUSE_FILTER_IGNORE
		layout.add_theme_constant_override("separation",10)
		button.add_child(layout)
		layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layout.offset_left=10
		layout.offset_right=-10
		layout.offset_top=5
		layout.offset_bottom=-5
		var col := VBoxContainer.new()
		col.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.alignment=BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation",2)
		var picture := TextureRect.new()
		picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
		picture.custom_minimum_size=Vector2(64,68)
		picture.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		picture.size_flags_stretch_ratio=0.65
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if art!=null:
			var atlas := AtlasTexture.new()
			atlas.atlas=art
			atlas.region=Rect2(float(art.get_width())*i/3.0,art.get_height()*0.13,float(art.get_width())/3.0,art.get_height()*0.75)
			atlas.filter_clip=true
			picture.texture=atlas
		layout.add_child(picture)
		layout.add_child(col)
		var title := _label(Cases.LABELS[i],14,Color(Cases.COLORS[i]))
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		title.add_theme_font_size_override("font_size",20 if page_ui.wide_layout else 18)
		title.add_theme_font_override("font",HEADER_FONT)
		title.autowrap_mode=TextServer.AUTOWRAP_OFF
		title.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(title)
		var amount := _label("",18,ACCENT)
		amount.autowrap_mode=TextServer.AUTOWRAP_OFF
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		amount.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(amount)
		case_prices.append(amount)
		var detail := _label("",14,MUTED)
		detail.autowrap_mode=TextServer.AUTOWRAP_OFF
		detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(detail)
		case_details.append(detail)
		SharedUI.fit_anchored_button(button,layout,Vector2(20,10))

func _add_marker(lane: Control,case_index: int) -> ColorRect:
	var marker := ColorRect.new()
	marker.color=Color(Cases.COLORS[case_index])
	marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lane.add_child(marker)
	marker.anchor_left=0.5
	marker.anchor_right=0.5
	marker.offset_left=-12
	marker.offset_right=12
	marker.offset_bottom=4
	marker.draw.connect(func():
		marker.draw_colored_polygon(PackedVector2Array([Vector2(0,4),Vector2(24,4),Vector2(12,16)]),marker.color))
	return marker

func _new_lane(case_index: int) -> Dictionary:
	var lane := Control.new()
	lane.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lane.custom_minimum_size=Vector2(0,REEL_HEIGHT)
	lane.clip_contents=true
	extra_box.add_child(lane)
	var bg := ColorRect.new()
	bg.color=Color("#151a23")
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lane.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var belt := HBoxContainer.new()
	belt.add_theme_constant_override("separation",8)
	lane.add_child(belt)
	_add_edge_fade(lane)
	_add_marker(lane,case_index)
	lane.resized.connect(_center_last)
	return {"reel":lane,"strip":belt,"winner":null}

func _populate_tracks(animated: bool) -> void:
	reels_box.show()
	for child in strip.get_children():
		strip.remove_child(child)
		child.queue_free()
	for child in extra_box.get_children():
		extra_box.remove_child(child)
		child.queue_free()
	extra_tracks.clear()
	extra_box.visible=batch.size()>1
	winning_card=null
	reel_marker.show()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(batch.size()):
		var result: Dictionary=batch[i]
		var track: Dictionary={"reel":reel,"strip":strip,"winner":null} if i==0 else _new_lane(int(result["case"]))
		if i==0: reel_marker.color=Color(Cases.COLORS[int(result["case"])])
		var belt: HBoxContainer=track["strip"]
		belt.position=Vector2.ZERO
		for j in range(17 if animated else 1):
			var is_winner := j==12 or not animated
			var id := str(result["id"]) if is_winner else str(Cases._roll(int(result["case"]),rng,host.career.skin_market)["id"])
			var card := _card(id,true)
			belt.add_child(card)
			if is_winner:
				track["winner"]=card
				card.name="CaseResult_%d"%i
				var emphasis := SharedUI.surface(Color("#293241"),Color(str(Market.item(id).get("color","#64748b"))),6)
				emphasis.set_border_width_all(2)
				card.add_theme_stylebox_override("panel",emphasis)
		if i==0: winning_card=track["winner"]
		else: extra_tracks.append(track)
	_center_last.call_deferred()

func _animate() -> void:
	_populate_tracks(true)
	await get_tree().process_frame
	if not is_inside_tree() or not busy: return
	await get_tree().process_frame
	if not is_inside_tree() or not busy: return
	_scroll_to(reels_box)
	reveal_target=_target()
	animation=create_tween().set_parallel(true)
	animation.tween_property(strip,"position:x",reveal_target,2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in range(extra_tracks.size()):
		var track: Dictionary=extra_tracks[i]
		var lane: Control=track["reel"]
		var belt: HBoxContainer=track["strip"]
		var winner: Control=track["winner"]
		var target := lane.size.x*0.5-winner.position.x-winner.size.x*0.5
		animation.tween_property(belt,"position:x",target,2.4+0.25*float(i+1)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.finished.connect(_finish)

func _finish() -> void:
	if not busy: return
	if animation!=null and animation.is_valid(): animation.kill()
	busy=false
	_center_last()
	_center_last.call_deferred()
	_show_last()
	_update()
	_refresh_catalog()
	_scroll_to(result_label)
	if page_ui.embedded and is_instance_valid(page_ui.wallet_value):
		page_ui._update_balances(Market.value(Market.inventory(host.career,page_ui.person),host.career))

func _scroll_to(target: Control) -> void:
	var ancestor := get_parent()
	while ancestor!=null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible.call_deferred(target)
			return
		ancestor=ancestor.get_parent()

func _add_edge_fade(lane: Control) -> void:
	var gradient := Gradient.new()
	gradient.offsets=PackedFloat32Array([0.0,0.12,0.88,1.0])
	gradient.colors=PackedColorArray([Color("#151a23"),Color(0.08,0.10,0.14,0),Color(0.08,0.10,0.14,0),Color("#151a23")])
	var texture := GradientTexture2D.new()
	texture.gradient=gradient
	texture.width=256
	texture.height=4
	var edge := TextureRect.new()
	edge.texture=texture
	edge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	edge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lane.add_child(edge)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
