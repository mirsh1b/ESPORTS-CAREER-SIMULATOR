extends "res://scripts/faceit_ui/kit.gd"

static func pro_game_panel(ui,parent: Control,development: Dictionary) -> void:
	var ru: bool=ui.ui_language=="ru"
	var value := ProGame.level(development)
	var card: VBoxContainer=ui._card(parent,"УРОВЕНЬ ПРО-ИГРЫ" if ru else "PRO PLAY LEVEL","",0)
	card.name="ProGameSkill"
	var heading: Label=ui._label("%.1f / 99 · %s"%[value,ProGame.label(value,ru)],17,GREEN,true)
	heading.name="ProGameLevel"
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(heading)
	card.add_child(ui._progress(value,GREEN))
	var factors := HFlowContainer.new()
	factors.add_theme_constant_override("h_separation",10)
	card.add_child(factors)
	for tier in ["T3","T2","T1"]:
		var penalty := roundi((1.0-ProGame.multiplier(value,tier))*100.0)
		factors.add_child(ui._label("%s: −%d%%"%[tier,penalty] if penalty>0 else "%s: 0%%"%tier,12,RED if penalty>0 else GREEN,true))
	var hint: Label=ui._label("Адаптация к про-сцене. Растёт только после официальных карт, даже при поражении. Не меняет OVR или FACEIT. Проценты — штраф к боевой эффективности, не к рейтингу." if ru else "Professional adaptation. Grows only after official maps, even losses. Does not change OVR or FACEIT. Percentages are combat-power penalties, not rating penalties.",12,MUTED,false)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(hint)

static func attribute_panel(ui, parent: Control, development: Dictionary) -> void:
	var current_day := maxi(1,int(ui.career.get("day",development.get("age_day",1))))
	var historical_day := current_day-30
	var current_state := Attributes.history_snapshot(development,current_day)
	var historical_state := Attributes.history_at(development,historical_day)
	if current_state.is_empty():
		return
	var ru: bool=ui.ui_language=="ru"
	var history_bar := HBoxContainer.new()
	history_bar.name="TrainingHistoryBar"
	history_bar.add_theme_constant_override("separation",10)
	history_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(history_bar)
	var current_roots: Array[Control]=[]
	var historical_roots: Array[Control]=[]
	var history_button: Button = ui._button("30 ДНЕЙ НАЗАД" if ru else "30 DAYS AGO",Callable(ui,"_toggle_training_history").bind(history_bar,current_roots,historical_roots,historical_day),false)
	history_button.name="TrainingHistoryToggle"
	history_button.custom_minimum_size=Vector2(178,36)
	history_button.disabled=historical_state.is_empty()
	history_button.tooltip_text=("Показать точные характеристики на 30 игровых дней раньше." if ru else "Show the exact player attributes from 30 in-game days earlier.")
	history_bar.add_child(history_button)
	var history_hint: Label = ui._label("",12,MUTED,false)
	history_hint.name="TrainingHistoryHint"
	history_hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	history_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	history_bar.add_child(history_hint)
	if historical_state.is_empty():
		var rows: Variant=development.get("history_v1",[])
		var first_day := current_day
		if rows is Array and not rows.is_empty() and rows[0] is Dictionary:
			first_day=int(rows[0].get("day",current_day))
		first_day=Attributes.NpcPages.first_day(development,1,first_day)
		var remaining := maxi(0,first_day+30-current_day)
		history_hint.text=("История накапливается с игрового дня %d · первый точный срез будет доступен через %d дн." if ru else "History is collecting from game day %d · the first exact snapshot will be available in %d days.")%[first_day,remaining]
	else:
		history_hint.text=("Текущие значения · день %d · доступен срез за день %d" if ru else "Current values · day %d · snapshot available for day %d")%[current_day,historical_day]
	var compact: bool=ui.page_scroll.size.x<860.0
	if compact:
		var views: Array[VBoxContainer]=RuntimeUI.workspace_tabs(ui,parent,"TrainingSkill",["Обзор","Механика","Игровой интеллект","Карты"] if ru else ["Overview","Mechanics","Game intelligence","Maps"])
		for index in range(views.size()):
			var current_root := VBoxContainer.new()
			current_root.name="TrainingSkillCurrent_%d"%index
			views[index].add_child(current_root)
			current_roots.append(current_root)
			_attribute_page(ui,current_root,current_state,index)
			if not historical_state.is_empty():
				var historical_root := VBoxContainer.new()
				historical_root.name="TrainingSkillHistory_%d"%index
				historical_root.visible=false
				views[index].add_child(historical_root)
				historical_roots.append(historical_root)
				_attribute_page(ui,historical_root,historical_state,index)
	else:
		var current_root := VBoxContainer.new()
		current_root.name="TrainingSkillCurrent"
		parent.add_child(current_root)
		current_roots.append(current_root)
		_attribute_page(ui,current_root,current_state,-1)
		if not historical_state.is_empty():
			var historical_root := VBoxContainer.new()
			historical_root.name="TrainingSkillHistory"
			historical_root.visible=false
			parent.add_child(historical_root)
			historical_roots.append(historical_root)
			_attribute_page(ui,historical_root,historical_state,-1)

static func _attribute_page(ui,parent: Control,state: Dictionary,group_index: int) -> void:
	if group_index<=0:
		_attribute_summary(ui,parent,state)
	if group_index<0:
		var grid := GridContainer.new()
		grid.columns=3
		grid.add_theme_constant_override("h_separation",15)
		grid.add_theme_constant_override("v_separation",10)
		parent.add_child(grid)
		for group in ["MECHANICS","GAME INTELLIGENCE","MAP KNOWLEDGE"]:
			_attribute_group(ui,grid,state,group)
	elif group_index>0:
		var group_name: String=["MECHANICS","GAME INTELLIGENCE","MAP KNOWLEDGE"][group_index-1]
		_attribute_group(ui,parent,state,group_name)

static func _attribute_summary(ui,parent: Control,state: Dictionary) -> void:
	var identity: VBoxContainer=ui._card(parent,"ХАРАКТЕРИСТИКИ ИГРОКА","Индивидуальное развитие и специализация",0)
	var description: Label=ui._label(ui._t("%.1f OVR · Age %d · Potential %.0f · Consistency %.0f")%[float(state["ovr"]),int(state["age"]),float(state["potential"]),float(state["consistency"])],15,GREEN,true)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(description)
	pro_game_panel(ui,identity,state)
	var growth: Label=ui._label("%s %.1f  ·  %s %d  ·  %s %.1f"%[ui._t("AGE CEILING"),float(state["age_ceiling"]),ui._t("PROJECTED PEAK AGE"),int(state["peak_age"]),ui._t("CAREER PEAK OVR"),float(state["peak_ovr"])],14,WHITE,true)
	growth.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(growth)
	var workload: Label=ui._label("%s %d  ·  %s %.2f"%[ui._t("TRAINING SESSIONS"),int(state["training_sessions"]),ui._t("PRACTICE XP PER DAY"),float(state["training_pace"])],12,MUTED,false)
	workload.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(workload)

static func _attribute_group(ui,parent: Control,state: Dictionary,group: String) -> void:
	var panel: VBoxContainer=ui._card(parent,group,"",0)
	panel.name="TrainingSkillGroup_"+group.replace(" ","_")
	var values: Dictionary=state["attributes"] if group in ["MECHANICS","GAME INTELLIGENCE"] else state["maps"]
	var keys: Array=Attributes.MECHANICS if group=="MECHANICS" else (Attributes.MENTAL if group=="GAME INTELLIGENCE" else Attributes.MAPS)
	for key in keys:
		var line := HBoxContainer.new()
		panel.add_child(line)
		var label: Label=ui._label(str(Attributes.LABELS.get(key,key)),12,WHITE,false)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(label)
		line.add_child(ui._label("%.1f"%float(values[key]),12,Color("#ffd27a") if str(ui.active_page)=="TRAINING" and not ui.faceit_workspace else GREEN,true))
		var meter: ProgressBar=ui._progress(float(values[key]),Color("#ff922f") if str(ui.active_page)=="TRAINING" and not ui.faceit_workspace else GREEN)
		meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		meter.custom_minimum_size.x=45
		line.add_child(meter)
		line.move_child(meter,1)
