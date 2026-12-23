extends RefCounted

const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const Desk = preload("res://scripts/hltv_tournament_desk.gd")
const ReportRoutes = preload("res://scripts/hltv_tournament_report_routes.gd")
const Playoffs = preload("res://scripts/hltv_playoff_desk.gd")
const OpenStats = preload("res://scripts/open_circuit_score_ui.gd")
const Studio = preload("res://scripts/hltv_tournament_studio.gd")
const StudioData = preload("res://scripts/hltv_tournament_studio_model.gd")
const ClubNames = preload("res://scripts/game_data.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Hub = preload("res://scripts/club_hub_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Design = preload("res://scripts/cyber_design.gd")
const UIStrings = preload("res://scripts/interface_ui.gd")
const ResultUI = preload("res://scripts/tournament_result_ui.gd")
const Circuit = preload("res://scripts/amateur_circuit.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const Portal = preload("res://scripts/hltv_design.gd")
const TIERS := ["OPEN","T3","T2","T1"]
const Mix = preload("res://scripts/link_mix_ui.gd")
const NAMES := ["Миксы","T3","T2","T1"]
const Snapshot = preload("res://scripts/news_event_snapshot.gd")

static func _results(ui,event: Dictionary,restore: Dictionary={}) -> void:
	var mvp: Dictionary=event.get("mvp",{})
	var summary:={"name":event.get("name",""),"tier":event.get("tier",""),"edition":event.get("edition",0),"start":event.get("start",0),"format":event.get("format",""),"prize":event.get("prize",0),"finished":bool(event.get("finished",false)),"champion":event.get("champion",""),"runner_up":event.get("runner_up",""),"mvp":mvp.get("name",""),"mvp_id":mvp.get("id","")}
	if mvp.has("rating"): summary["rating"]=mvp["rating"]
	var series:=_snapshot_records(event)
	var routes: Dictionary={}
	if ui.active_page=="TOURNAMENTS" and not Sheet.locked(ui):
		routes=ReportRoutes.facts(ui,event,series)
		routes["go"]=ReportRoutes.queue.bind(ui,event)
	if _playoff(event):
		var snapshot: Dictionary=event.duplicate(false)
		snapshot["matches"]=series
		summary["playoff"]=snapshot
		summary["slots"]=_playoff_slots(event)
	ResultUI.open_event(ui,summary,series,_end_day(event),routes,restore)

static func _snapshot_records(event: Dictionary) -> Array:
	# Legacy news snapshots stay small. A tournament page knows the exact
	# edition, settled match dates and map receipts, never a pending result.
	var series: Array=[]
	for record in event.get("matches",[]):
		if not record is Dictionary or bool(record.get("settlement_rejected",false)): continue
		var copy:=Snapshot.cup_card({"matches":[record]})
		if copy.is_empty(): continue
		var preserved: Dictionary=copy[0]
		for field in ["id","day","stage","slot","winner","forfeit","best_of"]:
			if record.has(field): preserved[field]=record[field]
		var sanitized: Array=preserved["maps"]
		var actual: Array=record.get("maps",[])
		# Do not guess an exact serial from a reindexed malformed snapshot.
		if sanitized.size()==actual.size():
			for m in range(sanitized.size()):
				if actual[m] is Dictionary and Sheet.recorded(actual[m].get("map_id")): sanitized[m]["map_id"]=int(actual[m]["map_id"])
		series.append(preserved)
	return series

static func _end_day(event: Dictionary) -> int:
	var start:=int(event.get("start",0))
	if start<1: return 0
	var final_day:=0
	var source: Array=event.get("matches" if event.has("tier") else "results",[])
	for rec in source:
		if not rec is Dictionary: continue
		if bool(rec.get("final",false)) or (int(rec.get("round",-1))==1 and not event.has("tier")):
			final_day=maxi(final_day,int(rec.get("day",0)))
	if final_day>0: return final_day
	if _playoff(event): return int(event.get("end",0))
	return start+3 if event.has("tier") else Circuit.Format.final_day(event)

static func _playoff(event: Dictionary) -> bool:
	return str(event.get("format",""))=="PLAYOFF_8"

static func _map_in_progress(s: Dictionary,event: Dictionary) -> bool:
	if not event.has("tier") or bool(event.get("recovery_blocked",false)): return false
	if _playoff(event):
		var state:=_playoff_live(s,event)
		return not state["qualifiers"].is_empty() or not state["slots"].is_empty()
	for job in s.get("pending_series",[]):
		if job is Dictionary and _in_edition(event,job): return true
	return false

static func _in_edition(event: Dictionary,job: Dictionary) -> bool:
	return not bool(job.get("regular",false)) and int(job.get("edition",0))==int(event.get("edition",-1)) and str(job.get("tier",""))==str(event.get("tier","?"))

static func _club_link(ui,parent: Control,tag: String,flex: bool=true,compact: bool=false) -> Button:
	var title:=ClubNames.club_display_name(tag)
	var link:=Sheet.action(ui,parent,"",Callable(ui,"_open_club_page").bind(tag),Sheet.SKY,-1 if flex else 0)
	link.text=title if compact else title+"  ↗"
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.disabled=tag.is_empty() or Sheet.locked(ui)
	link.tooltip_text="Открыть страницу команды: "+title
	TeamBackdrops.button(link,tag)
	Art.club_button(link,tag,16 if compact else 18)
	return link

static func registration(ui) -> void:
	ui.set_meta("cyber_career_tab","AMATEUR")
	ui.set_meta("contracts_amateur_section","CUP")
	ui._open_career_page("CAREER")

static func _event(s: Dictionary,amateur: Dictionary,i: int) -> Dictionary:
	if i==0: return amateur.get("event",{})
	for e in s.get("events",[]):
		if e is Dictionary and e.get("tier","")==TIERS[i] and not bool(e.get("finished",false)): return e
	return {}

static func _clear(body: Control) -> void:
	for node in body.get_children():
		body.remove_child(node)
		node.queue_free()

static func _focus(body: Control,key: String) -> void:
	if key.is_empty(): return
	var target:=body.find_child(key,true,false) as Button
	if is_instance_valid(target) and target.is_inside_tree() and target.is_visible_in_tree() and not target.disabled: target.grab_focus()

static func _filtered(ui,body: Control,s: Dictionary,amateur: Dictionary,index: int,page: int=0, focus: String="") -> void:
	_clear(body)
	var key:="cup_filter_%d"%index
	var choice:=clampi(int(ui.get_meta(key,0)),0,TIERS.size())
	var head:=Desk.card(body,Desk.LINE,Desk.DARK,9)
	var bar:=Sheet.flow(head,6)
	Sheet.cell(ui,bar,"УРОВЕНЬ",0,Desk.SILVER,true)
	for i in range(TIERS.size()+1):
		var name: String="TournamentTier_%d_%d"%[index,i]
		var pick:=func():
			ui.set_meta(key,i)
			ui.remove_meta("tournament_event_key")
			ui.remove_meta("tournament_stage")
			_filtered(ui,body,s,amateur,index,0,name)
		var tint:=Desk.BLUE if i==0 else _tier_color(TIERS[i-1])
		var control:=Desk.action(ui,bar,"Все уровни" if i==0 else NAMES[i-1],pick,tint,choice==i)
		control.name=name
	var tier:=str(TIERS[choice-1]) if choice>0 else ""
	if index==2: _archive(ui,body,s,amateur,tier,page)
	else: _schedule(ui,body,s,amateur,tier)
	_focus.call_deferred(body,focus)

static func _select_event(ui,body: Control,s: Dictionary,amateur: Dictionary,key: String,focus: String) -> void:
	ui.set_meta("tournament_event_key",key)
	ui.remove_meta("tournament_stage")
	_filtered(ui,body,s,amateur,1,0,focus)

static func _select_stage(ui,body: Control,s: Dictionary,amateur: Dictionary,stage: int,focus: String) -> void:
	ui.set_meta("tournament_stage",stage)
	_filtered(ui,body,s,amateur,1,0,focus)

static func _event_key(event: Dictionary,idx: int) -> String:
	return "%s:%d:%d"%[TIERS[idx],int(event.get("edition",0)),int(event.get("start",0))]

static func _mix_previews(ui,live: Dictionary) -> Array[Dictionary]:
	var previews: Array[Dictionary]=[]
	for start in Circuit.Format.upcoming(ui.career):
		if start==int(live.get("start",0)): continue
		var cup:=Circuit.Format.edition(start)
		previews.append(cup)
	return previews

static func _schedule(ui,body: Control,s: Dictionary,amateur: Dictionary,tier: String) -> void:
	var choices: Array[Dictionary]=[]
	var upcoming: Array[int]=[]
	var wanted:=str(ui.get_meta("tournament_event_key",""))
	for i in range(TIERS.size()):
		if not tier.is_empty() and TIERS[i]!=tier: continue
		var event:=_event(s,amateur,i)
		if i==0:
			var cups:=_mix_previews(ui,event)
			if not event.is_empty(): cups.push_front(event)
			for cup in cups:
				choices.append({"event":cup,"idx":0,"title":str(cup.get("name","Open Circuit Cup"))+"  ·  "+Desk.date(int(cup.get("start",0))).left(5),"key":_event_key(cup,0)})
			continue
		if not wanted.is_empty() and _event_key(event,i)!=wanted:
			for scheduled in s.get("ui_cup_calendar",[]):
				if scheduled is Dictionary and str(scheduled.get("tier",""))==TIERS[i] and not bool(scheduled.get("finished",false)) and _event_key(scheduled,i)==wanted:
					event=scheduled
					break
		if event.is_empty():
			event=_preview(s,TIERS[i],int(ui.career["day"]))
			if event.is_empty():
				upcoming.append(i)
				continue
		var title:=str(event.get("name",Cups.TITLES[i-1]))
		choices.append({"event":event,"idx":i,"title":title,"key":_event_key(event,i)})
	# At most one future calendar for the shared pro draw date.
	if not upcoming.is_empty():
		choices.append({"event":{},"idx":-1,"title":"Следующий профессиональный цикл","key":"next:%d"%int(s["next_start"])})
	if choices.is_empty():
		Desk.copy(ui,body,"На этот уровень нет расписания.",15,Desk.SILVER)
		return
	var current: Dictionary=choices[0]
	for choice in choices:
		if choice["key"]==wanted:
			current=choice
			break
	if wanted.is_empty():
		for choice in choices:
			if not choice.event.is_empty() and int(choice.event.get("start",0))<=int(ui.career.day) and int(choice.event.get("start",0))>0:
				current=choice
				break
	if choices.size()>1:
		var nav:=Desk.card(body,Desk.LINE,Desk.PANEL,8)
		var rail:=Sheet.flow(nav,6)
		Sheet.cell(ui,rail,"ВЫПУСК",0,Desk.SILVER,true)
		for choice in choices:
			var idx:=int(choice["idx"])
			var name: String="TournamentEdition_"+("Next" if idx<0 else TIERS[idx])
			if idx==0 and choice!=choices.front(): name+="_"+str(choice.event.start)
			var caption: String=str(choice["title"])
			var edition:=int(choice["event"].get("edition",0))
			if edition>0: caption+="  #%d"%edition
			var ctrl:=Desk.action(ui,rail,caption,_select_event.bind(ui,body,s,amateur,str(choice["key"]),name),Desk.BLUE if idx<0 else _tier_color(TIERS[idx]),choice["key"]==current["key"])
			ctrl.name=name
	var selected:=int(current["idx"])
	var chosen: Dictionary=current["event"]
	var focus_stage:=clampi(int(ui.get_meta("tournament_stage",-1)),-1,3)
	if selected<0:
		_date_nav(ui,body,s,amateur,int(s["next_start"]),focus_stage,false)
		_upcoming(ui,body,int(s["next_start"]),upcoming,focus_stage)
	elif selected==0:
		if not chosen.is_empty(): _date_nav(ui,body,s,amateur,int(chosen.get("start",0)),focus_stage,true,Circuit.Format.final_day(chosen))
		_open_cup(ui,body,chosen,false,focus_stage)
	else:
		if not _playoff(chosen): _date_nav(ui,body,s,amateur,int(chosen.get("start",0)),focus_stage,false)
		else: _playoff_nav(ui,body,s,amateur,chosen,focus_stage)
		_professional(ui,body,chosen,s,focus_stage)

static func _date_nav(ui,body: Control,s: Dictionary,amateur: Dictionary,start: int,stage: int,open: bool,final_day: int=0) -> void:
	if start<=0: return
	var box:=Desk.card(body,Desk.LINE,Desk.DARK,7)
	box.name="TournamentDateNavigation"
	var rail:=Sheet.flow(box,6)
	Sheet.cell(ui,rail,"ДНИ ТУРНИРА",0,Desk.SILVER,true)
	var steps: Array[int]=[-1,0,3]
	if not open: steps.assign([-1,0,1,2,3])
	var today:=int(ui.career["day"])
	for step in steps:
		var name: String="TournamentStage_%d"%(step+1)
		var caption: String="Все этапы"
		if step>=0:
			var day: int=final_day if open and step==3 else start+step
			caption=("Сегодня" if day==today else Dates.weekday_text(day))+" "+Desk.date(day).left(5)
			caption+="  ·  "+("Финал" if step==3 else ("Полуфиналы" if open else "Группа %d"%(step+1)))
		var ctrl:=Desk.action(ui,rail,caption,_select_stage.bind(ui,body,s,amateur,step,name),Desk.GOLD if step==3 else Desk.BLUE,stage==step)
		ctrl.name=name

static func _next_pro_start(s: Dictionary,today: int) -> int:
	var first:=int(s.get("next_start",0))
	for row in s.get("ui_cup_calendar",[]):
		if not row is Dictionary or bool(row.get("finished",false)): continue
		var candidate:=int(row.get("start",0))
		if candidate>=today and (first<=0 or candidate<first): first=candidate
	return first

static func _preview(s: Dictionary,tier: String,today: int,exclude: String="") -> Dictionary:
	var next: Dictionary={}
	for row in s.get("ui_cup_calendar",[]):
		if not row is Dictionary or str(row.get("tier",""))!=tier or not _playoff(row): continue
		var start:=int(row.get("start",0))
		if start<=0 or int(row.get("end",0))<today or bool(row.get("finished",false)) or _event_key(row,TIERS.find(tier))==exclude: continue
		if next.is_empty() or start<int(next["start"]): next=row
	return next

static func _playoff_slots(event: Dictionary) -> Array:
	# A preview row can have dates but no published participants yet.
	var projection: Dictionary=event.duplicate(false)
	var public_dates:=Playoffs.published_dates(event)
	if not public_dates.has("QF") or not public_dates.has("SF") or not public_dates.has("FINAL") or str(event.get("id","")).is_empty(): return []
	if not projection.get("teams") is Array: projection["teams"]=[]
	if not projection.get("matches") is Array: projection["matches"]=[]
	return Cups.playoff_slots(projection)

static func _playoff_nav(ui,body: Control,s: Dictionary,amateur: Dictionary,event: Dictionary,stage: int) -> void:
	var box:=Desk.card(body,Desk.LINE,Desk.DARK,7)
	box.name="TournamentDateNavigation"
	var rail:=Sheet.flow(box,6)
	Sheet.cell(ui,rail,"ДНИ ТУРНИРА",0,Desk.SILVER,true)
	for step in range(-1,4):
		var focus:="TournamentStage_%d"%(step+1)
		var caption: String="Все этапы" if step<0 else Playoffs.stamp(event,step,int(ui.career["day"]))
		var control:=Desk.action(ui,rail,caption,_select_stage.bind(ui,body,s,amateur,step,focus),Desk.GOLD if step==3 else Desk.BLUE,stage==step)
		control.name=focus

static func _playoff_live(s: Dictionary,event: Dictionary) -> Dictionary:
	var live: Dictionary={"qualifiers":{},"slots":{}}
	if bool(event.get("recovery_blocked",false)): return live
	var slots: Dictionary={}
	var qualifiers: Dictionary={}
	for slot in _playoff_slots(event): slots[str(slot.get("id",""))]=slot
	for rec in event.get("qualifiers",[]):
		if rec is Dictionary and str(rec.get("status",""))=="PENDING": qualifiers[str(rec.get("id",""))]=rec
	for job in s.get("pending_series",[]):
		if not job is Dictionary or str(job.get("tier",""))!=str(event.get("tier","?")): continue
		var qid:=str(job.get("qualifier_id",""))
		var id:=str(job.get("slot_id",""))
		if not qid.is_empty() and qualifiers.has(qid):
			var q: Dictionary=qualifiers[qid]
			if int(q.get("day",0))==int(job.get("day",-1)) and _pair_matches(q,job): live["qualifiers"][qid]=true
			continue
		if id.is_empty() or not slots.has(id) or int(job.get("edition",0))!=int(event.get("edition",-1)): continue
		var box: Dictionary=slots[id]
		var a:=str(job.get("a",""))
		var b:=str(job.get("b",""))
		if int(box.get("day",0))!=int(job.get("day",-1)) or not _pair_matches(box,job): continue
		live["slots"][id]={"a":a,"b":b,"a_maps":job.get("wins_a",0),"b_maps":job.get("wins_b",0),"maps":job.get("maps",[])}
	return live

static func _teams(ui,tier: String) -> void:
	ui.section_preferences["PRO_SCENE"]=tier
	ui._open_career_page("SCENE")

# All unopened professional tiers use next_start; no clubs before the true draw.
static func _upcoming(ui,parent: Control,start: int,tiers: Array[int],stage: int) -> void:
	var box:=Desk.card(parent,Desk.BLUE,Desk.PANEL,12,true)
	Desk.title(ui,box,"ПЛАНИРУЕТСЯ","Следующий профессиональный цикл",Desk.span(start,start+3)+"  ·  Клубы станут известны после жеребьёвки.")
	var phases:=Desk.stack(box,5)
	for offset in range(4):
		if stage>=0 and stage!=offset: continue
		var day: int=start+offset
		var phase:=Desk.card(phases,Desk.GOLD if offset==3 else Desk.LINE,Desk.DARK,6)
		var info:=Sheet.flow(phase,8)
		Sheet.chip(ui,info,"%02d"%(offset+1),Desk.GOLD if offset==3 else Desk.BLUE)
		Sheet.cell(ui,info,Dates.display_date(day)+"  "+Dates.clock_text(Cups.Activity.LifeTime.FIXTURE_TIME),0,Desk.SILVER,true)
		Sheet.cell(ui,info,"Финал BO3" if offset==3 else "Групповой матч BO1",0,Desk.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	Desk.rule(box)
	var rail:=Sheet.flow(box,8)
	for i in tiers:
		var tint:=_tier_color(TIERS[i])
		var b:=Desk.action(ui,rail,"%s  ·  %s  ↗"%[TIERS[i],Cups.TITLES[i-1]],_teams.bind(ui,TIERS[i]),tint)
		b.tooltip_text="Открыть команды %s  ·  призовой фонд $%d"%[TIERS[i],Cups.PURSES[i-1]]
	Desk.copy(ui,box,"В каждом уровне три клуба играют друг с другом по одной карте. Два лучших выходят в финал BO3.",14,Desk.SILVER)

static func _team(e: Dictionary,i: int) -> String:
	return OpenStats.team_name(e,i)

# Sides are registration indices, not names, not array offsets in results.
# A saved reversed fixture must also retain its actual score orientation.
static func _open_result(e: Dictionary,index: int,pair: Array) -> Dictionary:
	var stage:=1 if index==2 else 0
	var results: Array=e.get("results",[])
	for raw in results:
		if not raw is Dictionary or not raw.has("a") or not raw.has("b"): continue
		if int(raw.get("round",stage))!=stage: continue
		var a:=int(raw["a"])
		var b:=int(raw["b"])
		if pair.size()==2:
			if (a==int(pair[0]) and b==int(pair[1])) or (a==int(pair[1]) and b==int(pair[0])): return raw
		elif stage==1 and int(raw.get("round",-1))==1:
			return raw
	# Legacy entries without side metadata are positional only.
	if results.size()>index and results[index] is Dictionary:
		var old: Dictionary=results[index]
		if not old.has("a") and not old.has("b") and int(old.get("round",stage))==stage: return old
	return {}

static func _open_tile(ui,parent: Control,e: Dictionary,index: int,pair: Array) -> void:
	var played:=_open_result(e,index,pair)
	var final:=index==2
	var tint:=Desk.GOLD if final else Desk.BLUE
	var day:=int(played.get("day",Circuit.Format.final_day(e) if final else int(e.get("start",0))))
	var bo:=int(played.get("best_of",e.get("final_bo",1) if final else 1))
	var tile:=Desk.card(parent,tint if final else Desk.LINE,Desk.DARK,7)
	var header:=Sheet.flow(tile,6)
	Sheet.cell(ui,header,("Финал" if final else "Полуфинал %d"%(index+1))+"  ·  BO%d"%bo,0,tint,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	Desk.date_chip(ui,header,day,Dates.clock_text(Circuit.TIME),Desk.SILVER)
	var score:=str(played.get("score","")).split(":")
	var technical:=str(played.get("kind",""))=="FORFEIT"
	for side in range(2):
		var id:=int(played.get("a" if side==0 else "b",pair[side] if pair.size()>side else -1))
		var won:=id>=0 and id==int(played.get("winner",-1))
		var team:=OpenStats.slot(e,id)
		var mine:=str(team.get("key",""))=="player"
		var name:=_team(e,id)
		if id<0:
			name="Победитель полуфинала %d"%(side+1) if final and pair.is_empty() and played.is_empty() else "Нет участника"
		var line:=Sheet.band(tile,Color("#213b39") if won else Desk.PANEL,26)
		var label:=Sheet.cell(ui,line,name,-1,Desk.LIVE if won else Desk.INK,won or mine,HORIZONTAL_ALIGNMENT_LEFT,15)
		if not team.is_empty(): label.tooltip_text="%s  ·  Заявка №%d"%[name,id+1]
		if mine: Sheet.chip(ui,line,"ВЫ",Desk.LIVE)
		var point: String=score[side] if score.size()==2 else ("В" if won else "—")
		Sheet.cell(ui,line,point,33,Desk.LIVE if won else Desk.SILVER,true,HORIZONTAL_ALIGNMENT_RIGHT,15)
	if technical:
		Desk.copy(ui,tile,"Технический итог",14,Desk.AMBER,true)
	elif not played.is_empty():
		# The Open Circuit score tool has its own exact receipt links.
		var maps:=PackedStringArray()
		for record in played.get("maps",[]):
			if record is Dictionary: maps.append("%s %s"%[record.get("map",""),record.get("score","")])
		if maps.is_empty() and not str(played.get("map","")).is_empty(): maps.append(str(played["map"]))
		if not maps.is_empty(): Desk.copy(ui,tile,"  ·  ".join(maps),15,Desk.SILVER)
		OpenStats.map_links(ui,tile,e,played)

static func _open_cup(ui,body: Control,e: Dictionary,archived: bool,stage: int=-1) -> void:
	var box:=Desk.card(body,Desk.LIVE,Desk.PANEL,11,true)
	box.name="OpenCircuitEventDesk"
	Desk.title(ui,box,"ЛЮБИТЕЛЬСКИЙ ПЛЕЙ-ОФФ",str(e.get("name","Турниры миксов")),"$%d каждому победителю  ·  4 пятёрки"%int(e.get("prize",Circuit.PRIZE)) if not e.is_empty() else "Новый розыгрыш каждые два дня",Desk.LIVE)
	if not archived:
		if e.has("final_offset") and not e.has("teams"):
			Desk.copy(ui,box,"Заявки до %s, 22:00. Полуфиналы и финал начинаются в 18:00."%Desk.date(int(e.start)-1),16,Desk.SILVER)
		var team_nav:=Sheet.flow(box,7)
		if Mix.Groups.team_key(ui.career).begins_with("team:amateur:"):
			Desk.action(ui,team_nav,"Мой микс в LINK",Mix.open.bind(ui),Desk.LIVE).disabled=Sheet.locked(ui)
		Desk.action(ui,team_nav,"Состав и регистрация  →",registration.bind(ui),Desk.LIVE,true)
	if e.is_empty():
		Desk.copy(ui,box,"Полуфиналы и финал в разные дни в 18:00. Формат и голосование в чате микса в LINK.",15,Desk.SILVER)
		return
	var challenge: Control=Sheet.grid(box,443,2,9) if stage<0 else Desk.stack(box,8)
	if stage!=3:
		var semis:=Desk.stack(challenge)
		Desk.section(ui,semis,"01","Полуфиналы","Два матча BO1.")
		_open_tile(ui,semis,e,0,[0,1])
		_open_tile(ui,semis,e,1,[2,3])
	if stage<0 or stage==3:
		var final_col:=Desk.stack(challenge)
		Desk.section(ui,final_col,"02","Финал","В финал выходят победители полуфиналов.",Desk.GOLD)
		_open_tile(ui,final_col,e,2,e.get("finalists",[]))
	if archived:
		var winner:=int(e.get("champion",-1))
		Desk.copy(ui,box,"Чемпион  ·  "+_team(e,winner) if winner>=0 else "Победитель не определён",17,Desk.GOLD,true)

static func _ranked(e: Dictionary) -> Array:
	var tags: Array=e.get("teams",[])
	var stats: Dictionary=e.get("table",{})
	if tags.is_empty(): return []
	for tag in tags:
		if not stats.get(tag) is Dictionary: return []
		var row: Dictionary=stats[tag]
		for k in ["wins","losses","round_diff"]:
			if not Sheet.recorded(row.get(k)): return []
	return Cups.standings(e)

static func _professional(ui,body: Control,e: Dictionary,s: Dictionary,stage: int) -> void:
	var tier:=str(e["tier"])
	var tint:=_tier_color(tier)
	var header:=Desk.card(body,tint,Desk.PANEL,8,true)
	header.name="TournamentEventDesk"
	var start:=int(e.get("start",0))
	var facts:=Sheet.flow(header,10)
	Sheet.chip(ui,facts,"%s  ·  №%d"%[tier,int(e.get("edition",0))],tint)
	Sheet.cell(ui,facts,str(e.get("name","Турнир")),0,Desk.INK,true,HORIZONTAL_ALIGNMENT_LEFT,20)
	Sheet.cell(ui,facts,Playoffs.window(e) if _playoff(e) else Desk.span(start,start+3),0,Desk.SILVER)
	Sheet.chip(ui,facts,"Фонд  ·  $"+Desk.Kit.grouped(int(e.get("prize",0))),tint)
	Sheet.chip(ui,facts,("Перекрёстная сетка" if e.get("cross_draw",false) else "Классическая сетка") if _playoff(e) else "3 клуба   ·   BO1 → BO3",Desk.SILVER)
	if bool(e.get("recovery_blocked",false)):
		Sheet.chip(ui,facts,"Итог не подтверждён",Desk.AMBER)
	elif _map_in_progress(s,e):
		Sheet.chip(ui,facts,"Идёт матч",Desk.LIVE)
	var details:=Desk.action(ui,facts,"Отчёт выпуска  ↗",_results.bind(ui,e),tint,true)
	details.name="TournamentEventDetails_"+tier+"_"+str(e.get("edition",0))
	details.disabled=Sheet.locked(ui)
	details.tooltip_text="Открыть сохранённые результаты, таблицу и сетку"
	if _playoff(e):
		var snapshot: Dictionary=e.duplicate(false)
		var maps:=_snapshot_records(e)
		snapshot["matches"]=maps
		var routes:=ReportRoutes.facts(ui,e,maps)
		routes["go"]=ReportRoutes.queue.bind(ui,e)
		Playoffs.render(ui,body,snapshot,_playoff_slots(e),stage,Callable(ui,"_open_club_page"),routes,_playoff_live(s,e))
		return
	var phases:=Desk.card(body,Desk.LINE,Desk.PANEL,9)
	var ranking:=_ranked(e)
	var columns:=Sheet.grid(phases,495,2,10)
	var group:=Desk.stack(columns)
	Desk.section(ui,group,"01","Группа","В · победы, П · поражения, RD · разница раундов.")
	_standings(ui,group,e,ranking,tint)
	var bracket:=Desk.stack(columns)
	Desk.section(ui,bracket,"02","Сетка и матчи","Два лучших клуба группы выходят в финал.",Desk.GOLD)
	var slots:=_pro_schedule(e,s,ranking)
	for index in range(slots.size()):
		if stage!=-1 and stage!=index: continue
		_pro_tile(ui,bracket,e,slots[index],index)
	if stage==3 and slots.size()<4: Desk.copy(ui,bracket,"Финальная встреча не сохранена.",15,Desk.SILVER)

static func _standings(ui,parent: Control,e: Dictionary,ranking: Array,tint: Color) -> void:
	if ranking.is_empty():
		Desk.copy(ui,parent,"Таблица не сохранилась.",15,Desk.SILVER)
		return
	var band:=Sheet.band(parent,Desk.DARK,26)
	Sheet.cell(ui,band,"#",22,Desk.SILVER,true)
	Sheet.cell(ui,band,"Клуб",-1,Desk.INK,true)
	Sheet.cell(ui,band,"В",27,Desk.LIVE,true,HORIZONTAL_ALIGNMENT_CENTER)
	Sheet.cell(ui,band,"П",27,Sheet.ROSE,true,HORIZONTAL_ALIGNMENT_CENTER)
	Sheet.cell(ui,band,"RD",46,Desk.SILVER,true,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(ranking.size()):
		var tag:=str(ranking[i])
		var line:=Sheet.band(parent,Desk.PANEL.lightened(0.03) if i%2==0 else Desk.DARK,35)
		Sheet.cell(ui,line,str(i+1).pad_zeros(2),22,tint,true)
		var link:=_club_link(ui,line,tag)
		link.name="TournamentTeam_"+tag
		var record: Dictionary=e["table"][tag]
		Sheet.cell(ui,line,str(int(record["wins"])),27,Desk.LIVE,true,HORIZONTAL_ALIGNMENT_CENTER)
		Sheet.cell(ui,line,str(int(record["losses"])),27,Sheet.ROSE,true,HORIZONTAL_ALIGNMENT_CENTER)
		Sheet.cell(ui,line,"%+d"%int(record["round_diff"]),46,Desk.SILVER,true,HORIZONTAL_ALIGNMENT_RIGHT)
	var finalists: Array=e.get("finalists",[])
	if finalists.size()==2:
		var qualified:=Sheet.flow(parent,7)
		Sheet.chip(ui,qualified,"В ФИНАЛЕ",Desk.GOLD)
		for tag in finalists: _club_link(ui,qualified,str(tag),false,true)

# Four public slots. The only live fields copied are already settled scores and
# the published club pair. Do not copy pending result, map seed or winner.
static func _pro_schedule(e: Dictionary,s: Dictionary,ranking: Array) -> Array[Dictionary]:
	var groups: Array[Dictionary]=[]
	var tags: Array=e.get("teams",[])
	var start:=int(e.get("start",0))
	for i in range(Cups.PAIRS.size()):
		var duo: Array=Cups.PAIRS[i]
		var left:=str(tags[int(duo[0])]) if tags.size()>int(duo[0]) else ""
		var right:=str(tags[int(duo[1])]) if tags.size()>int(duo[1]) else ""
		groups.append({"a":left,"b":right,"day":start+i,"match":{},"live":false,"final":false})
	var end: Dictionary={"a":"","b":"","day":start+3,"match":{},"live":false,"final":true}
	var settled:=0
	var matches: Array=e.get("matches",[])
	for raw in matches:
		if not raw is Dictionary or bool(raw.get("settlement_rejected",false)): continue
		if bool(raw.get("final",false)):
			if end["match"].is_empty(): end["match"]=raw
			continue
		for slot in groups:
			if slot["match"].is_empty() and _pair_matches(slot,raw):
				slot["match"]=raw
				settled+=1
				break
	var finalists: Array=e.get("finalists",[])
	if finalists.is_empty() and settled==Cups.PAIRS.size() and ranking.size()==3 and not bool(e.get("recovery_blocked",false)):
		finalists=ranking.slice(0,2)
	if finalists.size()==2:
		end["a"]=str(finalists[0])
		end["b"]=str(finalists[1])
	groups.append(end)
	if not bool(e.get("recovery_blocked",false)):
		for job in s.get("pending_series",[]):
			if not job is Dictionary or not _in_edition(e,job): continue
			for slot in groups:
				if not slot["match"].is_empty() or bool(job.get("final",false))!=bool(slot["final"]): continue
				if int(job.get("day",0))!=int(slot["day"]) or (not bool(slot["final"]) and not _pair_matches(slot,job)): continue
				slot["live"]=true
				slot["match"]={"a":job.get("a",""),"b":job.get("b",""),"day":job["day"],"a_maps":job.get("wins_a",0),"b_maps":job.get("wins_b",0),"maps":job.get("maps",[])}
				break
	return groups

static func _pair_matches(slot: Dictionary,m: Dictionary) -> bool:
	var a:=str(m.get("a",""))
	var b:=str(m.get("b",""))
	if a.is_empty() or b.is_empty() or a==b: return false
	return (str(slot["a"])==a and str(slot["b"])==b) or (str(slot["a"])==b and str(slot["b"])==a)

static func _pro_tile(ui,parent: Control,e: Dictionary,slot: Dictionary,index: int) -> void:
	var result: Dictionary=slot["match"]
	var final:=bool(slot["final"])
	var live:=bool(slot["live"])
	var technical:=bool(result.get("forfeit",false))
	var tint:=Desk.GOLD if final else Desk.BLUE
	var tile:=Desk.card(parent,tint if final or live else Desk.LINE,Desk.DARK,7,final or live)
	var head:=Sheet.flow(tile,6)
	Sheet.cell(ui,head,"Финал BO3" if final else "Группа %02d  ·  BO1"%(index+1),0,tint,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	var day:=int(result.get("day",slot["day"]))
	Desk.date_chip(ui,head,day,Dates.clock_text(Cups.Activity.LifeTime.FIXTURE_TIME),Desk.SILVER)
	var status: String="По календарю"
	if live: status="Идёт матч"
	elif technical: status="Технический итог"
	elif not result.is_empty(): status="Завершён"
	elif bool(e.get("recovery_blocked",false)) or int(ui.career["day"])>int(slot["day"]): status="Нет подтверждённого итога"
	Sheet.chip(ui,head,status,Desk.LIVE if live else (Desk.AMBER if technical else Desk.SILVER))
	var a:=str(result.get("a",slot["a"]))
	var b:=str(result.get("b",slot["b"]))
	var maps: Array=result.get("maps",[])
	var round_score: bool=not final and not technical and maps.size()==1 and maps[0] is Dictionary and Sheet.recorded(maps[0].get("a")) and Sheet.recorded(maps[0].get("b"))
	var line:=Sheet.row(tile,6)
	var winner:=str(result.get("winner",""))
	if a.is_empty() or b.is_empty():
		Desk.copy(ui,line,"Два лучших клуба группы" if final else "Участники не сохранены",15,Desk.SILVER)
	else:
		var first:=_club_link(ui,line,a,true,true)
		first.custom_minimum_size.y=34
		first.add_theme_font_size_override("font_size",15)
		if winner==a: first.add_theme_color_override("font_color",Desk.LIVE)
		var score: String="—"
		if technical: score="Тех."
		elif round_score: score="%d:%d"%[int(maps[0]["a"]),int(maps[0]["b"])]
		elif Sheet.recorded(result.get("a_maps")) and Sheet.recorded(result.get("b_maps")): score="%d:%d"%[int(result["a_maps"]),int(result["b_maps"])]
		if result.is_empty() or live:
			Sheet.cell(ui,line,score,58,tint,true,HORIZONTAL_ALIGNMENT_CENTER,17)
		else:
			var open:=Desk.action(ui,line,score+"  ↗",_results.bind(ui,e),tint,true)
			open.name="TournamentMatch_%s_%d_%d"%[str(e.get("tier","")),int(e.get("edition",0)),index]
			open.custom_minimum_size.x=58
			open.disabled=Sheet.locked(ui)
			open.tooltip_text="%s  %s  %s · Открыть отчёт выпуска"%[ClubNames.club_display_name(a),score,ClubNames.club_display_name(b)]
		var second:=_club_link(ui,line,b,true,true)
		second.custom_minimum_size.y=34
		second.add_theme_font_size_override("font_size",15)
		if winner==b: second.add_theme_color_override("font_color",Desk.LIVE)
	if not str(result.get("player_tag","")).is_empty() and not live:
		Desk.copy(ui,tile,"Вы играли в этой встрече",14,Desk.LIVE,true)
	if technical and not winner.is_empty():
		Desk.copy(ui,tile,"Победа: "+ClubNames.club_display_name(winner),14,Desk.AMBER)
	var map_row:=Sheet.flow(tile,6)
	var visible:=0
	for map in maps:
		if not map is Dictionary or not Sheet.recorded(map.get("a")) or not Sheet.recorded(map.get("b")): continue
		var title:=str(map.get("map",""))
		if title.is_empty(): continue
		visible+=1
		Sheet.chip(ui,map_row,("%02d  "%visible if final else "")+title+"  %d:%d"%[int(map["a"]),int(map["b"])],Desk.GOLD if final else Desk.SILVER)
	if visible==0: map_row.queue_free()

static func _archive(ui,rail: Control,s: Dictionary,amateur: Dictionary,tier: String,page: int) -> void:
	var events: Array[Dictionary]=[]
	for e in s.get("archive",[]):
		if e is Dictionary and (tier.is_empty() or e.get("tier","")==tier): events.append(e)
	if tier in ["","OPEN"]:
		for e in amateur.get("archive",[]):
			if e is Dictionary: events.append(e)
	events.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var newer:=_end_day(a)
		var older:=_end_day(b)
		if newer!=older: return newer>older
		return str(a.get("tier","OPEN"))<str(b.get("tier","OPEN")))
	var history:=Desk.stack(rail,8)
	history.name="CyberCupArchive"
	Desk.section(ui,history,"АРХИВ","Итоги турниров   ·   %d"%events.size(),"",Desk.GOLD)
	var pages:=maxi(1,ceili(float(events.size())/6.0))
	page=clampi(page,0,pages-1)
	var archive_rows:=Sheet.grid(history,524,3,9)
	archive_rows.name="TournamentArchiveRows"
	for e in events.slice(page*6,page*6+6):
		if e.has("tier"): _pro_archive(ui,archive_rows,e)
		else: _open_archive_row(ui,archive_rows,e)
	if events.is_empty():
		var empty:=Desk.card(history,Desk.LINE,Desk.PANEL,13)
		Desk.title(ui,empty,"ПОКА НЕТ ИТОГОВ","Выпуски не найдены","Здесь появятся завершённые турниры выбранного уровня.")
	if pages>1:
		var pager:=Sheet.flow(history,7)
		var back:=Desk.action(ui,pager,"‹ Назад",_filtered.bind(ui,rail,s,amateur,2,page-1,"TournamentArchivePrevious"))
		back.name="TournamentArchivePrevious"
		back.disabled=page==0
		Sheet.cell(ui,pager,"Страница %d из %d"%[page+1,pages],0,Desk.INK,true)
		var next:=Desk.action(ui,pager,"Далее ›",_filtered.bind(ui,rail,s,amateur,2,page+1,"TournamentArchiveNext"))
		next.name="TournamentArchiveNext"
		next.disabled=page+1>=pages

static func _open_archive_row(ui,parent: Control,e: Dictionary) -> void:
	var header:=Desk.card(parent,Desk.LIVE,Desk.PANEL,9,true)
	var day:=_end_day(e)
	var winner:=int(e.get("champion",-1))
	Desk.title(ui,header,"МИКСЫ    ·    "+Desk.date(day),str(e.get("name","Open Circuit Cup")),"Чемпион  ·  "+_team(e,winner) if winner>=0 else "Победитель не сохранён",Desk.LIVE)
	if int(e.get("prize",0))>0: Desk.copy(ui,header,"$%d каждому победителю"%int(e.prize),16,Desk.GOLD,true)
	var shown:=Desk.stack(header,5)
	shown.hide()
	var toggle:=Sheet.dress(Button.new(),Desk.LIVE,0,true)
	toggle.text="Открыть сетку  ↓"
	toggle.tooltip_text=toggle.text
	Sheet.flow(header).add_child(toggle)
	toggle.pressed.connect(func():
		shown.visible=not shown.visible
		toggle.text="Свернуть сетку  ↑" if shown.visible else "Открыть сетку  ↓"
		toggle.tooltip_text=toggle.text
		if shown.visible and shown.get_child_count()==0: _open_cup(ui,shown,e,true))

static func _pro_archive(ui,parent: Control,e: Dictionary) -> void:
	var tier:=str(e.get("tier",""))
	var tint:=_tier_color(tier)
	var box:=Desk.card(parent,tint,Desk.PANEL,10,true)
	var header:=Sheet.flow(box,9)
	Sheet.chip(ui,header,tier,tint)
	Sheet.chip(ui,header,"Выпуск %d"%int(e.get("edition",0)),Desk.SILVER)
	Desk.date_chip(ui,header,_end_day(e),"Финал",Desk.SILVER)
	Desk.copy(ui,box,str(e.get("name","Турнир")),20,Desk.INK,true)
	var meta:=Sheet.flow(box,8)
	var champion:=str(e.get("champion",""))
	var prize:=int(e.get("prize",0))
	if prize>0: Sheet.cell(ui,meta,"Фонд  $"+Desk.Kit.grouped(prize),0,Desk.SILVER,true)
	if not champion.is_empty():
		Sheet.chip(ui,meta,"ЧЕМПИОН",Desk.GOLD)
		_club_link(ui,meta,champion,false,true)
		if prize>0 and not _playoff(e): Sheet.chip(ui,meta,"Победителю  $%d"%roundi(float(prize)*0.6),Desk.GOLD)
	else: Sheet.chip(ui,meta,"Победитель не записан",Desk.SILVER)
	var mvp: Dictionary=e.get("mvp",{})
	var mvp_id:=str(mvp.get("id",""))
	if not mvp_id.is_empty():
		var mvp_title: String="MVP  ·  "+str(mvp.get("name",mvp_id))
		if Sheet.recorded(mvp.get("rating")): mvp_title+="  ·  %.2f RTG"%float(mvp["rating"])
		var b: Button=ui._profile_button(mvp_id,mvp_title,24,0)
		b.tooltip_text=mvp_title
		meta.add_child(Sheet.dress(b,Desk.GOLD,0))
	var event_link:=Desk.action(ui,meta,"Сетка и итоги  ↗",_results.bind(ui,e),tint,true)
	event_link.name="TournamentArchiveTitle_"+tier+"_"+str(e.get("edition",0))
	event_link.tooltip_text="Открыть архивный турнир: "+str(e.get("name",""))
	event_link.disabled=Sheet.locked(ui)

static func _tier_color(tier: String) -> Color:
	if tier=="OPEN": return Sheet.TEAL
	if tier=="T1": return Sheet.GOLD
	return Sheet.VIOLET if tier=="T2" else Sheet.SKY
