extends VBoxContainer

const K=preload("res://scripts/contracts_kit.gd")
const U=preload("res://scripts/scrim_design.gd")
const Week=preload("res://scripts/scrim_week_view.gd")
const Room=preload("res://scripts/team_scrims.gd")
const Captain=preload("res://scripts/scrim_captain.gd")
const Team=Room.Team
var leader:=""
const Dates=Room.Calendar
const Slots=Room.Slots
const PAGE=5
const TABS=["Расписание","Найти прак","История"]
var ui
var club: String
var tab:=0
var focus_slot:=""
var last_shape: Vector2i=Vector2i.ZERO
var layout_queued:=false
var type_bucket:=-1
var day:=0
var start:=0
var map_index:=0
var rival_page:=0
var personal:=true
var filter_map:=0
var selected:=0
var notice:=""
var success:=false
var confirm:=""
var revision: Array=[]
var wide:=false
var body: VBoxContainer
var shown_clock: Label
var pending:=false

static func build(host) -> void:
	var desk=load("res://scripts/scrims_ui.gd").new()
	desk.name="PracticeRoom"
	desk.ui=host
	desk.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	desk.add_theme_constant_override("separation",10)
	host.page_container.add_child(desk)
	desk.refresh_from_clock()
	var viewport: Viewport=desk.get_viewport()
	if viewport!=null: viewport.size_changed.connect(desk._queue_layout)
	if is_instance_valid(host.page_scroll): host.page_scroll.resized.connect(desk._queue_layout)

func _queue_layout()->void:
	if layout_queued or is_queued_for_deletion():return
	layout_queued=true
	_viewport_changed.call_deferred()

func _viewport_changed() -> void:
	layout_queued=false
	if not is_inside_tree() or is_queued_for_deletion(): return
	var shape:=_shape()
	if shape!=last_shape or type_bucket!=roundi(U.draw_scale(self)*20.0): _render()

func _shape()->Vector2i:
	var w:=U.physical(self,U.D.width(ui))
	return Vector2i(1 if w>=1020.0 else 0,1 if w>=1460.0 else 0)

func refresh_from_clock() -> void:
	var c: Dictionary=ui.career
	var tag:=Room.key(c)
	if is_instance_valid(shown_clock):
		shown_clock.text=Dates.display_date(int(c.day))+"    "+Dates.clock_text(int(c.calendar.minute))
	if club!=tag:
		focus_slot=""
		club=tag
		tab=0
		personal=true
		day=c.day
		map_index=0
		filter_map=0
		rival_page=0
		selected=0
		notice=""
		confirm=""
	var life: Dictionary=c.get("team_life",{})
	var current:=[tag,c.day,int(c.get("calendar",{}).get("minute",0))/15,life.get("scrim_log",[]).size(),
		life.get("teams",{}).get(tag,{}).get("history",[]).size(),life.get("plan",{}).get("invites",[]).size(),
		c.get("pro_career",{}).get("bench_since",0),Slots.on_day(c,c.day).size(),c.get("preferred_role",""),
		c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("captain",""),Captain.Ballot.captain(c)]
	if current==revision: return
	revision=current
	_render()

func _open(index: int) -> void:
	tab=index
	notice=""
	confirm=""
	_render()

func _date(value: int) -> void:
	focus_slot=""
	day=value
	rival_page=0
	confirm=""
	notice=""
	_render()

func _calendar_event(at: int,id: String) -> void:
	focus_slot=id
	day=at
	confirm=""
	notice=""
	_render()

func _quick(at: int)->void:
	start=at
	_open(1)

func _time(value: int) -> void:
	start=value
	notice=""
	_render()

func _map(value: int) -> void:
	map_index=value
	notice=""
	_render()

func _save() -> void:
	var saves:=get_node_or_null("/root/SaveManager")
	if saves!=null and not saves.stage_career(ui.career):
		notice+=" Не удалось сохранить изменения на диск."
		success=false

func _change(operation: String,data: Dictionary) -> void:
	if pending: return
	pending=true
	if not await ui._await_player_boundary():
		pending=false
		return
	if ui.clock_step_active and not await ui.clock_idle.await_idle_clock_boundary():
		pending=false
		return
	pending=false
	if not is_inside_tree() or ui.match_busy or ui.activity_busy or ui.planner_running: return
	var c: Dictionary=ui.career
	if Room.key(c)!=club or data.club!=club or Captain.identity(c)!="you":
		refresh_from_clock()
		return
	match operation:
		"cancel":
			success=Room.cancel(c,data.id)
			notice="Бронь снята у обеих команд." if success else "Прак уже завершён."
		"pass":
			data["answered"]=true
			success=true
			notice="Приглашение отклонено."
		_:
			var response:=Room.request(c,data.rival,data.day,data.start,data.map,operation=="accept")
			notice=response.message
			success=response.ok
			if success:
				tab=0
				day=data.day
	confirm=""
	_save()
	_render()

func _render() -> void:
	K.clear(self)
	var c: Dictionary=ui.career
	last_shape=_shape()
	type_bucket=roundi(U.draw_scale(self)*20.0)
	wide=last_shape.x>0
	var inset:=MarginContainer.new()
	inset.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var gutter:=40 if last_shape.y>0 else (18 if wide else 4)
	inset.add_theme_constant_override("margin_left",gutter)
	inset.add_theme_constant_override("margin_right",gutter)
	add_child(inset)
	body=U.stack(inset,1.0,12)
	if club.is_empty() or Room.key(c)!=club:
		const Notice=preload("res://scripts/workspace_notice.gd")
		var empty:=Notice.show_in(body,"maps/ancient.webp",U.MINT,"Праки   /   5 × 5","Для тренировки с соперником нужна команда.",440)
		Notice.action(empty,"Открыть контракты",U.MINT,Callable(ui,"_open_career_page").bind("CAREER"))
		var paths:=U.row(body,16) if wide else U.stack(body)
		for path in [["Собственная пятёрка","Пригласи друзей из FACEIT в свой состав."],["Микс","Найди команду со свободным местом и подай заявку."],["Клуб","Проверь требования скаутов и предложения клубов."]]:
			var step:=U.card(paths,Color("#0e1c26"),U.EDGE,22)
			U.label(step,path[0],22,U.MINT,true)
			U.note(step,path[1])
		return
	leader=Captain.identity(c)
	if leader!="you" and tab==1: tab=0
	var strip:=U.card(body,Color("#0e1c26"),U.EDGE,9)
	var wordmark:=U.row(strip,9)
	U.label(wordmark,"//",17,U.MINT,true)
	U.label(wordmark,"PRACTICE ROOM",19,U.INK,true).name="ScrimBrandWordmark"
	U.label(wordmark," /  КОМАНДНАЯ ПРАКТИКА",12,U.DIM,true,true)
	var mast:=U.row(U.card(body,Color("#132630"),U.EDGE,18),12)
	var intro:=U.stack(mast,2.1,2)
	U.kicker(intro,"КОМАНДНЫЙ ШТАБ    /    ПРАКИ")
	U.label(intro,"Календарь команды",48 if wide else 32,U.INK,true,true)
	var badge:=U.row(mast,8)
	badge.size_flags_horizontal=Control.SIZE_SHRINK_END
	U.logo(badge,club,40)
	var names:=U.stack(badge,.8,0)
	U.kicker(names,"ТВОЯ КОМАНДА")
	var team_title:=U.label(names,Team.team_snapshot(c,{"key":club}).name,18,U.INK,true,true)
	team_title.custom_minimum_size.x=clampf(team_title.get_theme_font("font").get_string_size(team_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,team_title.get_theme_font_size("font_size")).x,float(U.floor_size(mast,112,86)),float(U.floor_size(mast,230,180)))
	U.label(names,("Ты — капитан" if leader=="you" else ("Ты в запасе" if int(c.pro_career.get("bench_since",0))>0 else "Ты в составе"))+"  ·  5 × 5",12,U.DIM,false,true)
	var tools:=U.row(U.card(body,Color("#101d28"),U.EDGE,3),5)
	for i in TABS.size():
		if i==1 and leader!="you": continue
		var b:=U.tab(tools,TABS[i],_open.bind(i),tab==i)
		b.name="ScrimTab%d"%i
	var clock:=U.label(tools,Dates.display_date(int(c.day))+"    "+Dates.clock_text(int(c.calendar.minute)),13,U.DIM,false,true)
	clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	shown_clock=clock
	if not notice.is_empty():
		U.note(body,notice,U.MINT if success else U.GOLD)
	day=clampi(day,c.day,c.day+Slots.DAYS-1)
	if tab==2:
		_period("Архив   /   Карты и пятёрки","История праков")
		_history(c)
		return
	if tab==0: _schedule(c)
	else:
		_period("Новая практика   /   "+Dates.display_date(day),"Найти спарринг-партнёра")
		var days: Array=[]
		for at in range(int(c.day),int(c.day)+Slots.DAYS): days.append(Week.day_entries(c,club,at))
		Week.strip(U.card(body,U.DARK,U.EDGE,0),self,c,days,false)
		_search(c)

func _period(tag: String,title: String,legend: bool=false)->void:
	var line:=U.row(body,8)
	var copy:=U.stack(line,2.0,1)
	U.kicker(copy,tag)
	U.label(copy,title,28 if wide else 22,U.INK,true,true)
	if legend and wide:
		U.label(line,"■  Прак",13,U.MINT,true)
		U.label(line,"■  Командный сбор",13,Color("#8fc0d8"),true)

func _schedule(c: Dictionary) -> void:
	_period("Недельный план",Week.period(int(c.day)),true)
	var layout:=U.row(body,13,wide)
	var left:=U.stack(layout,2.55)
	var right:=U.stack(layout,1.0)
	var list:=Room.upcoming(c)
	var days: Array=[]
	for at in range(int(c.day),int(c.day)+Slots.DAYS): days.append(Week.day_entries(c,club,at))
	var featured: Dictionary={}
	for slot in list:
		if int(slot.day)==int(c.day) and int(slot.start)<int(c.calendar.minute): continue
		if featured.is_empty() or (int(slot.day)==day and int(featured.day)!=day): featured=slot
		if int(slot.day)==day and str(slot.id)==focus_slot:
			featured=slot
			break
	if not featured.is_empty() and int(featured.day)==day: focus_slot=str(featured.id)
	Week.render(left,self,c,days,list.size())
	if featured.is_empty():
		var hero:=U.cover(right,"MIRAGE",225 if wide else 188)
		U.label(hero,"ПЛАНИРОВАНИЕ    /    "+Dates.display_date(day),13,U.MINT,true)
		if leader=="you":
			U.label(hero,"Окно для прака",24,U.INK,true,true)
			U.note(hero,"Согласуй карту и время. За 30 минут до игры придёт напоминание.")
			U.button(U.row(hero),"Найти прак   ↗",_open.bind(1),false,true).name="ScrimSearch"
		else:
			U.label(hero,"Ожидаем расписание",23,U.INK,true,true)
			U.note(hero,"Когда капитан согласует игру, здесь появятся соперник, карта и время.")
	else:
		var hero:=U.cover(right,featured.map,225 if wide else 188)
		U.label(hero,"СОГЛАСОВАНО     /     "+Dates.display_date(featured.day),13,U.MINT,true)
		var bar:=U.row(hero,12)
		U.logo(bar,featured.rival,48)
		U.label(bar,featured.name,32,U.INK,true,true)
		U.label(hero,Dates.clock_text(featured.start)+"   /   "+Dates.weekday_text(int(featured.day)),20,U.MINT,true)
		U.label(hero,"%s     /     5 × 5     /     1 карта     /     20 энергии"%featured.map,14,U.INK,true)
		U.note(hero,"Время забронировано у обеих пятёрок. Подтверди участие в момент старта.")
	var timeline:=U.card(left)
	var title:=U.row(timeline)
	U.label(title,"План на "+Dates.date_text(day),16,U.INK,true,true)
	if leader=="you": U.button(title,"+  Прак",_open.bind(1))
	var any:=false
	for entry in Team.day_sessions(c,club,day):
		if entry.get("done",false) or (day==c.day and entry.start<c.calendar.minute): continue
		any=true
		U.rule(timeline)
		var line:=U.row(timeline)
		U.label(line,Dates.clock_text(entry.start),17,U.MINT,true).name="ScrimPlanTime"
		if not entry.get("booked",false):
			U.label(line,Team.focus_label(entry,true),14,U.DIM,true,true)
			continue
		U.logo(line,entry.rival,26)
		U.label(line,entry.name+"   ·   "+entry.map,14,U.INK,true,true)
		if leader=="you" and confirm==entry.id:
			U.button(line,"Да, отменить",_change.bind("cancel",entry),true).name="ScrimCancelConfirm"
			U.button(line,"Нет",_ask_cancel.bind("")).name="ScrimCancelKeep"
			if entry.day==c.day and entry.start-c.calendar.minute<30:
				U.note(timeline,"До начала меньше 30 минут. Отмена считается неявкой.",U.GOLD)
		elif leader=="you": U.button(line,"Отменить",_ask_cancel.bind(entry.id)).name="ScrimCancel"
		var roster:=PackedStringArray()
		for member in Team.team_snapshot(c,entry.teams[0]).members:
			roster.append("Ты" if member.id=="you" else member.name)
		U.note(timeline,"  /  ".join(roster))
	if not any: U.note(timeline,"Командных сборов на эту дату нет.")
	if leader=="you" and list.is_empty(): Week.windows(left,self,c)
	Week.tail(U.card(left,U.DARK,U.EDGE,9),"Бронирование за 90 минут    /    До четырёх карт в день    /    Напоминание за 30 минут")
	var inbox:=U.card(right,U.TILE,U.EDGE)
	var offers:=Room.invitations(c) if leader=="you" else []
	if leader=="you":
		U.label(inbox,"Входящие   ·   %d"%offers.size(),16,U.MINT,true)
		if offers.is_empty(): U.note(inbox,"Здесь появятся предложения других команд на сегодня.")
	elif int(c.pro_career.get("bench_since",0))>0:
		U.label(inbox,"Ты в запасе",16,U.GOLD,true)
		U.note(inbox,"Праки доступны игрокам стартовой пятёрки.")
	else:
		U.label(inbox,"Капитан   /   "+Captain.nickname(c,leader),16,U.MINT,true,true)
		U.note(inbox,"Капитан выбирает соперника и отвечает на приглашения. Следи за почтой и чатом команды в LINK.")
		U.rule(inbox)
		U.note(inbox,"За 30 минут до игры придёт напоминание. На старте подтверди участие.",U.INK)
	for offer in offers:
		var line:=U.row(inbox)
		U.logo(line,offer.rival)
		var offer_copy:=U.stack(line,1,1)
		U.label(offer_copy,offer.name,16,U.INK,true,true)
		var offer_fact:=U.label(offer_copy,Dates.clock_text(int(offer.start))+"   /   "+str(offer.map)+"   /   5 × 5",14,U.MINT,true,true)
		offer_fact.name="ScrimInviteTerms"
		var actions:=U.row(inbox)
		U.button(actions,"Согласовать",_change.bind("accept",offer),false,true,true).name="ScrimAcceptInvite"
		U.button(actions,"Отклонить",_change.bind("pass",offer),false,false,true).name="ScrimDeclineInvite"
	var feed:=U.card(right)
	U.label(feed,"Ответы и изменения",16,U.INK,true)
	var n:=0
	for e in c.get("team_life",{}).get("scrim_log",[]):
		if e.club!=club: continue
		U.rule(feed)
		var line:=U.row(feed)
		U.label(line,Dates.date_text(e.day).left(5)+"   "+Dates.clock_text(e.start),13,U.DIM,true)
		U.label(line,e.name+"   /   "+e.map,14,U.INK,true,true)
		U.note(feed,e.detail,U.MINT if e.state in ["BOOKED","PLAYED"] else U.GOLD)
		n+=1
		if n==3: break
	if n==0: U.note(feed,"Здесь появятся ответы команд и изменения расписания.")
	var b: Dictionary=c.get("club_market",{}).get("clubs",{}).get(club,{})
	var guest: Dictionary=b.get("tryout",b.get("last_tryout",{}))
	if not guest.is_empty():
		U.note(feed,"Просмотр   ·   %s   /   %s   ·   %s   ·   %d из 3 карт   ·   Рекомендовал %s"%[guest.name,guest.role,guest.get("decision","Идёт оценка"),guest.maps.size(),guest.sponsor],U.GOLD)

func _ask_cancel(id: String) -> void:
	confirm=id
	_render()

func _search(c: Dictionary) -> void:
	var layout:=U.row(body,10,wide)
	var left:=U.stack(layout,1.14)
	var right:=U.stack(layout,1.0)
	var map_name:=str(Team.Attr.MAPS[map_index])
	var mapcard:=U.card(left)
	U.label(mapcard,"Карта",19,U.INK,true)
	U.kicker(mapcard,"01   /   Формат 5 × 5")
	var maps:=GridContainer.new()
	maps.columns=Team.Attr.MAPS.size() if U.physical(self,U.D.width(ui))>=670 else 3
	maps.add_theme_constant_override("h_separation",5)
	maps.add_theme_constant_override("v_separation",5)
	mapcard.add_child(maps)
	for i in Team.Attr.MAPS.size():
		var pick:=U.map_pick(maps,Team.Attr.MAPS[i],_map.bind(i),map_index==i)
		pick.name="ScrimMap%d"%i
	var times:=U.card(left)
	U.label(times,"02    /    Время старта",16,U.INK,true)
	var options:=Room.time_options(c,day)
	var available: Array=[]
	for at in range(600,1261,30):
		if options[at].is_empty():
			available.append(at)
	if not start in available: start=available.front() if not available.is_empty() else 0
	var grid:=GridContainer.new()
	grid.columns=6 if U.physical(self,U.D.width(ui))>=670 else 4
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	times.add_child(grid)
	for at in range(600,1261,30):
		var b:=U.button(grid,Dates.clock_text(at),_time.bind(at),at==start,false,true)
		b.name="ScrimTime%d"%at
		b.disabled=not at in available
		b.tooltip_text=options[at]
	U.note(times,"Бронь минимум за 90 минут. До четырёх карт в день. Время местное, как на игровых часах.")
	if start==0:
		U.note(times,"На эту дату свободных окон нет. Выбери другую дату.",U.GOLD)
		start=0
		if day<c.day+Slots.DAYS-1: U.button(times,"Следующий день   ›",_date.bind(day+1),true)
	var list:=Room.opponents(c,day)
	var box:=U.card(right)
	U.label(box,"03    /    Соперники   ·   %d"%list.size(),16,U.INK,true)
	U.label(box,"%s   /   %s   /   %s"%[Dates.display_date(day),Dates.clock_text(start) if start else "—",map_name],14,U.MINT,true)
	if list.is_empty(): U.note(box,"Пока нет других полных пятёрок твоего уровня.")
	rival_page=clampi(rival_page,0,maxi(0,(list.size()-1)/PAGE))
	for opponent in list.slice(rival_page*PAGE,(rival_page+1)*PAGE):
		U.rule(box)
		var line:=U.row(box,10)
		U.logo(line,opponent.tag,33)
		var title:=U.stack(line,1.0,2)
		U.label(title,opponent.name,15,U.INK,true,true)
		U.label(title,opponent.tier+"   ·   5 × 5",12,U.DIM,true)
		var offer:={"club":club,"day":day,"start":start,"map":map_name,"rival":opponent.tag}
		var send:=U.button(line,"Предложить",_change.bind("send",offer),true)
		send.disabled=start==0
		send.name="Propose_"+str(opponent.tag)
	if list.size()>PAGE: _pager(box,rival_page,list.size(),_rivals)
	U.note(box,"Капитан сверит время, состав и карту. Только после согласия обе команды резервируют время.")

func _rivals(index: int) -> void:
	rival_page=index
	_render()

func _pager(parent: Control,index: int,count: int,callback: Callable) -> void:
	var pages:=ceili(float(count)/PAGE)
	var bar:=U.row(parent)
	U.button(bar,"‹  Назад",callback.bind(index-1)).disabled=index<=0
	U.label(bar,"%d  /  %d"%[index+1,pages],14,U.DIM,true,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	U.button(bar,"Дальше  ›",callback.bind(index+1)).disabled=index+1>=pages

func _choose(index: int) -> void:
	selected=index
	_render()

func _page(index: int) -> void:
	_choose(index*PAGE)

func _scope(mine: bool) -> void:
	personal=mine
	_choose(0)

func _filter(index: int) -> void:
	filter_map=index
	_choose(0)

func _history(c: Dictionary) -> void:
	var games: Array=[]
	var wins:=0
	var scored:=0
	var played:=0
	var kd_samples:=0
	var rating_samples:=0
	var kills:=0
	var deaths:=0
	var rating:=0.0
	var archive: Array=[]
	var teams: Dictionary=c.get("team_life",{}).get("teams",{})
	for tag in teams:
		if not personal and tag!=club: continue
		for e in teams[tag].get("history",[]):
			if e.get("kind")!="SCRIM" or not e.has("report"): continue
			if tag!=club and not e.report.get("board",[]).any(func(row):return row.get("id")=="you"): continue
			archive.append(e)
	for event in archive:
		if event.get("kind")!="SCRIM" or not event.has("report"): continue
		var r: Dictionary=event.report
		if filter_map and r.get("map","")!=Team.Attr.MAPS[filter_map-1]: continue
		var mine:=false
		for member in r.get("board",[]):
			if member.get("id")!="you": continue
			mine=true
			played+=1
			if member.has("kills") and member.has("deaths"):
				kd_samples+=1
				kills+=int(member.kills)
				deaths+=int(member.deaths)
			if member.has("rating"):
				rating_samples+=1
				rating+=float(member.rating)
		if personal and not mine: continue
		games.append(event)
		if r.has("won"):
			scored+=1
			if r.won: wins+=1
	if personal:
		games.sort_custom(func(a,b):
			if a.day!=b.day: return a.day>b.day
			return int(a.report.get("start_minute",-1))>int(b.report.get("start_minute",-1)))
	var stats:=U.row(U.card(body,U.DARK),12,wide)
	var filters:=U.row(stats)
	U.button(filters,"Мои праки",_scope.bind(true),personal)
	U.button(filters,"Моя команда",_scope.bind(false),not personal)
	K.picker(filters,["Все карты"]+Team.Attr.MAPS,filter_map,"Карта",_filter)
	var metrics:=U.row(stats)
	U.metric(metrics,"КАРТЫ",str(games.size()))
	U.metric(metrics,"ПОБЕДЫ","%d%%"%roundi(100.0*wins/games.size()) if scored==games.size() and scored>0 else "—",U.MINT)
	U.metric(metrics,"МОЙ K/D","%.2f"%(float(kills)/maxi(1,deaths)) if kd_samples==played and played>0 else "—")
	U.metric(metrics,"МОЙ РЕЙТ.","%.2f"%(rating/rating_samples) if rating_samples==played and played>0 else "—",U.GOLD)
	if games.is_empty():
		var empty:=U.cover(body,"NUKE",159)
		U.label(empty,"Нет карт по этим условиям",22,U.INK,true)
		U.note(empty,"Результаты появятся после игры. Праки развивают форму и сыгранность без изменения FACEIT Elo.")
		if leader=="you": U.button(U.row(empty),"Найти прак   ↗",_open.bind(1),false,true)
		return
	selected=clampi(selected,0,games.size()-1)
	var layout:=U.row(body,10,wide)
	var rail:=U.card(layout,U.TILE,U.EDGE,10)
	(rail.get_parent() as Control).size_flags_stretch_ratio=0.8
	U.label(rail,"Сыгранные карты",18,U.INK,true)
	U.kicker(rail,"Выбери результат")
	var first:=selected/PAGE*PAGE
	for i in range(first,mini(first+PAGE,games.size())):
		var e: Dictionary=games[i]
		var r: Dictionary=e.report
		var time:=int(r.get("start_minute",-1))
		var stamp:=Dates.date_text(e.day)+("  "+Dates.clock_text(time) if time>=0 else "")
		var rival:=str(r.get("opponent_team",{}).get("name",r.get("opponent","Соперник")))
		var map_title:=str(r.get("map","Карта не указана"))
		var score:=_score(r)
		var b:=U.button(rail,"",_choose.bind(i),i==selected,false,true)
		b.name="ScrimResult%d"%i
		b.custom_minimum_size.y=60
		b.tooltip_text=rival+" · "+stamp+" · "+map_title+" · "+score
		b.accessibility_name=b.tooltip_text
		var inner:=MarginContainer.new()
		inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left","right"]: inner.add_theme_constant_override("margin_"+edge,8)
		var parts:=U.row(inner,7)
		parts.mouse_filter=Control.MOUSE_FILTER_IGNORE
		U.logo(parts,str(r.get("opponent","")),28)
		var copy:=U.stack(parts,1.0,1)
		copy.mouse_filter=Control.MOUSE_FILTER_IGNORE
		copy.alignment=BoxContainer.ALIGNMENT_CENTER
		var who:=U.label(copy,rival,16,U.INK,true,true);who.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var when:=U.label(copy,map_title+"   ·   "+stamp,12,U.DIM,false,true);when.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var score_label:=U.label(parts,score,16,U.MINT if r.get("won",false) else U.RED,true)
		score_label.name="ScrimResultScore"
		score_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		# Button doesn't measure Control children for its minimum height.
		# Reserve space for both rendered lines, including readability fonts.
		var layout_height:=func():
			if is_instance_valid(b) and is_instance_valid(inner) and not b.is_queued_for_deletion():
				b.custom_minimum_size.y=maxf(60.0,ceilf(inner.get_combined_minimum_size().y)+U.floor_size(rail,8,6))
		inner.minimum_size_changed.connect(layout_height)
		layout_height.call()
	if games.size()>PAGE: _pager(rail,selected/PAGE,games.size(),_page)
	_detail(U.stack(layout,1.96),games[selected].report,int(games[selected].day))

func _board_cell(parent: Control,value: String,width: int,color: Color,strong: bool=false,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,pt: int=14)->Label:
	var span:=U.floor_size(parent,width,roundi(width*.9)) if width>0 else width
	return K.cell(ui,parent,value,span,color,strong,align,U.readable(parent,pt))

func _score(r: Dictionary)->String:
	return "%d : %d"%[int(r.own),int(r.enemy)] if r.has("own") and r.has("enemy") else "—"

func _detail(parent: Control,r: Dictionary,match_day: int) -> void:
	var hero:=U.cover(parent,str(r.get("map","")),112)
	var at:=int(r.get("start_minute",-1))
	U.kicker(hero,"Отчёт   /   "+Dates.date_text(match_day)+("   ·   "+Dates.clock_text(at) if at>=0 else ""))
	var line:=U.row(hero)
	U.label(line,str(r.get("map","Карта не указана")),26,U.INK,true).name="ScrimReportMap"
	if r.has("won"): U.label(line,"Победа" if r.won else "Поражение",15,U.MINT if r.won else U.RED,true,true)
	U.label(line,_score(r),31,U.INK,true).name="ScrimReportScore"
	if not r.get("round_log",[]).is_empty():
		var strip:=K.flow(hero,3)
		for rnd in r.round_log:
			var mark:=ColorRect.new()
			mark.custom_minimum_size=Vector2(12,10)
			mark.color=U.MINT if rnd.won else U.RED
			mark.tooltip_text="Раунд %d  ·  %s  ·  %d : %d"%[rnd.number,rnd.side,rnd.own_score,rnd.enemy_score]
			strip.add_child(mark)
	var board:=U.card(parent,U.TILE,U.EDGE,10)
	var tables:=BoxContainer.new()
	tables.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tables.add_theme_constant_override("separation",16)
	board.add_child(tables)
	# Keep two real scoreboards side-by-side if their own pane fits them.
	# Never depend on monitor width; on narrower views stack without truncating values.
	tables.vertical=true
	var extent:=board
	var fit:=func():
		if not is_instance_valid(extent) or not is_instance_valid(tables) or tables.is_queued_for_deletion(): return
		tables.vertical=U.physical(extent,extent.size.x)<700.0
	extent.resized.connect(fit)
	fit.call()
	for side in ["","opponent_"]:
		var side_box:=U.stack(tables,1.0,4)
		var fallback:=str(r.get("opponent","Соперники")) if side!="" else "Наша команда"
		U.label(side_box,str(r.get("own_team" if side=="" else "opponent_team",{}).get("name",fallback)),16,U.MINT if side=="" else U.INK,true,true)
		var header:=U.row(side_box,4)
		_board_cell(header,"Игрок",-1,U.DIM,true)
		for field in ["K","D","A","ADR","Рейт."]:
			_board_cell(header,field,42 if field.length()>1 else 23,U.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT,12)
		var members: Array=r.get(side+"board",[])
		if members.is_empty(): U.note(side_box,"Состав и показатели не сохранены.")
		for member in members:
			U.rule(side_box)
			var row:=U.row(side_box,4)
			var mine: bool=member.get("id","")=="you"
			var tint:=U.MINT if mine else U.INK
			_board_cell(row,("Ты · " if mine else "")+str(member.get("name","Игрок")),-1,tint,true)
			for stat in ["kills","deaths","assists"]:
				_board_cell(row,str(member[stat]) if member.has(stat) else "—",23,tint,false,HORIZONTAL_ALIGNMENT_RIGHT)
			var rounds:=int(r.get("rounds",0))
			var adr:="%.1f"%(float(member.damage)/rounds) if member.has("damage") and rounds>0 else "—"
			_board_cell(row,adr,42,U.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
			var rtg:="%.2f"%float(member.rating) if member.has("rating") else "—"
			_board_cell(row,rtg,42,U.MINT if float(member.get("rating",0.0))>=1.0 else U.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
	U.note(board,"Одна карта   /   Форма и сыгранность   /   Без влияния на FACEIT Elo")
