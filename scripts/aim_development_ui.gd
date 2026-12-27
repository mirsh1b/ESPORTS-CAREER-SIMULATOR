extends RefCounted
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT

# Training-only presentation. The FACEIT profile retains its own dense layout.
const Hub = preload("res://scripts/aim_hub_ui.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Roles = preload("res://scripts/role_system.gd")
const RoleDisplay = preload("res://scripts/role_choice.gd")
const CareerStats = preload("res://scripts/career_stats.gd")
const STATUS = {"ON FIRE":"На пике","GOOD":"Хорошая форма","STEADY":"Стабильная форма","OUT OF FORM":"Не в форме","SLUMP":"Спад формы"}

# Small native insignia stay sharp at fractional UI scales.
class RoleMark extends Control:
	var role: String
	var ink: Color
	func _init(key: String, side: int) -> void:
		role=key
		ink=RoleDisplay.ink(key)
		custom_minimum_size=Vector2(side,side)
		size_flags_vertical=Control.SIZE_SHRINK_CENTER
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r:=size.x/2.0
		draw_set_transform(Vector2(r,r),0.0,Vector2.ONE*r/24.0)
		draw_circle(Vector2.ZERO,23,Color(ink,0.10))
		draw_arc(Vector2.ZERO,22,0.0,TAU,48,Color(ink,0.32),1.2,true)
		match role:
			"ENTRY":
				for x in [-9,0]:
					draw_polyline(PackedVector2Array([Vector2(x,-10),Vector2(x+10,0),Vector2(x,10)]),ink,3.0,true)
			"AWP":
				draw_arc(Vector2.ZERO,10.5,0.0,TAU,32,ink,2.0,true)
				draw_circle(Vector2.ZERO,2.5,ink)
				for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					draw_line(v*7,v*15,ink,2.0,true)
			"SUPPORT":
				draw_polyline(PackedVector2Array([Vector2(-11,-9),Vector2(0,-13),Vector2(11,-9),Vector2(9,6),Vector2(0,13),Vector2(-9,6),Vector2(-11,-9)]),ink,2.2,true)
				draw_line(Vector2(0,-6),Vector2(0,5),ink,2.5,true)
				draw_line(Vector2(-5.5,-0.5),Vector2(5.5,-0.5),ink,2.5,true)
			"RIFLER":
				for x in [-8,0,8]:
					draw_line(Vector2(x-4,9),Vector2(x+4,-9),ink,4.0,true)
			"IGL":
				draw_polyline(PackedVector2Array([Vector2(-9,7),Vector2(-13,-7),Vector2(-6,-2),Vector2(0,-11),Vector2(6,-2),Vector2(13,-7),Vector2(9,7),Vector2(-9,7)]),ink,2.2,true)
				draw_line(Vector2(-8,11),Vector2(8,11),ink,2.0,true)

static func _bar(parent: Control, value: float, ink: Color, maximum: float=100.0) -> void:
	var bar:=Hub.meter(parent,value,maximum,7)
	bar.add_theme_stylebox_override("background",Hub._flat(Hub.LINE,4))
	bar.add_theme_stylebox_override("fill",Hub._flat(ink,4))

static func _record(parent: Control, role: String, period: int, data: Dictionary, tight: bool) -> void:
	var box:=Hub.column(parent,4)
	box.name="RoleKD_%s_%dD"%[role,period]
	box.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var kd:=float(data.get("kd",-1))
	var maps:=int(data.get("matches",0))
	var kills:=int(data.get("kills",0))
	var deaths:=int(data.get("deaths",0))
	var available:=bool(data.get("available",false))
	var ink:=Hub.GREEN if kd>=1.15 else (Hub.GOLD if kd>=0.95 else Hub.RED)
	var head:=Hub.row(box,8)
	head.add_child(Hub.fixed_label("%.2f"%kd if available else "—",22 if tight else 26,ink if available else Hub.MUTED))
	var label:=Hub.label("K/D  ·  %d дн."%period,15,Hub.MUTED)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	head.add_child(label)
	var stats:=Hub.label(("Карт: %d · %d / %d" if tight else "Карт: %d    ·    %d K   /   %d D")%[maps,kills,deaths],14,Hub.MUTED)
	stats.mouse_filter=Control.MOUSE_FILTER_PASS
	stats.tooltip_text="%d дн. · Карт: %d · Убийств: %d · Смертей: %d"%[period,maps,kills,deaths]
	box.add_child(stats)

static func roles(ui,parent: Control,profile: Dictionary) -> void:
	Roles.init_profile(profile)
	var size:=UI.workspace_size(ui)
	var tight:=size.y<770.0
	var heading:=Hub.row(parent,8)
	heading.custom_minimum_size.y=36 if tight else 52
	heading.add_child(Hub.fixed_label("Мастерство ролей",24 if tight else 29))
	var current:=Hub.strong_label("Основная роль: %s"%RoleDisplay.title(profile["preferred_role"],true),16,Hub.ORANGE)
	current.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	current.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	current.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(current)
	# Keep all five rows together; the shared list still handles keyboard and focus.
	var rows:=UI.bounded_list(parent,1500,"TrainingRoleList")
	rows.add_theme_constant_override("separation",6 if tight else 12)
	var today:=int(ui.career.get("day",1))
	var periods: Array=[30,365]
	var totals:=CareerStats.role_kd_windows(ui.career,Roles.ROLES,periods,today)
	var state: Dictionary={"heading":current,"primary":str(profile["preferred_role"]),"cards":{},"tight":tight,
		"stamp":Calendar.stamp(ui.career),"scores":hash([profile["role_skills"],profile["role_matches"]]),
		"reason":ui._calendar_reason("TRAINING"),
		"capped":float(Attributes.progress_state(Attributes.ensure(ui.career))["used"])>=Attributes.DAILY_PRACTICE_LIMIT-0.00001}
	parent.set_meta("role_choice_view",state)
	for role in Roles.ROLES:
		var ink:=RoleDisplay.ink(role)
		var primary: bool=profile["preferred_role"]==role
		# init_profile normalized all five scores above.
		var skill:=float(profile["role_skills"][role])
		var card:=Hub.panel(rows,"",Hub.ORANGE if primary else Hub.LINE,Hub.ACTIVE if primary else Hub.PANEL,6 if tight else 16)
		var body:=Hub.row(card,12 if tight else 22)
		body.custom_minimum_size.y=51 if tight else clampf((size.y-405.0)/5.0,88.0,130.0)
		if size.x>1000: body.add_child(RoleMark.new(role,48 if tight else 64))
		var who:=Hub.column(body,4)
		who.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		who.size_flags_stretch_ratio=1.5
		who.add_child(Hub.strong_label(RoleDisplay.title(role,true),20 if tight else 25,ink))
		who.add_child(Hub.label(ui._t(str(Roles.DESCRIPTIONS[role])),14,Hub.MUTED,true))
		var mastery:=Hub.column(body,7)
		mastery.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		mastery.size_flags_stretch_ratio=1.12
		var score:=Hub.row(mastery,4)
		score.add_child(Hub.fixed_label("%.1f"%skill,20 if tight else 25,ink))
		var games:=Hub.label("/ 100    ·    Игр: %d"%int(profile["role_matches"].get(role,0)),14,Hub.MUTED)
		games.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		games.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		score.add_child(games)
		_bar(mastery,skill,ink)
		for period in periods:
			_record(body,role,period,totals[role][period],tight)
		var buttons: BoxContainer=Hub.row(body,8) if size.x>=1170 else Hub.column(body,3)
		buttons.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		buttons.size_flags_stretch_ratio=1.37 if size.x>=1170 else 0.88
		state["cards"][role]={"panel":card.get_parent(),"buttons":buttons,"skill":skill}
		_role_actions(ui,state,role)

static func _role_actions(ui,state: Dictionary,role: String) -> void:
	var buttons: BoxContainer=state["cards"][role]["buttons"]
	var skill:=float(state["cards"][role]["skill"])
	var primary: bool=state["primary"]==role
	var tight:=bool(state["tight"])
	var busy: bool=ui.match_busy or ui.activity_busy
	var reason: String=state["reason"]
	var capped:=bool(state["capped"])
	var choose:=Hub.action(buttons,"Основная" if primary else "Выбрать",Callable(ui,"_set_preferred_role").bind(role),false,primary,36 if tight else 43)
	choose.name="TrainingChoose_"+role
	choose.disabled=busy or ui.planner_running or primary
	if primary:
		choose.add_theme_color_override("font_disabled_color",Hub.ORANGE)
		choose.add_theme_stylebox_override("disabled",Hub._flat(Hub.ACTIVE))
	UI.set_button_hint(choose,ui._t("This role is already preferred.") if primary else ui._t("Finish the current activity first."))
	var train:=Hub.action(buttons,"Тренировать",Callable(ui,"_train_role").bind(role),primary,false,36 if tight else 43)
	train.name="TrainingRole_"+role
	train.disabled=busy or not reason.is_empty() or skill>=99.0 or capped
	if train.disabled:
		var why: String=ui._t("Finish the current activity first.") if busy else ui._t(reason)
		if why.is_empty():
			why=ui._t("Role mastery has reached its training limit.") if skill>=99.0 else ui._t("Daily training limit reached.")
		UI.set_button_hint(train,why)

# Choosing a preference does not rewrite a recorded map. Keep the table,
# pager and scroll position; only the previous and current actions change.
static func refresh_role_choice(ui,parent: Control,profile: Dictionary) -> bool:
	var state: Dictionary=parent.get_meta("role_choice_view",{})
	if state.is_empty() or str(state["stamp"])!=Calendar.stamp(ui.career): return false
	if state["scores"]!=hash([profile["role_skills"],profile["role_matches"]]): return false
	var previous:=str(state["primary"])
	var selected:=str(profile["preferred_role"])
	var current:=state["heading"] as Label
	var cards: Dictionary=state["cards"]
	if not is_instance_valid(current) or not cards.has(previous) or not cards.has(selected): return false
	for role in [previous,selected]:
		if not is_instance_valid(cards[role]["panel"]) or not is_instance_valid(cards[role]["buttons"]): return false
	if previous==selected: return true
	state["primary"]=selected
	current.text="Основная роль: %s"%RoleDisplay.title(selected,true)
	current.tooltip_text=current.text
	for role in [previous,selected]:
		var panel: PanelContainer=cards[role]["panel"]
		var buttons: BoxContainer=cards[role]["buttons"]
		var primary: bool=role==selected
		panel.add_theme_stylebox_override("panel",Hub.surface(Hub.ACTIVE if primary else Hub.PANEL,Hub.ORANGE if primary else Hub.LINE,6 if state["tight"] else 16))
		for child in buttons.get_children():
			buttons.remove_child(child)
			child.queue_free()
		_role_actions(ui,state,role)
		UI.stabilize_layout(buttons)
	return true

class RatingDial extends Control:
	var score: float
	func _init(value: float,side: int) -> void:
		score=value
		custom_minimum_size=Vector2.ONE*side
		size_flags_vertical=Control.SIZE_SHRINK_CENTER
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r:=size.x*0.43
		var center:=size/2
		var angle:=0.75*PI
		var fraction:=clampf(score/99.0,0.0,1.0)
		draw_arc(center,r,angle,angle+PI*1.5,96,Hub.LINE,8.0,true)
		draw_arc(center,r,angle,angle+PI*1.5*fraction,96,Hub.ORANGE,8.0,true)
		for i in range(21):
			var dir:=Vector2.from_angle(angle+PI*1.5*i/20.0)
			draw_line(center+dir*(r-8),center+dir*(r-12),Hub.MUTED,1.0,true)
		var px:=roundi(size.x*0.22)
		draw_string(Hub.BOLD,Vector2(0,center.y+px*0.2),"%.1f"%score,HORIZONTAL_ALIGNMENT_CENTER,size.x,px,Hub.WHITE)
		draw_string(Hub.BOLD,Vector2(0,center.y+px*0.88),"OVR / 99",HORIZONTAL_ALIGNMENT_CENTER,size.x,CHART_FONT_SIZE,Hub.ORANGE)

static func _recent(parent: Control,history: Array,tight: bool) -> void:
	if history.is_empty(): return
	parent.add_child(Hub.strong_label("Последние значения формы",15,Hub.MUTED))
	var strip:=Hub.row(parent,8)
	for i in range(maxi(0,history.size()-7),history.size()):
		var value:=float(history[i]["form"])
		var col:=Hub.column(strip,2)
		var ink:=Hub.ORANGE if i==history.size()-1 else Hub.SKY
		var point:=Hub.fixed_label("%d"%roundi(value),15,ink)
		col.add_child(point)
		var bar:=Hub.meter(col,value,100,26 if tight else 88)
		bar.fill_mode=ProgressBar.FILL_BOTTOM_TO_TOP
		bar.add_theme_stylebox_override("background",Hub._flat(Hub.INPUT,4))
		bar.add_theme_stylebox_override("fill",Hub._flat(Color(ink,0.75),4))

static func condition(ui,parent: Control,dev: Dictionary,ledger: Dictionary,reason: String) -> void:
	var size:=UI.workspace_size(ui)
	var tight:=size.y<780.0
	var top:=Hub.row(parent,12)
	top.custom_minimum_size.y=36 if tight else 52
	top.add_child(Hub.fixed_label("Состояние игрока",24 if tight else 29))
	var energy:=Hub.strong_label("Энергия  %d / 100"%int(Calendar.state(ui.career)["energy"]),16,Hub.ORANGE)
	energy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	energy.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	energy.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(energy)
	var columns: BoxContainer=Hub.row(parent,14) if size.x>=880 else Hub.column(parent,8)
	var left:=Hub.panel(columns,"Развитие игрока",Hub.LINE,Hub.PANEL,9 if tight else 23)
	var right:=Hub.panel(columns,"Форма перед матчем",Hub.LINE,Hub.PANEL,9 if tight else 23)
	for panel in [left,right]:
		panel.add_theme_constant_override("separation",5 if tight else 19)
	var hero:=Hub.row(left,20)
	hero.add_child(RatingDial.new(Attributes.overall(dev),106 if tight else 212))
	var details:=Hub.column(hero,8 if tight else 15)
	details.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	Hub.line(details,"Возраст",str(int(dev["age"])))
	Hub.line(details,"Прогноз пика, лет",str(int(dev["peak_age"])))
	Hub.line(details,"Потолок OVR по возрасту","%.1f"%Attributes.age_ceiling(dev),Hub.GOLD)
	var load_line:=Hub.row(left,8)
	var used:=float(ledger["used"])
	Hub.metric(load_line,"Нагрузка за день",("%.2f / %.1f"%[used,Attributes.DAILY_PRACTICE_LIMIT]).replace(".",","),Hub.ORANGE)
	Hub.metric(load_line,"Эффективность обучения",("%.1f%%"%(Attributes.practice_efficiency(ui.career,used)*100.0)).replace(".",","),Hub.GREEN)
	var ratio:=used/Attributes.DAILY_PRACTICE_LIMIT
	_bar(left,ratio,Hub.RED if ratio>=0.99999 else (Hub.GOLD if used>=Attributes.FULL_QUALITY_BUDGET else Hub.ORANGE),1)
	if not reason.is_empty(): left.add_child(Hub.label(ui._t(reason),15,Hub.RED,true))
	var last: Dictionary=ledger["last"]
	if not last.is_empty():
		left.add_child(Hub.label("Последний прирост: %s   ·   +%.3f OVR"%[ui._t(str(last["source"])),float(last["gain"])],15,Hub.WHITE,true))
	var sources:=PackedStringArray()
	for source in ["FOCUS","ROLE","FACEIT","TEAM","TOURNAMENT","TRIAL","AMATEUR","AIM_DUEL"]:
		if ledger["sources"].has(source): sources.append("%s %.1f XP"%[ui._t(source),float(ledger["sources"][source])])
	if not sources.is_empty(): left.add_child(Hub.label("   ·   ".join(sources),14,Hub.MUTED,true))
	var state:=Form.ensure(ui.career)
	var base:=float(ui.career.get("skill",34.0))
	var effect:=Form.modifier(state)
	var medical:=Injuries.describe(ui.career,int(ui.career.get("day",1)),ui.ui_language=="ru")
	if not medical.is_empty():
		var injury:=Hub.strong_label(medical,15,Hub.RED,true)
		injury.name="ConditionInjuryStatus"
		right.add_child(injury)
	var status:=Form.label(state)
	right.add_child(Hub.strong_label(STATUS.get(status,ui._t(status)),23,Hub.GREEN if effect>=0 else Hub.RED))
	var values:=Hub.row(right,8)
	Hub.metric(values,"Базовый OVR","%.1f"%base)
	Hub.metric(values,"Влияние формы","%+.1f"%effect,Hub.GREEN if effect>=0 else Hub.RED)
	Hub.metric(values,"Готовность","%.1f"%Form.effective_ovr(base,state),Hub.ORANGE)
	for pair in [["form","Форма"],["fatigue","Усталость"],["confidence","Уверенность"]]:
		var reading:=float(state[pair[0]])
		var bad:=reading>55 if pair[0]=="fatigue" else reading<40
		var row:=Hub.row(right,8)
		row.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var caption:=Hub.label(pair[1],16)
		caption.custom_minimum_size.x=154
		row.add_child(caption)
		var bar:=Hub.column(row)
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		_bar(bar,reading,Hub.RED if bad else Hub.GREEN)
		row.add_child(Hub.fixed_label("%.1f / 100"%reading,15,Hub.WHITE,124))
	_recent(right,state["history"],tight)
	right.add_child(Hub.label("Форма временно влияет на готовность. Базовый OVR не меняется.",15,Hub.MUTED,true))
	var recovery:=Hub.column(left,10)
	recovery.size_flags_vertical=Control.SIZE_EXPAND_FILL
	recovery.alignment=BoxContainer.ALIGNMENT_END
	recovery.add_child(Hub.label("При усталости от 60 матчи и тренировки недоступны. Час отдыха снимает до 8 пунктов, восемь часов сна — до 48.",15,Hub.MUTED,true))
	var actions:=Hub.row(recovery,8)
	var busy: bool=ui.match_busy or ui.activity_busy
	var reason_rest:=Calendar.reason(ui.career,"REST")
	var rest:=Hub.action(actions,"Выбрать время отдыха",Callable(ui,"_calendar_rest"),true,false,42)
	rest.disabled=busy or not reason_rest.is_empty()
	UI.set_button_hint(rest,ui._t("Finish the current activity first.") if busy else ui._t(reason_rest))
	var sleep:=Hub.action(actions,"Завершить день и поспать",Callable(ui,"_calendar_sleep"),false,false,42)
	sleep.disabled=busy
	UI.set_button_hint(sleep,ui._t("Finish the current activity first."))
