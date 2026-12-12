extends RefCounted
## Pure presentation. The calendar remains browsable without paid automation.
const C = preload("res://scripts/calendar_ui.gd")
const Planner = preload("res://scripts/career_planner.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const MINT := Color("#63e5cd")
const DARK := Color("#10242a")

# A clock face around the padlock. No ticking countdown or fake progress.
class Seal extends Control:
	func _init() -> void:
		custom_minimum_size=Vector2(142,142)
		size_flags_vertical=Control.SIZE_SHRINK_CENTER
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var mid := size*0.5
		draw_circle(mid,67,Color("#17353c"),true,-1,true)
		draw_arc(mid,66,0,TAU,104,Color("#305358"),1.5,true)
		draw_circle(mid,49,Color("#103036"),true,-1,true)
		draw_arc(mid,49,PI*1.10,PI*1.82,64,MINT,2.5,true)
		draw_arc(mid,49,PI*0.1,PI*0.82,64,Color("#488b8a"),2.5,true)
		for i in range(60):
			var dir := Vector2.UP.rotated(TAU*float(i)/60.0)
			var major := i%5==0
			draw_line(mid+dir*(53 if major else 57),mid+dir*61,MINT if major else Color("#52817e"),2.0 if major else 1.0,true)
		draw_texture_rect(C.icon("lock",MINT),Rect2(mid-Vector2(29,29),Vector2(58,58)),false)

static func expiry(c: Dictionary) -> String:
	var at := Planner.coach_until(c)
	return "%s, %s"%[Calendar.date_text(1+floori(float(at)/1440.0)),Calendar.clock_text(at%1440)]

static func banner(ui,parent: Control,width: float,busy: bool) -> void:
	var expired := Planner.coach_until(ui.career)>0
	var panel := PanelContainer.new()
	panel.name="CalendarCoachGate"
	var margin := 28 if width>=920 else 16
	panel.add_theme_stylebox_override("panel",C.skin(DARK,Color("#2b5b5e"),16,margin,22))
	parent.add_child(panel)
	var line := C.box(panel,width>=1100,26 if width>=1100 else 16)
	if width>=1300: line.add_child(Seal.new())
	var info := C.col(line,9)
	info.size_flags_vertical=C.CENTER
	var kicker := C.row(info,9)
	C.glyph(kicker,"lock" if width<1300 else "energy",MINT,19)
	C.text(kicker,"CYBERSHOKE   /   АВТОРАСПИСАНИЕ" if width>=520 else "АВТОРАСПИСАНИЕ",15,MINT,true)
	C.text(info,"Необходим тренер",37 if width>=900 else 28,C.INK,true,true)
	C.text(info,"С COACH BASIC и выше можно менять план дня, повторять его каждую неделю и запускать симуляцию.",18,Color("#c1d5de"),false,true)
	if expired:
		C.text(info,"Доступ закончился %s. Расписание сохранено."%expiry(ui.career),16,C.GOLD,true,true)
	var offer := C.col(line,10)
	offer.size_flags_vertical=C.CENTER
	if width>=1100:
		offer.size_flags_horizontal=Control.SIZE_SHRINK_END
		offer.custom_minimum_size.x=344
	var price := C.text(offer,"От $%d за %d игровых дней"%[Planner.Coach.price(1),Planner.Coach.TERM/1440],19,C.INK,true,true)
	price.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var button := C.action(offer,"CalendarCoachTariffs","Тарифы CYBERSHOKE",Callable(ui,"_open_planner_coach"),busy,"primary","open","Посмотреть тарифы тренера в CYBERSHOKE. Деньги не спишутся.")
	C.style(button,"primary","open",53,17,14)
	button.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_stylebox_override("normal",C.skin(MINT,C.CLEAR,10,14,0))
	button.add_theme_stylebox_override("hover",C.skin(MINT.lightened(0.18),C.CLEAR,10,14,0))
	button.add_theme_stylebox_override("pressed",C.skin(MINT.darkened(0.1),C.CLEAR,10,14,0))
	var note := C.text(offer,"Без автопродления",15,C.MUTED,false,true)
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func _details(ui,p: Dictionary) -> Array:
	var training := PackedStringArray()
	for focus in p.training:
		training.append("Автоматически" if focus=="AUTO" else C.caption(ui._t(str(focus))))
	return [
		"   ·   ".join(training),
		str(p.dm_weapon),
		"%s   × %d"%[C.caption(ui._t(str(p.aim_mode))),int(p.aim_duels)],
		"%s   × %d"%["Автовыбор карты" if p.map=="AUTO" else str(p.map),int(p.matches)]
	]

static func read_only(ui,editor: Control,right: Control,day: int,p: Dictionary,width: float,side: float,titles: Array,colors: Array,minutes: PackedInt32Array,busy: bool) -> void:
	var card := C.card(editor,24 if width>=600 else 16,13)
	card.name="CalendarReadOnlyPlan"
	(card.get_parent() as Control).size_flags_vertical=C.EXPAND
	var top := C.box(card,width>=565,8)
	var title := C.text(top,"Расписание",25,C.INK,true)
	title.size_flags_horizontal=C.EXPAND
	var source := "План на эту дату" if Planner.state(ui.career).dates.has(str(day)) else "Недельный шаблон"
	var tag := C.row(top,8)
	tag.size_flags_horizontal=Control.SIZE_SHRINK_END
	C.glyph(tag,"lock",C.SUB,18)
	C.text(tag,source+"   ·   Только просмотр" if width>=565 else "Только просмотр",15,C.MUTED)
	var details := _details(ui,p)
	for i in range(4):
		C.line(card)
		var track := C.box(card,width>=640,18 if width>=640 else 8)
		track.size_flags_vertical=C.EXPAND
		track.custom_minimum_size.y=72 if width>=850 else 56
		var label := C.row(track,14)
		label.size_flags_vertical=C.CENTER
		label.size_flags_horizontal=Control.SIZE_FILL
		label.custom_minimum_size.x=244 if width>=850 else 190
		C.badge(label,["train","energy","target","faceit"][i],colors[i],46)
		C.text(label,titles[i],20,C.INK,true)
		var values := C.row(track,12)
		values.size_flags_vertical=C.CENTER
		C.text(values,details[i] if minutes[i]>0 else "Не запланировано",17,C.MUTED if minutes[i]>0 else C.SUB,false,true)
		C.text(values,"%d мин"%minutes[i] if minutes[i]>0 else "—",17,colors[i] if minutes[i]>0 else C.SUB,true)
	var manual := C.card(right,21,10)
	(manual.get_parent() as Control).size_flags_vertical=C.EXPAND
	var shortcut := C.box(manual,side>=540,14)
	shortcut.size_flags_vertical=Control.SIZE_EXPAND | C.CENTER
	if side>=540: C.badge(shortcut,"play",C.BLUE,50)
	var hint := C.col(shortcut,5)
	hint.size_flags_vertical=C.CENTER
	C.text(hint,"Ручное управление",20,C.INK,true)
	C.text(hint,"Тренировки, матчи и отдых доступны и без тренера.",16,C.MUTED,false,true)
	var today := C.action(shortcut,"CalendarManualToday","Сегодня",Callable(ui,"_select_page_section").bind("TODAY"),busy,"","arrow","Открыть доступные на сегодня действия")
	today.custom_minimum_size.x=152
	today.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	today.size_flags_vertical=C.CENTER
