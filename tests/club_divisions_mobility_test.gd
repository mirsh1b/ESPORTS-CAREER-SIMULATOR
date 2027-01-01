extends SceneTree
# Bounded synthetic inputs for the tier policy itself. Never launches the
# game, creates save files, simulates a match or writes player history.
const Data = preload("res://scripts/game_data.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Divisions = preload("res://scripts/club_divisions.gd")
const Activity = preload("res://scripts/npc_activity.gd")

func _slots(c: Dictionary) -> Dictionary:
	var result := {}
	for d in Data.scene_rosters(c):
		var names: Array = []
		for team in d.teams: names.append(str(team.tag))
		result[str(d.tier)] = names
	return result

func _series(a: String,b: String,final: bool,technical: bool) -> Dictionary:
	var maps: Array = []
	if not technical:
		maps.append({"map":"MIRAGE","a":16,"b":10})
		if final: maps.append({"map":"INFERNO","a":16,"b":9})
	return {"a":a,"b":b,"winner":a,"a_maps":maps.size(),"b_maps":0,"maps":maps,
		"round_diff":6 if not technical else 0,"final":final,"forfeit":technical}

func _edition(c: Dictionary,n: int,technical: String = "") -> Array:
	var entries: Array = []
	var slots := _slots(c)
	for tier in Divisions.TIERS:
		var tags: Array = Activity.entrants(slots[tier],n)
		var matches: Array = []
		for pair in [[0,1],[1,2],[0,2],[0,1]]:
			matches.append(_series(str(tags[pair[0]]),str(tags[pair[1]]),matches.size()==3,tier==technical))
		entries.append({"tier":tier,"start":n*14,"edition":n,"finished":true,
			"teams":tags,"champion":tags[0],"runner_up":tags[1],"matches":matches})
	return entries

func _table(c: Dictionary,up: String,higher: Array,weak: Array) -> Array:
	var scene := Data.scene_rosters(c)
	var s := Cups.state(c)
	var score := {}
	for group in scene:
		for team in group.teams:
			var key := str(team.tag)
			score[key] = 450 if key in higher else (350 if key==up else 0)
			s.clubs[key].titles = 1 if key==up or key in higher else 0
			team.rating = 1 if key in weak else 70
	return Cups._rank_rows(s,scene,score)

func _step(c: Dictionary,n: int,up: String,higher: Array,weak: Array,technical: String = "") -> void:
	var s := Cups.state(c)
	s.edition = n
	s.events = _edition(c,n,technical)
	var table := _table(c,up,higher,weak)
	var source: Array = s.events.duplicate(true)
	var accounts: Dictionary = s.clubs.duplicate(true)
	for event in source: s.archive.push_front(event.duplicate(true))
	var historical: Array = s.archive.duplicate(true)
	Divisions.settle(c,s,func() -> Array: return table)
	assert(s.events==source and s.archive==historical and s.clubs==accounts,"Tier reviews cannot rewrite cup results/accounts")
	var once := Data.tier_cycle(c).duplicate(true)
	Divisions.settle(c,s,func() -> Array: return table)
	assert(Data.tier_cycle(c)==once,"One checkpoint cannot settle twice")

func _regularity(c: Dictionary) -> void:
	var seen := {}
	for tier in Divisions.TIERS:
		var slots := Data.division_slots(c,tier,[])
		assert(slots.size()==(17 if tier=="T2" else 16))
		for tag in slots:
			assert(not seen.has(tag))
			assert(Data.current_tier(c,tag)==tier)
			seen[tag]=true
		var draw := Activity.entrants(slots,12)
		assert(draw.size()==3 and draw[0]!=draw[1] and draw[0]!=draw[2] and draw[1]!=draw[2])
	assert(seen.size()==49)

func _fixture(tag: String) -> Dictionary:
	return {"day":88,"world_seed":23,"tournaments":{},
		"faceit_players":[{"id":"npc_test","career_life":{"club":tag,"club_tier":"T3","joined":3}}],
		"club_market":{"clubs":{tag:{"tier":0,"cash":4111,"roster":["npc_test"],"ledger":[{"amount":124,"kind":"prizes"}]}}},
		"living_world":{"clubs":{tag:{"tier":"T3","roster":["npc_test"],"wins":7}}},
		"pro_career":{"balance":371,"contract":{"tag":tag,"tier":"T3","start":5,"end":150,"duration":145,"daily":51,"buyout":790,"win_bonus":18},
			"offers":[{"tag":tag,"tier":"T3","daily":64,"duration":80}],"loan":{},
			"history":[{"tag":tag,"tier":"T3","score":"16:10"}],"appearances":{"T3":2,"T2":0,"T1":0}}}

func _ranked_tiers() -> void:
	var order:=Data.club_tags()
	var tag:=order[20]
	var c:=_fixture(tag)
	var s:=Cups.state(c)
	var scene:=Data.scene_rosters()
	var points:={}
	for i in order.size(): points[order[i]]=500-10*i
	var rows:=Cups._rank_rows(s,scene,points)
	Cups.Schedule.activate(s,88)
	Cups.Schedule.create_circuit(s,int(s.next_start),rows)
	var draw:=JSON.stringify(s.events)
	var deal:=c.pro_career.contract.duplicate(true) as Dictionary
	for pos in [21,20,11,10,1,11,20,21,49,10]:
		points[tag]=505-10*(pos-1)-int(pos>21)*10
		rows=Cups._rank_rows(s,scene,points)
		assert(rows[pos-1].tag==tag)
		Divisions.apply_ranking(c,s,rows)
		var slots:=_slots(c)
		assert(slots.T1.size()==10 and slots.T2.size()==10 and slots.T3.size()==29)
		for i in rows.size():
			var tier:="T1" if i<10 else ("T2" if i<20 else "T3")
			assert(rows[i].rank==i+1 and rows[i].tier==tier)
			assert(rows[i].tag in slots[tier] and Data.scene_club(rows[i].tag,c).tier==tier)
			var other:=Activity.regular_opponent(rows[i].tag,88,c)
			if other!="":
				assert(other in slots[tier] and Activity.regular_opponent(other,88,c)==rows[i].tag)
		var target:String=rows[pos-1].tier
		deal.tier=target
		assert(c.pro_career.contract==deal and c.pro_career.offers[0].tier==target)
		assert(c.pro_career.history[0].tier=="T3" and c.pro_career.balance==371)
		assert(c.club_market.clubs[tag].tier==Divisions.TIERS.find(target) and c.club_market.clubs[tag].cash==4111)
		assert(c.living_world.clubs[tag].tier==target and c.faceit_players[0].career_life.club_tier==target)
		assert(JSON.stringify(s.events)==draw)
		print("WORLD_TIER PASS rank=",pos," tier=",target," clubs=",rows.size())
	var restored:Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(_slots(restored)==_slots(c) and Data.current_tier(restored,tag)=="T1")
	var saved:=JSON.stringify(restored)
	Divisions.apply_ranking(restored,restored.tournaments,rows)
	Divisions.apply_ranking(restored,restored.tournaments,rows.slice(1))
	assert(JSON.stringify(restored)==saved)

func _initialize() -> void:
	_ranked_tiers()
	var seed := _slots({})
	var fast: String = seed.T3[0]
	var t2: String = seed.T2[0]
	var t1: String = seed.T1[0]
	var top: Array = seed.T1.slice(1,9)
	var weak := [t1,t2]
	var c := _fixture(fast)
	# Real old saves may have partial cycle data without any world table
	# snapshots. Bootstrap playing evidence only from actual archived series.
	var legacy := Cups.state(c)
	for i in range(1,6):
		for event in _edition(c,i): legacy.archive.push_front(event)
	legacy[Data.TIER_CYCLE_KEY]={"last_edition":5,"played":5,"board":{}}
	legacy.edition=6
	legacy.events=_edition(c,6)
	legacy.events[2].finished=false
	var forbidden := func() -> Array:
		assert(false,"Incomplete edition must never query or move ranks")
		return []
	Divisions.settle(c,legacy,forbidden)
	assert(not Data.tier_cycle(c).has("rank_review"))
	_step(c,6,fast,top,weak)
	assert(Data.current_tier(c,fast,"T3")=="T3","Archive evidence is not a rank streak")
	assert(int(Data.tier_cycle(c).rank_review.ranks[fast].rank)==9)
	_step(c,7,fast,top,weak)
	assert(Data.current_tier(c,fast)=="T2" and Data.current_tier(c,t2)=="T3")
	assert(Data.tier_cycle(c).rank_review.changes[fast]=={"edition":7,"direction":1})
	_regularity(c)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	_step(restored,8,fast,top,weak)
	assert(Data.current_tier(restored,fast)=="T1" and Data.current_tier(restored,t1)=="T2")
	assert(Data.tier_cycle(restored).moved[fast]=="T2","One checkpoint at a time")
	_regularity(restored)
	assert(Data.current_tier({},fast,"T3")=="T3","No tier leakage across careers")
	var deal: Dictionary = restored.pro_career.contract
	assert(deal.tier=="T1" and int(deal.daily)==51 and int(deal.end)==150 and int(deal.buyout)==790 and int(deal.win_bonus)==18 and deal.tag==fast)
	assert(int(restored.pro_career.balance)==371 and int(restored.pro_career.offers[0].daily)==64)
	assert(restored.pro_career.history[0].tier=="T3" and int(restored.pro_career.appearances.T3)==2)
	assert(int(restored.club_market.clubs[fast].cash)==4111 and restored.club_market.clubs[fast].roster==["npc_test"])
	assert(restored.faceit_players[0].career_life.club_tier=="T1" and int(restored.faceit_players[0].career_life.joined)==3)

	var stale := _fixture(fast)
	for i in range(1,7): _step(stale,i,fast if i==6 else "",top,weak)
	Data.tier_cycle(stale).rank_review.ranks.erase(top[0])
	_step(stale,7,fast,top,weak)
	assert(Data.current_tier(stale,fast,"T3")=="T3","An incomplete saved ranking cannot count as a checkpoint")
	_step(stale,8,fast,top,weak)
	assert(Data.current_tier(stale,fast)=="T2","Two new valid ranks restore readiness")

	var pending := _fixture(fast)
	for i in range(1,7): _step(pending,i,fast if i==6 else "",top,weak)
	Cups.state(pending).pending_series=[{"a":fast,"b":str(seed.T3[1]),"regular":true}]
	_step(pending,7,fast,top,weak)
	assert(Data.current_tier(pending,fast,"T3")=="T3","A pending club series keeps its tier until settlement")
	Cups.state(pending).pending_series.clear()
	_step(pending,8,fast,top,weak)
	assert(Data.current_tier(pending,fast)=="T2")

	var no_sample := _fixture(fast)
	for i in range(1,8): _step(no_sample,i,fast,top,weak,"T3")
	assert(Data.current_tier(no_sample,fast,"T3")=="T3","Technical series do not count as played")
	var no_streak := _fixture(fast)
	for i in range(1,7): _step(no_streak,i,fast,top,weak)
	assert(Data.current_tier(no_streak,fast)=="T2")
	var no_fast := _fixture(fast)
	for i in range(1,7): _step(no_fast,i,fast if i==6 else "",top,weak)
	assert(Data.current_tier(no_fast,fast,"T3")=="T3","One rank checkpoint is insufficient")

	# Both promotion paths share the same direction and pending-fixture guard.
	var board := {}
	var proof := {}
	var pools := _slots(restored)
	for tier in Divisions.TIERS:
		for tag in pools[tier]:
			board[tag]={"cups":3,"points":0 if tag==fast else 50,"wins":1,"maps":0,"rounds":0}
			proof[tag]={"cups":2,"series":4}
	var previous := {"edition":8,"direction":1}
	var history := {fast:previous}
	assert(not Divisions._available(fast,-1,9,history,{},{}))
	assert(not Divisions._available(fast,-1,10,history,{},{}))
	assert(Divisions._available(fast,-1,11,history,{},{}))
	assert(not Divisions._available(fast,1,11,history,{fast:true},{}))
	assert(not Divisions._cycle_moves(restored,pools,board,{},{},proof,9,history,{}).has(fast))
	var tied := {"up":{"rank":9,"points":100,"titles":1},"down":{"rank":29,"points":100,"titles":1}}
	assert(not Divisions._rank_pair(tied,tied,"up","down",1),"Roster or tag cannot decide a sporting tie")
	print("PASS: adjacent club moves, complete checkpoints, no forfeit proof, rollback hold and legacy preservation.")
	quit()
