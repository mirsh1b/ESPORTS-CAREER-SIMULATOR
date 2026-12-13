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

static func run() -> bool:
	var c := fixture()
	var s := Aim.state(c)
	var pool := Aim.ranked_pool(c)
	assert(pool.size()>=2,"The static window needs two distinct arrivals")
	var by_mode := Aim.queue_snapshot(c)
	var total := 0
	for k in Aim.MODES: total+=by_mode[k].size()
	assert(pool.size()==total)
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
