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
	_require(fixtures.size()==24,"The existing Wednesday round qualifies 48 clubs with one rotating bye")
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

func _stage(state: Dictionary,e: Dictionary,day: int,favored: Array=[],lose: String="") -> void:
	for box in Cups.playoff_slots(e):
		if int(box.day)!=day: continue
		_require(box.state=="READY" and box.a!=box.b)
		var winner: String = box.b if box.b in favored else box.a
		if not lose.is_empty() and lose in [box.a,box.b]: winner = box.b if lose==box.a else box.a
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
	_require(Cups.calendar_entries(c,FIRST+4)==["17:30 · ESL Challenger League · 1/4"])
	_require(Cups.calendar_entries(c,FIRST+11)==["16:30 · IEM Kraków · Финал"])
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
	_require(Cups.calendar_entries(c,FIRST+4)==["17:30 · ESL Challenger League · 1/4"])
	_budget_check(c,state,FIRST)
	_require(S.anchor(FIRST+S.DAYS_BETWEEN)==59)

func _test_variants() -> void:
	var times: Dictionary={}
	for first in [45,59,73,87]:
		for tier in S.TIERS:
			var draft:=S.draft(first,1,tier)
			var saved: Dictionary=JSON.parse_string(JSON.stringify(draft))
			var c:={"tournaments":{"events":[saved]}}
			for slot in S.bracket(saved):
				_require(slot.minute==S.club_time(c,slot.day),"Preview agrees with the clock after reload")
				times[slot.minute]=true
			saved.erase("start_minutes")
			_require(S.club_time(c,draft.start)==1080,"A saved legacy bracket retains the evening slot")
	_require(times.size()==6 and S.days_for(73,"T3")==[73,75,76],"Rotating starts and rest days")
	const Mix=preload("res://scripts/amateur_format.gd")
	for day in [3,9]:
		var event:=Mix.edition(day)
		event.round=1
		_require(Mix.best_of(event)==(3 if day==3 else 1),"Standard and blitz finals")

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
	Cups._cancel_playoff(c,state,t3,"QUALIFIER_INCOMPLETE",FIRST)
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
		var score := {}
		for tier in seed:
			for tag: String in seed[tier]:
				score[tag] = 450 if tag in strong else (350 if tag==best else 22)
				state.clubs[tag].titles = int(tag==best or tag in strong)
		var roster := D.scene_rosters(c)
		for tier in roster:
			for team in tier.teams:
				team.rating = 1 if str(team.tag) in [weak1,weak2] else 70
		var rankings := Cups._rank_rows(state,roster,score)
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
	_require(pools.T3.size()==16 and pools.T2.size()==17 and pools.T1.size()==16)
	var all: Array = pools.T1+pools.T2+pools.T3
	_require(Array(all).filter(func(t):return all.count(t)==1).size()==49)
	_require(D.current_tier({},best,"T3")=="T3","A view or another save can't inherit movement")

func _rank_item(rows: Array,tag: String) -> Dictionary:
	for row in rows:
		if row.tag==tag: return row
	return {}

func _legacy_archive(tier: String,edition: int,final_day: int,champion: String,runner: String,third: String) -> Dictionary:
	var teams := [champion,runner,third]
	var matches: Array = []
	for i in range(4):
		var sides: Array = Cups.PAIRS[i] if i<3 else [0,1]
		var is_final := i==3
		var maps: Array = [{"map":"MIRAGE","a":16,"b":10}]
		if is_final: maps.append({"map":"ANCIENT","a":16,"b":13})
		matches.append({"day":final_day-3+i,"a":teams[sides[0]],"b":teams[sides[1]],"winner":teams[sides[0]],
			"a_maps":maps.size(),"b_maps":0,"maps":maps,"round_diff":6,"final":is_final,"forfeit":false})
	return {"tier":tier,"start":final_day-3,"edition":edition,"finished":true,"teams":teams,
		"champion":champion,"runner_up":runner,"matches":matches,"finalists":[champion,runner]}

func _test_world_archive() -> void:
	var c := _fresh()
	c.day = 240
	var slots := _slots(c)
	var nip := "VRS020"
	var vitality := "AUR"
	_require(nip in slots.T2 and vitality in slots.T1,"Real stock clubs under the expected historical seed")
	var top: Array = slots.T1.filter(func(tag):return tag!=vitality)
	var middle: Array = slots.T2.filter(func(tag):return tag!=nip)
	var bottom: Array = slots.T3
	var t1 := _legacy_archive("T1",1,151,vitality,str(top[0]),str(top[1]))
	var n1 := _legacy_archive("T2",1,147,nip,str(middle[0]),str(middle[1]))
	var n2 := _legacy_archive("T2",2,161,nip,str(middle[2]),str(middle[1]))
	var bronze := _legacy_archive("T3",1,143,str(bottom[0]),str(bottom[1]),str(bottom[2]))
	var cap := str(middle[3])
	var inside := _legacy_archive("T1",3,129,str(top[2]),str(top[0]),str(top[1]))
	var outside := _legacy_archive("T1",4,128,str(top[3]),str(top[0]),str(top[1]))
	inside.matches.back().erase("day") # Legacy archive's fixed start+3 final.
	var extra := _legacy_archive("T1",5,160,str(top[3]),str(top[0]),str(top[1]))
	extra.status = "CANCELLED"
	var future := _legacy_archive("T1",6,241,str(top[3]),str(top[0]),str(top[1]))
	var recovered := _legacy_archive("T1",7,174,str(top[3]),str(top[0]),str(top[1]))
	recovered.recovery_blocked = true
	var wrong_final := _legacy_archive("T1",8,188,str(top[3]),str(top[0]),str(top[1]))
	wrong_final.matches.back().winner = str(top[0])
	var dup := n1.duplicate(true)
	dup.id = "replayed-stale-copy" # the same authoritative tier/edition/start key
	var ties: Array = top.slice(4,8)
	var s := Cups.state(c)
	s.clubs[nip].merge({"points":400,"titles":2,"prize":36000,"series":8,"wins":8},true)
	s.clubs[vitality].merge({"points":300,"titles":1,"prize":72000},true)
	s.clubs[str(top[3])].points=14000 # An opaque lifetime total can never leak back in.
	s.archive=[dup,t1,n1,n2,bronze,inside,outside,extra,future,recovered,wrong_final,
		_legacy_archive("T3",2,157,cap,str(bottom[3]),str(bottom[4])),
		_legacy_archive("T3",3,171,cap,str(bottom[3]),str(bottom[4])),
		_legacy_archive("T2",3,175,cap,str(middle[4]),str(middle[5])),
		_legacy_archive("T2",4,189,cap,str(middle[4]),str(middle[5]))]
	for i in ties.size():
		s.clubs[str(ties[i])].titles = 3 if i==0 else 1
		s.archive.append(_legacy_archive("T1",9+i,190+i,str(ties[i]),str(top[0]),str(top[1])))
	var scene := D.scene_rosters(c)
	for group in scene:
		for team in group.teams:
			var i := ties.find(team.tag)
			if i>=0: team.rating = [50,70,80,80][i]
	var before := JSON.stringify(c)
	var ranked := Cups.rankings(c,scene)
	var a := _rank_item(ranked,nip)
	var b := _rank_item(ranked,vitality)
	_require(a.get("points")==200 and a.get("titles")==2 and a.get("rank")==10 and a.get("tier")=="T1" and a.get("prize")==36000,"NiP is now T1 at #10, but its two archived T2 wins are still worth 200. Actual: "+str(a))
	_require(b.get("points")==300 and int(b.get("rank",0))<int(a.get("rank",0)),"A real T1 world title outranks the NiP case")
	_require(_rank_item(ranked,str(middle[0])).get("points")==60 and _rank_item(ranked,str(bottom[0])).get("points")==50
		and _rank_item(ranked,str(bottom[1])).get("points")==30,"T2 runner, T3 champion and runner weights")
	_require(_rank_item(ranked,cap).get("points")==240,"Combined past T2+T3 points capped, no current-tier repricing")
	_require(_rank_item(ranked,str(top[2])).get("points")==300 and _rank_item(ranked,str(top[3])).get("points")==0,
		"111-day inclusive boundary; reject 112-day-old, future, canceled, corrupt, and recovery archives")
	var first := _rank_item(ranked,str(ties[0]))
	var last := _rank_item(ranked,str(ties[1]))
	var same_a := _rank_item(ranked,str(ties[2]))
	var same_b := _rank_item(ranked,str(ties[3]))
	var title_and_rating := int(first.rank)<mini(int(same_a.rank),int(same_b.rank)) and int(last.rank)>maxi(int(same_a.rank),int(same_b.rank))
	var exact_order := false
	if title_and_rating:
		exact_order = (int(same_a.rank)<int(same_b.rank))==(str(ties[2])<str(ties[3]))
	_require(exact_order,"Preserve titles, roster strength and tag tie-breaks")
	_require(JSON.stringify(c)==before,"Ranking projection cannot change old points, results, purse, histories, titles or career")
	var restored: Dictionary = JSON.parse_string(before)
	var restored_rows := Cups.rankings(restored,scene)
	_require(restored_rows.size()==ranked.size(),"All 49 rows survive save reload")
	for i in range(mini(restored_rows.size(),ranked.size())):
		var old: Dictionary = ranked[i]
		var current: Dictionary = restored_rows[i]
		_require(str(old.tag)==str(current.tag) and str(old.tier)==str(current.tier)
			and [int(old.rank),int(old.points),int(old.titles),int(old.prize)]==[int(current.rank),int(current.points),int(current.titles),int(current.prize)],
			"Physical JSON numeric normalization preserves projection of "+str(old.tag))
	var future_only := _fresh()
	future_only.day = 240
	Cups.state(future_only).clubs[nip].points=99999
	_require(_rank_item(Cups.rankings(future_only,D.scene_rosters(future_only)),nip).get("points")==0,"No invented history when old archive is absent")
	print("WORLD_RANK_ARCHIVE PASS nip=200 t1=300 cap=240 legacy=1 ties=1 raw_preserved=1")

func _test_world_policy_move() -> void:
	var c := _fresh()
	var nip := "VRS020"
	var vitality := "AUR"
	var initial := _slots(c)
	var avoid := {vitality:true}
	var date := FIRST
	for cycle in range(3):
		for fixture in A.regular_fixtures(c,date-1):
			if fixture.tag==vitality: avoid[fixture.opponent]=true
			if fixture.opponent==vitality: avoid[fixture.tag]=true
		date=S.anchor(date+S.DAYS_BETWEEN)
	var weak := ""
	for tag in initial.T1:
		if not avoid.has(tag):
			weak=str(tag)
			break
	_require(not weak.is_empty(),"Choose a T1 incumbent that can earn real qualifier/QF evidence against other sides")
	if weak.is_empty(): return
	var first := FIRST
	for cycle in range(1,4):
		var s := _begin(c,first)
		_qualify(c,s,[nip,vitality,weak])
		for e in s.events:
			for day in e.days: _stage(s,e,int(day),[nip,vitality],weak)
			s.archive.push_front(e.duplicate(true))
		c.day=first+S.LAST_DAY
		var scene := D.scene_rosters(c)
		for group in scene:
			for team in group.teams:
				team.rating = 1 if team.tag==weak else 70
		var new_table := Cups.rankings(c,scene)
		var expected := mini(100*cycle,Cups.WORLD_RANK_LOWER_CAP)
		_require(_rank_item(new_table,nip).get("points")==expected,"PLAYOFF_8 archived champion feeds real ranking and promotion")
		var before := JSON.stringify([s.events,s.archive,s.clubs])
		if cycle==1:
			var old_table := Cups._rank_rows(s,scene,{nip:400})
			V.settle(c,s,func() -> Array:return old_table)
			var old: Dictionary = D.tier_cycle(c).rank_review
			old.erase("points_policy") # matches a Stable #2095 rank review
			old.changes[weak]={"edition":1,"direction":-1}
			_require(int(old.ranks[nip].rank)==1 and int(old.ranks[nip].points)==400)
		else:
			var provide := func() -> Array: return new_table
			V.settle(c,s,provide,Cups.WORLD_RANK_POINTS_POLICY)
			var review: Dictionary = D.tier_cycle(c).rank_review
			_require(int(review.points_policy)==Cups.WORLD_RANK_POINTS_POLICY and review.recent.size()==cycle,"Keep actual played evidence when the leaderboard policy changes")
			_require(D.current_tier(c,nip,"T2")==("T2" if cycle==2 else "T1"),"No mixed old+new fast streak; two new qualified sporting checkpoints still promote NiP")
			var movement: Dictionary = review.changes.get(weak,{})
			_require(int(movement.get("edition",0))==(1 if cycle==2 else 3),"Keep cooldown ledger, and record only a real adjacent move")
			if cycle==2:
				_require(V._rank_pair({"u":{"rank":1,"points":400,"titles":0},"d":{"rank":48,"points":0,"titles":0}},
					{"u":{"rank":int(review.ranks[nip].rank),"points":200,"titles":0},"d":{"rank":int(review.ranks[weak].rank),"points":0,"titles":0}},
					"u","d",1),"The promoted candidate would have passed a wrongly mixed-policy comparison")
			else:
				_require(D.current_tier(c,weak)=="T2" and D.tier_cycle(c).moved[nip]=="T2","Physical adjacent slot exchange proven")
			var once := JSON.stringify(D.tier_cycle(c))
			V.settle(c,s,provide,Cups.WORLD_RANK_POINTS_POLICY)
			_require(JSON.stringify(D.tier_cycle(c))==once,"No duplicate division settlement")
		_require(JSON.stringify([s.events,s.archive,s.clubs])==before,"Policy and movement never rewrite sporting results, historical points, prizes or trophies")
		c=JSON.parse_string(JSON.stringify(c))
		first=S.anchor(first+S.DAYS_BETWEEN)
	var s := Cups.state(c)
	var promoted := _rank_item(Cups.rankings(c,D.scene_rosters(c)),nip)
	_require(promoted.get("tier")=="T1" and promoted.get("points")==240,"Promoted team's historic T2 cups never become T1 cups")
	c.day=int(c.day)+7
	var opponents: Array = Array(_slots(c).T1).filter(func(tag):return tag!=nip)
	s.archive.push_front(_legacy_archive("T1",42,int(c.day),nip,str(opponents[0]),str(opponents[1])))
	_require(_rank_item(Cups.rankings(c,D.scene_rosters(c)),nip).get("points")==540,"New genuine T1 win adds 300 to capped historic lower points")
	print("WORLD_RANK_MOVE PASS old_snapshot=ignored actual_checkpoints=2 adjacent=1 t1_win=+300")

func _test_invites() -> void:
	var c := _fresh()
	var s := Cups.state(c)
	s.next_start=FIRST
	S.activate(s,30)
	var rows := []
	var slots := _slots(c)
	for tier in ["T1","T2","T3"]:
		for tag in slots[tier]:
			rows.append({"tag":tag,"tier":tier,"points":100-rows.size(),"rank":1+rows.size()})
	S.create(s,FIRST,A.regular_fixtures(c,FIRST-1),rows)
	c.pro_career.contract={"tag":slots.T1[0],"start":1,"end":FIRST+20}
	Cups._draw_mail(c,s.events,FIRST-1)
	Cups._draw_mail(c,s.events,FIRST-1)
	var inbox: Array=Cups.Mail.state(c).messages
	_require(inbox.size()==1 and inbox[0].terms.direct and inbox[0].terms.rank==1)
	var favored := []
	for e in s.events:
		_require(e.direct.size()=={"T1":4,"T2":2,"T3":0}[e.tier])
		for q in e.qualifiers:
			if q.a in e.direct: favored.append(q.b)
		var empty: Dictionary=e.duplicate(true)
		empty.invite_points.clear()
		_require(S.invitations(empty).is_empty())
	_qualify(c,s,favored)
	for e in s.events:
		_require(e.teams.size()==8 and e.teams.slice(0,e.direct.size())==e.direct)
		for day in e.days: _stage(s,e,day)
		var score := Cups._world_points([e],int(e.end))
		_require(score.get(e.champion,0)>Cups._world_points([e],int(e.end)+90).get(e.champion,0))
		_require(Cups._world_points([e],int(e.end)+112).is_empty())
	_require(not V._collect_playoffs(s.events,s.edition,s.clubs,slots).is_empty(),"Verify frozen invitations at division review")
	var forged: Array=s.events.duplicate(true)
	for e in forged:
		if e.tier=="T1": e.direct.clear()
	_require(V._collect_playoffs(forged,s.edition,s.clubs,slots).is_empty())
	print("INVITES PASS")

func _initialize() -> void:
	_test_invites()
	_test_schedule()
	_test_variants()
	_test_outages()
	_test_manual()
	_test_movement()
	_test_world_archive()
	_test_world_policy_move()
	if failures>0:
		printerr("PRO_CUP_CALENDAR FAIL count=",failures)
		quit(1)
		return
	print("PRO_CUP_CALENDAR PASS dates+qualification+24/48/27+old-saves+knockout+no-double+exact-prizes+real-rank")
	quit(0)
