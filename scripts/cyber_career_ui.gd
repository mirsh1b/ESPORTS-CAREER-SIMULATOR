extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
const Memories = preload("res://scripts/career_memories.gd")

const Design = preload("res://scripts/cyber_design.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Awards = preload("res://scripts/annual_awards.gd")
const AwardsUI = preload("res://scripts/awards_ui.gd")
const Pro = preload("res://scripts/pro_career.gd")
const PersonEvidence = preload("res://scripts/identity_ranked_person_evidence.gd")
const Visuals = preload("res://scripts/identity_career_visuals.gd")
const Qualification = preload("res://scripts/identity_qualification.gd")
const Agents = preload("res://scripts/career_agents.gd")
const Market = preload("res://scripts/club_market.gd")
const Dynamic = preload("res://scripts/dynamic_career.gd")
const TABS = ["DYNAMICS","AMATEUR","PROGRESS","HONORS","HISTORY","MUSEUM"]

static func loc(_ui, _en: String, ru: String) -> String:
	return ru

static func tabs(ui) -> HFlowContainer:
	var bar := HFlowContainer.new()
	bar.name = "CyberCareerTabs"
	bar.add_theme_constant_override("h_separation",5)
	bar.add_theme_constant_override("v_separation",5)
	ui.page_container.add_child(bar)
	var labels := ["Динамика и трансферы","Любительская сцена","Прогресс и репутация","Достижения","История карьеры","Музей"]
	for i in range(TABS.size()):
		var key: String = TABS[i]
		var button: Button = Button.new()
		button.text = labels[i]
		button.custom_minimum_size.y = 39
		button.add_theme_font_size_override("font_size",15)
		button.focus_mode = Control.FOCUS_ALL
		button.name = "CareerTab"+key
		button.set_meta("career_tab",key)
		button.toggle_mode = true
		button.pressed.connect(func(): select_tab(ui,bar,key))
		bar.add_child(button)
	return bar

static func frame(body: Control) -> Control:
	return body.get_parent().get_parent() as Control

static func groups(ui, bar: HFlowContainer, top: Control, market: Control, summary: Control, amateur: Control, history: Control, results: Control, timeline: Control, rows: Array) -> void:
	top.name = "CareerDynamicsGroup"
	market.name = "CareerTransfersGroup"
	if market.get_child_count()>1:
		agent_panel(ui,market.get_child(1) as Control)
	summary.name = "CareerProgressGroup"
	amateur.name = "CareerAmateurGroup"
	history.name = "CareerHistoryGroup"
	results.name = "CareerResultsGroup"
	timeline.name = "CareerTimelineGroup"
	var honors := Design.accent_card(ui,ui.page_container,"ДОСТИЖЕНИЯ КАРЬЕРЫ","",Design.GOLD)
	frame(honors).name = "CareerHonorsGroup"
	var own := Awards.honors(ui.career,"you")
	var metrics := GridContainer.new()
	metrics.columns = 2 if Design.width(ui)<740.0 else 4
	honors.add_child(metrics)
	Design.metric(ui,metrics,"MVP",str(own.get("mvps",0)),Design.GOLD)
	Design.metric(ui,metrics,"Титулы",str(own.get("titles",0)),Design.CYAN)
	Design.metric(ui,metrics,"Топ-20",str(own.get("top20",0)),Design.PINK)
	Design.metric(ui,metrics,"Игрок года",str(own.get("number_one",0)),Design.VIOLET)
	AwardsUI.profile(ui,honors,"you")
	var museum := Design.accent_card(ui,ui.page_container,"МУЗЕЙ КАРЬЕРЫ","",Design.GOLD)
	frame(museum).name = "CareerMuseumGroup"
	_museum(ui,museum)
	honors.add_child(ui._button("ОТКРЫТЬ НАГРАДЫ",Callable(ui,"_show_page").bind("AWARDS"),true))
	var transfers := Design.accent_card(ui,ui.page_container,"ИСТОРИЯ ТРАНСФЕРОВ","",Design.VIOLET)
	frame(transfers).name = "CareerTransferHistoryGroup"
	if rows.is_empty():
		transfers.add_child(ui._label("Завершённых трансферов пока нет.",13,Design.MUTED,false))
	for e in rows:
		if not e is Dictionary:
			continue
		var text := "День %d · %s → %s · $%d" % [int(e.get("day",0)),ClubNames.club_display_name(str(e.get("from","—"))),ClubNames.club_display_name(str(e.get("to","—"))),int(e.get("fee",0))]
		var label: Label = ui._label(text,13,Design.WHITE,false)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		transfers.add_child(label)
	select_tab(ui,bar,str(ui.get_meta("cyber_career_tab","DYNAMICS")))

static func select_tab(ui, bar: HFlowContainer, key: String) -> void:
	if not key in TABS:
		key = "DYNAMICS"
	if bar.has_meta("scout_card"):
		var scout: Control=bar.get_meta("scout_card")
		var host: Control=bar.get_meta("progress_host" if key=="PROGRESS" else "scout_host")
		if scout.get_parent()!=host:
			scout.reparent(host,false)
			host.move_child(scout,0)
	var changed: bool=ui.get_meta("cyber_career_tab","DYNAMICS")!=key
	ui.set_meta("cyber_career_tab",key)
	for b in bar.get_children():
		if b is Button:
			var selected: bool = str(b.get_meta("career_tab",""))==key
			b.set_pressed_no_signal(selected)
			Design.Portal.tab(b,selected)
	var states := {"CareerDynamicsViewsTabs":key=="DYNAMICS","CareerDynamicsGroup":key=="DYNAMICS","CareerTransfersGroup":key=="DYNAMICS","CareerProgressGroup":key=="PROGRESS","CareerAmateurGroup":key=="AMATEUR","CareerHistoryGroup":key=="HISTORY","CareerResultsGroup":key=="HISTORY","CareerTimelineGroup":key=="HISTORY","CareerHonorsGroup":key=="HONORS","CareerMuseumGroup":key=="MUSEUM","CareerTransferHistoryGroup":key=="HISTORY"}
	for node_name in states:
		var node:=bar.get_meta(node_name,null) as Control if bar.has_meta(node_name) else null
		if not is_instance_valid(node):
			node=ui.page_container.find_child(node_name,true,false) as Control
			if node!=null: bar.set_meta(node_name,node)
		if node != null:
			node.visible = bool(states[node_name])
			if changed and node.visible and Design.Portal.Motion.enabled(ui): Design.Portal.Motion.reveal(node)
	ui.page_scroll.set_deferred("scroll_vertical",0)

static func referral(ui,parent: Control,entry: Dictionary) -> void:
	var review: Variant=entry.get("scout_fit")
	if review is Dictionary and int(review.get("version",0))==2:
		var card:=Design.accent_card(ui,parent,"Скаут: "+str(review.get("scout_name","")),"",Design.GREEN)
		var data: Label=ui._label("Роль: %s  ·  В оценке: %d карт, из них официальных: %d"%[str(review.get("role","")),int(review.get("samples",0)),int(review.get("pro",0))],13,Design.WHITE,true)
		data.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(data)
		var reason: Label=ui._label(str(review.get("reason","")),13,Design.MUTED,false)
		reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(reason)
		var tag:=str(entry.get("tag",""))
		var saved:=Pro.ScoutDesk.note(ui.career.get("pro_career",{}),tag)
		if not saved.is_empty():
			var detailed: Button=ui._button("Отчёт клуба · "+Pro.ScoutDesk.date(int(saved["day"])),func(): load("res://scripts/club_scout_case.gd").open(ui,tag),false)
			detailed.disabled=_busy(ui) or ui.faceit_workspace
			detailed.clip_text=true
			detailed.tooltip_text="Посмотреть учтённые карты и текущее решение клуба"
			card.add_child(detailed)
		var id:=str(review.get("scout_id",""))
		if not ui.faceit_workspace and not preload("res://scripts/link_faceit_connections.gd")._link_restricted(ui.career,"you",id):
			var open: Button=ui._button("Скаут в LINK",func(): load("res://scripts/club_scout_profile.gd").open(ui,id),false)
			card.add_child(open)
	elif entry.get("source","")=="T3_SCOUT":
		var fit: Dictionary=entry.get("scout_fit",{})
		if fit.is_empty(): return
		var report:=Design.accent_card(ui,parent,"СКАУТИНГ ПО РОЛИ","",Design.GREEN)
		var role: Label=ui._label("Ищут игрока на роль %s"%str(fit.get("role","—")),14,Design.WHITE,true)
		report.add_child(role)
		# Legacy notes carried names without a verifiable public identity.
		# Keep the old opportunity, but do not disclose the other applicants.
		var description: Label=ui._label("Архив приглашения. Индивидуальные протоколы и даты отбора тогда не сохранялись.",12,Design.MUTED,false)
		description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		report.add_child(description)
		if int(fit.get("amateur_maps",0))>0: report.add_child(ui._label("Опыт любительской сцены: %d карт"%int(fit["amateur_maps"]),12,Design.CYAN,true))
		return
	if entry.get("source","")!="NETWORK" or str(entry.get("recommended_name","")).is_empty():
		return
	var credit: Label=ui._label("По рекомендации: %s"%str(entry["recommended_name"]),12,Design.CYAN,true)
	credit.name="CareerReferralCredit"
	credit.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(credit)

# Private self-report only, on demand. Do not expose operator/owner stamps
# to public FACEIT, LINK, HLTV or NPC scouting views.
static func _personal_ranked_report(ui,parent: Control) -> void:
	var box := VBoxContainer.new()
	box.name="ScoutPersonEvidence"
	box.visible=false
	var toggle: Button=ui._button("Мой подтверждённый личный опыт",func():
		if box.visible:
			box.hide()
			return
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
		var data := PersonEvidence.summary(ui.career,"you")
		var count := int(data["maps"])
		Visuals.label(box,"ЛИЧНЫЙ ОПЫТ FACEIT",15,Design.CYAN)
		var metrics := Visuals.flow(box)
		Visuals.tile(metrics,"Подтверждённые карты",str(count),Design.WHITE)
		Visuals.tile(metrics,"Процент побед","%.1f%%"%(100.0*float(data["wins"])/count) if count>0 else "—",Design.GREEN)
		Visuals.tile(metrics,"Средний рейтинг","%.2f"%float(data["rating"]) if count>0 else "—",Design.CYAN)
		Visuals.segments(box,[[data["own_maps"],Design.GREEN],[data["other_maps"],Design.GOLD],[data["unknown_owner_maps"],Design.MUTED]])
		_value(ui,box,"Свой аккаунт на момент матча",str(data["own_maps"]),Design.GREEN)
		_value(ui,box,"Другой зафиксированный владелец",str(data["other_maps"]),Design.GOLD)
		_value(ui,box,"Владелец не установлен",str(data["unknown_owner_maps"]),Design.MUTED)
		var note: Label=ui._label("Только сохранённые матчи с полными данными об участниках и подтверждённым изменением ELO. Не весь карьерный опыт; пока не влияет на балл скаутинга.",12,Design.MUTED,false)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)
		box.show(),false)
	parent.add_child(toggle)
	parent.add_child(box)

static func _gate(ui,parent: Control,title: String,current: float,required: float,format: String="%.0f") -> void:
	var passed := current>=required
	var tint := Design.GREEN if passed else Design.GOLD
	var value := (format%current)+" / "+(format%required)
	var tile := Visuals.tile(parent,title,value if required>0.0 else format%current,tint,124.0)
	if required>0.0:
		Visuals.meter(tile,current,required,tint)
	else:
		Visuals.meter(tile,1.0,1.0,tint)
	Visuals.label(tile,"Выполнено" if passed else "Не хватает"+" "+(format%(required-current)),12,tint)

static func scout_grid(ui,parent: Control,reports: Array) -> void:
	# Just the bounded notebook index. No population, match or offer scan.
	var notes: Variant=ui.career.get("pro_career",{}).get("club_scout_notes_v1",{})
	var count: int=notes.size() if notes is Dictionary else 0
	var cases: Button=ui._button("Личные отчёты клубов · %d"%count if count>0 else "Как попасть в поле зрения скаутов",func():
		load("res://scripts/club_scout_case.gd").open(ui),false)
	cases.name="CareerScoutCases"
	cases.disabled=_busy(ui) or ui.faceit_workspace
	cases.tooltip_text="Решения клубов, отчёты по картам, причины и советы скаутов"
	cases.custom_minimum_size.y=36
	cases.clip_text=true
	parent.add_child(cases)
	var layout:=Design.row(parent,Design.width(ui)>=1280,12)
	for i in range(3):
		scouting(ui,layout,"T%d"%(3-i),reports[i])

static func scouting(ui,parent: Control,tier: String,report: Dictionary) -> void:
	var eligible := bool(report["eligible"])
	var score := float(report["score"])
	var minimum := float(report["minimum"])
	var card:=Design.Portal.section(ui,parent,"")
	var idx:=["T3","T2","T1"].find(tier)
	Design.Portal.banner(ui,card,tier+"   /   "+preload("res://scripts/tournaments.gd").TITLES[idx],"Условия допуска",["SCENE","CLUBS","ROSTER"][idx])
	card.name="ScoutReport_"+tier
	var header := Design.row(card,true,4)
	var score_label: Label=ui._label("%.1f / %.1f"%[score,minimum],19,Design.WHITE,true)
	score_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(score_label)
	header.add_child(ui._badge("ГОТОВ" if eligible else "В РАЗВИТИИ",Design.ALT,Design.GREEN if eligible else Design.MUTED))
	Visuals.meter(card,score,minimum,Design.GREEN if eligible else Design.VIOLET)
	var summary: Label=ui._label("Порог скаутинга достигнут" if score>=minimum else "До порога %.1f балла"%(minimum-score),12,Design.MUTED,false)
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(summary)
	if report.has("hard_gates"):
		Visuals.label(card,"УСЛОВИЯ ДОПУСКА",13,Design.MUTED)
		var gates := Visuals.flow(card)
		Visuals.label(card,"Основной FACEIT: %d ELO. Это один из факторов, а не проходной балл. Скаут сравнит твою форму и роль с составом клуба."%int(report["actual_elo"]),12,Design.MUTED)
		_gate(ui,gates,"OVR",float(report["actual_skill"]),float(report["required_skill"]),"%.1f")
		_gate(ui,gates,"Карты основного аккаунта" if tier=="T3" else "Карты предыдущего тира",float(report["actual_maps"]),float(report["required_maps"]))
		if tier=="T3": Visuals.label(card,"Действующий допуск использует историю основного аккаунта; личный опыт показан отдельно ниже.",12,Design.MUTED)
		if tier!="T3":
			_gate(ui,gates,"Недавний рейтинг",float(report["recent_rating"]),1.0,"%.2f")
			_gate(ui,gates,"Недавние карты",float(report["samples"]),8.0)
	if tier=="T3":
		var social: Dictionary=ui.career.get("faceit_social",{})
		var expiry := Qualification.until(ui.career,"you",int(ui.career.get("day",1)),social.get("qualification",{}))
		if expiry>0:
			var priority := Visuals.tile(card,"ЛИЧНЫЙ ПРИОРИТЕТ СКАУТИНГА","До дня %d"%expiry,Design.GOLD)
			Visuals.label(priority,"Обычные условия допуска действуют.",12,Design.MUTED)
		_personal_ranked_report(ui,card)
	var details := VBoxContainer.new()
	details.name="ScoutFactors_"+tier
	details.visible=false
	var toggle: Button=ui._button("Показать факторы",func(): details.visible=not details.visible,false)
	toggle.name="ScoutToggle_"+tier
	card.add_child(toggle)
	card.add_child(details)
	var names := {"ELO":"Elo","FORM":"Форма","CONSISTENCY":"Стабильность","ROLE":"Роль","POTENTIAL":"Потенциал","CHARACTER":"Характер","TOURNAMENTS":"Турниры","EXPERIENCE":"Опыт","RESPECT":"Уважение"}
	for key in report["factors"]:
		Design.meter(ui,details,str(names.get(key,key)),float(report["factors"][key]),Design.CYAN)

static func contract(ui, parent: Control, deal: Dictionary, s: Dictionary, day: int) -> void:
	var team := Pro.team(str(deal["tag"]),ui.career)
	var brand := TeamBackdrops.banner(parent,str(deal["tag"]),8)
	var line := Design.row(brand,true,6)
	line.add_child(Art.view(Art.logo(str(deal["tag"])),Vector2(42,42)))
	var info := Design.column(line)
	var name_label: Label = ui._label(str(team.get("name",deal["tag"])),16,Design.WHITE,true)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(name_label)
	info.add_child(ui._label("%s · %s" % [str(deal["tier"]),"ЗАПАС" if int(s["bench_since"])>0 else "ОСНОВА"],11,Design.MUTED,false))
	referral(ui,parent,deal)
	Design.separator(parent)
	_value(ui,parent,"Контракт до","День %d (осталось дн.: %d)" % [int(deal["end"]),maxi(0,int(deal["end"])-day)])
	_value(ui,parent,"Зарплата в неделю","$%d" % (int(deal["daily"])*7),Design.WHITE)
	_value(ui,parent,"Бонус за выигранную карту","$%d" % int(deal.get("win_bonus",0)),Design.GREEN)
	_value(ui,parent,"Выкуп","$%d" % int(deal["buyout"]),Design.GOLD)
	if int(deal.get("agent_fee",0))>0:
		_value(ui,parent,"Комиссия агента","%s · %d%%" % [str(deal.get("agent_name","")),int(deal["agent_fee"])],Design.GOLD)
		_value(ui,parent,"Зарплата на руки / нед. ≈","$%d" % floori(float(deal["daily"])*7.0*(1.0-float(deal["agent_fee"])/100.0)),Design.GREEN)
	if s["loan"].is_empty() and day<int(deal["end"]):
		var release_button: Button = ui._button("Выкупить контракт",func(): _release_dialog(ui,deal),false)
		release_button.name = "AgentSelfBuyout"
		release_button.disabled = _busy(ui) or int(s["balance"])<int(deal["buyout"])
		parent.add_child(release_button)
	Design.meter(ui,parent,"Доверие",float(s["confidence"]),Design.CYAN)
	Design.meter(ui,parent,"Отношения",float(s["coach_relation"]),Design.PINK)

static func _value(ui,parent: Control,title: String,value: String,tint: Color = Design.WHITE) -> void:
	var row := Design.row(parent,true,5)
	var heading: Label = ui._label(title,12,Design.MUTED,false)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(heading)
	var number: Label = ui._label(value,12,tint,true)
	number.size_flags_horizontal = Control.SIZE_FILL
	number.autowrap_mode = TextServer.AUTOWRAP_OFF if value.length()<=18 else TextServer.AUTOWRAP_WORD_SMART
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)

static func offer(ui, parent: Control, offer_data: Dictionary, s: Dictionary) -> void:
	var tag := str(offer_data["tag"])
	var card := TeamBackdrops.banner(parent,tag,8)
	var row := Design.row(card,true,6)
	row.add_child(Art.view(Art.logo(tag),Vector2(34,34)))
	var info := Design.column(row)
	var title: Label = ui._label(str(Pro.team(tag,ui.career).get("name",tag)),14,Design.WHITE,true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(title)
	info.add_child(ui._badge("КОНТРАКТ"+" · "+str(offer_data["tier"]),Design.ALT,Design.PINK))
	referral(ui,card,offer_data)
	_value(ui,card,"Зарплата / нед.","$%d" % (int(offer_data["daily"])*7))
	_value(ui,card,"Бонус / победа","$%d" % int(offer_data.get("win_bonus",0)),Design.GREEN)
	_value(ui,card,"Срок / до дня","%d / %d" % [int(offer_data["duration"]),int(offer_data["expires"])])
	_value(ui,card,"Переговоры / выкуп","%d/3 · $%d" % [int(offer_data.get("rounds",0)),int(offer_data.get("buyout",0))])
	var actions := HFlowContainer.new()
	card.add_child(actions)
	var last := str(offer_data.get("negotiation_result",""))
	if not last.is_empty():
		var feedback: Label = ui._label("Контрпредложение принято" if last=="ACCEPTED" else "Отказ · прежние условия сохранены",12,Design.GREEN if last=="ACCEPTED" else Design.GOLD,true)
		card.add_child(feedback)
	var fee := maxi(int(offer_data.get("agent_fee",0)),int(Agents.active(ui.career).get("fee",0)))
	if fee>0: _value(ui,card,"Комиссия при подписании","%d%%"%fee,Design.GOLD)
	if int(offer_data.get("rounds",0))<3:
		var negotiate: Button = ui._button("ПЕРЕГОВОРЫ",func(): _negotiation_dialog(ui,offer_data),false)
		negotiate.name = "AgentNegotiate_"+tag
		negotiate.disabled = _busy(ui)
		actions.add_child(negotiate)
	if s["loan"].is_empty() and Market.affordable(ui.career,tag,int(offer_data["daily"]),Dynamic.transfer_fee(ui.career),int(offer_data.get("win_bonus",0))):
		ui._career_button(actions,"ПРИНЯТЬ","sign",tag,true)
	else:
		ui._career_line(card,"Transfer currently unavailable: budget or active loan.")

static func result_row(ui,parent: Control,entry: Dictionary) -> void:
	var row := Design.row(parent,true,6)
	var won := bool(entry.get("won",false))
	row.add_child(ui._badge("П" if won else "Пор.",Design.ALT,Design.GREEN if won else Design.RED))
	row.add_child(ui._label(str(entry.get("day",0)),11,Design.MUTED,false))
	row.add_child(Art.view(Art.logo(str(entry.get("tag",""))),Vector2(21,21)))
	var names: Label = ui._label("%s — %s" % [ClubNames.club_display_name(str(entry.get("tag","—"))),ClubNames.club_display_name(str(entry.get("opponent","—")))],12,Design.WHITE,true)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(names)
	row.add_child(ui._label(str(entry.get("score","—")),14,Design.CYAN if won else Design.RED,true))
	var detail: Label = ui._label("%s · %s · %.2f" % ["Просмотр" if bool(entry.get("trial",false)) else "Офиц.",str(entry.get("map","—")),float(entry.get("rating",0))],11,Design.MUTED,false)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(detail)
	Design.separator(parent)


static func offer_filters(ui,parent: Control, contracts: int, trials: int) -> Array:
	var bar := HFlowContainer.new()
	bar.name = "CareerOfferFilters"
	parent.add_child(bar)
	var contract_list := VBoxContainer.new()
	contract_list.name = "CareerContractOffers"
	var trial_list := VBoxContainer.new()
	trial_list.name = "CareerTrialOffers"
	contract_list.add_theme_constant_override("separation",5)
	trial_list.add_theme_constant_override("separation",5)
	var keys := ["ALL","CONTRACTS","TRIALS"]
	var captions := ["Все"+" (%d)" % (contracts+trials),"Контракты"+" (%d)" % contracts,"Просмотры"+" (%d)" % trials]
	for i in range(keys.size()):
		var key: String = keys[i]
		var button := Button.new()
		button.name = "CareerFilter"+key
		button.text = captions[i]
		button.toggle_mode = true
		button.set_meta("offer_filter",key)
		button.custom_minimum_size.y = 28
		button.pressed.connect(func(): _filter(ui,bar,contract_list,trial_list,key))
		bar.add_child(button)
	parent.add_child(contract_list)
	parent.add_child(trial_list)
	if contracts==0:
		contract_list.add_child(ui._label("Нет предложений контрактов.",12,Design.MUTED,false))
	if trials==0:
		trial_list.add_child(ui._label("Нет приглашений на просмотр.",12,Design.MUTED,false))
	_filter(ui,bar,contract_list,trial_list,str(ui.get_meta("career_offer_filter","ALL")))
	return [contract_list,trial_list]

static func _filter(ui,bar: Control,contracts: Control,trials: Control,key: String) -> void:
	if not key in ["ALL","CONTRACTS","TRIALS"]:
		key = "ALL"
	ui.set_meta("career_offer_filter",key)
	contracts.visible = key!="TRIALS"
	trials.visible = key!="CONTRACTS"
	for child in bar.get_children():
		if child is Button:
			var selected: bool = child.get_meta("offer_filter","")==key
			child.set_pressed_no_signal(selected)
			Design.action(child,selected,Design.CYAN)

static func _museum(ui,parent: Control) -> void:
	var m := Memories.museum(ui.career)
	var entries: Dictionary = m["unlocked"]
	var labels := {"FIRST_CONTRACT":"Первый профессиональный контракт","FIRST_TROPHY":"Первый командный трофей","FIRST_PRO_WIN":"Первая победа над про на FACEIT","WORLD_TOP20":"Топ-20 мира (итоги года)","MILLION":"Доход за карьеру: $1 000 000","MAJOR":"Участие в Major"}
	var unlocked := 0
	for key in Memories.MILESTONES:
		if not Memories.dictionary(entries.get(key)).is_empty(): unlocked+=1
	var summary := HFlowContainer.new()
	summary.add_theme_constant_override("h_separation",16)
	parent.add_child(summary)
	summary.add_child(ui._label("КОЛЛЕКЦИЯ %d / %d" % [unlocked,Memories.MILESTONES.size()],16,Design.GOLD,true))
	summary.add_child(ui._label("Доход за карьеру $%d" % Memories.income(ui.career),13,Design.WHITE,true))
	var progress: ProgressBar = ui._progress(100.0*float(unlocked)/float(Memories.MILESTONES.size()),Design.GOLD)
	parent.add_child(progress)
	var grid := GridContainer.new()
	grid.name = "MuseumMilestones"
	grid.columns = 3 if Design.width(ui)>=950.0 else (2 if Design.width(ui)>=650.0 else 1)
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",7)
	parent.add_child(grid)
	for key in Memories.MILESTONES:
		var entry := Memories.dictionary(entries.get(key))
		var earned := not entry.is_empty()
		var tile := PanelContainer.new()
		tile.name = "Museum_"+key
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := Design.BaseUI.surface(Color("#28271f") if earned else Design.ALT,Design.GOLD.darkened(0.35) if earned else Design.LINE,6)
		style.content_margin_left = 9
		style.content_margin_right = 9
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		style.border_width_left = 3
		tile.add_theme_stylebox_override("panel",style)
		grid.add_child(tile)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation",2)
		tile.add_child(box)
		var title: Label = ui._label(("◆ " if earned else "◇ ")+str(labels[key]),13,Design.GOLD if earned else Design.WHITE,true)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(title)
		var detail := "Не открыто"
		if earned:
			var day := int(entry.get("day",0))
			detail = "День %d"%day if day>0 else "Дата неизвестна"
			if not str(entry.get("detail","")).is_empty(): detail += " · "+str(entry["detail"])
		elif key=="MAJOR":
			detail = "Требуется турнир Major"
		var description: Label = ui._label(detail,12,Design.WHITE if earned else Design.MUTED,false)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(description)
	var note: Label = ui._label("Только реальные результаты. В старых сохранениях дата может быть неизвестна.",12,Design.MUTED,false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(note)
	var best: Dictionary = m["best"]
	parent.add_child(ui._label("РЕКОРД КАРЬЕРЫ · ЛУЧШИЙ МАТЧ",15,Design.GOLD,true))
	if best.is_empty():
		parent.add_child(ui._label("Пока нет завершённых матчей.",13,Design.MUTED,false))
		return
	var record := GridContainer.new()
	record.name = "MuseumBestMatch"
	record.columns = 3 if Design.width(ui)>=650.0 else 1
	record.add_theme_constant_override("h_separation",6)
	parent.add_child(record)
	Design.metric(ui,record,"RATING","%.2f"%float(best.get("rating",0.0)),Design.GOLD)
	Design.metric(ui,record,"Счёт",str(best.get("score","—")),Design.CYAN)
	Design.metric(ui,record,"K/D","%d / %d"%[int(best["kills"]),int(best.get("deaths",0))] if int(best.get("kills",-1))>=0 else "—",Design.WHITE)
	var day := int(best.get("day",0))
	var detail := str(best.get("source",""))+" · "+str(best.get("map","—"))+" · "+("День %d"%day if day>0 else "Дата неизвестна")
	var context: Label = ui._label(detail,12,Design.MUTED,false)
	context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(context)


static func _busy(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running

static func _save_refresh(ui) -> void:
	var saved: bool = ui.get_node("/root/SaveManager").stage_career(ui.career)
	ui._show_page("CAREER")
	if not saved: ui._career_line(ui.page_container,"Ошибка сохранения · прогресс пока только в памяти",true)

static func agent_panel(ui,parent: Control) -> void:
	var a := Agents.state(ui.career)
	var active := Agents.active(ui.career)
	var card := Design.accent_card(ui,parent,"КАРЬЕРНЫЙ АГЕНТ","",Design.VIOLET)
	card.name = "CareerAgentPanel"
	parent.move_child(frame(card),0)
	ui._career_line(card,"Без агента · без комиссии" if active.is_empty() else "%s · %d%%" % [str(active["name"]),int(active["fee"])],true)
	ui._career_line(card,"Без аванса. Комиссия с зарплаты и бонусов по новым контрактам. Отказ от агента не отменяет согласованную комиссию.")
	_value(ui,card,"Всего комиссий","$%d" % int(a["fees_paid"]))
	if not active.is_empty():
		var dismiss: Button = ui._button("Отказаться от агента",func():
			if not _busy(ui) and Pro.dismiss_agent(ui.career): _save_refresh(ui),false)
		dismiss.name = "CareerAgentDismiss"
		dismiss.disabled = _busy(ui)
		card.add_child(dismiss)
	if not Agents.can_hire(ui.career):
		ui._career_line(card,"Новый агент через %d дн." % maxi(0,Agents.CHANGE_DAYS+int(a["last_change"])-int(ui.career["day"])))
		return
	for id in Agents.CATALOG:
		if id==str(a["id"]): continue
		var agent_id := str(id)
		var entry: Dictionary = Agents.CATALOG[id]
		var line := Design.row(card,true,4)
		var description: Label = ui._label("%s · %d%% · +%d%% %s" % [str(entry["name"]),int(entry["fee"]),roundi(float(entry["leverage"])*100),"к торгу"],12,Design.WHITE,true)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(description)
		var hire: Button = ui._button("Нанять",func():
			if not _busy(ui) and Pro.hire_agent(ui.career,agent_id): _save_refresh(ui),false)
		hire.name = "CareerAgentHire_"+agent_id
		hire.custom_minimum_size.x = 100
		hire.clip_text = false
		hire.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		hire.disabled = _busy(ui)
		line.add_child(hire)

static func _release_dialog(ui,deal: Dictionary) -> void:
	if _busy(ui): return
	var tag := str(deal["tag"])
	var expiry := int(deal["end"])
	var fee := int(deal["buyout"])
	var dialog := ConfirmationDialog.new()
	dialog.title = "Расторгнуть контракт"
	dialog.dialog_text = "Заплатить $%d из своего баланса и стать свободным агентом?" % fee
	dialog.confirmed.connect(func():
		if not _busy(ui):
			Pro.self_buyout(ui.career,tag,expiry,fee)
			_save_refresh(ui)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	ui.add_child(dialog)
	dialog.popup_centered()

static func _number_row(ui,parent: Control,title: String,value: int,low: int,high: int) -> SpinBox:
	var line := HBoxContainer.new()
	parent.add_child(line)
	var label: Label = ui._label(title,14,Design.WHITE,false)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(label)
	var field := SpinBox.new()
	field.min_value = mini(low,value)
	field.max_value = maxi(high,value)
	field.step = 1
	field.value = value
	field.custom_minimum_size.x = 150
	field.update_on_text_changed = true
	line.add_child(field)
	return field

static func _negotiation_dialog(ui,offer: Dictionary) -> void:
	if _busy(ui): return
	var b := Agents.baseline(offer)
	var limits := Agents.limits(b)
	var dialog := ConfirmationDialog.new()
	dialog.name = "AgentNegotiationDialog"
	dialog.wrap_controls = false
	dialog.theme = Design.page_theme().duplicate() as Theme
	dialog.theme.set_stylebox("panel","AcceptDialog",Design.panel(Design.VIOLET))
	dialog.title = "Переговоры о контракте"+" · "+ClubNames.club_display_name(str(offer["tag"]))
	dialog.ok_button_text = "Отправить предложение"
	dialog.cancel_button_text = "Отмена"
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(460,0)
	content.add_theme_constant_override("separation",10)
	dialog.add_child(content)
	var active := Agents.active(ui.career)
	var rounds := HBoxContainer.new()
	rounds.add_theme_constant_override("separation",8)
	content.add_child(rounds)
	if not Art.ClubMarks.resolve(str(offer["tag"])).is_empty():
		rounds.add_child(Art.view(Art.logo(str(offer["tag"])),Vector2(24,24)))
	_dialog_note(ui,rounds,"Осталось раундов: %d. При отказе условия сохраняются." % (3-int(offer.get("rounds",0))),true)
	_dialog_note(ui,content,"Переговоры самостоятельно" if active.is_empty() else "Агент: %s · комиссия %d%%" % [active["name"],active["fee"]])
	var daily := _number_row(ui,content,"Зарплата / день, $",int(offer["daily"]),int(limits["daily_min"]),int(limits["daily_max"]))
	var bonus := _number_row(ui,content,"Бонус за выигранную карту, $",int(offer.get("win_bonus",0)),0,int(limits["bonus_max"]))
	var duration := _number_row(ui,content,"Срок контракта, дни",int(offer["duration"]),int(limits["duration_min"]),int(limits["duration_max"]))
	var buyout := _number_row(ui,content,"Сумма выкупа, $",int(offer.get("buyout",0)),int(limits["buyout_min"]),int(limits["buyout_max"]))
	_dialog_note(ui,content,"Выше зарплата, короче срок, ниже выкуп —\nсложнее договориться с клубом.")
	var tag := str(offer["tag"])
	var expiry := int(offer["expires"])
	dialog.confirmed.connect(func():
		if not _busy(ui):
			Pro.negotiate_terms(ui.career,tag,int(daily.value),int(bonus.value),int(duration.value),int(buyout.value),expiry)
			_save_refresh(ui)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	ui.add_child(dialog)
	dialog.popup_centered(Vector2i(560,380))

static func _dialog_note(ui,parent: Control,message: String,strong: bool = false) -> void:
	var label: Label = ui._label(message,13,Design.WHITE if strong else Design.MUTED,strong)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(label)
