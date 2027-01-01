extends Node

const Decisions = preload("res://scripts/decision_ui.gd")
const Desk=preload("res://scripts/contracts_desk/visual.gd")
const K=preload("res://scripts/contracts_kit.gd")

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _skip_pro_live() -> void:
	if scene.activity_busy and scene.active_page=="PRO_LIVE":
		scene.pro_live_skip_requested=true

func _open_pro_link_setup() -> void:
	scene.faceit_workspace=false
	scene.faceit_login_required=false
	scene.social_notice="Для профессионального контракта нужно создать профиль LINK и привязать к нему хотя бы один аккаунт FACEIT. Публиковать связь не обязательно."
	scene._set_social_tab("LINK_PROFILE")

func _career_action(action: String, tag: String = "") -> void:
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if scene.match_busy or scene.activity_busy:
		return
	var command := State.CareerAction.new()
	match command.execute(scene.career, action, tag):
		State.CareerAction.Outcome.LINK_REQUIRED:
			_open_pro_link_setup()
		State.CareerAction.Outcome.TEAM_UNAVAILABLE:
			State.CareerModal.notice(scene,"Команда не создана","Нужно от 10 матчей на основном аккаунте, название из 2–24 символов и четыре доступных друга.")
		State.CareerAction.Outcome.BLOCKED:
			if action=="scrim": State.CareerModal.notice(scene,"Прак недоступен",load("res://scripts/team_scrims.gd").reason(scene.career))
		State.CareerAction.Outcome.NO_LINEUP:
			if action=="scrim":
				State.CareerModal.notice(scene,"Прак отложен","Не удалось собрать две свободные пятёрки одного уровня. Попробуй позже.")
				return
			scene._finish_activity()
		State.CareerAction.Outcome.AMATEUR:
			await scene._timed_activity(command.kind, command.duration)
			command.record_elapsed()
			scene._finish_activity()
		State.CareerAction.Outcome.LIVE:
			await _show_pro_match(command)
		State.CareerAction.Outcome.SAVE:
			var saved := SaveManager.stage_career(scene.career)
			scene._show_page("CAREER")
			if not saved:
				scene.page_container.add_child(scene._label("Не удалось сохранить прогресс. Он пока только в памяти.", 13, State.RED, true))

func _show_pro_match(command: State.CareerAction) -> void:
	scene._leave_party_for_activity()
	if command.kind=="TEAM SCRIM":
		var view: RefCounted=State.Views.ScrimLive.new()
		await view.play(scene,command)
		scene.activity_busy=true
		scene.activity_name=command.kind
		scene.pro_live_skip_requested=true
	else:
		await _play_pro_rounds(command)
	if not scene.is_inside_tree(): return
	if command.settle_live():
		scene.clock_advance.pause_after_match()
		if command.duration > 0:
			await scene._advance_clock(command.duration, true, command.participants, true)
		command.record_elapsed()
		if not scene.pro_live_skip_requested:
			await scene.get_tree().create_timer(1.0).timeout
		scene.pro_live_skip_requested = false
		scene.activity_progress = 0
		scene.activity_return_page = ""
	scene.pro_live_session = {}
	scene.pro_live_stage = ""
	scene.activity_busy = false
	scene.activity_name = ""
	scene._show_page("SCRIMS" if command.kind=="TEAM SCRIM" else "CAREER")
	scene._finish_activity()

func _play_pro_rounds(command: State.CareerAction) -> void:
	scene.pro_live_session = command.session
	scene.pro_live_stage = "PRE-MATCH"
	scene.pro_live_skip_requested = false
	scene.activity_return_page = "CAREER"
	scene.activity_busy = true
	scene.activity_name = command.kind
	scene.activity_progress = 0
	scene._show_page("PRO_LIVE")
	await scene.get_tree().create_timer(0.65).timeout
	while not command.finished():
		var completed := command.completed_rounds()
		var pause := command.intermission(completed)
		if pause != State.CareerAction.Intermission.NONE:
			_refresh_pro_stage("HALFTIME · SIDE SWITCH" if pause == State.CareerAction.Intermission.HALFTIME else "OVERTIME · SIDE SWITCH")
			if not scene.pro_live_skip_requested:
				await scene.get_tree().create_timer(0.7).timeout
		_refresh_pro_stage("LIVE · ROUND %d" % (completed + 1))
		if not scene.pro_live_skip_requested:
			await scene.get_tree().create_timer(0.24 * maxf(0.1, scene.match_pacing_scale)).timeout
		if not scene.is_inside_tree(): return
		command.play_round()
		_refresh_pro_stage("LIVE · ROUND %d" % command.completed_rounds())
		if not scene.pro_live_skip_requested:
			await scene.get_tree().create_timer(0.34 * maxf(0.1, scene.match_pacing_scale)).timeout
	if not scene.is_inside_tree(): return
	_refresh_pro_stage("FINAL")

func _refresh_pro_stage(stage: String) -> void:
	scene.pro_live_stage = stage
	State.Views.ProLiveUI.refresh(scene, scene.page_container, scene.pro_live_session, stage)

func _career_button(parent: Control, title: String, action: String, tag: String = "", accent: bool = false) -> void:
	var b: Button = scene._button(title, Callable(scene, "_career_action").bind(action, tag), accent)
	b.disabled = scene.match_busy or scene.activity_busy or (action in ["trial_match", "official"] and not State.Calendar.reason(scene.career, "TRIAL" if action == "trial_match" else "OFFICIAL").is_empty())
	parent.add_child(b)

func _career_line(parent: Control, value: String, strong: bool = false) -> void:
	var l: Label = scene._label(value, 13, State.TEXT if strong else State.MUTED, strong)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)

func _build_career() -> void:
	var desk: Control=State.Views.ContractsWorkspace.new()
	desk.name="CareerContractsDesk"
	scene.page_container.add_child(desk)
	desk.setup(scene)

# Build the financial report only when its tab is opened.
func _career_progress(parent: Control) -> void:
	var s:=State.ContractData.state(scene.career)
	var stages := ["UNKNOWN PLAYER","FACEIT PROSPECT","SEMI-PRO","T3 PROFESSIONAL","T2 PROFESSIONAL","T1 STAR","SCENE LEGEND"]
	var authority:=State.Respect.breakdown(scene.career)
	var hero:=Desk.sheet(parent)
	var bar:=Desk.heading(hero,scene._t(stages[State.ProCareer.stage(scene.career)]),"stats")
	K.button(scene,bar,"Рынок клубов",Callable(scene,"_show_page").bind("MARKET"))
	var metrics:=GridContainer.new()
	metrics.name="CareerFinancialReadouts"
	metrics.columns=4 if State.CyberDesign.width(scene)>=800 else 2
	metrics.add_theme_constant_override("h_separation",8)
	metrics.add_theme_constant_override("v_separation",8)
	hero.add_child(metrics)
	K.figure(scene,metrics,"Баланс",K.cash(int(s.balance)),K.TEAL)
	K.figure(scene,metrics,"Доход за карьеру",K.cash(int(s.earned)),K.GOLD)
	K.figure(scene,metrics,"Официальные карты",str(int(s.matches)),K.SKY)
	K.figure(scene,metrics,"Победы",str(int(s.wins)),K.TEAL)
	var layout:=State.CyberDesign.row(parent,State.CyberDesign.width(scene)>=890,10)
	var standing:=Desk.sheet(layout)
	K.heading(scene,standing,"Репутация   ·   "+State.Respect.tier(float(authority.score),scene.ui_language),"shield",K.TEAL)
	State.CyberDesign.meter(scene,standing,"Уважение",float(authority.score),K.TEAL)
	State.CyberDesign.meter(scene,standing,"Репутация",float(s.reputation),K.SKY)
	State.CyberDesign.meter(scene,standing,"Профессионализм",float(s.professionalism),K.GOLD)
	var report: Variant=State.Views.CyberCareer
	report._value(scene,standing,"Бонусы за победы",K.cash(int(s.win_bonuses)),K.TEAL)
	report._value(scene,standing,"Сумма трансферов",K.cash(int(s.transfer_fees)),K.GOLD)
	var record:=Desk.sheet(layout)
	K.heading(scene,record,"Выступления за клуб","cup",K.GOLD)
	var mean:="—" if int(s.matches)==0 else ("%.2f"%(float(s.rating_sum)/float(s.matches))).replace(".",",")
	report._value(scene,record,"Средний рейтинг",mean,K.SKY)
	report._value(scene,record,"Лучший рейтинг",("%.2f"%float(s.best_rating)).replace(".",",") if int(s.matches)>0 else "—",K.TEAL)
	report._value(scene,record,"Титулы T1",str(int(s.t1_titles)),K.GOLD)
	var tiers:=State.CyberDesign.row(record,true,6)
	for key in ["T3","T2","T1"]: K.figure(scene,tiers,"Карты "+key,str(int(s.appearances[key])))

func _open_role_choice(required: bool = false) -> void:
	if is_instance_valid(scene.role_choice_window) or scene.match_busy or scene.activity_busy or scene.planner_running:
		return
	scene.clock_running = false
	scene.clock_accumulator = 0.0
	var ru := scene.ui_language=="ru"
	var dialog := Window.new()
	scene.role_choice_window = dialog
	dialog.name = "PlayerRoleChoice"
	dialog.title = ("Выбери игровую роль" if ru else "Choose your playing role") if required else ("Сменить игровую роль" if ru else "Change playing role")
	dialog.transient = true
	dialog.exclusive = true
	dialog.unresizable = true
	dialog.visible = false
	scene.add_child(dialog)
	dialog.borderless=true
	dialog.transparent_bg=true
	dialog.set_meta(&"decision_surface",true)
	var surface := PanelContainer.new()
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell := Decisions._box(Color("#0e1929"),Color("#37546a"),15)
	shell.set_content_margin_all(26)
	shell.border_width_top=3
	surface.add_theme_stylebox_override("panel",shell)
	dialog.add_child(surface)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",14)
	surface.add_child(column)
	column.add_child(Decisions._line("КАРЬЕРА   /   ПРОФИЛЬ",13,Decisions.MINT,true,526))
	column.add_child(Decisions._line(dialog.title,26,Decisions.TEXT,true,526))
	column.add_child(Decisions._line("Навыки, матчи и ELO сохраняются при смене роли.",16,Decisions.SUB,false,526))
	var picker := State.RoleChoice.picker(str(scene.career.get("preferred_role","ENTRY")),ru)
	picker.name = "PlayerRolePicker"
	picker.custom_minimum_size.y=50
	picker.add_theme_font_size_override("font_size",18)
	column.add_child(picker)
	var description: Label = scene._label(State.RoleChoice.description(State.RoleChoice.selected(picker),ru),15,State.TEXT,false)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 50
	description.add_theme_font_size_override("font_size",17)
	column.add_child(description)
	picker.item_selected.connect(func(_index: int):
		description.text = State.RoleChoice.description(State.RoleChoice.selected(picker),ru))
	var notice: Label = scene._label("Роль можно менять в профиле между матчами." if ru else "Change your role in the profile between matches.",13,State.MUTED,false)
	notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	column.add_child(notice)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",12)
	column.add_child(actions)
	var confirm: Button = scene._button("Подтвердить роль",func():
		var previous := str(scene.career.get("preferred_role","ENTRY"))
		var confirmed: bool = not State.RoleChoice.needs_choice(scene.career)
		if not State.RoleChoice.choose(scene.career,State.RoleChoice.selected(picker)): return
		State.Roles.player_data(scene.career)
		if not SaveManager.stage_career(scene.career):
			scene.career["preferred_role"] = previous
			scene.career["role_choice_confirmed"] = confirmed
			notice.text = "Не удалось сохранить. Повтори попытку." if ru else "Save failed. Try again."
			return
		scene.role_choice_window = null
		dialog.queue_free()
		scene._show_page(scene.active_page),true)
	confirm.name = "PlayerRoleConfirm"
	confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Decisions.action(confirm,Decisions.MINT,true)
	actions.add_child(confirm)
	dialog.close_requested.connect(func():
		if not required:
			scene.role_choice_window = null
			dialog.queue_free())
	if not required:
		var cancel: Button = scene._button("Отмена",func():
			scene.role_choice_window = null
			dialog.queue_free(),false)
		Decisions.action(cancel,Decisions.MINT,false)
		actions.add_child(cancel)
		dialog.window_input.connect(func(event: InputEvent):
			if event.is_action_pressed("ui_cancel"): dialog.close_requested.emit())
	dialog.popup_centered(Vector2i(578,378))

func _set_preferred_role(role: String) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or not State.RoleChoice.choose(scene.career,role):
		return
	var started:=Time.get_ticks_usec()
	var profile:=State.Roles.player_data(scene.career)
	var saved: bool = SaveManager.stage_career(scene.career)
	if saved and scene.active_page=="TRAINING" and scene.section_key=="TRAINING" and not scene.clock_step_active and not scene.clock_refresh_due and scene._training_page_current():
		var roles:=scene.page_sections.get("ROLES") as Control
		if is_instance_valid(roles) and roles.is_visible_in_tree() and State.Views.AimDevelopmentUI.refresh_role_choice(scene,roles,profile):
			scene.set_meta("training_clock_revision",scene._training_clock_revision())
			scene._note_ui_stall("training_role_choice",started)
			return
	scene._show_page(scene.active_page)
	if not saved:
		scene.page_container.add_child(scene._label("Не удалось сохранить выбранную роль. Изменение пока только в памяти.", 12, State.RED, true))

func _train_role(role: String) -> void:
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if scene.aim_cups.booking_prompt(State.Calendar.TRAIN_MINUTES,Callable(scene,"_train_role").bind(role)): return
	if scene.match_busy or scene.activity_busy or not role in State.Roles.ROLES or float(State.Attributes.progress_state(State.Attributes.ensure(scene.career))["used"]) >= State.Attributes.DAILY_PRACTICE_LIMIT - 0.00001 or not State.Calendar.begin(scene.career, "TRAINING"):
		return
	var start := State.Calendar.stamp(scene.career)
	await scene._timed_activity("TRAINING", State.Calendar.TRAIN_MINUTES)
	var personal: Dictionary = State.Roles.player_data(scene.career)
	State.Roles.train(personal,role,0.9 * State.Attributes.practice_quality(scene.career) * State.DynamicCareer.training_factor(scene.career))
	State.Attributes.train_role(scene.career, role, State.DynamicCareer.training_factor(scene.career))
	State.Form.update(scene.career,"TRAIN",int(scene.career["day"]))
	State.ProCareer.tick(scene.career, 6)
	State.DynamicCareer.activity(scene.career, "TRAINING")
	State.Calendar.record(scene.career, "TRAINING", start, role)
	scene._finish_activity()

func _career_condition(parent: Control) -> void:
	var d := State.DynamicCareer.state(scene.career)
	var form := State.Form.ensure(scene.career)
	var phase := str(d["phase"])
	var tint:=Desk.Danger if phase=="CAREER CRISIS" else (Desk.Good if phase=="BREAKTHROUGH" else Desk.Ice)
	var card:=Desk.sheet(parent)
	card.name="CyberDynamicCareer"
	var title:=Desk.heading(card,"Форма игрока","stats")
	var phase_label:=Desk.label(title,scene._t(phase),14,tint,true,true)
	phase_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	Desk.rule(card)
	Desk.meter(scene,card,"MOTIVATION",float(d["motivation"]),Desk.Ice)
	Desk.meter(scene,card,"CONFIDENCE",float(form["confidence"]),Desk.Good)
	Desk.meter(scene,card,"FORM",float(form["form"]),Desk.Gold)
	Desk.rule(card)
	Desk.figures(card,[["Прорывы",str(int(d["breakthroughs"])),Desk.Text],["Кризисы",str(int(d["crises"])),Desk.Text],["Возвращения",str(int(d["comebacks"])),Desk.Text]],3)
	Desk.rule(card)
	Desk.heading(card,"Последние события","clock")
	for index in range(mini(4,d["events"].size())):
		var entry: Dictionary=d["events"][index]
		Desk.label(card,"%s %d  ·  %s  ·  %s"%[scene._t("DAY"),entry["day"],scene._t(str(entry["kind"])),State.InterfaceUI.event_text(str(entry.get("detail","")),scene.ui_language)],15,Desk.Muted,false,true)
	if d["events"].is_empty():
		Desk.label(card,"Событий формы пока нет.",15,Desk.Muted,false,true)

func _career_goals(goal_parent: Control) -> void:
	var d:=State.DynamicCareer.state(scene.career)
	var ps:=State.ContractData.state(scene.career)
	var goals:=Desk.sheet(goal_parent)
	K.heading(scene,goals,"Личная цель","crown",K.GOLD)
	var summary:=State.CyberDesign.row(goals,true,8)
	K.figure(scene,summary,"Выполнено",str(int(d.completed)),K.TEAL)
	K.figure(scene,summary,"Пропущено",str(int(d.failed)),K.ROSE)
	goals.name = "CyberPersonalGoal"
	var goal: Dictionary = d["goal"]
	if goal.get("status","")=="ACTIVE":
		_career_line(goals,scene._t(str(State.DynamicCareer.GOAL_DESCRIPTIONS.get(str(goal["kind"]), ""))),true)
		var remaining_days := maxi(0,int(goal["deadline"])-int(scene.career["day"]))
		var percent := clampf(100.0*float(goal["progress"])/maxf(1.0,float(goal["target"])),0.0,100.0)
		var report: Variant=State.Views.CyberCareer
		goals.add_child(scene._badge(report.loc(scene,"%d days left","Осталось %d дн.") % remaining_days,State.CyberDesign.ALT,State.CyberDesign.PINK))
		_career_line(goals,"%d / %d · %d%%" % [goal["progress"],goal["target"],roundi(percent)],true)
		goals.add_child(scene._progress(percent,State.CyberDesign.CYAN))
		_career_line(goals,report.loc(scene,"Deadline: day %d","Дедлайн: день %d") % int(goal["deadline"]))
		goals.add_child(scene._label(report.loc(scene,"Success: +9 motivation","Награда: +9 мотивации"),12,State.CyberDesign.GREEN,true))
		goals.add_child(scene._label(report.loc(scene,"Failure: −5 motivation","Штраф: −5 мотивации"),12,State.CyberDesign.RED,true))
	else:
		if not goal.is_empty():
			_career_line(goals,"%s · %s" % [scene._t(str(goal.get("kind",""))),scene._t(str(goal.get("status","")))])
		_career_line(goals,scene._t("CHOOSE A 14-DAY GOAL"))
		var actions:=GridContainer.new()
		actions.columns=2 if State.CyberDesign.width(scene)>=1020 else 1
		actions.add_theme_constant_override("h_separation",9)
		actions.add_theme_constant_override("v_separation",7)
		goals.add_child(actions)
		for kind in State.DynamicCareer.GOALS:
			if kind=="PRO FORM" and ps["contract"].is_empty() and ps["trial"].is_empty():
				continue
			if kind=="COMEBACK" and d["phase"]!="CAREER CRISIS" and int(ps["bench_since"])==0 and int(d["released_day"])==0:
				continue
			_career_button(actions,scene._t(str(State.DynamicCareer.GOAL_DESCRIPTIONS[kind])),"dynamic_goal",str(kind))
			var choice:=actions.get_child(-1) as Button
			choice.custom_minimum_size.y=50
			choice.alignment=HORIZONTAL_ALIGNMENT_LEFT
			choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			choice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			K.glyph(choice,"chev")

func _career_transfer(transfer_parent: Control) -> void:
	var d:=State.DynamicCareer.state(scene.career)
	var ps:=State.ContractData.state(scene.career)
	var transfer:=Desk.sheet(transfer_parent)
	K.heading(scene,transfer,"Запрос на переход","market",K.GOLD)
	transfer.name = "CyberTransferRequest"
	var request: Dictionary = d["request"]
	if not request.is_empty():
		var report: Variant=State.Views.CyberCareer
		transfer.add_child(scene._badge(scene._t(str(request.get("status",""))),State.CyberDesign.ALT,State.CyberDesign.GREEN if request.get("status","")=="APPROVED" else State.CyberDesign.VIOLET))
		if request.get("status","")=="PENDING":
			report._value(scene,transfer,"Решение клуба",State.Calendar.date_text(int(request.decision_day)),K.GOLD)
		elif request.get("status","")=="APPROVED":
			var reduced := State.DynamicCareer.transfer_fee(scene.career)
			var original := int(ps["contract"].get("buyout",0))
			_career_line(transfer,report.loc(scene,"Club is accepting offers.","Клуб готов рассматривать предложения."),true)
			report._value(scene,transfer,"Сниженный выкуп",K.cash(reduced),K.TEAL)
			report._value(scene,transfer,"Действует до",State.Calendar.date_text(int(request.expires)),K.GOLD)
			if original>0:
				transfer.add_child(scene._label("$%d → $%d · −%d%%" % [original,reduced,roundi(100.0*(1.0-float(reduced)/float(original)))],15,State.CyberDesign.GREEN,true))
		if request.get("status","") in ["PENDING","APPROVED"]:
			_career_button(transfer,"WITHDRAW TRANSFER REQUEST","transfer_withdraw")
	else:
		_career_line(transfer,"No active transfer request.")
	if not ps["contract"].is_empty() and ps["loan"].is_empty() and int(scene.career["day"])>=int(d["request_cooldown"]) and not request.get("status","") in ["PENDING","APPROVED"]:
		_career_button(transfer,"REQUEST TRANSFER","transfer_request")
