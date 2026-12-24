extends VBoxContainer

const K=preload("res://scripts/contracts_kit.gd")
const U=preload("res://scripts/scrim_design.gd")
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
var pending:=false

static func build(host) -> void:
	var desk=load("res://scripts/scrims_ui.gd").new()
	desk.name="PracticeRoom"
	desk.ui=host
	desk.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	desk.add_theme_constant_override("separation",10)
	host.page_container.add_child(desk)
	desk.refresh_from_clock()

func refresh_from_clock() -> void:
	var c: Dictionary=ui.career
	var tag:=Room.key(c)
	if club!=tag:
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
	day=value
	rival_page=0
	confirm=""
	notice=""
	_render()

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
	wide=U.D.width(ui)>=930
	if club.is_empty() or Room.key(c)!=club:
		var empty:=U.cover(self,"ANCIENT",220)
		U.label(empty,"PRACTICE ROOM    /    5 × 5",14,U.MINT,true)
		U.label(empty,"Нужна команда",26,U.INK,true)
		U.note(empty,"Собери любительскую пятёрку или подпиши контракт с клубом.")
		U.button(U.row(empty),"Открыть составы и контракты",Callable(ui,"_open_career_page").bind("CAREER"),false,true)
		return
	leader=Captain.identity(c)
	if leader!="you" and tab==1: tab=0
	var head:=U.row(U.card(self,U.DARK,U.EDGE,10),14,wide)
	var brand:=U.row(head,10)
	U.logo(brand,club,38)
	var caption:=U.stack(brand,1.0,1)
	U.label(caption,"PRACTICE ROOM",17,U.MINT,true)
	U.label(caption,Team.team_snapshot(c,{"key":club}).name,14,U.DIM,true,true)
	var tabs:=U.row(head,6)
	for i in TABS.size():
		if i==1 and leader!="you": continue
		var b:=U.button(tabs,TABS[i],_open.bind(i),tab==i,false,true)
		b.name="ScrimTab%d"%i
		b.custom_minimum_size.x=125
	if not notice.is_empty():
		U.note(self,notice,U.MINT if success else U.GOLD)
	day=clampi(day,c.day,c.day+Slots.DAYS-1)
	if tab==2:
		_history(c)
		return
	var dates:=U.row(self,6)
	for at in range(int(c.day),int(c.day)+Slots.DAYS):
		var n:=Slots.on_day(c,at).size()
		var title:="Сегодня" if at==c.day else ("Завтра" if at==c.day+1 else Dates.weekday_text(at))
		var b:=U.button(dates,title+"\n"+Dates.date_text(at).left(5)+("   •" if n else ""),_date.bind(at),day==at,false,true)
		b.custom_minimum_size.y=54
		b.tooltip_text=Dates.display_date(at)+"   ·   Согласовано карт — "+str(n)
	if tab==0: _schedule(c)
	else: _search(c)

func _schedule(c: Dictionary) -> void:
	var layout:=U.row(self,10,wide)
	var left:=U.stack(layout,1.48)
	var right:=U.stack(layout,1.0)
	var list:=Room.upcoming(c)
	var booked:=Slots.on_day(c,day)
	var featured: Dictionary=booked[0] if not booked.is_empty() else (list[0] if not list.is_empty() else {})
	if featured.is_empty():
		var hero:=U.cover(left,"MIRAGE",175)
		U.label(hero,"ПЛАНИРОВАНИЕ    /    "+Dates.display_date(day),13,U.MINT,true)
		if leader=="you":
			U.label(hero,"Выбери спарринг-партнёра",23,U.INK,true,true)
			U.note(hero,"Согласуй карту и время. За 30 минут до игры придёт напоминание.")
			U.button(U.row(hero),"Найти прак   ↗",_open.bind(1),false,true).name="ScrimSearch"
		else:
			U.label(hero,"Ожидаем расписание",23,U.INK,true,true)
			U.note(hero,"Когда капитан согласует игру, здесь появятся соперник, карта и время.")
	else:
		var hero:=U.cover(left,featured.map,175)
		U.label(hero,"СОГЛАСОВАНО     /     "+Dates.display_date(featured.day),13,U.MINT,true)
		var bar:=U.row(hero,10)
		U.label(bar,Dates.clock_text(featured.start),29,U.INK,true)
		U.logo(bar,featured.rival,34)
		U.label(bar,featured.name,22,U.INK,true,true)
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
		U.label(line,Dates.clock_text(entry.start),17,U.MINT,true)
		if not entry.get("booked",false):
			U.label(line,Team.focus_label(entry,true),14,U.DIM,true,true)
			continue
		U.logo(line,entry.rival,26)
		U.label(line,entry.name+"   ·   "+entry.map,14,U.INK,true,true)
		if leader=="you" and confirm==entry.id:
			U.button(line,"Да, отменить",_change.bind("cancel",entry),true)
			U.button(line,"Нет",_ask_cancel.bind(""))
			if entry.day==c.day and entry.start-c.calendar.minute<30:
				U.note(timeline,"До начала меньше 30 минут. Отмена считается неявкой.",U.GOLD)
		elif leader=="you": U.button(line,"Отменить",_ask_cancel.bind(entry.id))
		var roster:=PackedStringArray()
		for member in Team.team_snapshot(c,entry.teams[0]).members:
			roster.append("Ты" if member.id=="you" else member.name)
		U.note(timeline,"  /  ".join(roster))
	if not any: U.note(timeline,"Командных сборов на эту дату нет.")
	var inbox:=U.card(right,U.ACTIVE,Color("#286054"))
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
		U.label(line,offer.name,15,U.INK,true,true)
		U.label(line,Dates.clock_text(offer.start)+"   "+offer.map,14,U.MINT,true)
		var actions:=U.row(inbox)
		U.button(actions,"Согласовать",_change.bind("accept",offer),false,true,true)
		U.button(actions,"Отклонить",_change.bind("pass",offer),false,false,true)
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
	var layout:=U.row(self,10,wide)
	var left:=U.stack(layout,1.14)
	var right:=U.stack(layout,1.0)
	var map_name:=str(Team.Attr.MAPS[map_index])
	var hero:=U.cover(left,map_name,121)
	U.label(hero,"01    /    КАРТА    ·    5 × 5",13,U.MINT,true)
	U.label(hero,map_name,26,U.INK,true)
	var maps:=U.row(left,5)
	for i in Team.Attr.MAPS.size():
		U.button(maps,Team.Attr.MAPS[i],_map.bind(i),map_index==i,false,true)
	var times:=U.card(left)
	U.label(times,"02    /    Время старта",16,U.INK,true)
	var options:=Room.time_options(c,day)
	var available: Array=[]
	for at in range(600,1261,30):
		if options[at].is_empty():
			available.append(at)
	if not start in available: start=available.front() if not available.is_empty() else 0
	var grid:=GridContainer.new()
	grid.columns=6 if U.D.width(ui)>780 else 4
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	times.add_child(grid)
	for at in range(600,1261,30):
		var b:=U.button(grid,Dates.clock_text(at),_time.bind(at),at==start,false,true)
		b.disabled=not at in available
		b.tooltip_text=options[at]
	U.note(times,"Бронь минимум за 90 минут. До двух карт в день. Время местное, как на игровых часах.")
	if start==0 or Slots.on_day(c,day).size()>=2:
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
	var played:=0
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
		if filter_map and r.map!=Team.Attr.MAPS[filter_map-1]: continue
		var mine:=false
		for member in r.get("board",[]):
			if member.get("id")!="you": continue
			mine=true
			played+=1
			kills+=int(member.get("kills",0))
			deaths+=int(member.get("deaths",0))
			rating+=float(member.get("rating",0))
		if personal and not mine: continue
		games.append(event)
		if r.won: wins+=1
	if personal:
		games.sort_custom(func(a,b):
			if a.day!=b.day: return a.day>b.day
			return int(a.report.get("start_minute",-1))>int(b.report.get("start_minute",-1)))
	var stats:=U.row(U.card(self,U.DARK),12,wide)
	var filters:=U.row(stats)
	U.button(filters,"Мои праки",_scope.bind(true),personal)
	U.button(filters,"Моя команда",_scope.bind(false),not personal)
	K.picker(filters,["Все карты"]+Team.Attr.MAPS,filter_map,"Карта",_filter)
	var metrics:=U.row(stats)
	U.metric(metrics,"КАРТЫ",str(games.size()))
	U.metric(metrics,"ПОБЕДЫ","%d%%"%roundi(100.0*wins/games.size()) if games.size() else "—",U.MINT)
	U.metric(metrics,"МОЙ K/D","%.2f"%(float(kills)/maxi(1,deaths)) if played else "—")
	U.metric(metrics,"МОЙ РЕЙТ.","%.2f"%(rating/played) if played else "—",U.GOLD)
	if games.is_empty():
		var empty:=U.cover(self,"NUKE",159)
		U.label(empty,"Нет карт по этим условиям",22,U.INK,true)
		U.note(empty,"Результаты появятся после игры. Праки развивают форму и сыгранность без изменения FACEIT Elo.")
		if leader=="you": U.button(U.row(empty),"Найти прак   ↗",_open.bind(1),false,true)
		return
	selected=clampi(selected,0,games.size()-1)
	var layout:=U.row(self,10,wide)
	var rail:=U.stack(layout,0.86)
	var first:=selected/PAGE*PAGE
	for i in range(first,mini(first+PAGE,games.size())):
		var e: Dictionary=games[i]
		var r: Dictionary=e.report
		var time:=int(r.get("start_minute",-1))
		var stamp:=Dates.date_text(e.day)+("  "+Dates.clock_text(time) if time>=0 else "")
		var rival:=str(r.get("opponent_team",{}).get("name",r.opponent))
		var b:=U.button(rail,"%s   ·   %s\n%d : %d     %s"%[stamp,r.map,r.own,r.enemy,rival],_choose.bind(i),i==selected,false,true)
		b.custom_minimum_size.y=64
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text=rival
		b.add_theme_color_override("font_color",U.MINT if r.won else U.RED)
		U.Art.club_button(b,str(r.opponent),30)
	if games.size()>PAGE: _pager(rail,selected/PAGE,games.size(),_page)
	_detail(U.stack(layout,1.7),games[selected].report)

func _detail(parent: Control,r: Dictionary) -> void:
	var hero:=U.cover(parent,r.map,100)
	var line:=U.row(hero)
	U.label(line,r.map+"   /   "+("ПОБЕДА" if r.won else "ПОРАЖЕНИЕ"),15,U.MINT if r.won else U.RED,true,true)
	U.label(line,"%d  :  %d"%[r.own,r.enemy],26,U.INK,true)
	if not r.get("round_log",[]).is_empty():
		var strip:=K.flow(hero,3)
		for rnd in r.round_log:
			var mark:=ColorRect.new()
			mark.custom_minimum_size=Vector2(12,10)
			mark.color=U.MINT if rnd.won else U.RED
			mark.tooltip_text="Раунд %d  ·  %s  ·  %d : %d"%[rnd.number,rnd.side,rnd.own_score,rnd.enemy_score]
			strip.add_child(mark)
	var board:=U.card(parent,U.TILE,U.EDGE,10)
	board.add_theme_constant_override("separation",4)
	for side in ["","opponent_"]:
		if side!="": U.rule(board)
		var title:=str(r.get("own_team" if side=="" else "opponent_team",{}).get("name",club if side=="" else r.opponent))
		var header:=U.row(board,4)
		K.cell(ui,header,title,-1,U.GOLD,true)
		for field in ["K","D","A","ADR","Рейт."]:
			K.cell(ui,header,field,52 if field.length()>1 else 30,U.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT,12)
		for member in r.get(side+"board",[]):
			var row:=U.row(board,4)
			var tint:=U.MINT if member.id=="you" else U.INK
			K.cell(ui,row,("Ты  ·  " if member.id=="you" else "")+str(member.name),-1,tint,true)
			for stat in ["kills","deaths","assists"]:
				K.cell(ui,row,str(member.get(stat,0)),30,tint,false,HORIZONTAL_ALIGNMENT_RIGHT)
			K.cell(ui,row,"%.1f"%(float(member.get("damage",0))/maxi(1,int(r.rounds))),52,U.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
			K.cell(ui,row,"%.2f"%member.rating,52,U.MINT if member.rating>=1.0 else U.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
