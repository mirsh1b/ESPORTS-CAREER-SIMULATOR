extends VBoxContainer

# Shared AIM HUB presentation. Caller supplies forecasts and actual callbacks.
const Hub = preload("res://scripts/aim_hub_ui.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Art = preload("res://scripts/ui_visuals.gd")
const Assets = preload("res://scripts/visual_assets.gd")
const Editorial = preload("res://scripts/ui_editorial_art.gd")
const DIM = Hub.MUTED
const INK = Hub.WHITE
const HOT = Hub.ORANGE
const SKY = Hub.SKY
var compact:=false
var snapshot: Dictionary
var start_action: Callable
var navigate_action: Callable
var chosen: int = 0
var list: VBoxContainer
var detail: VBoxContainer
var notice: Label
var selectors: Array[Button]=[]
var forecasts: Array[Label]=[]
# Fixed catalogue of six illustrations; rasterize each once per process.
static var _banner_cache: Dictionary={}
signal drill_selected(kind: String)

func configure(data: Dictionary, start: Callable, navigate: Callable) -> void:
	snapshot=data
	start_action=start
	navigate_action=navigate
	theme=Hub.platform_theme()
	add_theme_constant_override("separation",5 if compact else 10)
	var initial: String=str(data.get("selected_kind",""))
	for i in range(data.get("drills",[]).size()):
		if str(data["drills"][i].get("kind",""))==initial: chosen=i
	_build()

func _text(parent: Control, caption: String, px: int, tint: Color=INK, bold: bool=false, wrap: bool=false) -> Label:
	var label: Label=Hub.strong_label(caption,px,tint,wrap) if bold else Hub.label(caption,px,tint,wrap)
	if not wrap:
		label.clip_text=false
		label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	parent.add_child(label)
	return label

func _rule(parent: Control) -> void:
	var line:=ColorRect.new()
	line.color=Hub.LINE
	line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func build_header(parent: Control,navigate: Callable) -> void:
	var bar:=Hub.brand_bar(parent,"Тренировки и навыки")
	var nav:=Hub.action(bar,"←  На арену",navigate.bind("AIM"),false,false,36)
	nav.custom_minimum_size.x=132
	nav.size_flags_horizontal=Control.SIZE_SHRINK_END
	nav.size_flags_vertical=Control.SIZE_SHRINK_CENTER

static func style_tab(button: Button,selected: bool) -> void:
	Hub.style_tab(button,selected)

static func build_tabs(parent: Control,navigate: Callable,selected: String="SESSIONS") -> Dictionary:
	var nav:=PanelContainer.new()
	nav.add_theme_stylebox_override("panel",Hub._flat(Hub.PANEL,9,5,4))
	parent.add_child(nav)
	var tabs:=HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation",6)
	tabs.add_theme_constant_override("v_separation",5)
	nav.add_child(tabs)
	var buttons: Dictionary={}
	for tab in [["SESSIONS","Тренировки","TRAINING"],["CONDITION","Состояние","STATS"],["SKILLS","Навыки","LADDER"],["ROLES","Роли","ROSTER"]]:
		var button:=Hub.action(tabs,tab[1],navigate.bind(tab[0]),false,false,38)
		button.custom_minimum_size.x=ceilf(Hub.BOLD.get_string_size(tab[1],HORIZONTAL_ALIGNMENT_LEFT,-1,Hub.UISizes.TextReadability.CONTROL_TEXT).x)+68.0
		button.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		button.icon=Assets.nav_icon(tab[2])
		style_tab(button,tab[0]==selected)
		button.name="PageSection_"+str(tab[0])
		buttons[tab[0]]=button
	return buttons

func _availability() -> void:
	var status:=Hub.panel(self,"",Hub.LINE,Hub.PANEL,6 if compact else 14)
	status.name="TrainingAvailability"
	if compact:
		var strip:=Hub.row(status,18)
		var ready:=bool(snapshot.get("ready",false))
		var reason:=_text(strip,str(snapshot.get("reason","Выбери упражнение")),15,Hub.GREEN if ready else Hub.RED,true,true)
		reason.name="TrainingAvailabilityReason"
		reason.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_text(strip,"Нагрузка: "+str(snapshot.get("load","—")),14,INK,true)
		_text(strip,"Эффективность: "+str(snapshot.get("efficiency","—")),14,Hub.GREEN,true)
		_text(strip,str(snapshot.get("duration","—"))+"  ·  "+str(snapshot.get("energy_cost","—"))+" энергии",14,Hub.GOLD,true)
		return
	var metrics:=HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",24)
	metrics.add_theme_constant_override("v_separation",10)
	status.add_child(metrics)
	var ready:=Hub.column(metrics,4)
	ready.custom_minimum_size.x=245
	ready.size_flags_stretch_ratio=1.35
	var available:=bool(snapshot.get("ready",false))
	_text(ready,"Статус",14,DIM)
	var status_text:=str(snapshot.get("reason","Выбери упражнение"))
	_text(ready,status_text,19 if available else 16,Hub.GREEN if available else Hub.RED,true,true).name="TrainingAvailabilityReason"
	var load_box:=Hub.column(metrics,3)
	load_box.custom_minimum_size.x=170
	_text(load_box,"Нагрузка за день",14,DIM)
	_text(load_box,str(snapshot.get("load","—")),21,INK,true)
	var meter:=Hub.meter(load_box,float(snapshot.get("load_ratio",0.0)),1.0,5)
	var tint:=Hub.RED if meter.value>=0.99999 else (Hub.GOLD if meter.value>=Attributes.FULL_QUALITY_BUDGET/Attributes.DAILY_PRACTICE_LIMIT else HOT)
	meter.add_theme_stylebox_override("background",Hub._flat(Hub.LINE,3))
	meter.add_theme_stylebox_override("fill",Hub._flat(tint,3))
	for metric in [["Эффективность",str(snapshot.get("efficiency","—")),Hub.GREEN],["Длительность",str(snapshot.get("duration","—")),INK],["Расход энергии",str(snapshot.get("energy_cost","—")),Hub.GOLD]]:
		var col:=Hub.column(metrics,3)
		col.custom_minimum_size.x=135
		_text(col,metric[0],14,DIM)
		_text(col,metric[1],23,metric[2],true)

func _build() -> void:
	if not bool(snapshot.get("embedded",false)):
		build_header(self,navigate_action)
		build_tabs(self,navigate_action)
	_availability()
	var body:=HFlowContainer.new()
	body.add_theme_constant_override("h_separation",12)
	body.add_theme_constant_override("v_separation",10)
	add_child(body)
	list=Hub.panel(body,"",Hub.LINE,Hub.PANEL,6 if compact else 16)
	var list_panel:=list.get_parent() as PanelContainer
	list_panel.custom_minimum_size.x=472
	list_panel.size_flags_stretch_ratio=0.85
	detail=Hub.panel(body,"",Hub.LINE,Hub.PANEL,6 if compact else 16)
	var detail_panel:=detail.get_parent() as PanelContainer
	detail_panel.custom_minimum_size.x=470
	detail_panel.size_flags_stretch_ratio=1.52
	detail.add_theme_constant_override("separation",4 if compact else 13)
	_render_choice()
	var foot:=Hub.row(self,8)
	notice=_text(foot,"Тренировка занимает игровое время. Фактический прирост может отличаться от прогноза.",12,DIM,false,true)
	notice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for tab in [["CYBERSHOKE","CYBERSHOKE ↗"],["CALENDAR","Календарь ↗"]]:
		var link:=Hub.action(foot,tab[1],navigate_action.bind(tab[0]),false,false,32)
		link.custom_minimum_size.x=184
		link.size_flags_horizontal=Control.SIZE_SHRINK_END

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _select(index: int) -> void:
	if chosen==index: return
	chosen=index
	_render_choice()
	var drills: Array=snapshot.get("drills",[])
	if chosen>=0 and chosen<drills.size(): drill_selected.emit(str(drills[chosen]["kind"]))

func select_kind(kind: String) -> void:
	var drills: Array=snapshot.get("drills",[])
	for index in range(drills.size()):
		if str(drills[index].get("kind",""))==kind:
			if chosen!=index: _select(index)
			return

# Row shortcuts and the large action share the exact same calendar guard and
# callback. Selecting a drill is always non-destructive, even when exhausted.
func _start_button(parent: Control,drill: Dictionary,primary: bool) -> Button:
	var kind:=str(drill["kind"])
	var label: String="Начать тренировку   →" if primary else "Начать"
	var button:=Hub.action(parent,label,start_action.bind(kind),primary,false,(36 if primary else 32) if compact else (52 if primary else 39))
	button.name="TrainingSelectedStart" if primary else "TrainingStart_"+kind.replace(" ","_")
	button.disabled=not bool(snapshot.get("ready",false)) or not bool(drill.get("available",true))
	button.tooltip_text=str(drill.get("reason",snapshot.get("reason",""))) if button.disabled else "Начать: "+str(drill["title"])
	if not primary:
		button.custom_minimum_size.x=89
		button.size_flags_horizontal=Control.SIZE_SHRINK_END
		button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		button.add_theme_color_override("font_color",HOT)
		button.add_theme_stylebox_override("normal",Hub._flat(Hub.ACTIVE,7,5,4))
		button.add_theme_stylebox_override("hover",Hub.surface(Hub.ACTIVE,HOT,5))
	return button

# Keep selectors, quick actions and history alive while changing the preview:
# keyboard focus and the user's current hover survive the switch.
func _build_drill_list(drills: Array) -> void:
	var source:=list
	if compact:
		list.add_theme_constant_override("separation",4)
		source=Hub.column(list,4)
	var title:=Hub.row(source,8)
	_text(title,"Выбери тренировку",17 if compact else 22,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_text(title,"Δ OVR",14,DIM,true).size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var quick:=_text(title,"Запуск",14,DIM,true)
	quick.custom_minimum_size.x=89
	quick.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	quick.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	for index in range(drills.size()):
		if not compact and index in [0,3]:
			_text(list,"Механика" if index==0 else "Тактика",16,HOT,true)
		var drill: Dictionary=drills[index]
		var entry:=Hub.row(source,8)
		entry.name="TrainingCard_"+str(drill["kind"]).replace(" ","_")
		var b:=Hub.action(entry,str(drill["title"]),_select.bind(index),false,false,33 if compact else 53)
		selectors.append(b)
		b.name="TrainingSelect_"+str(drill["kind"]).replace(" ","_")
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",Hub.UISizes.compact_font(15 if compact else 17))
		b.add_theme_constant_override("h_separation",12)
		b.icon=Art.texture(str(drill["kind"]),true)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",24 if compact else 32)
		var forecast:=_text(entry,str(drill.get("ovr","—")),17,HOT if index==chosen else DIM,true)
		forecast.custom_minimum_size.x=65
		forecast.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		forecast.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		forecasts.append(forecast)
		_start_button(entry,drill,false)
	if not compact:
		_rule(list)
		_history_panel(list)
		return
	var history:=Hub.column(list,5)
	history.hide()
	_history_panel(history)
	var caption:="Практика за 7 дней  ·  "+("≥ " if snapshot.get("week_partial",false) else "")+str(snapshot.get("week_total",0))+"  →"
	var toggle:=Hub.action(list,caption,Callable(),false,false,32)
	toggle.name="TrainingWeekToggle"
	toggle.pressed.connect(func():
		history.visible=not history.visible
		source.visible=not history.visible
		toggle.text="←  К тренировкам" if history.visible else caption
		toggle.tooltip_text=toggle.text)

func _render_choice() -> void:
	_clear(detail)
	var drills: Array=snapshot.get("drills",[])
	if drills.is_empty():
		_text(detail,"Нет доступных тренировок",20,INK,true)
		return
	chosen=clampi(chosen,0,drills.size()-1)
	if selectors.is_empty(): _build_drill_list(drills)
	for i in range(selectors.size()):
		var selected:=i==chosen
		var b:=selectors[i]
		b.add_theme_stylebox_override("normal",Hub.surface(Hub.ACTIVE if selected else Hub.ALT,HOT if selected else Hub.LINE,5))
		b.add_theme_font_override("font",Hub.BOLD if selected else Hub.TYPE)
		b.add_theme_color_override("font_color",HOT if selected else INK)
		forecasts[i].add_theme_color_override("font_color",HOT if selected else DIM)
	var active: Dictionary=drills[chosen]
	var kind:=str(active["kind"])
	var hero:=PanelContainer.new()
	hero.add_theme_stylebox_override("panel",Hub._flat(Hub.INPUT,9))
	detail.add_child(hero)
	hero.custom_minimum_size.y=52 if compact else 148
	var art:=TextureRect.new()
	art.name="TrainingIllustration"
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.size_flags_horizontal=Control.SIZE_SHRINK_END
	art.custom_minimum_size=Vector2(374,148)
	hero.add_child(art)
	if not compact and not _banner_cache.has(kind):
		var pixels:=Image.new()
		if pixels.load_svg_from_string(Editorial.svg(kind,HOT.to_html(false)),1.5)==OK:
			if _banner_cache.size()>=6: _banner_cache.clear()
			_banner_cache[kind]=ImageTexture.create_from_image(pixels)
	if _banner_cache.has(kind): art.texture=_banner_cache[kind]
	var layout:=MarginContainer.new()
	layout.add_theme_constant_override("margin_left",20)
	layout.add_theme_constant_override("margin_top",4 if compact else 14)
	layout.add_theme_constant_override("margin_bottom",4 if compact else 14)
	hero.add_child(layout)
	var copy:=Hub.column(layout,2 if compact else 6)
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if not compact: _text(copy,"Упражнение %d из %d"%[chosen+1,drills.size()],15,HOT,true)
	_text(copy,str(active["title"]),19 if compact else 28,INK,true,true)
	_text(copy,str(active["description"]),14 if compact else 17,INK,false,true)
	var fit:=func():
		var wide:=not compact and hero.size.x>=820.0
		art.visible=wide
		layout.add_theme_constant_override("margin_right",328 if wide else 20)
	hero.resized.connect(fit)
	fit.call()
	_skill_forecast(active)
	_rule(detail)
	var values:=HFlowContainer.new()
	values.size_flags_vertical=Control.SIZE_SHRINK_END
	values.alignment=FlowContainer.ALIGNMENT_CENTER
	values.add_theme_constant_override("h_separation",20)
	values.add_theme_constant_override("v_separation",6)
	detail.add_child(values)
	var ovr:=Hub.column(values,2)
	ovr.custom_minimum_size.x=96
	_text(ovr,"Прирост OVR",11,DIM,true)
	_text(ovr,str(active.get("ovr","—")),18 if compact else 23,HOT,true)
	var xp:=Hub.column(values,2)
	xp.custom_minimum_size.x=80
	_text(xp,"Опыт, XP",11,DIM,true)
	_text(xp,str(active.get("xp","—")),18 if compact else 23,INK,true)
	var energy:=Hub.column(values,2)
	energy.custom_minimum_size.x=115
	_text(energy,"Энергия после",11,DIM,true)
	_text(energy,str(active.get("after_energy","—")),18 if compact else 24,Hub.GOLD,true)
	var budget:=Hub.column(values,2)
	budget.custom_minimum_size.x=118
	_text(budget,"Остаток лимита",11,DIM,true)
	_text(budget,str(active.get("after_budget","—")),18 if compact else 24,SKY,true)
	var button:=_start_button(detail,active,true)
	if button.disabled and (not compact or button.tooltip_text!=str(snapshot.get("reason",""))):
		_text(detail,button.tooltip_text,12,Hub.RED,false,true)

# Seven-day counts are recorded sessions, not all XP-producing activities.
func _history_panel(history: Control) -> void:
	var hist_head:=Hub.row(history,8)
	_text(hist_head,"Практика за 7 дней",18,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var week: Array=snapshot.get("week",[])
	var total: String=str(snapshot.get("week_total",0))
	if bool(snapshot.get("week_partial",false)): total="≥ "+total
	_text(hist_head,"Занятий: "+total if not week.is_empty() else "—",13,INK,true)
	var days:=Hub.row(history,6)
	days.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for item in week:
		var col:=Hub.column(days,3)
		var count:=int(item.get("count",0))
		var known:=bool(item.get("known",true))
		var n:=_text(col,str(count) if known else ("≥%d"%count if count>0 else "—"),14,INK if known else DIM,true)
		n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var graph:=ProgressBar.new()
		graph.max_value=maxf(1.0,float(snapshot.get("week_max",1)))
		graph.value=count
		graph.fill_mode=ProgressBar.FILL_BOTTOM_TO_TOP
		graph.show_percentage=false
		graph.custom_minimum_size.y=62
		graph.size_flags_vertical=Control.SIZE_EXPAND_FILL
		graph.add_theme_stylebox_override("background",Hub._flat(Hub.INPUT,5))
		var tint:=HOT if bool(item.get("today",false)) else Color(Hub.SKY,0.68)
		graph.add_theme_stylebox_override("fill",Hub._flat(tint,5))
		graph.tooltip_text=str(item.get("date",""))+" · "+("Полная запись" if known else "История неполная")
		col.add_child(graph)
		var date:=_text(col,str(item.get("date","—")),11,DIM)
		date.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var last:=_text(history,str(snapshot.get("last_session","Нет записей о тренировках")),12,DIM,false,true)
	last.tooltip_text=last.text
	if bool(snapshot.get("week_partial",false)):
		_text(history,"Часть журнала недоступна: показаны сохранённые занятия.",11,DIM,false,true)

func _skill_forecast(active: Dictionary) -> void:
	var header:=Hub.row(detail,6)
	_text(header,"Навыки",19,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_text(header,"Сейчас",14,DIM,true).custom_minimum_size.x=93
	_text(header,"Прирост",14,DIM,true).custom_minimum_size.x=87
	var skill_rows: Array=active.get("skill_rows",[])
	for skill in skill_rows:
		var row:=Hub.row(detail,12)
		row.custom_minimum_size.y=23 if compact else 32
		row.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var title:=_text(row,str(skill["name"]),14 if compact else 16,INK,true,true)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var meter:=Hub.meter(row,float(skill["current"]),99,7)
		meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		meter.size_flags_stretch_ratio=1.9
		meter.add_theme_stylebox_override("background",Hub._flat(Hub.LINE,4))
		meter.add_theme_stylebox_override("fill",Hub._flat(SKY,4))
		row.add_child(Hub.fixed_label("%.1f"%float(skill["current"]),18,INK,86))
		var delta: Variant=skill.get("delta")
		var gain_text: String="—" if delta==null else "%+.3f"%float(delta)
		row.add_child(Hub.fixed_label(gain_text,18,DIM if delta==null else (Hub.GREEN if float(delta)>0.0 else INK),87))
	# Legacy review snapshots lack numeric forecasts: never fabricate them.
	if skill_rows.is_empty():
		for skill in active.get("skills",[]):
			_text(detail,str(skill),15,DIM,false,true)
