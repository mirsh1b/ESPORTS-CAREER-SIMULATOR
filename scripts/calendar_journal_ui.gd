extends VBoxContainer
## Read-only career journal. Dates and results are taken from saved activities.
const Mail = preload("res://scripts/player_mail.gd")
const Cal = preload("res://scripts/career_calendar.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Pager = preload("res://scripts/virtual_history_page.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const C = preload("res://scripts/calendar_ui.gd")
const INK := C.INK
const MUTED := C.MUTED
const BLUE := C.BLUE
const CYAN := C.BLUE
const GREEN := C.TEAL
const RED := C.RED
const GOLD := C.ORANGE
const VIOLET := C.LILAC
const FILTERS := ["ALL","MATCH","TRAIN","REST","OTHER"]
const TITLES := ["Все","Матчи","Тренировки","Восстановление","Другое"]
var _host: Control
var _entries: Array[Dictionary] = []
var _filters: Array[Button] = []
var _results: VBoxContainer
var _filter := "ALL"

var _width := 900.0
var _stats := []

# Legacy dates can contain one or two spaces. Missing timestamps remain unknown.
static func stamp(value: String) -> Dictionary:
	var parts := value.strip_edges().split(" ",false)
	if parts.size()!=2: return {}
	var date := parts[0].split(".")
	var clock := parts[1].split(":")
	if date.size()!=3 or clock.size()!=2: return {}
	for part in [date[0],date[1],date[2],clock[0],clock[1]]:
		if not str(part).is_valid_int(): return {}
	var day := int(date[0])
	var month := int(date[1])
	var year := int(date[2])
	var hour := int(clock[0])
	var minute := int(clock[1])
	if year<1 or year>9999 or month<1 or month>12 or day<1 or day>31 or hour<0 or hour>23 or minute<0 or minute>59: return {}
	var days := [31,28,31,30,31,30,31,31,30,31,30,31]
	if year%4==0 and (year%100!=0 or year%400==0): days[1]=29
	if day>int(days[month-1]): return {}
	var seconds := int(Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":day,"hour":hour,"minute":minute,"second":0}))
	return {"date":"%02d.%02d.%04d"%[day,month,year],"clock":"%02d:%02d"%[hour,minute],"seconds":seconds}

static func duration(minutes: int) -> String:
	if minutes<0: return "—"
	if minutes<60: return "%d мин"%minutes
	return "%d ч %02d мин"%[floori(float(minutes)/60.0),minutes%60]

static func category(kind: String) -> String:
	if kind in Mail.MATCH_RECORDS: return "MATCH"
	if kind in ["TRAINING","CYBERSHOKE","DEATHMATCH"] or kind.begins_with("DM"): return "TRAIN"
	if kind in ["REST","SLEEP","END DAY / SLEEP"]: return "REST"
	return "OTHER"

static func tint(kind: String) -> Color:
	match category(kind):
		"MATCH": return GOLD
		"TRAIN": return CYAN
		"REST": return GREEN if kind=="REST" else VIOLET
	return BLUE

static func caption(kind: String) -> String:
	return str({"FACEIT":"FACEIT · матч","AIM_DUEL":"Дуэль AIM","AMATEUR CUP":"Любительский кубок","TRAINING":"Тренировка","REST":"Отдых","SLEEP":"Сон","END DAY / SLEEP":"Сон","DM":"Тренировка DM","DEATHMATCH":"Тренировка DM","CYBERSHOKE":"CYBERSHOKE","PRO MATCH":"Профессиональный матч","CLUB MATCH":"Матч клуба","TRIAL":"Просмотр","OFFICIAL":"Официальный матч","TEAM SCRIM":"Тренировочный матч","CLUB TOURNAMENT":"Клубный турнир"}.get(kind,UI.translate(kind)))

static func entry(raw: Dictionary) -> Dictionary:
	var kind := str(raw.get("activity","")).strip_edges().to_upper()
	var a := stamp(str(raw.get("start","")))
	var b := stamp(str(raw.get("end","")))
	var minutes := -1
	if not a.is_empty() and not b.is_empty() and int(b["seconds"])>=int(a["seconds"]):
		minutes=int((int(b["seconds"])-int(a["seconds"]))/60.0)
	var detail := str(raw.get("detail","")).strip_edges()
	var tokens := detail.split(" ",false)
	var map_name := str(tokens[0]).to_upper() if not tokens.is_empty() and kind=="FACEIT" else ""
	if not map_name in Art.MAPS: map_name=""
	var score := ""
	var result_color := INK
	if kind in ["FACEIT","AIM_DUEL"] and tokens.size()>=2 and not detail.begins_with("MATCH ERROR"):
		var halves := tokens[-1].split(":")
		if halves.size()==2 and halves[0].is_valid_int() and halves[1].is_valid_int() and int(halves[0])>=0 and int(halves[1])>=0:
			score="%d : %d"%[int(halves[0]),int(halves[1])]
			result_color=GREEN if int(halves[0])>int(halves[1]) else (RED if int(halves[0])<int(halves[1]) else MUTED)
			detail=" ".join(tokens.slice(0,tokens.size()-1))
	return {"kind":kind,"category":category(kind),"a":a,"b":b,"minutes":minutes,"detail":detail,"map":map_name,"score":score,"score_color":result_color,"raw_start":str(raw.get("start","")),"raw_end":str(raw.get("end",""))}

func setup(host: Control, history: Array, width: float = 900.0) -> void:
	_host=host
	_width=width
	name="CalendarJournal"
	size_flags_horizontal=C.EXPAND
	var period: Vector2i=host.get_meta("calendar_mail_week",Vector2i.ZERO)
	if period.x>0: history=Mail.week_records(host.career,period.x,period.y)
	for value in history:
		if value is Dictionary: _entries.append(entry(value))
	_filter=str(host.get_meta("calendar_history_filter","ALL"))
	if not _filter in FILTERS: _filter="ALL"
	var body := C.body(self,width)
	var header := C.banner(body,width,140)
	var title := C.col(header,6)
	title.size_flags_vertical=C.CENTER
	C.text(title,"ИСТОРИЯ КАРЬЕРЫ",14,C.ORANGE,true)
	C.text(title,"Журнал занятий",38 if width>=740 else 26,C.INK,true)
	if period.x>0:
		C.text(title,"Матчи: %s — %s"%[Cal.date_text(period.x),Cal.date_text(period.y)],15,C.MUTED)
		var clear:=func():
			host.remove_meta("calendar_mail_week")
			host.set_meta("calendar_history_page",0)
			host.set_meta("calendar_history_filter","ALL")
			host.call("_show_page","CALENDAR")
		C.action(title,"CalendarResetWeek","Показать весь журнал",clear,false,"","reset")
	else:
		C.text(title,"Последние записи сверху",15,C.MUTED)
	var summary := C.grid(header,4 if width>=1000 else (2 if width>=540 else 1),30 if width>=1500 else 16)
	summary.size_flags_vertical=C.CENTER
	if width>=1180: summary.size_flags_horizontal=Control.SIZE_SHRINK_END
	for spec in [["Занятий",C.INK],["Сумма времени",C.BLUE],["Дней с записями",C.TEAL],["Без точного времени",C.MUTED]]:
		var item := C.col(summary,5)
		_stats.append(C.text(item,"—",24,spec[1],true))
		C.text(item,spec[0],14,C.MUTED)
	var filters := C.flow(body,8)
	for i in range(FILTERS.size()):
		var key: String=FILTERS[i]
		var count := 0
		for row in _entries:
			if key=="ALL" or row["category"]==key: count+=1
		var b := C.action(filters,"CalendarFilter"+key,"%s   %d"%[TITLES[i],count],_choose.bind(key),false,"chosen")
		b.custom_minimum_size.y=42
		b.toggle_mode=true
		_filters.append(b)
	_results=C.col(body,10)
	_rebuild(int(host.get_meta("calendar_history_page",0)),false)

func _choose(key: String) -> void:
	_filter=key
	_host.set_meta("calendar_history_filter",key)
	_host.set_meta("calendar_history_page",0)
	_rebuild(0,true)

func _rebuild(page: int, animate: bool) -> void:
	for i in range(_filters.size()):
		_filters[i].set_pressed_no_signal(FILTERS[i]==_filter)
	for child in _results.get_children():
		_results.remove_child(child)
		child.queue_free()
	var selected: Array[Dictionary]=[]
	var total_minutes := 0
	var known := 0
	var dates: Dictionary={}
	for row in _entries:
		if _filter!="ALL" and row["category"]!=_filter: continue
		selected.append(row)
		if int(row["minutes"])>=0:
			total_minutes+=int(row["minutes"])
			known+=1
		var a: Dictionary=row["a"]
		if not a.is_empty(): dates[a["date"]]=true
	_stats[0].text=str(selected.size())
	_stats[1].text=duration(total_minutes) if known>0 else "—"
	_stats[2].text=str(dates.size())
	_stats[3].text=str(selected.size()-known)
	if selected.is_empty():
		var empty := C.card(_results,32,12)
		C.glyph(empty,"history",C.SUB,42).size_flags_horizontal=C.CENTER
		var heading := C.text(empty,"Здесь пока нет занятий",24,C.INK,true,true)
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var info := C.text(empty,"Выбери другой фильтр или вернись после матча, тренировки или отдыха.",16,C.MUTED,false,true)
		info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		return
	var pager := Pager.new()
	pager.name="CalendarActivityHistory"
	_results.add_child(pager)
	# Restore directly: opening another page must not build and discard the
	# first eight history cards (and their art) in the same frame.
	pager.setup(selected.size(),8,_render.bind(selected),page)
	pager.add_theme_constant_override("separation",10)
	pager.body.add_theme_constant_override("separation",6)
	pager.nav.add_theme_constant_override("separation",16)
	pager.counter.add_theme_font_override("font",C.BOLD)
	pager.counter.add_theme_font_size_override("font_size",16)
	for b in [pager.previous,pager.next]:
		C.style(b,"","",39,19,14)
		b.custom_minimum_size.x=54
	_host.set_meta("calendar_history_page",pager.page)
	pager.previous.pressed.connect(func(): _host.set_meta("calendar_history_page",pager.page))
	pager.next.pressed.connect(func(): _host.set_meta("calendar_history_page",pager.page))
	if animate and Motion.enabled(_host): Motion.reveal(_results,0.12,0.9)

func _render(rows: VBoxContainer, first: int, last: int, selected: Array[Dictionary]) -> void:
	for i in range(first,last): _record_row(rows,selected[i])

static func _symbol(kind: String) -> String:
	match kind:
		"SLEEP","END DAY / SLEEP": return "moon"
		"REST": return "rest"
		"AIM_DUEL": return "target"
		"FACEIT": return "faceit"
		"TRAINING": return "train"
		"PRO MATCH","CLUB MATCH","AMATEUR CUP": return "cup"
	return "energy" if kind.begins_with("DM") or kind=="CYBERSHOKE" else "clock"

func _record_row(parent: Control, data: Dictionary) -> void:
	var a: Dictionary=data["a"]
	var b: Dictionary=data["b"]
	var kind := str(data["kind"])
	var tint_color := tint(kind)
	var wide := _width>=1120
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",C.skin(C.PAPER,C.EDGE,12,18,11))
	frame.tooltip_text="%s\n%s → %s"%[caption(kind),data["raw_start"],data["raw_end"]]
	parent.add_child(frame)
	var row := C.box(frame,wide,28 if wide else 12)
	var dates := C.box(row,_width>=540,18 if wide else 6)
	if wide:
		dates.size_flags_horizontal=Control.SIZE_FILL
		dates.custom_minimum_size.x=390 if _width>=1400 else 320
	C.text(dates,str(a.get("date","Нет даты")),16,C.INK,true)
	var interval := C.col(dates,2)
	interval.size_flags_vertical=C.CENTER
	C.text(interval,str(a.get("clock","—"))+"  →  "+str(b.get("clock","—")),16,C.MUTED)
	if not b.is_empty() and (a.is_empty() or a["date"]!=b["date"]):
		C.text(interval,"До "+str(b["date"]),14,C.SUB)
	var identity := C.row(row,16)
	var photo := CenterContainer.new()
	photo.custom_minimum_size.x=80
	identity.add_child(photo)
	if not str(data["map"]).is_empty():
		var art := Art.view(Art.map_art(str(data["map"])),Vector2(80,48))
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.clip_contents=true
		photo.add_child(art)
	else: C.badge(photo,_symbol(kind),tint_color,48)
	var detail := str(data["detail"])
	if detail.ends_with(" min"): detail=detail.trim_suffix(" min")+" мин"
	if kind in ["CLUB TOURNAMENT","AMATEUR CUP","OFFICIAL"] and detail.ends_with(" maps") and detail.trim_suffix(" maps").is_valid_int():
		detail="Карт: "+detail.trim_suffix(" maps")
	if kind=="TRAINING": detail=C.caption(UI.translate(detail))
	if detail==duration(int(data["minutes"])): detail=""
	var info := C.box(identity,_width>=1250,16 if _width>=1250 else 4)
	info.size_flags_vertical=C.CENTER
	var title := C.text(info,caption(kind),18,C.INK,true,true)
	if _width>=1400: title.custom_minimum_size.x=220
	if not detail.is_empty(): C.text(info,detail,16,C.MUTED,false,true)
	var result := C.box(row,_width>=470,16 if _width>=470 else 4)
	if wide:
		result.size_flags_horizontal=Control.SIZE_SHRINK_END
		result.custom_minimum_size.x=368 if _width>=1400 else 300
	if not str(data["score"]).is_empty():
		var color: Color=data["score_color"]
		var outcome := "Победа" if color==GREEN else ("Поражение" if color==RED else "Ничья")
		C.text(result,outcome,15,color,true)
		C.text(result,str(data["score"]),21,color,true)
	var elapsed := C.text(result,duration(int(data["minutes"])),17,C.INK,true)
	elapsed.size_flags_horizontal=C.EXPAND
	elapsed.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if int(data["minutes"])<0:
		elapsed.text="Время неизвестно"
		elapsed.add_theme_color_override("font_color",C.SUB)
		elapsed.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
