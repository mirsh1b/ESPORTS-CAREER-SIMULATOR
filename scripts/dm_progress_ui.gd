extends RefCounted
const Progress = preload("res://scripts/dm_progress.gd")
const Chart = preload("res://scripts/dm_progress_chart.gd")
const Duels = preload("res://scripts/dm_duel_stats.gd")
const Form = preload("res://scripts/player_form.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Studio = preload("res://scripts/dm_studio.gd")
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

# One aligned pair of rows, always over the same period and only for
# completed matches with an observed warm-up state.
static func cohort_line(parent: Control,key: String,caption: String,tint: Color) -> Array[Label]:
	var box := Studio.tile(parent,Studio.TILE,13)
	var row := Studio.line(box,6)
	var title := Studio.copy(row,caption,17,tint,true)
	title.name=key
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.size_flags_stretch_ratio=1.35
	var fields: Array[Label]=[]
	for tag in ["Матчи","Победы","Рейтинг","K/D","Первые дуэли","Усталость","Бонус"]:
		var block := VBoxContainer.new()
		block.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		block.add_theme_constant_override("separation",1)
		row.add_child(block)
		Studio.copy(block,tag,14,MUTED)
		fields.append(Studio.copy(block,"—",20,Studio.INK,true))
	return fields

static func set_cohort(fields: Array[Label],e: Dictionary) -> void:
	var n := int(e["matches"])
	fields[0].text=str(n)
	if n<=0:
		for i in range(1,fields.size()): fields[i].text="—"
		return
	var openings := int(e["opening_win"])+int(e["opening_loss"])
	fields[1].text="%.1f%%"%(100.0*float(e["wins"])/n)
	fields[2].text="%.2f"%(float(e["rating"])/n)
	fields[3].text=Duels.kd([e["k"],e["d"]])
	fields[4].text="%.1f%%"%(100.0*float(e["opening_win"])/openings) if openings>0 else "—"
	fields[5].text="%.1f"%(float(e["fatigue"])/n)
	fields[6].text="+%.2f"%(float(e["bonus"])/n)

static func build(ui,root: Control,s: Dictionary) -> void:
	var box := Studio.tile(root)
	box.name="DMProgressCard"
	var filters := Studio.line(box)
	var heading := Studio.title(filters,"Динамика тренировок","")
	var hint := Studio.copy(heading,"",15,MUTED,false,true)
	var items := []
	for days in [7,30,90]: items.append(["%d дней"%days,days])
	var periods := picker(filters,"DMProgressPeriod",items,int(ui.get_meta("dm_progress_period",30)))
	var metrics := picker(filters,"DMProgressMetric",[["Минуты DM",0],["K/min",1],["HS%",2],["Прирост навыков",3]],int(ui.get_meta("dm_progress_metric",0)))
	for filter in [periods,metrics]:
		filter.size_flags_horizontal=Control.SIZE_FILL
		filter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		filter.custom_minimum_size=Vector2(218 if filter==metrics else 152,43)
		filter.clip_text=true
	var kpis := Studio.line(box)
	var values: Array[Label]=[]
	for metric_title in ["Тренировки","Время на сервере","K/D","HS%","K/min"]:
		values.append(Studio.metric(kpis,metric_title,"—"))
	var chart := Chart.new()
	chart.name="DMProgressChart"
	chart.studio_mode=true
	box.add_child(chart)
	var intro := Studio.empty(box,ui,"DMProgressEmpty","За этот период тренировок нет","Выбери другой период или начни сессию на сервере DM. Здесь появятся время, точность и прирост навыков.")
	var coverage := Studio.copy(box,"",14,MUTED,false,true)
	coverage.name="DMProgressCoverage"
	var faceit := Studio.tile(root)
	faceit.name="DMFaceitEffect"
	var header := Studio.line(faceit)
	Studio.title(header,"Разминка перед FACEIT","Для бонуса: от 9 до 30 минут DM при усталости ниже 35.")
	var readiness := Studio.copy(header,"",19,Studio.MINT,true)
	readiness.add_theme_stylebox_override("normal",Studio.slab(Color("#10332e"),Color("#23574e"),9))
	var warm := cohort_line(faceit,"DMFaceitWarm","С бонусом DM",Studio.MINT)
	var cold := cohort_line(faceit,"DMFaceitNone","Без бонуса DM",Studio.ICE)
	var evidence := Studio.copy(faceit,"",15,MUTED,false,true)
	evidence.name="DMFaceitEvidence"
	var render := func():
		var length := periods.get_selected_id()
		var kind := metrics.get_selected_id()
		ui.set_meta("dm_progress_period",length)
		ui.set_meta("dm_progress_metric",kind)
		var day := int(ui.career.get("day",1))
		var data := Progress.period(s,day,length)
		var total: Dictionary=data["total"]
		var kills := int(total["k"])
		var mins := int(total["minutes"])
		var texts := [str(total["sessions"]),"%d мин"%mins,Duels.kd([kills,total["d"]]),"%.1f%%"%(100.0*float(total["hs"])/kills) if kills>0 else "—","%.2f"%(float(kills)/mins) if mins>0 else "—"]
		for i in range(values.size()):
			values[i].text=texts[i]
			values[i].add_theme_color_override("font_color",Studio.MINT if i==[1,4,3,-1][kind] else Studio.INK)
		var points: Array=data["points"]
		for point in points:
			var date := Dates.date(int(point["day"]))
			point["label"]="%02d.%02d"%[int(date["day"]),int(date["month"])]
		chart.configure(points,kind,["","","%",""][kind])
		chart.custom_minimum_size.y=247
		chart.empty_message="Недостаточно данных для этого показателя"
		chart.visible=mins>0
		intro.visible=not chart.visible
		hint.text="Сессии учитываются по дню начала." + (" Наведи на график, чтобы увидеть результат за день." if chart.visible else "")
		coverage.text="%s - %s   /   Игровых дней: %d"%[str(points.front().get("label","—")),str(points.back().get("label","—")),points.size()] if not points.is_empty() else "—"
		if bool(data["partial"]): coverage.text+="   ·   С дня %d история полная, более ранние данные могут быть неполными."%data["since"]
		var comparison := Progress.faceit_period(s,day,length)
		set_cohort(warm,comparison["warm"])
		set_cohort(cold,comparison["none"])
		readiness.text="Бонус сейчас   +%.2f"%Form.dm_warmup_bonus(ui.career)
		evidence.text="Завершённые матчи всех аккаунтов FACEIT. «Без бонуса» не означает «без тренировки». На результат влияют роль, ELO, усталость и соперники. Сравнение само по себе не доказывает эффект разминки."
		if mini(int(comparison["warm"]["matches"]),int(comparison["none"]["matches"]))<10:
			evidence.text+="\nДля сравнения нужно хотя бы по 10 матчей в каждой группе."
	periods.item_selected.connect(func(_i: int): render.call())
	metrics.item_selected.connect(func(_i: int): render.call())
	render.call()
