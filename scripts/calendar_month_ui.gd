extends RefCounted
## Month selection previews the saved plan (including a live draft) without
## writing planner_day or remounting the editor until the explicit edit action.
const C = preload("res://scripts/calendar_ui.gd")
const DayTile = preload("res://scripts/calendar_day_tile.gd")

static func _summary(parent: Control, title: String, today: int, rows: Array, width: float, busy: bool, callback: Callable) -> void:
	var remaining := 0
	var matches := 0
	var training := 0
	for row in rows:
		if int(row["day"])<today: continue
		remaining+=1
		matches+=int(row.get("matches",0))
		training+=int(row.get("training",0))
	var header := C.banner(parent,width,144)
	var labels := C.col(header,6)
	labels.size_flags_vertical=C.CENTER
	C.text(labels,"РАСПИСАНИЕ НА МЕСЯЦ",14,C.ORANGE,true)
	C.text(labels,title,41 if width>=740 else 30,C.INK,true)
	var elapsed := rows.size()-remaining
	var period := C.row(labels,10)
	period.size_flags_horizontal=Control.SIZE_FILL
	C.text(period,"Прошло %d из %d дней"%[elapsed,rows.size()],14,C.MUTED)
	var bar := ProgressBar.new()
	bar.name="CalendarMonthProgress"
	bar.custom_minimum_size=Vector2(120 if width>=540 else 60,6)
	bar.show_percentage=false
	bar.max_value=maxi(1,rows.size())
	bar.value=elapsed
	bar.size_flags_vertical=C.CENTER
	bar.add_theme_stylebox_override("background",C.skin(C.EDGE,C.CLEAR,4))
	bar.add_theme_stylebox_override("fill",C.skin(C.ORANGE,C.CLEAR,4))
	period.add_child(bar)
	var right := C.box(header,width>=760,28)
	right.size_flags_vertical=C.CENTER
	if width>=1180: right.size_flags_horizontal=Control.SIZE_SHRINK_END
	var stats := C.grid(right,3 if width>=470 else 2,30 if width>=1180 else 14)
	for spec in [["Дней осталось",remaining,C.INK],["Тренировок",training,C.BLUE],["Матчей FACEIT",matches,C.ORANGE]]:
		var item := C.col(stats,4)
		C.text(item,str(spec[1]),30,spec[2],true)
		C.text(item,spec[0],14,C.MUTED)
	var now := C.action(right,"CalendarMonthToday","Сегодня",callback.bind(today),busy,"","reset","Открыть план сегодняшнего дня")
	now.size_flags_vertical=C.CENTER

static func _preview(parent: VBoxContainer, data: Dictionary, busy: bool, callback: Callable) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	var caption := C.row(parent,8)
	C.glyph(caption,"calendar",C.ORANGE,18)
	C.text(caption,"ВЫБРАННАЯ ДАТА",14,C.ORANGE,true)
	var date := C.text(parent,str(data["date"]),26,C.INK,true,true)
	date.name="CalendarPreviewDate"
	var label := "Выходной" if int(data["weekday"])>=5 else "Будний день"
	var draft := bool(data.get("draft",false))
	C.text(parent,label+("   /   Несохранённый план" if draft else ""),15,C.GOLD if draft else C.MUTED,false,true)
	var stats := C.grid(parent,2,12)
	stats.add_theme_constant_override("h_separation",30)
	for spec in [["Тренировки","training",C.BLUE],["DM · мин","dm",C.LILAC],["AIM 1×1","aim",C.TEAL],["FACEIT","matches",C.ORANGE]]:
		var pair := C.row(stats,5)
		var title := C.text(pair,spec[0],15,C.MUTED,false,true)
		title.size_flags_vertical=C.CENTER
		var amount := C.text(pair,str(data.get(spec[1],0)),21,spec[2],true)
		if spec[1]=="matches": amount.name="CalendarPreviewMatches"
	var estimate := str(data.get("workload",""))
	if not estimate.is_empty(): C.text(parent,estimate,15,C.MUTED,false,true)
	C.action(parent,"CalendarEditSelected","Изменить план" if data.get("can_edit",true) else "Посмотреть план",callback.bind(int(data["day"])),busy,"primary","arrow")
	C.line(parent)
	C.text(parent,"План и события",20,C.INK,true)
	var details: PackedStringArray=data.get("details",data.get("events",PackedStringArray()))
	if details.is_empty(): C.text(parent,"На этот день ничего не запланировано.",15,C.SUB,false,true)
	for event in details:
		var row := C.row(parent,10)
		var stripe := ColorRect.new()
		stripe.custom_minimum_size=Vector2(3,14)
		stripe.size_flags_vertical=C.CENTER
		stripe.color=DayTile.event_color(event)
		row.add_child(stripe)
		C.text(row,event,15,C.MUTED,false,true)

static func _agenda(parent: Control, rows: Array, today: int, busy: bool, select_day: Callable) -> void:
	var body := C.card(parent,20,10)
	var header := C.row(body,10)
	C.glyph(header,"cup",C.GOLD,21)
	C.text(header,"Ближайшие матчи и кубки",19,C.INK,true,true)
	var shown := 0
	for row in rows:
		var day := int(row["day"])
		if day<today: continue
		for event in row["events"]:
			if not str(event).begins_with("18:00"): continue
			var b := C.action(body,"CalendarAgenda%d_%d"%[day,shown],"%02d   /   %s"%[int(row["number"]),str(event)],select_day.bind(day),busy,"","",str(row["date"])+"\n"+str(event))
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			C.style(b,"","",39,15,12)
			shown+=1
			if shown>=3: return
	if shown==0: C.text(body,"До конца месяца матчей и кубков нет.",15,C.SUB,false,true)

static func build(parent: Control, title: String, ru: bool, today: int, selected: int, rows: Array, busy: bool, width: float, callback: Callable) -> void:
	var body := C.body(parent,width)
	_summary(body,title,today,rows,width,busy,callback)
	var split := width>=1500
	var content := C.box(body,split,18)
	var calendar := C.box(content,false,12,2.73)
	var sidebar := C.col(content,14)
	if split: sidebar.custom_minimum_size.x=360
	var preview := C.card(sidebar,22,12)
	preview.name="CalendarSelectedDay"
	var by_day := {}
	for row in rows: by_day[int(row["day"])]=row
	if selected<today or not by_day.has(selected): selected=today
	if by_day.has(selected): _preview(preview,by_day[selected],busy,callback)
	else: C.text(preview,"Выбери доступный день месяца.",16,C.MUTED,false,true)
	var group := ButtonGroup.new()
	var select_day := func(day: int):
		if busy or day<today or not by_day.has(day): return
		_preview(preview,by_day[day],busy,callback)
		for tile in group.get_buttons():
			tile.set_pressed_no_signal(tile.name=="CalendarMonthDay%d"%day)
		if not split:
			var scroll := parent.find_parent("PageScroll") as ScrollContainer
			if scroll!=null: scroll.ensure_control_visible.call_deferred(preview)
	var columns := 7 if width>=1150 else (4 if width>=640 else (3 if width>=480 else 2))
	var grid := C.grid(calendar,columns,8)
	grid.name="CalendarMonthGrid"
	if columns==7:
		var names := ["ПН","ВТ","СР","ЧТ","ПТ","СБ","ВС"]
		for i in range(7):
			var heading := C.text(grid,names[i],14,C.TEAL if i>=5 else C.MUTED,true)
			heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			heading.size_flags_horizontal=C.EXPAND
		if not rows.is_empty():
			for i in range(int(rows[0]["weekday"])): grid.add_child(Control.new())
	for row in rows:
		DayTile.build(grid,row,today,selected,ru,busy,width<1550,select_day,group)
	if columns==7 and not rows.is_empty():
		for i in range(6-int(rows[-1]["weekday"])): grid.add_child(Control.new())
	_agenda(sidebar,rows,today,busy,select_day)
	var legend := C.flow(calendar,18)
	for spec in [["Выбранная дата",C.ORANGE],["Выходные",C.TEAL],["Прошедшие даты",C.SUB],["Матчи и кубки",C.GOLD],["AIM и DM",C.LILAC]]:
		var pair := C.row(legend,6)
		pair.size_flags_horizontal=Control.SIZE_FILL
		var dot := ColorRect.new()
		dot.color=spec[1]
		dot.custom_minimum_size=Vector2(7,7)
		dot.size_flags_vertical=C.CENTER
		pair.add_child(dot)
		C.text(pair,spec[0],14,C.MUTED)
