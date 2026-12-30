extends RefCounted

## Schedule rows use the same validated snapshot as the playoff report.
const A=preload("res://scripts/hltv_overview.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const P=preload("res://scripts/hltv_playoff_desk.gd")
const D=preload("res://scripts/hltv_tournament_desk.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Names=preload("res://scripts/game_data.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Scene=preload("res://scripts/hltv_scene_ui.gd")

static func show_bracket(ui,key:String,match_id:String="")->void:
	if Sheet.locked(ui):return
	var studio=ui.page_container.find_child("TournamentStudio",true,false)
	if is_instance_valid(studio):
		studio.choose(key)
		if not match_id.is_empty():
			studio.current_match=match_id
			studio._remember()
		studio._set_mode(4)

static func build(ui,parent:Control,event:Dictionary,slots:Array,stage:int,routes:Dictionary,live:Dictionary,details:Callable)->void:
	var desk:=D.card(parent,K.LINE,K.CARD,19)
	desk.name="TournamentEventDesk"
	var key:="%s:%d:%d"%[event.tier,event.get("edition",0),event.get("start",0)]
	var inv:=Sheet.flow(desk,15)
	Sheet.cell(ui,inv,"Инвайты",0,K.MUTED,false,K.START,17)
	var groups:bool=event.get("format")=="GSL_16"
	var direct:Array=event.get("direct",[])
	for tag in direct:
		var b:=D.action(ui,inv,Names.club_display_name(tag),Callable(ui,"_open_club_page").bind(tag))
		b.icon=K.crest(tag,Art.logo(tag))
		b.add_theme_constant_override("icon_max_width",24)
		b.add_theme_stylebox_override("normal",K.skin(K.CLEAR))
		b.disabled=Sheet.locked(ui)
		b.tooltip_text="Прямой инвайт · "+b.text
	if direct.is_empty():Sheet.cell(ui,inv,"Открытый отбор" if event.has("invite_ranks") else "Ожидается жеребьёвка",0,K.INK,true,K.START,16)
	if groups:
		Sheet.cell(ui,inv,"4 группы GSL · по 2 команды в плей-офф",0,K.MUTED,false,K.START,17)
	elif event.has("invite_ranks"):
		var count:=Sheet.cell(ui,inv,"Мест через отбор  %d"%(8-direct.size()),0,K.MUTED,false,K.START,17)
		count.tooltip_text="Места получают лучшие по рейтингу победители BO1 без инвайта. Поражение не отменяет прямой инвайт."
		count.mouse_filter=Control.MOUSE_FILTER_PASS
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	inv.add_child(spacer)
	var bracket:=D.action(ui,inv,"Сетка",show_bracket.bind(ui,key))
	A.decorate(bracket,"tree")
	var report:=D.action(ui,inv,"Итоги",details)
	report.name="TournamentEventDetails_"+str(event.tier)+"_"+str(event.get("edition",0))
	A.decorate(report,"arrow")
	report.disabled=Sheet.locked(ui)
	var rows:=D.stack(desk,0)
	rows.name="Playoff8Bracket"
	var confirmed:Dictionary=routes.confirmed_ids
	var receipts:=P.receipts(event)
	var games:Array[Dictionary]=[]
	var qualifiers:Array=event.get("qualifiers",[])
	if stage<=0:
		for q in qualifiers:
			if not q is Dictionary or str(q.get("a",""))=="" or str(q.get("b",""))=="" or q.a==q.b:continue
			var id:=str(q.get("id",""))
			var stamp:=int(q.get("day",event.get("qualifier_day",0)))
			var state:=str(q.get("status","PENDING"))
			var active:bool=state=="PENDING" and live.get("qualifiers",{}).has(id)
			var m:Dictionary={}
			var serial:=int(q.get("map_id",0))
			if state=="PLAYED" and confirmed.has(serial):
				var recorded:Dictionary=Scene.archive_cache(ui).get("tournament_receipts",{}).get(serial,{})
				if not recorded.is_empty():
					m={"a":recorded.a,"b":recorded.b,"maps":[{"map":recorded.map,"a":recorded.score_a,"b":recorded.score_b,"report_id":serial}]}
			var status: String={"PENDING":"В расписании","PLAYED":"Завершён","WALKOVER":"Технический итог","VOID":"Итог не подтверждён"}.get(state,"Нет данных")
			games.append({"stage":0,"slot":q,"day":stamp,"hour":Calendar.clock_text(P.LifeTime.FIXTURE_TIME),"data":m,"status":status,"active":active,"pending":state=="PENDING","winner":q.get("winner","") if state in ["PLAYED","WALKOVER"] else ""})
		if qualifiers.is_empty() and int(event.get("qualifier_day",0))>0 and not (groups and event.tier=="T3"):
			games.append({"stage":0,"slot":{},"day":event.qualifier_day,"hour":Calendar.clock_text(P.LifeTime.FIXTURE_TIME),"data":{},"status":"Пары не объявлены","active":false,"pending":event.qualifier_day>=ui.career.day,"winner":""})
	var phases:=["OPEN","UPPER","LOWER","DECIDER","QF","SF","FINAL"] if groups else ["QF","SF","FINAL"]
	for code in phases:
		var i:=P.Stages.find(code)
		if stage>=0 and stage!=i:continue
		for slot in P.stage_slots(slots,code):
			var m:=P.match_for(slot,receipts)
			var in_play:Dictionary=live.get("slots",{}).get(str(slot.id),{}) if m.is_empty() else {}
			var active:=not in_play.is_empty()
			games.append({"stage":i,"slot":slot,"day":int(slot.get("day",0)),"hour":Calendar.clock_text(int(slot.get("minute",P.LifeTime.FIXTURE_TIME))),"data":in_play if active else m,"status":P._status(slot,m),"active":active,"pending":m.is_empty() and slot.get("state","") not in ["VOID","DONE"],"winner":m.get("winner","")})
	games.sort_custom(func(a,b):
		if a.active!=b.active:return a.active
		if a.pending!=b.pending:return a.pending
		return a.day<b.day if a.pending else a.day>b.day)
	if games.is_empty():D.copy(ui,rows,"Матчи этапа пока не опубликованы.",18,K.MUTED)
	for game in games:_row(ui,rows,game,routes.go,details,key)

static func _row(ui,rows:Control,game:Dictionary,go:Callable,details:Callable,key:String)->void:
	var m:Dictionary=game.data
	var slot:Dictionary=game.slot
	var id:=str(slot.get("id",""))
	var active:bool=game.active or (game.pending and game.day==ui.career.day)
	var frame:=PanelContainer.new()
	frame.name=P._control("PlayoffSlot",id)
	var style:=K.skin(K.SELECTED if active else K.CARD,K.LINE)
	style.set_border_width_all(0)
	style.border_width_top=1
	if active:
		style.border_width_left=4
		style.border_color=K.SKY
	frame.add_theme_stylebox_override("panel",style)
	rows.add_child(frame)
	var line:=Sheet.row(frame,10)
	line.custom_minimum_size.y=72
	var date:=Sheet.cell(ui,line,D.date(game.day).left(5)+"   "+str(game.hour) if game.day>0 else "—",147,K.MUTED,false,K.MID,17)
	date.tooltip_text=D.date(game.day)
	var caption:String=P.StageTitles[game.stage]
	if game.stage<0:
		var group:=int(slot.slot)/2 if slot.stage=="OPEN" else int(slot.slot)
		caption="ABCD"[group]+" · "+str(preload("res://scripts/pro_circuit.gd").STAGES[slot.stage])
	Sheet.cell(ui,line,caption,155,K.INK,false,K.START,17)
	Sheet.cell(ui,line,"BO%d"%int(slot.get("best_of",1)),47,K.MUTED,false,K.START,15)
	var pair:=Sheet.row(line,7)
	pair.size_flags_stretch_ratio=1.5
	var maps:Array=m.get("maps",[])
	for side in ["a","b"]:
		var tag:=str(m.get(side,slot.get(side,"")))
		if tag.is_empty():
			var unknown:=Sheet.cell(ui,pair,"Не определён",-1,K.DIM,false,K.END if side=="a" else K.START,16)
			unknown.tooltip_text="После жеребьёвки" if game.stage<2 else "Победитель предыдущего этапа"
		else:
			var team:=D.action(ui,pair,Names.club_display_name(tag),Callable(ui,"_open_club_page").bind(tag))
			team.alignment=HORIZONTAL_ALIGNMENT_RIGHT if side=="a" else HORIZONTAL_ALIGNMENT_LEFT
			team.icon_alignment=team.alignment
			team.icon=K.crest(tag,Art.logo(tag))
			team.add_theme_constant_override("icon_max_width",29)
			team.add_theme_constant_override("h_separation",10)
			team.clip_text=true
			team.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			team.custom_minimum_size.x=0
			team.add_theme_stylebox_override("normal",K.skin(K.CLEAR))
			team.add_theme_color_override("font_color",K.GREEN if tag==game.winner else K.WHITE)
			team.disabled=Sheet.locked(ui)
		if side=="a":
			var score:=Control.new()
			score.custom_minimum_size.x=111
			pair.add_child(score)
			var points:Dictionary=maps[0] if game.stage!=3 and maps.size()==1 and maps[0] is Dictionary else {}
			var a:Variant=points.get("a",m.get("a_maps"))
			var b:Variant=points.get("b",m.get("b_maps"))
			if Sheet.recorded(a) and Sheet.recorded(b) and not m.get("forfeit",false):
				A.score(score,0,0,111,72,int(a),int(b),23)
			else:K.txt(score,game.hour if game.pending else "—",0,0,111,72,23,K.SKY,true,K.MID)
	var actions:=Sheet.flow(line,7)
	actions.alignment=FlowContainer.ALIGNMENT_END
	actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	actions.size_flags_stretch_ratio=1.0
	for tile in maps:
		if not tile is Dictionary or not Sheet.recorded(tile.get("a")) or not Sheet.recorded(tile.get("b")):continue
		var serial:=int(tile.get("report_id",0))
		var focus:=P._control("PlayoffQualMap" if game.stage==0 else "PlayoffMap",id,str(serial))
		var title:=str(tile.get("map","")).capitalize()
		if title.is_empty():continue
		if serial<=0 or game.active:
			Sheet.chip(ui,actions,"%s %d:%d"%[title,tile.a,tile.b],K.MUTED)
			continue
		var map:=D.action(ui,actions,title,go.bind(serial,focus))
		map.name=focus
		map.tooltip_text="%s  %d:%d"%[title,tile.a,tile.b]
		if maps.size()==1:
			map.icon=Art.map_art(str(tile.map))
			map.add_theme_constant_override("icon_max_width",48)
		map.disabled=Sheet.locked(ui)
	var series:=str(m.get("series_report_key",""))
	var focus:=P._control("PlayoffSeries",id)
	var action:Callable=show_bracket.bind(ui,key,id) if game.pending else details
	if not series.is_empty():action=go.bind(series,focus)
	elif maps.size()==1 and maps[0] is Dictionary and int(maps[0].get("report_id",0))>0 and not game.active:
		action=go.bind(int(maps[0].report_id),focus)
	if slot.is_empty():
		Sheet.chip(ui,actions,game.status,K.MUTED)
		return
	var more:=D.action(ui,actions,"Матч  ›" if game.pending else "Отчёт  ›",action)
	more.name=focus
	more.tooltip_text="Идёт матч" if game.active else game.status
	more.disabled=Sheet.locked(ui)
	if game.active or (maps.is_empty() and not game.pending):
		Sheet.chip(ui,actions,more.tooltip_text,K.GREEN if game.active else K.MUTED)
