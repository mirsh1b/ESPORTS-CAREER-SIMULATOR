extends RefCounted

const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const Design=preload("res://scripts/cyber_design.gd")
const Art=preload("res://scripts/visual_assets.gd")
const TIERS:=["","T1","T2","T3"]
const PREF:="hltv_club_picker_v1"

static func _name(club: Dictionary) -> String:
	return "#%d  ·  %s  ·  %s"%[int(club.get("rank",0)),str(club.get("name","")),str(club.get("tier",""))]

static func mount(ui,parent: Control,rankings: Array,selected: Dictionary,view: int) -> void:
	var trigger:=Sheet.dress(Button.new(),Sheet.SKY,-1,true)
	trigger.name="ClubHubPicker"
	trigger.text=_name(selected)+"  ▾"
	trigger.tooltip_text="Выбрать клуб · Текущий: "+str(selected["name"])
	trigger.alignment=HORIZONTAL_ALIGNMENT_LEFT
	trigger.custom_minimum_size.y=42
	trigger.add_theme_font_size_override("font_size",17)
	trigger.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Art.club_button(trigger,str(selected["tag"]),21)
	trigger.pressed.connect(_open.bind(ui,trigger,rankings,selected,view))
	parent.add_child(trigger)

static func _close(dialog: Window,trigger: Button) -> void:
	if not is_instance_valid(dialog) or dialog.is_queued_for_deletion(): return
	dialog.hide()
	dialog.get_parent().remove_child(dialog)
	dialog.queue_free()
	if is_instance_valid(trigger) and trigger.is_visible_in_tree(): trigger.grab_focus.call_deferred()

static func _open(ui, trigger: Button,rankings: Array,selected: Dictionary,view: int) -> void:
	if Sheet.locked(ui) or not is_instance_valid(trigger) or is_instance_valid(ui.get_node_or_null("ClubHubPickerDialog")): return
	var dialog:=Window.new()
	dialog.name="ClubHubPickerDialog"
	dialog.title="Выбор клуба"
	dialog.visible=false
	dialog.transient=true
	dialog.exclusive=true
	dialog.unresizable=true
	dialog.borderless=true
	dialog.theme=Design.page_theme("CLUBS")
	ui.add_child(dialog)
	var shell:=PanelContainer.new()
	dialog.add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_theme_stylebox_override("panel",Portal.surface(Sheet.DEEP,Sheet.EDGE,12))
	var body:=Sheet.column(shell,8)
	var top:=Sheet.row(body,6)
	Sheet.cell(ui,top,"Выбор клуба",-1,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,23)
	var close:=Sheet.action(ui,top,"Закрыть",_close.bind(dialog,trigger),Sheet.SKY)
	close.name="ClubHubPickerClose"
	close.tooltip_text="Закрыть окно (Esc)"
	close.custom_minimum_size.y=34
	dialog.close_requested.connect(_close.bind(dialog,trigger))
	var current:=str(selected["tag"])
	Sheet.note(ui,body,"Сейчас: "+_name(selected))
	var search:=LineEdit.new()
	search.name="ClubHubPickerSearch"
	search.placeholder_text="Название клуба или тег"
	search.tooltip_text="Поиск по названию и тегу. Стрелка вниз — в список, Enter — открыть первый клуб."
	search.clear_button_enabled=true
	search.max_length=64
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size.y=36
	search.add_theme_font_size_override("font_size",16)
	body.add_child(search)
	var preferences: Dictionary=ui.get_meta(PREF,{})
	var state: Dictionary={"tier":str(preferences.get("tier","")),"q":"","first":null,"jump":null,"closing":false}
	if not state["tier"] in TIERS: state["tier"]=""
	var rail:=Sheet.flow(body,6)
	var counts:=Sheet.cell(ui,body,"",-1,Sheet.SKY,true,HORIZONTAL_ALIGNMENT_LEFT,14)
	counts.name="ClubHubPickerCount"
	var scroll:=ScrollContainer.new()
	scroll.name="ClubHubPickerScroll"
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	body.add_child(scroll)
	var list:=Sheet.column(scroll,3)
	list.name="ClubHubPickerList"
	var render:=func():
		_render(ui,dialog,trigger,list,scroll,counts,rankings,current,view,state,rail)
	for tier in TIERS:
		var select:=func():
			state["tier"]=tier
			ui.set_meta(PREF,{"tier":tier})
			render.call()
		var b:=Sheet.action(ui,rail,"Все" if tier.is_empty() else tier,select,Sheet.SKY,55,state["tier"]==tier)
		b.name="ClubHubPickerTier_"+("ALL" if tier.is_empty() else tier)
		b.set_meta("picker_tier",tier)
		b.tooltip_text="Любой уровень" if tier.is_empty() else "Уровень "+tier
		b.custom_minimum_size.y=31
	search.text_changed.connect(func(value: String):
		state["q"]=value
		render.call())
	search.text_submitted.connect(func(_value: String):
		var first: Button=state.get("first")
		if is_instance_valid(first): first.pressed.emit())
	dialog.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"):
			dialog.set_input_as_handled()
			_close(dialog,trigger)
		elif event.is_action_pressed("ui_down") and search.has_focus():
			var first: Button=state.get("first")
			if is_instance_valid(first):
				dialog.set_input_as_handled()
				first.grab_focus())
	render.call()
	var viewport: Vector2=ui.get_viewport_rect().size
	dialog.popup_centered(Vector2i(maxi(290,mini(580,int(viewport.x)-30)),maxi(260,mini(540,int(viewport.y)-44))))
	search.grab_focus.call_deferred()

static func _matches(rows: Array,query: String,tier: String) -> Array[Dictionary]:
	var selected: Array[Dictionary]=[]
	var needle:=query.strip_edges().to_lower()
	var known: Dictionary={}
	for club in rows:
		if not club is Dictionary: continue
		var id:=str(club.get("tag",""))
		var name:=str(club.get("name",""))
		if id.is_empty() or name.is_empty() or known.has(id): continue
		known[id]=true
		if not tier.is_empty() and str(club.get("tier",""))!=tier: continue
		if not needle.is_empty() and not id.to_lower().contains(needle) and not name.to_lower().contains(needle): continue
		selected.append(club)
	return selected

static func _render(ui,dialog: Window,trigger: Button,list: VBoxContainer,scroll: ScrollContainer,counts: Label,rankings: Array,current: String,view: int,state: Dictionary,rail: HFlowContainer) -> void:
	for control in list.get_children():
		list.remove_child(control)
		control.queue_free()
	state["first"]=null
	state["jump"]=null
	var tier:=str(state["tier"])
	for b in rail.get_children():
		if b is Button and b.has_meta("picker_tier"):
			Sheet.dress(b,Sheet.SKY,55,str(b.get_meta("picker_tier"))==tier)
			b.custom_minimum_size.y=31
	var matched:=_matches(rankings,str(state["q"]),tier)
	counts.text="Клубов: %d / %d"%[matched.size(),rankings.size()]
	counts.tooltip_text=counts.text
	if matched.is_empty():
		Sheet.note(ui,list,"Клубы не найдены. Проверь название или выбери «Все».")
		return
	if is_instance_valid(scroll): scroll.set_deferred("scroll_vertical",0)
	for club in matched:
		var id:=str(club["tag"])
		var picked:=id==current
		var title:=_name(club)+("  ·  Текущий" if picked else "")
		var b:=Sheet.action(ui,list,title,_select.bind(ui,dialog,trigger,id,current,view,state),Sheet.SKY,-1,picked)
		b.name="ClubHubChoice_"+id.sha256_text().left(16)
		b.custom_minimum_size.y=35
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text=title
		b.set_meta("club_tag",id)
		Art.club_button(b,id,21)
		if not is_instance_valid(state["first"]): state["first"]=b
		if picked: state["jump"]=b
	if is_instance_valid(state["jump"]) and str(state["q"]).is_empty():
		_keep_visible.call_deferred(weakref(scroll),weakref(state["jump"]))

static func _keep_visible(owner: WeakRef,row: WeakRef) -> void:
	var scroll:=owner.get_ref() as ScrollContainer
	var target:=row.get_ref() as Control
	if is_instance_valid(scroll) and is_instance_valid(target) and scroll.is_ancestor_of(target):
		scroll.ensure_control_visible(target)

static func _select(ui,dialog: Window,trigger: Button,id: String,current: String,view: int,state: Dictionary) -> void:
	if bool(state["closing"]) or Sheet.locked(ui) or ui.active_page!="CLUBS" or not is_instance_valid(dialog): return
	state["closing"]=true
	_close(dialog,trigger)
	if id!=current: Callable(ui,"_open_club_page").call_deferred(id,view)
