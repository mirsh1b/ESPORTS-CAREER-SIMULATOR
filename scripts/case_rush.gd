extends "res://scripts/skin_market_ui.gd"

const Store = preload("res://scripts/skin_market_ui/storefront.gd")
const Art = preload("res://scripts/skin_case_ui/rush_art.gd")
const Series = SupplyCases.Series
const FIRE := Color("#ff904d")
const BAR := Color("#10121b")
const BASE := Color("#161a23")
const EXPAND := Control.SIZE_EXPAND_FILL
const BOX_ICON := "M2 7h20v4H2zM4 11v10h16V11M12 7v14M12 7C1 7 6-4 12 7S23-4 12 7"
const HISTORY_ICON := "M3 5v6h6M3 11a9 9 0 1 1 2 7m7-11v6l4 2"
var rail: VBoxContainer
var gallery: VBoxContainer
var detail: VBoxContainer
var counter: Label
var totals: Label
var filters: Array[Button]=[]
var sections: Array[Dictionary]=[]
var cards: Array[Dictionary]=[]
var rush_search: LineEdit
var category := -1
var empty: Label
var position_before := 0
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
	add_theme_constant_override("separation",0)
	draw.connect(func(): draw_rect(Rect2(Vector2.ZERO,size),BASE))
	_header()
	workspace=store.row(self,0)
	var feed := ScrollContainer.new()
	feed.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	feed.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	feed.custom_minimum_size.x=204
	workspace.add_child(feed)
	rail=store.column(feed,2)
	rail.size_flags_horizontal=EXPAND
	catalogue_scroll=ScrollContainer.new()
	catalogue_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	catalogue_scroll.size_flags_horizontal=EXPAND
	workspace.add_child(catalogue_scroll)
	list=store.column(catalogue_scroll,0)
	list.size_flags_horizontal=EXPAND
	gallery=store.column(list,0)
	detail=store.column(list,10)
	detail.hide()
	_banner()
	_filter_bar()
	for section in Series.SECTIONS.size():
		_section(section)
	empty=store.text(gallery,"Ничего не найдено. Измени запрос или выбери другой раздел.",18,MUTED)
	empty.custom_minimum_size.y=130
	empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_choose(-1)
	_update_balances(0)
	ui.page_scroll.resized.connect(_fit_rush)
	catalogue_scroll.resized.connect(_fit_rush)
	_fit_rush.call_deferred()

func _fit_rush() -> void:
	if not is_inside_tree(): return
	workspace.custom_minimum_size.y=maxf(310,ui.page_scroll.size.y-105)
	rail.get_parent().visible=size.x>=1110
	var cols := clampi(floori((catalogue_scroll.size.x-38)/290.0),1,5)
	for section in sections: section.grid.columns=cols

func _header() -> void:
	var nav: HBoxContainer=store.row(_panel(self,BAR,Color.TRANSPARENT,9),16)
	nav.custom_minimum_size.y=48
	var logo: HBoxContainer=store.row(nav,3)
	logo.custom_minimum_size.x=192
	logo.alignment=BoxContainer.ALIGNMENT_CENTER
	store.text(logo,"CASE",28,INK,true)
	var bolt := TextureRect.new()
	bolt.texture=store.icon("M14 2 3 14h7l-1 8 12-13h-8z",30,true)
	bolt.self_modulate=FIRE
	bolt.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
	logo.add_child(bolt)
	store.text(logo,"RUSH",28,FIRE,true)
	_action(nav,"КЕЙСЫ",BOX_ICON,_back,true)
	_action(nav,"ПЛОЩАДКА",Store.LOGO,_market.bind("market"))
	_action(nav,"ИНВЕНТАРЬ",Store.ALL,_market.bind("inventory"))
	_action(nav,"ИСТОРИЯ",HISTORY_ICON,_market.bind("history"))
	var space:=Control.new()
	space.size_flags_horizontal=EXPAND
	nav.add_child(space)
	store.text(nav,"ИГРОВОЙ БАЛАНС",13,MUTED,true)
	wallet_value=store.text(nav,"",22,FIRE,true)

func _action(parent: Control,caption: String,path: String,cb: Callable,active: bool=false) -> Button:
	var b: Button=store.button(parent,caption,cb)
	if not path.is_empty(): b.icon=store.icon(path,19)
	store.style(b,store.box(Color("#362526") if active else Color.TRANSPARENT,Color.TRANSPARENT,5,10),FIRE if active else Color("#c1c6d1"),FIRE)
	b.add_theme_constant_override("h_separation",8)
	b.add_theme_color_override("icon_normal_color",FIRE)
	return b

func _market(view: String) -> void:
	if is_instance_valid(active_panel) and active_panel.busy: return
	var memory: Dictionary=ui.get_meta("skin_market_view_state",{})
	memory["view"]=view
	ui.set_meta("skin_market_view_state",memory)
	ui.browser_shell.open_site("skins")

func _banner() -> void:
	var band:=_panel(gallery,Color("#1a1b29"),Color.TRANSPARENT,6)
	band.custom_minimum_size.y=86
	var row: HBoxContainer=store.row(band,26)
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	var info: VBoxContainer=store.column(row,0)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	store.text(info,"В КАТАЛОГЕ",14,Color("#e2caed"),true)
	store.text(info,"%d КЕЙСОВ"%SupplyCases.LABELS.size(),27,INK,true)
	var badge:=_panel(row,Color("#29202d"),FIRE,10)
	badge.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var quota: HBoxContainer=store.row(badge,16)
	store.text(quota,"ДОСТУПНО\nСЕГОДНЯ",14,Color("#ffdbad"),true)
	counter=store.text(quota,"",33,INK,true)
	var stats: VBoxContainer=store.column(row,2)
	stats.custom_minimum_size.x=400
	stats.alignment=BoxContainer.ALIGNMENT_CENTER
	totals=store.text(stats,"",17,Color("#ffb673"),true)
	store.text(stats,"Только игровые доллары  ·  Без вывода денег",14,MUTED)
	band.draw.connect(func():
		for i in range(-3,4):
			for side in [0,1]:
				var w:=band.size.x
				var x:=w*(.13 if side==0 else .87)+i*17
				band.draw_line(Vector2(x,0),Vector2(x-44,band.size.y),Color(FIRE if side else Color("#bf73ff"),.17-absf(i)*.045),10))

func _filter_bar() -> void:
	var bar:=HFlowContainer.new()
	bar.alignment=FlowContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("h_separation",8)
	_panel(gallery,Color("#1f232e"),Color.TRANSPARENT,6).add_child(bar)
	var names:=["Все"]+Series.SECTIONS
	for i in names.size():
		filters.append(_action(bar,names[i],"",_choose.bind(i-1)))
	rush_search=LineEdit.new()
	rush_search.name="RushSearch"
	rush_search.placeholder_text="Поиск кейса или скина"
	rush_search.clear_button_enabled=true
	rush_search.custom_minimum_size.x=253
	rush_search.add_theme_stylebox_override("normal",store.box(BAR,Color.TRANSPARENT,4,9))
	bar.add_child(rush_search)
	rush_search.text_changed.connect(func(_value): _choose(category))

func _choose(section: int) -> void:
	category=section
	for i in filters.size():
		var on:=i==section+1
		store.style(filters[i],store.box(Color("#41302c") if on else Color.TRANSPARENT,FIRE if on else Color.TRANSPARENT,5,9),FIRE if on else MUTED,FIRE)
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
	var body: VBoxContainer=store.column(gallery,12)
	var title: HBoxContainer=store.row(body,17)
	title.custom_minimum_size.y=66
	title.alignment=BoxContainer.ALIGNMENT_CENTER
	var headings:=["Тематические кейсы","Кейсы по оружию","Кейсы по цветам","Ножи и перчатки","Классические кейсы"]
	for direction in [0,1]:
		var line:=ColorRect.new()
		line.color=Color("#814656")
		line.custom_minimum_size=Vector2(116,2)
		line.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		title.add_child(line)
		if direction==0: store.text(title,headings[section].to_upper(),19,Color("#f2e7ed"),true)
	var grid:=GridContainer.new()
	grid.columns=5
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",21)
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
	b.custom_minimum_size=Vector2(246,307)
	var tint:=Color(SupplyCases.COLORS[index])
	store.style(b,store.box(Color.TRANSPARENT))
	b.add_theme_stylebox_override("hover",store.box(Color(tint,.065),Color(tint,.32),9))
	var frame:=CenterContainer.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v: VBoxContainer=store.column(frame,0)
	v.custom_minimum_size=Vector2(262,300)
	var heading: HBoxContainer=store.row(v,7)
	var accent:=ColorRect.new()
	accent.color=tint
	accent.custom_minimum_size.x=3
	accent.mouse_filter=Control.MOUSE_FILTER_IGNORE
	heading.add_child(accent)
	var copy: VBoxContainer=store.column(heading,1)
	store.text(copy,str(SupplyCases.LABELS[index]).to_upper(),18,INK,true)
	store.text(copy,"Предметов в кейсе · %d"%count,14,MUTED)
	var stage:=_cover(v,index,cover)
	var bottom: HBoxContainer=store.row(v)
	bottom.alignment=BoxContainer.ALIGNMENT_END
	var price:=PanelContainer.new()
	price.name="Ticket"
	price.custom_minimum_size=Vector2(98,35)
	price.mouse_filter=Control.MOUSE_FILTER_IGNORE
	price.add_theme_stylebox_override("panel",store.box(Color("#211d23"),FIRE,3,4))
	bottom.add_child(price)
	var value: Label=store.text(price,"",18,FIRE,true)
	value.name="Cash"
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.mouse_entered.connect(func(): stage.modulate=Color(1.19,1.19,1.19))
	b.mouse_exited.connect(func(): stage.modulate=Color.WHITE)
	return b

func _cover(parent: Control,index: int,cover: String) -> Control:
	var stage:=TextureRect.new()
	stage.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.texture=Art.crate()
	var palette:=ShaderMaterial.new()
	palette.shader=preload("res://scripts/skin_case_ui/rush_palette.gdshader")
	palette.set_shader_parameter("tint",Color(SupplyCases.COLORS[index]))
	stage.material=palette
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.custom_minimum_size=Vector2(262,213)
	parent.add_child(stage)
	var stamp: Label=store.text(stage,"RUSH",12,Color.WHITE,true)
	stamp.position=Vector2(128,160)
	stamp.rotation=-.15
	var gun:=TextureRect.new()
	stage.add_child(gun)
	_show_art(gun,cover)
	gun.size=Vector2(240,166)
	gun.position=Vector2(16,6)
	gun.pivot_offset=gun.size*.5
	gun.rotation=-.14 if index%2 else .11
	if gun.texture:
		var shadow:=gun.duplicate() as TextureRect
		shadow.self_modulate=Color(0,0,0,.65)
		shadow.position+=Vector2(1,5)
		stage.add_child(shadow)
		stage.move_child(shadow,gun.get_index())
	return stage

func _show_case(index: int) -> void:
	if is_instance_valid(active_panel) and active_panel.busy: return
	if gallery.visible: position_before=catalogue_scroll.scroll_vertical
	_clear_detail()
	gallery.hide()
	detail.show()
	var head: HBoxContainer=store.row(_panel(detail,Color("#211f2a"),Color.TRANSPARENT,12),22)
	_action(head,"Все кейсы","M20 12H4m7-7-7 7 7 7",_back,true)
	store.text(head,str(SupplyCases.LABELS[index]).to_upper(),25,Color(SupplyCases.COLORS[index]),true)
	store.text(head,"Только игровые доллары. Цена выше средней стоимости приза.",14,MUTED)
	set_meta("skin_case_catalog_state",{"choice":index,"scope":1})
	active_panel=CasePanel.new()
	active_panel.standalone=true
	detail.add_child(active_panel)
	active_panel.setup(ui,self)
	var primary := active_panel.open_button
	primary.add_theme_stylebox_override("normal",store.box(FIRE,FIRE,5,7))
	primary.add_theme_stylebox_override("hover",store.box(FIRE.lightened(.18),FIRE,5,7))
	primary.add_theme_stylebox_override("pressed",store.box(FIRE.darkened(.1),FIRE,5,7))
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
		button.custom_minimum_size.y=108
		button.tooltip_text=str(SupplyCases.LABELS[int(drop.case)])+" · "+str(row.name)
		var box: StyleBoxFlat=store.box(BAR.lerp(tint,.18))
		box.border_width_left=4
		box.border_color=tint
		store.style(button,box)
		var col: VBoxContainer=store.column(button,0)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,6)
		var art:=TextureRect.new()
		col.add_child(art)
		_show_art(art,id)
		art.custom_minimum_size.y=56
		for part in str(row.name).split(" | "):
			var label: Label=store.text(col,part,14,INK,true)
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func _update_balances(_collection_total: int) -> void:
	var market: Dictionary=ui.career.skin_market
	wallet_value.text=_cash(Market.wallet(ui.career))
	counter.text="%d / %d"%[SupplyCases.remaining(ui.career),SupplyCases.MAX_DAILY]
	totals.text="ОТКРЫТО В КАРЬЕРЕ  ·  %d"%int(market.case_total)
	for entry in cards:
		var ticket: Label=entry.button.find_child("Cash",true,false)
		ticket.text=_cash(SupplyCases.price(market,entry.index))
		entry.button.tooltip_text="%s · %s · Посмотреть состав и шансы"%[SupplyCases.LABELS[entry.index],ticket.text]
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
