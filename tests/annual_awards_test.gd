extends SceneTree

const A = preload("res://scripts/annual_awards.gd")
const Data = preload("res://scripts/game_data.gd")
const Dates = preload("res://scripts/career_dates.gd")
const World = preload("res://scripts/faceit_world.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Schedule = preload("res://scripts/pro_cup_schedule.gd")
const LifeTime = preload("res://scripts/life_activity_time.gd")
const Report = preload("res://tests/daily_test_report.gd")

func _initialize() -> void:
	call_deferred("_exercise")

static func _day(year: int,month: int,date: int) -> int:
	var day := Dates.day_from_date(Vector3i(year,month,date))
	assert(day!=Dates.INVALID_DAY)
	return day

# An isolated unit fixture populates a qualifying award year. This is not a
# simulated game history and is never used by the production career.
func _event(c: Dictionary, day: int, edition: int, tier: String = "T1") -> Dictionary:
	var e := {"tier":tier,"name":"Test Cup","edition":edition,"start":day-3,"teams":["AAA","BBB"],
		"champion":"AAA","runner_up":"BBB","finished":true,"matches":[]}
	var ours: Array=[]
	var theirs: Array=[]
	var board: Array=[]
	for i in range(10):
		var id := "you" if i==0 else "test_%02d"%i
		var p := {"id":id,"name":id,"development":{"age":19 if i==0 else 24}}
		if i<5: ours.append(p)
		else: theirs.append(p)
		board.append({"id":id,"team":0 if i<5 else 1,"rating":1.45 if i==0 else 1.0})
	for i in range(4):
		A.track_map(e,board,ours,theirs,"AAA","BBB",true,i>=2)
		e["matches"].append({"maps":[{"map":"MIRAGE"}]})
	assert(A.complete_event(c,e,day))
	assert(e["mvp"]["id"]=="you")
	assert(not A.complete_event(c,e,day))
	return e

func _eligible_year_archives() -> void:
	var c:=Data.fresh_career()
	var first_2027:=_day(2027,1,1)
	var first_2028:=_day(2028,1,1)
	assert(A.year_at(1)==2026)
	assert(A.year_at(first_2027-1)==2026 and A.year_at(first_2027)==2027)
	assert(A.year_at(first_2028-1)==2027 and A.year_at(first_2028)==2028)
	_event(c,_day(2026,12,10),1)
	assert(A.standings(c,2026).is_empty())
	_event(c,_day(2026,12,17),2)
	assert(A.standings(c,2026).is_empty())
	_event(c,_day(2026,12,22),3)
	var ranked:=A.standings(c,2026)
	assert(ranked.size()==10 and ranked[0]["id"]=="you" and int(ranked[0]["maps"])==12)
	assert(A.honors(c,"you")["mvps"]==3)
	A.close_before(c,first_2027-1)
	assert(A.state(c)["years"].is_empty())
	A.close_before(c,first_2027)
	var archived: Dictionary=A.state(c)["years"]["2026"].duplicate(true)
	assert(archived["eligible"]==10 and archived["events"].size()==3)
	assert(archived["top"][0]["id"]=="you" and archived["young"]["id"]=="you" and archived["team"]=="AAA")
	assert(A.honors(c,"you")["number_one"]==1)
	A.close_before(c,first_2027)
	assert(A.honors(c,"you")["number_one"]==1 and A.state(c)["years"]["2026"]==archived)

	_event(c,_day(2027,2,1),1)
	_event(c,_day(2027,2,15),2)
	_event(c,_day(2027,3,1),3)
	A.close_before(c,first_2028-1)
	assert(not A.state(c)["years"].has("2027") and A.standings(c,2027).size()==10)
	A.close_before(c,first_2028)
	assert(A.honors(c,"you")["number_one"]==2)
	assert(A.state(c)["hall"]["you"]["year"]==2027)
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	A.close_before(restored,first_2028)
	assert(A.honors(restored,"you")["mvps"]==6 and A.honors(restored,"you")["number_one"]==2)
	assert(A.state(restored)["hall"]["you"]["year"]==2027)
	assert(A.state(restored)["years"]["2027"]["events"].size()==3)
	var legacy:=Data.fresh_career()
	assert(not A.complete_event(legacy,{"tier":"T1","edition":1,"start":1,"finished":true,"matches":[{"maps":[{}]}]},4))
	assert(A.honors(legacy,"you").is_empty())
	print("ANNUAL_AWARDS_UNIT eligible=10 days=",first_2027,"/",first_2028)

func _real_official_year_archive() -> bool:
	# Use the actual clocked schedule, all qualifiers and finals, real lineups,
	# round results and official settlements. No generated past career.
	var world:=Data.fresh_career()
	world["player_name"]="Synthetic official awards QA"
	world["world_seed"]=11072
	var first:=Schedule.anchor(_day(2027,1,8))
	world["day"]=first-2
	World.ensure_world(world,Callable(),false)
	var state:=Cups.state(world)
	state["next_start"]=first
	Schedule.activate(state,int(world["day"]))
	if int(state["next_start"])!=first: return false
	var last:=first+Schedule.LAST_DAY
	var played_maps:=0
	var seen_event_ids: Dictionary={}
	var qualifiers: Dictionary={}
	for day in range(first-1,last+1):
		world["day"]=day
		var before:=int(world.get("pro_stats",{}).get("serial",0))
		await Cups.advance(world,false,self,true)
		var cursor:=LifeTime.stamp(day,LifeTime.FIXTURE_TIME)
		var receipts:=0
		while not state["pending_series"].is_empty():
			var boundary:=Cups.next_finish(world,cursor)
			if boundary==LifeTime.NONE or boundary<=cursor or receipts>=36: return false
			await Cups.finish_due(world,boundary,self)
			cursor=boundary
			receipts+=1
		var after:=int(world.get("pro_stats",{}).get("serial",0))
		played_maps+=after-before
		await Cups.advance(world,false,self,true)
		if int(world.get("pro_stats",{}).get("serial",0))!=after: return false
		Report.day(day-first+2,last-first+2,{"phase":"annual_official","career_day":day,
			"maps_this_day":after-before,"maps_total":played_maps,"settled_times":receipts})
	var year:=A.year_at(last)
	var events:=A.events(world,year)
	if year!=2027 or played_maps<=0 or state["archive"].size()!=3 or events.size()!=state["archive"].size(): return false
	for e in state["archive"]:
		if e.get("status","")!="COMPLETE" or e.get("qualifiers",[]).size()!=8 or e.get("matches",[]).size()!=7: return false
		if not e.has("mvp") or World.profile(world,str(e["mvp"]["id"])).is_empty(): return false
		if str(e.get("id","")).is_empty() or seen_event_ids.has(str(e["id"])): return false
		seen_event_ids[str(e["id"])]=true
		for q in e["qualifiers"]:
			var receipt:=int(q.get("map_id",0))
			if q.get("status","")!="PLAYED" or receipt<=0 or qualifiers.has(receipt): return false
			qualifiers[receipt]=true
	if qualifiers.size()!=24 or not state.get("recovery_series",[]).is_empty(): return false
	var preclose:=A.standings(world,year)
	var first_day_next_year:=_day(year+1,1,1)
	A.close_before(world,first_day_next_year-1)
	if A.state(world)["years"].has(str(year)): return false
	A.close_before(world,first_day_next_year)
	var closed: Dictionary=A.state(world)["years"].get(str(year),{})
	if int(closed.get("eligible",-1))!=preclose.size() or closed.get("events",[]).size()!=events.size(): return false
	var frozen:=JSON.stringify(closed,"",true,true)
	A.close_before(world,first_day_next_year)
	if JSON.stringify(A.state(world)["years"][str(year)],"",true,true)!=frozen: return false
	print("ANNUAL_AWARDS_REAL year=",year," official_maps=",played_maps," qualifiers=",qualifiers.size()," events=",events.size()," eligible=",preclose.size())
	return true

func _exercise() -> void:
	_eligible_year_archives()
	if not await _real_official_year_archive():
		push_error("Official tournament ledger or annual closure regression")
		quit(1)
		return
	print("PASS: annual MVP ledger, actual date boundaries, eligible years, old saves, Hall of Fame, and real official cup archives.")
	quit()

