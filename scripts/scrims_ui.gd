extends VBoxContainer

const K=preload("res://scripts/contracts_kit.gd")
const D=preload("res://scripts/cyber_design.gd")
const Room=preload("res://scripts/team_scrims.gd")
const Team=Room.Team
const Dates=Room.Calendar
const PAGE=6
const MINT=Color("#58edc5")
var ui
var club: String
var personal:=false
var selected:=0
var map_index:=0
var revision: Array=[]

static func build(host) -> void:
	var desk=load("res://scripts/scrims_ui.gd").new()
	desk.name="PracticeRoom"
	desk.ui=host
	host.page_container.add_child(desk)
	desk.refresh_from_clock()

func refresh_from_clock() -> void:
	var c: Dictionary=ui.career
	var tag:=Room.key(c)
	if club!=tag:
		club=tag
		personal=false
		selected=0
	var history: Array=c.get("team_life",{}).get("teams",{}).get(tag,{}).get("history",[])
	var current:=[tag,c.day,history.size(),Room.reason(c),int(Dates.state(c).minute)/30]
	if current==revision: return
	revision=current
	_render()

func _select(index: int,only_mine: bool) -> void:
	selected=index
	personal=only_mine
	_render()

func _render() -> void:
	K.clear(self)
	var c: Dictionary=ui.career
	if club.is_empty() or Room.key(c)!=club:
		var empty:=K.block(self,MINT)
		K.line(ui,empty,"Праки доступны в команде",K.INK,19,true)
		K.line(ui,empty,"Собери любительскую пятёрку или подпиши контракт с клубом.",K.DIM)
		K.button(ui,empty,"К составам и контрактам",Callable(ui,"_open_career_page").bind("CAREER"),true)
		return
	var games: Array=[]
	var wins:=0
	var played:=0
	var rating:=0.0
	var kills:=0
	var deaths:=0
	for e in Team.summary(c,club).get("history",[]):
		if e.kind!="SCRIM" or not e.has("report"): continue
		var mine:=false
		for row in e.report.get("board",[]):
			if row.id!="you": continue
			mine=true
			played+=1
			kills+=int(row.kills)
			deaths+=int(row.deaths)
			rating+=float(row.rating)
		if personal and not mine: continue
		games.append(e)
		if e.report.won: wins+=1
	var hero:=K.block(self,MINT,10,Color("#102731"))
	var top:=D.row(hero,D.width(ui)>=980,12)
	var info:=D.column(top,1.3)
	K.line(ui,info,"PRACTICE ROOM    /    ПРАКИ   5 × 5",MINT,12,true)
	K.line(ui,info,Team.team_snapshot(c,{"key":club}).name,K.INK,20,true,true)
	var stats:=D.row(top,true,12)
	K.figure(ui,stats,"Карты",str(games.size()),K.INK)
	K.figure(ui,stats,"Победы","%d%%"%roundi(100.0*wins/games.size()) if games.size() else "—",MINT)
	K.figure(ui,stats,"Мой рейтинг","%.2f"%(rating/played) if played else "—",K.GOLD)
	K.figure(ui,stats,"Мой K/D","%.2f"%(float(kills)/maxi(1,deaths)) if played else "—",K.SKY)
	var bar:=K.flow(hero,8)
	var picker:=OptionButton.new()
	picker.custom_minimum_size=Vector2(146,32)
	for title in Team.Attr.MAPS: picker.add_item(title)
	picker.select(map_index)
	picker.item_selected.connect(func(index):map_index=index)
	bar.add_child(picker)
	var reason:=Room.reason(c)
	var start:=K.button(ui,bar,"Найти прак  ›",_start,true)
	start.disabled=not reason.is_empty()
	K.line(ui,bar,"   "+(reason if start.disabled else "Соперник твоего уровня  ·  Форма и сыгранность  ·  Без Elo"),K.DIM,13)
	var schedule:=PackedStringArray()
	for slot in Team.day_sessions(c,club,c.day):
		if slot.get("done",false) or slot.start<Dates.state(c).minute: continue
		var title:=Team.focus_label(slot,true)
		for rival in slot.teams:
			if rival.key!=club: title="Прак с "+str(Team.team_snapshot(c,rival).name)
		schedule.append(Dates.clock_text(slot.start)+"  "+title)
	if not schedule.is_empty(): K.line(ui,hero,"Сегодня     "+"     /     ".join(schedule),MINT,13,true)
	var b: Dictionary=c.get("club_market",{}).get("clubs",{}).get(club,{})
	var guest: Dictionary=b.get("tryout",b.get("last_tryout",{}))
	if not guest.is_empty():
		K.line(ui,hero,"Просмотр   ·   %s   /   %s   ·   %s   ·   %d из 3 карт   ·   Рекомендовал %s"%[guest.name,guest.role,guest.get("decision","Идёт оценка"),guest.maps.size(),guest.sponsor],K.GOLD,13,true)
	var layout:=D.row(self,D.width(ui)>=940,10)
	var rail:=D.column(layout,0.82)
	var tabs:=D.row(rail,true,6)
	K.tab(ui,tabs,"Вся команда",_select.bind(0,false),not personal)
	K.tab(ui,tabs,"Мои карты",_select.bind(0,true),personal)
	if games.is_empty():
		K.line(ui,rail,"Здесь появятся сыгранные карты, счёт и статистика игроков.",K.DIM,14,false,true)
		return
	selected=clampi(selected,0,games.size()-1)
	var first:=selected/PAGE*PAGE
	for i in range(first,mini(first+PAGE,games.size())):
		var e: Dictionary=games[i]
		var r: Dictionary=e.report
		var time:=int(r.get("start_minute",-1))
		var stamp:=Dates.date_text(e.day)+("  "+Dates.clock_text(time) if time>=0 else "")
		var rival:=str(r.get("opponent_team",{}).get("name",r.opponent))
		var button:=K.button(ui,rail,"%s    ·    %s\n%d : %d     %s"%[stamp,r.map,r.own,r.enemy,rival],_select.bind(i,personal),false)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y=54
		button.clip_text=true
		button.tooltip_text=rival
		button.add_theme_color_override("font_color",MINT if r.won else K.ROSE)
		if i==selected: button.add_theme_stylebox_override("normal",K.Portal.surface(Color("#203e51"),MINT,8))
	if games.size()>PAGE:
		var nav:=D.row(rail,true,6)
		K.button(ui,nav,"‹",_select.bind(first-PAGE,personal)).disabled=first==0
		K.cell(ui,nav,"%d / %d"%[first/PAGE+1,ceili(float(games.size())/PAGE)],-1,K.DIM,true,HORIZONTAL_ALIGNMENT_CENTER)
		K.button(ui,nav,"›",_select.bind(first+PAGE,personal)).disabled=first+PAGE>=games.size()
	_detail(D.column(layout,1.65),games[selected].report)

func _start() -> void:
	if Room.key(ui.career)==club: ui._career_action("scrim",Team.Attr.MAPS[map_index])

func _detail(parent: Control,r: Dictionary) -> void:
	var box:=K.block(parent,MINT if r.won else K.ROSE)
	K.line(ui,box,"%s     %d : %d     /     %s"%[r.map,r.own,r.enemy,"Победа" if r.won else "Поражение"],MINT if r.won else K.ROSE,17,true)
	if not r.get("round_log",[]).is_empty():
		var strip:=K.flow(box,3)
		for rnd in r.round_log:
			var mark:=ColorRect.new()
			mark.custom_minimum_size=Vector2(13,10)
			mark.color=MINT if rnd.won else K.ROSE
			mark.tooltip_text="Раунд %d  ·  %s  ·  %d : %d"%[rnd.number,rnd.side,rnd.own_score,rnd.enemy_score]
			strip.add_child(mark)
	for side in ["","opponent_"]:
		var title:=str(r.get("own_team" if side=="" else "opponent_team",{}).get("name",club if side=="" else r.opponent))
		var header:=D.row(box,true,4)
		K.cell(ui,header,title,-1,K.SKY,true)
		for title_cell in ["K","D","A","ADR","Рейт."]:
			K.cell(ui,header,title_cell,50 if title_cell.length()>1 else 28,K.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT,12)
		for row in r.get(side+"board",[]):
			var line:=D.row(box,true,4)
			var tint:=MINT if row.id=="you" else K.INK
			K.cell(ui,line,("Ты  ·  " if row.id=="you" else "")+str(row.name),-1,tint,true)
			for stat in ["kills","deaths","assists"]:
				K.cell(ui,line,str(row[stat]),28,tint,false,HORIZONTAL_ALIGNMENT_RIGHT)
			K.cell(ui,line,"%.1f"%(float(row.get("damage",0))/maxi(1,int(r.rounds))),50,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
			K.cell(ui,line,"%.2f"%row.rating,50,MINT if row.rating>=1.0 else K.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
