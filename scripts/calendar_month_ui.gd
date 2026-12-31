extends RefCounted
## Month selection previews the saved plan (including a live draft) without
## writing planner_day or remounting the editor until the explicit edit action.
const C = preload("res://scripts/calendar_ui.gd")
const DayTile = preload("res://scripts/calendar_day_tile.gd")

const TitleFont = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")

static func _noun(n: int, one: String, few: String, many: String) -> String:
	if n%100 in [11,12,13,14]: return many
	if n%10==1: return one
	return few if n%10 in [2,3,4] else many

static func _summary(parent: Control, title: String, today: int, rows: Array, width: float, busy: bool, callback: Callable) -> void:
	var remaining:=0
	var matches:=0
	var training:=0
	for row in rows:
		if int(row["day"])<today: continue
		remaining+=1
		matches+=int(row.get("matches",0))
		training+=int(row.get("training",0))
	var header:=C.box(parent,width>=1450,20)
	var heading:=C.text(header,title,57 if width>=740 else 38,C.INK,true)
	heading.add_theme_font_override("font",TitleFont)
	heading.size_flags_horizontal=C.EXPAND
	var stats: Container=C.row(header,48) if width>=1450 else C.flow(header,16)
	stats.size_flags_vertical=C.CENTER
	if width>=1450: stats.size_flags_horizontal=Control.SIZE_SHRINK_END
	var chip:=PanelContainer.new()
	chip.size_flags_vertical=C.CENTER
	chip.add_theme_stylebox_override("panel",C.skin(Color("#132b2c"),C.CLEAR,8,13,6))
	stats.add_child(chip)
	var remaining_text:="Остался" if remaining%10==1 and remaining%100!=11 else "Осталось"
	C.text(chip,"%s %d %s"%[remaining_text,remaining,_noun(remaining,"день","дня","дней")],18,C.ACCENT,true)
	var bar:=ProgressBar.new()
	bar.name="CalendarMonthProgress"
	bar.custom_minimum_size.y=3
	bar.show_percentage=false
	bar.max_value=maxi(1,rows.size())
	bar.value=rows.size()-remaining
	bar.size_flags_vertical=Control.SIZE_SHRINK_END
	bar.add_theme_stylebox_override("background",C.skin(C.CLEAR))
	bar.add_theme_stylebox_override("fill",C.skin(C.ACCENT.darkened(0.35),C.CLEAR,2))
	chip.add_child(bar)
	var sessions:=C.text(stats,"● %d %s"%[training,_noun(training,"тренировка","тренировки","тренировок")],22,DayTile.TRAIN)
	sessions.size_flags_vertical=C.CENTER
	var games:=C.text(stats,"● %d %s FACEIT"%[matches,_noun(matches,"матч","матча","матчей")],22,DayTile.CYAN)
	games.size_flags_vertical=C.CENTER
	var now:=C.action(stats,"CalendarMonthToday","Сегодня",callback.bind(today),busy,"","","Открыть план сегодняшнего дня")
	C.style(now,"","",60,21,24)
	now.size_flags_vertical=C.CENTER

static func _preview(parent: VBoxContainer, data: Dictionary, today: int, busy: bool, callback: Callable) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	var current:=int(data["day"])==today
	var day_name:=str(data.get("weekday_title",data.get("short",""))).to_upper()
	C.text(parent,("СЕГОДНЯ" if current else "ВЫБРАНО")+"    /    "+day_name,17,C.ACCENT,true,true)
	var date:=C.text(parent,str(data["date"]),35,C.INK,true,true)
	date.add_theme_font_override("font",TitleFont)
	date.name="CalendarPreviewDate"
	if data.get("draft",false): C.text(parent,"Несохранённый план",17,C.GOLD,true,true)
	C.line(parent)
	var details: PackedStringArray=data.get("details",data.get("events",PackedStringArray()))
	for event in details:
		C.text(parent,event,20,C.GOLD if DayTile.timed(event) else C.MUTED,true,true)
	var focus_names: PackedStringArray=data.get("focus_names",PackedStringArray())
	var map_name:=str(data.get("map_name",""))
	if map_name=="Авто": map_name="Автовыбор карты"
	var activities:=[
		["training","Тренировка",DayTile.TRAIN,", ".join(focus_names)],
		["matches","FACEIT",DayTile.CYAN,map_name],
		["dm","DM · мин",C.LILAC,str(data.get("weapon",""))],
		["aim","AIM 1×1",C.TEAL,"Случайный режим"]]
	for spec in activities:
		var count:=int(data.get(spec[0],0))
		if count==0 and spec[0]!="matches": continue
		var line:=C.row(parent,10)
		C.text(line,"●    "+str(spec[1]),23,spec[2],true,true)
		var total:=C.text(line,str(count),21,spec[2],true)
		if spec[0]=="matches": total.name="CalendarPreviewMatches"
		if count>0 and not str(spec[3]).is_empty(): C.text(parent,str(spec[3]),23,C.MUTED,false,true)
	var estimate:=str(data.get("workload",""))
	if not estimate.is_empty(): C.text(parent,estimate,19,C.SUB,false,true)
	var edit:=C.action(parent,"CalendarEditSelected","Изменить план" if data.get("can_edit",true) else "Посмотреть план",callback.bind(int(data["day"])),busy,"primary","arrow")
	C.style(edit,"primary","arrow",62,21,20)
	edit.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT

static func _agenda(parent: Control, rows: Array, today: int, busy: bool, select_day: Callable) -> void:
	var body:=C.card(parent,27,9)
	var title:=C.text(body,"Ближайшие матчи и кубки",25,C.INK,true,true)
	title.add_theme_font_override("font",TitleFont)
	var shown:=0
	var cups_only:=true
	for row in rows:
		var day:=int(row["day"])
		if day<today: continue
		for event in row["events"]:
			if not DayTile.timed(str(event)): continue
			C.line(body)
			var date:=str(row["date"])
			var b:=C.action(body,"CalendarAgenda%d_%d"%[day,shown],date,select_day.bind(day),busy,"quiet","",date+"\n"+str(event))
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			C.style(b,"quiet","",43,22,4)
			for state in ["normal","pressed","hover","disabled"]:
				var skin:=b.get_theme_stylebox(state) as StyleBoxFlat
				skin.content_margin_right=135
			b.add_theme_color_override("font_color",C.INK)
			var time:=C.text(b,str(event).left(5)+"    ↗",21,C.GOLD)
			time.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT,Control.PRESET_MODE_MINSIZE,6)
			cups_only=cups_only and str(event).to_lower().contains("кубок")
			shown+=1
			if shown>=3: break
		if shown>=3: break
	if shown==0: C.text(body,"До конца месяца матчей и кубков нет.",18,C.SUB,false,true)
	elif cups_only: title.text="Ближайшие кубки"

static func build(parent: Control, title: String, ru: bool, today: int, selected: int, rows: Array, busy: bool, width: float, callback: Callable) -> void:
	var body := C.body(parent,width)
	body.add_theme_constant_override("separation",24)
	_summary(body,title,today,rows,width,busy,callback)
	var split := width>=1500
	var content := C.box(body,split,22)
	var calendar := C.box(content,false,12,2.56)
	var sidebar := C.col(content,18)
	if split:
		sidebar.custom_minimum_size.x=390
		var spacer:=Control.new()
		spacer.custom_minimum_size.y=25
		sidebar.add_child(spacer)
	var preview := C.card(sidebar,23,16)
	preview.name="CalendarSelectedDay"
	var by_day := {}
	for row in rows: by_day[int(row["day"])]=row
	if selected<today or not by_day.has(selected): selected=today
	if by_day.has(selected): _preview(preview,by_day[selected],today,busy,callback)
	else: C.text(preview,"Выбери доступный день месяца.",16,C.MUTED,false,true)
	var group := ButtonGroup.new()
	var select_day := func(day: int):
		if busy or day<today or not by_day.has(day): return
		_preview(preview,by_day[day],today,busy,callback)
		for tile in group.get_buttons():
			tile.set_pressed_no_signal(tile.name=="CalendarMonthDay%d"%day)
		if not split:
			var scroll := parent.find_parent("PageScroll") as ScrollContainer
			if scroll!=null: scroll.ensure_control_visible.call_deferred(preview)
	var columns := 7 if width>=1150 else (4 if width>=640 else (3 if width>=480 else 2))
	var grid := C.grid(calendar,columns,11 if width>=1550 else 8)
	grid.name="CalendarMonthGrid"
	if columns==7:
		var names := ["ПН","ВТ","СР","ЧТ","ПТ","СБ","ВС"]
		for i in range(7):
			var heading := C.text(grid,names[i],22 if width>=1550 else 16,C.ACCENT if i>=5 else C.MUTED,true)
			heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			heading.size_flags_horizontal=C.EXPAND
		if not rows.is_empty():
			for i in range(int(rows[0]["weekday"])): grid.add_child(Control.new())
	var six_weeks:=columns==7 and not rows.is_empty() and int(rows[0]["weekday"])+rows.size()>35
	for row in rows:
		DayTile.build(grid,row,today,selected,ru,busy,width<1850 or six_weeks,select_day,group)
	if columns==7 and not rows.is_empty():
		for i in range(6-int(rows[-1]["weekday"])): grid.add_child(Control.new())
	_agenda(sidebar,rows,today,busy,select_day)
