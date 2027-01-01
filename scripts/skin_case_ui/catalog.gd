extends VBoxContainer

const DecisionUI = preload("res://scripts/decision_ui.gd")

# The reel is only a cosmetic presentation of a saved result. No second draw.
const Cases = preload("res://scripts/skin_cases.gd")
const Market = preload("res://scripts/skin_market.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const CATALOG_PAGE_SIZE := 24
const CATALOG_MIN_WIDTH := 250
const REEL_HEIGHT := 150
const SharedUI = preload("res://scripts/interface_ui.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const ACCENT := Color("#bef56e")
const INK := Color("#edf5ff")
const MUTED := Color("#aabed2")
const CASE_EDGE := Color("#2c3034")
const CASE_BG := Color("#191c1f")
const CASE_ACTIVE := Color("#bef56e")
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
	image.custom_minimum_size=Vector2(0,94 if catalogue and page_ui.embedded else (55 if catalogue else 49))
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
	var case_index := choice if catalog_scope.selected==1 else Cases.item_case(id)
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
	var index := choice if catalog_scope.selected==1 else Cases.item_case(id)
	if index<0:
		item_body.add_child(_label("Предмет не входит в содержимое кейсов.",14))
	else:
		item_body.add_child(_label("Кейс: %s · Шанс за одно открытие: %.4f%%"%[Cases.LABELS[index],Cases.item_probability(index,id)*100.0],15,Color(Cases.COLORS[index])))
		var opening_price := Cases.price(host.career.get("skin_market",{}),index)
		item_body.add_child(_label("Цена кейса: %s. Выпадение не гарантировано."%page_ui._cash(opening_price),14,MUTED))
	DecisionUI.form(item_dialog,item_body,"CASE RUSH",DecisionUI.GOLD)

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
	catalog_weapon.custom_minimum_size.x=212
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
		if page_ui.embedded: field.add_theme_stylebox_override("normal",page_ui.store.box(CASE_BG,CASE_EDGE,8,7))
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
		elif page_ui.embedded: selector.add_theme_stylebox_override("normal",page_ui.store.box(CASE_BG,CASE_EDGE,8,7))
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
