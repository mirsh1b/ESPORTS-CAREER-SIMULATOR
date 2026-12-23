extends RefCounted

## Club agenda only. TeamLife owns bookings, time and settlement. Past
## official results stay on the History tab; this log contains team work.
const Sheet = preload("res://scripts/hltv_statistics/profile_sheet.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")
const Section = preload("res://scripts/hltv_teams/club_sections.gd")
const Fixtures = preload("res://scripts/hltv_teams/club_fixtures.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Clock = preload("res://scripts/life_activity_time.gd")
const Phase = preload("res://scripts/npc_life_phase.gd")
const Life = preload("res://scripts/team_life.gd")
const Reports = preload("res://scripts/amateur_hub_ui.gd")
const Names = preload("res://scripts/game_data.gd")
const PAGE_SIZE := 6

static func build(ui,parent: Control,tag: String,signed: bool) -> void:
	var c: Dictionary=ui.career
	var width:=UI.workspace_size(ui).x
	var panels:=Sheet.row(parent,14,width>=1290)
	var today:=Sheet.card(panels,18)
	today.name="TeamLifePanel"
	today.get_parent().size_flags_stretch_ratio=1.85
	# Keep the existing report controls, including saved lineups, rounds
	# and links. The wrapper belongs to the detail only, never the tab bar.
	var detail:=Reports.surface(ui,parent,true)
	detail.name="TeamLifeEventDetail"
	Reports._hide_detail(detail)
	var stats: Dictionary=c.get("team_life",{}).get("teams",{}).get(tag,{})
	_agenda(ui,today,tag,signed,detail,width>=780)
	_totals(Sheet.card(panels,18),stats)
	var log:=Sheet.card(parent,18)
	_log(ui,log,tag,stats,detail,width>=790)

static func _agenda(ui,parent: Control,tag: String,signed: bool,detail: VBoxContainer,wide: bool) -> void:
	var c: Dictionary=ui.career
	var today:=int(c.get("day",1))
	var minute:=int(c.get("calendar",{}).get("minute",Calendar.MORNING))
	var life: Dictionary=c.get("team_life",{})
	var plan: Dictionary=life.get("plan",{})
	var slots:=Life.day_sessions(c,tag,today)
	var fixture:=Fixtures.nearest(c,tag)
	var match_today:=int(fixture.get("day",0))==today
	Sheet.title(parent,"Сегодня","calendar",Calendar.display_date(today))
	Sheet.rule(parent)
	var agenda: Array=[]
	for job in life.get("pending_sessions",[]):
		if not job is Dictionary or int(job.get("end",0))<=Clock.stamp(today,minute): continue
		if not job.get("teams",[]).any(func(team): return str(team.get("key",""))==tag): continue
		# A started slot has done=true even when the session is still in
		# progress. Never read an unsettled score or show it as completed.
		agenda.append({"at":-1,"active":true,"session":job})
	if not plan.get("settled",false):
		for slot in slots:
			var start:=int(slot.get("start",Life.TIME))
			if slot.get("done",false) or start<minute: continue
			agenda.append({"at":start,"session":slot})
	if agenda.is_empty():
		_no_session(parent,tag,life,today,slots,match_today)
	if match_today:
		agenda.append({"at":-1 if fixture.get("playing",false) else int(fixture.get("minute",Clock.FIXTURE_TIME)),"fixture":fixture})
	agenda.sort_custom(func(a,b): return int(a.at)<int(b.at))
	for item in agenda:
		if item.has("fixture"):
			_official(ui,parent,fixture,wide,true)
		else:
			_slot(ui,parent,tag,signed,item,detail,wide)
	if not match_today and not fixture.is_empty():
		Sheet.rule(parent)
		_official(ui,parent,fixture,wide,false)
	elif fixture.is_empty():
		Section.note(parent,"На ближайшие %d дней официальных встреч с известным соперником нет."%Fixtures.HORIZON)

static func _no_session(parent: Control,tag: String,life: Dictionary,today: int,slots: Array,match_today: bool) -> void:
	var log: Array=life.get("teams",{}).get(tag,{}).get("history",[])
	if not log.is_empty() and int(log[0].get("day",0))==today:
		if str(log[0].get("kind",""))=="MISSED" and str(log[0].get("detail",""))=="Roster unavailable":
			Section.empty(parent,"Занятие отменено","К началу не собралась свободная пятёрка. Других занятий сегодня нет.")
			return
		Section.empty(parent,"Занятия на сегодня закончились","Подробности сохранены в журнале ниже.")
	elif Phase.offseason(today):
		Section.empty(parent,"Межсезонье","В этот период команда не проводит тренировки и праки.")
	elif int(life.get("plan",{}).get("day",0))!=today:
		Section.empty(parent,"План ещё не составлен","Время занятий появится после назначения командного плана на сегодня.")
	elif not slots.is_empty():
		Section.empty(parent,"Больше занятий не запланировано","В журнал попадают только завершённые и отменённые занятия.")
	elif match_today:
		Section.empty(parent,"Сегодня игровой день","Прак не назначается в день официального матча. Отдельной тренировки в плане нет.")
	else:
		Section.empty(parent,"В плане нет занятий","Для тренировки нужна свободная пятёрка, для прака ещё и соперник. Причина перерыва не указана.")

static func _official(ui,parent: Control,fixture: Dictionary,wide: bool,today: bool) -> void:
	var row:=Sheet.row(parent,12,wide)
	var info:=Sheet.row(row,10)
	info.size_flags_stretch_ratio=1.3
	Section.badge(info,"Офиц. матч",K.GOLD)
	var body:=Sheet.row(info,2,false)
	var time:="Сейчас" if fixture.get("playing",false) else Calendar.clock_text(int(fixture.get("minute",Clock.FIXTURE_TIME)))
	Sheet.text(body,time if today else Fixtures.timing(fixture),17,K.WHITE,true,-1)
	Sheet.text(body,str(fixture.title),15,K.MUTED,false,-1)
	Fixtures.opponent_link(ui,row,str(fixture.opponent))

static func _slot(ui,parent: Control,tag: String,signed: bool,item: Dictionary,detail: VBoxContainer,wide: bool) -> void:
	var slot: Dictionary=item.session
	var scrim:=str(slot.get("kind",""))=="SCRIM"
	var active:=bool(item.get("active",false))
	var row:=Sheet.row(parent,12,wide)
	var info:=Sheet.row(row,10)
	Section.badge(info,"Прак" if scrim else "Тренировка",K.SKY if scrim else K.GREEN)
	var body:=Sheet.row(info,2,false)
	var timing:="Сейчас"
	if not active:
		var at:=int(item.at)
		var duration:=int(slot.get("duration",100 if scrim else 90))
		timing=Calendar.clock_text(at)+" – "+Calendar.clock_text(at+duration)
		if scrim: timing+="  ·  план"
	Sheet.text(body,timing,17,K.WHITE,true,-1)
	var caption:=Life.focus_label(slot,true)
	var included:=false
	for team in slot.get("teams",[]):
		var key:=str(team.get("key",""))
		if key==tag: included="you" in team.get("ids",[])
		elif not key.is_empty(): caption=Names.club_display_name(key)
	if signed and included and not active:
		Sheet.text(body,"Оставь %d энергии"%(Calendar.MATCH_ENERGY if scrim else Calendar.TRAIN_ENERGY),15,K.GOLD,false,-1)
	if active:
		Sheet.text(row,caption,18,K.INK,true,-1)
		return
	var show_session:=_show.bind(ui,detail,tag,slot,false)
	var button:=Sheet.button(row,caption+"   ↗",show_session,"Составы и детали: "+caption)
	button.name="TeamLifeSession_%d"%int(item.at)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

static func _totals(parent: Control,stats: Dictionary) -> void:
	Sheet.title(parent,"За всё время","team")
	Sheet.rule(parent)
	for spec in [["training","Тренировки",K.GREEN],["scrims","Праки",K.SKY],["missed","Пропуски",K.GOLD]]:
		Section.pair(parent,str(spec[1]),str(int(stats.get(spec[0],0))),spec[2])
	Section.note(parent,"Прак может затянуться. Официальные матчи в приоритете.")

static func _log(ui,parent: Control,tag: String,stats: Dictionary,detail: VBoxContainer,wide: bool) -> void:
	var history: Array=stats.get("history",[])
	Sheet.title(parent,"Журнал занятий","list","Записей: %d"%history.size() if not history.is_empty() else "")
	if history.is_empty():
		Section.empty(parent,"Здесь пока нет записей","После занятия открой отчёт, чтобы посмотреть составы и результаты прака по раундам.")
		return
	if stats.has("history_may_be_truncated_before"):
		Section.note(parent,"Записи до %s могли сохраниться не полностью."%Section.date(int(stats.history_may_be_truncated_before)),K.GOLD)
	elif stats.has("history_full_since"):
		Section.note(parent,"Полная история с %s."%Section.date(int(stats.history_full_since)))
	var pages: Dictionary=ui.get_meta("TeamLifeHistoryPages",{})
	var count:=ceili(float(history.size())/float(PAGE_SIZE))
	var page:=clampi(int(pages.get(tag,0)),0,count-1)
	var first:=page*PAGE_SIZE
	for i in range(first,mini(first+PAGE_SIZE,history.size())):
		Sheet.rule(parent)
		_entry(ui,parent,tag,history[i],i,detail,wide)
	if count<=1: return
	var pager:=Sheet.row(parent,12)
	var backward:=Sheet.button(pager,"‹",_change.bind(ui,parent,tag,stats,detail,wide,page-1),"Предыдущая страница",21)
	backward.name="TeamLifeHistoryPrevious"
	backward.disabled=page==0
	Sheet.text(pager,"%d–%d из %d"%[first+1,mini(first+PAGE_SIZE,history.size()),history.size()],16,K.MUTED,false,-1,K.MID)
	var forward:=Sheet.button(pager,"›",_change.bind(ui,parent,tag,stats,detail,wide,page+1),"Следующая страница",21)
	forward.name="TeamLifeHistoryNext"
	forward.disabled=page>=count-1

static func _entry(ui,parent: Control,tag: String,event: Dictionary,index: int,detail: VBoxContainer,wide: bool) -> void:
	var row:=Sheet.row(parent,12,wide)
	var timing:=Sheet.row(row,12)
	timing.size_flags_horizontal=Control.SIZE_FILL
	var kind:=str(event.get("kind",""))
	var day:=int(event.get("day",0))
	Sheet.text(timing,Section.date(day),16,K.MUTED,false,106)
	var caption:="Тренировка" if kind=="TRAIN" else ("Прак" if kind=="SCRIM" else "Пропуск")
	Section.badge(timing,caption,K.GREEN if kind=="TRAIN" else (K.SKY if kind=="SCRIM" else K.GOLD))
	var report: Dictionary=event.get("report",{})
	var summary:=_description(event)
	var result:=Sheet.row(row,12)
	var button:=Sheet.button(result,summary+"   ↗",_show.bind(ui,detail,tag,event,true),"Открыть отчёт: "+summary,16)
	button.name="TeamLifeHistoryEvent_%d_%d"%[day,index]
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if kind=="SCRIM" and report.has_all(["own","enemy"]):
		var color:=K.INK
		if report.has("won"): color=K.GREEN if report.won else K.RED
		Sheet.text(result,"%d : %d"%[int(report.own),int(report.enemy)],18,color,true,86,K.MID)

static func _description(event: Dictionary) -> String:
	var raw:=str(event.get("detail","")).strip_edges()
	var report: Dictionary=event.get("report",{})
	if raw=="Roster unavailable": return "Не удалось собрать состав"
	if event.get("kind")=="TRAIN":
		var parts:=raw.split(" · ",false,1)
		if not parts.is_empty() and parts[0] in ["TRAIN","DEMO","TACTICS","OPPONENT","BOOTCAMP"]:
			var focus:=Life.focus_label({"focus":parts[0]},true)
			return focus+"  ·  "+parts[1].replace(" min"," мин") if parts.size()>1 else focus
	if event.get("kind")=="SCRIM" and not report.is_empty():
		var rival:=str(report.get("opponent_team",{}).get("name","")).strip_edges()
		if rival.is_empty(): rival=Names.club_display_name(str(report.get("opponent_key",report.get("opponent",""))))
		if report.has_all(["own","enemy"]):
			var map_name:=str(report.get("map","")).strip_edges()
			return rival+"  ·  "+map_name if not map_name.is_empty() else rival
	return raw if not raw.is_empty() else "Подробности занятия"

static func _show(ui,detail: VBoxContainer,tag: String,record: Dictionary,history: bool) -> void:
	if history:
		var display:=record.duplicate()
		display["detail"]=_description(record)
		Reports._show_history_detail(ui,detail,ui.career,tag,display)
	else:
		Reports._show_session_detail(ui,detail,ui.career,record,tag)
	if is_instance_valid(ui.page_scroll) and detail.get_child_count()>0:
		ui.page_scroll.call_deferred("ensure_control_visible",detail.get_child(0))

static func _change(ui,parent: Control,tag: String,stats: Dictionary,detail: VBoxContainer,wide: bool,page: int) -> void:
	var pages: Dictionary=ui.get_meta("TeamLifeHistoryPages",{})
	pages[tag]=page
	ui.set_meta("TeamLifeHistoryPages",pages)
	Reports._hide_detail(detail)
	Reports._clear_detail(parent)
	_log(ui,parent,tag,stats,detail,wide)
	if is_instance_valid(ui.page_scroll):
		ui.page_scroll.call_deferred("ensure_control_visible",parent.get_child(0))
