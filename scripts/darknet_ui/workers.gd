extends RefCounted

const State = preload("res://scripts/darknet_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _host_busy() -> bool:
	return scene.host.match_busy or scene.host.activity_busy or scene.host.planner_running or scene.host.room_open

func _service_busy_reason() -> String:
	if scene.host.match_busy: return "Сначала заверши текущий матч."
	if scene.host.activity_busy: return "Сначала закончи текущую активность."
	if scene.host.planner_running: return "Дождись завершения работы планировщика."
	if scene.host.room_open: return "Сначала выйди из комнаты матча."
	return ""

func _registration_block() -> String:
	var reason:=_service_busy_reason()
	return State.Service.registration_block(scene.c) if reason.is_empty() else reason

func _work_block() -> String:
	var reason:=_service_busy_reason()
	return State.Service.player_work_block(scene.c) if reason.is_empty() else reason

func _work() -> void:
	var s:=State.Service.state(scene.c)
	var registered:=State.Service.player_registered(scene.c)
	if not s["active"].is_empty():
		_active_job(scene._box(scene.root_body),s)
		_worker_profile(s,registered)
	else:
		_worker_profile(s,registered)
		_jobs(scene._box(scene.root_body),s)
	_worker_report(scene._box(scene.root_body),s)

func _edit_profile() -> void:
	scene.editing_profile=not scene.editing_profile
	if not scene.editing_profile:
		scene.draft_elo=-1
		scene.draft_name=null
	scene._render()

func _worker_profile(s: Dictionary,registered: bool) -> void:
	var current:=State.Service.player_claimed_elo(scene.c)
	var blocked:=_registration_block()
	var free:=State.Accounts.free_slots(scene.c)
	if registered and not scene.editing_profile:
		var brief: VBoxContainer = scene._box(scene.root_body)
		var bar: HFlowContainer = scene._flow(brief)
		bar.add_child(State.Badge.make(current,true,48))
		var copy:=VBoxContainer.new()
		copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		copy.custom_minimum_size.x=238
		bar.add_child(copy)
		scene._label(copy,"ПРОФИЛЬ БУСТЕРА    /    "+State.Data.alias("you",scene.c),13,State.MARKET_ACCENT)
		scene._label(copy,"Заявлено %d ELO   ·   Тариф %d%%"%[current,State.Service.player_tariff(scene.c)],19)
		scene._stat(bar,"Репутация","%d/100"%State.Service.rating(s,"you"),State.GREEN)
		scene._stat(bar,"Свободные слоты","%d / %d"%[free,State.Accounts.LIMIT])
		var edit: Button = scene._button(bar,"Изменить профиль",scene._edit_profile)
		edit.name="DarknetEditProfile"
		edit.custom_minimum_size.x=155
		edit.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		edit.disabled=not blocked.is_empty()
		if edit.disabled:
			edit.tooltip_text=blocked
			scene._label(brief,blocked,14,State.AMBER)
		return
	var layout: BoxContainer = scene._split(scene.root_body)
	var form: VBoxContainer = scene._box(layout)
	var spacious:=State.SharedUI.workspace_size(scene.host).x>=1450
	if spacious:
		for side in ["top","bottom","left","right"]: form.get_parent().add_theme_constant_override("margin_"+side,24)
	form.get_parent().get_parent().size_flags_stretch_ratio=1.42
	form.add_theme_constant_override("separation",16 if spacious else 12)
	scene._label(form,"AnyELO    /    ПРОФИЛЬ ИСПОЛНИТЕЛЯ",14,State.MARKET_ACCENT)
	scene._label(form,"Ник и рейтинг" if registered else "Стать бустером",40 if spacious else 32)
	var saved_name:=State.Data.alias("you",scene.c)
	scene._label(form,"Ник в AnyELO   ·   виден заказчикам и напарникам",15,State.MUTED)
	var name_row:=HBoxContainer.new()
	name_row.add_theme_constant_override("separation",12)
	form.add_child(name_row)
	var nick:=LineEdit.new()
	nick.name="DarknetBoosterName"
	nick.placeholder_text="Ник бустера"
	nick.max_length=State.Data.Handles.LIMIT
	nick.text=saved_name if scene.draft_name==null else str(scene.draft_name)
	nick.clear_button_enabled=true
	nick.select_all_on_focus=true
	nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nick.custom_minimum_size.y=42
	nick.add_theme_font_size_override("font_size",19)
	name_row.add_child(nick)
	scene._button(name_row,"Другой ник",func():
		while true:
			scene.name_pick=(scene.name_pick+1)%State.Data.Handles.PICKS.size()
			if State.Data.Handles.PICKS[scene.name_pick]!=nick.text: break
		nick.text=State.Data.Handles.PICKS[scene.name_pick]
		nick.text_changed.emit(nick.text))
	var warning: Label = scene._label(form,"",14,State.AMBER)
	var rating:=HBoxContainer.new()
	rating.add_theme_constant_override("separation",14)
	form.add_child(rating)
	var actual:=int(State.Accounts.primary(scene.c,"elo",650))
	var level:=CenterContainer.new()
	level.custom_minimum_size.x=52
	rating.add_child(level)
	var input:=SpinBox.new()
	input.name="DarknetBoosterClaimElo"
	input.min_value=400
	input.max_value=5000
	input.step=1
	input.suffix=" ELO"
	input.value=scene.draft_elo if scene.draft_elo>=0 else current
	input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	input.get_line_edit().add_theme_font_size_override("font_size",23)
	input.get_line_edit().select_all_on_focus=true
	input.update_on_text_changed=true
	input.tooltip_text="Заявленный рейтинг от 400 до 5000 ELO"
	rating.add_child(input)
	var mine: Button = scene._button(rating,"Мой ELO · %d"%actual,func(): input.value=actual)
	mine.tooltip_text="Подставить ELO основного аккаунта"
	var hint: Label = scene._label(form,"",16,State.GREEN)
	scene._label(form,"Рейтинг не проверяется и не усиливает игрока. Оплата зависит от фактического прогресса.",14,State.MUTED)
	var actions: HFlowContainer = scene._flow(form)
	var submit: Button = scene._button(actions,"Сохранить профиль" if registered else "Зарегистрироваться бустером   →",func():
		input.apply()
		scene._service_action("update_claim" if registered else "register",str(int(input.value)),nick.text),true)
	submit.name="DarknetBoosterUpdateElo" if registered else "DarknetBoosterRegister"
	submit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scene._primary(submit)
	if registered: scene._button(actions,"Отмена",scene._edit_profile)
	var validate:=func():
		var problem:=State.Data.Handles.error(nick.text)
		warning.text=problem
		warning.visible=not problem.is_empty()
		var unchanged:=registered and int(input.value)==current and nick.text.strip_edges()==saved_name
		submit.disabled=not blocked.is_empty() or unchanged or warning.visible
		submit.tooltip_text=problem if warning.visible else (blocked if not blocked.is_empty() else ("Измени ник или рейтинг." if unchanged else submit.text))
	nick.text_changed.connect(func(value: String):
		scene.draft_name=value
		validate.call())
	var update:=func(value: float):
		for child in level.get_children():
			level.remove_child(child)
			child.queue_free()
		level.add_child(State.Badge.make(int(value),true,52))
		hint.text="Цель заказа до %d ELO   ·   требуется запас 100 ELO"%int(value-100)
		validate.call()
	update.call(input.value)
	input.value_changed.connect(func(value: float):
		scene.draft_elo=int(value)
		update.call(value))
	if not blocked.is_empty(): scene._label(form,blocked,15,State.AMBER)
	var guide: VBoxContainer = scene._box(layout,Color("#211d32"))
	if spacious:
		for side in ["top","bottom","left","right"]: guide.get_parent().add_theme_constant_override("margin_"+side,24)
		guide.add_theme_constant_override("separation",14)
	scene._label(guide,"ДОСТУП К РАБОТЕ",14,State.MUTED)
	scene._label(guide,("Можно изменить профиль" if registered else "Можно зарегистрироваться") if blocked.is_empty() else "Доступ ограничен",22,State.GREEN if blocked.is_empty() else State.AMBER)
	scene._label(guide,"Свободно слотов FACEIT   ·   %d из %d"%[free,State.Accounts.LIMIT],16)
	var slots:=HBoxContainer.new()
	guide.add_child(slots)
	for i in State.Accounts.LIMIT:
		var segment:=ColorRect.new()
		segment.custom_minimum_size.y=7
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.color=State.GREEN if i>=State.Accounts.LIMIT-free else State.EDGE
		slots.add_child(segment)
	scene._label(guide,"Один слот нужен для аккаунта заказчика.",14,State.MUTED)
	guide.add_child(HSeparator.new())
	var steps:=["Выбери ник и укажи ELO для каталога.","Выбери заказ и подай заявку.","Достигни цели и верни аккаунт для выплаты."]
	for i in steps.size():
		var step:=HBoxContainer.new()
		step.add_theme_constant_override("separation",14)
		guide.add_child(step)
		scene._label(step,"0%d"%(i+1),16,State.MARKET_ACCENT).autowrap_mode=TextServer.AUTOWRAP_OFF
		scene._label(step,steps[i],16).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not State.Service.customer_order(scene.c).is_empty():
		scene._label(guide,"Чтобы взять работу, сначала закрой свой заказ.",14,State.AMBER)
	scene._button(guide,"Условия, комиссия и риски",scene._view.bind("risks"))

func _worker_report(box: VBoxContainer,s: Dictionary) -> void:
	scene._label(box,"Результаты работы",22)
	var stats: HFlowContainer = scene._flow(box)
	scene._stat(stats,"Заработано","$%d"%int(s["earned"]),State.GREEN)
	scene._stat(stats,"Выполнено",str(int(s["completed"])))
	scene._stat(stats,"Сорвано",str(int(s["cancelled"])),State.AMBER)
	scene._stat(stats,"Репутация","%d/100"%State.Service.rating(s,"you"))
	var clients:=State.Service.Business.client_summary(s,"you")
	var relationships: HFlowContainer = scene._flow(box)
	scene._stat(relationships,"Довольные клиенты",str(clients["satisfied"]),State.GREEN)
	scene._stat(relationships,"Повторные клиенты",str(State.Service.repeat_clients(s,"you")))
	var trust:=State.Service.Work.relationship_summary(s,"you")
	scene._stat(relationships,"Доверенный круг",str(trust["circle"]),State.GREEN)
	scene._stat(relationships,"Недоверие клиентов",str(trust["distrust"]),State.AMBER)
	scene._label(box,"Постоянные клиенты могут дать тебе приоритет. После его окончания заявку видят все.",14,State.MUTED)
	var month:=State.Service.Business.totals(s,"you",State.Service.Business.month_key(int(scene.c.get("day",1))))
	scene._stat(relationships,"Выплаты за месяц","$%d"%int(month["earned"]),State.GREEN)
	var links: HFlowContainer = scene._flow(box)
	scene._button(links,"Финансы и архив",scene._view.bind("deals"))
	var tracked:=int(s.get("work_maps",0))
	if tracked>0: scene._label(box,"Учтено матчей: %d · Раундов: %d (с этого обновления)"%[tracked,int(s.get("work_rounds",0))],13,State.MUTED)
	scene._label(box,"Резерв заказчика · цель ELO и срок · риск блокировки. Число матчей не ограничено; оплата за реальный прогресс.",13,State.MUTED)
	scene._label(box,"Исполнители планируют несколько матчей в свободные часы; при отставании увеличивают рабочую смену. Сон, работа и лимиты FACEIT сохраняются.",12,State.MUTED)
	scene._button(links,"Условия и риски",scene._view.bind("risks"))
	if not s["npc_helpers"].is_empty(): scene._label(box,"Совместных договоров NPC: %d"%s["npc_helpers"].size(),13,State.MUTED)

func _active_job(box: VBoxContainer,s: Dictionary) -> void:
	var active: Dictionary=s["active"]
	if not active.is_empty():
		var p := State.Service.progress(scene.c)
		scene._label(box,"%s · %d → %d ELO · %s"%["Буст",active["start"],active["target"],State.Data.private_alias(str(active["client"]))],20)
		scene._contract_dashboard(box,active,p,false)
		var full_net:=int(active["escrow"])-State.Service.Terms.fee(int(active["escrow"]),int(active.get("tariff_version",State.Service.Terms.LEGACY_TARIFF_VERSION)))
		if not str(active.get("helper","")).is_empty(): full_net-=floori(float(full_net)/2.0)
		scene._label(box,"К получению сейчас $%d · при выполнении $%d"%[int(p.get("payable",0)),full_net],18,State.GREEN)
		var duo_button: Button = scene._button(box,"Управление парным бустом" if not str(active.get("helper","")).is_empty() else "Найти напарника",scene._set_boost_mode.bind("duo"))
		duo_button.name="DarknetOpenDuo"
		var status := str(p.get("status",""))
		scene._label(box,str({"ACTIVE":"В работе","READY":"Цель выполнена","EXPIRED":"Срок истёк","BANNED":"Блокировка","INELIGIBLE":"Контракт TIER 1","SERVICE_REMOVED":"Услуга отключена · полный возврат"}.get(status,status)),14,State.RED if status!="READY" else State.GREEN)
		var request: Dictionary=active.get("extension_request",{})
		if request.is_empty() and State.Service.extension_available(scene.c,active,"you",int(scene.c.get("day",1))):
			scene._button(box,"Запросить ещё %d дней"%State.Service.Business.extension_days(active),scene._service_action.bind("extend",""))
		elif not request.is_empty():
			scene._label(box,"Продление: "+str({"ACCEPTED":"согласовано","DECLINED":"отклонено","PENDING":"ожидает ответа"}.get(request.get("status",""),"")),13,State.AMBER)
		var claim: Button = scene._button(box,"Вернуть аккаунт и получить оплату",scene._service_action.bind("claim",""),true)
		claim.name="DarknetClaimService"
		scene._primary(claim)
		claim.disabled=status!="READY"
		if claim.disabled: claim.tooltip_text=claim.text+"\n"+"Выплата доступна после выполнения условий договора."
		scene._button(box,"Отменить и вернуть аккаунт",scene._confirm_contract_close.bind(false))
		return

func _job_rows(s: Dictionary) -> Array:
	return State.Service.offers(scene.c) if bool(s.get("posted_initialized",false)) else []

func _jobs(box: VBoxContainer,s: Dictionary) -> void:
	var all_rows:=_job_rows(s)
	var rows: Array=all_rows.duplicate()
	var claimed_elo:=State.Service.player_claimed_elo(scene.c)
	if scene.job_eligible: rows=rows.filter(func(row):return claimed_elo>=int(row["target"])+100)
	if scene.job_sort==1: rows.sort_custom(func(a,b):return int(a["price"])>int(b["price"]) if int(a["price"])!=int(b["price"]) else str(a["id"])<str(b["id"]))
	elif scene.job_sort==2: rows.sort_custom(func(a,b):return int(a.get("search_deadline",a.get("deadline",0)))<int(b.get("search_deadline",b.get("deadline",0))) if int(a.get("search_deadline",a.get("deadline",0)))!=int(b.get("search_deadline",b.get("deadline",0))) else str(a["id"])<str(b["id"]))
	var heading: HFlowContainer = scene._flow(box)
	var caption: Label = scene._label(heading,"Биржа заказов   ·   %d"%rows.size(),24)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.custom_minimum_size.x=238
	var filters: HFlowContainer = scene._flow(heading)
	filters.custom_minimum_size.x=380 if State.SharedUI.workspace_size(scene.host).x>=800 else 0
	var sort:=OptionButton.new()
	sort.name="DarknetJobSort"
	for title in ["По близости ELO","По бюджету","Скоро истекают"]: sort.add_item(title)
	sort.select(scene.job_sort)
	filters.add_child(sort)
	sort.item_selected.connect(func(i):scene.job_sort=i;scene.job_page=0;scene._render())
	var eligible:=CheckBox.new()
	eligible.name="DarknetJobEligible"
	eligible.text="Подходящие по ELO"
	eligible.button_pressed=scene.job_eligible
	filters.add_child(eligible)
	eligible.toggled.connect(func(value):scene.job_eligible=value;scene.job_page=0;scene._render())
	var controls: HFlowContainer = scene._flow(box)
	controls.visible=rows.size()>State.JOB_PAGE_SIZE
	var pages:=maxi(1,ceili(float(rows.size())/State.JOB_PAGE_SIZE))
	scene.job_page=clampi(scene.job_page,0,pages-1)
	scene._label(controls,"Найдено: %d · %d/%d"%[rows.size(),scene.job_page+1,pages],13,State.MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var prev: Button = scene._button(controls,"← Назад",scene._job_page.bind(-1))
	prev.disabled=scene.job_page==0
	var next: Button = scene._button(controls,"Далее →",scene._job_page.bind(1))
	next.disabled=scene.job_page+1>=pages
	var work_block:=_work_block()
	if not work_block.is_empty(): scene._label(box,work_block,15,State.AMBER)
	if rows.is_empty():
		if all_rows.is_empty():
			scene._label(box,"Пока нет открытых заказов. Биржа обновляется каждый игровой день.",15,State.MUTED)
		else:
			scene._label(box,"Нет заказов под заявленный ELO %d. Подними заявленный рейтинг или отключи фильтр «Подходящие по ELO»." % claimed_elo,13,State.AMBER)
			scene._button(box,"Показать все заказы",func(): scene.job_eligible=false; scene.job_page=0; scene._render())
	var curve:=State.Service.player_capacity(scene.c,int(scene.c.get("day",1))) if not rows.is_empty() else []
	var cards:=GridContainer.new()
	cards.columns=2 if State.SharedUI.workspace_size(scene.host).x>=1450 and rows.size()>1 else 1
	cards.add_theme_constant_override("h_separation",14)
	cards.add_theme_constant_override("v_separation",14)
	box.add_child(cards)
	for row in rows.slice(scene.job_page*State.JOB_PAGE_SIZE,(scene.job_page+1)*State.JOB_PAGE_SIZE):
		var card: VBoxContainer = scene._box(cards,State.RAISED)
		var line: HFlowContainer = scene._flow(card)
		var kind_label:="БУСТ"
		scene._label(line,kind_label,12,State.GREEN).autowrap_mode=TextServer.AUTOWRAP_OFF
		scene._label(line,State.Data.private_alias(str(row["client"])),13,State.MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var overview: HFlowContainer = scene._flow(card)
		overview.add_child(State.Badge.make(int(row["start"]),scene.host.ui_language=="ru",38))
		var goal: Label = scene._label(overview,"%d → %d ELO"%[row["start"],row["target"]],21)
		goal.autowrap_mode=TextServer.AUTOWRAP_OFF
		goal.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		scene._stat(overview,"Резерв заказчика","$%d"%int(row["price"]),State.GREEN)
		scene._stat(overview,"Срок работы","%d дн."%State.Service.Policy.work_term(row))
		scene._label(card,"Поиск исполнителя ещё %d дн."%maxi(0,int(row.get("search_deadline",row.get("deadline",0)))-int(scene.c.get("day",1))),12,State.MUTED)
		var priority:=State.Service.Business.priority_workers(row,int(scene.c.get("day",1)))
		var block:=work_block if not work_block.is_empty() else State.Service.bid_block(scene.c,row)
		if not block.is_empty():
			if work_block.is_empty(): scene._label(card,block,13,State.AMBER)
		elif priority.has("you"): scene._label(card,"Ты в доверенном круге. Отклики всё равно сравниваются.",13,State.GREEN)
		elif int(row.get("player_priority_until",0))>=int(scene.c.get("day",1)):
			scene._label(card,"Можно откликнуться до автоподбора. Отбор остаётся конкурсным.",12,State.GREEN)
		var regular:=State.Service.player_offer(scene.c,row,false,curve)
		var flexible:=State.Service.player_offer(scene.c,row,true,curve)
		if not regular.is_empty():
			scene._label(card,"Прогноз: %d матчей по плану / %d ориентир · до дня %d"%[int(regular["scheduled_maps"]),int(regular["estimated_maps"]),int(regular["due"])],12,State.MUTED)
			scene._forecast_line(card,regular)
		var space:=Control.new()
		space.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.add_child(space)
		var actions: HFlowContainer = scene._flow(card)
		var net:=maxi(0,int(regular.get("quote",0))-State.Service.Terms.fee(int(regular.get("quote",0)),State.Service.order_tariff_version(row)))
		var btn: Button = scene._button(actions,"Заявка · чистыми $%d"%net,scene._service_action.bind("bid",str(row["id"]),null,State.Service.bid_confirmation(row,regular)),true)
		btn.name="DarknetAcceptService_"+str(row["id"])
		scene._primary(btn)
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.disabled=not block.is_empty() or regular.is_empty() or int(regular.get("quote",0))>int(row["price"])
		if btn.disabled:
			btn.tooltip_text=block
			if block.is_empty():
				var reason:="Стандартные условия недоступны." if regular.is_empty() else "Тариф выше бюджета заказчика."
				btn.tooltip_text=reason
				scene._label(card,reason,13,State.AMBER)
		if not flexible.is_empty():
			var alt: Button = scene._button(actions,"Встречная $%d · до дня %d"%[int(flexible["quote"]),int(flexible["due"])],scene._service_action.bind("bid_flexible",str(row["id"]),null,State.Service.bid_confirmation(row,flexible)))
			alt.disabled=not block.is_empty() or int(flexible["quote"])>int(row["price"])
			if alt.disabled: alt.tooltip_text=block if not block.is_empty() else "Цена выше бюджета заказчика."
