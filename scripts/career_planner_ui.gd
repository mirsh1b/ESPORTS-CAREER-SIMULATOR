extends RefCounted
## Editor of the persisted plan; the preview below never calls Planner.step.
const Planner = preload("res://scripts/career_planner.gd")
const Views = preload("res://scripts/career_ui/views.gd")
const CoachGate = preload("res://scripts/calendar_coach_gate.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const C = preload("res://scripts/calendar_ui.gd")
const MONTHS := ["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]
const DAYS := ["Понедельник","Вторник","Среда","Четверг","Пятница","Суббота","Воскресенье"]
const REPEAT := ["по понедельникам","по вторникам","по средам","по четвергам","по пятницам","по субботам","по воскресеньям"]
const COLORS := [C.BLUE,C.LILAC,C.TEAL,C.WARM]
const TITLES := ["Тренировки","DM","AIM 1×1","FACEIT"]

# The ring shows shares of planned time, never an invented progress percentage.
class LoadRing extends Control:
	var minutes := PackedInt32Array()
	func _init() -> void:
		custom_minimum_size=Vector2(152,152)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		size_flags_vertical=Control.SIZE_SHRINK_CENTER
		resized.connect(queue_redraw)

	func _draw() -> void:
		var mid := size*0.5
		var radius := minf(mid.x,mid.y)-9.0
		draw_arc(mid,radius,0,TAU,104,Color("#283648"),12,true)
		var total := 0
		for n in minutes: total+=n
		if total<=0: return
		var angle := -PI*0.5
		for i in range(minutes.size()):
			if minutes[i]<=0: continue
			var arc := TAU*float(minutes[i])/float(total)
			var gap := minf(0.030,arc*0.12) if total!=minutes[i] else 0.0
			draw_arc(mid,radius,angle+gap,angle+arc-gap,100,COLORS[i],12,true)
			angle+=arc

static func _minutes(p: Dictionary) -> PackedInt32Array:
	return PackedInt32Array([p["training"].size()*Calendar.TRAIN_MINUTES,int(p.get("dm_minutes",0)),int(p.get("aim_duels",0))*Calendar.AIM_MINUTES,int(p["matches"])*Calendar.MATCH_RESERVE])

static func _energy(p: Dictionary) -> int:
	return p["training"].size()*Calendar.TRAIN_ENERGY+int(p["matches"])*Calendar.MATCH_ENERGY+ceili(float(p.get("dm_minutes",0))/Planner.DM.STEP)+int(p.get("aim_duels",0))*Calendar.AIM_ENERGY

static func _sum(minutes: PackedInt32Array) -> int:
	var total := 0
	for n in minutes: total+=n
	return total

static func _duration(minutes: int) -> String:
	if minutes<60: return "%d мин"%minutes
	if minutes%60==0: return "%d ч"%floori(minutes/60.0)
	return "%d ч %02d мин"%[floori(minutes/60.0),minutes%60]

static func workload(_ui, plan: Dictionary) -> String:
	return "Около %s · %d энергии без отдыха"%[_duration(_sum(_minutes(plan))),_energy(plan)]

static func _date_title(day: int) -> String:
	var d := Calendar.Dates.date(day)
	return "%d %s %d"%[d.day,MONTHS[int(d.month)-1],d.year]

# Match the controller's existing unsaved-plan guard, ignoring expired dates.
# No stale, hidden date should leave the player guessing why start is blocked.
static func pending_day(ui) -> int:
	var first := 0
	var today := int(ui.career["day"])
	for key in ui.planner_drafts:
		var day := int(key)
		if day>=today and (first==0 or day<first): first=day
	return first

static func _date_header(ui, parent: Control, day: int, width: float, busy: bool) -> void:
	var today := int(ui.career["day"])
	var bounds := Calendar.Dates.month_bounds(today)
	var header := C.banner(parent,width,160)
	var date := C.col(header,6)
	date.size_flags_vertical=C.CENTER
	C.text(date,"%s   /   ДЕНЬ %d"%[str(DAYS[Calendar.Dates.weekday(day)]).to_upper(),day],15,C.ACCENT,true)
	C.text(date,_date_title(day),46 if width>=1400 else (36 if width>=540 else 26),C.INK,true)
	var controls := C.box(header,width>=760,12)
	controls.size_flags_vertical=C.CENTER
	if width>=1180: controls.size_flags_horizontal=Control.SIZE_SHRINK_END
	var nav := C.row(controls,8)
	nav.size_flags_vertical=C.CENTER
	var previous := C.action(nav,"PlannerPreviousDay","",Callable(ui,"_select_planner_day").bind(day-1),busy or day<=today,"","back","Предыдущий день",C.WAIT if busy else "Прошедшие даты недоступны.")
	previous.size_flags_vertical=C.CENTER
	var count := 7 if width>=980 else (5 if width>=540 else (3 if width>=400 else 1))
	var first := clampi(day-2,mini(today,bounds.y-count+1),bounds.y-count+1)
	var licensed := Planner.has_coach(ui.career)
	var lane := C.grid(nav,count,8)
	for id in range(first,first+count):
		var selected := id==day
		var past := id<today
		var tint := C.BG if selected else (C.SUB if past else C.INK)
		var tip := _date_title(id)
		var practices:=Calendar.TeamLife.Slots.on_day(ui.career,id)
		for slot in practices: tip+="\nПрак · %s · %s · %s"%[Calendar.clock_text(slot.start),slot.name,slot.map]
		if licensed and ui.planner_drafts.has(str(id)): tip+=" · черновик"
		var b := C.action(lane,"PlannerDay%d"%id,"",Callable(ui,"_select_planner_day").bind(id),busy or past,"primary" if selected else "","",tip,C.WAIT if busy else "Прошедшие даты недоступны.")
		b.custom_minimum_size=Vector2(88 if width>=1800 else (68 if width>=1400 else 56),94)
		b.size_flags_horizontal=C.EXPAND
		if not selected:
			b.add_theme_stylebox_override("normal",C.skin(Color("#101a28eb"),Color("#3a485b"),11))
		elif busy:
			b.add_theme_stylebox_override("disabled",C.skin(C.ACCENT,C.CLEAR,11))
		var content := C.col(b,2)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.alignment=BoxContainer.ALIGNMENT_CENTER
		content.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var week := C.text(content,Calendar.weekday_text(id).to_upper(),14,tint if selected else C.MUTED,true)
		week.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var number := C.text(content,str(Calendar.Dates.date(id)["day"]),28,tint,true)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if not practices.is_empty():
			var mark:=C.text(content,"ПРАК",12,C.BG if selected else C.ACCENT,true)
			mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if licensed and not selected and not past and ui.planner_drafts.has(str(id)): number.add_theme_color_override("font_color",C.GOLD)
	var next := C.action(nav,"PlannerNextDay","",Callable(ui,"_select_planner_day").bind(day+1),busy or day>=bounds.y,"","next","Следующий день",C.WAIT if busy else "Это последняя дата месяца.")
	next.size_flags_vertical=C.CENTER
	var jump := C.action(controls,"PlannerToday","Сегодня",Callable(ui,"_select_planner_day").bind(today),busy,"","reset","Вернуться к сегодняшнему дню")
	jump.size_flags_vertical=C.CENTER

static func _field(parent: Control, caption: String) -> VBoxContainer:
	var col := C.col(parent,7)
	col.size_flags_vertical=C.CENTER
	C.text(col,caption,15,C.MUTED)
	return col

static func _option(parent: Control, items: Array, selected: String, ui, busy: bool, code: String) -> OptionButton:
	var picker := OptionButton.new()
	picker.name=code
	picker.fit_to_longest_item=false
	picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.size_flags_horizontal=C.EXPAND
	picker.disabled=busy
	for item in items:
		var caption: String=ui._t(str(item))
		if str(item) in Planner.Aim.MODES: caption=C.caption(caption)
		if str(item)=="AUTO TRAINING": caption="Автоматически"
		elif str(item)=="NONE": caption="Нет"
		elif str(item) in Planner.FOCUSES and str(item)!="AIM": caption=caption.left(1)+caption.substr(1).to_lower()
		elif str(item)=="AUTO": caption="Авто"
		picker.add_item(caption)
	picker.select(maxi(0,items.find(selected)))
	C.style(picker,"","",48,17,14)
	picker.add_theme_font_override("font",C.FONT)
	picker.add_theme_stylebox_override("normal",C.skin(C.FIELD,C.EDGE,9,14,0))
	picker.add_theme_constant_override("arrow_margin",11)
	picker.get_popup().add_theme_font_override("font",C.FONT)
	picker.get_popup().add_theme_font_size_override("font_size",17)
	picker.get_popup().add_theme_constant_override("v_separation",12)
	picker.get_popup().add_theme_stylebox_override("panel",C.skin(C.RAISED,C.EDGE,10,12,10))
	picker.item_selected.connect(func(_index: int): picker.tooltip_text=picker.text)
	UI.set_button_hint(picker,C.WAIT)
	parent.add_child(picker)
	return picker

# Keep signed keyboard input, clamping, focus and mouse behavior on the
# original SpinBox. Both large hit targets adjust that same Range.
static func _spin(parent: Control, code: String, value: int, limit: int, step_value: int, busy: bool) -> SpinBox:
	var line := C.row(parent,6)
	var spin := SpinBox.new()
	spin.name=code
	spin.max_value=limit
	spin.min_value=0
	spin.step=step_value
	spin.value=value
	spin.editable=not busy
	spin.size_flags_horizontal=C.EXPAND
	spin.custom_minimum_size=Vector2(70,48)
	spin.alignment=HORIZONTAL_ALIGNMENT_CENTER
	spin.tooltip_text="От 0 до %d · шаг %d"%[limit,step_value]
	var edit := spin.get_line_edit()
	edit.add_theme_font_override("font",C.BOLD)
	edit.add_theme_font_size_override("font_size",18)
	edit.add_theme_color_override("font_color",C.INK)
	edit.add_theme_stylebox_override("normal",C.skin(C.FIELD,C.EDGE,9,6,0))
	edit.add_theme_stylebox_override("read_only",C.skin(C.FIELD,C.EDGE,9,6,0))
	edit.add_theme_stylebox_override("focus",C.skin(C.CLEAR,C.ACCENT,9))
	var minus := C.action(line,code+"Minus","",func(): spin.value-=spin.step,busy,"","minus","Уменьшить на %d"%step_value)
	line.add_child(spin)
	var plus := C.action(line,code+"Plus","",func(): spin.value+=spin.step,busy,"","plus","Увеличить на %d"%step_value)
	var limits := func(n: float):
		minus.disabled=busy or n<=spin.min_value
		plus.disabled=busy or n>=spin.max_value
	limits.call(spin.value)
	spin.value_changed.connect(limits)
	return spin

static func _read_plan(picks: Array, matches: SpinBox, map_picker: OptionButton,extra: Array) -> Dictionary:
	var training: Array = []
	for picker in picks:
		if picker.selected > 0:
			training.append("AUTO" if picker.selected==Planner.FOCUSES.size()+1 else Planner.FOCUSES[picker.selected-1])
	var maps: Array = ["AUTO"]+Attributes.MAPS
	return Planner.clean_plan({"training":training,"matches":int(matches.value),"map":maps[clampi(map_picker.selected,0,maps.size()-1)],"dm_minutes":int(extra[0].value),"dm_weapon":Planner.DM.WEAPONS[extra[1].selected],"dm_style":str(extra[4].get_selected_metadata()) if extra.size()>4 else "BALANCED","aim_duels":int(extra[2].value),"aim_mode":extra[3].get_meta("legacy_mode","RIFLE")})

static func _apply(ui, day: int, picks: Array, matches: SpinBox, map_picker: OptionButton,extra: Array, weekly: bool) -> void:
	if not ui.activity_busy and not ui.match_busy and not ui.planner_running:
		ui._save_planner_plan(day,_read_plan(picks,matches,map_picker,extra),weekly)


static func _track(parent: Control, width: float, index: int, hint: String) -> BoxContainer:
	C.line(parent)
	var group := C.box(parent,width>=850,22 if width>=850 else 10)
	group.size_flags_vertical=C.EXPAND
	group.custom_minimum_size.y=82
	var id := C.row(group,16)
	id.size_flags_vertical=C.CENTER
	id.size_flags_horizontal=Control.SIZE_FILL
	id.custom_minimum_size.x=316 if width>=1100 else 230
	C.badge(id,["train","energy","target","faceit"][index],COLORS[index],52)
	var names := C.col(id,4)
	C.text(names,TITLES[index],21,C.INK,true)
	C.text(names,hint,14,C.MUTED)
	var inputs := C.box(group,width>=580,14)
	inputs.size_flags_vertical=C.CENTER
	return inputs

static func _estimate(parent: Control, width: float) -> Dictionary:
	var summary := C.card(parent,23,14)
	var title := C.box(summary,width>=410,8)
	var heading := C.text(title,"Нагрузка дня",24,C.INK,true)
	heading.size_flags_horizontal=C.EXPAND
	var energy := C.row(title,5)
	energy.size_flags_horizontal=Control.SIZE_SHRINK_END
	C.glyph(energy,"energy",C.GOLD,21)
	var cost := C.text(energy,"",18,C.GOLD,true)
	var main := C.box(summary,width>=460,36 if width>=580 else 18)
	var chart := LoadRing.new()
	main.add_child(chart)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chart.add_child(center)
	var totals := C.col(center,1)
	var value := C.text(totals,"",23,C.INK,true)
	value.name="PlannerWorkload"
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var unit := C.text(totals,"по плану",14,C.SUB)
	unit.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var track := C.col(main,10)
	track.name="PlannerActivityPreview"
	track.size_flags_vertical=C.CENTER
	var labels := []
	for i in range(4):
		var pair := C.row(track,11)
		var dot := Panel.new()
		dot.custom_minimum_size=Vector2(9,9)
		dot.size_flags_vertical=C.CENTER
		dot.add_theme_stylebox_override("panel",C.skin(COLORS[i],C.CLEAR,5))
		pair.add_child(dot)
		var what := C.text(pair,TITLES[i],16,C.MUTED)
		what.size_flags_horizontal=C.EXPAND
		var duration := C.text(pair,"",16,C.INK,true)
		duration.name="PlannerPreviewMinutes%d"%i
		labels.append(duration)
	var note := C.text(summary,"",14,C.SUB,false,true)
	return {"time":value,"cost":cost,"chart":chart,"minutes":labels,"note":note}

static func _update_estimate(refs: Dictionary, p: Dictionary) -> void:
	var minutes := _minutes(p)
	var total := _sum(minutes)
	var energy := _energy(p)
	var chart: LoadRing=refs.chart
	chart.minutes=minutes
	chart.queue_redraw()
	var value: Label=refs.time
	value.text=_duration(total)
	var w := C.BOLD.get_string_size(value.text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	value.add_theme_font_size_override("font_size",clampi(floori(22.0*114.0/maxf(1.0,w)),13,24))
	refs.cost.text="%d энергии"%energy
	for i in range(4):
		var label: Label=refs.minutes[i]
		label.text="%d мин"%minutes[i]
		label.add_theme_color_override("font_color",C.INK if minutes[i]>0 else C.SUB)
	var heavy := total>1440 or energy>100
	refs.note.add_theme_color_override("font_color",C.GOLD if heavy else C.SUB)
	refs.note.text="Часть занятий может не поместиться в день. Отдых и обязательные матчи в приоритете." if heavy else ("Без личных занятий. Обязательные матчи сохраняются." if total<=0 else "Оценка без отдыха, ожидания и обязательных матчей.")

static func build(ui, parent: Control, width: float = 900.0) -> void:
	var c: Dictionary=ui.career
	var busy: bool=ui.activity_busy or ui.match_busy or ui.planner_running
	var day := clampi(int(ui.planner_day),int(c["day"]),Calendar.Dates.month_bounds(int(c["day"])).y)
	var licensed := Planner.has_coach(c)
	var p := Planner.clean_plan(ui.planner_drafts[str(day)]) if licensed and ui.planner_drafts.has(str(day)) else Planner.plan(c,day)
	var body := C.body(parent,width)
	_date_header(ui,body,day,width,busy)
	for slot in Calendar.TeamLife.Slots.on_day(c,day):
		var line:=C.box(body,width>=680,10)
		var match_text:=C.text(line,"Прак   ·   %s   /   %s   ·   %s   ·   Подтверди участие при старте"%[Calendar.clock_text(slot.start),slot.name,slot.map],16,C.ACCENT,true)
		match_text.size_flags_horizontal=C.EXPAND
		C.action(line,"Practice%d"%slot.start,"Праки",Callable(ui,"_open_career_page").bind("SCRIMS"),busy,"","next","Открыть расписание праков")
	var locked: bool=not licensed and not ui.planner_running
	if locked: CoachGate.banner(ui,body,width,busy)
	var split := width>=1300
	var layout := C.box(body,split,18)
	var editor := C.box(layout,false,0,1.63 if locked else 2.1)
	var right := C.box(layout,false,16)
	if split: right.custom_minimum_size.x=432
	var editor_width := width*0.65 if split else width-42
	var side_width := maxf(432,width*0.30) if split else width-42
	var overview := _estimate(right,side_width)
	_update_estimate(overview,p)
	if locked:
		CoachGate.read_only(ui,editor,right,day,p,editor_width,side_width,TITLES,COLORS,_minutes(p),busy)
		var prior: Dictionary=Planner.state(c)["last_run"]
		if not prior.is_empty(): _last_run(C.card(right,20,8),prior,false)
		return
	var card := C.card(editor,26 if width>=740 else 16,15)
	card.name="CareerPlanner"
	var skin := card.get_parent() as PanelContainer
	skin.size_flags_vertical=C.EXPAND
	var top := C.box(card,editor_width>=650,9)
	var title := C.text(top,"Расписание",26,C.INK,true)
	title.size_flags_horizontal=C.EXPAND
	var from := C.row(top,8)
	from.size_flags_horizontal=Control.SIZE_SHRINK_END
	C.glyph(from,"repeat",C.SUB,19)
	var source := C.text(from,"",16,C.MUTED)
	var saved := "План на эту дату" if Planner.state(c).dates.has(str(day)) else "Недельный шаблон"
	var update_source := func():
		var draft: bool=ui.planner_drafts.has(str(day))
		source.text="Черновик · не сохранён" if draft else saved
		source.add_theme_color_override("font_color",C.GOLD if draft else C.MUTED)
	update_source.call()
	var training := _track(card,editor_width,0,"%d мин за сессию"%Calendar.TRAIN_MINUTES)
	var picks := []
	for index in range(Calendar.MAX_TRAINING):
		var focus := str(p["training"][index]) if index<p["training"].size() else "NONE"
		var field := _field(training,"Сессия %d"%(index+1))
		picks.append(_option(field,["NONE"]+Planner.FOCUSES+["AUTO TRAINING"],"AUTO TRAINING" if focus=="AUTO" else focus,ui,busy,"PlannerTraining%d"%index))
	var dm := _track(card,editor_width,1,"До %d минут"%Planner.MAX_DM_MINUTES)
	var dm_count := _spin(_field(dm,"Минуты"),"PlannerDMMinutes",int(p.dm_minutes),Planner.MAX_DM_MINUTES,Planner.DM.STEP,busy)
	var dm_item := _option(_field(dm,"Оружие"),Planner.DM.WEAPONS,p.dm_weapon,ui,busy,"PlannerDMWeapon")
	# The coach's style must survive a minutes-only edit and feed DM.join.
	# Changing guns can invalidate a style, so rebuild before saving a draft.
	var dm_style := _option(_field(dm,"Стиль"),Planner.DM.styles(p.dm_weapon),p.dm_style,ui,busy,"PlannerDMStyle")
	var update_styles := func(index: int):
		var current := str(dm_style.get_selected_metadata()) if dm_style.get_selected_metadata()!=null else str(p.dm_style)
		var choices := Planner.DM.styles(str(Planner.DM.WEAPONS[index]))
		dm_style.clear()
		for i in range(choices.size()):
			dm_style.add_item(Views.DMUI.style_name(ui,str(choices[i])))
			dm_style.set_item_metadata(i,choices[i])
		dm_style.select(maxi(0,choices.find(current)))
		dm_style.tooltip_text=dm_style.text
	update_styles.call(dm_item.selected)
	dm_item.item_selected.connect(update_styles)
	var aim := _track(card,editor_width,2,"Около %d мин за дуэль"%Calendar.AIM_MINUTES)
	var aim_count := _spin(_field(aim,"Дуэли"),"PlannerAimDuels",int(p.aim_duels),Calendar.MAX_AIM,1,busy)
	var mode := _option(_field(aim,"Режим"),["Случайный"],"Случайный",ui,true,"PlannerAimMode")
	mode.set_meta("legacy_mode",p.aim_mode)
	mode.tooltip_text="Режим рейтинговой дуэли определится после подбора соперника."
	var faceit := _track(card,editor_width,3,"Около %d мин за матч"%Calendar.MATCH_RESERVE)
	var count := _spin(_field(faceit,"Матчи"),"PlannerMatchCount",int(p.matches),Planner.MAX_PLANNED_MATCHES,1,busy)
	var map_picker := _option(_field(faceit,"Карта"),["AUTO"]+Attributes.MAPS,p.map,ui,busy,"PlannerMap")
	var extra := [dm_count,dm_item,aim_count,mode,dm_style]
	C.line(card)
	var actions := C.flow(card,10)
	var save := C.action(actions,"PlannerSaveDate","Сохранить на %d %s"%[Calendar.Dates.date(day).day,MONTHS[int(Calendar.Dates.date(day).month)-1]],func(): _apply(ui,day,picks,count,map_picker,extra,false),busy,"primary","check","Сохранить только на выбранную дату")
	if width<380: save.text="Сохранить дату"
	save.custom_minimum_size=Vector2(294 if width>=380 else 208,52)
	var weekly := C.action(actions,"PlannerSaveWeek","Повтор "+str(REPEAT[Calendar.Dates.weekday(day)]),func(): _apply(ui,day,picks,count,map_picker,extra,true),busy,"","repeat","Обновить шаблон этого дня недели. Другие отдельно сохранённые даты не изменятся.")
	if width<380: weekly.text="Каждую неделю"
	weekly.custom_minimum_size=Vector2(298 if width>=380 else 208,52)
	weekly.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var reset := C.action(actions,"PlannerResetDate","Вернуть шаблон",Callable(ui,"_clear_planner_day").bind(day),busy,"quiet","reset","Сбросить черновик и отдельный план этой даты")
	reset.custom_minimum_size=Vector2(223,52)
	var note := C.text(card,"",15,C.SUB,false,true)
	var update_note := func():
		var draft: bool=ui.planner_drafts.has(str(day))
		note.text="Сохрани или сбрось изменения перед симуляцией." if draft else "Занятия идут сверху вниз. Отдых и обязательные матчи имеют приоритет."
		note.add_theme_color_override("font_color",C.GOLD if draft else C.SUB)
	update_note.call()
	var remember := func(_value):
		var plan := _read_plan(picks,count,map_picker,extra)
		ui._remember_planner_draft(day,plan)
		_update_estimate(overview,plan)
		update_source.call()
		update_note.call()
	for choice in picks+[map_picker,dm_item,dm_style,mode]: choice.item_selected.connect(remember)
	for spin in [count,dm_count,aim_count]: spin.value_changed.connect(remember)
	var simulation := build_simulation(ui,right,side_width)
	if ui.planner_running:
		right.move_child(simulation,0)
		if not split: layout.move_child(right,0)

# The original main.gd refresh path owns status, ETA, disabling and cancellation.
static func build_simulation(ui, parent: Control, width: float = 440.0) -> Control:
	var busy: bool=ui.activity_busy or ui.match_busy or ui.planner_running or not Planner.has_coach(ui.career)
	var body := C.card(parent,23,14)
	body.name="CalendarSimulation"
	(body.get_parent() as Control).size_flags_vertical=C.EXPAND
	var heading := C.row(body,11)
	C.glyph(heading,"fast",C.BLUE,26)
	C.text(heading,"Симуляция",24,C.INK,true)
	var line := C.box(body,width>=460,10)
	var caption := C.text(line,"Количество дней",16,C.MUTED)
	caption.size_flags_horizontal=C.EXPAND
	var days := _spin(line,"CalendarSkipDays",clampi(int(ui.planner_days),0,Planner.MAX_DAYS),Planner.MAX_DAYS,1,busy)
	var presets := C.grid(body,7 if width>=540 else 4,7)
	var buttons := []
	for value in [1,7,30,90,365,1825,3650]:
		var preset := C.action(presets,"PlannerPreset"+str(value),str(value),func(): days.value=value,busy,"chosen","","%d дн."%value)
		C.style(preset,"chosen","",42,16,5)
		preset.size_flags_horizontal=C.EXPAND
		preset.toggle_mode=true
		buttons.append(preset)
	var select := func(n: float):
		for b in buttons: b.set_pressed_no_signal(int(b.text)==int(n))
	select.call(days.value)
	for b in buttons: b.pressed.connect(func(): select.call(days.value))
	days.value_changed.connect(func(value: float):
		select.call(value)
		ui._set_planner_days(int(value))
	)
	var tier := Planner.coach_tier(ui.career)
	if tier>0:
		C.text(body,"%s до %s   ·   По сохранённому плану"%[Planner.Coach.PLAN_NAMES[tier],CoachGate.expiry(ui.career)],15,C.TEAL,true,true)
	else:
		C.text(body,"Срок действия тренера истёк.",15,C.GOLD,true,true)
	var pending := pending_day(ui)
	if pending>0 and pending!=int(ui.planner_day):
		C.action(body,"CalendarOpenDraft","Открыть черновик за "+Calendar.date_text(pending),Callable(ui,"_select_planner_day").bind(pending),busy,"","calendar")
	var status := C.text(body,"",15,C.BLUE,true,true)
	status.name="CalendarSimulationStatus"
	status.size_flags_vertical=C.EXPAND
	var metrics := C.col(body,10)
	metrics.name="CalendarSimulationMetrics"
	var values := C.grid(metrics,3 if width>=460 else 1,8)
	for spec in [["CalendarDaysValue","Дней"],["CalendarETAValue","Осталось ≈"],["CalendarPaceValue","На день"]]:
		var tile := C.col(values,4)
		C.text(tile,spec[1],14,C.MUTED)
		var value := C.text(tile,"—",18,C.INK,true)
		value.name=spec[0]
	var bar := ProgressBar.new()
	bar.name="CalendarSimulationProgress"
	bar.custom_minimum_size.y=8
	bar.max_value=100.0
	bar.show_percentage=false
	bar.add_theme_stylebox_override("background",C.skin(C.EDGE,C.CLEAR,4))
	bar.add_theme_stylebox_override("fill",C.skin(C.BLUE,C.CLEAR,4))
	metrics.add_child(bar)
	var detail := C.text(metrics,"",14,C.SUB,false,true)
	detail.name="CalendarETADetail"
	var start := C.action(body,"CalendarStartSimulation","Начать симуляцию",Callable(ui,"_simulate_calendar_days"),busy or int(ui.planner_days)<=0,"","play")
	start.visible=not ui.planner_running
	start.custom_minimum_size.y=50
	var stop := C.action(body,"CalendarStopSimulation","Остановить",Callable(ui,"_cancel_calendar_simulation"),not ui.planner_running,"danger","stop")
	stop.visible=ui.planner_running
	stop.custom_minimum_size.y=50
	ui._refresh_planner_controls()
	if not ui.planner_running: _last_run(body,Planner.state(ui.career)["last_run"])
	return body.get_parent() as Control

static func _last_run(body: Control,last: Dictionary,separator: bool=true) -> void:
	if not last.is_empty():
		if separator: C.line(body)
		var title := "Симуляция остановлена" if bool(last.get("stopped",false)) else "Последняя симуляция"
		C.text(body,"Симуляция остановлена: истёк срок тренера" if last.get("coach_expired",false) else title,16,C.INK,true,true)
		var summary := "Дни %d / %d · Тренировки %d · FACEIT %d · Победы %d · OVR %+.1f · ELO %+d · Официальные карты %d · DM %d мин · 1×1 %d"%[int(last.get("days",0)),int(last.get("target",0)),int(last.get("training",0)),int(last.get("matches",0)),int(last.get("wins",0)),float(last.get("ovr",0)),int(last.get("elo",0)),int(last.get("official",0)),int(last.get("dm_minutes",0)),int(last.get("aim_duels",0))]
		C.text(body,summary,15,C.MUTED,false,true)
