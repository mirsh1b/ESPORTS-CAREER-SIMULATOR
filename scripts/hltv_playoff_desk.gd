extends RefCounted

const U=preload("res://scripts/tournament_ui/compact/skin.gd")
const Lanes=preload("res://scripts/tournament_ui/compact/bracket_lanes.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Desk=preload("res://scripts/hltv_tournament_desk.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Names=preload("res://scripts/game_data.gd")
const Art=preload("res://scripts/visual_assets.gd")
const LifeTime=preload("res://scripts/life_activity_time.gd")
const Stages:=["QUALIFIER","QF","SF","FINAL"]
const StageTitles:=["Квалификация","Четвертьфиналы","Полуфиналы","Финал"]
const Format:="PLAYOFF_8"

static func published_dates(event: Dictionary) -> Dictionary:
	var dates: Dictionary={}
	var qualifier_day:=int(event.get("qualifier_day",0))
	if qualifier_day>0: dates["QUALIFIER"]=qualifier_day
	var days: Variant=event.get("days",[])
	if days is Array:
		if event.get("format")=="GSL_16": days=days.slice(3)
		for i in range(mini(3,days.size())):
			if Sheet.recorded(days[i]) and int(days[i])>0: dates[Stages[i+1]]=int(days[i])
	return dates

static func window(event: Dictionary) -> String:
	var first:=int(event.get("start",0))
	var last:=int(event.get("end",0))
	return Desk.span(first,last) if first>0 and last>=first else Desk.date(first)

static func stamp(event: Dictionary,stage: int,today: int) -> String:
	var dates:=published_dates(event)
	var day:=int(dates.get(Stages[stage],0))
	if day<=0: return StageTitles[stage]+"  ·  Дата не назначена"
	var marker:=("Сегодня" if day==today else Calendar.weekday_text(day))+" "+Desk.date(day).left(5)
	var kickoff:=preload("res://scripts/pro_cup_schedule.gd").minute(event,day)
	return "%s   %s  ·  %s"%[marker,Calendar.clock_text(kickoff),StageTitles[stage]]

# The view indexes real match receipts only once for this edition. An
# ambiguous duplicate disables score/navigation rather than picking a winner.
static func receipts(event: Dictionary) -> Dictionary:
	var out: Dictionary={}
	var conflicted: Dictionary={}
	for row in event.get("matches",[]):
		if not row is Dictionary or bool(row.get("settlement_rejected",false)): continue
		var id:=str(row.get("id",""))
		if id.is_empty() or conflicted.has(id): continue
		if out.has(id):
			conflicted[id]=true
			out.erase(id)
		else: out[id]=row
	return out

static func stage_slots(slots: Array,stage: String) -> Array[Dictionary]:
	var selected: Array[Dictionary]=[]
	var seen: Dictionary={}
	for slot in slots:
		if not slot is Dictionary or slot.get("stage","")!=stage: continue
		var id:=str(slot.get("id",""))
		if id.is_empty() or seen.has(id): continue
		seen[id]=true
		selected.append(slot)
	selected.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.get("slot",0))<int(b.get("slot",0)))
	return selected

static func match_for(slot: Dictionary,index: Dictionary) -> Dictionary:
	var id:=str(slot.get("id",""))
	var record: Dictionary=index.get(id,{})
	if record.is_empty() or record.get("stage","")!=slot.get("stage","") or int(record.get("slot",-1))!=int(slot.get("slot",-2)): return {}
	if int(record.get("day",0))!=int(slot.get("day",-1)): return {}
	var a:=str(slot.get("a",""))
	var b:=str(slot.get("b",""))
	var x:=str(record.get("a",""))
	var y:=str(record.get("b",""))
	if record.get("bye",false):
		return record if preload("res://scripts/pro_bracket_outcomes.gd").valid_bye(record,slot) else {}
	if a.is_empty() or b.is_empty() or a==b or not ((a==x and b==y) or (a==y and b==x)): return {}
	return record

static func _states(ui,parent: Control,title: String,tint: Color) -> void:
	Desk.copy(ui,parent,title,14,tint,true)

static func _shortage_text(m: Dictionary) -> String:
	var lines:=PackedStringArray()
	var info: Variant=m.get("shortages")
	if not info is Dictionary: return ""
	for tag in info:
		var row: Variant=info[tag]
		if not row is Dictionary or not Sheet.recorded(row.get("ready")) or not row.get("blocks") is Dictionary: continue
		var parts:=PackedStringArray()
		for issue in row.blocks:
			parts.append("%s (%s)"%[issue,row.blocks[issue]])
		lines.append("%s · собрались %d из 5"%[tag,int(row.ready)]+(" · "+", ".join(parts) if not parts.is_empty() else ""))
	return "\n".join(lines)

static func _status(slot: Dictionary,match_data: Dictionary) -> String:
	if not match_data.is_empty():
		if match_data.get("bye",false): return "Без соперника" if match_data.winner!="" else "Обе ветки пусты"
		if match_data.get("forfeit",false) and match_data.get("winner","")=="": return "Двойная неявка"
		return "Технический итог" if bool(match_data.get("forfeit",false)) else "Завершён"
	match str(slot.get("state","")):
		"BYE": return "Без соперника"
		"READY": return "По календарю"
		"VOID": return "Не состоялся"
		"DONE": return "Счёт недоступен"
	return "Ждём участников"

static func _club(ui,body: Control,tag: String,fallback: String,won: bool,open_team: Callable,value: String="—") -> void:
	var row:=Sheet.band(body,Color("#213b39") if won else Desk.PANEL,32)
	if tag.is_empty():
		Sheet.cell(ui,row,fallback,-1,Desk.SILVER,false,HORIZONTAL_ALIGNMENT_LEFT,15)
	else:
		var b:=Sheet.action(ui,row,Names.club_display_name(tag),open_team.bind(tag),Desk.BLUE,-1)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y=30
		b.add_theme_font_size_override("font_size",15)
		b.tooltip_text="Открыть команду: "+Names.club_display_name(tag)
		if won: b.add_theme_color_override("font_color",Desk.LIVE)
		b.disabled=Sheet.locked(ui)
		Art.club_button(b,tag,20)
	Sheet.cell(ui,row,value,44,Desk.LIVE if won else Desk.INK,true,HORIZONTAL_ALIGNMENT_RIGHT,16)

static func _qualifiers(ui,parent: Control,event: Dictionary,open_team: Callable,open_map: Callable, confirmed: Dictionary,live_qualifiers: Dictionary) -> void:
	var body:=Desk.card(parent,Desk.BLUE,Desk.PANEL,8,true)
	body.name="PlayoffQualification"
	if event.get("format")=="GSL_16" and event.tier=="T3":
		Desk.copy(ui,body,"Состав групп определяют прямые приглашения и результаты отбора в T2.",15,Desk.SILVER)
		return
	var day:=int(event.get("qualifier_day",0))
	var pairs: Array=event.get("qualifiers",[])
	var won:=0
	for q in pairs:
		if q is Dictionary and str(q.get("status","")) in ["PLAYED","WALKOVER"] and str(q.get("winner","")) in [str(q.get("a","")),str(q.get("b",""))] and not str(q.get("winner","")).is_empty(): won+=1
	Desk.title(ui,body,"ОТБОР  /  BO1","Квалификация",Desk.date(day)+"  ·  Сыграно пар  %d / %d"%[won,pairs.size()] if not pairs.is_empty() else Desk.date(day)+"  ·  Пары ещё не опубликованы.")
	if pairs.is_empty(): return
	var direct: Array=event.get("direct",[])
	var ranks: Dictionary=event.get("invite_ranks",{})
	if not direct.is_empty():
		var strip:=Sheet.flow(body,6)
		Sheet.chip(ui,strip,"ПРЯМЫЕ ИНВАЙТЫ",Desk.LIVE)
		for tag in direct:
			Desk.action(ui,strip,"#%d  %s"%[ranks[tag],Names.club_display_name(tag)],open_team.bind(tag),Desk.BLUE).disabled=Sheet.locked(ui)
		if event.get("format")=="GSL_16":
			Desk.copy(ui,body,"Победители отбора проходят в группы. В межтировой паре проигравший играет в турнире уровнем ниже.",15,Desk.SILVER)
		else: Desk.copy(ui,body,"Ещё %d мест получат победители BO1 без инвайта с лучшим рейтингом на %s. Поражение не отменяет инвайт."%[8-direct.size(),Desk.date(day-1)],15,Desk.SILVER)
	elif not ranks.is_empty():
		Desk.copy(ui,body,"Открытый отбор  ·  Все восемь победителей BO1 выходят в четвертьфинал.",15,Desk.SILVER)
	var grid:=Sheet.grid(body,317,4,7)
	for q in pairs:
		if not q is Dictionary: continue
		var status:=str(q.get("status",""))
		var winner:=str(q.get("winner","")) if status in ["PLAYED","WALKOVER"] else ""
		var a:=str(q.get("a",""))
		var b:=str(q.get("b",""))
		if a.is_empty() or b.is_empty() or a==b: continue
		var tile:=Desk.card(grid,Desk.LINE,Desk.DARK,6)
		var heading:=Sheet.flow(tile,5)
		var labels: Dictionary={"PENDING":"По календарю","PLAYED":"Завершён","WALKOVER":"Технический итог","VOID":"Итог не подтверждён"}
		var live: bool=status=="PENDING" and live_qualifiers.has(str(q.get("id","")))
		Sheet.chip(ui,heading,"Идёт карта" if live else str(labels.get(status,"Статус недоступен")),Desk.LIVE if live or status=="PLAYED" else Desk.SILVER)
		for tag in [a,b]:
			var value: String="#%d"%ranks[tag] if ranks.has(tag) else "—"
			_club(ui,tile,tag,"",winner==tag,open_team,value)
		if not direct.is_empty() and not event.get("teams",[]).is_empty():
			var passed := []
			for tag in [a,b]:
				if tag in event.teams: passed.append(Names.club_display_name(tag))
			Desk.copy(ui,tile,"В сетке  ·  "+", ".join(passed) if not passed.is_empty() else "Обе команды вне сетки",14,Desk.SILVER)
		var map_id:=int(q.get("map_id",0))
		if status=="PLAYED" and map_id>0 and confirmed.has(map_id) and open_map.is_valid():
			var name:=_control("PlayoffQualMap",str(q.get("id","")),str(map_id))
			var link:=Desk.action(ui,Sheet.flow(tile),"Отчёт карты  ↗",open_map.bind(map_id,name),Desk.BLUE)
			link.name=name
			link.disabled=Sheet.locked(ui)

static func _control(prefix: String,id: String,extra: String="") -> String:
	return prefix+"_"+(id+"/"+extra).sha256_text().left(16)

static func render(ui,parent: Control,event: Dictionary,slots: Array,selected: int,open_team: Callable,routes: Dictionary={},live: Dictionary={}) -> void:
	var go: Callable=routes.get("go",Callable())
	var confirmed: Dictionary=routes.get("confirmed_ids",{})
	if selected==-1 or selected==0: _qualifiers(ui,parent,event,open_team,go,confirmed,live.get("qualifiers",{}))
	if selected==0: return
	var usable:=receipts(event)
	var labels: Dictionary={}
	for box in slots:
		if box is Dictionary:
			var code:=str(box.get("stage",""))
			var index:=Stages.find(code)
			if index>0:
				labels[str(box.get("id",""))]="%s %d"%[StageTitles[index],int(box.get("slot",0))+1]
	if event.get("format")=="GSL_16" and selected==-1:
		var groups:=Sheet.grid(parent,320,4,8)
		for g in 4:
			var column:=Desk.stack(groups)
			Desk.copy(ui,column,"Группа "+"ABCD"[g],18,Desk.BLUE)
			for slot in slots:
				if slot.stage not in ["OPEN","UPPER","LOWER","DECIDER"]: continue
				if (int(slot.slot)/2 if slot.stage=="OPEN" else int(slot.slot))!=g: continue
				var match_data:=match_for(slot,usable)
				var active:Dictionary=live.get("slots",{}).get(slot.id,{}) if match_data.is_empty() else {}
				Desk.copy(ui,column,preload("res://scripts/pro_circuit.gd").STAGES[slot.stage],14,Desk.SILVER)
				_tile(ui,column,slot,match_data if active.is_empty() else active,labels,open_team,go,not active.is_empty())
	var grid:=Lanes.new()
	grid.name="Playoff8Bracket"
	parent.add_child(grid)
	for index in range(1,Stages.size()):
		if selected>=0 and selected!=index: continue
		var stage: String=Stages[index]
		var tint:=Desk.GOLD if index==3 else Desk.BLUE
		var count:=stage_slots(slots,stage)
		var heading:=U.round_title(parent,StageTitles[index],Desk.date(int(published_dates(event).get(stage,0))),tint)
		heading.name="CupPlayoffAnchor_"+stage
		var lane:=grid.stage(heading)
		for slot in count:
			var match_data:=match_for(slot,usable)
			var active: Dictionary=live.get("slots",{}).get(str(slot.get("id","")),{}) if match_data.is_empty() else {}
			var tile:=_tile(ui,parent,slot,match_data if active.is_empty() else active,labels,open_team,go,not active.is_empty())
			grid.game(lane,tile,str(slot.id),slot.get("from",[]))
		if count.is_empty():
			grid.game(lane,U.label(parent,"Пары ещё не опубликованы.",17,U.MUTED,false,1),"empty_"+stage)

static func _tile(ui,parent: Control,slot: Dictionary,m: Dictionary,labels: Dictionary,open_team: Callable,go: Callable,live: bool) -> Control:
	var final: bool=slot.get("stage","")=="FINAL"
	var id:=str(slot.get("id",""))
	var tint:=Desk.GOLD if final else Desk.BLUE
	var tile:=U.panel(parent,U.DEEP,10,6,4,U.EDGE.lerp(tint,.35) if final else U.EDGE)
	tile.name=_control("PlayoffSlot",id)
	var info:=Sheet.flow(tile,6)
	Sheet.chip(ui,info,"Матч %d  ·  BO%d"%[int(slot.get("slot",0))+1,int(slot.get("best_of",0))],tint)
	if int(slot.get("day",0))>0: Sheet.cell(ui,info,Calendar.clock_text(int(slot.get("minute",LifeTime.FIXTURE_TIME))),0,Desk.SILVER,true)
	var status:=Sheet.chip(ui,info,"Идёт матч" if live else _status(slot,m),Desk.LIVE if not m.is_empty() else Desk.SILVER)
	if m.has("shortages"):
		status.tooltip_text=_shortage_text(m)
		status.mouse_filter=Control.MOUSE_FILTER_PASS
	var sources: Array=slot.get("from",[])
	var maps: Array=m.get("maps",[])
	var singly: bool=not final and not bool(m.get("forfeit",false)) and maps.size()==1 and maps[0] is Dictionary
	for i in range(2):
		var side: String="a" if i==0 else "b"
		var tag:=str(m.get(side,slot.get(side,"")))
		var name: String="После квалификации" if i>=sources.size() else "Победитель: "+str(labels.get(str(sources[i]),"предыдущий матч")).to_lower()
		if slot.stage=="LOWER" or (slot.stage=="DECIDER" and i==0): name="После поражения"
		var value: String="—"
		if singly and Sheet.recorded(maps[0].get(side)): value=str(int(maps[0][side]))
		elif not m.get("bye",false) and Sheet.recorded(m.get(side+"_maps")): value=str(int(m[side+"_maps"]))
		if slot.get("vacancy",false) and tag.is_empty(): name="Нет участника"
		_club(ui,tile,tag,name,not tag.is_empty() and tag==str(m.get("winner","")),open_team,value)
	if m.is_empty(): return tile.get_parent() as Control
	var actions:=Sheet.flow(tile,6)
	for i in range(maps.size()):
		var raw: Variant=maps[i]
		if not raw is Dictionary: continue
		if not Sheet.recorded(raw.get("a")) or not Sheet.recorded(raw.get("b")): continue
		var caption: String="%s  %d:%d"%[str(raw.get("map","")),int(raw["a"]),int(raw["b"])]
		var serial:=int(raw.get("report_id",0))
		if str(raw.get("map","")).is_empty(): continue
		if serial<=0 or not go.is_valid() or live:
			Sheet.chip(ui,actions,caption,Desk.SILVER)
		else:
			var name:=_control("PlayoffMap",id,str(serial))
			var map_link:=Desk.action(ui,actions,caption+"  ↗",go.bind(serial,name),tint)
			map_link.name=name
			map_link.disabled=Sheet.locked(ui)
	var key:=str(m.get("series_report_key",""))
	if not key.is_empty() and go.is_valid() and not live:
		var name:=_control("PlayoffSeries",id)
		var all:=Desk.action(ui,actions,"Статистика серии  ↗",go.bind(key,name),tint,true)
		all.name=name
		all.disabled=Sheet.locked(ui)
	return tile.get_parent() as Control
