extends VBoxContainer

## The browser still owns time, the page scroller and action boundaries.
## Keep route keys used by mail, tournament links and profile Back. Only
## materialize the selected tab instead of six hidden section trees.
const Desk=preload("res://scripts/contracts_desk/visual.gd")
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
	add_theme_constant_override("separation",10)
	current=str(ui.get_meta("cyber_career_tab","DYNAMICS"))
	if not current in C.TABS: current="DYNAMICS"
	var header:=D.row(self,D.width(ui)>=920,14)
	var title:=Desk.label(header,"Контракты",33,Desk.Text,true)
	title.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	title.name="ContractsDeskHeading"
	title.clip_text=false
	title.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	bar=C.tabs(ui,header,current,_select)
	bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	for child in bar.get_children():
		if child is Button:
			if D.width(ui)<1150:child.icon=null
			Desk.tab(child,str(child.get_meta("career_tab",""))==current,true)
	body=D.column(self)
	body.add_theme_constant_override("separation",10)
	_render()

func _select(key: String) -> void:
	if not is_inside_tree() or not key in C.TABS: return
	var changed:=key!=current
	current=key
	ui.set_meta("cyber_career_tab",key)
	for b in bar.get_children():
		if b is Button: Desk.tab(b,str(b.get_meta("career_tab",""))==key,true)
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
	var focus:=Desk.focused_key(body)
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
	if not focus.is_empty(): Desk.restore_focus.call_deferred(body,focus,"CareerDynamicsViewsTab"+str(_view_index()))

func _identity(s: Dictionary,offers: Array) -> void:
	var c: Dictionary=ui.career
	var deal: Dictionary=s.contract
	var trial: Dictionary=s.trial
	var pro:=not deal.is_empty()
	var active_trial:=not trial.is_empty() and not bool(trial.get("offer",false))
	var tag:=str(deal.get("tag",trial.get("tag","")))
	var identity:=Desk.passport(body)
	identity.name="ContractIdentity"
	var ribbon:=D.row(identity,D.width(ui)>=820,18)
	var badge:=D.row(ribbon,true,14)
	badge.size_flags_stretch_ratio=1.45
	var portrait:Texture2D=D.Portal.portrait(ui,"you")
	if portrait==null and not tag.is_empty(): portrait=C.Art.logo(tag)
	if portrait!=null:
		var face:=D.Portal.picture(badge,portrait,81,81,false)
		face.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	else:
		var shield:=D.Portal.Kit.icon(badge,"shield",0,0,44,Desk.Ice)
		shield.custom_minimum_size=Vector2(44,44)
		shield.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var info:=D.column(badge)
	info.add_theme_constant_override("separation",1)
	var status:="Свободный агент"
	if pro: status=Names.club_display_name(tag)+"  ·  "+str(deal.get("tier",""))+("  ·  Запас" if int(s.bench_since)>0 else "  ·  Основа")
	elif active_trial: status="Просмотр  ·  "+Names.club_display_name(tag)
	elif P.AmateurRoster.active(c):status="Микс  ·  "+str(s.amateur.get("name",""))
	Desk.label(info,str(c.get("player_name","Игрок")),30,Desk.Text,true,true)
	Desk.label(info,status,16,Desk.Good if pro else Desk.Ice,true,true)
	if not load("res://scripts/team_scrims.gd").key(c).is_empty():
		var practice:=K.button(ui,badge,"Праки",Callable(ui,"_open_career_page").bind("SCRIMS"))
		K.glyph(practice,"open")
		Desk.action(practice,false,true)
	var stats:=D.row(ribbon,true,16)
	stats.size_flags_stretch_ratio=2.55
	Desk.readout(stats,"Дата",Dates.date_text(int(c.day)),Desk.Text,21)
	Desk.v_rule(stats)
	Desk.readout(stats,"Баланс",K.cash(int(s.balance)),Desk.Good,24)
	Desk.v_rule(stats)
	if pro: Desk.readout(stats,"До конца договора","%d дн."%maxi(0,int(deal.end)-int(c.day)),Desk.Gold,22)
	else: Desk.readout(stats,"Предложения",str(offers.size()+s.invitations.size()),Desk.Ice,22)

func _link_requirement(c: Dictionary,offers: Array) -> void:
	var member:=Links.pro_member(c,"you")
	if not member and offers.is_empty(): return
	if P.profile_link_ready(c): return
	var row:=Desk.sheet(body,Color("#24282c"),8)
	row.name="ProFaceitLinkRequirement"
	var group: Variant=c.get("team_promotion",{})
	var pending: Variant=group.get("offer",{}) if group is Dictionary else {}
	var team: Variant=pending.get("team",{}) if pending is Dictionary else {}
	var accepted: bool=pending is Dictionary and pending.get("status","")=="ACCEPTED" and team is Dictionary and str(team.get("key",""))=="player"
	var message:="Для подписания создай профиль LINK и привяжи свой FACEIT. Публиковать связь не обязательно."
	if member: message="Восстанови привязку FACEIT к LINK для официальных матчей и продления."
	if accepted: message="Переход команды уже принят. Восстанови привязку FACEIT к LINK для оформления."
	var align:=D.row(row,D.width(ui)>=620,8)
	Desk.label(align,message,15,Desk.Gold,false,true)
	Desk.action(K.button(ui,align,"Привязать FACEIT",Callable(ui,"_open_pro_link_setup")),false)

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
		if D.width(ui)<1150:b.icon=null
		Desk.tab(b,i==index)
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
	var club:=Desk.sheet(group,Desk.Surface,10 if D.width(ui)<1150 else 22)
	var actions:HFlowContainer
	if wide and deal.is_empty(): club.add_theme_constant_override("separation",18)
	if D.width(ui)<1150:club.add_theme_constant_override("separation",5)
	club.get_parent().size_flags_stretch_ratio=1.48
	club.name="CyberContract"
	if deal.is_empty():
		var own_team:=P.AmateurRoster.active(c)
		var trial: Dictionary=s["trial"]
		Desk.heading(club,"Путь в клуб","shield")
		Desk.rule(club)
		if Accounts.has_account(c):
			Desk.figures(club,[["ELO основного FACEIT",str(int(Accounts.primary(c,"elo",0))),Desk.Ice],["Матчи на аккаунте",str(int(Accounts.primary(c,"matches",0))),Desk.Text]],2)
		else: Desk.label(club,"Пока нет аккаунта FACEIT",18,Desk.Muted,false,true)
		if not trial.is_empty() and not bool(trial.get("offer",false)):
			Desk.field(club,"Просмотр",Names.club_display_name(str(trial["tag"])),Desk.Gold)
			Desk.field(club,"Карты / срок","%d из 3  ·  до %s"%[int(trial.get("games",0)),Dates.date_text(int(trial["expires"]))])
		Desk.rule(club)
		Desk.label(club,"В составе «%s»"%str(s["amateur"].get("name","")) if own_team else "Собери команду из друзей FACEIT или найди микс, которому нужен пятый игрок.",16,Desk.Muted,false,true)
		actions=K.flow(club,10)
		if count>0: Desk.action(K.button(ui,actions,"Предложения  ·  %d"%count,_all_offers),true)
		Desk.action(K.button(ui,actions,"Моя пятёрка" if own_team else "Собрать команду",_open_amateur.bind("TEAM")),count==0)
		if own_team: Desk.action(K.button(ui,actions,"Кубок",_open_amateur.bind("CUP")))
		else: Desk.action(K.button(ui,actions,"Подать заявку",_open_amateur.bind("MIX")))
		Desk.action(K.button(ui,actions,"Условия клубов",_view.bind(2)),false,true)
	else:
		var tag:=str(deal["tag"])
		var day:=int(c["day"])
		var benched:=int(s["bench_since"])>0
		C.contract(ui,club,deal,s,day)
		Desk.rule(club)
		var nav:=K.flow(club,7)
		if benched:
			Desk.action(K.button(ui,nav,"Тренировки",Callable(ui,"_show_page").bind("TRAINING")),true)
			Desk.label(club,"Запас. Для возвращения нужно 55 доверия. Через 14 дней без восстановления клуб может расторгнуть договор.",15,Desk.Gold,false,true)
		else:
			ui._career_button(nav,"PLAY OFFICIAL TEAM MAP","official","",true)
			official=nav.get_child(-1) as Button
			official.name="ContractOfficialAction"
			Desk.action(official,true)
			why=Desk.label(club,"",15,Desk.Gold,false,true)
			_update_action()
			Desk.action(K.button(ui,nav,"Турниры",Callable(ui,"_show_page").bind("TOURNAMENTS")))
		Desk.action(K.button(ui,nav,"Клуб",Callable(ui,"_open_club_page").bind(tag)))
		Desk.action(K.button(ui,nav,"Мой состав",Callable(ui,"_show_page").bind("ROSTER")))
		Desk.action(K.button(ui,nav,"Состав и штаб",_view.bind(5)))
		if not s["loan"].is_empty():
			Desk.field(club,"Аренда из "+Names.club_display_name(str(s["loan"]["parent"]["tag"])),"до "+Dates.date_text(int(s["loan"]["end"])),Desk.Ice)
		elif day<int(deal["end"]) and int(deal["end"])-day<=14:
			if int(s["confidence"])<55: Desk.label(club,"Для продления нужно 55 доверия.",15,Desk.Gold,false,true)
			else:
				ui._career_button(nav,"RENEW CONTRACT","renew")
				Desk.action(nav.get_child(-1) as Button,true)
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
				var expand:=K.button(ui,actions,"Скрыть навыки" if skills.visible else "Навыки и карты",func(): skills.visible=not skills.visible)
				expand.name="ContractSkills"
				Desk.action(expand)
				if D.width(ui)>=1150:
					for item in actions.get_children(): item.custom_minimum_size.y=50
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
	var rows:=Desk.sheet(pane)
	rows.name=["CareerResultsGroup","CareerTimelineGroup","CareerTransferHistoryGroup"][history_index]
	var chunk:=K.page_size(ui,D.width(ui)<670)
	var pages:=maxi(1,ceili(float(collection.size())/chunk))
	var page:=clampi(int(ui.get_meta("career_log_page_"+str(history_index),0)),0,pages-1)
	var controls:=D.row(rows,true)
	var titles:=["Официальные карты и просмотры","Лента карьеры","Завершённые трансферы"]
	Desk.label(controls,"%s   ·   %d"%[titles[history_index],collection.size()],20,Desk.Text,true,true)
	if pages>1: K.pager(ui,controls,page,pages,_history_page)
	if collection.is_empty():
		const Notice=preload("res://scripts/workspace_notice.gd")
		var blank:=Notice.show_in(rows,"maps/nuke.jpg",Desk.Ice,["Официальных карт пока нет","Событий пока нет","Переходов пока нет"][history_index],["Результаты появятся после просмотра или официальной встречи.","Здесь сохраняются события карьеры.","После перехода здесь появятся оба клуба и сумма сделки."][history_index],300)
		Notice.action(blank,"К договорам",Desk.Ice,_view.bind(0))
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
