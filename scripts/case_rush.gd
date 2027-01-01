extends "res://scripts/skin_market_ui.gd"

const Store = preload("res://scripts/skin_market_ui/storefront.gd")
const Art = preload("res://scripts/skin_case_ui/rush_art.gd")
const Series = SupplyCases.Series
const Look = preload("res://scripts/skin_case_ui/style.gd")
const FIRE := Look.FIRE
const BAR := Color("#10141e")
const BASE := Look.BASE
const EXPAND := Control.SIZE_EXPAND_FILL
const BOX_ICON := "M2 7h20v4H2zM4 11v10h16V11M12 7v14M12 7C1 7 6-4 12 7S23-4 12 7"
const HISTORY_ICON := "M3 5v6h6M3 11a9 9 0 1 1 2 7m7-11v6l4 2"
var rail: VBoxContainer
var gallery: VBoxContainer
var detail: VBoxContainer
var counter: Label
var player_total: Label
var totals: Label
var quota_segments: Array[ColorRect]=[]
var filters: Array[Button]=[]
var sections: Array[Dictionary]=[]
var cards: Array[Dictionary]=[]
var rush_search: LineEdit
var category := -1
var empty: CenterContainer
var position_before := 0
var previous_focus: Control
var active_panel: CasePanel

func build(host: Control) -> void:
	name="CaseRushPage"
	ui=host
	person={"id":"you"}
	embedded=true
	theme=platform_theme()
	market_view="cases"
	store=Store.new(self)
	Market.state(ui.career)
	size_flags_horizontal=EXPAND
	add_theme_constant_override("separation",12)
	draw.connect(func(): draw_rect(Rect2(Vector2.ZERO,size),BASE))
	_header()
	workspace=store.row(self,16)
	var feed := ScrollContainer.new()
	feed.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	feed.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	feed.custom_minimum_size.x=204
	workspace.add_child(feed)
	rail=store.column(feed,7)
	rail.size_flags_horizontal=EXPAND
	catalogue_scroll=ScrollContainer.new()
	catalogue_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	catalogue_scroll.size_flags_horizontal=EXPAND
	workspace.add_child(catalogue_scroll)
	list=store.column(catalogue_scroll,0)
	list.size_flags_horizontal=EXPAND
	gallery=store.column(list,16)
	detail=store.column(list,14)
	detail.hide()
	_banner()
	_filter_bar()
	for section in Series.SECTIONS.size():
		_section(section)
	empty=Look.empty_results(gallery,"Показать все кейсы",_back)
	_choose(-1)
	_update_balances(0)
	ui.page_scroll.resized.connect(_fit_rush)
	catalogue_scroll.resized.connect(_fit_rush)
	_fit_rush.call_deferred()

func _fit_rush() -> void:
	if not is_inside_tree(): return
	workspace.custom_minimum_size.y=maxf(310,ui.page_scroll.size.y-110)
	rail.get_parent().visible=size.x>=1330
	var cols := clampi(floori((catalogue_scroll.size.x-16)/324.0),1,5)
	for section in sections: section.grid.columns=cols

func _header() -> void:
	var nav: HBoxContainer=store.row(_panel(self,BAR,Color.TRANSPARENT,6),10)
	nav.custom_minimum_size.y=48
	var logo: HBoxContainer=store.row(nav,3)
	logo.custom_minimum_size.x=196
	logo.alignment=BoxContainer.ALIGNMENT_CENTER
	store.text(logo,"CASE",35,INK,true).add_theme_font_override("font",Look.DISPLAY)
	var bolt := TextureRect.new()
	bolt.texture=store.icon("M14 2 3 14h7l-1 8 12-13h-8z",30,true)
	bolt.self_modulate=FIRE
	bolt.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	logo.add_child(bolt)
	store.text(logo,"RUSH",35,FIRE,true).add_theme_font_override("font",Look.DISPLAY)
	_action(nav,"КЕЙСЫ",BOX_ICON,_back,true)
	_action(nav,"ПЛОЩАДКА",Store.LOGO,_market.bind("market"))
	_action(nav,"ИНВЕНТАРЬ",Store.ALL,_market.bind("inventory"))
	_action(nav,"ИСТОРИЯ",HISTORY_ICON,_market.bind("history"))
	var space:=Control.new()
	space.size_flags_horizontal=EXPAND
	nav.add_child(space)
	var wallet: HBoxContainer=store.row(_panel(nav,Color("#222737"),Look.EDGE,10),10)
	wallet.get_parent().size_flags_horizontal=Control.SIZE_SHRINK_END
	var purse := TextureRect.new()
	purse.texture=store.icon(Store.WALLET,22)
	purse.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	purse.self_modulate=FIRE
	wallet.add_child(purse)
	store.text(wallet,"Баланс",15,Look.MUTED)
	wallet_value=store.text(wallet,"",21,FIRE,true)

func _action(parent: Control,caption: String,path: String,cb: Callable,active: bool=false) -> Button:
	var b: Button=store.button(parent,caption,cb)
	if not path.is_empty(): b.icon=store.icon(path,19)
	if parent is HBoxContainer: Look.navigation(b,active)
	else: Look.action(b,active)
	return b

func _market(view: String) -> void:
	if is_instance_valid(active_panel) and active_panel.busy: return
	var memory: Dictionary=ui.get_meta("skin_market_view_state",{})
	memory["view"]=view
	ui.set_meta("skin_market_view_state",memory)
	ui.browser_shell.open_site("skins")

func _banner() -> void:
	var band:=_panel(gallery,Color("#181923"),Look.EDGE,0)
	band.custom_minimum_size.y=154
	band.clip_contents=true
	Look.spotlight(band,Color("#ff7028"),true,.50)
	var art := Control.new()
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	band.add_child(art)
	# Artwork stays behind the metrics and leaves the text columns clear.
	for i in 3:
		var hero := _crate(art,[Color("#af68ff"),Color("#43baff"),FIRE][i])
		hero.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		hero.size=Vector2(220,147) if i<2 else Vector2(253,169)
		hero.pivot_offset=hero.size*.5
		hero.position=art.size*.5-hero.pivot_offset+Vector2([-176,176,0][i],[34,34,27][i])
		hero.rotation=[-.23,.22,-.08][i]
	band.resized.connect(func(): art.visible=band.size.x>1670)
	var row: HBoxContainer=store.row(band,32)
	row.add_child(Control.new())
	var info: VBoxContainer=store.column(row,3)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal=EXPAND
	store.text(info,"Каталог кейсов",38,INK,true)
	store.text(info,"%d кейсов   /   %d разделов"%[SupplyCases.LABELS.size(),Series.SECTIONS.size()],17,Look.MUTED)
	var stats: VBoxContainer=store.column(row,6)
	stats.alignment=BoxContainer.ALIGNMENT_CENTER
	store.text(stats,"Мои открытия",16,Look.MUTED)
	player_total=store.text(stats,"",24,INK,true)
	var world: VBoxContainer=store.column(row,6)
	world.alignment=BoxContainer.ALIGNMENT_CENTER
	store.text(world,"Всего открыто",16,Look.MUTED)
	totals=store.text(world,"",24,INK,true)
	var quota: VBoxContainer=store.column(row,6)
	quota.alignment=BoxContainer.ALIGNMENT_CENTER
	var line: HBoxContainer=store.row(quota,16)
	store.text(line,"Доступно сегодня",16,Look.MUTED)
	counter=store.text(line,"",24,FIRE,true)
	var segments: HBoxContainer=store.row(quota,5)
	for i in SupplyCases.MAX_DAILY:
		var mark:=ColorRect.new()
		mark.custom_minimum_size.y=6
		mark.size_flags_horizontal=EXPAND
		segments.add_child(mark)
		quota_segments.append(mark)
	row.add_child(Control.new())

func _filter_bar() -> void:
	var bar:=HFlowContainer.new()
	bar.add_theme_constant_override("v_separation",8)
	bar.add_theme_constant_override("h_separation",8)
	gallery.add_child(bar)
	var names:=["Все кейсы"]+Series.SECTIONS
	for i in names.size():
		filters.append(_action(bar,names[i],"",_choose.bind(i-1)))
	rush_search=LineEdit.new()
	rush_search.name="RushSearch"
	rush_search.placeholder_text="Поиск кейса или скина"
	rush_search.clear_button_enabled=true
	rush_search.custom_minimum_size.x=253
	rush_search.size_flags_horizontal=EXPAND
	rush_search.right_icon=store.icon("M17 17l5 5M19 11a8 8 0 1 1-16 0 8 8 0 1 1 16 0",18)
	Look.search(rush_search)
	bar.add_child(rush_search)
	rush_search.text_changed.connect(func(_value): _choose(category))

func _choose(section: int) -> void:
	for i in filters.size():
		var on:=i==section+1
		if category!=section or filters[i].accessibility_name.is_empty(): Look.action(filters[i],on,on)
		filters[i].accessibility_name=filters[i].text+(" · выбран раздел" if on else "")
	category=section
	var term:=rush_search.text.strip_edges().to_lower()
	var found:=0
	for group in sections:
		var count:=0
		for entry in group.entries:
			entry.button.visible=(section==-1 or entry.section==section) and (term.is_empty() or entry.search.contains(term))
			if entry.button.visible: count+=1
		group.body.visible=count>0
		found+=count
	empty.visible=found==0
	catalogue_scroll.scroll_vertical=0

func _section(section: int) -> void:
	var body: VBoxContainer=store.column(gallery,10)
	var title: HBoxContainer=store.row(body,17)
	title.custom_minimum_size.y=36
	title.alignment=BoxContainer.ALIGNMENT_CENTER
	var headings:=["Тематические кейсы","Кейсы по оружию","Кейсы по цветам","Ножи и перчатки","Классические кейсы"]
	var glyph:=TextureRect.new()
	glyph.texture=store.icon([Store.STAR,"M3 12h5m8 0h5M12 3v5m0 8v5M20 12a8 8 0 1 1-16 0 8 8 0 1 1 16 0",Store.ALL,"M3 21l6-6m-2-2 4 4M9 13 19 3h2v5l-9 8",BOX_ICON][section],23)
	glyph.self_modulate=FIRE
	glyph.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	title.add_child(glyph)
	store.text(title,headings[section],24,INK,true)
	var line:=ColorRect.new()
	line.color=Look.EDGE
	line.size_flags_horizontal=EXPAND
	line.custom_minimum_size.y=1
	line.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	title.add_child(line)
	var grid:=GridContainer.new()
	grid.columns=1
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	body.add_child(grid)
	var entries: Array[Dictionary]=[]
	for index in SupplyCases.LABELS.size():
		var classic:=index<SupplyCases.CLASSIC_COUNT
		var data: Dictionary={} if classic else Series.ROWS[index-SupplyCases.CLASSIC_COUNT]
		if int(data.get("section",Series.SECTIONS.size()-1))!=section: continue
		var ids: Array=[]
		for tier in 5: ids.append_array(SupplyCases.pool(index,tier))
		var cover: String=ids[-1] if classic else data.items[0]
		var item:=_case_card(grid,index,cover,ids.size())
		var keywords:=str(SupplyCases.LABELS[index])
		for id in ids: keywords+=" "+str(Market.item(id).get("name",""))
		var entry:={"button":item,"section":section,"search":keywords.to_lower(),"index":index,"cover":cover}
		entries.append(entry)
		cards.append(entry)
	sections.append({"grid":grid,"entries":entries,"body":body})

func _case_card(grid: GridContainer,index: int,cover: String,count: int) -> Button:
	var b: Button=store.button(grid,"",_show_case.bind(index))
	b.name="RushCase_%d"%index
	b.size_flags_horizontal=EXPAND
	b.custom_minimum_size=Vector2(304,292)
	var tint:=Color(SupplyCases.COLORS[index])
	Look.tile(b,tint)
	Look.spotlight(b,tint).offset_bottom=-38
	var column: VBoxContainer=store.column(b,0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,16)
	var stage:=_cover(column,index,cover)
	var bottom: HBoxContainer=store.row(column,8)
	var copy: VBoxContainer=store.column(bottom,3)
	copy.size_flags_horizontal=EXPAND
	var title: Label=store.text(copy,str(SupplyCases.LABELS[index]),22,INK,true)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var noun:="предметов"
	if count%100 not in [11,12,13,14]:
		if count%10==1: noun="предмет"
		elif count%10 in [2,3,4]: noun="предмета"
	store.text(copy,"%d %s"%[count,noun],15,Look.MUTED)
	var price:=PanelContainer.new()
	price.name="Ticket"
	price.custom_minimum_size=Vector2(86,44)
	price.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	price.mouse_filter=Control.MOUSE_FILTER_IGNORE
	price.add_theme_stylebox_override("panel",Look.box(BASE.lerp(tint,.16),Color(tint,.35),9,9))
	bottom.add_child(price)
	var cash: HBoxContainer=store.row(price,9)
	cash.alignment=BoxContainer.ALIGNMENT_CENTER
	var value: Label=store.text(cash,"",22,tint.lightened(.32),true)
	value.name="Cash"
	var arrow:=TextureRect.new()
	arrow.texture=store.icon("M9 5l7 7-7 7",17)
	arrow.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	arrow.self_modulate=tint.lightened(.32)
	arrow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cash.add_child(arrow)
	SharedUI.fit_anchored_button(b,column,Vector2(32,32))
	b.mouse_entered.connect(func(): stage.modulate=Color(1.19,1.19,1.19))
	b.mouse_exited.connect(func(): stage.modulate=Color.WHITE)
	return b

func _crate(parent: Control,tint: Color) -> TextureRect:
	var crate:=TextureRect.new()
	crate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	crate.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crate.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crate.texture=Art.crate()
	var palette:=ShaderMaterial.new()
	palette.shader=preload("res://scripts/skin_case_ui/rush_palette.gdshader")
	palette.set_shader_parameter("tint",tint)
	crate.material=palette
	crate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(crate)
	return crate

func _cover(parent: Control,index: int,cover: String) -> Control:
	var stage:=Control.new()
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.custom_minimum_size=Vector2(246,184)
	stage.size_flags_vertical=EXPAND
	parent.add_child(stage)
	var crate:=_crate(stage,Color(SupplyCases.COLORS[index]))
	crate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crate.offset_left=-117
	crate.offset_right=117
	crate.offset_top=-71
	crate.offset_bottom=85
	var gun:=TextureRect.new()
	stage.add_child(gun)
	_show_art(gun,cover)
	gun.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	gun.offset_left=-134
	gun.offset_right=134
	gun.offset_top=-120
	gun.offset_bottom=66
	gun.pivot_offset=gun.size*.5
	gun.rotation=-.23
	if gun.texture: gun.material=store.product
	return stage

func case_cover(parent: Control,index: int) -> void:
	for entry in cards:
		if entry.index==index:
			_cover(parent,index,entry.cover)
			return

func _show_case(index: int) -> void:
	if is_instance_valid(active_panel) and active_panel.busy: return
	if gallery.visible:
		position_before=catalogue_scroll.scroll_vertical
		previous_focus=get_viewport().gui_get_focus_owner()
	_clear_detail()
	gallery.hide()
	detail.show()
	var head: HBoxContainer=store.row(detail,20)
	_action(head,"Все кейсы","M20 12H4m7-7-7 7 7 7",_back,true)
	var section:=int(Series.ROWS[index-SupplyCases.CLASSIC_COUNT].section) if index>=SupplyCases.CLASSIC_COUNT else Series.SECTIONS.size()-1
	store.text(head,"/     "+str(Series.SECTIONS[section]),17,Look.MUTED)
	var note: Label=store.text(head,"Цена выше средней стоимости приза.",15,Look.MUTED)
	note.size_flags_horizontal=EXPAND
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	set_meta("skin_case_catalog_state",{"choice":index,"scope":1})
	active_panel=CasePanel.new()
	active_panel.standalone=true
	detail.add_child(active_panel)
	active_panel.setup(ui,self)
	catalogue_scroll.scroll_vertical=0

func _clear_detail() -> void:
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	active_panel=null

func _back() -> void:
	if is_instance_valid(active_panel) and active_panel.busy: return
	if gallery.visible:
		rush_search.clear()
		_choose(-1)
		return
	_clear_detail()
	detail.hide()
	gallery.show()
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus.call_deferred()
	catalogue_scroll.set_deferred("scroll_vertical",position_before)

func _drops(market: Dictionary) -> void:
	for child in rail.get_children():
		rail.remove_child(child)
		child.queue_free()
	var feed: Array=market.get("case_feed",[]).duplicate()
	var examples:=feed.is_empty()
	var title: Label=store.text(rail,"ВОЗМОЖНЫЙ ДРОП" if examples else "ПОСЛЕДНИЕ ДРОПЫ",13,Color("#dddce9"),true)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y=36
	if examples:
		for card in cards.slice(0,12): feed.append({"id":card.cover,"case":card.index})
	for drop in feed:
		var id:=str(drop.id)
		var row:=Market.item(id)
		var tint:=Color(str(row.get("color","#99aaff")))
		var button: Button=store.button(rail,"",_show_case.bind(int(drop.case)))
		button.custom_minimum_size.y=142
		button.tooltip_text=str(SupplyCases.LABELS[int(drop.case)])+" · "+str(row.name)
		button.accessibility_name=button.tooltip_text
		Look.tile(button,tint)
		Look.spotlight(button,tint).self_modulate.a=.48
		var col: VBoxContainer=store.column(button,0)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,6)
		var art:=TextureRect.new()
		col.add_child(art)
		_show_art(art,id)
		art.custom_minimum_size.y=70
		if art.texture: art.material=store.product
		for part in str(row.name).split(" | "):
			var label: Label=store.text(col,part,14,INK if part==str(row.get("weapon","")) else tint.lightened(.35),true)
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		SharedUI.fit_anchored_button(button,col,Vector2(12,12))

func _update_balances(_collection_total: int) -> void:
	var market: Dictionary=ui.career.skin_market
	wallet_value.text=_cash(Market.wallet(ui.career))
	var left:=SupplyCases.remaining(ui.career)
	counter.text="%d / %d"%[left,SupplyCases.MAX_DAILY]
	for i in quota_segments.size():
		quota_segments[i].color=FIRE if i<left else Look.EDGE
	totals.text=str(int(market.case_total))
	player_total.text=str(int(market.case_player_total))
	for entry in cards:
		var ticket: Label=entry.button.find_child("Cash",true,false)
		ticket.text=_cash(SupplyCases.price(market,entry.index))
		entry.button.tooltip_text="%s · %s · Посмотреть состав и шансы"%[SupplyCases.LABELS[entry.index],ticket.text]
		entry.button.accessibility_name=entry.button.tooltip_text
	_drops(market)
	last_day=int(ui.career.get("day",1))

func _input(event: InputEvent) -> void:
	if not is_inside_tree() or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	if get_viewport().get_embedded_subwindows().any(func(w: Window): return w.visible): return
	if get_viewport().gui_get_focus_owner() is LineEdit: return
	if event.keycode==KEY_SLASH and gallery.visible:
		rush_search.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.keycode==KEY_ESCAPE and detail.visible:
		_back()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if is_instance_valid(ui) and last_day!=int(ui.career.get("day",1)) and ui._live_page_safe():
		refresh_from_clock()

func refresh_from_clock() -> void:
	if is_instance_valid(active_panel):
		if active_panel.busy or active_panel.confirmation.visible or active_panel.item_dialog.visible: return
		active_panel._update()
		active_panel._refresh_catalog()
	_update_balances(0)
