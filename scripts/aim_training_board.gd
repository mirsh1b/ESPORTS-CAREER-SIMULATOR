extends VBoxContainer

# Shared AIM HUB presentation. Caller supplies forecasts and actual callbacks.
const Hub = preload("res://scripts/aim_hub_ui.gd")
const Assets = preload("res://scripts/visual_assets.gd")
const SHORT_TITLES := {"UTILITY":"Гранаты","MOVEMENT":"Движение","GAME SENSE":"Разбор демо","CLUTCH":"Клатчи","TEAM PLAY":"Командная игра"}
const MONTHS := ["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]
const ILLUSTRATION := preload("res://assets/aim/rifle.webp")
const GLYPHS := {
	"AIM": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/>',
	"UTILITY": '<path d="M12 3 21 12 12 21 3 12Z"/><path fill="#ff993d" d="M12 9 15 12 12 15 9 12Z"/>',
	"MOVEMENT": '<path d="M5 5l7 7-7 7m7-14 7 7-7 7"/>',
	"GAME SENSE": '<path d="M5 2 21 12 5 22Z"/>',
	"CLUTCH": '<path d="M12 2 22 12 12 22 2 12Z"/>',
	"TEAM PLAY": '<path d="M5 22V2"/><path fill="#ff993d" d="M5 4c5-3 9 2 14 0v11c-5 2-9-3-14 0Z"/>',
}
static var _icons: Dictionary={}

const DIM = Hub.MUTED
const INK = Hub.WHITE
const HOT = Hub.ORANGE
var compact:=false
var snapshot: Dictionary
var start_action: Callable
var navigate_action: Callable
var chosen: int = 0
var list: VBoxContainer
var detail: VBoxContainer
var notice: Label
var selectors: Array[Button]=[]
var cards: Array[PanelContainer]=[]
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

func _pad(parent: Control,x: int,y: int) -> MarginContainer:
	var node:=MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		node.add_theme_constant_override("margin_"+side,y if side in ["top","bottom"] else x)
	parent.add_child(node)
	return node

func _tag(parent: Control,value: String,tint:=HOT) -> Label:
	var badge:=PanelContainer.new()
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel",Hub._flat(Color(tint,0.12),8,13,4 if compact else 7))
	parent.add_child(badge)
	return _text(badge,value,16 if compact else 19,tint,true)

func _build() -> void:
	if not bool(snapshot.get("embedded",false)):
		build_header(self,navigate_action)
		build_tabs(self,navigate_action)
	var body:=BoxContainer.new()
	body.add_theme_constant_override("separation",12 if compact else 20)
	_pad(self,8 if compact else 32,2 if compact else 18).add_child(body)
	body.resized.connect(func():
		body.vertical=body.size.x<1160
	)
	list=Hub.panel(body,"",Hub.LINE,Hub.PANEL,7 if compact else 29)
	var list_panel:=list.get_parent() as PanelContainer
	list_panel.custom_minimum_size.x=455
	list_panel.size_flags_stretch_ratio=1.0
	detail=Hub.panel(body,"",Hub.LINE,Hub.PANEL,0)
	var detail_panel:=detail.get_parent() as PanelContainer
	detail_panel.custom_minimum_size.x=510
	detail_panel.size_flags_stretch_ratio=2.08
	detail.add_theme_constant_override("separation",0)
	_render_choice()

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
	var label: String="Начать тренировку    →" if primary else "Начать ›"
	var button:=Hub.action(parent,label,start_action.bind(kind),primary,false,(38 if compact else 62) if primary else (34 if compact else 46))
	button.add_theme_font_size_override("font_size",22 if primary and not compact else 19)
	button.name="TrainingSelectedStart" if primary else "TrainingStart_"+kind.replace(" ","_")
	button.disabled=not bool(snapshot.get("ready",false)) or not bool(drill.get("available",true))
	button.tooltip_text=str(drill.get("reason",snapshot.get("reason",""))) if button.disabled else "Начать: "+str(drill["title"])
	if not primary:
		button.custom_minimum_size.x=89
		button.size_flags_horizontal=Control.SIZE_SHRINK_END
		button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		button.add_theme_color_override("font_color",INK)
		button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover",Hub.surface(Hub.ACTIVE,HOT,5))
	return button

# Keep selectors, quick actions and history alive while changing the preview:
# keyboard focus and the user's current hover survive the switch.
func _drill_icon(kind: String) -> Texture2D:
	if not GLYPHS.has(kind): return Assets.nav_icon("TRAINING")
	if not _icons.has(kind):
		var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24" fill="none" stroke="#ff993d" stroke-width="2" stroke-linejoin="round">'+str(GLYPHS[kind])+'</svg>'
		var image:=Image.new()
		if image.load_svg_from_string(svg)!=OK: return Assets.nav_icon("TRAINING")
		_icons[kind]=ImageTexture.create_from_image(image)
	return _icons[kind]

func _build_drill_list(drills: Array) -> void:
	var populated:=int(snapshot.get("week_total",0))>0 or bool(snapshot.get("week_partial",false))
	var source:=list
	list.add_theme_constant_override("separation",5 if compact or populated else 9)
	if compact: source=Hub.column(list,4)
	var title:=Hub.row(source,10)
	title.name="TrainingAvailability"
	_text(title,"Тренировки",22 if compact else 34,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var ready:=bool(snapshot.get("ready",false))
	var reason:=_tag(title,"Доступно" if ready else "Недоступно",HOT if ready else Hub.RED)
	reason.name="TrainingAvailabilityReason"
	reason.tooltip_text=str(snapshot.get("reason",""))
	for index in range(drills.size()):
		if not compact and index in [0,3]:
			_text(list,"МЕХАНИКА" if index==0 else "ТАКТИКА",19,HOT,true)
		var drill: Dictionary=drills[index]
		var card:=PanelContainer.new()
		cards.append(card)
		source.add_child(card)
		card.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y=35 if compact else (49 if populated else 66)
		card.name="TrainingCard_"+str(drill["kind"]).replace(" ","_")
		var entry:=Hub.row(card,8)
		var short_name:=str(SHORT_TITLES.get(drill["kind"],drill["title"]))
		var b:=Hub.action(entry,short_name,_select.bind(index),false,false,33 if compact else 45)
		selectors.append(b)
		b.name="TrainingSelect_"+str(drill["kind"]).replace(" ","_")
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",19 if compact else 22)
		b.add_theme_font_override("font",Hub.BOLD)
		b.add_theme_stylebox_override("normal",Hub._flat(Color.TRANSPARENT,8,8))
		b.add_theme_constant_override("h_separation",13 if compact else 23)
		b.icon=_drill_icon(str(drill["kind"]))
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",23 if compact else 27)
		b.tooltip_text=str(drill["title"])+" · "+str(drill["description"])
		var forecast:=_text(entry,str(drill.get("ovr","—")),19 if compact else 22,HOT)
		forecast.custom_minimum_size.x=70
		forecast.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		forecast.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		_start_button(entry,drill,false)
	if not compact:
		if not populated: list.add_theme_constant_override("separation",13)
		_rule(list)
		_history_panel(list)
		_links()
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
	_links()

func _links() -> void:
	var links:=Hub.row(list,16)
	for tab in [["CALENDAR","Календарь ↗"],["CYBERSHOKE","CYBERSHOKE ↗"]]:
		var button:=Hub.action(links,tab[1],navigate_action.bind(tab[0]),false,false,35 if compact else 60)
		button.add_theme_font_size_override("font_size",19 if compact else 22)
		button.add_theme_font_override("font",Hub.BOLD)
		button.custom_minimum_size.x=195 if compact else 221
		button.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN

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
		var style:=Hub.surface(Hub.ACTIVE if selected else Hub.ALT,HOT if selected else Hub.LINE,0)
		style.content_margin_left=8
		style.content_margin_right=9
		cards[i].add_theme_stylebox_override("panel",style)
		selectors[i].add_theme_color_override("font_color",INK)
	var active: Dictionary=drills[chosen]
	_hero(active,drills.size())
	var layout:=_pad(detail,15 if compact else 42,4 if compact else 26)
	layout.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var info:=Hub.column(layout,3 if compact else 20)
	_skill_forecast(info,active)
	_rule(info)
	var values:=HFlowContainer.new()
	values.add_theme_constant_override("h_separation",16)
	values.add_theme_constant_override("v_separation",6)
	info.add_child(values)
	var xp:=str(active.get("xp","—"))
	var metrics:=[["Прирост OVR",active.get("ovr","—"),HOT],["Опыт",xp+" XP" if xp!="—" else xp,INK],["Энергия после",active.get("after_energy","—"),INK],["Остаток лимита",active.get("after_budget","—"),INK]]
	for item in metrics:
		var col:=Hub.column(values,4)
		col.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		_text(col,item[0],14 if compact else 19,DIM)
		_text(col,str(item[1]),22 if compact else 35,item[2],true)
		if item!=metrics.back():
			var spacer:=Control.new()
			spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			values.add_child(spacer)
	var foot:=Hub.row(info,12)
	var meta:=Hub.column(foot,3)
	meta.custom_minimum_size.x=125
	meta.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_text(meta,"Нагрузка за день    "+str(snapshot.get("load","—")),16 if compact else 19,DIM,false,true)
	if float(snapshot.get("load_ratio",0.0))>0.0:
		var meter:=Hub.meter(meta,float(snapshot.load_ratio),1.0,4)
		meter.add_theme_stylebox_override("fill",Hub._flat(HOT,3))
	var button:=_start_button(foot,active,true)
	button.custom_minimum_size.x=244 if compact else 300
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	notice=_text(meta,button.tooltip_text if button.disabled else "Результат может отличаться от прогноза.",14 if compact else 19,Hub.RED if button.disabled else DIM,false,true)

func _hero(active: Dictionary,total: int) -> void:
	var hero:=PanelContainer.new()
	hero.add_theme_stylebox_override("panel",Hub._flat(Hub.INPUT,11))
	detail.add_child(hero)
	hero.custom_minimum_size.y=116 if compact else 270
	hero.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	var art:=TextureRect.new()
	art.name="TrainingIllustration"
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.texture=ILLUSTRATION
	hero.add_child(art)
	var gradient:=GradientTexture2D.new()
	gradient.gradient=Gradient.new()
	gradient.gradient.colors=PackedColorArray([Color("#101e30fa"),Color("#111d2fce"),Color("#15203460")])
	gradient.gradient.offsets=PackedFloat32Array([0.0,0.49,1.0])
	gradient.fill_to=Vector2.RIGHT
	var veil:=TextureRect.new()
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.texture=gradient
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hero.add_child(veil)
	var copy:=Hub.column(_pad(hero,15 if compact else 42,5 if compact else 20),3 if compact else 18)
	copy.alignment=BoxContainer.ALIGNMENT_CENTER
	if not compact: _text(copy,("МЕХАНИКА" if chosen<3 else "ТАКТИКА")+"    /    %02d ИЗ %02d"%[chosen+1,total],19,HOT,true)
	_text(copy,str(active["title"]),26 if compact else 56,INK,true,true)
	_text(copy,str(active["description"]),16 if compact else 26,INK,false,true)
	var tags:=HFlowContainer.new()
	tags.add_theme_constant_override("h_separation",16)
	tags.add_theme_constant_override("v_separation",4)
	copy.add_child(tags)
	_tag(tags,str(snapshot.get("duration","—")).replace(" мин"," минут"))
	_tag(tags,str(snapshot.get("energy_cost","—"))+" энергии")
	_tag(tags,"Эффективность "+str(snapshot.get("efficiency","—")).replace(",0%","%"))

# Seven-day counts are recorded sessions, not all XP-producing activities.
func _history_panel(history: Control) -> void:
	var hist_head:=Hub.row(history,8)
	_text(hist_head,"Практика за неделю",26,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var week: Array=snapshot.get("week",[])
	var total: String=str(snapshot.get("week_total",0))
	if bool(snapshot.get("week_partial",false)): total="≥ "+total
	if not week.is_empty() and total=="0" and not compact:
		var period:="За неделю"
		var finish:=int(week.back().get("day",0))
		if finish>0:
			var first:=Hub.ProfileDates.date(maxi(1,finish-6))
			var last:=Hub.ProfileDates.date(finish)
			var start:String=str(first.day)+(" "+MONTHS[first.month-1] if first.month!=last.month else "")
			period="С %s по %d %s"%[start,last.day,MONTHS[last.month-1]]
		_text(history,period+" занятий не было.",19,DIM,false,true)
		if snapshot.get("has_previous_session",false): _text(history,str(snapshot.last_session),16,DIM,false,true)
		return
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
		graph.custom_minimum_size.y=38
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

func _skill_forecast(info: VBoxContainer,active: Dictionary) -> void:
	var header:=Hub.row(info,12)
	_text(header,"Прогноз роста навыков",19 if compact else 26,INK,true,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for title in ["Сейчас","Прирост"]:
		var label:=_text(header,title,16 if compact else 19,DIM)
		label.custom_minimum_size.x=84 if compact else 105
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var rows:=Hub.column(info,2)
	rows.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var skill_rows: Array=active.get("skill_rows",[])
	for skill in skill_rows:
		var row:=Hub.row(rows,12)
		row.custom_minimum_size.y=26 if compact else 49
		row.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var title:=_text(row,str(skill["name"]),16 if compact else 26,INK,false,true)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		title.custom_minimum_size.x=150 if compact else 203
		var meter:=Hub.meter(row,float(skill["current"]),99,7 if compact else 10)
		meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		meter.size_flags_stretch_ratio=2.7
		meter.add_theme_stylebox_override("background",Hub._flat(Color("#253144"),5))
		meter.add_theme_stylebox_override("fill",Hub._flat(HOT,5))
		var delta: Variant=skill.get("delta")
		var gain_text: String="—" if delta==null else "%+.3f"%float(delta)
		for value in [["%.1f"%float(skill["current"]),INK],[gain_text,DIM if delta==null else (Hub.GREEN if float(delta)>0.0 else INK)]]:
			var label:=Hub.fixed_label(value[0],19 if compact else 26,value[1],84 if compact else 105)
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			row.add_child(label)
	if skill_rows.is_empty():
		for skill in active.get("skills",[]):
			_text(rows,str(skill),15,DIM,false,true)
