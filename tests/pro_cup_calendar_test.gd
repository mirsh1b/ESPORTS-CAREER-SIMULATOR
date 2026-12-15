extends SceneTree
# Deterministic isolated fixtures, not a loaded career or player save.
const Cups = preload("res://scripts/tournaments.gd")
const S = preload("res://scripts/pro_cup_schedule.gd")
const A = preload("res://scripts/npc_activity.gd")
const D = preload("res://scripts/game_data.gd")
const V = preload("res://scripts/club_divisions.gd")
const Dates = preload("res://scripts/career_dates.gd")
const FIRST := 45 # January 14, 2027, in the game's immutable calendar.
var serial := 0
var failures := 0

func _require(ok: bool,reason: String="Tournament fixture check failed") -> void:
	if ok: return
	failures += 1
	push_error(reason)

func _fresh() -> Dictionary:
	return {"day":30,"world_seed":13,"pro_career":{}}

func _slots(c: Dictionary) -> Dictionary:
	var out := {}
	for d in D.scene_rosters(c):
		out[d.tier] = d.teams.map(func(t):return str(t.tag))
	return out

func _begin(c: Dictionary,first: int) -> Dictionary:
	var state := Cups.state(c)
	state.next_start = first
	if not S.enabled(state): S.activate(state,int(c.day))
	var fixtures := A.regular_fixtures(c,first-1)
	_require(fixtures.size()==24,"The existing Wednesday round qualifies all 48 clubs")
	S.create(state,first,fixtures)
	return state

func _job(q: Dictionary,tier: String) -> Dictionary:
	return {"a":q.a,"b":q.b,"tier":tier,"qualifier_id":q.id,"day":int(q.day),"regular":true,
		"wins_a":1,"wins_b":0,"maps":[{"map":"MIRAGE"}],"elapsed":46,"round_diff":8,"final":false,"human_played":false,"player_tag":""}

func _qualify(c: Dictionary,state: Dictionary,favored: Array=[],omit_tier: String="") -> void:
	for e in state.events:
		for q in e.qualifiers:
			if e.tier==omit_tier and q==e.qualifiers[0]: continue
			var job := _job(q,str(e.tier))
			if q.b in favored: job.wins_a=0; job.wins_b=1
			serial += 1
			c["pro_stats"] = {"serial":serial}
			Cups._clock_complete(c,state,job,{"regular":true})
			_require(q.status=="PLAYED" and int(q.map_id)==serial,"Same settled official map ID, no second sim")
			var chosen := str(q.winner)
			job.wins_a = 1-int(job.wins_a)
			job.wins_b = 1-int(job.wins_b)
			Cups._clock_complete(c,state,job,{"regular":true})
			_require(q.winner==chosen,"An already settled receipt must never be reassigned")

func _stage(state: Dictionary,e: Dictionary,day: int,favored: Array=[]) -> void:
	for box in Cups.playoff_slots(e):
		if int(box.day)!=day: continue
		_require(box.state=="READY" and box.a!=box.b)
		var winner: String = box.b if box.b in favored else box.a
		var final_round: bool = box.stage=="FINAL"
		var games: Array = []
		for i in (2 if final_round else 1):
			serial += 1
			games.append({"map":"MIRAGE" if i==0 else "ANCIENT","a":13 if winner==box.a else 8,"b":13 if winner==box.b else 8,"map_id":serial})
		var fixture := {"id":box.id,"stage":box.stage,"slot":box.slot,"best_of":box.best_of,"a":box.a,"b":box.b,
			"a_maps":games.size() if winner==box.a else 0,"b_maps":games.size() if winner==box.b else 0,
			"maps":games,"winner":winner,"round_diff":5*games.size()*(1 if winner==box.a else -1),"final":final_round,
			"forfeit":false,"player_tag":"","day":day}
		Cups._record(state,e,fixture)
		var once: Dictionary = state.clubs.duplicate(true)
		Cups._record(state,e,fixture)
		_require(state.clubs==once,"Repeated PLAYOFF_8 slot doesn't book a second stats result")
		if final_round:
			e.champion = winner
			e.runner_up = box.b if winner==box.a else box.a
			e.finished = true
			e.status = "COMPLETE"

func _budget_check(c: Dictionary,state: Dictionary,first: int,favored: Array=[]) -> void:
	var league := 0
	var cup := 0
	for day in range(first-1,first+12):
		var used := {}
		for f in A.regular_fixtures(c,day):
			league += 1
			for member in [f.tag,f.opponent]:
				_require(not used.has(member),"Duplicate regular fixture")
				used[member] = true
		for e in state.events:
			var before: int = e.matches.size()
			if S.phase_on(e,day)<0: continue
			for slot in Cups.playoff_slots(e):
				if int(slot.day)!=day: continue
				for member in [slot.a,slot.b]:
					_require(not str(member).is_empty() and not used.has(member),"Cup competes with the same club's league slot")
					used[member] = true
			_stage(state,e,day,favored)
			for i in range(before,e.matches.size()): cup += e.matches[i].maps.size()
	_require(league==72 and cup==24,"All three divisions, no duplicate round, <=99-map budget")
	for e in state.events:
		_require(e.finished and e.matches.size()==7 and e.teams.size()==8)
		var sum := 0
		for tag in e.teams: sum += roundi(float(e.prize)*S.share(e,tag))
		_require(sum==int(e.prize),"Every cup spends exactly its original purse")
		_require(V.cup_points(e,e.champion)==100 and V.cup_points(e,e.runner_up)==60)

func _test_schedule() -> void:
	var t3 := Dates.date(FIRST)
	_require(t3.month==1 and t3.day==14 and Dates.weekday(FIRST)==3)
	_require(S.anchor(38)==FIRST)
	_require(S.days_for(FIRST,"T3")==[45,46,48] and S.days_for(FIRST,"T2")==[49,50,52] and S.days_for(FIRST,"T1")==[53,54,56])
	for day in [30,39,45,56,60,205,215,230,372,403]:
		var next := S.anchor(day)
		_require(next>=day and Dates.weekday(next)==3)
		for d in range(next-1,next+12): _require(not A.LifePhase.offseason(d))
	var c := _fresh()
	var state := Cups.state(c)
	state.next_start = FIRST
	var cleared := state.duplicate(true)
	state.events = [{"tier":"T3","edition":1,"start":42,"finished":false}]
	state.pending_series = [{"a":"A","b":"B","day":44,"tier":"T3","edition":1}]
	var before := state.duplicate(true)
	S.activate(state,30)
	_require(state==before and not S.enabled(state),"Legacy active and queued never rewritten")
	state.pending_series.clear()
	S.activate(state,30)
	_require(not S.enabled(state),"Even between legacy rounds, protect the active cup")
	c.tournaments = cleared
	state = Cups.state(c)
	_require(Cups.calendar_entries(c,FIRST)==["18:00 · Кубок"],"Old read path still describes a legacy cup")
	S.activate(state,30)
	var initial: Dictionary = state.duplicate(true)
	var forecast := Cups.calendar_preview(c)
	_require(forecast.size()==3 and forecast[0].teams.is_empty() and forecast[2].status=="SCHEDULED")
	_require(Cups.calendar_entries(c,FIRST-1)==["18:00 · Квалификация клубов"])
	_require(Cups.calendar_entries(c,FIRST+4)==["18:00 · Masters Cup · 1/4"])
	_require(Cups.calendar_entries(c,FIRST+11)==["18:00 · Premier Cup · Финал"])
	_require(Cups.calendar_entries(c,FIRST+2).is_empty())
	_require(state==initial,"Fetching a forecast cannot mutate a save")
	state = _begin(c,FIRST)
	_qualify(c,state)
	for e in state.events:
		_require(e.status=="BRACKET" and e.teams.size()==8 and e.qualifiers.size()==8)
		_require(Cups.playoff_slots(e).size()==7)
		var places := Cups.playoff_slots(e)
		_require(places[0].best_of==1 and places[4].best_of==1 and places[6].best_of==3)
		_require(str(places[6].a).is_empty() and places[6].from.size()==2)
	var persisted: Dictionary = JSON.parse_string(JSON.stringify(c))
	c = persisted
	state = Cups.state(c)
	_require(Cups.calendar_preview(c).size()==6)
	_require(Cups.calendar_entries(c,FIRST+4)==["18:00 · Masters Cup · 1/4"])
	_budget_check(c,state,FIRST)
	_require(S.anchor(FIRST+S.DAYS_BETWEEN)==59)

func _test_outages() -> void:
	var c := _fresh()
	var state := _begin(c,FIRST)
	_qualify(c,state,[],"T3")
	var t3: Dictionary = state.events[0]
	var t2: Dictionary = state.events[1]
	var t1: Dictionary = state.events[2]
	_require(not S.seed(t3) and S.seed(t2) and S.seed(t1))
	var a := str(t3.qualifiers[0].a)
	var b := str(t3.qualifiers[0].b)
	var q: Dictionary = t3.qualifiers[0]
	var job := _job(q,"T3")
	_require(not S.settle_qualifier(state,job,{"a":a,"b":b,"winner":"OTHER","forfeit":true},0))
	_require(S.settle_qualifier(state,job,{"a":a,"b":b,"winner":"","forfeit":true},0))
	_require(q.status=="VOID" and not S.seed(t3),"Double no-show does not produce a seed")
	# Archive real results only; the engine's closure labels incomplete
	# registration without constructing matches, payouts or points.
	Cups._cancel_playoff(c,state,t3,"QUALIFIER_INCOMPLETE")
	_require(t3.finished and t3.matches.is_empty() and t3.champion=="" and state.archive.size()==1)
	_require(Cups.calendar_entries(c,FIRST).is_empty() and not Cups.calendar_entries(c,FIRST+4).is_empty())

func _test_manual() -> void:
	var c := _fresh()
	var state := _begin(c,FIRST)
	var e: Dictionary = state.events[0]
	var q: Dictionary = e.qualifiers[0]
	var regular := _job(q,"T3")
	var wrong := {"id":10,"a":q.b,"b":q.a,"tier":"T3","day":q.day,"event":"UNRELATED","score_a":13,"score_b":7,"map":"NUKE"}
	c["pro_stats"]={"serial":10,"maps":[wrong]}
	Cups._manual_qualifier(c,state,regular,str(q.a),str(q.b),int(q.day))
	_require(q.status=="PENDING")
	var correct := wrong.duplicate()
	correct.id = 11
	correct.event = "OFFICIAL"
	c.pro_stats.maps.append(correct)
	var notes: Dictionary = c.pro_stats.duplicate(true)
	Cups._manual_qualifier(c,state,regular,str(q.a),str(q.b),int(q.day))
	_require(q.status=="PLAYED" and q.winner==q.b and int(q.map_id)==11 and c.pro_stats==notes,"Already played archive credits one qualifier and no new map")

func _test_movement() -> void:
	var c := _fresh()
	var seed := _slots(c)
	var best: String = seed.T3[0]
	var weak2: String = seed.T2[0]
	var weak1: String = seed.T1[0]
	var strong: Array = seed.T1.slice(1,9)
	var state: Dictionary
	var first := FIRST
	for cycle in range(1,4):
		state = _begin(c,first)
		var favored := [weak1,weak2,best]
		_qualify(c,state,favored)
		for e in state.events:
			for day in e.days: _stage(state,e,int(day),favored)
		for tier in seed:
			for tag: String in seed[tier]:
				state.clubs[tag].points = 450 if tag in strong else (350 if tag==best else 22)
				state.clubs[tag].titles = int(tag==best or tag in strong)
		var roster := D.scene_rosters(c)
		for tier in roster:
			for team in tier.teams:
				team.rating = 1 if str(team.tag) in [weak1,weak2] else 70
		var rankings := Cups.rankings(c,roster)
		_require(rankings[8].tag==best,"Controlled two-checkpoint top-nine eligibility")
		var sample: Array = state.events.duplicate(true)
		V.settle(c,state,func() -> Array:return rankings)
		_require(state.events==sample,"Only subsequent registrations can see the new division")
		var once := D.tier_cycle(c).duplicate(true)
		V.settle(c,state,func() -> Array:return rankings)
		_require(D.tier_cycle(c)==once)
		var current := D.current_tier(c,best,"T3")
		_require(current==["T3","T2","T1"][cycle-1],"Sustained top-nine moves one adjacent tier at each certified checkpoint")
		c = JSON.parse_string(JSON.stringify(c))
		first = S.anchor(first+S.DAYS_BETWEEN)
	var pools := _slots(c)
	_require(pools.T3.size()==16 and pools.T2.size()==16 and pools.T1.size()==16)
	var all: Array = pools.T1+pools.T2+pools.T3
	_require(Array(all).filter(func(t):return all.count(t)==1).size()==48)
	_require(D.current_tier({},best,"T3")=="T3","A view or another save can't inherit movement")

func _initialize() -> void:
	_test_schedule()
	_test_outages()
	_test_manual()
	_test_movement()
	if failures>0:
		printerr("PRO_CUP_CALENDAR FAIL count=",failures)
		quit(1)
		return
	print("PRO_CUP_CALENDAR PASS dates+qualification+24/48/27+old-saves+knockout+no-double+exact-prizes+real-rank")
	quit(0)
