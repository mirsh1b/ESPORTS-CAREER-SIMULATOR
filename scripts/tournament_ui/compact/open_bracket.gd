extends RefCounted
const U=preload("res://scripts/tournament_ui/compact/skin.gd")
const Lanes=preload("res://scripts/tournament_ui/compact/bracket_lanes.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Desk=preload("res://scripts/hltv_tournament_desk.gd")
const Stats=preload("res://scripts/open_circuit_score_ui.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Dates=preload("res://scripts/career_calendar.gd")
const Circuit=preload("res://scripts/amateur_circuit.gd")

static func build(ui,parent:Control,e:Dictionary,archived:bool,stage:int,resolve:Callable,registration:Callable,mix:Callable)->void:
	var section:=BoxContainer.new()
	section.name="OpenCircuitEventDesk"
	section.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation",12)
	parent.add_child(section)
	var start:=int(e.get("start",0))
	section.set_meta("edition_start",start)
	var prize:=int(e.prize) if Sheet.recorded(e.get("prize")) else -1
	var header:=U.panel(section,U.SURFACE,18,14,8)
	var side:=header.get_parent() as Control
	var stamp:=Sheet.row(header,8);U.icon(stamp,"cup",U.GREEN,20)
	U.label(stamp,"КУБОК МИКСОВ",15,U.GREEN,true,1)
	U.label(header,str(e.get("name","Турниры миксов")),29,U.INK,true,1)
	if start>0:U.label(header,Desk.span(start,Circuit.Format.final_day(e)),17,U.BODY,false,1)
	Desk.rule(header,U.EDGE)
	var prize_row:=Sheet.row(header,8)
	U.label(prize_row,"На победителя",17,U.MUTED,false,1)
	U.label(prize_row,"$"+U.Kit.grouped(prize) if prize>=0 else "—",23,U.GOLD,true)
	var format_row:=Sheet.row(header,8)
	U.label(format_row,"Сетка",17,U.MUTED,false,1);U.label(format_row,"4 пятёрки",18,U.INK,true)
	# Small in-game map photographs anchor the draw in the recorded matches.
	# Do not picture or predict a map that was not actually played.
	var map_names:Array[String]=[]
	for receipt in e.get("results",[]):
		if not receipt is Dictionary or str(receipt.get("kind",""))=="FORFEIT":continue
		var settled:Array=receipt.get("maps",[]) if receipt.get("maps") is Array else []
		for m in settled:
			if m is Dictionary:
				var id:=str(m.get("map","")).strip_edges()
				if not id.is_empty() and id not in map_names:map_names.append(id)
	if not map_names.is_empty():
		Desk.rule(header,U.EDGE)
		U.label(header,"СЫГРАННЫЕ КАРТЫ",15,U.MUTED,true)
		var maps_row:=Sheet.row(header,6)
		for id in map_names.slice(0,3):
			var thumb:=PanelContainer.new()
			thumb.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			thumb.custom_minimum_size.y=57
			thumb.clip_contents=true
			thumb.add_theme_stylebox_override("panel",U.skin(U.DEEP,U.EDGE,0,0))
			maps_row.add_child(thumb)
			var pic:=TextureRect.new();pic.texture=Art.map_art(id);pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
			thumb.add_child(pic)
			var dark:=ColorRect.new();dark.color=Color("#07101b80");dark.mouse_filter=Control.MOUSE_FILTER_IGNORE;thumb.add_child(dark)
			var map_label:=U.label(thumb,id,15,U.INK,true,1)
			map_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;map_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not archived:
		var toolbar:=Sheet.flow(header,6)
		if mix.is_valid():U.action(ui,toolbar,"Мой микс в LINK",mix,U.GREEN).disabled=Sheet.locked(ui)
		U.action(ui,toolbar,"Состав и регистрация  →",registration,U.GREEN).disabled=Sheet.locked(ui)
		if e.has("final_offset") and not e.has("teams"):
			U.label(header,"Заявки до "+Desk.date(start-1)+", 22:00",16,U.MUTED,false,1)
	var board:=U.panel(section,U.BG,16,13,8)
	var content:=board.get_parent() as Control
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var place:=func():
		section.vertical=section.size.x<1190
		side.size_flags_horizontal=Control.SIZE_EXPAND_FILL if section.vertical else Control.SIZE_FILL
		side.custom_minimum_size.x=0 if section.vertical else clampf(section.size.x*.235,285,418)
		side.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	section.resized.connect(place);place.call()
	if e.is_empty():
		U.label(board,"Расписание ещё не опубликовано",22,U.INK,true,1)
		U.label(board,"Полуфиналы и финал в разные дни в 18:00. Заявка и голосование доступны в LINK.",17,U.MUTED,false,1)
		return
	var bracket_title:=Sheet.row(board,9)
	U.label(bracket_title,"Сетка матчей",23,U.INK,true,1)
	var finished:=0
	for k in 3:
		var sides:Array=e.get("finalists",[]) if k==2 else [k*2,k*2+1]
		if not (resolve.call(e,k,sides) as Dictionary).is_empty():finished+=1
	U.badge(bracket_title,"Сыграно  %d / 3"%finished,U.GREEN if finished>0 else U.MUTED)
	Desk.rule(board,U.EDGE)
	var graph:=Lanes.new()
	graph.max_column=870.0
	graph.name="OpenCircuitKnockout"
	board.add_child(graph)
	var semi_idx:=-1
	var final_idx:=-1
	if stage!=3:
		semi_idx=graph.stage(U.round_title(board,"Полуфиналы","BO1",U.BLUE))
		for i in 2:
			var p:=[i*2,i*2+1]
			var card:=_tile(ui,board,e,i,p,resolve.call(e,i,p),archived)
			graph.game(semi_idx,card,"sf%d"%i)
	if stage<0 or stage==3:
		var pair:Array=e.get("finalists",[])
		var match_data:Dictionary=resolve.call(e,2,pair)
		final_idx=graph.stage(U.round_title(board,"Финал","BO%d"%int(match_data.get("best_of",e.get("final_bo",1))),U.GOLD))
		graph.game(final_idx,_tile(ui,board,e,2,pair,match_data,archived),"final",["sf0","sf1"])
	if archived:
		var winner:=int(e.get("champion",-1))
		var band:=Sheet.row(U.panel(board,U.DEEP,13,7,0),10)
		U.icon(band,"cup",U.GOLD)
		U.label(band,"Чемпион",17,U.GOLD,true)
		U.label(band,Stats.team_name(e,winner) if winner>=0 and not Stats.slot(e,winner).is_empty() else "Не определён",20,U.INK,true,1)

static func _tile(ui,parent:Control,e:Dictionary,index:int,pair:Array,played:Dictionary,archived:bool)->Control:
	var final:=index==2
	var day:=int(played.get("day",Circuit.Format.final_day(e) if final else int(e.get("start",0))))
	var bo:=int(played.get("best_of",e.get("final_bo",1) if final else 1))
	var technical:=str(played.get("kind",""))=="FORFEIT"
	var completed:=not played.is_empty()
	var absent:=archived or (day>0 and int(ui.career.get("day",0))>day)
	var status:="Технический итог" if technical else ("Завершён" if completed else ("Нет записи" if absent else ("Ждём участников" if final and pair.size()!=2 else "В расписании")))
	var tint:=U.GOLD if final else U.BLUE
	var box:=U.panel(parent,U.DEEP,11,7,4,U.EDGE.lerp(tint,.25) if final else U.EDGE)
	var card:=box.get_parent() as Control
	card.name="OpenCircuitFixture_"+str(index)
	var header:=Sheet.row(box,7)
	U.label(header,("ФИНАЛ" if final else "ПОЛУФИНАЛ %d"%(index+1))+"  ·  BO%d"%bo,15,tint,true,1)
	U.label(header,Desk.date(day).left(5)+"  "+Dates.clock_text(Circuit.TIME),15,U.MUTED)
	var raw:=str(played.get("score","")).split(":")
	var valid:=raw.size()==2 and raw[0].is_valid_int() and raw[1].is_valid_int() and int(raw[0])>=0 and int(raw[1])>=0
	for side in 2:
		var id:=int(played.get("a" if side==0 else "b",pair[side] if pair.size()>side else -1))
		var team:=Stats.slot(e,id)
		var won:=not team.is_empty() and id==int(played.get("winner",-1))
		var row:=Sheet.row(U.panel(box,U.RAISED.lerp(U.GREEN,.08) if won else U.SURFACE,7,2,0,U.RAISED),6)
		var name:=Stats.team_name(e,id) if not team.is_empty() else ("Победитель полуфинала %d"%(side+1) if final and pair.is_empty() and not completed else "Участник не определён")
		U.label(row,"✓" if won else "·",16,U.GREEN if won else U.MUTED,true)
		# The optional participant-route API is supplied by the companion match-stats change.
		# Before that API is present, show plain text rather than a dead action.
		var team_route:=Callable(Stats,"open_team")
		if not team.is_empty() and team_route.is_valid():
			var squad:=U.action(ui,row,name,team_route.bind(ui,e,id,played),U.INK)
			squad.name="OpenCupSide_%d_%d"%[index,side]
			squad.alignment=HORIZONTAL_ALIGNMENT_LEFT
			squad.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			squad.clip_text=true;squad.custom_minimum_size.y=26
			squad.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			squad.tooltip_text="Открыть состав: %s · Заявка №%d"%[name,id+1]
			squad.disabled=Sheet.locked(ui)
		else:
			var label:=U.label(row,name,19,U.INK,true,1)
			if not team.is_empty():label.tooltip_text="%s · Заявка №%d"%[name,id+1]
		if str(team.get("key",""))=="player":U.badge(row,"ВЫ",U.GREEN)
		U.label(row,("В" if won else "—") if technical or not valid else str(raw[side]),21,U.GREEN if won else U.BODY,true)
	var foot:=Sheet.flow(box,8)
	U.badge(foot,status,U.GOLD if technical else (U.GREEN if completed else U.MUTED))
	if completed and not technical:
		var titles:=PackedStringArray()
		for m in played.get("maps",[]):
			if m is Dictionary and not str(m.get("map","")).is_empty():titles.append((str(m.map)+" "+str(m.get("score",""))).strip_edges())
		if titles.is_empty() and not str(played.get("map","")).is_empty():titles.append(str(played.map))
		if not titles.is_empty():U.label(foot,"  /  ".join(titles),15,U.BODY)
		Stats.map_links(ui,foot,e,played)
		var stats:=foot.find_child("OpenCircuitMapStats",false,false) as Button
		if stats:stats.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	return card
