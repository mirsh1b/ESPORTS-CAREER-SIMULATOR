extends VBoxContainer
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT

# AIM HUB skill analytics. Read-only historical snapshots, real forecast inputs.
const Hub=preload("res://scripts/aim_hub_ui.gd")
const Attr=preload("res://scripts/player_attributes.gd")
const Cal=preload("res://scripts/career_calendar.gd")
const ProGame=preload("res://scripts/pro_game_skill.gd")
const UI=preload("res://scripts/interface_ui.gd")
const Visual=preload("res://scripts/ui_visuals.gd")
const Assets=preload("res://scripts/visual_assets.gd")
const HOT=Hub.ORANGE
const SKY=Hub.SKY
const DIM=Hub.MUTED
const INK=Hub.WHITE
const GREEN=Hub.GREEN
var compact:=false
var dev: Dictionary
var today: int
var period:=7
var metric: String="ovr"
var chart_body: VBoxContainer
var sheet_body: VBoxContainer
var period_buttons: Dictionary={}
var historical: Dictionary={}
var recommend: Callable
var drill_rows: Array=[]
var blocked_reason: String=""
signal view_changed(days: int, key: String)

class Trend extends Control:
	var points: Array=[]
	var start_day: int
	var end_day: int
	var hover_day: int=-1
	func _ready() -> void:
		mouse_exited.connect(func():
			hover_day=-1
			queue_redraw()
		)
	func _plot() -> Rect2:
		return Rect2(57,15,maxf(40,size.x-89),maxf(40,size.y-46))
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var area:=_plot()
			var day:=roundi(lerpf(start_day,end_day,(event.position.x-area.position.x)/area.size.x)) if area.has_point(event.position) else -1
			if day!=hover_day:
				hover_day=day
				queue_redraw()
	func _draw() -> void:
		var f:=get_theme_default_font()
		var plot:=_plot()
		if points.is_empty():
			draw_string(f,Vector2(12,40),"Нет сохранённых значений за период",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,DIM)
			return
		var low: float=points[0].y
		var high: float=low
		for p in points:
			low=minf(low,p.y)
			high=maxf(high,p.y)
		var step:=maxf(0.1,ceilf((high-low)/3.0*10.0)/10.0)
		low=floorf(low/step)*step
		high=maxf(low+step*4,ceilf(high/step)*step)
		var divisions:=4 if plot.size.y>=96 else 2
		for i in range(divisions+1):
			var fraction:=float(i)/divisions
			var y:=plot.position.y+plot.size.y*fraction
			draw_line(Vector2(plot.position.x,y),Vector2(plot.end.x,y),Hub.LINE,1.0)
			draw_string(f,Vector2(0,y+5),"%.1f"%lerpf(high,low,fraction),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,DIM)
		var line:=PackedVector2Array()
		var prev_day: int=-999
		for p in points:
			var pos:=Vector2(plot.position.x+plot.size.x*float(p.x-start_day)/maxf(1,end_day-start_day),plot.position.y+plot.size.y*(high-p.y)/maxf(0.001,high-low))
			if not line.is_empty() and int(p.x)==prev_day+1:
				var prev:=line[line.size()-1]
				if minf(prev.y,pos.y)<plot.end.y-0.01:
					draw_colored_polygon(PackedVector2Array([prev,pos,Vector2(pos.x,plot.end.y),Vector2(prev.x,plot.end.y)]),Color(Hub.SKY,0.11))
				draw_line(prev,pos,SKY,2.4,true)
			line.append(pos)
			prev_day=int(p.x)
		for pos in line: draw_circle(pos,2.0 if points.size()>30 else 3.2,SKY,true,-1,true)
		if not line.is_empty(): draw_circle(line[-1],5.0,HOT,true,-1,true)
		for i in range(3):
			var d:=roundi(lerpf(start_day,end_day,float(i)/2.0))
			var x:=plot.position.x+plot.size.x*float(i)/2.0
			var label:=Cal.date_text(d).left(5) if d>=1 else "—"
			draw_string(f,Vector2(x-32,plot.end.y+23),label,HORIZONTAL_ALIGNMENT_CENTER,64,CHART_FONT_SIZE,DIM)
		if hover_day>=1:
			var x:=plot.position.x+plot.size.x*float(hover_day-start_day)/maxf(1,end_day-start_day)
			var reading: String="Нет записи"
			draw_line(Vector2(x,plot.position.y),Vector2(x,plot.end.y),Color(HOT,0.8),1.5,true)
			for i in range(points.size()):
				if int(points[i].x)==hover_day:
					reading="%.2f"%points[i].y
					draw_circle(line[i],5,HOT,true,-1,true)
					break
			var caption:=Cal.date_text(hover_day)+"   ·   "+reading
			var w:=Hub.BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE).x+22
			var px:=x+9 if x+w+9<plot.end.x else x-w-9
			draw_style_box(Hub._flat(Hub.INPUT,5),Rect2(px,plot.position.y,w,31))
			draw_string(Hub.BOLD,Vector2(px+11,plot.position.y+21),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,INK)

func text(p: Control,s: String,n: int=13,tint: Color=INK,strong: bool=false,wrap: bool=false) -> Label:
	var l: Label=Hub.strong_label(s,n,tint,wrap) if strong else Hub.label(s,n,tint,wrap)
	if not wrap: l.clip_text=false; l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	p.add_child(l)
	return l

func clear(p: Control) -> void:
	for child in p.get_children(): p.remove_child(child);child.queue_free()

func value(key: String) -> float:
	return float(dev["ovr"]) if key=="ovr" else float(dev["attributes"][key])

func name_for(key: String) -> String:
	return "Общий OVR" if key=="ovr" else UI.translate(str(Attr.LABELS[key]))

func past_value(key: String,day: int) -> Variant:
	var h: Dictionary=historical.get(day,{})
	if h.is_empty(): return null
	return float(h["ovr"]) if key=="ovr" else float(h["attributes"][key])

func delta(key: String) -> String:
	var past: Variant=past_value(key,today-period)
	return "—" if past==null else "%+.2f"%(value(key)-float(past))

func delta_color(key: String) -> Color:
	var old: Variant=past_value(key,today-period)
	if old==null: return DIM
	var difference:=value(key)-float(old)
	return GREEN if difference>0.0001 else (Hub.RED if difference< -0.0001 else DIM)

func configure(development: Dictionary,day: int,drills: Array,reason: String,callback: Callable,days: int=7,key: String="ovr") -> void:
	theme=Hub.platform_theme()
	add_theme_constant_override("separation",7)
	today=maxi(1,day)
	dev=Attr.history_snapshot(development,today)
	if dev.is_empty():
		text(self,"Характеристики пока недоступны.",14,DIM,false,true)
		return
	# Copy only 90 daily summaries. Never keep the mutable career or full ledger.
	for d in range(maxi(1,today-90),today):
		var h:=Attr.history_at(development,d)
		if not h.is_empty(): historical[d]={"ovr":h["ovr"],"attributes":h["attributes"]}
	period=days if days in [7,30,90] else 7
	metric=key if key=="ovr" or key in Attr.MECHANICS+Attr.MENTAL else "ovr"
	drill_rows=drills
	blocked_reason=reason
	recommend=callback
	_build()

func _build() -> void:
	var overview:=Hub.panel(self,"",Hub.LINE,Hub.PANEL,6 if compact else 13)
	var stat:=HFlowContainer.new()
	stat.add_theme_constant_override("h_separation",14)
	stat.add_theme_constant_override("v_separation",5)
	overview.add_child(stat)
	for entry in [["Общий OVR","%.1f"%value("ovr"),HOT],["Потенциал","%.0f"%float(dev["potential"]),SKY],["Стабильность","%.0f"%float(dev["consistency"]),INK],["Тренировок","%d"%int(dev["training_sessions"]),INK]]:
		var block: BoxContainer=Hub.row(stat,10) if compact else Hub.column(stat,2)
		block.custom_minimum_size.x=125
		text(block,entry[0],11,DIM,true).size_flags_vertical=Control.SIZE_SHRINK_CENTER
		text(block,entry[1],17 if compact else 25,entry[2],true)
	var layout: Control=Hub.row(self,9) if compact else self
	var upper: Control
	if compact:
		upper=Hub.column(layout,6)
		upper.custom_minimum_size.x=438
	else:
		var flow:=HFlowContainer.new()
		flow.add_theme_constant_override("h_separation",12)
		flow.add_theme_constant_override("v_separation",8)
		layout.add_child(flow)
		upper=flow
	var chart:=Hub.panel(upper,"",Hub.LINE,Hub.PANEL,7 if compact else 15)
	chart.get_parent().custom_minimum_size.x=438 if compact else 510
	chart.get_parent().size_flags_stretch_ratio=1.6
	var chart_header:=Hub.row(chart,6)
	text(chart_header,("Динамика" if compact else "Динамика  ·  "+Cal.date_text(today)),16,DIM,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for p in [7,30,90]:
		var button:=Hub.action(chart_header,"%d дн."%p,_period.bind(p),false,p==period,34)
		button.name="TrainingPeriod_%d"%p
		button.custom_minimum_size.x=76
		button.size_flags_horizontal=Control.SIZE_SHRINK_END
		period_buttons[p]=button
	chart_body=Hub.column(chart,5)
	var rec:=Hub.panel(upper,"",Hub.LINE,Hub.PANEL,6 if compact else 16)
	rec.get_parent().custom_minimum_size.x=310
	rec.get_parent().size_flags_stretch_ratio=1.0
	_build_recommendation(rec)
	if not compact:
		var heading:=Hub.row(self,8)
		text(heading,"Карта навыков",23,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		text(heading,"Выбери навык, чтобы увидеть его динамику",15,DIM)
	sheet_body=Hub.column(layout,5)
	if compact: sheet_body.size_flags_stretch_ratio=1.55
	_update()

func _build_recommendation(rec: Control) -> void:
	if not compact: text(rec,"Что улучшить",18,HOT,true)
	var weakest: String=Attr.MECHANICS[0]
	for k in Attr.MECHANICS+Attr.MENTAL:
		if value(k)<value(weakest): weakest=k
	if compact:
		text(rec,"Слабый навык: "+name_for(weakest)+"  ·  %.1f"%value(weakest),15,HOT,true,true)
	else:
		text(rec,name_for(weakest)+"  ·  %.1f"%value(weakest),26,INK,true,true)
		text(rec,"Самая низкая оценка среди десяти навыков.",15,DIM,false,true)
	var selected: Dictionary={}
	var best: float=0.0
	# Reuse the six forecasts already produced for the session catalogue.
	for drill in drill_rows:
		var kind:=str(drill.get("kind",""))
		if not bool(drill.get("available",false)) or weakest not in Attr.FOCUS.get(kind,[]): continue
		var gain:=float(drill.get("attribute_gains",{}).get(weakest,0.0))
		if gain>best:
			best=gain
			selected=drill
	if selected.is_empty():
		text(rec,"Нет доступного упражнения с положительным прогнозом для этого навыка.",13,DIM,false,true)
		if not blocked_reason.is_empty(): text(rec,blocked_reason,12,Hub.RED,false,true)
		return
	var kind:=str(selected["kind"])
	if compact:
		var quick:=Hub.action(rec,"%s  ·  %+.3f  →"%[selected["title"],best],recommend.bind(kind),true,false,35)
		quick.name="TrainingRecommendation"
		quick.tooltip_text="Открыть упражнение с наибольшим прогнозом роста навыка: "+name_for(weakest)
		return
	var r:=Hub.row(rec,12)
	r.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var icon:=TextureRect.new()
	icon.texture=Visual.texture(kind,true)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(84,58)
	r.add_child(icon)
	var col:=Hub.column(r,2)
	col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	text(col,str(selected["title"]),18,INK,true,true)
	text(col,"Прогноз навыка: %+.3f"%best,15,GREEN,true)
	text(rec,"Из доступных упражнений это даёт наибольший ожидаемый прирост.",14,DIM,false,true)
	var button:=Hub.action(rec,"Выбрать тренировку   →",recommend.bind(kind),true,false,45)
	button.name="TrainingRecommendation"

func _period(p: int) -> void:
	period=p
	for k in period_buttons:
		var b: Button=period_buttons[k]
		b.add_theme_stylebox_override("normal",Hub.surface(Hub.ACTIVE if k==period else Hub.ALT,HOT if k==period else Hub.LINE,5))
		b.add_theme_color_override("font_color",HOT if k==period else INK)
	_update()
	view_changed.emit(period,metric)

func _metric(k: String) -> void:
	if metric==k: return
	var owner:=get_viewport().gui_get_focus_owner()
	var restore:=is_instance_valid(owner) and is_ancestor_of(owner)
	metric=k
	_update()
	if restore:
		var selected:=find_child("TrainingMetric_"+k,true,false) as Button
		if is_instance_valid(selected): selected.grab_focus()
	view_changed.emit(period,metric)

func _update() -> void:
	clear(chart_body)
	clear(sheet_body)
	var head:=Hub.row(chart_body,10)
	text(head,name_for(metric),17 if compact else 22,INK,true,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text(head,"%.1f"%value(metric),19 if compact else 27,HOT,true)
	text(head,delta(metric),18,delta_color(metric),true)
	var chart:=Trend.new()
	chart.mouse_filter=Control.MOUSE_FILTER_PASS
	chart.custom_minimum_size.y=99 if compact else 158
	chart.start_day=today-period
	chart.end_day=today
	for d in range(maxi(1,today-period),today+1):
		var v: Variant=past_value(metric,d) if d!=today else value(metric)
		if v!=null: chart.points.append(Vector2(d,float(v)))
	chart_body.add_child(chart)
	var caption:=Hub.row(chart_body,8)
	text(caption,"%d / %d сохранённых срезов"%[chart.points.size(),period+1],11,DIM,false,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var reset:=Hub.action(caption,"Общий OVR",_metric.bind("ovr"),false,metric=="ovr",28)
	reset.name="TrainingMetric_ovr"
	reset.custom_minimum_size.x=158
	reset.size_flags_horizontal=Control.SIZE_SHRINK_END
	if past_value(metric,today-period)==null and not compact: text(caption,"Прирост пока недоступен",14,DIM,true)
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",12)
	flow.add_theme_constant_override("v_separation",8)
	sheet_body.add_child(flow)
	for group in [["Механика",Attr.MECHANICS],["Игровой интеллект",Attr.MENTAL]]:
		var panel:=Hub.panel(flow,"",Hub.LINE,Hub.PANEL,7 if compact else 11)
		panel.name="TrainingSkillGroup_"+("Mechanics" if group[1]==Attr.MECHANICS else "Mental")
		panel.get_parent().custom_minimum_size.x=339 if compact else 440
		panel.add_theme_constant_override("separation",3)
		var title:=Hub.row(panel,8)
		text(title,group[0],15 if compact else 17,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		text(title,"Уровень",14,DIM,true)
		text(title,"Δ %d дн."%period,14,DIM,true).custom_minimum_size.x=60 if compact else 78
		for key in group[1]:
			var r:=Hub.row(panel,8)
			var b:=Hub.action(r,name_for(key),_metric.bind(key),false,key==metric,35)
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.name="TrainingMetric_"+str(key)
			b.custom_minimum_size.x=173 if compact else 186
			b.size_flags_stretch_ratio=1.0
			var meter:=ProgressBar.new()
			meter.max_value=99
			meter.value=value(key)
			meter.show_percentage=false
			meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			meter.custom_minimum_size=Vector2(28 if compact else 50,7)
			meter.add_theme_stylebox_override("background",Hub._flat(Hub.LINE,4))
			meter.add_theme_stylebox_override("fill",Hub._flat(HOT if key==metric else SKY,4))
			r.add_child(meter)
			var num:=text(r,"%.1f"%value(key),15,INK,true)
			num.custom_minimum_size.x=48
			num.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			num.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			var d:=text(r,delta(key),13,delta_color(key),true)
			d.custom_minimum_size.x=51 if compact else 75
			d.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			d.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var map_panel:=Hub.panel(sheet_body,"",Hub.LINE,Hub.PANEL,7 if compact else 11)
	map_panel.name="TrainingSkillGroup_Maps"
	var maps:=HFlowContainer.new()
	maps.add_theme_constant_override("h_separation",7 if compact else 15)
	maps.add_theme_constant_override("v_separation",6)
	map_panel.add_child(maps)
	var title_col:=Hub.column(maps,2)
	title_col.custom_minimum_size.x=112 if compact else 150
	title_col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	text(title_col,"Знание карт",15 if compact else 17,INK,true)
	if not compact: text(title_col,"Текущая оценка",14,DIM)
	for k in Attr.MAPS:
		var tile:=Hub.row(maps,10)
		tile.custom_minimum_size.x=104 if compact else 178
		var art:=Assets.view(Assets.map_art(k),Vector2(37,39) if compact else Vector2(90,56)) as TextureRect
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tile.add_child(art)
		var col:=Hub.column(tile,2)
		col.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		text(col,str(k).capitalize(),15,DIM)
		text(col,"%.1f"%float(dev["maps"][k]),22,INK,true)

# This inner view is constructed only on first open. Each panel reads one
# exact career snapshot, including the professional level from that day.
static func details(ui,parent: Control,development: Dictionary) -> void:
	var day:=maxi(1,int(ui.career.get("day",development.get("age_day",1))))
	var current:=Attr.history_snapshot(development,day)
	if current.is_empty():
		parent.add_child(Hub.label("Характеристики пока недоступны.",16,DIM,true))
		return
	var past:=Attr.history_at(development,day-30)
	var compact_view:=UI.workspace_size(ui).y<928.0
	if compact_view: parent.add_theme_constant_override("separation",5)
	var toolbar:=Hub.row(parent,14)
	toolbar.name="TrainingHistoryBar"
	var panels: Array[Control]=[]
	var archived: Array[Control]=[]
	var heading:=Hub.strong_label("Характеристики игрока",25,INK)
	heading.custom_minimum_size.x=316
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	toolbar.add_child(heading)
	var hint:=Hub.label("",15,DIM,true)
	hint.name="TrainingHistoryHint"
	hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	toolbar.add_child(hint)
	var toggle:=Hub.action(toolbar,"30 ДНЕЙ НАЗАД",Callable(ui,"_toggle_training_history").bind(toolbar,panels,archived,day-30),false,false,39)
	toggle.name="TrainingHistoryToggle"
	toggle.disabled=past.is_empty()
	toggle.custom_minimum_size.x=211
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	toggle.tooltip_text="Показать точные характеристики на 30 игровых дней раньше."
	if past.is_empty():
		var entries: Variant=development.get("history_v1",[])
		var first:=day
		if entries is Array and not entries.is_empty() and entries[0] is Dictionary:
			first=int(entries[0].get("day",day))
		first=Attr.NpcPages.first_day(development,1,first)
		var remaining:=maxi(0,first+30-day)
		hint.text="История с игрового дня %d. До первого сравнения: %d дн."%[first,remaining] if remaining>0 else "Нет записи за игровой день %d."%(day-30)
	else:
		hint.text="Текущие значения · игровой день %d"%day
	for state in [current,past]:
		if state.is_empty(): continue
		var earlier:=int(state["day"])!=day
		var body:=Hub.column(parent,5 if compact_view else 12)
		body.name="TrainingSkillHistory" if earlier else "TrainingSkillCurrent"
		body.visible=not earlier
		if earlier: archived.append(body)
		else: panels.append(body)
		_details_snapshot(ui,body,state)

static func _details_snapshot(ui,body: Control,state: Dictionary) -> void:
	var wide:=UI.workspace_size(ui).x>=1200
	var tight:=UI.workspace_size(ui).y<928
	var stats:=Hub.panel(body,"",Hub.LINE,Hub.PANEL,5 if tight else 13)
	var top:=Hub.row(stats,4 if tight else 10)
	for pair in [["Общий OVR","%.1f"%float(state["ovr"]),HOT],["Потенциал","%.0f"%float(state["potential"]),SKY],["Стабильность","%.0f"%float(state["consistency"]),INK],["Пик OVR","%.1f"%float(state["peak_ovr"]),Hub.GOLD]]:
		Hub.metric(top,pair[0],pair[1],pair[2])
	var growth:=top if wide else Hub.row(stats,10)
	for pair in [["Возраст",str(int(state["age"]))],["Пик, лет" if tight else "Прогноз пика, лет",str(int(state["peak_age"]))],["Потолок OVR","%.1f"%float(state["age_ceiling"])],["Тренировок",str(int(state["training_sessions"]))],["XP в день","%.2f"%float(state["training_pace"])]]:
		Hub.metric(growth,pair[0],pair[1])
	var card:=Hub.panel(body,"",Hub.LINE,Hub.PANEL,5 if tight else 18)
	if tight: card.add_theme_constant_override("separation",3)
	card.name="ProGameSkill"
	var top_line:=Hub.row(card,18)
	var score:=ProGame.level(state)
	var title:=Hub.strong_label("Уровень про-игры",20,INK)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top_line.add_child(title)
	var level:=Hub.fixed_label("%.1f / 99  ·  %s"%[score,ProGame.label(score,true)],19,GREEN)
	level.name="ProGameLevel"
	top_line.add_child(level)
	var bar:=Hub.meter(card,score,99,5 if tight else 8)
	bar.add_theme_stylebox_override("background",Hub._flat(Hub.LINE,4))
	bar.add_theme_stylebox_override("fill",Hub._flat(GREEN,4))
	var factors:=Hub.row(card,15)
	var hint:=Hub.label("Кубки, праки и просмотры дают опыт до %.0f. Дальше нужны официалки."%ProGame.PRACTICE_CAP if tight else "Кубки любителей, праки и просмотры дают опыт до уровня %.0f. Официальные карты повышают адаптацию даже при поражении."%ProGame.PRACTICE_CAP,15,DIM,true)
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	factors.add_child(hint)
	for tier in ["T3","T2","T1"]:
		var penalty:=roundi((1.0-ProGame.multiplier(score,tier))*100.0)
		factors.add_child(Hub.fixed_label("%s: −%d%%"%[tier,penalty] if penalty>0 else "%s: 0%%"%tier,16,Hub.RED if penalty>0 else GREEN))
	skill_groups(ui,body,state,tight)

static func skill_groups(ui,body: Control,state: Dictionary,tight: bool,summary: bool=false) -> void:
	var grid:=HFlowContainer.new()
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	body.add_child(grid)
	for group in [["Механика",Attr.MECHANICS,HOT],["Игровой интеллект",Attr.MENTAL,SKY],["Знание карт",Attr.MAPS,GREEN]]:
		var panel:=Hub.panel(grid,group[0],Hub.LINE,Hub.PANEL,16 if summary else (6 if tight else 18))
		panel.get_parent().custom_minimum_size.x=357
		panel.add_theme_constant_override("separation",12 if summary else (2 if tight else 19))
		var values: Dictionary=state["maps"] if group[1]==Attr.MAPS else state["attributes"]
		for key in group[1]:
			var entry:=Hub.column(panel,1 if tight else 7)
			var line:=Hub.row(entry,8)
			var label:=Hub.label(ui._t(str(Attr.LABELS[key])) if Attr.LABELS.has(key) else str(key).capitalize(),16,INK)
			label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			line.add_child(label)
			line.add_child(Hub.fixed_label("%.1f"%float(values[key]),18,group[2]))
			var meter:=Hub.meter(line if tight else entry,float(values[key]),100,5 if tight else 7)
			if tight:
				line.move_child(meter,1)
				meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
				meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				meter.size_flags_stretch_ratio=0.77
			meter.add_theme_stylebox_override("background",Hub._flat(Hub.LINE,4))
			meter.add_theme_stylebox_override("fill",Hub._flat(group[2],4))
