extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Save = preload("res://scripts/save_manager.gd")
const SkinMarket = preload("res://scripts/skin_market.gd")
const Activity = preload("res://scripts/npc_activity.gd")

func _initialize() -> void:
	var save := Save.new()
	var slot_two := save.slot_path(2)
	var slot_three := save.slot_path(3)
	var source_path := ""
	var career: Dictionary = {}
	if FileAccess.file_exists(slot_three):
		save.save_path = slot_three
		save.active_slot = 3
		source_path = slot_three
		career = save.load_career()
	elif FileAccess.file_exists(slot_two):
		save.save_path = slot_two
		save.active_slot = 2
		source_path = slot_two
		career = save.load_career()
	if not source_path.is_empty() and career.is_empty():
		push_error("The supplied career save could not be loaded.")
		save.free()
		quit(1)
		return
	if career.is_empty():
		career = Data.fresh_career()
	World.ensure_world(career)
	var day := int(career.get("day",1))
	SkinMarket.bootstrap(career,day)
	_verify_probability_policy(day)

	var calendar := Calendar.state(career)
	calendar["minute"] = 480
	var events: Array = Aim.daily_events(career)
	var rookie: Dictionary = {}
	for event in events:
		if event is Dictionary and str(event.get("id","")).ends_with("-evening-0"):
			rookie = event
			break
	assert(not rookie.is_empty(),"The $10 rookie cup was not created.")
	assert(int(rookie.get("capacity",0))==16,"The rookie cup must keep its 16-player capacity.")
	assert(Aim.prize_pool(rookie)==10,"The rookie cup prize pool changed unexpectedly.")
	assert(Aim.entry_fee(rookie)==0,"The $10 rookie cup must remain free to enter.")
	assert(str(rookie.get("eligibility_band",""))=="ROOKIE")
	assert(int(rookie.get("rookie_filter_version",0))==Aim.ROOKIE_FILTER_VERSION,"The saved rookie filter was not migrated.")

	var day_pros := 0
	var day_media := 0
	var poor_worker_pool := 0
	for profile in career.get("faceit_players",[]):
		if not profile is Dictionary:
			continue
		var chance := Aim.rookie_cup_special_chance(career,profile)
		if is_equal_approx(chance,Aim.ROOKIE_PRO_CHANCE):
			day_pros += 1
		elif is_equal_approx(chance,Aim.ROOKIE_MEDIA_CHANCE):
			day_media += 1
		var wallet := Aim._cup_wallet(career,str(profile.get("id","")))
		if Aim.rookie_cup_worker_multiplier(career,profile,wallet)>1.0:
			poor_worker_pool += 1
	assert(poor_worker_pool>0,"No low-income ordinary workers were identified for the rookie bonus.")

	var open_stamp := int(rookie.get("open",0))
	var close_stamp := int(rookie.get("close",0))
	calendar["minute"] = posmod(open_stamp,1440)
	Aim._update_registration(career,rookie,open_stamp)
	var arrivals: Array = []
	var seen_times: Dictionary = {}
	for raw_stamp in rookie.get("slots",[]):
		var stamp := int(raw_stamp)
		if stamp>=open_stamp and stamp<close_stamp and not seen_times.has(stamp):
			seen_times[stamp] = true
			arrivals.append(stamp)
	arrivals.sort()
	for stamp in arrivals:
		calendar["minute"] = posmod(int(stamp),1440)
		Aim._update_registration(career,rookie,int(stamp))
	calendar["minute"] = posmod(close_stamp,1440)
	Aim._update_registration(career,rookie,close_stamp)

	var deadline := int(rookie.get("deadline_stamp",0))
	assert(deadline==close_stamp+120,"The check-in window is still two hours.")
	assert(rookie["status"]=="STARTED" and bool(rookie["bracket"]["clocked"]))
	var tick:=close_stamp
	var completed:=0
	while rookie["status"]=="STARTED":
		var live: Dictionary=rookie["bracket"]
		var due:=int(live.get("next_round_at",0))
		assert(due>tick and due<=tick+Calendar.AIM_MAX_MINUTES)
		assert(due<=close_stamp+(Aim.rounds_for(int(live["capacity"]))+2)*Calendar.AIM_MAX_MINUTES)
		var stage:=int(live["stage"])
		career["day"]=(due-1)/1440+1
		calendar["minute"]=(due-1)%1440
		Aim._update_registration(career,rookie,due-1)
		assert(not live.get("npc_prizes_paid",false) and int(live["stage"])==stage)
		career["day"]=due/1440+1
		calendar["minute"]=due%1440
		Aim._update_registration(career,rookie,due)
		tick=due
	assert(rookie["status"]=="FINISHED")
	for result in rookie["bracket"]["results"]:
		if result.get("bye",false) or result.get("forfeit",false): continue
		for played in result.get("maps",[result]):
			assert(played["end_stamp"]-played["start_stamp"]==Calendar.aim_duration(played["rounds"].size()))
			completed+=1
	assert(completed>0)
	var ledger: Dictionary=career["aim_hub"]["npc_stats"].duplicate(true)
	Aim._update_registration(career,rookie,tick+30)
	assert(career["aim_hub"]["npc_stats"]==ledger)
	var bracket: Dictionary = rookie.get("bracket",{})
	assert(str(bracket.get("status",""))=="FINISHED")
	assert(not str(bracket.get("champion","")).is_empty())
	assert(bool(bracket.get("npc_prizes_paid",false)),"The tournament prize settlement did not complete.")
	assert(int(bracket.get("first_prize",0))+int(bracket.get("second_prize",0))==10)
	assert(rookie.get("roster",[]).size()>=2,"The rookie cup did not attract enough participants.")

	var unique_ids: Dictionary = {}
	var pro_entrants := 0
	var media_entrants := 0
	var poor_worker_entrants := 0
	for raw_id in rookie.get("roster",[]):
		var id := str(raw_id)
		assert(not id.is_empty() and not unique_ids.has(id),"Duplicate/empty rookie cup entrant: "+id)
		unique_ids[id] = true
		if id=="you":
			assert(Aim.novice_cup_eligible(career,career),"The player bypassed the strict rookie eligibility gate.")
			continue
		var profile := World.profile(career,id)
		assert(not profile.is_empty(),"A registered NPC has no world profile: "+id)
		var chance := Aim.rookie_cup_special_chance(career,profile)
		if chance>0.0:
			var roll := float(Activity.life_roll(profile,day,"cup-choice/"+str(rookie.get("id","")),10000))/10000.0
			assert(roll<chance,"A pro/media NPC entered without passing the rare probability roll: "+id)
			if is_equal_approx(chance,Aim.ROOKIE_MEDIA_CHANCE):
				media_entrants += 1
			else:
				pro_entrants += 1
		else:
			assert(Aim.novice_cup_eligible(career,profile),"A non-rookie grinder entered the $10 cup: "+id)
			if Aim.rookie_cup_worker_multiplier(career,profile,Aim._cup_wallet(career,id))>1.0:
				poor_worker_entrants += 1

	print("ROOKIE CUP DAY PASS | day=%d | entrants=%d | pro/semi=%d | streamers/artists=%d | poor workers=%d/%d | champion=%s | prize_pool=$10" % [day,rookie.get("roster",[]).size(),pro_entrants,media_entrants,poor_worker_entrants,poor_worker_pool,str(bracket.get("champion",""))])
	if not source_path.is_empty():
		save.save_path = slot_three
		save.active_slot = 3
		assert(save.save_career(career),"The isolated tournament save could not be written to slot 3.")
		print("ROOKIE CUP TEST SAVE | "+slot_three)
	save.free()
	quit(0)


func _verify_probability_policy(day: int) -> void:
	var policy_c: Dictionary = {
		"day":day,
		"club_market":{"clubs":{}},
		"living_world":{"clubs":{}},
		"skin_market":{"npc":{}}
	}
	var open_stamp := (day-1)*1440+900
	var rookie_reg: Dictionary = {
		"id":"%d-evening-0"%day,
		"day":day,
		"eligibility_band":"ROOKIE",
		"capacity":16,
		"entry_fee":0,
		"first_prize":8,
		"second_prize":2,
		"open":open_stamp,
		"close":open_stamp+120,
		"deadline_stamp":open_stamp+240,
		"mode":"RIFLE",
		"roster":[],
		"interest_version":0
	}
	for tier in range(3):
		var id := "tier_%d"%tier
		var tag := "TEST_TIER_%d"%tier
		policy_c["club_market"]["clubs"][tag] = {"tier":tier,"roster":[{"id":id,"daily":250}]}
		var pro: Dictionary = {"id":id,"elo":1500,"matches":20,"career_life":{"club":tag}}
		assert(is_equal_approx(Aim.rookie_cup_special_chance(policy_c,pro),Aim.ROOKIE_PRO_CHANCE))
		assert(is_equal_approx(Aim.cup_willingness(policy_c,pro,rookie_reg,day,open_stamp,true),Aim.ROOKIE_PRO_CHANCE))
	var semi: Dictionary = {"id":"semi_test","elo":1100,"matches":20,"career_life":{"club":"","mix":"TEST_MIX"}}
	var free_agent_pro: Dictionary = {"id":"pro_free_test","elo":3000,"matches":37,"npc_category":"PRO","career_life":{"club":"","mix":""}}
	var streamer: Dictionary = {"id":"streamer_test","npc_category":"STREAMER","streamer_pack":true}
	var artist: Dictionary = {"id":"artist_test","npc_category":"FACEIT","npc_occupation":"PERFORMER"}
	var grinder: Dictionary = {"id":"grinder_test","elo":2500,"matches":900,"npc_category":"FACEIT","career_life":{"club":""}}
	assert(is_equal_approx(Aim.rookie_cup_special_chance(policy_c,semi),Aim.ROOKIE_PRO_CHANCE))
	assert(is_equal_approx(Aim.cup_willingness(policy_c,semi,rookie_reg,day,open_stamp,true),Aim.ROOKIE_PRO_CHANCE))
	assert(is_equal_approx(Aim.rookie_cup_special_chance(policy_c,free_agent_pro),Aim.ROOKIE_PRO_CHANCE))
	assert(is_equal_approx(Aim.cup_willingness(policy_c,free_agent_pro,rookie_reg,day,open_stamp,true),Aim.ROOKIE_PRO_CHANCE))
	assert(is_equal_approx(Aim.rookie_cup_special_chance(policy_c,streamer),Aim.ROOKIE_MEDIA_CHANCE))
	assert(is_equal_approx(Aim.cup_willingness(policy_c,streamer,rookie_reg,day,open_stamp,true),Aim.ROOKIE_MEDIA_CHANCE))
	assert(is_equal_approx(Aim.rookie_cup_special_chance(policy_c,artist),Aim.ROOKIE_MEDIA_CHANCE))
	assert(is_equal_approx(Aim.cup_willingness(policy_c,artist,rookie_reg,day,open_stamp,true),Aim.ROOKIE_MEDIA_CHANCE))
	assert(Aim.rookie_cup_special_chance(policy_c,grinder)==0.0)
	assert(Aim.cup_willingness(policy_c,grinder,rookie_reg,day,open_stamp,true)==0.0)

	var worker: Dictionary = {
		"id":"poor_worker_test",
		"elo":650,
		"matches":20,
		"npc_category":"FACEIT",
		"development":{"age":25},
		"generation_v2":{"version":2,"kind":"ORDINARY","seed":"worker-seed","direction":"CASUAL"},
		"career_life":{"club":"","mix":""}
	}
	var wallet: Dictionary = {"balance":0,"recent_salary":0,"style":"SAVER"}
	policy_c["skin_market"]["npc"][str(worker["id"])] = wallet
	assert(Aim.activity_group(policy_c,worker)=="FREE")
	assert(Aim.rookie_cup_worker_multiplier(policy_c,worker,wallet)==Aim.ROOKIE_WORKER_MULTIPLIER)
	var open_reg: Dictionary = rookie_reg.duplicate(true)
	open_reg["eligibility_band"]="OPEN"
	var normal := Aim.cup_willingness(policy_c,worker,open_reg,day,open_stamp,true)
	var boosted := Aim.cup_willingness(policy_c,worker,rookie_reg,day,open_stamp,true)
	assert(normal>0.0)
	assert(is_equal_approx(boosted,clampf(normal*Aim.ROOKIE_WORKER_MULTIPLIER,0.0,0.92)),"Poor workers must receive exactly a 1.5x willingness multiplier.")
	wallet["balance"]=Aim.ROOKIE_WORKER_CASH_LIMIT+1
	assert(Aim.rookie_cup_worker_multiplier(policy_c,worker,wallet)==1.0)
	wallet["balance"]=0
	wallet["recent_salary"]=700
	assert(Aim.rookie_cup_worker_multiplier(policy_c,worker,wallet)==1.0)
	print("ROOKIE CUP POLICY PASS | pro/semi=0.2% | streamer/artist=0.05% | low-income worker=1.5x | established grinder=excluded")
