extends VBoxContainer
# The reel is only a cosmetic presentation of a saved result. No second draw.
const Cases = preload("res://scripts/skin_cases.gd")
const Market = preload("res://scripts/skin_market.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const CATALOG_PAGE_SIZE := 24
const CATALOG_MIN_WIDTH := 250
const REEL_HEIGHT := 150
const SharedUI = preload("res://scripts/interface_ui.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const ACCENT := Color("#82e9bc")
const INK := Color("#edf5ff")
const MUTED := Color("#aabed2")
const CASE_EDGE := Color("#304459")
const CASE_BG := Color("#142233")
const CASE_ACTIVE := Color("#efc979")
const HEADER_FONT = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
var host
var page_ui
var choice := 0
var reel: Control
var strip: HBoxContainer
var result_label: Label
var result_metrics: HFlowContainer
var result_values: Array[Label] = []
var item_dialog: AcceptDialog
var item_body: VBoxContainer
var cost_label: Label
var open_button: Button
var picker: OptionButton
var skip_button: Button
var animation: Tween
var busy := false
var last: Dictionary = {}
var confirmation: ConfirmationDialog
var confirmed_price := 0
var confirmed_index := -1
var winning_card: Control
var reveal_target := 0.0
var catalog_grid: GridContainer
var catalog_search: LineEdit
var catalog_rarity: OptionButton
var catalog_scope: OptionButton
var catalog_sort: OptionButton
var catalog_count: Label
var catalog_page_label: Label
var catalog_previous: Button
var catalog_next: Button
var catalog_page_jump: OptionButton
var catalog_top_previous: Button
var catalog_top_next: Button
var catalog_weapon: OptionButton
var catalog_page := 0
var catalog_total := 0
var catalog_ids: Array[String] = []
var case_details: Array[Label] = []
var odds_values: Array[Label] = []
var opening_status: Label
var triple_button: Button
var odds_label: Label
var case_cards: Array[Button]=[]
var case_prices: Array[Label]=[]
var batch: Array=[]
var confirmed_count := 0
var confirmed_uid := ""
var extra_box: HBoxContainer
var reels_box: HBoxContainer
var reel_marker: ColorRect
var extra_tracks: Array=[]
const ART_PATH := "res://assets/cases/case_art.webp"

func loc(ru: String,_en: String) -> String:
	return ru

func _label(text: String,font_size: int,color: Color = Color("#e5edf6")) -> Label:
	var l := Label.new()
	l.text=text
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	return l

var catalog_panel: PanelContainer
var opening_area: VBoxContainer
var opening_tab: Button
var contents_tab: Button
var all_tab: Button
var result_title: Label
var catalog_title: Label
var top_navigation: HBoxContainer
var bottom_navigation: HBoxContainer

func setup(ui: Control,page: Control) -> void:
	host=ui
	page_ui=page
	name="SkinCasesPanel"
	add_theme_constant_override("separation",7)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var top := HFlowContainer.new()
	top.name="SkinCaseNavigation"
	top.add_theme_constant_override("h_separation",6)
	top.add_theme_constant_override("v_separation",4)
	add_child(top)
	opening_tab=_section_button(top,"SkinCaseJumpTop","Открытие",-1)
	contents_tab=_section_button(top,"SkinCaseContents","Состав кейса",1)
	all_tab=_section_button(top,"SkinCaseJumpCatalog","Все предметы",0)
	var notice := _label("Только игровые доллары. Цена выше средней стоимости приза. Вывода денег нет.",14,MUTED)
	notice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	notice.custom_minimum_size.x=238
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(notice)
	picker=OptionButton.new()
	picker.name="SkinCasePicker"
	for i in range(3): picker.add_item(Cases.LABELS[i] if host.ui_language=="ru" else Cases.LABELS_EN[i])
	picker.item_selected.connect(_select)
	add_child(picker)
	picker.hide()
	_build_cases()
	opening_area=VBoxContainer.new()
	opening_area.name="SkinCaseOpening"
	opening_area.add_theme_constant_override("separation",7)
	add_child(opening_area)
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel",page_ui._surface(CASE_BG,CASE_EDGE,7,9))
	opening_area.add_child(info_panel)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation",6)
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
	var policy := "Дубликат автоматически продаётся за 95% текущей цены. Результат случайный, прибыль не гарантирована."
	if not str(page_ui.archive_label).is_empty():
		policy+=" Базовые предметы нельзя выставить на торги."
	info.add_child(_label(policy,14,MUTED))
	_build_opening_controls()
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
	var marker := ColorRect.new()
	reel_marker=marker
	marker.color=Color(Cases.COLORS[choice])
	marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	reel.add_child(marker)
	marker.anchor_left=0.5
	marker.anchor_right=0.5
	marker.anchor_bottom=1.0
	marker.offset_left=-1
	marker.offset_right=1
	extra_box=HBoxContainer.new()
	extra_box.add_theme_constant_override("separation",8)
	extra_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	extra_box.size_flags_stretch_ratio=2.0
	reels_box.add_child(extra_box)
	extra_box.hide()
	var result_panel := PanelContainer.new()
	result_panel.add_theme_stylebox_override("panel",page_ui._surface(CASE_BG,CASE_EDGE,7,8))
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
	var memory: Dictionary=page_ui.get_meta("skin_case_catalog_state",{})
	choice=clampi(int(memory.get("choice",0)),0,2)
	picker.select(choice)
	catalog_page=maxi(0,int(memory.get("page",0)))
	catalog_search.set_block_signals(true)
	catalog_search.text=str(memory.get("query",""))
	catalog_search.set_block_signals(false)
	catalog_scope.select(clampi(int(memory.get("scope",0)),0,1))
	catalog_rarity.select(clampi(int(memory.get("rarity",0)),0,catalog_rarity.item_count-1))
	catalog_sort.select(clampi(int(memory.get("sort",0)),0,2))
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
	if not batch.is_empty(): _populate_tracks(false)
	else: _idle_reel()
	_update()
	_refresh_catalog()
	_show_last()
	_set_section(catalog_scope.selected if bool(memory.get("catalog_open",false)) else -1,false)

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
	catalog_panel.visible=browsing
	if browsing and catalog_scope.selected!=scope:
		catalog_scope.select(scope)
		catalog_page=0
		_refresh_catalog()
	if reset_scroll and is_instance_valid(page_ui.catalogue_scroll):
		page_ui.catalogue_scroll.scroll_vertical=0
	_sync_sections()
	_remember_catalog()
	if browsing: _fit_catalog.call_deferred()

func _sync_sections() -> void:
	var visible_scope := catalog_scope.selected if catalog_panel.visible else -1
	page_ui._style_market_action(opening_tab,visible_scope==-1,6,6)
	page_ui._style_market_action(contents_tab,visible_scope==1,6,6)
	page_ui._style_market_action(all_tab,visible_scope==0,6,6)
	contents_tab.text="Состав · "+str(Cases.LABELS[choice])
	contents_tab.tooltip_text="Только предметы, которые могут выпасть из выбранного кейса"
	catalog_title.text="Состав кейса "+str(Cases.LABELS[choice]) if catalog_scope.selected==1 else "Все предметы"
	var current := opening_tab if visible_scope<0 else (contents_tab if visible_scope==1 else all_tab)
	for tab in [opening_tab,contents_tab,all_tab]:
		tab.disabled=busy
		tab.accessibility_name=tab.text+(" · выбран раздел" if tab==current else "")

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

func _build_opening_controls() -> void:
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",8)
	actions.add_theme_constant_override("v_separation",4)
	opening_area.add_child(actions)
	open_button=Button.new()
	open_button.name="SkinCaseOpen"
	open_button.custom_minimum_size=Vector2(207,40)
	page_ui._style_market_action(open_button,true,6,7)
	open_button.add_theme_font_size_override("font_size",16)
	open_button.pressed.connect(_confirm.bind(1))
	actions.add_child(open_button)
	triple_button=Button.new()
	triple_button.name="SkinCaseOpenTriple"
	triple_button.custom_minimum_size=Vector2(207,40)
	page_ui._style_market_action(triple_button,false,6,7)
	triple_button.add_theme_font_size_override("font_size",16)
	triple_button.pressed.connect(_confirm.bind(3))
	actions.add_child(triple_button)
	skip_button=Button.new()
	skip_button.text="Пропустить анимацию"
	page_ui._style_market_action(skip_button,false,6,6)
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
	if busy or index<0 or index>=case_cards.size(): return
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
	cost_label.text="%s   ·   %s   ·   Сегодня доступно: %d / %d   ·   NPC открыли: %d"%[Cases.LABELS[choice],page_ui._cash(price),Cases.remaining(host.career),Cases.MAX_DAILY,int(s.get("case_npc",0))]
	open_button.text="Открыть ×1 · "+str(page_ui._cash(price))
	open_button.tooltip_text=open_button.text
	triple_button.text="Открыть ×3 · "+str(page_ui._cash(price*3))
	var odds: Array=Cases.ODDS[choice]
	for tier in range(odds_values.size()):
		odds_values[tier].text="%.2f%%"%(float(odds[tier])/100.0)
	odds_label.text="Средняя стоимость приза: %s   ·   Шанс получить дешевле кейса: %.1f%%"%[page_ui._cash(roundi(Cases.expected_value(s,choice))),Cases.loss_probability(s,choice)*100.0]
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
	else: opening_status.text="Баланс: %s · Свободно мест: %d · Осталось открытий: %d"%[page_ui._cash(cash),Cases.MAX_ITEMS-inventory_size,remaining]
	open_button.tooltip_text=opening_status.text if open_button.disabled else open_button.text
	if triple_button.disabled and not open_button.disabled:
		triple_button.tooltip_text="Для ×3 нужны три свободных места, три открытия и %s."%page_ui._cash(price*3)
	else: triple_button.tooltip_text=opening_status.text if triple_button.disabled else triple_button.text
	opening_status.add_theme_color_override("font_color",Color("#ffb391") if open_button.disabled and not busy else MUTED)
	_sync_sections()

func _card(id: String,wide: bool = false,catalogue: bool = false) -> PanelContainer:
	var row := Market.item(id)
	var panel := PanelContainer.new()
	panel.custom_minimum_size=Vector2(CATALOG_MIN_WIDTH,158) if catalogue else Vector2(232 if wide else 192,REEL_HEIGHT)
	var tint := Color(str(row.get("color","#64748b")))
	var surface := page_ui._surface(CASE_BG.lerp(tint,0.07),tint,6,6) as StyleBoxFlat
	surface.set_border_width_all(0)
	surface.border_width_top=3
	panel.add_theme_stylebox_override("panel",surface)
	var title := str(row.get("name",id))
	var grade: String=page_ui._rarity(str(row.get("rarity","")))
	var wear: String=page_ui._wear(str(row.get("wear","")))
	var price: String=page_ui._cash(Market.price(host.career,id))
	panel.tooltip_text="%s · %s · %s · %s"%[title,grade,wear,price]
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",2)
	col.alignment=BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	var image := TextureRect.new()
	page_ui._show_art(image,id)
	image.custom_minimum_size=Vector2(0,55 if catalogue else 49)
	col.add_child(image)
	var caption: Label=page_ui._tile_text(title,16 if catalogue else 13,INK)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.max_lines_visible=2
	caption.tooltip_text=title
	if not catalogue:
		caption.text=title.replace(" | ","\n")
	col.add_child(caption)
	if catalogue:
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.add_child(page_ui._tile_text(page_ui._tile_condition(grade,wear),14,tint.lightened(0.35)))
	var value: Label=page_ui._tile_text(price,17 if catalogue else 14,ACCENT)
	value.add_theme_font_override("font",HEADER_FONT)
	col.add_child(value)
	if not catalogue:
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		return panel
	var case_index := Cases.item_case(id)
	var detail_text := "Не выпадает из кейсов"
	var detail_tint := MUTED
	if case_index>=0:
		detail_tint=Color(Cases.COLORS[case_index]).lightened(0.28)
		detail_text=Cases.LABELS[case_index]+" · %.4f%%"%(Cases.item_probability(case_index,id)*100.0)
	col.add_child(page_ui._tile_text(detail_text+"  ›",14,detail_tint))
	panel.tooltip_text+="\n"+detail_text
	if bool(row.get("archived",false)): panel.tooltip_text+="\nМожно оставить или сдать. Выставить на торги нельзя."
	# Single keyboard and mouse target. PanelContainer stretches both children.
	var inspect := Button.new()
	inspect.name="SkinCaseInspect"
	inspect.accessibility_name="Подробнее: "+panel.tooltip_text
	inspect.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	inspect.tooltip_text=panel.tooltip_text
	inspect.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	for state in ["hover","pressed","hover_pressed","focus"]:
		inspect.add_theme_stylebox_override(state,page_ui._surface(Color(1,1,1,0.045),ACCENT,5,0))
	inspect.pressed.connect(_inspect_item.bind(id))
	panel.add_child(inspect)
	return panel

func _inspect_item(id: String) -> void:
	if busy or not is_instance_valid(item_dialog): return
	var row := Market.item(id)
	if row.is_empty(): return
	for child in item_body.get_children():
		item_body.remove_child(child)
		child.queue_free()
	var tint := Color(str(row.get("color","#64748b")))
	var heading := _label(str(row.get("name",id)),22,tint.lightened(0.35))
	item_body.add_child(heading)
	var picture := TextureRect.new()
	page_ui._show_art(picture,id)
	picture.custom_minimum_size=Vector2(0,160)
	item_body.add_child(picture)
	item_body.add_child(_label(page_ui._rarity(str(row.get("rarity","")))+" · "+page_ui._wear(str(row.get("wear",""))),14,tint))
	var archived := bool(row.get("archived",false))
	var price_label := "Оценка: " if archived else "Рыночная цена: "
	item_body.add_child(_label(price_label+str(page_ui._cash(Market.price(host.career,id))),21,ACCENT))
	if archived:
		item_body.add_child(_label("Можно оставить в инвентаре или сдать по обычным правилам. Выставить на продажу нельзя.",15,CASE_ACTIVE))
	else:
		item_body.add_child(_label("В наличии на рынке: %d"%Market.stock(host.career,id),14))
	var index := Cases.item_case(id)
	if index<0:
		item_body.add_child(_label("Предмет не входит в содержимое кейсов.",14))
	else:
		item_body.add_child(_label("Кейс: %s · Шанс за одно открытие: %.4f%%"%[Cases.LABELS[index],Cases.item_probability(index,id)*100.0],15,Color(Cases.COLORS[index])))
		var opening_price := Cases.price(host.career.get("skin_market",{}),index)
		item_body.add_child(_label("Цена кейса: %s. Выпадение не гарантировано."%page_ui._cash(opening_price),14,MUTED))
	item_dialog.popup_centered()

func _build_catalog() -> void:
	catalog_panel=PanelContainer.new()
	catalog_panel.name="SkinCaseCatalogue"
	catalog_panel.add_theme_stylebox_override("panel",page_ui._surface(CASE_BG,CASE_EDGE,7,8))
	add_child(catalog_panel)
	catalog_panel.hide()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",7)
	catalog_panel.add_child(body)
	var header := HFlowContainer.new()
	body.add_child(header)
	header.add_theme_constant_override("h_separation",12)
	header.add_theme_constant_override("v_separation",4)
	catalog_title=_label("Все предметы",18)
	catalog_title.add_theme_font_override("font",HEADER_FONT)
	catalog_title.autowrap_mode=TextServer.AUTOWRAP_OFF
	catalog_title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	header.add_child(catalog_title)
	catalog_count=_label("",15,ACCENT)
	catalog_count.autowrap_mode=TextServer.AUTOWRAP_OFF
	catalog_count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	catalog_count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(catalog_count)
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",7)
	filters.add_theme_constant_override("v_separation",6)
	body.add_child(filters)
	catalog_search=LineEdit.new()
	catalog_search.name="SkinCaseCatalogSearch"
	catalog_search.placeholder_text="Название, редкость или износ"
	catalog_search.clear_button_enabled=true
	catalog_search.custom_minimum_size=Vector2(190,34)
	catalog_search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(catalog_search)
	catalog_scope=OptionButton.new()
	catalog_scope.name="SkinCaseCatalogScope"
	catalog_scope.add_item("Весь каталог")
	catalog_scope.add_item("Выбранный кейс")
	filters.add_child(catalog_scope)
	catalog_scope.hide() # The section tabs control this selector.
	catalog_rarity=OptionButton.new()
	catalog_rarity.name="SkinCaseCatalogRarity"
	catalog_rarity.add_item("Любая редкость")
	# Case pools can also include items no longer offered on the market.
	var rarities: Array[String]=[]
	var metadata: Dictionary=page_ui._catalog_constants()
	for grade in metadata.get("RARITIES",[]): rarities.append(str(grade))
	for row in Catalog.ITEMS:
		var rarity := str(row.get("rarity",""))
		if not rarity.is_empty() and not rarities.has(rarity): rarities.append(rarity)
	for rarity in rarities:
		catalog_rarity.add_item(page_ui._rarity(rarity))
		catalog_rarity.set_item_metadata(catalog_rarity.item_count-1,rarity)
	filters.add_child(catalog_rarity)
	catalog_weapon=OptionButton.new()
	catalog_weapon.name="SkinCaseCatalogWeapon"
	catalog_weapon.add_item("Любое оружие")
	var weapons: Array[String]=[]
	for row in Catalog.ITEMS:
		var weapon := str(row.get("weapon",""))
		if not weapon.is_empty() and not weapons.has(weapon): weapons.append(weapon)
	weapons.sort()
	for weapon in weapons: catalog_weapon.add_item(weapon)
	filters.add_child(catalog_weapon)
	catalog_sort=OptionButton.new()
	catalog_sort.name="SkinCaseCatalogSort"
	for label in ["Цена ↓","Цена ↑","Название A–Z"]:
		catalog_sort.add_item(label)
	filters.add_child(catalog_sort)
	var reset := Button.new()
	reset.text="Сбросить"
	page_ui._style_market_action(reset,false,5,6)
	filters.add_child(reset)
	for field in filters.get_children():
		field.custom_minimum_size.y=35
		field.add_theme_font_size_override("font_size",15)
	reset.pressed.connect(func():
		catalog_search.set_block_signals(true)
		catalog_search.text=""
		catalog_search.set_block_signals(false)
		catalog_rarity.select(0)
		catalog_weapon.select(0)
		catalog_sort.select(0)
		catalog_page=0
		_refresh_catalog())
	top_navigation=HBoxContainer.new()
	header.add_child(top_navigation)
	catalog_top_previous=Button.new()
	catalog_top_previous.text="‹ Назад"
	top_navigation.add_child(catalog_top_previous)
	catalog_page_jump=OptionButton.new()
	catalog_page_jump.name="SkinCaseCatalogPageJump"
	catalog_page_jump.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top_navigation.add_child(catalog_page_jump)
	catalog_top_next=Button.new()
	catalog_top_next.text="Далее ›"
	for selector in [catalog_top_previous,catalog_page_jump,catalog_top_next]:
		selector.custom_minimum_size.y=34
		selector.add_theme_font_size_override("font_size",15)
		if not selector is OptionButton: page_ui._style_market_action(selector,false,5,5)
	top_navigation.add_child(catalog_top_next)
	catalog_top_previous.pressed.connect(func(): _select_catalog_page(catalog_page-1))
	catalog_top_next.pressed.connect(func(): _select_catalog_page(catalog_page+1))
	catalog_page_jump.item_selected.connect(_select_catalog_page)
	catalog_grid=GridContainer.new()
	catalog_grid.name="SkinCaseCatalogGrid"
	catalog_grid.columns=1
	catalog_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	catalog_grid.add_theme_constant_override("h_separation",7)
	catalog_grid.add_theme_constant_override("v_separation",7)
	body.add_child(catalog_grid)
	bottom_navigation=HBoxContainer.new()
	body.add_child(bottom_navigation)
	catalog_previous=Button.new()
	catalog_previous.name="SkinCaseCatalogPrevious"
	catalog_previous.text="‹"
	catalog_previous.custom_minimum_size=Vector2(48,34)
	bottom_navigation.add_child(catalog_previous)
	catalog_page_label=_label("",13,Color("#c1cddd"))
	catalog_page_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	catalog_page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	catalog_page_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	bottom_navigation.add_child(catalog_page_label)
	catalog_next=Button.new()
	catalog_next.name="SkinCaseCatalogNext"
	catalog_next.text="›"
	catalog_next.custom_minimum_size=Vector2(48,34)
	for button in [catalog_previous,catalog_next]:
		page_ui._style_market_action(button,false,5,5)
		button.tooltip_text="Следующая страница" if button==catalog_next else "Предыдущая страница"
		button.accessibility_name=button.tooltip_text
	bottom_navigation.add_child(catalog_next)
	catalog_previous.pressed.connect(func(): _select_catalog_page(catalog_page-1))
	catalog_next.pressed.connect(func(): _select_catalog_page(catalog_page+1))
	catalog_search.text_changed.connect(func(_value: String): _catalog_filter_changed())
	for option in [catalog_scope,catalog_rarity,catalog_weapon,catalog_sort]:
		option.item_selected.connect(func(_index: int): _catalog_filter_changed())
	resized.connect(_fit_catalog,CONNECT_DEFERRED)
	if is_instance_valid(page_ui.catalogue_scroll):
		page_ui.catalogue_scroll.resized.connect(_fit_catalog,CONNECT_DEFERRED)

func _select_catalog_page(index: int) -> void:
	var target := clampi(index,0,maxi(0,ceili(float(catalog_ids.size())/CATALOG_PAGE_SIZE)-1))
	if target==catalog_page: return
	catalog_page=target
	_render_catalog()
	if catalog_panel.visible and is_instance_valid(page_ui.catalogue_scroll):
		page_ui.catalogue_scroll.scroll_vertical=0
	if Motion.enabled(host): Motion.reveal(catalog_grid,0.11,0.88)

func _catalog_filter_changed() -> void:
	catalog_page=0
	_refresh_catalog()

func _refresh_catalog() -> void:
	var case_ids: Dictionary={}
	for tier in range(5):
		for id in Cases.pool(choice,tier): case_ids[str(id)]=true
	catalog_ids.clear()
	catalog_total=case_ids.size() if catalog_scope.selected==1 else Catalog.ITEMS.size()
	var needle := catalog_search.text.strip_edges().to_lower()
	var rarity := str(catalog_rarity.get_item_metadata(catalog_rarity.selected)) if catalog_rarity.selected>0 else ""
	var weapon := catalog_weapon.get_item_text(catalog_weapon.selected) if catalog_weapon.selected>0 else ""
	for row in Catalog.ITEMS:
		var id := str(row["id"])
		if catalog_scope.selected==1 and not case_ids.has(id): continue
		if not rarity.is_empty() and str(row.get("rarity",""))!=rarity: continue
		if not weapon.is_empty() and str(row.get("weapon",""))!=weapon: continue
		var search := ("%s %s %s %s %s"%[row.get("name",""),row.get("weapon",""),row.get("rarity",""),row.get("wear",""),page_ui._wear(str(row.get("wear","")))]).to_lower()
		if not needle.is_empty() and not search.contains(needle): continue
		catalog_ids.append(id)
	var quotes: Dictionary={}
	var mode := catalog_sort.selected
	if mode!=2:
		for id in catalog_ids: quotes[id]=Market.price(host.career,id)
	catalog_ids.sort_custom(func(a: String,b: String):
		if mode==2:
			var first := str(Market.item(a).get("name",""))
			var second := str(Market.item(b).get("name",""))
			return a<b if first==second else first<second
		if quotes[a]==quotes[b]: return a<b
		return quotes[a]>quotes[b] if mode==0 else quotes[a]<quotes[b])
	_render_catalog()

func _fit_catalog() -> void:
	if not is_instance_valid(catalog_grid): return
	var available := size.x-18.0
	if is_instance_valid(page_ui.catalogue_scroll):
		var scroll: ScrollContainer=page_ui.catalogue_scroll
		available=minf(available,scroll.size.x-maxf(14.0,scroll.get_v_scroll_bar().get_combined_minimum_size().x)-20.0)
	if available<=0: return
	var columns := 1 if catalog_ids.is_empty() else clampi(floori((available+7.0)/float(CATALOG_MIN_WIDTH+7)),1,10)
	catalog_grid.columns=columns
	var short_page := catalog_grid.get_child_count()<columns
	catalog_grid.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if short_page else Control.SIZE_EXPAND_FILL
	var cell_width := floorf((available+7.0)/columns)-7.0 if short_page else float(CATALOG_MIN_WIDTH)
	for card in catalog_grid.get_children(): card.custom_minimum_size.x=maxf(CATALOG_MIN_WIDTH,cell_width)

func _remember_catalog() -> void:
	var state := {
		"choice":choice,"page":catalog_page,"query":catalog_search.text,"scope":catalog_scope.selected,
		"rarity":catalog_rarity.selected,"sort":catalog_sort.selected,"weapon":catalog_weapon.selected,
		"catalog_open":catalog_panel.visible
	}
	page_ui.set_meta("skin_case_catalog_state",state)
	if is_instance_valid(page_ui.query): page_ui._remember()

func _render_catalog() -> void:
	for child in catalog_grid.get_children():
		catalog_grid.remove_child(child)
		child.queue_free()
	var pages := maxi(1,ceili(float(catalog_ids.size())/CATALOG_PAGE_SIZE))
	catalog_page=clampi(catalog_page,0,pages-1)
	var first := catalog_page*CATALOG_PAGE_SIZE
	var end := mini(first+CATALOG_PAGE_SIZE,catalog_ids.size())
	for i in range(first,end):
		var id := catalog_ids[i]
		var card := _card(id,false,true)
		card.name="SkinCaseCatalogItem_"+id
		catalog_grid.add_child(card)
	if catalog_ids.is_empty():
		var empty := _label("Ничего не найдено. Измени запрос или сбрось фильтры.",17,Color("#b7c8db"))
		empty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		empty.custom_minimum_size.y=86
		empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		catalog_grid.add_child(empty)
	catalog_count.text="%d / %d предметов"%[catalog_ids.size(),catalog_total]
	catalog_page_label.text="Страница %d / %d · %d–%d из %d"%[catalog_page+1,pages,first+1 if end>0 else 0,end,catalog_ids.size()]
	catalog_previous.disabled=catalog_page==0
	catalog_next.disabled=catalog_page>=pages-1
	catalog_top_previous.disabled=catalog_previous.disabled
	catalog_top_next.disabled=catalog_next.disabled
	if catalog_page_jump.item_count!=pages:
		catalog_page_jump.clear()
		for i in range(pages):
			catalog_page_jump.add_item("Страница %d из %d"%[i+1,pages])
	catalog_page_jump.select(catalog_page)
	catalog_page_jump.disabled=pages<=1
	top_navigation.visible=pages>1
	bottom_navigation.visible=pages>1
	_sync_sections()
	_remember_catalog()
	_fit_catalog()
	_fit_catalog.call_deferred()

# Static examples only, no roll and no winning marker.
func _idle_reel() -> void:
	for child in strip.get_children():
		strip.remove_child(child)
		child.queue_free()
	winning_card=null
	reel_marker.hide()
	strip.position=Vector2.ZERO
	for slot in range(18):
		var tier := slot%5
		var pool := Cases.pool(choice,tier)
		if pool.is_empty(): continue
		var index := floori(float(slot)*float(pool.size())/18.0)
		strip.add_child(_card(str(pool[clampi(index,0,pool.size()-1)]),true))

func _show_last() -> void:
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
		var receipt := "Дубликат продан" if bool(result.get("duplicate",false)) else "Был получен"
		if signed_in:
			receipt+=" · Такой скин сейчас есть в инвентаре" if current_ids.has(id) else " · Такого скина сейчас нет в инвентаре"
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
	confirmation.dialog_text="Открыть %d × %s за %s игровых денег? Результаты случайные."%[count,Cases.LABELS[choice],page_ui._cash(confirmed_price)]
	confirmation.popup_centered()

func _cancel_confirmation() -> void:
	confirmed_index=-1
	confirmed_price=0
	confirmed_count=0
	confirmed_uid=""

func _opening_error(text: String) -> void:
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
	for key in ["own","stock","flow","case_minted","case_last","case_last_batch","player_history"]: before[key]=market[key].duplicate(true)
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
		var title := _label(Cases.LABELS[i] if host.ui_language=="ru" else Cases.LABELS_EN[i],14,Color(Cases.COLORS[i]))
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
	var marker := ColorRect.new()
	marker.color=Color(Cases.COLORS[case_index])
	marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lane.add_child(marker)
	marker.anchor_left=0.5
	marker.anchor_right=0.5
	marker.anchor_bottom=1.0
	marker.offset_left=-1
	marker.offset_right=1
	lane.resized.connect(_center_last)
	return {"reel":lane,"strip":belt,"winner":null}

func _populate_tracks(animated: bool) -> void:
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
			var id := str(result["id"]) if is_winner else str(Cases._roll(int(result["case"]),rng)["id"])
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
