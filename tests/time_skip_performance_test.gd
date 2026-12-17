extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const DM = preload("res://scripts/cybershoke.gd")
const MorningSkipSpeed = preload("res://scripts/morning_skip_speed.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const MatchPerf = preload("res://scripts/match_performance.gd")
const TrainingPlan = preload("res://scripts/npc_training_plan.gd")
const RankedModel = preload("res://scripts/ranked_match_model.gd")
const ClubMarket = preload("res://scripts/club_market.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_morning_speed()
	_test_morning_clock_frames()
	print("PASS: morning clock interpolation, midnight, stalls and catch-up")
	_test_exact_hot_paths()
	await _test_ranked_queue_gate()
	await _test_same_tick_cleanup()
	await _test_offer_across_tick()
	_test_deathmatch_gate()
	print("PASS: next-morning speed and NPC eligibility equivalence")
	quit()


func _test_morning_speed() -> void:
	assert(MorningSkipSpeed.SPEEDS==[1.0,3.0,MorningSkipSpeed.MAXIMUM],"Next-morning options must be ×1/×3/×MAX")
	var x1 := MorningSkipSpeed.wait_seconds(1.0,1.0,0)
	var x3 := MorningSkipSpeed.wait_seconds(3.0,1.0,0)
	assert(x1>0.0 and is_equal_approx(x3,x1/3.0),"×1/×3 must change only the pacing delay")
	assert(MorningSkipSpeed.caption(MorningSkipSpeed.MAXIMUM)=="×MAX")
	for scale in [0.05,1.0,10.0]:
		assert(MorningSkipSpeed.wait_seconds(MorningSkipSpeed.MAXIMUM,scale,0)==0.0)
		assert(MorningSkipSpeed.wait_seconds(MorningSkipSpeed.MAXIMUM,scale,100000)==0.0)
	assert(is_equal_approx(MorningSkipSpeed.wait_seconds(2.0,1.0,0),x1),"Removed ×2 must fall back safely")
	assert(is_equal_approx(MorningSkipSpeed.wait_seconds(3.0,1.0,100000),0.0),"Completed simulation work must not receive an extra wait")
	# Presentation advances only toward settled minutes, across midnight too.
	var a := MorningSkipSpeed.display_step(1438.0,1453,1.0/60.0,1.0)
	var b := MorningSkipSpeed.display_step(1438.0,1453,1.0/60.0,3.0)
	assert(a>1438.0 and b>a and b<=1453.0)
	var fastest := MorningSkipSpeed.display_step(1438.0,1453,1.0/60.0,MorningSkipSpeed.MAXIMUM)
	assert(fastest>b and fastest<=1453.0)
	assert(MorningSkipSpeed.display_step(1438.0,1453,0.0,1.0)==1438.0)
	assert(MorningSkipSpeed.display_step(1438.0,1453,2.0,3.0)==1453.0)
	assert(MorningSkipSpeed.display_step(1453.0,1453,1.0,1.0)==1453.0)


func _test_morning_clock_frames() -> void:
	# One burst crossing midnight must expose every intermediate minute,
	# even if the frame that delivered it took longer than usual.
	for fps: int in [30,60,120]:
		for speed in MorningSkipSpeed.SPEEDS:
			var motion := MorningSkipSpeed.new()
			var shown := 1438.0
			for frame in range(2*fps):
				var delta := 0.2 if frame==0 else 1.0/fps
				var next := motion.frame_step(shown,1453,delta,speed)
				assert(next>=shown and next<=1453.0 and floori(next)-floori(shown)<=1)
				shown=next
			assert(shown==1453.0)

	# Five three-minute commits that take 750 ms should pace the next
	# window over 45 frames at 60 Hz. The duplicate slice callback is inert.
	var clock := MorningSkipSpeed.new()
	for i in range(6):
		clock.observe(402+i*3,i*150000)
	clock.observe(417,760000)
	var shown := 402.0
	for frame in range(45):
		shown=clock.frame_step(shown,417,1.0/60.0,MorningSkipSpeed.MAXIMUM)
		assert(is_equal_approx(shown,402.0+(frame+1)/3.0))
	assert(clock.frame_step(shown,417,0.2,1.0)<=417.0)
	assert(clock.frame_step(459.9,477,0.2,MorningSkipSpeed.MAXIMUM)==460.9)
	# When 08:00 commits, use the frames left before the page refresh.
	var final_stamp := 471.0
	for minute in range(472,481):
		final_stamp=clock.frame_step(final_stamp,480,1.0/120.0,MorningSkipSpeed.MAXIMUM,true)
		assert(final_stamp==float(minute))
	# A slow renderer must never build up minutes for the entire night.
	for i in range(1,21):
		var committed := 417+15*i
		shown=clock.frame_step(shown,committed,1.0/30.0,MorningSkipSpeed.MAXIMUM)
		assert(shown<=committed and committed-shown<=2*MorningSkipSpeed.DISPLAY_WINDOW)


func _test_exact_hot_paths() -> void:
	# Test order, duplicates and owner expansion, including malformed legacy rooms.
	var c := {"live_faceit":{"active":[null,{"lobby":{"ours":[{"id":"npc_alt_0123_1"},{}],"theirs":[{"id":"npc_0123"},{"id":"npc_0001"}]}},{"lobby":{"ours":[{"id":"npc_0002"}],"theirs":[{"id":"npc_alt_0001_2"}]}}]}}
	assert(World.live_ids(c)==["npc_alt_0123_1","npc_0123","npc_0123","npc_0001","npc_0002","npc_alt_0001_2"])
	for attributes in [{},{"utility":0.0,"communication":100.0,"aim":63.4},{"utility":100.0,"communication":100.0,"aim":100.0}]:
		var quality := RankedModel.support_quality(attributes)
		for role in ["SUPPORT","RIFLER"]:
			for utility in [0,1,3]:
				for chemistry in [0.8,1.0,1.2]:
					var expected: float = (0.65+0.60*quality)*(1.35 if role=="SUPPORT" and utility>0 else 1.0)*chemistry
					assert(RankedModel.assist_weight_from_quality(quality,utility,role,chemistry)==expected)
	var club := {"cash":100,"sponsor":0,"operations":0,"wages":0,"income":0,"ledger":[]}
	ClubMarket._post_club(club,"sponsor",50,2)
	ClubMarket._post_club(club,"operations",-20,2)
	ClubMarket._post_club(club,"wages",-30,2)
	ClubMarket._post_club(club,"wages",0,2)
	assert(club["cash"]==100 and club["income"]==50 and club["sponsor"]==50 and club["operations"]==20 and club["wages"]==30)
	assert(club["ledger"]==[{"day":2,"category":"wages","amount":-30},{"day":2,"category":"operations","amount":-20},{"day":2,"category":"sponsor","amount":50}])


func _test_ranked_queue_gate() -> void:
	var base: Dictionary = Data.fresh_career()
	World.ensure_world(base)
	var expected_career: Dictionary = base.duplicate(true)
	var actual_career: Dictionary = base.duplicate(true)
	var day := 1
	var minute := 19*60
	var busy_ids: Array = ["npc_0000"]
	var excluded: Array = ["npc_0001"]
	var busy := {}
	for raw in busy_ids+excluded+Queue.reserved(expected_career):
		busy[Accounts.owner_id(str(raw))] = true
	var expected: Array[String] = []
	for person in expected_career.get("faceit_players",[]):
		var id := str(person.get("id",""))
		if id.is_empty() or busy.has(id):
			continue
		if Moderation.banned(expected_career,id,day) or not Activity.can_play(expected_career,person,day,minute):
			continue
		if Activity.wants_ranked(person,day,minute):
			expected.append(id)
	expected.sort()
	var profile := {"population_checks":0,"intent_checks":0,"availability_checks":0}
	var serial_career: Dictionary = base.duplicate(true)
	Queue.refresh(serial_career,day,minute,busy_ids,excluded)
	await Queue.refresh(actual_career,day,minute,busy_ids,excluded,self,profile)
	assert(Queue.state(actual_career)==Queue.state(serial_career),"Cooperative and synchronous arrival ticks must publish the same queue")
	assert(int(profile.get("queue_snapshot_copies",0))==2,"New cooperative ticks still protect the published queue")
	var actual: Array = Queue.entries_of(actual_career).keys()
	actual.sort()
	assert(actual==expected,"Intent-first queue gate must preserve the exact FACEIT candidate set")
	assert(int(profile.get("availability_checks",0))<int(profile.get("population_checks",0)),"Queue gate must avoid expensive availability checks for non-intending NPCs")


func _test_same_tick_cleanup() -> void:
	var minute := 19*60+5
	var now := Queue.stamp(1,minute)
	var base: Dictionary = {}
	var queue := Queue.state(base)
	queue["tick"] = floori(float(now)/Queue.STEP)
	queue["human"] = {"phase":"OFFER","ids":["npc_0001"]}
	queue["entries"] = {
		"npc_0000":{"since":now-2,"until":now+10},
		"npc_0001":{"since":now-2,"until":now+10},
		"npc_0002":{"since":now-2,"until":now},
		"npc_0003":"invalid",
		"npc_0004":{"since":now-1,"until":now+8},
		"npc_0005":{"since":now-1,"until":now+8}
	}
	var serial: Dictionary = base.duplicate(true)
	var smooth: Dictionary = base.duplicate(true)
	var profile := {"queue_snapshot_copies":0}
	Queue.refresh(serial,1,minute,["npc_0004"],["npc_0000"])
	await Queue.refresh(smooth,1,minute,["npc_0004"],["npc_0000"],self,profile)
	assert(Queue.state(serial)==Queue.state(smooth),"Same-tick cleanup must preserve entries, cooldowns and counters")
	assert(int(profile["queue_snapshot_copies"])==0,"Non-yielding cleanup must not copy the full queue")
	var entries := Queue.entries_of(smooth)
	assert(entries.size()==2 and entries.has("npc_0001") and entries.has("npc_0005"),"Preserve pending offers and valid idle entries; remove exclusions and expired rows")
	assert(int(Queue.state(smooth)["withdrawn"])==2 and int(Queue.state(smooth)["cooldown"]["npc_0002"])==now+Queue.STEP)


func _test_deathmatch_gate() -> void:
	var base: Dictionary = Data.fresh_career()
	World.ensure_world(base)
	var day := 1
	var minute := 19*60
	var bucket := floori(float((day-1)*1440+minute)/15.0)
	var expected_career: Dictionary = base.duplicate(true)
	var actual_career: Dictionary = base.duplicate(true)
	var expected_busy: Dictionary = Activity.faceit_busy_index(expected_career)
	var actual_busy: Dictionary = Activity.faceit_busy_index(actual_career)
	var profile := {"intent_checks":0,"availability_checks":0}
	var expected_players: Array = expected_career.get("faceit_players",[])
	var actual_players: Array = actual_career.get("faceit_players",[])
	for i in range(mini(expected_players.size(),actual_players.size())):
		var expected := _legacy_dm_wants(expected_career,expected_players[i],day,minute,bucket,expected_busy)
		var actual := DM.wants(actual_career,actual_players[i],day,minute,bucket,actual_busy,profile)
		assert(actual==expected,"Intent-first DM gate changed NPC decision for %s" % str(actual_players[i].get("id","")))
	assert(int(profile.get("availability_checks",0))<actual_players.size(),"DM gate must avoid expensive availability checks for NPCs without a warm-up intent")


	_test_dm_refresh_values(base.get("faceit_players",[]))


# Compare the one-slice normalized data path against every legacy read.
func _test_dm_refresh_values(players: Array) -> void:
	var fixtures: Array = [{"id":"you","skill":42.0,"elo":650},{"id":"npc_0000","skill":40.0,"elo":1500},{"id":"npc_900130","skill":90.0,"elo":650}]
	for i in range(0,players.size(),37):
		fixtures.append(players[i])
	for i in range(fixtures.size()):
		var slow: Dictionary = fixtures[i].duplicate(true)
		var fast: Dictionary = slow.duplicate(true)
		var old_row := {"id":slow["id"],"weapon":DM.WEAPONS[i%DM.WEAPONS.size()],"style":DM.STYLES[i%DM.STYLES.size()],"elo":650}
		var new_row := old_row.duplicate(true)
		_legacy_refresh_power(slow,old_row)
		DM._refresh_power(fast,new_row)
		assert(old_row==new_row and slow==fast,"DM snapshot changed player data or combat values for %s"%slow["id"])
		# A subsequent slice must read the new fatigue/attributes, not a stale cache.
		for p in [slow,fast]:
			p["condition"]["fatigue"] = 71.0
			p["development"]["attributes"]["aim"] = 53.0
		_legacy_refresh_power(slow,old_row)
		DM._refresh_power(fast,new_row)
		assert(old_row==new_row and slow==fast,"DM must refresh every slice after a real change")


func _legacy_refresh_power(p: Dictionary,r: Dictionary) -> void:
	var mechanics := DM.mechanical_strength(p,str(r["weapon"]),str(r["style"]))
	r["power"] = DM._effective_power(p,str(r["weapon"]),mechanics)
	r["mechanics"] = mechanics
	r["club"] = TrainingPlan.club(p) if str(r["id"])!="you" else ""
	r["hs_rate"] = DM.headshot_rate(p,str(r["weapon"]),str(r["style"]))
	r["consistency"] = DM.consistency(p)
	r["tempo"] = DM.tempo(p,str(r["weapon"]))
	r["playing_style"] = MatchPerf.playing_style(Attributes.ensure(p),str(p.get("preferred_role","RIFLER")))
	r["specialist"] = DM.specialist_bonus(p)>0.0
	r["elo"] = int(p.get("elo",r["elo"]))
	r["slot"] = int(p.get("population_slot",-1))
	if str(r["id"])!="you":
		r["pro"] = Activity.category(p) in Activity.PRO_KINDS


func _legacy_dm_wants(c: Dictionary,p: Dictionary,day: int,minute: int,bucket: int,busy_index: Variant) -> bool:
	if bucket<int(p.get("dm_rest_until",-1)) or DM.NPC_DM_LIMIT-DM.npc_minutes(p,day)<15 or not DM.dm_available(c,p,day,minute,busy_index):
		return false
	var category := Activity.category(p)
	if DM.camp_target(c,p,day,minute)>=0 and Activity.routine_status(c,p,day,minute) in ["ONLINE","FACEIT LIMIT REACHED","WEEKLY FACEIT LIMIT"]:
		return true
	if not DM.daily_dm_intent(p,day,category):
		return false
	var baseline := int({"T1":35,"T2":40,"T3":44,"GRINDER":46,"TALENT":48,"STUDENT":30,"CASUAL":25,"STREAMER":37,"VETERAN":20,"SEMI_PRO":40}.get(category,28))
	var affinity := DM._personal_choice(p,"dm-affinity-v3",41)-20
	if DM.specialist_bonus(p)>0.0:
		affinity += 25
	var hour := float(minute)/60.0
	var evening := exp(-pow((hour-19.5)/5.0,2.0))
	var daytime := exp(-pow((hour-13.0)/6.0,2.0))
	var chance := float(baseline+affinity)*(0.52+0.54*daytime+0.68*evening)
	if category not in Activity.PRO_KINDS:
		var window := Activity.schedule(p,day)
		var duration := posmod(window.y-window.x,1440)
		var preferred := posmod(window.x+roundi(float(duration)*(0.16+0.80*float(DM._personal_choice(p,"dm-preferred-time/%d"%day,101))/100.0)),1440)
		var distance := absf(float(posmod(minute-preferred+720,1440)-720))
		chance *= 0.38+1.35*exp(-pow(distance/145.0,2.0))
	if Activity.chronotype(p)=="NIGHT" and (hour>=23.0 or hour<6.0):
		chance *= 1.30
	chance *= lerpf(1.0,0.43,float(DM.npc_minutes(p,day))/DM.NPC_DM_LIMIT)
	chance *= Activity.daily_mode_interest(p,day,"DM")*DM.TrainingPlan.motivation(p,day)*DM.Habits.interest(DM.npc_habit(p,day))
	if Activity.count(p,day)>0:
		chance *= 1.12
	return DM._personal_choice(p,"dm-arrival/%d"%bucket,100)<clampi(roundi(chance),2,90)

func _test_offer_across_tick() -> void:
	var minute := 19*60
	var c := {"faceit_players":[{"id":"npc_0001"}]}
	var state := Queue.state(c)
	state["tick"]=floori(float(minute)/Queue.STEP)-1
	state["entries"]={"npc_0001":{"since":minute-5,"until":minute+20}}
	state["human"]={"phase":"OFFER","ids":["npc_0001"]}
	var serial := c.duplicate(true)
	Queue.refresh(serial,1,minute)
	await Queue.refresh(c,1,minute,[],[],self)
	assert(Queue.state(c)==Queue.state(serial))
	assert(Queue.queued(c,"npc_0001"),"A pending offer must survive a new arrival tick")
	Queue.consume(c,{"ours":[{"id":"npc_0001"}],"theirs":[]})
	assert(not Queue.queued(c,"npc_0001"))
