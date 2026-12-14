extends RefCounted

# A read-only DM snapshot while the normal navigation is busy. No game
# state initialization, subscriptions, ranking recalculation or page swap.
const Contacts = preload("res://scripts/dm_contact_view.gd")
const Profile = preload("res://scripts/dm_profile_view.gd")
const Links = preload("res://scripts/link_faceit_connections.gd")
const Career = preload("res://scripts/dm_career.gd")
const Scores = preload("res://scripts/dm_view/scoreboard.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Studio = preload("res://scripts/dm_studio.gd")
const Art = preload("res://scripts/visual_assets.gd")

static func resolve(ui,id: String) -> Dictionary:
	if id.is_empty() or ui.career.is_empty(): return {}
	var person := Contacts.profile(ui.career,id)
	if person.is_empty(): return {}
	# Public DM identities do not disclose the owner of a FACEIT slot.
	if id!="you" and ui.faceit_workspace and ui.active_page=="PROFILE":
		if ui.profile_id!=id or not Links.person_fields_visible(ui.career,person): return {}
	return person

static func _nickname(c: Dictionary,id: String,person: Dictionary) -> String:
	if id!="you": return str(person["name"]).strip_edges()
	var accounts: Variant=c.get("faceit_accounts")
	var own: Variant=accounts.get("own") if accounts is Dictionary else null
	var active: Variant=own.get(accounts.get("active")) if own is Dictionary else null
	var nickname: Variant=active.get("name") if active is Dictionary else c.get("player_name")
	return str(nickname).strip_edges() if nickname is String and not nickname.strip_edges().is_empty() else "Ты"

static func _counters(record: Dictionary) -> Array:
	var result := []
	for field in ["minutes","k","d","hs"]:
		result.append(Career._whole(record.get(field)))
	if result[3]>result[1]: result[3]=-1
	return result

static func _totals(s: Dictionary,id: String) -> Dictionary:
	if id!="you":
		return {"title":"За карьеру в DM","values":_counters(Profile.entry(s,"npc_totals",id))}
	var saved: Variant=s.get("personal")
	if saved is Dictionary and not saved.is_empty():
		if Career._whole(saved.get("sessions"))==0: return {}
		return {"title":"Завершённые заходы","values":_counters(saved)}
	# Legacy history has limited retention. Do not initialize a career total
	# while the training session is in flight or present this as lifetime data.
	var history: Variant=s.get("history")
	if not history is Array or history.is_empty(): return {}
	var sum := [0,0,0,0]
	for row in history:
		if not row is Dictionary: return {}
		var counters := _counters(row)
		if counters.has(-1): return {}
		for i in 4: sum[i]+=int(counters[i])
	return {"title":"По сохранённым заходам: %d"%history.size(),"values":sum}

static func _number(n: int) -> String:
	return str(n) if n>=0 else "—"

static func _statistics(parent: Control,totals: Dictionary,narrow: bool) -> void:
	var values: Array=totals.get("values",[])
	if values.is_empty() or values.count(-1)==4:
		Studio.copy(parent,"В архиве пока нет общей статистики DM.",16,Studio.MUTE,false,true)
		return
	var minutes := int(values[0])
	var k := int(values[1])
	var d := int(values[2])
	var hs := int(values[3])
	var heading := Studio.line(parent)
	Studio.copy(heading,str(totals["title"]),17,Studio.INK,true,true)
	Studio.copy(heading,"Полных минут: "+_number(minutes),15,Studio.MUTE,false,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var grid := GridContainer.new()
	grid.columns=2 if narrow else 4
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	parent.add_child(grid)
	for pair in [["Фраги",_number(k)],["Смерти",_number(d)],["K/D",Scores.ratio(k,d)],["HS %",Scores.hs_percent(k,hs)]]:
		var amount := Studio.metric(grid,str(pair[0]),str(pair[1]),Studio.MINT if pair[0]=="K/D" else Studio.INK,22)
		amount.mouse_filter=Control.MOUSE_FILTER_PASS
		amount.tooltip_text="%s: %s"%[pair[0],pair[1]]
		if pair[0]=="HS %" and hs>=0: amount.tooltip_text+="\nФрагов в голову: %d"%hs
	var hints := PackedStringArray()
	if values.has(-1): hints.append("Часть данных не сохранилась.")
	if d==0: hints.append("Без смертей нет K/D.")
	if k==0: hints.append("Без фрагов нет HS %.")
	if not hints.is_empty(): Studio.copy(parent," ".join(hints),14,Studio.MUTE,false,true)

static func _days(parent: Control,detail: Dictionary) -> void:
	var dates: Array=detail["dates"]
	if dates.is_empty(): return
	var box := Studio.tile(parent,Studio.TILE,10)
	Studio.copy(box,"Последние дни в архиве DM",16,Studio.ICE,true,true)
	for i in mini(3,dates.size()):
		var stamp := int(dates[i])
		var values: Array=detail["days"][stamp]["total"]
		var line := Studio.line(box,6)
		Studio.copy(line,Calendar.date_text(stamp),14,Studio.INK,true,true)
		Studio.copy(line,"Фраги / смерти  %d / %d"%[int(values[1]),int(values[2])],14,Studio.INK,false,true)
		Studio.copy(line,"HS  "+Scores.hs_percent(int(values[1]),int(values[3])),14,Studio.MUTE,true,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if detail["incomplete"]:
		Studio.copy(box,"В архиве есть пропуски. Показаны только сохранённые результаты.",13,Studio.GOLD,false,true)

static func open(ui,id: String) -> void:
	if is_instance_valid(ui.get_node_or_null("QuickPlayerProfile")): return
	var person := resolve(ui,id)
	if person.is_empty(): return
	var c: Dictionary=ui.career
	var data: Variant=c.get("cybershoke")
	var s: Dictionary=data if data is Dictionary else {}
	var nickname := _nickname(c,id,person)
	var viewport: Vector2=ui.get_viewport_rect().size
	var totals := _totals(s,id)
	var values: Array=totals.get("values",[])
	var detail := Profile.detail(s,id,int(c.get("day",1)))
	var width := clampi(int(viewport.x)-30,1,710)
	var height := 275 if values.is_empty() or values.count(-1)==4 else 380
	var days := mini(3,detail["dates"].size())
	if days>0: height+=84+30*days
	if width<580: height+=114
	var target := Vector2i(width,clampi(int(viewport.y)-30,1,height))
	var dialog := Window.new()
	dialog.name="QuickPlayerProfile"
	dialog.title="CYBERSHOKE · "+nickname
	dialog.visible=false
	dialog.transient=true
	dialog.exclusive=true
	dialog.unresizable=true
	dialog.borderless=true
	var theme := Theme.new()
	theme.set_stylebox("embedded_border","Window",StyleBoxEmpty.new())
	theme.set_stylebox("embedded_unfocused_border","Window",StyleBoxEmpty.new())
	dialog.theme=theme
	ui.add_child(dialog)
	var close := func():
		if not is_instance_valid(dialog) or dialog.is_queued_for_deletion(): return
		dialog.hide()
		dialog.queue_free()
	dialog.close_requested.connect(close)
	dialog.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"):
			dialog.set_input_as_handled()
			close.call())
	var shell := PanelContainer.new()
	shell.name="DMPreviewSurface"
	dialog.add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_theme_stylebox_override("panel",Studio.slab(Studio.BG,Studio.MINT,14))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",10)
	shell.add_child(outer)
	var top := Studio.line(outer)
	Studio.copy(top,"CYBERSHOKE   /   ПРОФИЛЬ DM",15,Studio.MINT,true,true)
	var back := Button.new()
	back.name="DMPreviewClose"
	back.text="Закрыть"
	back.tooltip_text="Закрыть карточку (Esc)"
	back.custom_minimum_size=Vector2(112,38)
	back.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Studio.primary(back)
	back.pressed.connect(close)
	top.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",11)
	scroll.add_child(body)
	var identity := Studio.line(Studio.tile(body,Studio.SURFACE,11),12)
	var image := Art.account_avatar(c,"you") if id=="you" else Art.portrait(id)
	identity.add_child(Art.view(image,Vector2(72,72)))
	var caption := "Снимок на момент открытия, не счёт текущего сервера."
	if id!="you" and (person.has("retired_day") or bool(person.get("retired",false))): caption="Архивный профиль DM."
	Studio.title(identity,nickname,caption)
	_statistics(body,totals,target.x<580)
	_days(body,detail)
	Studio.copy(body,"Полный профиль можно открыть после завершения текущего занятия.",15,Studio.MUTE,false,true)
	dialog.popup_centered(target)
	back.grab_focus.call_deferred()
