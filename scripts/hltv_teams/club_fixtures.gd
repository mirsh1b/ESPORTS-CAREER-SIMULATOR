extends RefCounted

## Shared read-only lookup for the club overview, results and agenda.
## Regular opponents come from the league calendar. No cup draw is created.
const Cups = preload("res://scripts/tournaments.gd")
const Clock = preload("res://scripts/life_activity_time.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Names = preload("res://scripts/game_data.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Sheet = preload("res://scripts/hltv_statistics/profile_sheet.gd")
const Section = preload("res://scripts/hltv_teams/club_sections.gd")
const HORIZON := 15

static func cup_name(event: Dictionary) -> String:
	var name:=str(event.get("name","Турнир"))
	var number:=int(event.get("edition",0))
	return name+" #%d"%number if number>0 else name

static func nearest(c: Dictionary,tag: String) -> Dictionary:
	var state: Dictionary=c.get("tournaments",{})
	var today:=int(c.get("day",1))
	for job in state.get("pending_series",[]):
		if not job is Dictionary or int(job.get("day",0))!=today: continue
		var a:=str(job.get("a",""))
		var b:=str(job.get("b",""))
		if tag not in [a,b] or a.is_empty() or b.is_empty(): continue
		var title:="Регулярный тур" if job.get("regular",false) else ("Финал" if job.get("final",false) else "Групповой этап")
		return {"day":today,"opponent":b if tag==a else a,"title":title,"playing":true}
	var minute:=int(c.get("calendar",{}).get("minute",Calendar.MORNING))
	for day in range(today,today+HORIZON):
		if day<=int(state.get("last_day",0)) or (day==today and minute>Cups.Schedule.club_time(c,day)): continue
		for event in state.get("events",[]):
			if not event is Dictionary or event.get("finished",false) or event.get("recovery_blocked",false): continue
			if Cups.Schedule.is_playoff(event):
				if Cups.Schedule.phase_on(event,day)<0: continue
				for box in Cups.Schedule.series_on(event,day):
					if box.state!="READY" or tag not in [box.a,box.b]: continue
					var label:=str({"QF":"1/4 финала","SF":"Полуфинал","FINAL":"Финал"}[box.stage])
					return {"day":day,"minute":box.minute,"opponent":box.b if tag==box.a else box.a,"title":cup_name(event)+"  ·  "+label}
				continue
			var stage: int=day-int(event.get("start",0))
			var opponent:=_opponent(event,stage,tag)
			if not opponent.is_empty():
				var kind:="Финал" if stage==Cups.PAIRS.size() else "Группа"
				return {"day":day,"opponent":opponent,"title":cup_name(event)+"  ·  "+kind}
		var fixture:=Cups.Activity.regular_fixture(c,day,tag)
		if fixture.is_empty(): continue
		var rival:=str(fixture["opponent"])
		# A manual official match also fulfils the opponent's regular fixture.
		if day==today:
			var own:=str(Cups.Activity.regular_fixture(c,day).get("tag",""))
			if own in [tag,rival] and _completed(c,day,own): continue
		return {"day":day,"opponent":rival,"title":"Регулярный тур  ·  "+str(fixture.get("tier",""))}
	return {}

static func _completed(c: Dictionary,day: int,tag: String) -> bool:
	for item in c.get("pro_career",{}).get("history",[]):
		if item is Dictionary and int(item.get("day",0))==day and not item.get("trial",false) and str(item.get("tag",""))==tag:
			return true
	return false

static func _opponent(event: Dictionary,stage: int,tag: String) -> String:
	var teams: Array=event.get("teams",[])
	if stage<0 or stage>Cups.PAIRS.size() or teams.size()!=3 or tag not in teams: return ""
	var pair: Array=[]
	if stage<Cups.PAIRS.size():
		var indices: Array=Cups.PAIRS[stage]
		pair=[teams[indices[0]],teams[indices[1]]]
	else:
		pair=event.get("finalists",[])
		# A possible final isn't a fixture until the group has finished.
		if pair.is_empty() and event.get("matches",[]).size()==Cups.PAIRS.size():
			var table: Dictionary=event.get("table",{})
			for team in teams:
				if not table.get(team) is Dictionary or not table[team].has_all(["wins","round_diff"]): return ""
			pair=Cups.standings(event).slice(0,2)
	if pair.size()!=2 or tag not in pair: return ""
	return str(pair[1] if pair[0]==tag else pair[0])

static func timing(fixture: Dictionary) -> String:
	var date:=Calendar.display_date(int(fixture["day"]))
	return date+"  ·  "+("Идёт матч" if fixture.get("playing",false) else Calendar.clock_text(int(fixture.get("minute",Clock.FIXTURE_TIME))))

static func opponent_link(ui,parent: Control,rival: String,extent: int=30) -> void:
	var link:=Sheet.button(parent,Names.club_display_name(rival),Callable(ui,"_open_club_page").bind(rival),"Открыть клуб: "+Names.club_display_name(rival))
	link.disabled=Section.blocked(ui) or rival.is_empty()
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if not rival.is_empty():
		link.icon=Art.logo(rival)
		link.expand_icon=true
		link.add_theme_constant_override("icon_max_width",extent)
		link.add_theme_constant_override("h_separation",10)
