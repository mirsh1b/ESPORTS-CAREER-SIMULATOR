extends MarginContainer
## Reusable view: the controller owns eligibility and all gameplay mutations.
signal join_requested(ids: Array)
signal refresh_requested
signal profile_requested(id: String)
signal lobby_requested
signal leave_requested
signal filters_changed(values: Dictionary)
const BG := Color("#121212")
const PANEL := Color("#1b1b1b")
const EDGE := Color("#393939")
const INK := Color("#f3f3f3")
const MUTED := Color("#b3b3b3")
const ORANGE := Color("#ff762c")
const GREEN := Color("#82d7a1")
const GOLD := Color("#e9b77d")
var groups: Array = []
var own: Dictionary = {}
var club_decorator: Callable
var captain_builder: Callable
var own_advert: Callable
var pinned_party: VBoxContainer
var captain_inbox: VBoxContainer
var captain_pending:=false
var own_party: Array = []
var own_target: int = 3
var has_party := false
var leave_hint := ""
var captain_text: String = ""
var guest_ready_control: Callable
var guest_caption: Callable
var query: LineEdit
var role: OptionButton
var elo_filter: OptionButton
var sort: OptionButton
var available: CheckButton
var show_closed: CheckButton
var format_filter: OptionButton
var page := 0
const PAGE_SIZE := 12
var pager: HBoxContainer
var rows: VBoxContainer
var summary: Label
var notice: Label
var party: VBoxContainer
var layout: BoxContainer
var demo := false
var controls_locked := false
var join_pending := false
var _bold_font: FontVariation
var textures: Dictionary = {}

func _ready() -> void:
	_build()
	_render()

func set_data(value: Array, player: Dictionary, members: Array = []) -> void:
	groups=value.duplicate(true)
	own=player.duplicate(true)
	own_party=members.duplicate(true)
	if is_instance_valid(rows): _render()

func show_notice(message: String, success: bool=false) -> void:
	if not is_instance_valid(notice): return
	notice.text=message
	notice.add_theme_color_override("font_color",GREEN if success else GOLD)
	notice.visible=not message.is_empty()

func filter_state() -> Dictionary:
	return {"query":query.text,"role":role.selected,"elo":elo_filter.selected,"sort":sort.selected,"available":available.button_pressed,"show_closed":show_closed.button_pressed,"format":format_filter.selected,"page":page}

func set_filters(values: Dictionary) -> void:
	query.text=str(values.get("query",""))
	role.select(clampi(int(values.get("role",0)),0,role.item_count-1))
	elo_filter.select(clampi(int(values.get("elo",0)),0,elo_filter.item_count-1))
	sort.select(clampi(int(values.get("sort",0)),0,sort.item_count-1))
	available.set_pressed_no_signal(bool(values.get("available",false)))
	show_closed.set_pressed_no_signal(bool(values.get("show_closed",false)))
	format_filter.select(clampi(int(values.get("format",0)),0,format_filter.item_count-1))
	page=maxi(0,int(values.get("page",0)))
	_render()

func set_join_pending(value: bool) -> void:
	join_pending=value
	_render()

func _changed() -> void:
	page=0
	_render()
	filters_changed.emit(filter_state())

func _skin(bg: Color, edge: Color, pad: int=10) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.content_margin_left=pad; s.content_margin_right=pad
	s.content_margin_top=pad; s.content_margin_bottom=pad
	return s

func _box(parent: Control, bg: Color=PANEL, edge: Color=EDGE, pad: int=12) -> VBoxContainer:
	var p:=PanelContainer.new()
	p.add_theme_stylebox_override("panel",_skin(bg,edge,pad))
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",7)
	p.add_child(v)
	return v

func _label(parent: Control, value: String, extent: int=16, tint: Color=INK, bold: bool=false) -> Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",extent)
	l.add_theme_color_override("font_color",tint)
	if bold:
		if _bold_font==null:
			_bold_font=FontVariation.new(); _bold_font.base_font=get_theme_default_font(); _bold_font.variation_embolden=0.55
		l.add_theme_font_override("font",_bold_font)
	parent.add_child(l)
	return l

func _button(parent: Control,title: String, action: Callable, primary: bool=false) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size.y=36
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_stylebox_override("normal",_skin(Color("#f15c20") if primary else Color("#262626"),ORANGE if primary else EDGE,8))
	b.add_theme_stylebox_override("hover",_skin(Color("#ff7839") if primary else Color("#343434"),ORANGE,8))
	b.add_theme_stylebox_override("pressed",_skin(Color("#c54b19") if primary else Color("#383838"),ORANGE,8))
	b.add_theme_stylebox_override("disabled",_skin(Color("#222222"),Color("#303030"),8))
	b.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,ORANGE,8))
	b.add_theme_color_override("font_color",Color("#101010") if primary else INK)
	b.add_theme_color_override("font_hover_color",Color("#101010") if primary else INK)
	b.add_theme_color_override("font_pressed_color",Color("#101010") if primary else INK)
	b.add_theme_color_override("font_disabled_color",Color("#777777"))
	parent.add_child(b); b.pressed.connect(action)
	return b

func _field(parent: Control,caption: String,width: int) -> VBoxContainer:
	var v:=VBoxContainer.new()
	v.custom_minimum_size.x=width; v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation",4)
	parent.add_child(v); _label(v,caption,12,MUTED,true)
	return v

func _select(parent: Control,caption: String,options: Array,width: int) -> OptionButton:
	var field:=_field(parent,caption,width)
	var o:=OptionButton.new()
	for item in options: o.add_item(str(item))
	o.custom_minimum_size.y=38; o.add_theme_font_size_override("font_size",15)
	o.add_theme_stylebox_override("normal",_skin(Color("#242424"),EDGE,8))
	o.add_theme_stylebox_override("hover",_skin(Color("#303030"),ORANGE,8))
	field.add_child(o); return o

func _image(parent: Control,source: Variant,extent: int) -> void:
	var t:=TextureRect.new()
	if source is Texture2D:
		t.texture=source
	elif source is String and not source.is_empty():
		var path: String=source
		if not textures.has(path):
			if ResourceLoader.exists(path,"Texture2D"): textures[path]=load(path)
			elif FileAccess.file_exists(path):
				var image:=Image.load_from_file(path)
				if image!=null and not image.is_empty(): textures[path]=ImageTexture.create_from_image(image)
		t.texture=textures.get(path)
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size=Vector2(extent,extent)
	t.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)

func _role_color(value: String) -> Color:
	return {"AWP":Color("#bca8ff"),"ENTRY":Color("#ffa985"),"SUPPORT":GREEN,"IGL":Color("#83c8e8"),"RIFLER":GOLD}.get(value,MUTED)

func _person(parent: Control,p: Dictionary,extent: int=44) -> void:
	var row:=HBoxContainer.new(); row.add_theme_constant_override("separation",8); parent.add_child(row)
	_image(row,p.get("avatar",""),extent)
	var info:=VBoxContainer.new(); info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",0); row.add_child(info)
	var name_button:=_button(info,str(p.get("name","—")),func(): profile_requested.emit(str(p.get("id",""))))
	name_button.alignment=HORIZONTAL_ALIGNMENT_LEFT; name_button.clip_text=true; name_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; name_button.custom_minimum_size.y=23
	name_button.tooltip_text=str(p.get("name",""))
	name_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	if club_decorator.is_valid(): club_decorator.call(name_button,str(p.get("club_tag","")))
	var rating:=HBoxContainer.new(); rating.add_theme_constant_override("separation",5); info.add_child(rating)
	_image(rating,p.get("badge","res://assets/faceit/levels/%d.svg"%int(p.get("level",1))),20)
	_label(rating,"%s ELO"%str(p.get("elo",0)),14,INK,true)
	_label(rating,str(p.get("role","—")),13,_role_color(str(p.get("role",""))))

func _slots(parent: Control,count: int,total: int=3) -> void:
	var line:=HBoxContainer.new(); line.add_theme_constant_override("separation",4); parent.add_child(line)
	for i in range(clampi(total,1,3)):
		var cell:=Panel.new(); cell.custom_minimum_size=Vector2(19,8)
		var segment:=_skin(ORANGE if i<count else Color("#373737"),Color.TRANSPARENT,0)
		segment.set_corner_radius_all(2); segment.set_border_width_all(0)
		cell.add_theme_stylebox_override("panel",segment)
		line.add_child(cell)
	_label(line,"%d/%d"%[count,total],12,MUTED,true)

func _build() -> void:
	for edge in ["left","right","top","bottom"]: add_theme_constant_override("margin_"+edge,22 if demo else 4)
	var root:=VBoxContainer.new(); root.add_theme_constant_override("separation",10); add_child(root)
	var head:=_box(root,Color("#211b18"),Color("#67402c"),14)
	var title:=HBoxContainer.new(); head.add_child(title)
	var intro:=VBoxContainer.new(); intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL; intro.add_theme_constant_override("separation",2); title.add_child(intro)
	_label(intro,"FACEIT   /   CS2 · EU CENTRAL",12,ORANGE,true)
	_label(intro,"Поиск пати",34,INK,true)
	_label(intro,"Найди напарников по роли, формату и ELO",15,MUTED)
	var visibility_filters:=VBoxContainer.new()
	visibility_filters.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	title.add_child(visibility_filters)
	show_closed=CheckButton.new()
	show_closed.name="LinkLFGShowClosed"
	show_closed.text="Показывать пати без набора"
	show_closed.tooltip_text="Закрытые и полные составы можно посмотреть, но не вступить. «Только доступные» скроет их."
	available=CheckButton.new()
	available.name="LinkLFGAvailable"
	available.text="Только доступные"
	available.tooltip_text="Показывать только те объявления, на которые ты можешь откликнуться."
	for toggle in [show_closed,available]:
		toggle.custom_minimum_size.y=36
		toggle.add_theme_font_size_override("font_size",15)
		toggle.add_theme_color_override("font_pressed_color",ORANGE)
		toggle.add_theme_color_override("font_hover_pressed_color",ORANGE)
		visibility_filters.add_child(toggle)
	if demo: _label(title,"ПРОТОТИП  ·  ДЕМО-ДАННЫЕ",13,GOLD,true)
	notice=_label(head,"",14,GOLD); notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; notice.hide()
	var filters:=_box(root,PANEL,EDGE,10)
	var flow:=HFlowContainer.new(); flow.add_theme_constant_override("h_separation",10); filters.add_child(flow)
	var f:=_field(flow,"НИК УЧАСТНИКА",210)
	query=LineEdit.new(); query.name="LinkLFGSearch"; query.placeholder_text="Поиск по нику…"; query.clear_button_enabled=true; query.custom_minimum_size.y=38
	query.add_theme_font_size_override("font_size",15); query.add_theme_stylebox_override("normal",_skin(Color("#242424"),EDGE,8)); f.add_child(query)
	role=_select(flow,"РОЛЬ / ЗАПРОС",["Любая роль","RIFLER","AWP","SUPPORT","IGL","ENTRY"],130)
	elo_filter=_select(flow,"СРЕДНИЙ ELO",["Любой ELO","До 1000","1000–1500","1500–2000","2000+","Мой диапазон"],130)
	format_filter=_select(flow,"ФОРМАТ",["Все пати","Дуо","Трио"],100)
	sort=_select(flow,"СОРТИРОВКА",["Ближе к моему ELO","Высокий ELO","Больше участников","Скоро истекает"],210)
	var reset_field:=_field(flow,"ДЕЙСТВИЯ",100)
	_button(reset_field,"Сбросить",func(): set_filters({}); filters_changed.emit(filter_state()))
	var refresh_field:=_field(flow," ",110)
	_button(refresh_field,"Обновить",func(): refresh_requested.emit()).disabled=controls_locked
	# The real game already owns the page scroll; only the isolated preview needs its own.
	var host: Control=root
	if demo:
		var scroll:=ScrollContainer.new()
		scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		root.add_child(scroll)
		host=scroll
	layout=BoxContainer.new(); layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL; layout.add_theme_constant_override("separation",12); host.add_child(layout)
	var main:=VBoxContainer.new(); main.size_flags_horizontal=Control.SIZE_EXPAND_FILL; main.size_flags_stretch_ratio=3.0; main.add_theme_constant_override("separation",7); layout.add_child(main)
	if not demo and captain_builder.is_valid():
		captain_inbox=VBoxContainer.new()
		captain_inbox.name="FaceitCaptainApplications"
		main.add_child(captain_inbox)
	pinned_party=VBoxContainer.new()
	main.add_child(pinned_party)
	summary=_label(main,"",18,INK,true); summary.name="LinkLFGResultCount"
	rows=VBoxContainer.new(); rows.add_theme_constant_override("separation",7); main.add_child(rows)
	pager=HBoxContainer.new(); pager.add_theme_constant_override("separation",8); main.add_child(pager)
	party=_box(layout,PANEL,EDGE,14); party.get_parent().size_flags_vertical=Control.SIZE_SHRINK_BEGIN; party.get_parent().custom_minimum_size.x=270
	query.text_changed.connect(func(_v): _changed()); role.item_selected.connect(func(_v): _changed()); elo_filter.item_selected.connect(func(_v): _changed()); sort.item_selected.connect(func(_v): _changed()); available.toggled.connect(func(_v): _changed()); format_filter.item_selected.connect(func(_v): _changed())
	show_closed.toggled.connect(func(_v): _changed())
	resized.connect(_reflow); _reflow()

func _reflow() -> void:
	if not is_instance_valid(layout): return
	layout.vertical=size.x<1050
	# On a narrow window the captain action should not be below twelve
	# other parties. Move the existing column, preserving focus and input.
	if not demo and captain_builder.is_valid() and is_instance_valid(party):
		var side:=party.get_parent()
		var target:=0 if layout.vertical else 1
		if is_instance_valid(side) and side.get_parent()==layout and layout.get_child_count()==2 and side.get_index()!=target:
			layout.move_child(side,target)

func _clear(parent: Control) -> void:
	for child in parent.get_children(): parent.remove_child(child); child.queue_free()

func _score(g: Dictionary) -> int:
	match sort.selected:
		1: return -int(g["avg"])
		2: return -g["players"].size()
		3: return int(g["left"]) if _recruiting(g) else 2147483647
		_: return absi(int(g["avg"])-int(own.get("elo",0)))

func _target(g: Dictionary) -> int:
	return clampi(int(g.get("target",g["players"].size()+1)),2,3)

func _recruiting(g: Dictionary) -> bool:
	return bool(g.get("public",true)) and str(g.get("phase","OPEN"))=="OPEN" and int(g["players"].size())<_target(g)

func _can_join(g: Dictionary) -> bool:
	return _recruiting(g) and str(g.get("reason","")).is_empty() and not controls_locked

# Personal context stays above all pages, like the application inbox.
# Keep it out of groups, eligibility, public filters and pagination.
func _pin_party() -> void:
	_clear(pinned_party)
	pinned_party.hide()
	if demo or own.is_empty(): return
	var post: Dictionary=own_advert.call() if own_advert.is_valid() else {}
	if post.is_empty() and not has_party: return
	var members: Array=[own]
	members.append_array(own_party)
	var total:=0
	for member in members: total+=int(member["elo"])
	_card({"players":members,"avg":roundi(float(total)/members.size()),
		"target":int(post.get("target",own_target)),"public":not post.is_empty(),
		"wanted":str(post.get("role","")),"radius":int(post.get("radius",0))},true)
	pinned_party.show()

func _render() -> void:
	_clear(rows); _clear(party); _clear(pager)
	_pin_party()
	var result: Array=[]; var eligible:=0; var closed:=0; var recruiting_count:=0
	var term:=query.text.strip_edges().to_lower(); var wanted:=role.get_item_text(role.selected)
	for g in groups:
		var recruiting:=_recruiting(g)
		recruiting_count+=int(recruiting)
		if not recruiting and not show_closed.button_pressed: continue
		var allowed: bool=_can_join(g)
		if format_filter.selected>0 and _target(g)!=format_filter.selected+1: continue
		if available.button_pressed and not allowed: continue
		var avg:=int(g["avg"])
		match elo_filter.selected:
			1: if avg>=1000: continue
			2: if avg<1000 or avg>=1500: continue
			3: if avg<1500 or avg>=2000: continue
			4: if avg<2000: continue
			5: if not bool(g.get("compatible",allowed)): continue
		if role.selected>0:
			if recruiting:
				if str(g.get("wanted",""))!=wanted: continue
			elif not g["players"].any(func(p): return str(p.get("role",""))==wanted): continue
		if not term.is_empty() and not g["players"].any(func(p): return str(p["name"]).to_lower().contains(term)): continue
		eligible+=int(allowed)
		closed+=int(not recruiting)
		result.append(g)
	result.sort_custom(func(a,b):
		var aa: bool=_can_join(a)
		var bb: bool=_can_join(b)
		if aa!=bb: return aa
		if _recruiting(a)!=_recruiting(b): return _recruiting(a)
		return _score(a)<_score(b) if _score(a)!=_score(b) else str(a["id"])<str(b["id"]))
	summary.text="Набирают игроков: %d    ·    Доступно тебе: %d"%[result.size()-closed,eligible]
	if pinned_party.visible: summary.text="Другие пати    ·    "+summary.text
	if show_closed.button_pressed:
		summary.text+="    ·    Только доступные" if available.button_pressed else "    ·    Без набора: %d"%closed
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var pages:=maxi(1,ceili(float(result.size())/PAGE_SIZE))
	page=clampi(page,0,pages-1)
	for g in result.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE): _card(g)
	if pages>1:
		_button(pager,"‹ Назад",func(): _go_page(page-1)).disabled=page==0
		_label(pager,"%d / %d"%[page+1,pages],15,MUTED,true)
		_button(pager,"Далее ›",func(): _go_page(page+1)).disabled=page>=pages-1
	if result.is_empty():
		var empty:=_box(rows)
		var detail:="Нет подходящих пати. Измени фильтры."
		if pinned_party.visible and groups.is_empty():
			detail="Сейчас нет других активных пати."
		elif groups.is_empty():
			detail="Сейчас нет активных пати. Проверь список позже."
		elif recruiting_count==0 and not show_closed.button_pressed and not available.button_pressed:
			detail="Другие пати сейчас не ищут игроков." if pinned_party.visible else "Сейчас никто не ищет игроков."
			detail+=" Включи «Показывать пати без набора», чтобы посмотреть составы."
		elif available.button_pressed:
			detail="Тебе пока некуда подать заявку с этими фильтрами. Отключи «Только доступные», чтобы увидеть другие пати."
		var message:=_label(empty,detail,18,MUTED)
		message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_label(party,"МОЯ ПАТИ",13,ORANGE,true); _label(party,"%d из %d участников"%[own_party.size()+1,own_target],23,INK,true)
	_slots(party,own_party.size()+1,own_target)
	if guest_caption.is_valid(): captain_text=str(guest_caption.call())
	if not captain_text.is_empty():
		var captain:=_label(party,captain_text,13,ORANGE,true)
		captain.name="NpcPartyCaptainStatus"
		captain.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if not demo and guest_ready_control.is_valid():
			var ready_button := guest_ready_control.call() as Button
			if is_instance_valid(ready_button):
				ready_button.disabled=ready_button.disabled or controls_locked or join_pending
				party.add_child(ready_button)
	if has_party and not demo:
		var leave := _button(party,"Покинуть пати",func(): leave_requested.emit())
		leave.name="LinkLFGLeaveParty"
		leave.disabled=controls_locked or join_pending
		leave.add_theme_stylebox_override("normal",_skin(Color("#322322"),Color("#bd624c"),8))
		leave.add_theme_color_override("font_color",Color("#ffb8a4"))
		if not leave_hint.is_empty():
			var leave_note:=_label(party,leave_hint,13,GOLD)
			leave_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if not own.is_empty(): _person(party,own,48)
	for p in own_party: _person(party,p)
	if captain_builder.is_valid() and is_instance_valid(captain_inbox):
		captain_builder.call(self,party,captain_inbox)
	else:
		for i in range(maxi(0,own_target-1-own_party.size())):
			var empty:=_box(party,Color("#202020"),Color("#303030"),9); _label(empty,"+   Свободное место",14,MUTED)
	if not demo:
		_button(party,"К лобби FACEIT",func(): lobby_requested.emit(),not own_party.is_empty()).disabled=controls_locked
	_label(party,"ВАЖНО",12,ORANGE,true)
	var hint:=_label(party,"Капитан сравнит твой ELO со своим и со средним по пати. Важны роль и до 10 последних карт FACEIT за 28 дней. Без истории нет штрафа. Вступить можно с согласия всей пати.",14,MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func _refresh_captain_inbox() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or join_pending or captain_pending: return
	if captain_builder.is_valid() and is_instance_valid(captain_inbox):
		captain_builder.call(self,null,captain_inbox)

func _go_page(value: int) -> void:
	page=maxi(0,value)
	_render()
	filters_changed.emit(filter_state())

func _card(g: Dictionary, mine: bool=false) -> void:
	var reason:=str(g.get("reason",""))
	var target := _target(g)
	var allowed: bool=not mine and _can_join(g)
	var recruiting:=_recruiting(g)
	var full: bool=g["players"].size()>=target
	var card:=_box(pinned_party,Color("#241e1a"),Color("#855334"),10) if mine else _box(rows,Color("#202020"),Color("#4a3b32") if allowed else EDGE,10)
	if mine: card.name="LinkLFGMyParty"
	var line:=HFlowContainer.new(); line.add_theme_constant_override("h_separation",16); line.add_theme_constant_override("v_separation",6); card.add_child(line)
	var members:=VBoxContainer.new(); members.custom_minimum_size.x=220; members.size_flags_horizontal=Control.SIZE_EXPAND_FILL; members.add_theme_constant_override("separation",4); line.add_child(members)
	if mine:
		var title:=_label(members,"Моя пати",16,ORANGE,true)
		title.mouse_filter=Control.MOUSE_FILTER_PASS
		title.tooltip_text="Закреплено над списком. Фильтры и счётчики относятся к другим пати."
	for p in g["players"]: _person(members,p)
	var details:=VBoxContainer.new(); details.custom_minimum_size.x=190; details.size_flags_horizontal=Control.SIZE_EXPAND_FILL; details.add_theme_constant_override("separation",3); line.add_child(details)
	var phase:=str(g.get("phase","OPEN"))
	var format := "Дуо" if target==2 else "Трио"
	var state_text: String={"QUEUED":"В очереди","BREAK":"Перерыв","PLAYING":"В матче"}.get(phase,"")
	_label(details,format+" · "+state_text if not state_text.is_empty() else format,16,INK,true)
	_label(details,"%d из %d участников"%[g["players"].size(),target],13,MUTED)
	_label(details,"%d ELO · средний"%int(g["avg"]),15,ORANGE,true)
	if recruiting and not mine:
		var wanted := str(g["wanted"])
		var matched:=not wanted.is_empty() and wanted!="—" and wanted==str(own.get("role",""))
		var preference:="Твоя роль подходит: " if matched else "Желательно: "
		_label(details,preference+wanted,13,GREEN if matched else _role_color(wanted)).tooltip_text="Это пожелание капитана, а не обязательное условие отклика."
		if not demo and own.has("elo"):
			var delta:=int(own["elo"])-int(g["avg"])
			var difference:=("+" if delta>0 else "")+str(delta)
			var comparison:="Твой ELO равен среднему" if delta==0 else "Ты: %s ELO к среднему"%difference
			_label(details,comparison,13,GREEN if delta>0 else MUTED).tooltip_text="Сравнение с текущей пати. Более высокий ELO помогает, но не гарантирует вступление."
	if int(g.get("matches",0))>0: _label(details,"Матчей вместе: %d"%int(g["matches"]),13,MUTED)
	var capacity:=VBoxContainer.new(); capacity.custom_minimum_size.x=125; capacity.size_flags_vertical=Control.SIZE_SHRINK_CENTER; line.add_child(capacity)
	_slots(capacity,g["players"].size(),target)
	if not mine and recruiting: _label(capacity,"Набор: ещё %d мин."%int(g["left"]),13,MUTED).tooltip_text="Оставшееся время объявления в игровых минутах"
	var action:=VBoxContainer.new(); action.custom_minimum_size.x=205; action.size_flags_vertical=Control.SIZE_SHRINK_CENTER; line.add_child(action)
	if mine:
		if recruiting:
			_label(action,"Набор открыт",15,GREEN,true)
			var choice:=str(g["wanted"])
			var radius:=int(g["radius"])
			_label(action,"Любая роль" if choice.is_empty() else "Ищем: "+choice,13,INK)
			_label(action,"±%d ELO"%radius if radius>0 else "По правилам FACEIT",13,MUTED)
		elif guest_caption.is_valid():
			_label(action,"Полный состав" if full else "Ты в пати",15,INK,true)
			_label(action,"Составом управляет капитан",13,MUTED)
		else:
			_label(action,"Полный состав" if full else "Набор закрыт",15,MUTED,true)
			_label(action,"Ты капитан",13,ORANGE)
		return
	if not recruiting:
		_label(action,"Полный состав" if full else "Набор закрыт",15,MUTED,true)
		return
	_label(action,"● Можно откликнуться" if allowed else "Отклик недоступен",14,GREEN if allowed else INK,true)
	if not allowed:
		if reason.is_empty(): reason="Сначала заверши текущее действие."
		var reason_label:=_label(action,reason,13,GOLD)
		reason_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		return
	var b:=_button(action,"Откликнуться" if g["players"].size()+1>=target else "Вступить · ждём ещё",func():
		if _can_join(g) and not join_pending: join_requested.emit(g["players"].map(func(p): return p["id"])),true)
	b.name="LinkLFGJoin"
	b.disabled=join_pending
