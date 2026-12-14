extends RefCounted
const Progress = preload("res://scripts/dm_progress.gd")
const View = preload("res://scripts/dm_progress_view.gd")
const Chart = preload("res://scripts/dm_progress_chart.gd")
const Duels = preload("res://scripts/dm_duel_stats.gd")
const Warmup = preload("res://scripts/dm_warmup_view.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Studio = preload("res://scripts/dm_studio.gd")
const SessionClock = preload("res://scripts/dm_session_clock.gd")
const MUTED := Studio.MUTE

static func picker(parent: Control,key: String,items: Array,selected: int) -> OptionButton:
	var p := OptionButton.new()
	p.name=key
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for item in items: p.add_item(str(item[0]),int(item[1]))
	p.select(maxi(0,p.get_item_index(selected)))
	parent.add_child(p)
	return p

static func duration(ui,parent: Control,connected: bool) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	Studio.copy(line,"Лимит времени",15,MUTED)
	var items := []
	for target in Progress.DURATIONS: items.append(["Без лимита" if target==0 else "%d мин"%target,target])
	var p := picker(line,"DMDuration",items,int(ui.get_meta("dm_target_minutes",0)))
	p.disabled=ui.activity_busy or connected or ui.dm_waiting
	p.tooltip_text="Только время на сервере. Энергия, усталость и другие ограничения действуют."
	p.item_selected.connect(func(i: int):
		if not ui.activity_busy: ui.set_meta("dm_target_minutes",p.get_item_id(i)))

# Shared columns keep both cohorts aligned; no relative bar or winner
# is inferred from incomplete samples. Counts always remain visible.
static func comparison_grid(parent: Control,warm: Array[Label],cold: Array[Label]) -> void:
	var grid := GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",2)
	grid.add_theme_constant_override("v_separation",2)
	parent.add_child(grid)
	var labels := ["Показатель","Матчи","Победы","Рейтинг","K/D","Первые дуэли","Усталость","Бонус"]
	for i in range(labels.size()):
		for col in range(3):
			var value: String = labels[i] if col==0 else ("С бонусом DM" if col==1 else "Без бонуса DM")
			var ink := MUTED if col==0 else (Studio.MINT if col==1 else Studio.ICE)
			var cell := Studio.copy(grid,value if i==0 or col==0 else "—",14 if i==0 or col==0 else 17,ink if i==0 or col==0 else Studio.INK,i==0 or col>0)
			cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if col==0 else HORIZONTAL_ALIGNMENT_CENTER
			cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			var fill := Studio.TILE if i%2==1 else Studio.SURFACE
			var skin := Studio.slab(fill.lerp(ink,0.10) if i==0 else fill,Color.TRANSPARENT,5)
			skin.set_corner_radius_all(3)
			cell.add_theme_stylebox_override("normal",skin)
			if col>0:
				if i==0: cell.name="DMFaceitWarm" if col==1 else "DMFaceitNone"
				elif col==1: warm.append(cell)
				else: cold.append(cell)

static func metric_card(parent: Control,caption: String) -> Label:
	var tile := Studio.tile(parent,Studio.TILE,8)
	tile.add_theme_constant_override("separation",1)
	Studio.copy(tile,caption,14,MUTED,false,true)
	var value := Studio.copy(tile,"—",23,Studio.INK,true)
	value.clip_text=true
	value.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return value

static func set_cohort(fields: Array[Label],e: Dictionary) -> void:
	var n := int(e["matches"])
	fields[0].text=View.count_text(e,"matches")
	if n<=0:
		for i in range(1,fields.size()): fields[i].text="—"
		return
	var openings := int(e["opening_win"])+int(e["opening_loss"])
	fields[1].text="%.1f%%"%(100.0*float(e["wins"])/n) if View.known(e,"wins") else "—"
	fields[2].text="%.2f"%(float(e["rating"])/n) if View.known(e,"rating") else "—"
	fields[3].text=Duels.kd([e["k"],e["d"]]) if View.known(e,"k") and View.known(e,"d") and int(e["d"])>0 else "—"
	fields[4].text="%.1f%%"%(100.0*float(e["opening_win"])/openings) if View.known(e,"opening_win") and View.known(e,"opening_loss") and openings>0 else "—"
	fields[5].text="%.1f"%(float(e["fatigue"])/n) if View.known(e,"fatigue") else "—"
	fields[6].text="+%.2f"%(float(e["bonus"])/n) if View.known(e,"bonus") else "—"

# Inspect a day without needing a precise hover over a narrow 90-day bar.
# The list contains only recorded sessions; gaps are not presented as zeroes.
static func daily_detail(parent: Control,chart: Chart,focus: Dictionary = {}) -> Callable:
	var box := Studio.tile(parent,Studio.SURFACE,10)
	box.name="DMProgressDay"
	var controls := Studio.line(box,8)
	var heading := Studio.copy(controls,"День тренировки",17,Studio.INK,true)
	heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var choice := OptionButton.new()
	choice.name="DMProgressDayChoice"
	choice.custom_minimum_size=Vector2(124,34)
	choice.add_theme_font_size_override("font_size",15)
	choice.tooltip_text="Выбери день с завершённой тренировкой"
	controls.add_child(choice)
	var report := Studio.copy(controls,"",16,Studio.MINT,true,true)
	report.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	report.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var update := func(index: int):
		if index<0 or index>=choice.item_count: return
		var point: Dictionary=chart.points[choice.get_item_id(index)]
		var gain := 0.0
		for delta in point.get("gain",{}).values(): gain+=float(delta)
		var growth := "+%.3f"%gain if View.known(point,"gain") else "—"
		report.text="Сессии: %d    ·    %s    ·    K / D: %s / %s    ·    В голову: %s    ·    Навыки: %s"%[point["sessions"],View.clock_text(point),View.count_text(point,"k"),View.count_text(point,"d"),View.count_text(point,"hs"),growth]
		report.mouse_filter=Control.MOUSE_FILTER_STOP
		report.tooltip_text=SessionClock.PARTIAL_HINT if SessionClock.partly_measured(point) else "Время всех завершённых тренировок за день начала сессии."
	choice.item_selected.connect(func(index: int):
		if index<0 or index>=choice.item_count: return
		focus["day"]=int(choice.get_item_metadata(index))
		update.call(index))
	var panel := box.get_parent() as PanelContainer
	return func(points: Array):
		var selected_date := int(focus.get("day",0))
		choice.clear()
		var selected_index := -1
		for index in range(points.size()-1,-1,-1):
			var point: Dictionary=points[index]
			if int(point.get("sessions",0))<1: continue
			choice.add_item(str(point["label"]),index)
			choice.set_item_metadata(choice.item_count-1,int(point["day"]))
			if selected_date==int(point["day"]): selected_index=choice.item_count-1
		panel.visible=choice.item_count>0
		if choice.item_count>0:
			choice.select(maxi(0,selected_index))
			update.call(choice.selected)
			if selected_date>0 and selected_index<0:
				focus.erase("day")
				report.text+="\nПрежняя дата недоступна в этом периоде. Показан последний день с тренировкой."

# 'since' in the period result has a fallback for old saves. Only describe a
# real observation start when the ledger itself recorded it.
static func _coverage(s: Dictionary,start: int,day: int,observed: int) -> String:
	if observed<=0: return "За этот период завершённых матчей с записью бонуса нет."
	var stamp: Variant=s.get("faceit_progress_since")
	if not (stamp is int or stamp is float) or not is_finite(float(stamp)) or floorf(float(stamp))!=stamp or stamp<1 or stamp>day:
		return "Дата начала учёта FACEIT не сохранилась. Данные могут быть неполными."
	if int(stamp)<=start: return ""
	var rows: Variant=s.get("faceit_progress_days")
	var bucket: Variant=View.bucket(rows,int(stamp),true) if rows is Dictionary else null
	if bucket is Dictionary:
		for key in ["warm","none"]:
			var entry: Variant=bucket.get(key)
			if not entry is Dictionary: continue
			var count: Variant=entry.get("matches")
			if (count is int or count is float) and is_finite(float(count)) and floorf(float(count))==count and count>0:
				var date := Dates.date(int(stamp))
				return "Данные FACEIT с %02d.%02d.%04d. Более ранние матчи не учтены."%[date["day"],date["month"],date["year"]]
	return "За часть периода данные FACEIT не сохранились."

static func build(ui,root: Control,s: Dictionary,focus: Dictionary = {}) -> void:
	# Keep the period common to both panels, including the FACEIT sample.
	var filters := Studio.line(root,8)
	Studio.title(filters,"Динамика тренировок","")
	var items := []
	for days in [7,30,90]: items.append(["%d дней"%days,days])
	var periods := picker(filters,"DMProgressPeriod",items,int(ui.get_meta("dm_progress_period",30)))
	periods.tooltip_text="Период для тренировок и сравнения матчей FACEIT"
	var metrics := picker(filters,"DMProgressMetric",[["Время DM",0],["K/min",1],["HS%",2],["Прирост навыков",3]],int(ui.get_meta("dm_progress_metric",0)))
	metrics.tooltip_text="Показатель на графике тренировок"
	for filter in [periods,metrics]:
		filter.size_flags_horizontal=Control.SIZE_FILL
		filter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		filter.custom_minimum_size=Vector2(189 if filter==metrics else 125,37)
		filter.clip_text=true
		filter.add_theme_font_size_override("font_size",15)
		filter.add_theme_stylebox_override("normal",Studio.slab(Studio.TILE,Studio.EDGE,6))
	var columns := BoxContainer.new()
	columns.add_theme_constant_override("separation",9)
	columns.vertical=Studio.Fonts.workspace_size(ui).x<1220
	root.add_child(columns)
	# Measure the scroll viewport, not a row widened by its own minimum size.
	var viewport := root.get_parent() as ScrollContainer
	if viewport!=null:
		var fit := func():
			if viewport.size.x>0: columns.vertical=viewport.size.x<1220
		viewport.resized.connect(fit)
		fit.call()
	var box := Studio.tile(columns,Studio.SURFACE,12)
	box.name="DMProgressCard"
	(box.get_parent() as Control).size_flags_stretch_ratio=1.8
	var kpis := Studio.line(box,6)
	var values: Array[Label]=[]
	for metric_title in ["Тренировки","Время на сервере","K/D","HS%","K/min"]:
		values.append(metric_card(kpis,metric_title))
	var graph_top := Studio.line(box,8)
	var graph_label := Studio.copy(graph_top,"",17,Studio.INK,true)
	var coverage := Studio.copy(graph_top,"",14,MUTED,false,true)
	coverage.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	coverage.name="DMProgressCoverage"
	var chart := Chart.new()
	chart.name="DMProgressChart"
	chart.studio_mode=true
	chart.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.add_child(chart)
	var intro := Studio.empty(box,ui,"DMProgressEmpty","За этот период тренировок нет","Выбери другой период или начни сессию на сервере DM.")
	var hint := Studio.copy(box,"",14,MUTED,false,true)
	var faceit := Studio.tile(columns,Studio.SURFACE,12)
	faceit.name="DMFaceitEffect"
	var header := Studio.line(faceit)
	var heading := Studio.copy(header,"Разминка перед FACEIT",19,Studio.INK,true,true)
	heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var readiness := Studio.copy(header,"",16,Studio.MINT,true)
	readiness.add_theme_stylebox_override("normal",Studio.slab(Color("#10332e"),Color("#23574e"),6))
	readiness.name="DMWarmupNow"
	readiness.mouse_filter=Control.MOUSE_FILTER_PASS
	var explanation := Studio.copy(faceit,"",14,Studio.INK,false,true)
	explanation.name="DMWarmupReason"
	explanation.mouse_filter=Control.MOUSE_FILTER_PASS
	Studio.copy(faceit,Warmup.RULE,14,MUTED,false,true)
	var warm: Array[Label]=[]
	var cold: Array[Label]=[]
	comparison_grid(faceit,warm,cold)
	var evidence := Studio.copy(faceit,"",14,MUTED,false,true)
	evidence.name="DMFaceitEvidence"
	evidence.mouse_filter=Control.MOUSE_FILTER_STOP
	evidence.tooltip_text="Завершённые матчи всех аккаунтов FACEIT. «Без бонуса» не означает «без тренировки». На результат влияют роль, ELO, усталость и соперники. Сравнение само по себе не доказывает эффект разминки."
	var days_menu := daily_detail(root,chart,focus)
	var render := func():
		var length := periods.get_selected_id()
		var kind := metrics.get_selected_id()
		ui.set_meta("dm_progress_period",length)
		ui.set_meta("dm_progress_metric",kind)
		var day := int(ui.career.get("day",1))
		var data := View.sessions(s,day,length)
		var total: Dictionary=data["total"]
		var kills := int(total["k"])
		var ticks := -1 if SessionClock.partly_measured(total) or not View.known(total,"minutes") or not View.known(total,"k") else SessionClock.total_ticks(total)
		var kd := Duels.kd([kills,total["d"]]) if View.known(total,"k") and View.known(total,"d") and int(total["d"])>0 else "—"
		var hs := "%.1f%%"%(100.0*float(total["hs"])/kills) if View.known(total,"hs") and View.known(total,"k") and kills>0 else "—"
		var texts := [View.count_text(total,"sessions"),View.clock_text(total),kd,hs,SessionClock.per_minute(kills,ticks)]
		for i in range(values.size()):
			values[i].text=texts[i]
			values[i].tooltip_text=texts[i]
			if i in [1,4] and SessionClock.partly_measured(total): values[i].tooltip_text+="\n"+SessionClock.PARTIAL_HINT
			values[i].mouse_filter=Control.MOUSE_FILTER_STOP
			var active: bool=i==[1,4,3,-1][kind]
			var accent := Studio.ICE if kind in [1,3] else Studio.MINT
			values[i].add_theme_color_override("font_color",accent if active else Studio.INK)
			var card := values[i].get_parent().get_parent() as PanelContainer
			var skin := Studio.slab(Studio.TILE.lerp(accent,0.07) if active else Studio.TILE,accent if active else Studio.EDGE,8)
			if active: skin.border_width_top=3
			card.add_theme_stylebox_override("panel",skin)
		var points: Array=data["points"]
		for point in points:
			var date := Dates.date(int(point["day"]))
			point["label"]="%02d.%02d"%[int(date["day"]),int(date["month"])]
		chart.configure(points,kind,["","","%",""][kind])
		days_menu.call(points)
		chart.custom_minimum_size.y=220
		graph_label.text=metrics.get_item_text(metrics.selected)
		chart.empty_message="Недостаточно данных для этого показателя"
		chart.visible=int(total["sessions"])>0
		intro.visible=not chart.visible and not data["incomplete"]
		hint.text="Сессии учитываются по дню начала." + (" Наведи на график, чтобы увидеть результат за день." if chart.visible else "")
		coverage.text="%s – %s   ·   Игровых дней: %d"%[str(points.front().get("label","—")),str(points.back().get("label","—")),points.size()] if not points.is_empty() else "—"
		if bool(data["partial"]): coverage.text+="   ·   Ранние тренировки могли сохраниться не полностью."
		if SessionClock.partly_measured(total): coverage.text+="   ·   Часть времени записана без секунд. «≥» — минимум, темп по неполному времени скрыт."
		if data["incomplete"]: coverage.text+="   ·   Сохранились не все показатели. Прочерк не означает ноль."
		var comparison := View.faceit(s,day,length)
		set_cohort(warm,comparison["warm"])
		set_cohort(cold,comparison["none"])
		var warmup := Warmup.describe(ui.career)
		readiness.text=warmup["badge"]
		readiness.tooltip_text=warmup["tip"]
		readiness.add_theme_color_override("font_color",Studio.MINT if warmup["active"] else MUTED)
		explanation.text=warmup["detail"]
		explanation.tooltip_text=warmup["tip"]
		var warm_count := int(comparison["warm"]["matches"])
		var cold_count := int(comparison["none"]["matches"])
		var range_note := _coverage(s,int(data["start"]),day,warm_count+cold_count) if warm_count+cold_count>0 or not comparison["incomplete"] else ""
		evidence.text="Все аккаунты FACEIT. Сравнение не доказывает эффект разминки."
		if not range_note.is_empty(): evidence.text=range_note+" "+evidence.text
		if comparison["incomplete"]:
			evidence.text="В архиве есть неполные записи. Значения без подтверждения не показаны. "+evidence.text
		elif mini(warm_count,cold_count)<10:
			evidence.text="Для сравнения нужно по 10 матчей. Осталось с бонусом: %d, без: %d. "%[maxi(0,10-warm_count),maxi(0,10-cold_count)]+evidence.text
	periods.item_selected.connect(func(_i: int): render.call())
	metrics.item_selected.connect(func(_i: int): render.call())
	render.call()
