extends RefCounted

# A closed session is an immutable receipt. Build the detail view only on
# request. Its lifetime follows the current page; no timers or activity changes.
const Studio = preload("res://scripts/dm_studio.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Score = preload("res://scripts/dm_view/scoreboard.gd")
const Report = preload("res://scripts/dm_session_report.gd")
const Clock = preload("res://scripts/dm_session_clock.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Compare = preload("res://scripts/dm_comparison.gd")
const FOCUS_KEY := &"dm_personal_refresh_focus"
const NAMES := {"aim":"Аим","reaction":"Реакция","crosshair":"Прицел","movement":"Движение","spray":"Спрей","positioning":"Позиция"}

static func visit_stamp(session: Dictionary) -> String:
	var stamp := str(session.get("start","")).strip_edges()
	if not stamp.is_empty(): return stamp
	var day := int(session.get("day",0))
	return Calendar.date_text(day) if day>0 else "—"

# Keep plain keys only across a synchronous clock refresh of this tab.
# An ordinary navigation or a different career starts from the latest visit.
static func refresh_focus(ui,host: Control) -> Dictionary:
	var focus := {}
	if ui.has_meta(FOCUS_KEY):
		var pending: Variant=ui.get_meta(FOCUS_KEY)
		ui.remove_meta(FOCUS_KEY)
		if ui.get("live_page_refreshing")==true and pending is Dictionary:
			focus=pending
	var career: Dictionary=ui.career
	var viewer := Compare.viewer(career)
	var remember := func():
		if focus.is_empty() or not is_instance_valid(ui) or ui.get("live_page_refreshing")!=true: return
		if ui.active_page!="CYBERSHOKE" or ui.dm_tab!="PERSONAL" or not is_same(ui.career,career): return
		if Compare.viewer(ui.career)==viewer: ui.set_meta(FOCUS_KEY,focus)
	host.tree_exiting.connect(remember,Object.CONNECT_ONE_SHOT)
	return focus

static func _visit_key(session: Dictionary) -> Array:
	var serial := int(session.get("live_visit",0))
	var day := int(session.get("day",0))
	var start := str(session.get("start","")).strip_edges()
	if serial>0: return ["live",serial,day,start]
	# Old and scheduled sessions have no serial. Never use row index or a
	# nickname. Invalid/ambiguous stamps cannot identify a retained receipt.
	if day<1 or start.is_empty(): return []
	return ["classic",day,start,str(session.get("map_id",session.get("server",""))),
		int(session.get("minutes",-1)),int(session.get("k",-1)),int(session.get("d",-1)),int(session.get("hs",-1))]

static func restore_history(tree: Tree,head: TreeItem,focus: Dictionary) -> bool:
	var wanted: Variant=focus.get("visit")
	var exact: TreeItem=null
	if wanted is Array and not wanted.is_empty():
		var item := head.get_first_child()
		while item!=null:
			var source: Variant=item.get_metadata(0)
			if source is Dictionary and _visit_key(source)==wanted:
				if exact!=null:
					exact=null
					break
				exact=item
			item=item.get_next()
	var expired: bool=wanted!=null and exact==null
	if exact!=null:
		exact.select(0)
		tree.scroll_to_item(exact,true)
	else:
		focus.erase("visit")
		if head.get_first_child()!=null: head.get_first_child().select(0)
	tree.item_selected.connect(func():
		var choice := tree.get_selected()
		if choice==null: return
		var source: Variant=choice.get_metadata(0)
		if source is Dictionary: focus["visit"]=_visit_key(source))
	return expired

static func selected_visit(ui,tree: Tree) -> void:
	if not is_instance_valid(tree) or not tree.is_inside_tree(): return
	var item := tree.get_selected()
	if item==null: return
	var entry: Variant = item.get_metadata(0)
	if entry is Dictionary: open_visit(ui,entry)

static func open_visit(ui,session: Dictionary) -> void:
	if session.is_empty() or not is_instance_valid(ui): return
	var host: Control = ui.page_container
	if not is_instance_valid(host) or not host.is_inside_tree() or host.has_node("DMVisitReport"): return
	var room := host.get_viewport_rect().size
	var area := Vector2i(mini(770,int(room.x*0.93)),mini(735,int(room.y*0.88)))
	var dialog := AcceptDialog.new()
	dialog.name = "DMVisitReport"
	dialog.title = "CYBERSHOKE   /   Отчёт о тренировке"
	dialog.ok_button_text = "Закрыть"
	dialog.exclusive = true
	dialog.add_theme_stylebox_override("panel",Studio.slab(Studio.BG,Studio.EDGE,10))
	Studio.primary(dialog.get_ok_button())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	host.add_child(dialog)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	dialog.add_child(scroll)
	var sheet := VBoxContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_constant_override("separation",8)
	scroll.add_child(sheet)
	var compact := area.x<580
	_overview(sheet,session,compact)
	_practice(sheet,session)
	_records(sheet,session)
	_weapons(sheet,session,DM.tier(ui.career)!="FREE")
	dialog.popup_centered(area)

static func _overview(sheet: Control,session: Dictionary,compact: bool) -> void:
	var box := Studio.tile(sheet,Color("#102c2c"),14,Color("#236661"))
	Studio.copy(box,visit_stamp(session),14,Studio.MUTE,true,true)
	var line := Studio.line(box,8)
	Studio.copy(line,DM.Maps.history_label(session),23,Studio.INK,true,true)
	var ticks := Clock.measured(session)
	var minutes := maxi(0,int(session.get("minutes",0)))
	var whole_only := ticks<0 and minutes>0 and not session.has("live_visit")
	var unknown_time := not whole_only and (ticks<=0 or ticks<minutes*Clock.MINUTE)
	var elapsed := Clock.session_time(session)
	if whole_only: ticks=minutes*Clock.MINUTE
	elif unknown_time:
		ticks=-1
		elapsed="≥ %d мин"%minutes if minutes>0 else "—"
	var duration := Studio.copy(line,elapsed,23,Studio.MINT,true)
	duration.name = "DMVisitTime"
	var target := int(session.get("target_minutes",0))
	var reason := Report.end_text(session)
	if target>0: reason += "   ·   Лимит: %d мин"%target
	Studio.copy(box,reason,15,Studio.INK,false,true)
	var k := int(session.get("k",-1))
	var d := int(session.get("d",-1))
	var hs := int(session.get("hs",-1))
	var grid := GridContainer.new()
	grid.columns = 2 if compact else 4
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	box.add_child(grid)
	var pair := "%d / %d"%[k,d] if k>=0 and d>=0 else "—"
	Studio.metric(grid,"Фраги / смерти",pair,Studio.INK,21)
	Studio.metric(grid,"K/D",Score.ratio(k,d),Studio.MINT,21)
	Studio.metric(grid,"В голову",Score.hs_percent(k,hs),Studio.ICE,21)
	Studio.metric(grid,"Фраги/мин",Clock.per_minute(k,ticks),Studio.INK,21)
	var notes: Array[String] = []
	if k>0 and hs>=0 and hs<=k: notes.append("В голову: %d из %d"%[hs,k])
	if d==0: notes.append("Без смертей K/D не считается")
	if unknown_time: notes.append("Точное время не сохранилось. Темп не рассчитывается")
	elif whole_only: notes.append("Темп по полным минутам")
	elif ticks<Clock.MINUTE: notes.append("Темп по неполной минуте")
	if not notes.is_empty(): Studio.copy(box,"   ·   ".join(notes),14,Studio.MUTE,false,true)

static func _practice(sheet: Control,session: Dictionary) -> void:
	var box := Studio.tile(sheet)
	var header := Studio.line(box)
	Studio.copy(header,"Развитие",18,Studio.INK,true,true)
	if session.has("energy"): Studio.copy(header,"Потрачено энергии: %d"%int(session["energy"]),14,Studio.MUTE)
	var gains: Array[String] = []
	var values: Variant = session.get("gain")
	if values is Dictionary:
		for key in NAMES:
			var change := float(values.get(key,0.0))
			if change>0.0: gains.append("%s +%.3f"%[NAMES[key],change])
	var headline := "Нет сохранённых данных о навыках"
	if values is Dictionary: headline = "Без прироста навыков" if gains.is_empty() else "     ·     ".join(gains)
	Studio.copy(box,headline,16,Studio.MINT if not gains.is_empty() else Studio.MUTE,true,true)
	var context := Report.practice_text(session)
	if not context.is_empty(): Studio.copy(box,context,15,Studio.MUTE,false,true)
	var receipt: Variant = session.get("opening_result")
	if receipt is Dictionary: _opening_result(box,session,receipt)
	var facts := Report.read(session)
	if facts.has("warmup_after"):
		var bonus := float(facts["warmup_after"])
		var state := "Бонус разминки на момент выхода: +%.2f."%bonus if bonus>0 else "На момент выхода бонус разминки не действовал."
		Studio.copy(box,state+" Учитываются и недавние тренировки.",14,Studio.ICE,false,true)

# Read the saved decision, never the current program or the currently selected settings.
static func _opening_result(box: Control,session: Dictionary,receipt: Dictionary) -> void:
	var result := str(receipt.get("state",""))
	var day := int(receipt.get("day",0))
	var days := int(receipt.get("days",-1))
	var goal := int(receipt.get("goal",0))
	var required := int(receipt.get("required",0))
	var limit := int(receipt.get("limit",0))
	if day<1 or days<0 or days>goal or goal<1 or required<1 or limit<required: return
	var detail := ""
	match result:
		"CREDITED":
			detail = "День засчитан. " + ("Дальше: повторная оценка в матчах FACEIT." if days==goal else "Следующий зачёт возможен в другой день.")
		"ALREADY":
			detail = "В этот день уже был зачёт."
		"LONG":
			detail = "Нет зачёта: весь заход занял больше %d полных минут."%limit
		"SHORT":
			detail = "Нет зачёта: нужно %d мин. с AK-47 в режиме «Тапы / HS» при двух и более соперниках."%required
		_:
			return
	var counted := int(session.get("opening_drill_minutes",0))
	Studio.copy(box,"Первые дуэли  ·  %s  ·  Дней с зачётом: %d / %d"%[Calendar.date_text(day),days,goal],15,Studio.MINT if result=="CREDITED" else Studio.GOLD,true,true)
	Studio.copy(box,"По программе: %d мин. %s"%[counted,detail],14,Studio.INK,false,true)

static func _records(sheet: Control,session: Dictionary) -> void:
	var facts := Report.read(session)
	var box := Studio.tile(sheet)
	Studio.copy(box,"Рекорды арены   /   15 мин",18,Studio.INK,true,true)
	var best: Variant = facts.get("best")
	if best is Dictionary and best.has_all(["weapon","level","k","d"]):
		var line := "Лучший отрезок: %d / %d   ·   %s   ·   FACEIT %d"%[best["k"],best["d"],best["weapon"],best["level"]]
		Studio.copy(box,line,16,Studio.GOLD if bool(facts.get("personal_best",false)) else Studio.ICE,true,true)
	Studio.copy(box,Report.record_text(session),15,Studio.MUTE,false,true)
	if int(facts.get("windows",0))>0:
		Studio.copy(box,"Сравнение: та же карта, оружие и уровень FACEIT. При равных фрагах лучше результат с меньшим числом смертей.",14,Studio.MUTE,false,true)

static func _weapons(sheet: Control,session: Dictionary,advanced: bool) -> void:
	var box := Studio.tile(sheet)
	Studio.copy(box,"Оружие за сессию",18,Studio.INK,true,true)
	var rows := Report.splits(session)
	if rows.is_empty():
		Studio.copy(box,"Разбивка по оружию не сохранилась.",15,Studio.MUTE,false,true)
		return
	if not advanced:
		Studio.copy(box,", ".join(rows.keys()),16,Studio.ICE,true,true)
		Studio.copy(box,"Время и статистика по каждому оружию доступны с PREMIUM или ELITE.",14,Studio.MUTE,false,true)
		return
	var recorded := 0
	var missing := false
	for key in rows:
		var stat: Dictionary = rows[key]
		var line := Studio.line(box,8)
		Studio.copy(line,str(key),16,Studio.ICE,true,true)
		var k := int(stat.get("k",-1))
		var d := int(stat.get("d",-1))
		var split := Clock.split_ticks(session,stat)
		var time := Clock.format_ticks(split) if Clock.measured(stat)>0 else ("%d мин"%int(stat["minutes"]) if split>0 else "—")
		var detail := "%s   ·   %d / %d   ·   HS %s"%[time,k,d,Score.hs_percent(k,int(stat.get("hs",-1)))] if k>=0 and d>=0 else time
		var result := Studio.copy(line,detail,15,Studio.INK,false,true)
		result.size_flags_stretch_ratio = 2.8
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		recorded += maxi(0,split)
		missing = missing or split<=0
	if missing or (Clock.measured(session)>0 and recorded!=Clock.measured(session)):
		Studio.copy(box,"Не всё время удалось распределить по оружию. Вверху указан общий результат.",14,Studio.GOLD,false,true)
