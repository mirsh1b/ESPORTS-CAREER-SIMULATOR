extends SceneTree

# Pure queue/offer checks: no generated world, played rounds, calendar steps,
# save files or external services. Use JSON to exercise numeric save coercion.
const Data = preload("res://scripts/game_data.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

static func fixture() -> Dictionary:
	var c := Data.fresh_career()
	c.day=2
	c.player_name="Тест"
	Calendar.state(c).minute=19*60+24
	for i in range(120):
		var id := "test_%04d"%i
		c.faceit_players.append({"id":id,"name":"Player%d"%i,"elo":2000,"npc_category":"GRINDER","skill":50.0,"career_life":{"club":""}})
	var s := Aim.state(c)
	s.elo=110
	s.peak=127
	for p in c.faceit_players: s.npc_delta[p.id]=110
	return c


# Search real deterministic rolls on tiny in-memory profiles, not simulated
# days. A new search can begin in any minute, including the 59th.
static func _window_fixture(day: int,hour: int,last_minute: int) -> Dictionary:
	var c:=Data.fresh_career()
	c.day=day
	c.calendar={"minute":hour*60+last_minute}
	for i in range(12000):
		var p:={"id":"test_%05d"%i,"name":"Probe%d"%i,"elo":1500,"npc_category":"GRINDER","skill":45.0,"career_life":{"club":""}}
		if Aim.Activity.life_roll(p,day,"aim-minute/%d"%hour,60)!=last_minute: continue
		var expires:=Aim._arrival_end(c,p,day,int(c.calendar.minute))
		if expires<=Aim._stamp(c): continue
		if not Aim.Activity.can_train_aim(c,p,day,c.calendar.minute): continue
		if last_minute==59:
			var next_day:=day+int(hour==23)
			var next_minute:=((hour+1)%24)*60
			if not Aim.Activity.can_train_aim(c,p,next_day,next_minute) or not Aim.Activity.can_train_aim(c,p,next_day,next_minute+1): continue
		c.faceit_players.append(p)
		return c
	return {}

static func _check_boundaries() -> bool:
	var minutes := {}
	for i in range(1200):
		var p := {"id":"minute_%04d"%i}
		minutes[Aim.Activity.life_roll(p,2,"aim-minute/19",60)]=true
	assert(minutes.size()==60)
	for spec in [[2,19,47],[2,19,59],[5,23,59]]:
		var c:=_window_fixture(spec[0],spec[1],spec[2])
		assert(not c.is_empty() and Aim.ranked_pool(c).size()==1)
		var p: Dictionary=c.faceit_players[0]
		var at:=Aim._stamp(c)
		var patience:=5+Aim.Activity.life_roll(p,c.day,"aim-patience/%d"%spec[1],8)
		assert(Aim._arrival_end(c,p,c.day,c.calendar.minute-1)<0)
		var found:=Aim.find_ranked(c,17)
		assert(int(found.until)==at+patience and found.mode in Aim.MODES)
		var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
		for after in [1,2]:
			restored.day=floori(float(at+after)/1440.0)+1
			restored.calendar.minute=posmod(at+after,1440)
			assert(Aim.ranked_pool(restored).size()==1)
			var same:=Aim.find_ranked(restored,10+after)
			assert(int(same.ticket)==int(found.ticket) and same.mode==found.mode and int(same.until)==at+patience)
		restored.shared_faceit_queue={"human":{"phase":"SEARCHING","party":[p.id]}}
		assert(Aim.ranked_pool(restored).is_empty() and Aim.ranked_offer(restored).is_empty())
		restored.shared_faceit_queue={}
		Aim.Activity.reserve_aim(restored.faceit_players[0],restored.day,restored.calendar.minute,15)
		assert(Aim.ranked_pool(restored).is_empty() and Aim.ranked_offer(restored).is_empty())
		c.day=floori(float(at+patience)/1440.0)+1
		c.calendar.minute=posmod(at+patience,1440)
		assert(Aim.ranked_offer(c).is_empty())
	# A real 48-minute legacy ticket is honored until its stored deadline,
	# even when the new schedule does not put its owner in a fresh search.
	var legacy:=fixture()
	var s:=Aim.state(legacy)
	for person in Aim.eligible_players(legacy):
		var end:=Aim._cash_arrival_end(legacy,person,2,1164)
		if end<=Aim._stamp(legacy) or Aim._arrival_end(legacy,person,2,1164)>0: continue
		s.ranked_ticket=8
		s.ranked_offer={"id":person.id,"created":Aim._stamp(legacy),"until":end,"ticket":8,"mode":"AWP"}
		var restored: Dictionary=JSON.parse_string(JSON.stringify(legacy))
		var saved:=Aim.find_ranked(restored,999)
		assert(int(saved.ticket)==8 and saved.mode=="AWP" and saved.id==person.id)
		return true
	return false

static func run() -> bool:
	if not _check_boundaries(): return false
	var c := fixture()
	var s := Aim.state(c)
	var pool := Aim.ranked_pool(c)
	assert(pool.size()>=2,"The static window needs two distinct arrivals")
	# Ranked now has an independent 60-minute projection. Cash invitations
	# retain the separate legacy discipline-specific windows.
	var ranked_ids := {}
	for person in pool:
		assert(not ranked_ids.has(person.id))
		ranked_ids[person.id]=true
	var by_mode := Aim.queue_snapshot(c)
	var cash_ids := {}
	for mode in Aim.MODES:
		for person in by_mode[mode]:
			assert(not cash_ids.has(person.id))
			cash_ids[person.id]=true
	for person in Aim.eligible_players(c):
		assert(ranked_ids.has(person.id)==(Aim._arrival_end(c,person,2,1164)>Aim._stamp(c)))
		assert(cash_ids.has(person.id)==(Aim._cash_arrival_end(c,person,2,1164)>Aim._stamp(c)))
	assert(Aim._ranked_partner(s,pool[0],[pool[0],pool[0]])==-1)
	assert(Aim._ranked_partner(s,pool[0],[pool[0],pool[1]])==1)
	assert(Aim.ranked_offer(c).is_empty() and Aim.decline_ranked(c,0).is_empty())
	var rng := RandomNumberGenerator.new()
	rng.seed=451
	var counts := {"AWP":0,"PISTOL":0,"RIFLE":0}
	for i in range(12000):
		var mode := Aim.draw_ranked_mode(rng)
		counts[mode]+=1
	for value in counts.values(): assert(abs(int(value)-4000)<300)
	print("Ranked modes: ",counts,"; available: ",pool.size())
	var found := Aim.find_ranked(c,435)
	assert(not found.is_empty() and found.mode in Aim.MODES)
	var id := str(found.id)
	var ticket := int(found.ticket)
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	var next := Aim.find_ranked(restored,918)
	assert(int(next.ticket)==ticket and next.id==found.id and next.mode==found.mode)
	var session := Aim.prepare_ranked_session(restored,id,"PISTOL" if found.mode=="AWP" else "AWP",672)
	assert(session.mode==found.mode and int(session.ranked_ticket)==ticket)
	assert(Aim.decline_ranked(restored,ticket+1).is_empty())
	assert(Aim.decline_ranked(restored,ticket,"unrelated").is_empty())
	assert(Aim.take_ranked(restored,ticket))
	assert(not Aim.take_ranked(restored,ticket) and Aim.decline_ranked(restored,ticket).is_empty())
	assert(Aim.ranked_wait(restored)==0 and int(Aim.state(restored).elo)==110)
	var expired := c.duplicate(true)
	expired.calendar.minute=int(found.until)-1440
	assert(Aim.ranked_offer(expired).is_empty())
	assert(Aim.decline_ranked(expired,ticket).is_empty() and Aim.ranked_wait(expired)==0)
	expired.calendar.minute=19*60+24
	expired.aim_hub.ranked_offer.until=Aim._stamp(expired)
	var requeued := Aim.find_ranked(expired,65211)
	assert(int(requeued.ticket)>ticket and requeued.mode==found.mode)
	assert(Aim.decline_ranked(expired,ticket).is_empty())
	var npc_case := c.duplicate(true)
	var npc_drop := Aim.decline_ranked(npc_case,ticket,id)
	assert(int(npc_drop.delta)==-5 and Aim.ranked_wait(npc_case,id)==30)
	assert(int(npc_case.aim_hub.npc_delta[id])==105 and int(npc_case.aim_hub.elo)==110)
	assert(Aim.ranked_wait(npc_case)==0 and Aim.ranked_offer(npc_case).is_empty())
	assert(not Aim.ranked_pool(npc_case).any(func(p): return p.id==id))
	assert(Aim.decline_ranked(npc_case,ticket,id).is_empty())
	for modern in [true,false]:
		var edge := c.duplicate(true)
		edge.aim_hub.rating_version=Aim.RATING_VERSION if modern else 1
		edge.aim_hub.elo=3 if modern else 103
		assert(int(Aim.decline_ranked(edge,ticket).delta)==-3)
		assert(int(edge.aim_hub.elo)==(0 if modern else 100))
	var faceit := int(c.elo)
	assert(Aim.decline_ranked(c,ticket).delta==-5)
	assert(Aim.decline_ranked(c,ticket).is_empty() and s.elo==105 and s.peak==127)
	assert(s.history.is_empty() and s.played==0 and s.wins==0 and s.losses==0)
	assert(int(c.elo)==faceit and s.npc_delta[id]==110)
	assert(Aim.ranked_pool(c).any(func(p): return p.id==id))
	restored=JSON.parse_string(JSON.stringify(c))
	assert(Aim.decline_ranked(restored,ticket).is_empty())
	assert(Aim.ranked_wait(restored)==30 and Aim.find_ranked(restored,123).is_empty())
	assert(Aim.prepare_ranked_session(restored,id,"RIFLE",981).is_empty())
	restored.calendar.minute+=29
	assert(Aim.ranked_wait(restored)==1 and Aim.find_ranked(restored,123).is_empty())
	restored.calendar.minute+=1
	assert(Aim.ranked_wait(restored)==0 and restored.aim_hub.elo==105)
	restored.aim_hub.ranked_suspensions.you=2*1440+12
	restored.calendar.minute=1438
	assert(Aim.ranked_wait(restored)==14)
	restored.day=3
	restored.calendar.minute=12
	assert(Aim.ranked_wait(restored)==0)
	return true

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	if not run(): quit(1);return
	print("PASS AIM ranked offers, saved draw, explicit refusals, Elo floors and clock")
	quit()
