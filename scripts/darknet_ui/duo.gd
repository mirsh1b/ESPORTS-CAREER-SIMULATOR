extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")

const State = preload("res://scripts/darknet_ui/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# A separate workstation avoids scanning the roster on every ordinary
# AnyELO work-page refresh. All data comes from the existing contracts.
func _duo_work() -> void:
	var s:=State.Service.state(scene.c)
	var active: Dictionary=s["active"]
	var day:=int(scene.c.get("day",1))
	var hero:=State.DuoStyle.surface(scene.root_body,Color("#16262c"),Color("#3b665f"),14)
	hero.name="DarknetDuoPanel"
	var head: HFlowContainer = scene._flow(hero)
	State.DuoStyle.monogram(head,"DUO",Color("#63e4bf"),54)
	var intro:=VBoxContainer.new()
	intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	intro.add_theme_constant_override("separation",3)
	head.add_child(intro)
	scene._label(intro,"AnyELO / ПАРНЫЙ БУСТ",11,State.GREEN)
	scene._label(intro,"Два исполнителя. Одна цель.",27,State.TEXT)
	scene._label(intro,"Совместная работа · реальные матчи · общая выплата",12,State.MUTED)
	State.DuoStyle.chip(head,"НЕТ АКТИВНОГО ДОГОВОРА" if active.is_empty() else ("ПАРА СОБРАНА" if not str(active.get("helper","")).is_empty() else "НУЖЕН НАПАРНИК"),State.MUTED if active.is_empty() else (State.GREEN if not str(active.get("helper","")).is_empty() else State.AMBER))
	var summary: HFlowContainer = scene._flow(hero)
	State.DuoStyle.chip(summary,"Пар в работе: %d"%s["npc_helpers"].size(),State.GREEN)
	var partners: Dictionary=State.Service.Work.profile(s,"you").get("partners",{})
	var trusted:=0
	for id in partners:
		if State.Service.Work.partner_signal(partners,str(id),day)["kind"]=="TRUSTED": trusted+=1
	State.DuoStyle.chip(summary,"Проверенные связи: %d"%trusted,State.TEXT)
	State.DuoStyle.chip(summary,"50 / 50 после комиссии",Color("#8ab9ef"))
	var duo_rows: Array=[]
	for row in s["history"]:
		if row is Dictionary and not str(row.get("helper","")).is_empty(): duo_rows.append(row)
	var nav: HFlowContainer = scene._flow(scene.root_body)
	for tab in [["contract","Договор"],["partners","Напарники · %d"%partners.size()],["history","История · %d"%duo_rows.size()]]:
		var item: Button = scene._button(nav,str(tab[1]),scene._set_duo_view.bind(str(tab[0])),scene.duo_view==str(tab[0]))
		item.name="DarknetDuoView_"+str(tab[0])
		item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		State.DuoStyle.button(item,scene.duo_view==str(tab[0]))
	if scene.duo_view=="partners":
		_duo_directory(s,day)
		return
	if scene.duo_view=="history":
		_duo_history(duo_rows)
		return
	if active.is_empty():
		var own_order:=State.Service.customer_order(scene.c)
		var empty:=State.DuoStyle.surface(scene.root_body,State.PANEL,State.EDGE,14)
		if not own_order.is_empty() and not str(own_order.get("helper","")).is_empty():
			_duo_customer_overview(empty,own_order,day)
			State.DuoStyle.button(scene._button(empty,"Открыть свой заказ",scene._set_boost_mode.bind("customer"),true),true)
		else:
			scene._label(empty,"Собери свою первую пару",22,State.TEXT)
			var steps: HFlowContainer = scene._flow(empty)
			for step in [["01","Возьми заказ"],["02","Согласуй напарника"],["03","Выполни цель"]]:
				var item:=State.DuoStyle.surface(steps,State.BG,State.EDGE,10,135)
				scene._label(item,str(step[0]),23,State.GREEN)
				scene._label(item,str(step[1]),14,State.TEXT)
			scene._label(empty,"Приглашение доступно до первого матча на аккаунте клиента. Напарник вправе отказаться.",13,State.MUTED)
			State.DuoStyle.button(scene._button(empty,"К доступным заказам",scene._set_boost_mode.bind("work"),true),true)
	else:
		var progress:=State.Service.progress(scene.c)
		var partner:=str(active.get("helper",""))
		var slot:=str(active.get("helper_account",""))
		var full:=State.Service.duo_payment(active,State.Service.Terms.distance(active),true)
		var share:=int(full["helper"])
		var contract:=State.DuoStyle.surface(scene.root_body,State.PANEL,Color("#34495a"),14)
		var contract_head: HFlowContainer = scene._flow(contract)
		scene._label(contract_head,"ТЕКУЩИЙ ДОГОВОР",12,State.GREEN)
		var status:=str(progress.get("status","MISSING"))
		State.DuoStyle.chip(contract_head,State.DuoStyle.status_text(status),State.GREEN if status in ["ACTIVE","READY"] else State.AMBER)
		var score: HFlowContainer = scene._flow(contract)
		State.DuoStyle.metric(score,"Начальный ELO",str(active["start"]),State.MUTED)
		State.DuoStyle.metric(score,"Текущий ELO",str(progress.get("elo","—")),State.TEXT)
		State.DuoStyle.metric(score,"Цель ELO",str(active["target"]),State.GREEN)
		var facts: HFlowContainer = scene._flow(contract)
		State.DuoStyle.chip(facts,"Матчей: "+str(progress.get("maps","—")),State.MUTED)
		State.DuoStyle.chip(facts,"Осталось дней: %d"%maxi(0,int(active["deadline"])-day),State.AMBER)
		State.DuoStyle.chip(facts,"До "+_duo_date(int(active["deadline"])),State.MUTED)
		var goal:=State.Service.Terms.distance(active)
		var earned:=clampi(int(progress.get("achieved",0)),0,goal)
		var progress_head: HFlowContainer = scene._flow(contract)
		scene._label(progress_head,"Засчитано +%d из +%d ELO"%[earned,goal],14,State.GREEN)
		State.DuoStyle.chip(progress_head,"%d%%"%roundi(100.0*earned/maxi(1,goal)),State.GREEN)
		var meter:=ProgressBar.new()
		meter.name="DarknetDuoEloProgress"
		meter.max_value=maxi(1,goal)
		meter.value=earned
		meter.show_percentage=false
		meter.custom_minimum_size.y=12
		meter.add_theme_stylebox_override("background",scene.host._make_style(State.BG,State.EDGE,6))
		meter.add_theme_stylebox_override("fill",scene.host._make_style(State.GREEN,State.GREEN,6))
		contract.add_child(meter)
		# Put the actionable partner panel before secondary financial detail.
		var recent: Array=active.get("recent_results",[])
		if not partner.is_empty():
			var paired:=State.DuoStyle.surface(scene.root_body,Color("#162a29"),Color("#365b50"),14)
			_duo_identity(paired,partner,"Согласованный напарник",State.GREEN)
			var account:=State.Service.helper_account(scene.c,partner,slot)
			var is_joined: bool=slot in scene.host.party_ids
			var rules=load("res://scripts/faceit_rules.gd")
			var minute:=int(scene.c.get("calendar",{}).get("minute",1140))
			var available: bool=not account.is_empty() and bool(rules.available(scene.c,slot,day,minute)) and not State.Service.actual_busy(scene.c,partner)
			var indicators: HFlowContainer = scene._flow(paired)
			State.DuoStyle.metric(indicators,"ELO аккаунта",str(account.get("elo","—")),State.TEXT)
			State.DuoStyle.metric(indicators,"Репутация","%d/100"%State.Service.rating(s,partner),State.TEXT)
			State.DuoStyle.metric(indicators,"При успехе","$%d"%share,Color("#8ab9ef"))
			State.DuoStyle.chip(indicators,"В ПАТИ" if is_joined else ("СВОБОДЕН" if available else "НЕДОСТУПЕН"),State.GREEN if is_joined or available else State.AMBER)
			scene._label(paired,"Пригласи согласованный аккаунт. Занятость и ограничения FACEIT действуют.",12,State.MUTED)
			var join: Button = scene._button(paired,"Пригласить в пати" if not is_joined else "Напарник уже в пати",Callable(scene.host,"_toggle_party").bind(true,slot),true)
			join.name="DarknetDuoJoinParty"
			State.DuoStyle.button(join,true)
			join.disabled=is_joined or not available or progress.get("status")!="ACTIVE" or State.Accounts.active_id(scene.c)!=str(active["slot"]) or not State.Accounts.signed_in(scene.c)
			if not is_joined and not available: scene._label(paired,"Напарник сейчас занят или недоступен. Проверь расписание ниже.",12,State.AMBER)
			elif not is_joined and (State.Accounts.active_id(scene.c)!=str(active["slot"]) or not State.Accounts.signed_in(scene.c)): scene._label(paired,"Для приглашения войди на аккаунт заказчика.",12,State.AMBER)
			if not is_joined and available and State.Accounts.active_id(scene.c)==str(active["slot"]):
				var candidate: Array=scene.host.party_ids.duplicate()
				candidate.append(slot)
				if not str(rules.validate_party(scene.c,candidate)).is_empty() or not str(rules.party_invite_reason(scene.c,slot)).is_empty():
					join.disabled=true
					scene._label(paired,"Приглашение пока недоступно: проверь состав пати, рейтинг или паузу после приглашения.",12,State.AMBER)
			var release: Button = scene._button(paired,"Отказаться от партнёрства до первого матча",scene._confirm_duo_release)
			State.DuoStyle.button(release,false,true)
			release.name="DarknetDuoRelease"
			release.disabled=State.Service.helper_has_started(scene.c,active) or progress.get("status")!="ACTIVE" or State.Service.actual_busy(scene.c,partner)
			if not account.is_empty():
				var gap:=absi(int(account["elo"])-int(progress.get("elo",active["start"])))
				scene._label(paired,"Разница рейтингов: %d / %d ELO"%[gap,State.Service.Duo.MAX_GAP],13,State.GREEN if gap<=State.Service.Duo.MAX_GAP else State.AMBER)
				State.DuoStyle.ratio(paired,gap,State.Service.Duo.MAX_GAP,State.GREEN if gap<=State.Service.Duo.MAX_GAP else State.AMBER)
				if gap>State.Service.Duo.MAX_GAP and progress.get("status")=="ACTIVE":
					scene._label(paired,"Парная очередь недоступна. Можно использовать другой существующий аккаунт того же исполнителя.",13,State.AMBER)
					var options:=State.Service.helper_rebind_options(scene.c,active,int(progress.get("elo",active["start"])))
					for option in options:
						var change: Button = scene._button(paired,"Согласовать аккаунт · %d ELO"%int(option["elo"]),scene._confirm_duo_rebind.bind(str(option["slot"]),int(option["elo"])))
						change.disabled=State.Accounts.active_id(scene.c)!=str(active["slot"]) or not State.Accounts.signed_in(scene.c)
					if options.is_empty(): scene._label(paired,"У напарника нет другого подходящего аккаунта. Остаётся дождаться совместимости или закрыть договор.",12,State.MUTED)
				if progress.get("status")=="ACTIVE": _duo_schedule_panel(paired,active,partner,day,minute)
		else:
			var search: VBoxContainer = scene._box(scene.root_body)
			scene._label(search,"Подбор исполнителя",20,State.TEXT)
			if progress.get("status")!="ACTIVE" or State.Service.helper_has_started(scene.c,active):
				scene._label(search,"Подбор доступен только до начала работы по действующему договору.",13,State.AMBER)
			elif share<=0:
				scene._label(search,"Резерва недостаточно для оплаты обоим исполнителям.",13,State.AMBER)
			elif State.Accounts.active_id(scene.c)!=str(active["slot"]) or not State.Accounts.signed_in(scene.c):
				scene._label(search,"Войди на аккаунт заказчика для проверки совместимости и приглашений.",13,State.AMBER)
			else:
				var candidates:=State.Service.helper_candidates(scene.c,8)
				for raw in scene.host.party_ids:
					if raw not in candidates and State.Service._can_offer_helper(scene.c,str(raw)): candidates.push_front(str(raw))
				scene._label(search,"Свободные совместимые аккаунты сейчас. Показаны репутация и фактический ELO, не скрытые навыки.",12,State.MUTED)
				scene._button(search,"Обновить список",scene._render)
				var decisions: Variant=active.get("duo_decisions",{})
				if decisions is Dictionary and int(decisions.get("day",0))==day and decisions.get("owners",{}) is Dictionary:
					var rejected:=0
					for outcome in decisions.get("owners",{}).values():
						if outcome=="DECLINED": rejected+=1
					if rejected>0: scene._label(search,"Отказались сегодня: %d. Новое предложение тем же исполнителям — завтра."%rejected,12,State.AMBER)
				if candidates.is_empty(): scene._label(search,"Сейчас нет подходящих кандидатов. Загляни позже: у каждого свой график.",14,State.AMBER)
				var candidate_grid: HFlowContainer = scene._flow(search)
				for raw in candidates:
					var id:=str(raw)
					var owner:=State.Accounts.owner_id(id)
					var account:=State.Service.helper_account(scene.c,owner,id)
					if account.is_empty(): continue
					var card:=State.DuoStyle.surface(candidate_grid,State.BG,Color("#344655"),11,250)
					_duo_identity(card,owner,"Доступен сейчас",State.GREEN)
					var header: HFlowContainer = scene._flow(card)
					header.add_child(State.Badge.make(int(account["elo"]),true,40))
					scene._label(header,"%d ELO"%int(account["elo"]),20,State.TEXT)
					State.DuoStyle.chip(header,"Разница %d"%absi(int(account["elo"])-int(scene.c.get("elo",650))),State.GREEN)
					var link: Dictionary=partners.get(owner,{})
					scene._label(card,"Репутация %d/100"%State.Service.rating(s,owner),12,State.MUTED)
					State.DuoStyle.ratio(card,State.Service.rating(s,owner),100)
					scene._label(card,"Совместные заказы: %d / %d успешно"%[int(link.get("done",0)),int(link.get("done",0))+int(link.get("failed",0))] if not link.is_empty() else "Совместных заказов пока нет",12,State.MUTED)
					var partner_status:=State.Service.Work.partner_signal(partners,owner,day)
					if partner_status["kind"]=="TRUSTED": scene._label(card,"Проверенный напарник",12,State.GREEN)
					elif partner_status["kind"]=="KNOWN": scene._label(card,"Уже работали вместе",12,State.GREEN)
					elif partner_status["kind"]=="RISK": scene._label(card,"Неудачный опыт сотрудничества",12,State.AMBER)
					elif id in scene.host.party_ids: scene._label(card,"Уже в твоей пати",12,State.GREEN)
					var invite: Button = scene._button(card,"Предложить $%d"%share,scene._confirm_duo_offer.bind(id,owner,share),true)
					invite.name="DarknetDuoOffer_"+id
					State.DuoStyle.button(invite,true)
		_duo_payment_panel(scene.root_body,active,progress,full,not partner.is_empty())
		if not recent.is_empty():
			var trend:=State.DuoStyle.surface(scene.root_body,State.PANEL,State.EDGE,11)
			scene._label(trend,"Динамика ELO · последние матчи",16,State.TEXT)
			var chart:=State.DuoChart.new()
			trend.add_child(chart)
			chart.setup(recent,int(active["target"]))
		scene._button(scene.root_body,"Вернуться к работе бустером",scene._set_boost_mode.bind("work"))

# Customer view uses the same authoritative contract projection as the
# existing order screen. Anonymous identities, no extra simulation.
func _duo_customer_overview(parent: Control,order: Dictionary,day: int) -> void:
	var progress:=State.Service.customer_progress(scene.c,order)
	var status:=str(progress.get("status","MISSING"))
	var heading: HFlowContainer = scene._flow(parent)
	scene._label(heading,"Твой заказ исполняет пара",21,State.TEXT)
	State.DuoStyle.chip(heading,State.DuoStyle.status_text(status),State.GREEN if status in ["ACTIVE","READY"] else State.AMBER)
	var workers: HFlowContainer = scene._flow(parent)
	for entry in [[str(order.get("executor","")),"Основной исполнитель",State.GREEN],[str(order["helper"]),"Напарник",Color("#8ab9ef")]]:
		var card:=State.DuoStyle.surface(workers,State.BG,State.EDGE,10,205)
		_duo_identity(card,str(entry[0]),str(entry[1]),entry[2])
		State.DuoStyle.chip(card,"Репутация %d/100"%State.Service.rating(State.Service.state(scene.c),str(entry[0])),State.MUTED)
	var scores: HFlowContainer = scene._flow(parent)
	State.DuoStyle.metric(scores,"Начало",str(order["start"])+" ELO",State.MUTED)
	State.DuoStyle.metric(scores,"Сейчас",str(progress.get("elo","—")),State.TEXT)
	State.DuoStyle.metric(scores,"Цель",str(order["target"])+" ELO",State.GREEN)
	if status!="MISSING":
		var goal:=State.Service.Terms.distance(order)
		var achieved:=int(progress.get("achieved",0))
		scene._label(parent,"Засчитано +%d / +%d ELO"%[achieved,goal],14,State.GREEN)
		State.DuoStyle.ratio(parent,achieved,goal)
		var facts: HFlowContainer = scene._flow(parent)
		State.DuoStyle.chip(facts,"Матчей: %d"%int(progress.get("maps",0)),State.MUTED)
		State.DuoStyle.chip(facts,"Осталось дней: %d"%maxi(0,int(order["deadline"])-day),State.AMBER)
		State.DuoStyle.chip(facts,"Резерв $%d"%int(order.get("escrow",0)),Color("#8ab9ef"))
		State.DuoStyle.chip(facts,"До "+_duo_date(int(order["deadline"])),State.MUTED)
		var recent: Array=order.get("recent_results",[])
		if not recent.is_empty():
			var chart:=State.DuoChart.new()
			parent.add_child(chart)
			chart.setup(recent,int(order["target"]))
	else:
		scene._label(parent,"Нет подтверждённых данных об аккаунте заказа.",13,State.AMBER)
	scene._label(parent,"Управление сроком, возвратом и заказом доступно в разделе заказчика.",12,State.MUTED)

func _set_duo_view(mode: String) -> void:
	if mode==scene.duo_view: return
	scene.duo_view=mode
	scene._render()
	scene.desktop.reveal=true
	scene.desktop.draw_more=""

func _duo_date(day: int) -> String:
	var date:=State.Dates.date(maxi(1,day))
	return "%02d.%02d.%04d"%[int(date["day"]),int(date["month"]),int(date["year"])]

func _duo_identity(parent: Control,owner: String,subtitle: String,ink: Color) -> void:
	var row: HFlowContainer = scene._flow(parent)
	var alias:=State.Data.alias(owner,scene.c)
	# Anonymous identicon: never leak the actual FACEIT nickname or portrait.
	State.DuoStyle.identicon(row,alias)
	var details:=VBoxContainer.new()
	details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",3)
	row.add_child(details)
	scene._label(details,alias,17,State.TEXT)
	scene._label(details,subtitle,12,ink)

func _duo_page(which: String,delta: int) -> void:
	if which=="partners": scene.duo_directory_page=maxi(0,scene.duo_directory_page+delta)
	else: scene.duo_history_page=maxi(0,scene.duo_history_page+delta)
	scene._render()

func _duo_pager(parent: Control,which: String,page_index: int,total: int,limit: int) -> void:
	if total<=limit: return
	var line: HFlowContainer = scene._flow(parent)
	var pages:=maxi(1,ceili(float(total)/limit))
	var back: Button = scene._button(line,"Назад",scene._duo_page.bind(which,-1))
	back.disabled=page_index==0
	State.DuoStyle.button(back)
	State.DuoStyle.chip(line,"%d / %d"%[page_index+1,pages],State.MUTED)
	var next: Button = scene._button(line,"Далее",scene._duo_page.bind(which,1))
	next.disabled=page_index+1>=pages
	State.DuoStyle.button(next)

func _set_duo_history_filter(value: String) -> void:
	if scene.duo_history_filter==value: return
	scene.duo_history_filter=value
	scene.duo_history_page=0
	scene._render()

func _duo_history(rows: Array) -> void:
	var history:=State.DuoStyle.surface(scene.root_body,State.PANEL,State.EDGE,13)
	history.name="DarknetDuoHistory"
	scene._label(history,"История совместной работы",21,State.TEXT)
	var done:=0
	var lead_paid:=0
	var helper_paid:=0
	for row in rows:
		done+=int(row.get("status")=="COMPLETED")
		lead_paid+=int(row.get("paid",0))
		helper_paid+=int(row.get("helper_paid",0))
	var totals: HFlowContainer = scene._flow(history)
	State.DuoStyle.metric(totals,"Выполнено","%d / %d"%[done,rows.size()],State.GREEN)
	State.DuoStyle.metric(totals,"Тебе","$%d"%lead_paid,State.GREEN)
	State.DuoStyle.metric(totals,"Напарникам","$%d"%helper_paid,Color("#8ab9ef"))
	scene._label(history,"Итоги по сохранённой истории сделок.",12,State.MUTED)
	if rows.is_empty():
		scene._label(history,"Совместных завершённых договоров пока нет.",13,State.MUTED)
		return
	var filters: HFlowContainer = scene._flow(history)
	for item in [["all","Все · %d"%rows.size()],["done","Успешные · %d"%done],["failed","Не выполнены · %d"%(rows.size()-done)]]:
		var filter: Button = scene._button(filters,str(item[1]),scene._set_duo_history_filter.bind(str(item[0])),scene.duo_history_filter==str(item[0]))
		filter.name="DarknetDuoHistoryFilter_"+str(item[0])
		State.DuoStyle.button(filter,scene.duo_history_filter==str(item[0]))
	var visible_rows:=rows.filter(func(row): return scene.duo_history_filter=="all" or (row.get("status")=="COMPLETED" if scene.duo_history_filter=="done" else row.get("status")!="COMPLETED"))
	if visible_rows.is_empty():
		scene._label(history,"Нет договоров с выбранным результатом.",13,State.MUTED)
		return
	scene.duo_history_page=mini(scene.duo_history_page,maxi(0,ceili(float(visible_rows.size())/6.0)-1))
	for row in visible_rows.slice(scene.duo_history_page*6,scene.duo_history_page*6+6):
		var success: bool =row.get("status")=="COMPLETED"
		var card:=State.DuoStyle.surface(history,State.BG,State.EDGE,10)
		var heading: HFlowContainer = scene._flow(card)
		scene._label(heading,_duo_date(int(row.get("closed",1))),12,State.MUTED)
		State.DuoStyle.chip(heading,"ВЫПОЛНЕНО" if success else "НЕ ВЫПОЛНЕНО",State.GREEN if success else State.AMBER)
		_duo_identity(card,str(row["helper"]),"Совместный договор",State.MUTED)
		if row.has("start") and row.has("target") and row.has("final_elo"):
			scene._label(card,"%d → %d ELO · цель %d"%[int(row["start"]),int(row["final_elo"]),int(row["target"])],16,State.TEXT)
			var goal:=State.Service.Terms.distance(row)
			var achieved:=State.Service.Terms.achieved(row,int(row["final_elo"]),int(row.get("maps",0)))
			State.DuoStyle.ratio(card,achieved,goal,State.GREEN if success else State.AMBER)
		var figures: HFlowContainer = scene._flow(card)
		State.DuoStyle.metric(figures,"Матчей",str(row.get("maps",0)),State.TEXT)
		State.DuoStyle.metric(figures,"Тебе","$%d"%int(row.get("paid",0)),State.GREEN)
		State.DuoStyle.metric(figures,"Напарнику","$%d"%int(row.get("helper_paid",0)),Color("#8ab9ef"))
		var charges: HFlowContainer = scene._flow(card)
		if row.has("fee"): State.DuoStyle.chip(charges,"Комиссия $%d"%int(row["fee"]),State.MUTED)
		if row.has("refund"): State.DuoStyle.chip(charges,"Возврат $%d"%int(row["refund"]),State.AMBER)
		if not success: State.DuoStyle.chip(charges,State.DuoStyle.status_text(str(row.get("status","MISSING"))),State.AMBER)
	_duo_pager(history,"history",scene.duo_history_page,visible_rows.size(),6)

func _duo_payment_panel(parent: Control,active: Dictionary,progress: Dictionary,full: Dictionary,paired: bool) -> void:
	var box:=State.DuoStyle.surface(parent,State.BG,Color("#354a4c"),11)
	box.name="DarknetDuoPayment"
	scene._label(box,"Расчёт выплат",19,State.TEXT)
	scene._label(box,"При полном выполнении в паре" if paired else "Если пригласить напарника и выполнить цель",12,State.MUTED)
	var totals: HFlowContainer = scene._flow(box)
	State.DuoStyle.metric(totals,"В резерве","$%d"%int(full["escrow"]),State.TEXT)
	State.DuoStyle.metric(totals,"Тебе","$%d"%int(full["lead"]),State.GREEN)
	State.DuoStyle.metric(totals,"Напарнику","$%d"%int(full["helper"]),Color("#8ab9ef"))
	State.DuoStyle.metric(totals,"Комиссия","$%d"%int(full["fee"]),State.AMBER)
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",2)
	bar.custom_minimum_size.y=12
	box.add_child(bar)
	for key in ["lead","helper","fee"]:
		var amount:=int(full[key])
		if amount<=0: continue
		var cell:=Panel.new()
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio=float(amount)
		var ink:=State.GREEN if key=="lead" else (Color("#76a9e8") if key=="helper" else State.AMBER)
		cell.add_theme_stylebox_override("panel",scene.host._make_style(ink,ink,3))
		cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.add_child(cell)
	scene._label(box,"Зелёный — ведущий · синий — напарник · янтарный — комиссия",12,State.MUTED)
	if progress.get("status")=="MISSING":
		scene._label(box,"Расчёт текущего закрытия недоступен: не найден аккаунт договора.",12,State.AMBER)
		return
	var current:=State.Service.duo_payment(active,int(progress.get("achieved",0)),progress.get("status")=="READY",progress.get("status") in ["BANNED","SERVICE_REMOVED"],paired)
	scene._label(box,"Если закрыть договор сейчас",16,State.TEXT)
	var cells: HFlowContainer = scene._flow(box)
	State.DuoStyle.metric(cells,"Тебе","$%d"%int(current["lead"]),State.GREEN)
	State.DuoStyle.metric(cells,"Напарнику","$%d"%int(current["helper"]),Color("#8ab9ef"))
	State.DuoStyle.metric(cells,"Возврат клиенту","$%d"%int(current["refund"]),State.AMBER)
	State.DuoStyle.metric(cells,"Комиссия","$%d"%int(current["fee"]),State.MUTED)
	scene._label(box,"Предварительный расчёт, не выплата. Деньги перечисляются только при фактическом закрытии договора.",12,State.MUTED)

func _confirm_duo_offer(id: String,owner: String,share: int) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Предложение напарнику"
	dialog.dialog_text="%s получит $%d при выполнении цели.\nЧистая выплата делится поровну. При неполном выполнении обе доли уменьшаются. Отказ сохраняется до следующего игрового дня."%[State.Data.alias(owner,scene.c),share]
	scene.add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();scene._service_action("invite_duo",id))
	dialog.canceled.connect(dialog.queue_free)
	DecisionUI.ask(dialog,"DARKNET   /   ДУО",DecisionUI.ROSE,"Предложить",504)

func _duo_directory(s: Dictionary,day: int) -> void:
	var box: VBoxContainer = scene._box(scene.root_body)
	box.name="DarknetDuoDirectory"
	scene._label(box,"РАБОЧИЕ СВЯЗИ",12,State.MARKET_ACCENT)
	scene._label(box,"Твои напарники",20,State.TEXT)
	var rows:=State.Service.Work.partner_directory(s,"you",day)
	if rows.is_empty():
		scene._label(box,"Здесь появятся люди, с которыми ты действительно выполнял заказы.",13,State.MUTED)
		return
	scene.duo_directory_page=mini(scene.duo_directory_page,maxi(0,ceili(float(rows.size())/6.0)-1))
	var cards: HFlowContainer = scene._flow(box)
	for row in rows.slice(scene.duo_directory_page*6,scene.duo_directory_page*6+6):
		var id:=str(row["id"])
		var card:=State.DuoStyle.surface(cards,State.BG,State.EDGE,11,250)
		_duo_identity(card,id,"Рабочая связь",State.MUTED)
		var heading: HFlowContainer = scene._flow(card)
		var kind:=str(row["kind"])
		var title: String=str({"TRUSTED":"Проверенный","KNOWN":"Знакомый","COOLDOWN":"Перерыв","RISK":"Риск","NEW":"Новый"}.get(kind,kind))
		State.DuoStyle.chip(heading,title,State.GREEN if kind in ["TRUSTED","KNOWN"] else State.AMBER)
		var stats: HFlowContainer = scene._flow(card)
		State.DuoStyle.metric(stats,"Выполнено",str(row["done"]),State.GREEN)
		State.DuoStyle.metric(stats,"Не выполнено",str(row["failed"]),State.AMBER)
		var count:=int(row["done"])+int(row["failed"])
		if count>0:
			scene._label(card,"Успешность: %d%%"%roundi(100.0*int(row["done"])/count),12,State.MUTED)
			State.DuoStyle.ratio(card,int(row["done"]),count)
		if int(row["tracked"])>0:
			State.DuoStyle.metric(stats,"Твой доход","$%d"%int(row["earned"]),State.GREEN)
			State.DuoStyle.metric(stats,"Матчей",str(row["maps"]),State.TEXT)
		if int(row["tracked"])<int(row["done"])+int(row["failed"]):
			scene._label(card,"Доход и матчи доступны только для договоров после обновления.",12,State.MUTED)
		scene._label(card,"Последний договор: "+_duo_date(int(row["last"])),12,State.MUTED)
		if int(row["retry_day"])>day: scene._label(card,"Новое сотрудничество не раньше дня %d"%int(row["retry_day"]),12,State.AMBER)
	_duo_pager(box,"partners",scene.duo_directory_page,rows.size(),6)
	scene._label(box,"Связи отражают только твой опыт. Рабочая репутация не создаёт дружбу в FACEIT или LINK.",12,State.MUTED)

func _duo_schedule_panel(parent: Control,active: Dictionary,partner: String,day: int,minute: int) -> void:
	var box:=State.DuoStyle.surface(parent,State.BG,State.EDGE,11)
	scene._label(box,"Окна для совместной игры",19,State.TEXT)
	var rows:=State.Service.Work.helper_windows(State.Trade.person(scene.c,partner),active,day,minute,scene.c)
	for row in rows:
		var line: HFlowContainer = scene._flow(box)
		var offset:=int(row["day"])-day
		scene._label(line,("Сегодня" if offset==0 else ("Завтра" if offset==1 else "Послезавтра"))+" · "+_duo_date(int(row["day"])),13,State.TEXT)
		State.DuoStyle.chip(line,"%d ч %02d мин"%[int(row.get("minutes",0))/60,int(row.get("minutes",0))%60],State.GREEN if int(row.get("minutes",0))>0 else State.MUTED)
		if row["windows"].is_empty(): scene._label(line,"Нет полного свободного окна",12,State.AMBER)
		for window in row["windows"]:
			var start:=int(window["start"])
			var end:=int(window["end"])
			scene._label(line,"%02d:%02d – %02d:%02d"%[start/60,start%60,end/60,end%60],13,State.GREEN)
		var timeline:=State.DuoTimeline.new()
		box.add_child(timeline)
		timeline.setup(row["windows"],minute if offset==0 else -1)
	if rows.is_empty(): scene._label(box,"До окончания договора нет прогнозируемых дней.",12,State.MUTED)
	scene._label(box,"Прогноз свободного времени NPC, не бронь. Сон, работа, матчи и внезапные дела могут изменить доступность.",12,State.MUTED)

func _confirm_duo_rebind(slot: String,elo: int) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Согласовать другой аккаунт?"
	dialog.dialog_text="Напарник использует свой существующий аккаунт с %d ELO. Сумма, срок, заработанный прогресс и доли не изменятся."%elo
	scene.add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();scene._service_action("rebind_duo",slot))
	dialog.canceled.connect(dialog.queue_free)
	DecisionUI.ask(dialog,"DARKNET   /   ДУО",DecisionUI.ROSE,"Согласовать",504)

func _confirm_duo_release() -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Отказаться от напарника?"
	dialog.dialog_text="До первого матча выплата напарнику ещё не заработана. После отказа продолжишь заказ самостоятельно."
	scene.add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();scene._service_action("release_duo",""))
	dialog.canceled.connect(dialog.queue_free)
	DecisionUI.ask(dialog,"DARKNET   /   ДУО",DecisionUI.ROSE,"Отказаться",504)
