extends RefCounted

const A=preload("res://scripts/hltv_overview.gd")
const ScheduleList=preload("res://scripts/hltv_tournament_studio/schedule.gd")
const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const Desk = preload("res://scripts/hltv_tournament_desk.gd")
const ReportRoutes = preload("res://scripts/hltv_tournament_report_routes.gd")
const Playoffs = preload("res://scripts/hltv_playoff_desk.gd")
const Compact=preload("res://scripts/tournament_ui/compact/skin.gd")
const Ledger=preload("res://scripts/tournament_ui/compact/archive_ledger.gd")
const OpenBracket=preload("res://scripts/tournament_ui/compact/open_bracket.gd")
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
	return str(event.get("format","")) in ["PLAYOFF_8","GSL_16"]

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

static func _filtered(ui,body: Control,s: Dictionary,amateur: Dictionary,index: int,page: int=-1, focus: String="") -> void:
	_clear(body)
	var key:="cup_filter_%d"%index
	var choice:=clampi(int(ui.get_meta(key,0)),0,TIERS.size())
	var bar:=HFlowContainer.new()
	bar.name="TournamentWorkspaceControls"
	bar.add_theme_constant_override("h_separation",6)
	if index==2:body.add_child(bar)
	Sheet.cell(ui,bar,"Уровень",0,Desk.SILVER,false,Desk.Kit.START,17)
	for i in range(TIERS.size()+1):
		var name: String="TournamentTier_%d_%d"%[index,i]
		var pick:=func():
			ui.set_meta(key,i)
			ui.remove_meta("tournament_event_key")
			ui.remove_meta("tournament_stage")
			_filtered(ui,body,s,amateur,index,0,name)
		var tint:=Desk.BLUE if i==0 else _tier_color(TIERS[i-1])
		var control:=Desk.action(ui,bar,"Все уровни" if i==0 else NAMES[i-1],pick,tint,choice==i)
		A.tab(control,i==choice)
		control.name=name
	var tier:=str(TIERS[choice-1]) if choice>0 else ""
	if index==2: _archive(ui,body,s,amateur,tier,int(ui.get_meta("compact_tournament_archive_page",0)) if page<0 else page,focus)
	else: _schedule(ui,body,s,amateur,tier,bar)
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

static func _schedule(ui,body: Control,s: Dictionary,amateur: Dictionary,tier: String,bar:HFlowContainer) -> void:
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
		var editions:Array=[]
		if not event.is_empty():editions.append(event)
		for planned in s.get("ui_cup_calendar",[]):
			if not planned is Dictionary or str(planned.get("tier",""))!=TIERS[i] or planned.get("finished",false):continue
			if not _playoff(planned) or int(planned.get("start",0))<=0 or int(planned.get("end",0))<int(ui.career.day):continue
			editions.append(planned)
		if editions.is_empty():
			var preview:=_preview(s,TIERS[i],int(ui.career["day"]))
			if preview.is_empty():
				upcoming.append(i)
				continue
			editions.append(preview)
		var seen:Dictionary={}
		for edition_event in editions:
			var key:=_event_key(edition_event,i)
			if seen.has(key):continue
			seen[key]=true
			var title:=str(edition_event.get("name",Cups.TITLES[i-1]))
			choices.append({"event":edition_event,"idx":i,"title":title,"key":key})
	# At most one future calendar for the shared pro draw date.
	if not upcoming.is_empty():
		choices.append({"event":{},"idx":-1,"title":"Следующий профессиональный цикл","key":"next:%d"%int(s["next_start"])})
	if choices.is_empty():
		body.add_child(bar)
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
	var nav:=Desk.stack(body,5)
	var rail:=Sheet.flow(nav,14)
	rail.custom_minimum_size.y=70
	var selected_event:Dictionary=current.event
	var logo:=Desk.Kit.pic(rail,A.mark(str(selected_event.get("name",""))),0,0,39,39)
	logo.custom_minimum_size=Vector2(39,39)
	var picker:=OptionButton.new()
	picker.name="TournamentEditionPicker"
	picker.fit_to_longest_item=false
	picker.accessibility_name="Выбрать точный выпуск турнира"
	picker.clip_text=true
	picker.custom_minimum_size=Vector2(440,52)
	picker.add_theme_font_override("font",Desk.Kit.BOLD)
	picker.add_theme_font_size_override("font_size",19)
	picker.add_theme_color_override("font_color",Desk.BLUE)
	for state in ["normal","hover","focus","pressed"]:
		var shape:=Desk.Kit.skin(Desk.PANEL,Desk.LINE if state=="normal" else Desk.BLUE,9)
		shape.content_margin_left=15
		shape.content_margin_right=13
		picker.add_theme_stylebox_override(state,shape)
	for choice in choices:
		var edition:=int(choice.event.get("edition",0))
		picker.add_item(str(choice.title)+(" · №%d"%edition if edition>0 else ""))
		picker.set_item_metadata(picker.item_count-1,str(choice.key))
	picker.select(choices.find(current))
	picker.tooltip_text=picker.get_item_text(picker.selected)
	picker.item_selected.connect(func(i:int):
		_select_event(ui,body,s,amateur,str(picker.get_item_metadata(i)),"TournamentEditionPicker"))
	rail.add_child(picker)
	if int(current.idx)>=0:
		Sheet.chip(ui,rail,NAMES[current.idx],_tier_color(TIERS[current.idx]))
		Sheet.cell(ui,rail,Desk.span(int(selected_event.get("start",0)),_end_day(selected_event)),0,Desk.SILVER,false,Desk.Kit.START,18)
		if int(selected_event.get("prize",0))>0:
			Sheet.cell(ui,rail,"$"+Desk.Kit.grouped(int(selected_event.prize))+(" / чел." if current.idx==0 else ""),0,Desk.GOLD,true,Desk.Kit.START,20)
	var space:=Control.new()
	space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rail.add_child(space)
	bar.custom_minimum_size.x=660
	bar.alignment=FlowContainer.ALIGNMENT_END
	rail.add_child(bar)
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
		A.tab(ctrl,stage==step)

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

	for step in range(-1,4):
		var focus:="TournamentStage_%d"%(step+1)
		var caption: String="Все матчи" if step<0 else Playoffs.StageTitles[step]
		var control:=Desk.action(ui,rail,caption,_select_stage.bind(ui,body,s,amateur,step,focus),Desk.GOLD if step==3 else Desk.BLUE,stage==step)
		control.name=focus
		A.tab(control,stage==step)
		if step>=0:control.tooltip_text=Playoffs.stamp(event,step,int(ui.career.day))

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
	var results:=OpenStats.Record.list(e.get("results"))
	var exact:Dictionary={}
	for raw in results:
		if not raw is Dictionary or not raw.has("a") or not raw.has("b"): continue
		if OpenStats.Record.integer(raw.get("round",stage))!=stage: continue
		var a:=OpenStats.Record.integer(raw.a)
		var b:=OpenStats.Record.integer(raw.b)
		if a<0 or b<0 or a==b:continue
		var found:=false
		if pair.size()==2:
			var x:=OpenStats.Record.integer(pair[0])
			var y:=OpenStats.Record.integer(pair[1])
			found=(a==x and b==y) or (a==y and b==x)
		elif stage==1:found=OpenStats.Record.integer(raw.get("round"))==1
		if found:
			if not exact.is_empty():return {} # Ambiguous receipts cannot open a foreign scoreboard.
			exact=raw
	if not exact.is_empty():return exact
	# Legacy entries without side metadata are positional only.
	if results.size()>index and results[index] is Dictionary:
		var old: Dictionary=results[index]
		if not old.has("a") and not old.has("b") and int(old.get("round",stage))==stage: return old
	return {}

static func _open_cup(ui,body: Control,e: Dictionary,archived: bool,stage: int=-1) -> void:
	var mix:=Mix.open.bind(ui) if not archived and Mix.Groups.team_key(ui.career).begins_with("team:amateur:") else Callable()
	OpenBracket.build(ui,body,e,archived,stage,_open_result,registration.bind(ui),mix)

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
	if _playoff(e):
		var snapshot: Dictionary=e.duplicate(false)
		var maps:=_snapshot_records(e)
		snapshot["matches"]=maps
		var routes:=ReportRoutes.facts(ui,e,maps)
		routes["go"]=ReportRoutes.queue.bind(ui,e)
		ScheduleList.build(ui,body,snapshot,_playoff_slots(e),stage,routes,_playoff_live(s,e),_results.bind(ui,e))
		return
	var header:=Compact.panel(body,Compact.SURFACE,14,8,5,Compact.EDGE.lerp(tint,.24))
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
	var phases:=Compact.panel(body,Compact.BG,14,9,7)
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
	var tile:=Compact.panel(parent,Compact.DEEP,10,6,4,Compact.EDGE.lerp(tint,.30) if final or live else Compact.EDGE)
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

static func _archive(ui,rail: Control,s: Dictionary,amateur: Dictionary,tier: String,page: int,focus:String="") -> void:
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
	var history:=Sheet.column(rail,8)
	history.name="CyberCupArchive"
	var head:=Sheet.row(history,12)
	Compact.icon(head,"cup",Compact.GOLD,25)
	Compact.label(head,"Итоги турниров",28,Compact.INK,true,1)
	Compact.badge(head,"В архиве  "+str(events.size()),Compact.MUTED)
	var per:=8
	var pages:=maxi(1,ceili(float(events.size())/per))
	page=clampi(page,0,pages-1)
	ui.set_meta("compact_tournament_archive_page",page)
	var show:=func(e:Dictionary,id:String):
		if Sheet.locked(ui):return
		if e.has("tier"):
			_results(ui,e)
		else:
			var scroll:int=ui.page_scroll.scroll_vertical
			var go_back:=func():
				_filtered(ui,rail,s,amateur,2,page,id)
				ui.page_scroll.set_deferred("scroll_vertical",scroll)
			_clear(rail)
			var back:=Compact.action(ui,Sheet.flow(rail),"‹  К итогам турниров",go_back,Compact.BLUE)
			ui.page_scroll.set_deferred("scroll_vertical",0)
			back.name="TournamentArchiveBack"
			_open_cup(ui,rail,e,true)
			back.grab_focus.call_deferred()
	var ledger:=Ledger.new()
	history.add_child(ledger)
	ledger.requested_focus=focus
	ledger.setup(ui,events.slice(page*per,page*per+per),show,_end_day)
	if events.is_empty():
		var empty:=Compact.panel(history)
		Compact.label(empty,"Пока нет итогов",22,Compact.INK,true,1)
		Compact.label(empty,"Здесь появятся завершённые турниры выбранного уровня.",17,Compact.MUTED,false,1)
	if pages>1:
		var pager:=Sheet.row(history,10)
		Compact.label(pager,"%d–%d из %d выпусков"%[page*per+1,mini((page+1)*per,events.size()),events.size()],16,Compact.MUTED,false,1)
		var back:=Compact.action(ui,pager,"‹  Назад",_filtered.bind(ui,rail,s,amateur,2,page-1,"TournamentArchivePrevious"))
		back.name="TournamentArchivePrevious"
		back.disabled=page==0
		Compact.label(pager,"%d / %d"%[page+1,pages],17,Compact.BODY,true)
		var next:=Compact.action(ui,pager,"Далее  ›",_filtered.bind(ui,rail,s,amateur,2,page+1,"TournamentArchiveNext"))
		next.name="TournamentArchiveNext"
		next.disabled=page+1>=pages

static func _tier_color(tier: String) -> Color:
	if tier=="OPEN": return Sheet.TEAL
	if tier=="T1": return Sheet.GOLD
	return Sheet.VIOLET if tier=="T2" else Sheet.SKY
