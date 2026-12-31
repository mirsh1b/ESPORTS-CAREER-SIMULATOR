extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")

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

const Desk=preload("res://scripts/contracts_desk/visual.gd")
const K=preload("res://scripts/contracts_kit.gd")

static func tabs(ui,parent: Control,selected: String,cb: Callable) -> HFlowContainer:
	var bar:=K.flow(parent,4)
	bar.name="CyberCareerTabs"
	var captions:=["Договоры","Миксы","Прогресс","Достижения","История","Музей"]
	for i in range(TABS.size()):
		var key:=str(TABS[i])
		var b:=K.tab(ui,bar,str(captions[i]),cb.bind(key),key==selected)
		b.name="CareerTab"+key
		K.glyph(b,["paper","team","stats","cup","clock","crown"][i])
		b.set_meta("career_tab",key)
	return bar

static func frame(body: Control) -> Control:
	return body.get_parent().get_parent() as Control

static func honors_panel(ui,parent: Control) -> void:
	var honors:=Desk.sheet(parent)
	honors.name="CareerHonorsGroup"
	var bar:=Desk.heading(honors,"Титулы и личные награды","cup",Desk.Gold)
	K.button(ui,bar,"Все награды  ›",Callable(ui,"_show_page").bind("AWARDS"),true)
	var own := Awards.honors(ui.career,"you")
	var metrics := GridContainer.new()
	metrics.columns = 2 if Design.width(ui)<740.0 else 4
	metrics.add_theme_constant_override("h_separation",10)
	honors.add_child(metrics)
	K.figure(ui,metrics,"MVP",str(own.get("mvps",0)),Design.GOLD)
	K.figure(ui,metrics,"Титулы",str(own.get("titles",0)),Design.CYAN)
	K.figure(ui,metrics,"Топ-20",str(own.get("top20",0)),Design.PINK)
	K.figure(ui,metrics,"Игрок года",str(own.get("number_one",0)),Design.VIOLET)
	AwardsUI.profile(ui,honors,"you")

static func museum_panel(ui,parent: Control) -> void:
	var museum:=Desk.sheet(parent)
	museum.name="CareerMuseumGroup"
	Desk.heading(museum,"Памятные события","crown",Desk.Gold)
	_museum(ui,museum)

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
	if str(entry.get("recommended_name","")).is_empty():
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

# Scouting eligibility can explain its public requirement without publishing
# the player's underlying OVR, its exact gap or a reconstructable meter.
static func _skill_gate(parent: Control,report: Dictionary) -> void:
	var required := float(report["required_skill"])
	var passed := float(report["actual_skill"])>=required
	var tint := Design.GREEN if passed else Design.GOLD
	var tile := Visuals.tile(parent,"Игровой уровень","Достаточно" if passed else "Нужно расти",tint,124.0)
	tile.name="ScoutSkillGate"
	Visuals.label(tile,"Порог: %.1f OVR"%required,12,Design.MUTED)

static func scout_grid(ui,parent: Control,reports: Array) -> void:
	# Just the bounded notebook index. No population, match or offer scan.
	var notes: Variant=ui.career.get("pro_career",{}).get("club_scout_notes_v1",{})
	var count: int=notes.size() if notes is Dictionary else 0
	var cases: Button=ui._button("Вакансии клубов и мои отчёты · %d"%count if count>0 else "Вакансии клубов и условия отбора",func():
		load("res://scripts/club_scout_case.gd").open(ui),false)
	cases.name="CareerScoutCases"
	cases.disabled=_busy(ui) or ui.faceit_workspace
	cases.tooltip_text="Открытые позиции по ролям и тирам, личные оценки, результаты просмотров и советы скаутов"
	cases.custom_minimum_size.y=36
	cases.clip_text=true
	parent.add_child(cases)
	var wide:=Design.width(ui)>=1260
	var layout:=Design.row(parent,wide,10)
	var picker:=K.flow(layout) if not wide else null
	var cards: Array[Control]=[]
	var tabs: Array[Button]=[]
	var active:=clampi(int(ui.get_meta("scout_tier",0)),0,2)
	for i in range(3):
		var tier:="T%d"%(3-i)
		scouting(ui,layout,tier,reports[i])
		if wide: continue
		var panel:=layout.get_child(-1) as Control
		panel.visible=i==active
		cards.append(panel)
		var select:=func():
			ui.set_meta("scout_tier",i)
			for j in cards.size():
				cards[j].visible=i==j
				K.tab_color(tabs[j],i==j)
		var b:=K.tab(ui,picker,tier+("   ·   Допуск" if reports[i].eligible else "   ·   Требования"),select,i==active)
		b.name="ScoutTier"+tier
		tabs.append(b)

static func scouting(ui,parent: Control,tier: String,report: Dictionary) -> void:
	var eligible := bool(report["eligible"])
	var score := float(report["score"])
	var minimum := float(report["minimum"])
	var idx:=["T3","T2","T1"].find(tier)
	var tint: Color=[K.SKY,Design.VIOLET,K.GOLD][idx]
	var card:=K.block(parent,tint,10)
	K.heading(ui,card,tier+"   ·   "+["Клубный этап","Сильные составы","Высший дивизион"][idx],"shield",tint)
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
		_skill_gate(gates,report)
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
	toggle.pressed.connect(func(): toggle.text="Скрыть факторы" if details.visible else "Показать факторы")
	toggle.name="ScoutToggle_"+tier
	card.add_child(toggle)
	card.add_child(details)
	var names := {"ELO":"Elo","FORM":"Форма","CONSISTENCY":"Стабильность","ROLE":"Роль","POTENTIAL":"Потенциал","CHARACTER":"Характер","TOURNAMENTS":"Турниры","EXPERIENCE":"Опыт","RESPECT":"Уважение"}
	for key in report["factors"]:
		Design.meter(ui,details,str(names.get(key,key)),float(report["factors"][key]),Design.CYAN)

static func contract(ui, parent: Control, deal: Dictionary, s: Dictionary, day: int) -> void:
	var tag:=str(deal["tag"])
	Desk.letterhead(parent,Art.logo(tag),"Действующий договор",ClubNames.club_display_name(tag),"%s  ·  %s"%[str(deal.get("tier","")),"Запас" if int(s["bench_since"])>0 else "Основа"])
	Desk.figures(parent,[["Зарплата в неделю",K.cash(int(deal.daily)*7),Desk.Text],["За победу",K.cash(int(deal.get("win_bonus",0))),Desk.Good],["Сумма выкупа",K.cash(int(deal.buyout)),Desk.Gold]],3 if Design.width(ui)>=780 else 2)
	var end_day:=int(deal["end"])
	var start_day:=int(deal.get("start",0))
	const Calendar=preload("res://scripts/career_calendar.gd")
	var period:=Calendar.date_text(end_day)
	if start_day>0 and start_day<=end_day:period=Calendar.date_text(start_day)+" — "+period
	Desk.field(parent,"Срок договора",period+"  ·  %d дн. до конца"%maxi(0,end_day-day))
	if int(deal.get("agent_fee",0))>0:
		Desk.field(parent,"Комиссия агента","%s  ·  %d%%"%[str(deal.get("agent_name","")),int(deal["agent_fee"])],Desk.Gold)
		Desk.field(parent,"На руки в неделю, ≈",K.cash(floori(float(deal["daily"])*7.0*(1.0-float(deal["agent_fee"])/100.0))),Desk.Good)
	referral(ui,parent,deal)
	Desk.rule(parent)
	Desk.meter(ui,parent,"Доверие",float(s["confidence"]),Desk.Ice)
	Desk.meter(ui,parent,"Отношения",float(s["coach_relation"]),Desk.Good)
	if s["loan"].is_empty() and day<int(deal["end"]):
		var release_button: Button=ui._button("Выкупить контракт",func(): _release_dialog(ui,deal),false)
		release_button.name="AgentSelfBuyout"
		release_button.disabled=_busy(ui) or int(s["balance"])<int(deal["buyout"])
		release_button.size_flags_horizontal=Control.SIZE_SHRINK_END
		if int(s["balance"])<int(deal["buyout"]):release_button.tooltip_text="Сумма выкупа больше баланса."
		parent.add_child(release_button)
		Desk.action(release_button,false,true)

static func _value(ui,parent: Control,title: String,value: String,tint: Color = Design.WHITE) -> void:
	var row := Design.row(parent,true,5)
	var heading: Label = ui._label(title,15,K.DIM,false)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(heading)
	var number: Label = ui._label(value,15,tint,true)
	# Long terms must share the row width with the caption. A wrapping
	# label with SIZE_FILL alone can be reduced to a single character.
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	number.size_flags_stretch_ratio=1.3
	number.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)

static func offer(ui, parent: Control, offer_data: Dictionary, s: Dictionary) -> void:
	var tag := str(offer_data["tag"])
	var card:=parent
	Desk.letterhead(card,Art.logo(tag),"Предложение договора",ClubNames.club_display_name(tag),str(offer_data["tier"]))
	referral(ui,card,offer_data)
	Desk.rule(card)
	var weekly:=int(offer_data.daily)*7
	Desk.figures(card,[["Зарплата в неделю",K.cash(weekly),Desk.Text],["За победу",K.cash(int(offer_data.get("win_bonus",0))),Desk.Good],["Срок","%d дн."%int(offer_data.duration),Desk.Ice]],3 if Design.width(ui)>=780 else 2)
	if not s.contract.is_empty():
		var delta:=weekly-int(s.contract.daily)*7
		Desk.field(card,"К текущей ставке за неделю",("+" if delta>0 else "")+K.cash(delta),K.TEAL if delta>=0 else K.ROSE)
		Desk.field(card,"За переход платит новый клуб",K.cash(Dynamic.transfer_fee(ui.career)),K.SKY)
	Desk.field(card,"Выкуп по новому договору",K.cash(int(offer_data.get("buyout",0))),K.GOLD)
	Desk.field(card,"Раунды переговоров","%d / 3"%int(offer_data.get("rounds",0)))
	var actions:=K.flow(card,8)
	var last := str(offer_data.get("negotiation_result",""))
	if not last.is_empty():
		var feedback: Label = ui._label("Контрпредложение принято" if last=="ACCEPTED" else "Отказ · прежние условия сохранены",12,Design.GREEN if last=="ACCEPTED" else Design.GOLD,true)
		card.add_child(feedback)
	var fee := maxi(int(offer_data.get("agent_fee",0)),int(Agents.active(ui.career).get("fee",0)))
	if fee>0: Desk.field(card,"Комиссия при подписании","%d%%"%fee,Design.GOLD)
	if int(offer_data.get("rounds",0))<3:
		var negotiate: Button = ui._button("ПЕРЕГОВОРЫ",func(): _negotiation_dialog(ui,offer_data),false)
		negotiate.name = "AgentNegotiate_"+tag
		negotiate.disabled = _busy(ui)
		actions.add_child(negotiate)
		Desk.action(negotiate)
	var unavailable:=""
	if int(offer_data.get("expires",0))<=int(ui.career["day"]): unavailable="Срок предложения истёк."
	elif Pro._official_pending(ui.career): unavailable="Сначала заверши официальный матч."
	elif not s["loan"].is_empty(): unavailable="Сначала нужно завершить аренду."
	elif str(s["contract"].get("tag",""))==tag: unavailable="Для этого клуба доступно только продление своего договора."
	elif not Market.affordable(ui.career,tag,int(offer_data["daily"]),Dynamic.transfer_fee(ui.career),int(offer_data.get("win_bonus",0))):
		unavailable="У клуба не хватает бюджета на договор и переход."
	if unavailable.is_empty():
		ui._career_button(actions,"ПРИНЯТЬ","sign",tag,true)
		Desk.action(actions.get_child(-1) as Button,true)
	else: ui._career_line(card,unavailable)

static func result_row(ui,parent: Control,entry: Dictionary,index: int=0) -> void:
	var row:=preload("res://scripts/contracts_lineup.gd").table_row(parent,index)
	var won:=bool(entry.get("won",false))
	var day:=int(entry.get("day",0))
	var tint:=K.TEAL if won else K.ROSE
	K.cell(ui,row,preload("res://scripts/career_dates.gd").date_text(day) if day>0 else "—",105,K.DIM)
	K.cell(ui,row,"Победа" if won else "Поражение",104,tint,true)
	row.add_child(Art.view(Art.logo(str(entry.get("tag",""))),Vector2(23,23)))
	K.cell(ui,row,"%s — %s"%[ClubNames.club_display_name(str(entry.get("tag","—"))),ClubNames.club_display_name(str(entry.get("opponent","—")))],-1,K.INK,true)
	K.cell(ui,row,str(entry.get("score","—")),75,tint,true,HORIZONTAL_ALIGNMENT_CENTER,16)
	K.cell(ui,row,str(entry.get("map","—")),105,K.DIM)
	if Design.width(ui)>810: K.cell(ui,row,"Просмотр" if entry.get("trial",false) else "Офиц. матч",110,K.DIM)
	K.cell(ui,row,("%.2f"%float(entry.rating)).replace(".",",") if entry.has("rating") else "—",59,K.SKY,true,HORIZONTAL_ALIGNMENT_RIGHT)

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
	summary.add_child(ui._label("Доход за карьеру   "+K.cash(Memories.income(ui.career)),16,K.TEAL,true))
	var progress: ProgressBar = ui._progress(100.0*float(unlocked)/float(Memories.MILESTONES.size()),Design.GOLD)
	parent.add_child(progress)
	var grid := GridContainer.new()
	grid.name = "MuseumMilestones"
	grid.columns = 3 if Design.width(ui)>=950.0 else (2 if Design.width(ui)>=650.0 else 1)
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	parent.add_child(grid)
	for key in Memories.MILESTONES:
		var entry := Memories.dictionary(entries.get(key))
		var earned := not entry.is_empty()
		var tile := PanelContainer.new()
		tile.name = "Museum_"+key
		tile.custom_minimum_size.y=125
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := Design.BaseUI.surface(Color("#28271f") if earned else Design.ALT,Design.GOLD.darkened(0.35) if earned else Design.LINE,6)
		style.content_margin_left = 18
		style.content_margin_right = 9
		style.content_margin_top = 13
		style.content_margin_bottom = 13
		style.border_width_left = 3
		tile.add_theme_stylebox_override("panel",style)
		grid.add_child(tile)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation",10)
		box.alignment=BoxContainer.ALIGNMENT_CENTER
		tile.add_child(box)
		var icons:={"FIRST_CONTRACT":"paper","FIRST_TROPHY":"cup","FIRST_PRO_WIN":"shield","WORLD_TOP20":"stats","MILLION":"market","MAJOR":"crown"}
		K.heading(ui,box,str(labels[key]),str(icons.get(key,"cup")),K.GOLD if earned else K.DIM)
		var detail := "Не открыто"
		if earned:
			var day := int(entry.get("day",0))
			detail = preload("res://scripts/career_dates.gd").date_text(day) if day>0 else "Дата неизвестна"
			if not str(entry.get("detail","")).is_empty(): detail += " · "+str(entry["detail"])
		elif key=="MAJOR":
			detail = "Требуется турнир Major"
		var description: Label = ui._label(detail,15,K.GOLD if earned else K.DIM,false)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(description)
	var note: Label = ui._label("Только реальные результаты. В старых сохранениях дата может быть неизвестна.",12,Design.MUTED,false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(note)
	var best: Dictionary = m["best"]
	K.heading(ui,parent,"Лучший матч","stats",K.GOLD)
	if best.is_empty():
		parent.add_child(ui._label("Пока нет завершённых матчей.",13,Design.MUTED,false))
		return
	var record := GridContainer.new()
	record.name = "MuseumBestMatch"
	record.columns = 3 if Design.width(ui)>=650.0 else 1
	record.add_theme_constant_override("h_separation",6)
	parent.add_child(record)
	K.figure(ui,record,"Рейтинг","%.2f"%float(best.get("rating",0.0)),Design.GOLD)
	K.figure(ui,record,"Счёт",str(best.get("score","—")),Design.CYAN)
	K.figure(ui,record,"K/D","%d / %d"%[int(best["kills"]),int(best.get("deaths",0))] if int(best.get("kills",-1))>=0 else "—",Design.WHITE)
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
	var card:=Desk.sheet(parent)
	card.name="CareerAgentPanel"
	Desk.heading(card,"Агент и комиссия","paper",Desk.Ice)
	Desk.rule(card)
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
	var choices:=GridContainer.new()
	choices.columns=3 if Design.width(ui)>=1060 else (2 if Design.width(ui)>=720 else 1)
	choices.add_theme_constant_override("h_separation",16)
	choices.add_theme_constant_override("v_separation",16)
	card.add_child(choices)
	for id in Agents.CATALOG:
		if id==str(a["id"]): continue
		var agent_id := str(id)
		var entry: Dictionary = Agents.CATALOG[id]
		var line:=K.block(choices,K.SKY,22,K.DEEP)
		line.add_theme_constant_override("separation",18)
		var identity:=HBoxContainer.new()
		identity.add_theme_constant_override("separation",16)
		line.add_child(identity)
		var badge:=PanelContainer.new()
		badge.custom_minimum_size=Vector2(62,62)
		badge.add_theme_stylebox_override("panel",Desk.skin(Color("#203953"),Desk.Edge,8,31))
		identity.add_child(badge)
		var words:=str(entry.name).split(" ",false)
		var initials:=Desk.label(badge,words[0].left(1)+words[-1].left(1),21,Desk.Ice,true)
		initials.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		Desk.label(identity,str(entry.name),23,Desk.Text,true,true)
		Desk.rule(line)
		Desk.figures(line,[["Комиссия","%d%%"%int(entry.fee),Desk.Text],["Бонус к торгу","+%d%%"%roundi(float(entry.leverage)*100),Desk.Good]],2)
		var hire: Button = ui._button("Нанять",func():
			if not _busy(ui) and Pro.hire_agent(ui.career,agent_id): _save_refresh(ui),false)
		hire.name = "CareerAgentHire_"+agent_id
		Desk.action(hire,true)
		hire.custom_minimum_size=Vector2(130,54)
		hire.add_theme_font_size_override("font_size",18)
		hire.size_flags_horizontal=Control.SIZE_FILL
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
	DecisionUI.ask(dialog,"HLTV   /   КОНТРАКТ",DecisionUI.ROSE,"Расторгнуть",504)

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
	dialog.wrap_controls = true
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
	DecisionUI.form(dialog,content,"HLTV   /   ПЕРЕГОВОРЫ",DecisionUI.BLUE,565)

static func _dialog_note(ui,parent: Control,message: String,strong: bool = false) -> void:
	var label: Label = ui._label(message,13,Design.WHITE if strong else Design.MUTED,strong)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(label)
