extends RefCounted
## Pure view. Main's existing clock refreshes these same labels and gauges
## during play, rest, sleep and transitions across midnight.
const C=preload("res://scripts/calendar_ui.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Form=preload("res://scripts/player_form.gd")
const Recovery=preload("res://scripts/recovery_meter.gd")
static var _ring_art := {}

static func _bar(parent: Control, color: Color, maximum: float = 100.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size=Vector2(42,10)
	bar.size_flags_horizontal=C.EXPAND
	bar.size_flags_vertical=C.CENTER
	bar.max_value=maximum
	bar.show_percentage=false
	bar.add_theme_stylebox_override("background",C.skin(C.EDGE,C.CLEAR,6))
	bar.add_theme_stylebox_override("fill",C.skin(color,C.CLEAR,6))
	parent.add_child(bar)
	return bar

static func _header(ui, root: Control, width: float) -> void:
	var header := C.banner(root,width,154)
	var date := C.col(header,6)
	date.size_flags_vertical=C.CENTER
	C.text(date,"СЕГОДНЯ",14,C.ORANGE,true)
	ui.calendar_status_label=C.text(date,"",36 if width>=1180 else (28 if width>=600 else 21),C.INK,true)
	ui.calendar_progress_label=C.text(date,"",15,C.MUTED,true,true)
	var clock := C.col(header,13)
	clock.size_flags_vertical=C.CENTER
	clock.size_flags_stretch_ratio=0.76
	C.text(clock,"ХОД ИГРОВОГО ДНЯ",14,C.MUTED,true)
	ui.calendar_dashboard["day_bar"]=_bar(clock,C.ORANGE,1440.0)
	var marks := Control.new()
	marks.custom_minimum_size.y=22
	marks.mouse_filter=Control.MOUSE_FILTER_IGNORE
	clock.add_child(marks)
	for i in range(5):
		var label := C.text(marks,"%02d:00"%(i*6),14,C.INK)
		label.anchor_left=i*0.25
		label.anchor_right=label.anchor_left
		label.offset_left=0 if i==0 else (-58 if i==4 else -29)
		label.offset_right=label.offset_left+58
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if i==0 else (HORIZONTAL_ALIGNMENT_RIGHT if i==4 else HORIZONTAL_ALIGNMENT_CENTER)

static func _texture(tint: Color) -> Texture2D:
	var id := tint.to_html()
	if _ring_art.has(id): return _ring_art[id] as Texture2D
	var xml := "<svg xmlns='http://www.w3.org/2000/svg' width='208' height='208'><circle cx='104' cy='104' r='92' fill='none' stroke='#%s' stroke-width='13'/></svg>"%tint.to_html(false)
	var image := Image.new()
	if image.load_svg_from_string(xml)!=OK: return null
	_ring_art[id]=ImageTexture.create_from_image(image)
	return _ring_art[id] as Texture2D

static func _energy(ui, parent: Control) -> void:
	var ring := TextureProgressBar.new()
	ring.name="CalendarEnergyRing"
	ring.custom_minimum_size=Vector2(208,208)
	ring.size_flags_horizontal=C.CENTER
	ring.size_flags_vertical=C.CENTER
	ring.max_value=100
	ring.fill_mode=TextureProgressBar.FILL_CLOCKWISE
	ring.texture_under=_texture(C.EDGE)
	ring.texture_progress=_texture(C.TEAL)
	ring.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(ring)
	ui.calendar_energy_bar=ring
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ring.add_child(center)
	var stack := C.col(center,1)
	var caption := C.text(stack,"ЭНЕРГИЯ",14,C.TEAL,true)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var value := C.text(stack,"—",50,C.INK,true)
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	ui.calendar_dashboard["energy"]=value
	var maximum := C.text(stack,"из 100",15,C.MUTED)
	maximum.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func _condition(ui, parent: Control, key: String, caption: String, tint: Color) -> ProgressBar:
	var line := C.row(parent,8)
	var title := C.text(line,caption,18,C.INK)
	title.size_flags_horizontal=C.EXPAND
	ui.calendar_dashboard[key]=C.text(line,"—",21,tint,true)
	var bar := _bar(parent,tint)
	ui.calendar_dashboard[key+"_bar"]=bar
	return bar

static func _metric(ui, parent: Control, key: String, caption: String, tint: Color, glyph: String = "") -> void:
	var tile := C.row(parent,14)
	if not glyph.is_empty(): C.badge(tile,glyph,tint)
	var text := C.col(tile,3)
	text.size_flags_vertical=C.CENTER
	ui.calendar_dashboard[key]=C.text(text,"—",29,tint,true)
	C.text(text,caption,15,C.MUTED,false,true)

static func _state(ui, parent: Control, width: float) -> void:
	var physical := C.card(parent,26,18)
	(physical.get_parent() as Control).size_flags_stretch_ratio=1.6
	ui.calendar_condition_label=C.text(physical,"Готовность к игре",26,C.INK,true)
	ui.calendar_condition_label.name="CalendarCondition"
	C.line(physical)
	var body := C.box(physical,width>=650,40 if width>=1250 else 18)
	body.size_flags_vertical=C.EXPAND
	_energy(ui,body)
	var bars := C.col(body,10)
	bars.size_flags_vertical=C.CENTER
	_condition(ui,bars,"form","Форма",C.BLUE)
	ui.calendar_fatigue_bar=_condition(ui,bars,"fatigue","Усталость",C.ORANGE)
	_condition(ui,bars,"confidence","Уверенность",C.LILAC)
	ui.calendar_dashboard["readiness_note"]=C.text(physical,"",15,C.SUB,false,true)

static func _recovery(ui, parent: Control, width: float) -> void:
	var stack := C.card(parent,26,18)
	ui.calendar_dashboard["strain_panel"]=stack.get_parent()
	C.text(stack,"Восстановление",26,C.INK,true)
	var medical:=Calendar.Injuries.describe(ui.career,int(ui.career.get("day",1)),true)
	if not medical.is_empty(): C.text(stack,medical,15,C.ORANGE,false,true).name="CalendarRecoveryEpisode"
	C.line(stack)
	var meter := Recovery.build(ui,stack,Form.ensure(ui.career),true)
	ui.calendar_strain_meter=meter
	meter.name="CalendarStrain"
	meter.add_theme_constant_override("separation",10)
	var strain := meter.get_node("StrainReading") as Label
	strain.add_theme_font_override("font",C.BOLD)
	strain.add_theme_font_size_override("font_size",18)
	var bar := meter.get_node("StrainBar") as ProgressBar
	bar.custom_minimum_size.y=10
	bar.add_theme_stylebox_override("background",C.skin(C.EDGE,C.CLEAR,6))
	var effects := C.grid(stack,2 if width>=540 else 1,16)
	_metric(ui,effects,"penalty","Штраф к OVR",C.RED)
	_metric(ui,effects,"floor","Минимум усталости",C.INK)
	var status := C.row(stack)
	var caption := C.text(status,"Состояние",16,C.MUTED)
	caption.size_flags_horizontal=C.EXPAND
	ui.calendar_dashboard["state"]=C.text(status,"—",17,C.INK,true)
	ui.calendar_dashboard["recovery_note"]=C.text(stack,"",15,C.MUTED,false,true)

static func _activity(ui, parent: Control, width: float) -> void:
	var stack := C.card(parent,26,20)
	C.text(stack,"Активность за сегодня",25,C.INK,true)
	var columns := 4 if width>=1150 else (2 if width>=620 else 1)
	var metrics := C.grid(stack,columns,14)
	_metric(ui,metrics,"training","Тренировки",C.BLUE,"train")
	_metric(ui,metrics,"matches","Сыграно матчей",C.ORANGE,"faceit")
	_metric(ui,metrics,"streak","Матчи без перерыва",C.TEAL,"fatigue")
	_metric(ui,metrics,"sleep","Последний сон",C.LILAC,"moon")
	C.line(stack)
	var controls := C.grid(stack,columns,14)
	var busy: bool=ui.match_busy or ui.activity_busy or ui.planner_running
	var reason := Calendar.reason(ui.career,"REST")
	C.action(controls,"CalendarOpenTraining","Тренировки",Callable(ui,"_open_career_page").bind("TRAINING"),busy,"","train")
	C.action(controls,"CalendarOpenFaceit","FACEIT",Callable(ui,"_open_career_page").bind("FACEIT"),busy,"","faceit")
	C.action(controls,"CalendarRest","Отдохнуть",Callable(ui,"_calendar_rest"),busy or not reason.is_empty(),"","rest","Отдохнуть",C.WAIT if busy else ui._t(reason))
	C.action(controls,"CalendarSleep","Завершить день и спать",Callable(ui,"_calendar_sleep"),busy,"primary","moon")
	for action in controls.get_children():
		action.size_flags_horizontal=C.EXPAND
		action.custom_minimum_size.y=54

static func build(ui, parent: Control, width: float) -> void:
	ui.calendar_dashboard.clear()
	var root := C.body(parent,width)
	root.name="CalendarTodayDashboard"
	ui.calendar_dashboard["root"]=root
	_header(ui,root,width)
	var body := C.box(root,width>=1250,18)
	_state(ui,body,width)
	_recovery(ui,body,width)
	_activity(ui,root,width)
