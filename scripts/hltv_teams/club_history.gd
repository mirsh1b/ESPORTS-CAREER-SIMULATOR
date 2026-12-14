extends RefCounted

const Sheet = preload("res://scripts/hltv_statistics/profile_sheet.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Section = preload("res://scripts/hltv_teams/club_sections.gd")
const Fixtures = preload("res://scripts/hltv_teams/club_fixtures.gd")

static func build(ui,parent: Control,tag: String,compact: bool,open_result: Callable) -> void:
	var wide:=UI.workspace_size(ui).x>=920
	var next_match:=Fixtures.nearest(ui.career,tag)
	var upcoming:=Sheet.card(parent,17)
	upcoming.name="ClubNextFixture"
	Sheet.title(upcoming,"Матч сейчас" if next_match.get("playing",false) else "Ближайший матч","calendar")
	if next_match.is_empty():
		Section.note(upcoming,"На ближайшие %d дней нет матча с известным соперником."%Fixtures.HORIZON)
	else:
		var row:=Sheet.row(upcoming,14,wide)
		Sheet.text(row,Fixtures.timing(next_match),18,K.SKY,true)
		Sheet.text(row,str(next_match.title),17,K.INK,false,-1)
		Fixtures.opponent_link(ui,row,str(next_match.opponent))
	var archive:=Sheet.card(parent,17)
	var events:=_editions(ui.career.get("tournaments",{}),tag)
	Sheet.title(archive,"Турнирная история","cup","Турниров: %d"%events.size() if not events.is_empty() else "")
	if events.is_empty():
		Section.empty(archive,"Команда ещё не участвовала в турнирах","Здесь появятся серии, результаты и ссылки на сетки турниров.")
		return
	Section.note(archive,"Счёт по картам. Первым указан результат выбранного клуба.")
	var rows:=UI.bounded_list(archive,300 if compact else 478,"ClubHistoryRows")
	for event in events:
		_edition(ui,rows,tag,event,wide,open_result)

static func preview(ui,parent: Control,tag: String,open_result: Callable) -> void:
	var fixture:=Fixtures.nearest(ui.career,tag)
	if not fixture.is_empty():
		Section.note(parent,str(fixture.title)+"  ·  "+Fixtures.timing(fixture),K.SKY)
		Fixtures.opponent_link(ui,parent,str(fixture.opponent),25)
		return
	var editions:=_editions(ui.career.get("tournaments",{}),tag)
	if editions.is_empty():
		Section.note(parent,"Пока нет турнирных записей")
	else:
		_cup_link(ui,parent,editions[0],open_result)

static func _editions(state: Dictionary,tag: String) -> Array:
	# The completed cup is copied to archive but remains in events until
	# the next draw. Use the same edition identity as tournament settlement.
	var grouped: Dictionary={}
	for source in ["archive","events"]:
		for event in state.get(source,[]):
			if not event is Dictionary: continue
			if tag not in event.get("teams",[]) and tag not in [event.get("champion",""),event.get("runner_up","")]: continue
			var key:="%s/%d/%d"%[event.get("tier",event.get("name","")),int(event.get("edition",0)),int(event.get("start",0))]
			if not grouped.has(key):
				var copy: Dictionary=event.duplicate()
				copy["matches"]=[]
				copy["archived"]=source=="archive"
				grouped[key]=copy
			# Retain unique matches if one copy is incomplete in an older save.
			var matches: Array=grouped[key]["matches"]
			for series in event.get("matches",[]):
				if not series is Dictionary: continue
				if not matches.any(func(other): return _same_series(series,other)):
					matches.append(series)
	var events:=grouped.values()
	events.sort_custom(func(a,b): return int(a.get("start",0))>int(b.get("start",0)))
	return events

static func _same_series(a: Dictionary,b: Dictionary) -> bool:
	if int(a.get("day",0))!=int(b.get("day",0)) or bool(a.get("final",false))!=bool(b.get("final",false)): return false
	var pair: Array=[a.get("a",""),a.get("b","")]
	return b.get("a","") in pair and b.get("b","") in pair

static func _cup_link(ui,parent: Control,event: Dictionary,open_result: Callable) -> void:
	var title:=Fixtures.cup_name(event)
	var link:=Sheet.button(parent,title+"   ↗",open_result.bind(ui,event),"Открыть сетку и результаты: "+title,18)
	link.disabled=Section.blocked(ui)
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.size_flags_horizontal=Control.SIZE_EXPAND_FILL

static func _edition(ui,parent: Control,tag: String,event: Dictionary,wide: bool,open_result: Callable) -> void:
	var body:=Sheet.row(parent,8,false)
	Sheet.rule(body)
	var heading:=Sheet.row(body,12,wide)
	_cup_link(ui,heading,event,open_result)
	var meta:=Sheet.row(heading,10)
	Sheet.text(meta,Section.date(int(event.get("start",0))),16,K.MUTED,false,-1,K.END)
	var closed: bool=event.get("archived",false) or event.get("finished",false)
	var status:="Архив" if closed else "Идёт турнир"
	var accent:=K.MUTED if closed else K.SKY
	if str(event.get("champion",""))==tag:
		status="Чемпион"
		accent=K.GOLD
	elif str(event.get("runner_up",""))==tag:
		status="Финалист"
		accent=K.SKY
	Section.badge(meta,status,accent,145)
	var played: Array=[]
	for series in event["matches"]:
		if tag in [str(series.get("a","")),str(series.get("b",""))]: played.append(series)
	if played.is_empty():
		Section.note(body,"Нет сохранённых серий" if closed else "Команда пока не сыграла в этом турнире.")
		return
	played.sort_custom(func(a,b): return int(a.get("day",0))>int(b.get("day",0)))
	for series in played:
		_result(ui,body,tag,event,series,wide,open_result)

static func _result(ui,parent: Control,tag: String,event: Dictionary,series: Dictionary,wide: bool,open_result: Callable) -> void:
	var first:=str(series.get("a",""))==tag
	var opponent:=str(series.get("b" if first else "a",""))
	var ours:=int(series.get("a_maps" if first else "b_maps",-1))
	var theirs:=int(series.get("b_maps" if first else "a_maps",-1))
	var winner:=str(series.get("winner",""))
	var technical:=bool(series.get("forfeit",false))
	var score:="—"
	var outcome:="Не сыгран" if technical else "Нет данных"
	var color:=K.MUTED
	if ours>=0 and theirs>=0 and (ours+theirs)>0:
		score="%d : %d"%[ours,theirs]
		if winner.is_empty() and not technical and ours!=theirs:
			winner=tag if ours>theirs else opponent
	if not winner.is_empty() and winner in [tag,opponent]:
		var won:=winner==tag
		outcome="Победа" if won else "Поражение"
		if technical: outcome="Тех. победа" if won else "Тех. поражение"
		color=K.GREEN if won else K.RED
	var row:=Sheet.row(parent,12,wide)
	var match_info:=Sheet.row(row,10)
	match_info.size_flags_stretch_ratio=2.1
	Sheet.text(match_info,Section.date(int(series.get("day",0))),16,K.MUTED,false,106)
	Sheet.text(match_info,"Финал" if series.get("final",false) else "Группа",16,K.INK,true,72)
	Fixtures.opponent_link(ui,match_info,opponent,26)
	var result:=Sheet.row(row,12)
	result.alignment=BoxContainer.ALIGNMENT_END
	var link:=Sheet.button(result,score,open_result.bind(ui,event),"Открыть сетку и результаты турнира",19)
	link.custom_minimum_size.x=96
	link.disabled=Section.blocked(ui)
	Section.badge(result,outcome,color,145)
