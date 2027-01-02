extends "res://scripts/career_modal.gd"
## Native, draft-only topic picker. All gameplay goes through the original composer.
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const OverlayType = preload("res://scripts/ui_text_readability.gd")
const Design = preload("res://scripts/faceit_social_design.gd")
const Icons = preload("res://scripts/link_visuals.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Portal = preload("res://scripts/faceit_portal.gd")
const Catalog = preload("res://scripts/social_dialogue_catalog.gd")
const ACC := Color("#ff752e")
const PURPLE := Color("#bca1ff")
const FG := Color("#f4f4f4")
const SUB := Color("#a8a8ad")
var host: Control
var composer: LineEdit
var peer_id := ""
var peer: Dictionary
var presence := ""
var relationship := ""
var trust := 40
var link_mode := false
var groups: Array
var category := 0
var selected: Dictionary = {}
var sidebar: VBoxContainer
var grid: GridContainer
var search: LineEdit
var title_label: Label
var count_label: Label
var hint: Label
var draft: Label
var commit: Button
var variant_row: HBoxContainer
var variant_count: Label
var variant_prev: Button
var variant_next: Button
var variant_index := 0
var card_scroll: ScrollContainer
var _cards: Array[Button] = []
var _category_buttons: Array[Button] = []
var _search_index: Array=[]
var _search_timer: Timer
var _render_key := ""
var _selected_button: Button
var _styleboxes: Dictionary={}

static func open(ui, id: String, input: LineEdit, profile: Dictionary, status_text: String, relation_text: String, trust_value: int, suggestions: Array, on_link: bool=false) -> void:
	if not is_instance_valid(input) or not input.editable or is_instance_valid(ui.get_node_or_null("SocialDialogueMenu")): return
	var modal = load("res://scripts/social_dialogue_menu.gd").new()
	modal.name="SocialDialogueMenu"
	modal.host=ui
	modal.composer=input
	modal.peer_id=id
	modal.peer=profile.duplicate()
	modal.presence=status_text
	modal.relationship=relation_text
	modal.trust=clampi(trust_value,0,100)
	modal.link_mode=on_link
	if on_link and preload("res://scripts/club_scout_staff.gd").is_scout(id):
		modal.groups=preload("res://scripts/club_scout_chat.gd").TOPICS.duplicate(true)
	else:
		modal.groups=Catalog.groups(suggestions,on_link,input.get_meta("private_catalogue",{}))
	ui.add_child(modal)
	modal.popup_centered()

func _accent() -> Color:
	return PURPLE if link_mode else ACC

func _skin(bg: Color, edge: Color, x: float=12, y: float=8) -> StyleBoxFlat:
	var s:=Design.skin(bg,edge,x,y)
	s.set_corner_radius_all(8)
	return s

func _label(parent: Control, value: String, points: int, color: Color=FG, strong: bool=false) -> Label:
	var l:=Design.caption(host,value,points,color,strong)
	l.add_theme_font_override("font",OverlayType.overlay_font(strong))
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	parent.add_child(l)
	return l

func _v(parent: Control, gap: int=8) -> VBoxContainer:
	var b:=VBoxContainer.new()
	b.add_theme_constant_override("separation",gap)
	parent.add_child(b)
	return b

func _h(parent: Control, gap: int=10) -> HBoxContainer:
	var b:=HBoxContainer.new()
	b.add_theme_constant_override("separation",gap)
	parent.add_child(b)
	return b

func _space(parent: Control) -> void:
	var c:=Control.new()
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(c)

func _style(b: Button, active: bool=false) -> void:
	if not b.has_meta("dialogue_style_ready"):
		Design.action(b)
		b.add_theme_font_override("font",OverlayType.overlay_font())
		b.set_meta("dialogue_style_ready",true)
	var accent:=_accent()
	if _styleboxes.is_empty():
		_styleboxes={"normal":_skin(Color("#292538") if link_mode else Color("#222222"),Color("#39344e") if link_mode else Color("#343434"),12,8),"active":_skin(Color("#30243e") if link_mode else Color("#33251c"),accent,12,8),"hover":_skin(Color("#303030"),accent,12,8),"pressed":_skin(Color("#33303a"),accent,12,8)}
	b.add_theme_stylebox_override("normal",_styleboxes["active" if active else "normal"])
	b.add_theme_stylebox_override("hover",_styleboxes["hover"])
	b.add_theme_stylebox_override("pressed",_styleboxes["pressed"])
	b.add_theme_color_override("font_color",accent if active else FG)
	b.add_theme_font_size_override("font_size",19)

func _ready() -> void:
	layer=120
	process_mode=Node.PROCESS_MODE_ALWAYS
	hide()
	_screen=Control.new()
	_screen.name="ModalScreen"
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter=Control.MOUSE_FILTER_STOP
	_screen.theme=Portal.platform_theme()
	var dim:=ColorRect.new()
	dim.color=Color(0,0,0,0.68)
	_screen.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_panel=PanelContainer.new()
	_panel.name="ModalPanel"
	_screen.add_child(_panel)
	var shell:=_skin(Color("#1c1a28") if link_mode else Color("#191919"),_accent().darkened(0.25),22,18)
	shell.shadow_color=Color(0,0,0,0.55)
	shell.shadow_size=22
	shell.shadow_offset=Vector2(0,8)
	shell.border_width_top=3
	_panel.add_theme_stylebox_override("panel",shell)
	var root:=_v(_panel,8)
	var top:=_h(root,12)
	var headings:=_v(top,2)
	headings.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_label(headings,("LINK" if link_mode else "FACEIT")+"  /  СОЦИАЛЬНЫЕ ДЕЙСТВИЯ",13,_accent(),true)
	_label(headings,"О чём поговорим?",30,FG,true)
	var close:=Button.new()
	close.text="×"
	_style(close)
	close.tooltip_text="Закрыть"
	close.custom_minimum_size=Vector2(46,46)
	top.add_child(close)
	_safe_button=close
	close.pressed.connect(_cancel)
	var person:=PanelContainer.new()
	person.add_theme_stylebox_override("panel",_skin(Color("#282433") if link_mode else Color("#222222"),Color("#41394f") if link_mode else Color("#383838"),13,10))
	root.add_child(person)
	var ph:=_h(person,12)
	ph.add_child(Icons.avatar(Art.avatar(peer_id) if link_mode else Art.account_avatar(host.career,peer_id),56,Color("#8993a2")))
	var info:=_v(ph,2)
	var nick:=_label(info,str(peer.get("name","")),22,FG,true)
	nick.clip_text=true
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var rank:=_h(info,8)
	if not link_mode: Design.rank_line(host,rank,int(peer.get("elo",650)),22,true)
	_label(rank,presence,15,SUB)
	var rel:=_v(ph,3)
	_label(rel,relationship,13,Color("#a6d45f"),true)
	_label(rel,"Доверие %d / 100"%trust,17,FG,true)
	var bar:=ProgressBar.new()
	bar.max_value=100
	bar.value=trust
	bar.show_percentage=false
	bar.custom_minimum_size=Vector2(175,5)
	bar.add_theme_stylebox_override("background",_skin(Color("#3b3b3b"),Color("#3b3b3b"),0,0))
	bar.add_theme_stylebox_override("fill",_skin(Color("#65cf9a"),Color("#65cf9a"),0,0))
	rel.add_child(bar)
	var mid:=_h(root,16)
	mid.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var side:=_v(mid,5)
	side.custom_minimum_size.x=336
	_label(side,"КАТЕГОРИИ",14,SUB,true)
	var side_scroll:=ScrollContainer.new()
	side_scroll.follow_focus=true
	side_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(side_scroll)
	sidebar=_v(side_scroll,5)
	sidebar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var small:=_label(side,"Можно написать своими словами.",15,SUB)
	small.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var split:=ColorRect.new()
	split.color=Color("#363636")
	split.custom_minimum_size.x=1
	mid.add_child(split)
	var right:=_v(mid,8)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var head:=_h(right,8)
	title_label=_label(head,"",25,FG,true)
	_space(head)
	count_label=_label(head,"",14,SUB)
	hint=_label(right,"",15,SUB)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	search=LineEdit.new()
	search.placeholder_text="Поиск тем и формулировок…"
	search.clear_button_enabled=true
	search.custom_minimum_size.y=44
	search.add_theme_font_size_override("font_size",17)
	search.add_theme_font_override("font",OverlayType.overlay_font())
	search.add_theme_stylebox_override("normal",_skin(Color("#181620") if link_mode else Color("#141414"),Color("#484053") if link_mode else Color("#393939"),10,6))
	search.add_theme_stylebox_override("focus",_skin(Color("#181620") if link_mode else Color("#141414"),_accent(),10,6))
	right.add_child(search)
	_search_index=Catalog.search_index(groups)
	_search_timer=Timer.new()
	_search_timer.one_shot=true
	_search_timer.wait_time=0.12
	add_child(_search_timer)
	_search_timer.timeout.connect(_rebuild_cards)
	search.text_changed.connect(func(_value: String):
		selected={}
		variant_index=0
		if is_instance_valid(_selected_button): _style(_selected_button,false)
		_selected_button=null
		_refresh_draft()
		_search_timer.start())
	card_scroll=ScrollContainer.new()
	card_scroll.follow_focus=true
	card_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	card_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(card_scroll)
	grid=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card_scroll.add_child(grid)
	var footer:=PanelContainer.new()
	footer.add_theme_stylebox_override("panel",_skin(Color("#272238") if link_mode else Color("#211d19"),Color("#5a4f7b") if link_mode else Color("#55402d"),13,11))
	root.add_child(footer)
	var foot:=_h(footer,14)
	var col:=_v(foot,4)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_label(col,"ЧЕРНОВИК РЕПЛИКИ",16,_accent(),true)
	draft=_label(col,"Выбери тему общения",19,FG,true)
	draft.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	variant_row=_h(col,14)
	variant_prev=Button.new()
	variant_prev.text="‹ Назад"
	variant_prev.tooltip_text="Предыдущая формулировка"
	_style(variant_prev)
	variant_prev.custom_minimum_size=Vector2(112,40)
	variant_row.add_child(variant_prev)
	variant_prev.pressed.connect(_step_variant.bind(-1))
	variant_count=_label(variant_row,"",17,FG)
	variant_next=Button.new()
	variant_next.text="Далее ›"
	variant_next.tooltip_text="Следующая формулировка"
	_style(variant_next)
	variant_next.custom_minimum_size=Vector2(112,40)
	variant_row.add_child(variant_next)
	variant_next.pressed.connect(_step_variant.bind(1))
	variant_row.hide()
	var note:=_label(col,"Текст можно изменить перед отправкой.",16,SUB)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	commit=Button.new()
	commit.text="В черновик"
	commit.name="PrivateTopicDraft"
	if link_mode: preload("res://scripts/link_workspace_ui.gd").action(commit,true,"ARROW")
	else: Design.action(commit,true,"ARROW")
	commit.custom_minimum_size=Vector2(200,50)
	commit.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	commit.add_theme_font_override("font",OverlayType.overlay_font(true))
	commit.add_theme_font_size_override("font_size",17)
	foot.add_child(commit)
	commit.pressed.connect(_insert)
	var lower:=_h(root,8)
	_label(lower,"Собеседник сам решает, когда и как ответить.",16,SUB)
	_space(lower)
	_label(lower,"Esc — закрыть",16,SUB)
	for i in range(groups.size()):
		var entry: Dictionary=groups[i]
		var b:=Button.new()
		b.text=str(entry["title"])
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		_style(b,i==category)
		b.custom_minimum_size.y=46
		Icons.decorate(b,str(entry["icon"]),_accent(),19)
		b.tooltip_text="%s · тем: %d"%[entry["title"],entry["rows"].size()]
		sidebar.add_child(b)
		_category_buttons.append(b)
		b.pressed.connect(_choose_category.bind(i))
	_screen.resized.connect(_schedule_layout)
	_panel.resized.connect(_center_panel)
	visibility_changed.connect(_on_visibility)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	canceled.connect(queue_free)
	_on_visibility()
	_choose_category(0)
	_schedule_layout()

func _layout() -> void:
	_layout_pending=false
	if not is_instance_valid(_screen) or not is_instance_valid(_panel): return
	var available:=_screen.size
	if available.x<=0 or available.y<=0: available=get_viewport().get_visible_rect().size
	_panel.size=Vector2(minf(1540,available.x-48),minf(990,available.y-40))
	grid.columns=1 if _panel.size.x<1130 or _cards.is_empty() else 2
	_center_panel()

func _choose_category(index: int) -> void:
	category=index
	selected={}
	variant_index=0
	_selected_button=null
	_search_timer.stop()
	search.set_text("")
	_search_timer.stop()
	_render_key=""
	for i in range(_category_buttons.size()):
		_style(_category_buttons[i],i==index)
		_category_buttons[i].custom_minimum_size.y=46
	_rebuild_cards()
	_refresh_draft()

func _rebuild_cards() -> void:
	var value:=Catalog.normalize(search.text)
	var key: String="category:"+str(category) if value.is_empty() else "search:"+value
	if key==_render_key: return
	_render_key=key
	_selected_button=null
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	_cards.clear()
	var rows: Array=groups[category]["rows"] if value.is_empty() else Catalog.search_indexed(_search_index,value)
	title_label.text=str(groups[category]["title"]) if value.is_empty() else "Результаты поиска"
	hint.text="Выбери тему. Другие формулировки доступны в черновике."
	if str(groups[category]["title"])=="По ситуации" and value.is_empty(): hint.text="Вопросы для этого разговора. Выбери один, чтобы посмотреть текст."
	if str(groups[category]["title"])=="Связь и ответы" and value.is_empty(): hint.text="Контакты раскрываются только добровольно. Просьба сама по себе не добавляет доверия."
	count_label.text="Тем: %d"%rows.size()
	grid.columns=1 if _panel.size.x<1130 or rows.is_empty() else 2
	grid.size_flags_vertical=Control.SIZE_EXPAND_FILL if rows.is_empty() else Control.SIZE_SHRINK_BEGIN
	for entry in rows:
		var row: Dictionary=entry
		var b:=Button.new()
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_style(b,false)
		b.custom_minimum_size.y=80
		b.accessibility_name="%s. %s"%[row["title"],row["text"]]
		b.tooltip_text=str(row["text"])
		grid.add_child(b)
		_cards.append(b)
		var line:=HBoxContainer.new()
		b.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left=13
		line.offset_right=-13
		line.offset_top=8
		line.offset_bottom=-8
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var glyph:=Art.view(Icons.icon("MESSAGES"),Vector2(25,25))
		glyph.modulate=_accent().lerp(SUB,0.42)
		glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
		glyph.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		line.add_child(glyph)
		var tx:=_v(line,2)
		tx.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tx.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tx.alignment=BoxContainer.ALIGNMENT_CENTER
		var label:=_label(tx,str(row["title"]),20,FG,true)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var phrase:=_label(tx,str(row["text"]),18,Color("#c1bed0") if link_mode else Color("#c1c2c7"))
		phrase.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		InterfaceUI.fit_anchored_button(b,line,Vector2(26,16))
		var arrow:=_label(line,"›",22,SUB,true)
		arrow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_select.bind(row,b))
	if rows.is_empty():
		hint.text="Попробуй другое слово или вернись к выбранной категории."
		var center:=CenterContainer.new()
		center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		center.size_flags_vertical=Control.SIZE_EXPAND_FILL
		grid.add_child(center)
		var empty:=_v(center,12)
		_label(empty,"Ничего не найдено",22,FG,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var reset:=Button.new()
		reset.name="ResetDialogueSearch"
		reset.text="Очистить поиск"
		_style(reset,true)
		reset.custom_minimum_size=Vector2(320,48)
		empty.add_child(reset)
		reset.pressed.connect(func():
			search.grab_focus()
			_choose_category(category))
	card_scroll.set_deferred("scroll_vertical",0)

func _select(row: Dictionary, button: Button) -> void:
	# Ignore stale cards while the debounced search is awaiting its refresh.
	if not _search_timer.is_stopped(): return
	selected=row
	variant_index=0
	if is_instance_valid(_selected_button) and _selected_button!=button: _style(_selected_button,false)
	_selected_button=button
	_style(button,true)
	_refresh_draft()

func _selected_text() -> String:
	if selected.is_empty(): return ""
	var variants: Array=selected.get("variants",[selected.get("text","")])
	return str(variants[clampi(variant_index,0,variants.size()-1)]) if not variants.is_empty() else str(selected.get("text",""))

func _step_variant(step: int) -> void:
	var variants: Array=selected.get("variants",[])
	if variants.size()<2: return
	variant_index=posmod(variant_index+step,variants.size())
	_refresh_draft()

func _refresh_draft() -> void:
	var variants: Array=selected.get("variants",[])
	variant_row.visible=variants.size()>1
	variant_count.text="Формулировка %d / %d"%[variant_index+1,variants.size()]
	draft.text="Выбери тему общения" if selected.is_empty() else _selected_text()
	commit.disabled=selected.is_empty()
	commit.text="Заменить черновик" if is_instance_valid(composer) and not composer.text.strip_edges().is_empty() else "В черновик"

func _insert() -> void:
	if selected.is_empty() or not is_instance_valid(host) or not is_instance_valid(composer):
		_cancel()
		return
	var valid: bool=composer.editable and composer.is_visible_in_tree() and host.active_page=="SOCIAL" and not host.match_busy and not host.activity_busy and not host.planner_running
	if link_mode: valid=valid and not host.faceit_workspace and host.social_tab=="LINK_DM" and host.link_dm_peer==peer_id
	else: valid=valid and host.faceit_workspace and host.social_tab in ["FRIENDS","MESSAGES"] and host.social_contact_id==peer_id
	if valid:
		var phrase := _selected_text()
		preload("res://scripts/private_thread_ui.gd").draft(composer,phrase)
	_cancel()
	if valid: composer.grab_focus.call_deferred()

# Keep the normal GUI tab traversal (including search) and inherited focus trap.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()
