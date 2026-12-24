extends VBoxContainer

## The browser still owns time, the page scroller and action boundaries.
## Keep route keys used by mail, tournament links and profile Back. Only
## materialize the selected tab instead of six hidden section trees.
const K=preload("res://scripts/contracts_kit.gd")
const D=preload("res://scripts/cyber_design.gd")
const Five=preload("res://scripts/contracts_lineup.gd")
const Hub=preload("res://scripts/amateur_workspace.gd")
const Inbox=preload("res://scripts/contracts_inbox.gd")
const C=preload("res://scripts/cyber_career_ui.gd")
const P=preload("res://scripts/pro_career.gd")
const Links=preload("res://scripts/link_faceit_connections.gd")
const Names=preload("res://scripts/game_data.gd")
const Dates=preload("res://scripts/career_calendar.gd")
const Market=preload("res://scripts/club_market.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const VIEWS:=["Контракт и форма","Предложения","Скаутинг","Цели","Агент и переход","Состав и штаб"]
const HISTORY:=["Результаты","События","Трансферы"]
var ui
var current: String
var bar: HFlowContainer
var body: VBoxContainer
var amateur: Hub
var inbox: Inbox
var official: Button
var why: Label
var revision: int
var history_index: int

func setup(host) -> void:
	ui=host
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",6)
	current=str(ui.get_meta("cyber_career_tab","DYNAMICS"))
	if not current in C.TABS: current="DYNAMICS"
	var header:=D.row(self,D.width(ui)>=1260,14)
	var label:=D.Portal.heading(header,"Контракты",true)
	label.custom_minimum_size.y=44
	label.add_theme_font_size_override("font_size",27)
	bar=C.tabs(ui,header,current,_select)
	bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	body=D.column(self)
	body.add_theme_constant_override("separation",6)
	_render()

func _select(key: String) -> void:
	if not is_inside_tree() or not key in C.TABS: return
	var changed:=key!=current
	current=key
	ui.set_meta("cyber_career_tab",key)
	for b in bar.get_children():
		if b is Button: K.tab_color(b,str(b.get_meta("career_tab",""))==key)
	if changed: _render()
	K.top(ui)

func _view(index: int) -> void:
	ui.set_meta("CareerDynamicsViews",index)
	if current!="DYNAMICS":
		_select("DYNAMICS")
		return
	_render()
	K.top(ui)

func _open_amateur(section: String) -> void:
	ui.set_meta("contracts_amateur_section",section)
	_select("AMATEUR")

func _view_index() -> int:
	return clampi(int(ui.get_meta("CareerDynamicsViews",0)),0,VIEWS.size()-1)

func _render() -> void:
	K.clear(body)
	amateur=null
	inbox=null
	official=null
	why=null
	var c: Dictionary=ui.career
	var s:=P.state(c)
	# Completing a successful trial may create the corresponding dated
	# contract and sync mail. Preserve that boundary even on another tab.
	var offers:=P.offers(c)
	_identity(s,offers)
	_link_requirement(c,offers)
	match current:
		"DYNAMICS": _contracts(s,offers)
		"AMATEUR":
			amateur=Hub.new()
			body.add_child(amateur)
			amateur.setup(ui)
		"PROGRESS":
			var progress:=D.column(body)
			progress.name="CareerProgressGroup"
			ui._career_progress(progress)
			K.button(ui,progress,"Проверить требования клубов  ›",_view.bind(2))
		"HONORS": C.honors_panel(ui,body)
		"HISTORY": _history(s)
		"MUSEUM": C.museum_panel(ui,body)
	revision=_revision()

func _identity(s: Dictionary,offers: Array) -> void:
	var c: Dictionary=ui.career
	var deal: Dictionary=s.contract
	var trial: Dictionary=s.trial
	var pro:=not deal.is_empty()
	var active_trial:=not trial.is_empty() and not bool(trial.get("offer",false))
	var tag:=str(deal.get("tag",trial.get("tag","")))
	var identity:=D.Portal.hero_body(body,["INFERNO","ANUBIS","NUKE","MIRAGE","ANCIENT","DUST2"][C.TABS.find(current)],12)
	identity.name="ContractIdentity"
	var bar:=D.row(identity,D.width(ui)>=820,14)
	var badge:=D.row(bar,true,12)
	badge.size_flags_stretch_ratio=1.6
	if not tag.is_empty():
		badge.add_child(C.Art.view(C.Art.logo(tag),Vector2(48,48)))
	else:
		var avatar:=D.Portal.Kit.icon(badge,"shield",0,0,39,K.SKY)
		avatar.custom_minimum_size=Vector2(39,39)
		avatar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var info:=D.column(badge)
	info.add_theme_constant_override("separation",1)
	var status:="Свободный агент"
	if pro: status=Names.club_display_name(tag)+"   ·   "+str(deal.get("tier",""))+("   ·   Запас" if int(s.bench_since)>0 else "   ·   Основа")
	elif active_trial: status="Просмотр   ·   "+Names.club_display_name(tag)
	elif P.AmateurRoster.active(c): status="Микс   ·   "+str(s.amateur.get("name",""))
	K.cell(ui,info,str(c.get("player_name","Игрок")),-1,K.INK,true,HORIZONTAL_ALIGNMENT_LEFT,21)
	K.cell(ui,info,status,-1,K.TEAL if pro else K.SKY,true,HORIZONTAL_ALIGNMENT_LEFT,15)
	if not load("res://scripts/team_scrims.gd").key(ui.career).is_empty():
		K.button(ui,bar,"Праки  ›",Callable(ui,"_open_career_page").bind("SCRIMS"))
	var stats:=D.row(bar,true,20)
	stats.size_flags_stretch_ratio=2.5
	var entries:=[["Дата",Dates.date_text(int(c.day)),K.INK],["Баланс",K.cash(int(s.balance)),K.TEAL]]
	if pro: entries.append(["До конца договора","%d дн."%maxi(0,int(deal.end)-int(c.day)),K.GOLD])
	else: entries.append(["Предложения",str(offers.size()+s.invitations.size()),K.GOLD])
	for item in entries:
		var col:=D.column(stats)
		col.add_theme_constant_override("separation",1)
		K.cell(ui,col,item[0],-1,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT,14)
		K.cell(ui,col,item[1],-1,item[2],true,HORIZONTAL_ALIGNMENT_RIGHT,17)

func _link_requirement(c: Dictionary,offers: Array) -> void:
	var member:=Links.pro_member(c,"you")
	if not member and offers.is_empty(): return
	if P.profile_link_ready(c): return
	var row:=K.block(body,K.GOLD,6)
	row.name="ProFaceitLinkRequirement"
	var group: Variant=c.get("team_promotion",{})
	var pending: Variant=group.get("offer",{}) if group is Dictionary else {}
	var team: Variant=pending.get("team",{}) if pending is Dictionary else {}
	var accepted: bool=pending is Dictionary and pending.get("status","")=="ACCEPTED" and team is Dictionary and str(team.get("key",""))=="player"
	var message:="Для подписания создай профиль LINK и привяжи свой FACEIT. Публиковать связь не обязательно."
	if member: message="Восстанови привязку FACEIT к LINK для официальных матчей и продления."
	if accepted: message="Переход команды уже принят. Восстанови привязку FACEIT к LINK для оформления."
	var align:=D.row(row,D.width(ui)>=620,8)
	K.line(ui,align,message,K.GOLD,14,true,true)
	K.button(ui,align,"Привязать FACEIT",Callable(ui,"_open_pro_link_setup"),true)

func _contracts(s: Dictionary,offers: Array) -> void:
	var trial: Dictionary=s["trial"]
	var deal: Dictionary=s["contract"]
	var count: int=offers.size()+s["invitations"].size()+int(not trial.is_empty() and not bool(trial.get("offer",false)))
	var index:=_view_index()
	if index==5 and deal.is_empty():
		index=0
		ui.set_meta("CareerDynamicsViews",0)
	var nav:=K.flow(body,6)
	nav.name="CareerDynamicsViewsTabs"
	for i in range(VIEWS.size()):
		if i==5 and deal.is_empty(): continue
		var title:=str(VIEWS[i])+("   ·   "+str(count) if i==1 else "")
		var b:=K.tab(ui,nav,title,_view.bind(i),i==index)
		b.name="CareerDynamicsViewsTab"+str(i)
		b.custom_minimum_size.y=36
		K.glyph(b,["paper","note","search","stats","market","coach"][i])
	var detail:=D.column(body)
	match index:
		0: _overview(detail,s,count)
		1:
			var pane:=D.column(detail)
			pane.name="CareerTransfersGroup"
			inbox=Inbox.new()
			pane.add_child(inbox)
			inbox.setup(ui,_view.bind(4))
		2: _scouts(detail)
		3: ui._career_goals(detail)
		4:
			var both:=D.row(detail,D.width(ui)>=960)
			var agency:=D.column(both)
			C.agent_panel(ui,agency)
			if not deal.is_empty() or not C.Dynamic.state(ui.career)["request"].is_empty():
				ui._career_transfer(D.column(both))
		5: _club(detail,s,deal)

func _overview(detail: Control,s: Dictionary,count: int) -> void:
	var c: Dictionary=ui.career
	var deal: Dictionary=s["contract"]
	var wide:=D.width(ui)>=850
	var group:=D.row(detail,wide,12)
	group.name="CareerDynamicsGroup"
	var club:=K.block(group,K.SKY,12)
	club.add_theme_constant_override("separation",10)
	club.name="CyberContract"
	if deal.is_empty():
		var own_team:=P.AmateurRoster.active(c)
		var trial: Dictionary=s["trial"]
		K.heading(ui,club,"Путь в клуб","shield")
		var stats:="%d ELO    ·    %d матчей на основном FACEIT"%[int(Accounts.primary(c,"elo",0)),int(Accounts.primary(c,"matches",0))] if Accounts.has_account(c) else "Пока нет аккаунта FACEIT"
		K.line(ui,club,stats,K.SKY,14,true,true)
		if not trial.is_empty() and not bool(trial.get("offer",false)):
			K.line(ui,club,"Просмотр в %s   ·   %d из 3 карт   ·   до %s"%[Names.club_display_name(str(trial["tag"])),int(trial.get("games",0)),Dates.date_text(int(trial["expires"]))],K.GOLD,14,true,true)
		if count>0: K.button(ui,club,"Открыть предложения  ·  %d"%count,_all_offers,true)
		K.line(ui,club,"В составе «%s»"%str(s["amateur"].get("name","")) if own_team else "Собери команду из друзей FACEIT или найди микс, которому не хватает пятого.",K.DIM,14,false,true)
		var actions:=K.flow(club)
		K.button(ui,actions,"Моя пятёрка" if own_team else "Собрать команду",_open_amateur.bind("TEAM"),true)
		if own_team: K.button(ui,actions,"Кубок",_open_amateur.bind("CUP"))
		else: K.button(ui,actions,"Подать заявку",_open_amateur.bind("MIX"))
		K.button(ui,actions,"Условия клубов",_view.bind(2))
	else:
		var tag:=str(deal["tag"])
		var day:=int(c["day"])
		var benched:=int(s["bench_since"])>0
		var nav:=K.flow(club)
		K.button(ui,nav,"Клуб",Callable(ui,"_open_club_page").bind(tag))
		K.button(ui,nav,"Мой состав",Callable(ui,"_show_page").bind("ROSTER"))
		K.button(ui,nav,"Состав и штаб",_view.bind(5))
		if benched:
			K.button(ui,nav,"Тренировки",Callable(ui,"_show_page").bind("TRAINING"),true)
			K.line(ui,club,"Запас. Верни 55 доверия тренировками или результатами FACEIT. Через 14 дней без восстановления клуб может расторгнуть договор.",K.GOLD,14,false,true)
		else:
			K.button(ui,nav,"Турниры",Callable(ui,"_show_page").bind("TOURNAMENTS"))
			ui._career_button(nav,"PLAY OFFICIAL TEAM MAP","official","",true)
			official=nav.get_child(-1) as Button
			why=K.line(ui,club,"",K.GOLD,14,false,true)
			_update_action()
		if not s["loan"].is_empty():
			K.line(ui,club,"В аренде из %s до %s"%[Names.club_display_name(str(s["loan"]["parent"]["tag"])),Dates.date_text(int(s["loan"]["end"]))],K.SKY,14,true,true)
		elif day<int(deal["end"]) and int(deal["end"])-day<=14:
			if int(s["confidence"])<55: K.line(ui,club,"Для продления нужно 55 доверия.",K.GOLD,14,false,true)
			else: ui._career_button(club,"RENEW CONTRACT","renew")
		C.contract(ui,club,deal,s,day)
	ui._career_condition(D.column(group))
	if deal.is_empty():
		# Use the same primary account as the contract summary, even on an alt.
		if Accounts.has_account(c):
			var profile:={"history":Accounts.primary(c,"faceit_history",[])}
			var recent:=preload("res://scripts/faceit_recent_stats.gd").stats(profile)
			if int(recent["count"])>0:
				var form:=K.block(detail,K.SKY,12)
				K.line(ui,form,"Основной FACEIT  ·  последние %d матчей"%int(recent["count"]),K.INK,17,true)
				preload("res://scripts/faceit_profile_insights.gd").map_cards(form,profile,true)
		var development: Variant=c.get("development")
		if development is Dictionary and development.get("attributes") is Dictionary and development.get("maps") is Dictionary:
			const Attr=preload("res://scripts/player_attributes.gd")
			if development.attributes.has_all(Attr.MECHANICS+Attr.MENTAL) and development.maps.has_all(Attr.MAPS):
				var skills:=D.column(detail)
				skills.visible=bool(ui.get_meta("career_skills_open",false))
				var expand:=K.button(ui,detail,"Скрыть навыки" if skills.visible else "Навыки и карты",func(): skills.visible=not skills.visible)
				expand.name="ContractSkills"
				detail.move_child(expand,skills.get_index())
				expand.pressed.connect(func():
					expand.text="Скрыть навыки" if skills.visible else "Навыки и карты"
					ui.set_meta("career_skills_open",skills.visible))
				preload("res://scripts/aim_skills_board.gd").skill_groups(ui,skills,development,true,true)

func _all_offers() -> void:
	ui.set_meta("career_offer_filter","ALL")
	_view(1)

func _club(detail: Control,s: Dictionary,deal: Dictionary) -> void:
	var c: Dictionary=ui.career
	var tag:=str(deal["tag"])
	var parent:=K.block(detail,K.SKY)
	var head:=D.row(parent,D.width(ui)>=735)
	K.line(ui,head,Names.club_display_name(tag)+"   ·   основная пятёрка",K.INK,16,true,true)
	K.button(ui,head,"Клуб и расписание",Callable(ui,"_open_club_page").bind(tag))
	if Names.scene_club(tag,c).is_empty():
		K.line(ui,parent,"Этот клуб остался в старом контракте. Действующий состав недоступен.",K.DIM,14,false,true)
		return
	# This table uses identities and assigned roles only. Planning mode
	# keeps the coach's selection but skips deep copies of NPC histories.
	var lookup:=Market.lineup_context(c,true)
	var starters:=Market.lineup(c,tag,int(s["bench_since"])==0,Callable(),lookup,true)
	preload("res://scripts/club_staff_ui.gd").bar(parent,tag)
	if D.width(ui)>=1720:
		Five.cards(ui,parent,starters,true,false)
	else:
		Five.build(ui,parent,starters,D.width(ui)-42,Callable(),Callable(),true)
	var data: Dictionary=lookup["clubs"].get(tag,{})
	var totals:=D.row(parent,true,8)
	K.figure(ui,totals,"Бюджет клуба",K.cash(int(data.get("cash",0))),K.TEAL)
	K.figure(ui,totals,"Зарплаты за день",K.cash(Market.wage_bill(c,tag)),K.GOLD)
	K.figure(ui,totals,"Отношения с тренером","%d%%"%int(s.coach_relation),K.SKY)
	# Present the actual club roster, not the selector's private score or
	# the order of its shortlist. Being on the same role is not a forecast.
	var role:=Five.Role.preferred(c)
	var peers:=[]
	for player in data.get("roster",[]):
		var id:=str(player.get("id",""))
		if id!="you" and not id.is_empty() and player.get("role","")==role:
			peers.append(str(Accounts.owner(c,id).get("name","Игрок клуба")))
	peers.sort()
	if not peers.is_empty(): K.line(ui,parent,"Твоя роль в клубе: %s   ·   %s"%[Five.Role.title(role,true),", ".join(peers)],K.DIM,14,false,true)
	var actions:=K.flow(parent)
	if int(s["last_coach_day"])!=int(c["day"]):
		ui._career_button(actions,"DISCUSS DEVELOPMENT WITH COACH","coach_support")
		ui._career_button(actions,"CHALLENGE COACH DECISION","coach_conflict")
	else: K.line(ui,parent,"Сегодня ты уже говорил с тренером.",K.DIM)
	if int(s["bench_since"])>0 and s["loan"].is_empty():
		var options:=P.loan_options(c)
		if not options.is_empty():
			K.line(ui,parent,"Запросить аренду",K.SKY,14,true)
			var choices:=K.flow(parent)
			for destination in options:
				ui._career_button(choices,Names.club_display_name(str(destination)),"loan",str(destination))
		else: K.line(ui,parent,"Сейчас нет доступных вариантов аренды.",K.DIM,14,false,true)

func _scouts(parent: Control) -> void:
	var box:=D.column(parent)
	box.name="CyberScouts"
	var reports:=[]
	for tier in range(3): reports.append(P.assessment(ui.career,tier))
	C.scout_grid(ui,box,reports)

func _history(s: Dictionary) -> void:
	history_index=clampi(int(ui.get_meta("career_history_view",0)),0,2)
	var collection: Array=s[["history","events","transfer_history"][history_index]]
	var pane:=D.column(body)
	pane.name="CareerHistoryGroup"
	var history_nav:=K.flow(pane)
	for index in range(HISTORY.size()):
		var log: Array=s[["history","events","transfer_history"][index]]
		var tab:=K.tab(ui,history_nav,"%s   ·   %d"%[HISTORY[index],log.size()],_pick_history.bind(index,0),index==history_index)
		tab.name="CareerHistoryTab%d"%index
		K.glyph(tab,["stats","clock","market"][index])
	var rows:=K.block(pane)
	rows.name=["CareerResultsGroup","CareerTimelineGroup","CareerTransferHistoryGroup"][history_index]
	var chunk:=K.page_size(ui,D.width(ui)<670)
	var pages:=maxi(1,ceili(float(collection.size())/chunk))
	var page:=clampi(int(ui.get_meta("career_log_page_"+str(history_index),0)),0,pages-1)
	var controls:=D.row(rows,true)
	var titles:=["Официальные карты и просмотры","Лента карьеры","Завершённые трансферы"]
	K.line(ui,controls,"%s   ·   %d"%[titles[history_index],collection.size()],K.SKY,15,true,true)
	if pages>1: K.pager(ui,controls,page,pages,_history_page)
	if collection.is_empty():
		K.line(ui,rows,["Здесь появятся карты просмотров и официальных встреч.","Здесь сохраняются события карьеры.","После перехода здесь появятся оба клуба и сумма сделки."][history_index],K.DIM,15,false,true)
	for i in range(page*chunk,mini(collection.size(),(page+1)*chunk)):
		var entry: Variant=collection[i]
		if history_index==1:
			K.line(ui,Five.table_row(rows,i),K.UI.event_text(str(entry),ui.ui_language),K.INK,14,false,true)
		elif entry is Dictionary:
			if history_index==0: C.result_row(ui,rows,entry,i)
			else:
				var item:=Five.table_row(rows,i)
				var day:=int(entry.get("day",0))
				K.cell(ui,item,Dates.date_text(day) if day>0 else "—",94,K.DIM)
				K.line(ui,item,"%s   →   %s"%[Names.club_display_name(str(entry.get("from","—"))),Names.club_display_name(str(entry.get("to","—")))],K.INK,14,true,true)
				K.cell(ui,item,K.cash(int(entry.get("fee",0))),125,K.TEAL,true,HORIZONTAL_ALIGNMENT_RIGHT)

func _pick_history(index: int,page: int) -> void:
	ui.set_meta("career_history_view",index)
	ui.set_meta("career_log_page_"+str(index),page)
	_render()
	K.top(ui)

func _history_page(page: int) -> void:
	_pick_history(history_index,page)

static func _safe_map(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

func _revision() -> int:
	# Bounded facts only, never hash the career, a full timeline, the NPC
	# directory, or even a complete tournament archive on a clock refresh.
	var c: Dictionary=ui.career
	var s: Dictionary=c.get("pro_career",{})
	var event:=_safe_map(_safe_map(s.get("amateur_circuit")).get("event"))
	var club: Dictionary=s.get("amateur",{})
	var promotion:=_safe_map(_safe_map(c.get("team_promotion")).get("offer"))
	var dyn:=_safe_map(c.get("dynamic_career"))
	var form:=_safe_map(c.get("condition"))
	var facts:=[int(c["day"]),s.get("contract",{}),s.get("trial",{}),s.get("offers",[]),s.get("invitations",[]),
		s.get("balance"),s.get("bench_since"),s.get("confidence"),s.get("coach_relation"),s.get("last_coach_day"),
		s.get("matches"),s.get("history",[]).size(),s.get("events",[]).size(),s.get("loan",{}).get("end",0),
		event.get("start"),event.get("day"),event.get("round"),event.get("champion"),club.get("roster",[]),
		club.get("archived"),club.get("name"),club.get("wins"),club.get("matches"),promotion.get("status"),
		_safe_map(s.get("amateur_draft")).get("members",[]),c.get("matches"),c.get("elo"),
		c.get("tournaments",{}).get("pending_people",{}).has("you")]
	if current=="HISTORY":
		if history_index==1 and not s["events"].is_empty(): facts.append(s["events"][0])
		if history_index==2 and not s["transfer_history"].is_empty(): facts.append(s["transfer_history"][0])
	if current=="DYNAMICS" or current=="PROGRESS":
		facts.append_array([dyn.get("phase"),dyn.get("motivation"),dyn.get("goal"),dyn.get("request"),form.get("form"),
			form.get("confidence"),s.get("reputation"),s.get("professionalism"),s.get("earned")])
	if is_instance_valid(amateur):
		if amateur.current in ["TEAM","SCHEDULE","CUP"]:
			var key:=Five.TeamLife.own_key(c)
			if not key.is_empty():
				var next:=Five.TeamLife.appointment(c,key,int(c["day"]))
				facts.append_array([next.get("start"),next.get("kind"),c.get("team_life",{}).get("teams",{}).get(key,{}).get("history",[]).size()])
		if amateur.current=="TEAM":
			for id in amateur.members:
				var p:=Accounts.owner(c,str(id))
				facts.append_array([p.get("elo"),p.get("matches"),p.get("preferred_role"),p.get("faceit_account_uid"),
					p.get("faceit_name"),p.get("faceit_no_account"),p.get("link_faceit_private_uid")])
	return hash(facts)

func _update_action() -> void:
	if is_instance_valid(official) and is_instance_valid(why):
		var message:=Dates.reason(ui.career,"OFFICIAL")
		official.disabled=ui.match_busy or ui.activity_busy or not message.is_empty()
		why.text=ui._t(message) if not message.is_empty() else ""
		why.visible=not message.is_empty()
	if is_instance_valid(inbox): inbox.update_match()

func clock_controls() -> void:
	if is_instance_valid(amateur): amateur.clock_controls()

func refresh_amateur() -> void:
	if current!="AMATEUR" or not is_instance_valid(amateur): return
	_render()

func refresh_from_clock() -> void:
	# Respect a practice report the user is reading. Its snapshot must
	# not vanish on a live update while the browser clock keeps running.
	if is_instance_valid(amateur) and amateur.current=="SCHEDULE":
		var details:=amateur.find_child("TeamLifeEventDetail",true,false) as Control
		if is_instance_valid(details) and details.is_visible_in_tree(): return
	if _revision()!=revision:
		_render()
		return
	if is_instance_valid(amateur): amateur.refresh_visible()
	_update_action()
