extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const AimSkin = preload("res://scripts/aim_hub_ui.gd")
const Attr = preload("res://scripts/player_attributes.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Save = preload("res://scripts/save_manager.gd")
const Pro = preload("res://scripts/career_contract_data.gd")
const Parity = preload("res://tests/aim_duel_parity_test.gd")
const Interest = preload("res://tests/aim_interest_test.gd")
const MonthlyTest = preload("res://tests/aim_monthly_test.gd")
const Review = preload("res://tests/aim_duel_review_test.gd")

func _initialize() -> void:
	Review.verify()
	MonthlyTest.verify()
	Interest.verify()
	assert(AimSkin._localized({"ui_language":"ru"}, "Duels", "Дуэли") == "Дуэли")
	assert(AimSkin._localized({"ui_language":"en"}, "Duels", "Дуэли") == "Duels")
	var c := Data.fresh_career()
	World.ensure_world(c)
	# Actual club affiliation changes activity immediately; high Elo alone
	# never turns a free agent into a professional.
	var grinder := {"id":"activity_probe","elo":2500,"matches":900,"career_life":{"club":""},"condition":{"fatigue":0.0}}
	var probe := {"day":1,"club_market":{"clubs":{"TEST":{"tier":2,"roster":[{"id":"activity_probe","daily":300}]}}},"living_world":{}}
	var free_ranked := Aim.activity_weight(probe,grinder)
	var free_cup := Aim.activity_weight(probe,grinder,true)
	assert(Aim.activity_group(probe,grinder)=="GRINDER")
	var rookie_candidate := {"id":"rookie_candidate","elo":700,"matches":35,"career_life":{"club":""}}
	var semi_pro_candidate := {"id":"semi_pro_candidate","elo":2100,"matches":800,"career_life":{"club":"","mix":"TEST_MIX"}}
	var contracted_candidate := {"id":"contracted_candidate","elo":1200,"matches":100,"career_life":{"club":"TEST"}}
	var pro_free_candidate := {"id":"pro_free_candidate","elo":3000,"matches":37,"npc_category":"PRO","career_life":{"club":"","mix":""}}
	assert(Aim.novice_cup_eligible(probe,rookie_candidate))
	assert(not Aim.novice_cup_eligible(probe,semi_pro_candidate))
	assert(not Aim.novice_cup_eligible(probe,contracted_candidate))
	assert(Aim.rookie_cup_special_chance(probe,semi_pro_candidate)==Aim.ROOKIE_PRO_CHANCE)
	assert(Aim.rookie_cup_special_chance(probe,contracted_candidate)==Aim.ROOKIE_PRO_CHANCE)
	assert(Aim.rookie_cup_special_chance(probe,pro_free_candidate)==Aim.ROOKIE_PRO_CHANCE)
	var streamer_candidate := {"id":"streamer_candidate","npc_category":"STREAMER","streamer_pack":true}
	var artist_candidate := {"id":"artist_candidate","npc_category":"FACEIT","npc_occupation":"PERFORMER"}
	assert(Aim.rookie_cup_special_chance(probe,streamer_candidate)==Aim.ROOKIE_MEDIA_CHANCE)
	assert(Aim.rookie_cup_special_chance(probe,artist_candidate)==Aim.ROOKIE_MEDIA_CHANCE)
	assert(Aim.rookie_cup_special_chance(probe,grinder)==0.0)
	var poor_worker := {"id":"poor_worker","elo":650,"matches":20,"npc_category":"FACEIT","development":{"age":25},"generation_v2":{"version":2,"kind":"ORDINARY","seed":"worker-seed","direction":"CASUAL"},"career_life":{"club":"","mix":""}}
	var poor_wallet := {"balance":0,"recent_salary":0}
	assert(Aim.activity_group(probe,poor_worker)=="FREE")
	assert(Aim.rookie_cup_worker_multiplier(probe,poor_worker,poor_wallet)==Aim.ROOKIE_WORKER_MULTIPLIER)
	poor_wallet["balance"]=Aim.ROOKIE_WORKER_CASH_LIMIT+1
	assert(Aim.rookie_cup_worker_multiplier(probe,poor_worker,poor_wallet)==1.0)
	var contracted_player := {"player_name":"ROOKIE","elo":700,"matches":10,"pro_career":{"contract":{"tag":"TEAM","status":"ACTIVE"}}}
	assert(not Aim.novice_cup_eligible(probe,contracted_player))
	probe["faceit_players"]=[semi_pro_candidate,contracted_candidate,pro_free_candidate]
	var saved_rookie_event := {"id":"3-evening-0","day":1,"status":"OPEN","roster":["semi_pro_candidate","contracted_candidate","pro_free_candidate","you"],"queue":["semi_pro_candidate","contracted_candidate","pro_free_candidate"],"slots":[10,20,30],"queue_ready":true,"attempted":{"semi_pro_candidate":true}}
	var expected_rookie_roster: Array=[]
	for id in saved_rookie_event["roster"]:
		if id=="you":
			if Aim.novice_cup_eligible(probe,probe): expected_rookie_roster.append(id)
		else:
			var profile := World.profile(probe,str(id))
			if not profile.is_empty() and Aim._rookie_cup_npc_allowed(probe,profile,saved_rookie_event): expected_rookie_roster.append(id)
	Aim._migrate_rookie_registration(probe,saved_rookie_event)
	assert(saved_rookie_event["eligibility_band"]=="ROOKIE")
	assert(saved_rookie_event["rookie_filter_version"]==Aim.ROOKIE_FILTER_VERSION)
	assert(saved_rookie_event["roster"]==expected_rookie_roster and saved_rookie_event["queue"].is_empty())
	assert(not saved_rookie_event["queue_ready"] and saved_rookie_event["attempted"].is_empty())
	var pro_career := probe.duplicate(true)
	pro_career["career_life"]={"club":"TEST"}
	var pro_player_event := {"id":"4-evening-0","status":"OPEN","roster":["you"],"queue":[],"slots":[],"queue_ready":true}
	Aim._migrate_rookie_registration(pro_career,pro_player_event)
	assert(pro_player_event["roster"].is_empty(),"A professional player must not enter the $10 newcomer cup.")
	grinder["career_life"]["club"] = "TEST"
	assert(Aim.activity_group(probe,grinder)=="T1")
	assert(Aim.activity_weight(probe,grinder)>free_ranked*0.025 and Aim.activity_weight(probe,grinder)<free_ranked*0.08)
	assert(Aim.activity_weight(probe,grinder,true)>free_cup*0.003 and Aim.activity_weight(probe,grinder,true)<free_cup*0.015)
	probe["club_market"]["clubs"]["TEST"]["tier"] = 0
	assert(Aim.activity_group(probe,grinder)=="T3")
	assert(Aim.activity_weight(probe,grinder)>free_ranked*0.05)
	grinder["career_life"]["club"] = ""
	assert(is_equal_approx(Aim.activity_weight(probe,grinder,true),free_cup))
	# Compare repeated weighted cup draws with equal-sized pro and grinder groups.
	var population := []
	for i in range(40):
		population.append({"id":"g%d"%i,"elo":2500,"matches":900,"career_life":{"club":""}})
		population.append({"id":"p%d"%i,"elo":2500,"matches":900,"career_life":{"club":"TEST"}})
	probe["club_market"]["clubs"]["TEST"]["tier"] = 2
	probe["faceit_players"] = population
	var rng := RandomNumberGenerator.new()
	rng.seed = 19231
	var pro_entries := 0
	for week in range(50):
		var picked := Aim._cup_candidates(probe,rng,8)
		assert(picked.size()==8)
		for id in picked:
			pro_entries += int(str(id).begins_with("p"))
	assert(pro_entries>0 and pro_entries<30,"Tier 1 should be rare but present")
	_check_cancelled_duel()
	# Live arrival windows may contain fewer than seven opponents.
	# Exercise the actual queue rather than creating unavailable NPCs.
	var old_minute := int(Calendar.state(c)["minute"])
	var ids: Array=[]
	for minute in range(960,1380,5):
		Calendar.state(c)["minute"]=minute
		var pool := Aim.queue_pool(c,"RIFLE")
		assert(pool==Review.old_pool(c,"RIFLE"))
		var found := Aim.opponents(c,7,42)
		assert(found.size()==mini(7,pool.size()))
		var seen := {}
		for id in found:
			assert(not seen.has(id) and pool.any(func(row): return row["id"]==id))
			seen[id]=true
		assert(Aim.opponents(c,0,42).is_empty() and Aim.opponents(c,-1,42).is_empty())
		assert(Aim.opponents(c,7,42,"INVALID").is_empty())
		if found.size()>=5:
			ids=found
			break
	assert(ids.size()>=5,"No populated real AIM queue during evening")
	var strong := c.duplicate(true)
	var weak := c.duplicate(true)
	for key in Attr.MECHANICS:
		Attr.ensure(strong)["attributes"][key] = 90.0
		Attr.ensure(weak)["attributes"][key] = 10.0
	for mode in Aim.MODES:
		assert(Aim.power(strong,mode)>Aim.power(weak,mode))
		var wins := 0
		for i in range(100):
			var result := Aim.simulate(strong,weak,mode,i)
			assert(maxi(result["our_score"],result["enemy_score"])==13)
			assert(result["rounds"].size()==int(result["our_score"])+int(result["enemy_score"]))
			wins += int(result["won"])
		assert(wins>90)
	var elo := int(c["elo"])
	for i in range(5):
		assert(not Aim.ranked(c,str(ids[i]),"RIFLE",i).is_empty())
	Calendar.state(c)["minute"]=old_minute
	assert(int(c["elo"])==elo and int(c["matches"])==0)
	Aim.state(c)["elo"] = 1000
	# New careers use the fixed evening schedule. Retain the former full
	# and paid brackets as explicit legacy-save fixtures below.
	_check_evening_layout()
	_install_legacy_day(c,1)
	var events := Aim.daily_events(c)
	assert(events.size()==2)
	assert(int(events[0]["max_elo"])==1250 and int(events[1]["max_elo"])==0)
	var reg: Dictionary = events[0]
	var evening: Dictionary = events[1]
	var id := str(reg["id"])
	var evening_id := str(evening["id"])
	var capacity := int(reg["capacity"])
	assert(reg["status"]=="OPEN" and reg["roster"].size()<capacity)
	assert(evening["status"]=="PENDING" and int(evening["first_prize"])>int(reg["first_prize"]))
	assert(Aim.enter_cup(c,str(reg["mode"]),50,id))
	assert(reg["roster"].has("you") and not Aim.enter_cup(c,str(reg["mode"]),51,id))
	assert(Aim.leave_cup(c,id) and not reg["roster"].has("you"))
	assert(Aim.enter_cup(c,str(reg["mode"]),50,id))
	var projected := Aim.preview_bracket(reg)
	assert(projected["roster"].size()==capacity)
	var own_slot: int = projected["roster"].find("you")
	assert(own_slot>=0 and not projected["projected"].has("you"))
	var preview := AimSkin.cup_pairs(projected)
	assert(preview.size()==Aim.rounds_for(capacity) and preview[0].size()==(capacity>>1))
	var save := Save.new()
	save.save_path = "user://aim_test_%d.json" % Time.get_ticks_usec()
	assert(save.save_career(c))
	var restored := save.load_career()
	assert(Aim.sync_cups(restored,id)["roster"]==reg["roster"])
	c = restored
	Calendar.state(c)["minute"] = 720
	reg = Aim.sync_cups(c,id)
	assert(Aim.state(c)["cup"]["status"]=="ACTIVE")
	assert(Aim.state(c)["cup"]["roster"].size()==capacity)
	assert(Aim.state(c)["cup"]["roster"].find("you")==own_slot,"Confirmed draw position changed")
	assert(not Aim.next_opponent(Aim.state(c)["cup"]).is_empty())
	while Aim.state(c)["cup"]["status"]=="ACTIVE":
		assert(not Aim.cup_match(c).is_empty())
	var cup: Dictionary = Aim.state(c)["cup"]
	assert(cup["results"].size()==capacity-1 and cup.has("champion"))
	assert(reg["status"]=="FINISHED" and Aim.entry_reason(c,id)=="COMPLETED")
	var stages := AimSkin.cup_pairs(cup)
	assert(stages.size()==Aim.rounds_for(capacity))
	for stage in range(stages.size()):
		assert(stages[stage].size()==(capacity>>(stage+1)))
		for match_row in stages[stage]:
			assert(not str(match_row["winner"]).is_empty())
	var balance := int(Pro.state(c)["balance"])
	Calendar.state(c)["minute"] = 840
	evening = Aim.sync_cups(c,evening_id)
	assert(Aim.enter_cup(c,str(evening["mode"]),60,evening_id))
	Calendar.state(c)["minute"] = 1140
	Aim.sync_cups(c,evening_id)
	assert(Aim.state(c)["cup"]["status"]=="ACTIVE")
	Calendar.state(c)["minute"] = 1380
	Aim.expire(c)
	assert(Aim.state(c)["cup"]["status"]=="EXPIRED")
	assert(int(Pro.state(c)["balance"])==balance)
	c["day"] = 2
	Calendar.state(c)["minute"] = 719
	_install_legacy_day(c,2)
	var third: Dictionary = Aim.daily_events(c)[0]
	assert(third["roster"].size()==int(third["capacity"]) and Aim.entry_reason(c,str(third["id"]))=="FULL")
	assert(not Aim.enter_cup(c,str(third["mode"]),70,str(third["id"])))
	Calendar.state(c)["minute"] = 720
	Aim.daily_events(c)
	assert(third["status"]=="FINISHED" and third["bracket"]["results"].size()==int(third["capacity"])-1)
	var npc_champion := str(third["bracket"]["champion"])
	var prize_before := int(Aim.state(c)["npc_stats"][npc_champion]["cup_prize"])
	assert(prize_before>=Aim.prize_for(third,true))
	Aim._award_npc_cup(c,third["bracket"])
	assert(int(Aim.state(c)["npc_stats"][npc_champion]["cup_prize"])==prize_before)
	assert(int(Pro.state(c)["balance"])==balance)
	# Full sixteen-player bracket, no duplicate entrants and all fifteen matches.
	var large: Dictionary = Aim.daily_events(c)[1]
	assert(int(large["capacity"])==16)
	# The evening cup now charges a real entry fee. Exercise both cancellation
	# and a fully funded bracket; do not make broke NPCs register for free.
	var fee := Aim.entry_fee(large)
	assert(fee==100 and large["queue"].size()==16)
	var entrants: Array=large["queue"].duplicate()
	# Mirror normal career startup: the market owns the real NPC wallets.
	load("res://scripts/skin_market.gd").bootstrap(c)
	var cancelled_probe := c.duplicate(true)
	var cancelled: Dictionary=Aim.daily_events(cancelled_probe)[1]
	for index in range(entrants.size()):
		var wallet := Aim._cup_wallet(cancelled_probe,str(entrants[index]))
		wallet["balance"]=fee if index<15 else fee-1
	Calendar.state(cancelled_probe)["minute"]=1140
	Aim.daily_events(cancelled_probe)
	assert(cancelled["status"]=="CANCELLED" and cancelled["bracket"].is_empty())
	assert(cancelled.get("entry_paid",{}).is_empty(),"Cancelled cup must refund every fee")
	for index in range(entrants.size()):
		assert(int(Aim._cup_wallet(cancelled_probe,str(entrants[index]))["balance"])==(fee if index<15 else fee-1))
	var funded_before := {}
	for entrant in entrants:
		var wallet := Aim._cup_wallet(c,str(entrant))
		wallet["balance"]=fee
		funded_before[entrant]=int(wallet.get("prizes",0))
	Calendar.state(c)["minute"] = 1140
	Aim.daily_events(c)
	assert(large["status"]=="FINISHED" and large["bracket"]["results"].size()==15)
	assert(large.get("entry_paid",{}).size()==16)
	var distributed := 0
	for entrant in entrants:
		var wallet := Aim._cup_wallet(c,str(entrant))
		var award := int(wallet.get("prizes",0))-int(funded_before[entrant])
		assert(int(large["entry_paid"][entrant])==fee and int(wallet["balance"])==award)
		distributed+=award
	assert(distributed==Aim.prize_for(large,true)+Aim.prize_for(large,false)+200)
	assert(int(Pro.state(c)["balance"])==balance)
	print("PASS: paid cup entry, refund, sixteen paid entrants and exact prize ledger")
	assert(large["bracket"]["roster"].size()==16)
	_assert_bo3(large["bracket"]["results"].back())
	var unique := {}
	for contestant in large["bracket"]["roster"]:
		assert(not unique.has(contestant))
		unique[contestant] = true
	for size in [4,8,16]:
		var bracket := AimSkin.cup_pairs({"capacity":size,"roster":[],"results":[]})
		assert(bracket.size()==Aim.rounds_for(size) and bracket[0].size()==(size>>1))
	# Player final with the human in slot B: map-by-map state, no early payout,
	# and a save/load between the first and second map.
	var final_probe := c.duplicate(true)
	var final_state := Aim.state(final_probe)
	var enemy := str(ids[0])
	final_state["cup"] = {"status":"ACTIVE","capacity":4,"mode":"RIFLE","stage":1,"remaining":[enemy,"you"],"roster":[enemy,"you"],"results":[],"deadline":99,"seed":9123,"first_prize":80,"second_prize":20}
	var before_prize := int(Pro.state(final_probe)["balance"])
	var before_maps := int(final_state["played"])
	var first_map := Aim.cup_match(final_probe)
	assert(first_map["a"]=="you" and first_map["b"]==enemy and first_map["best_of"]==3)
	assert(final_state["cup"]["status"]=="ACTIVE" and final_state["cup"]["results"].is_empty())
	assert(int(Pro.state(final_probe)["balance"])==before_prize)
	assert(Aim.final_series(final_state["cup"])["maps"].size()==1)
	assert(save.save_career(final_probe))
	final_probe = save.load_career()
	final_state = Aim.state(final_probe)
	assert(Aim.final_series(final_state["cup"])["maps"].size()==1)
	while final_state["cup"]["status"]=="ACTIVE":
		assert(not Aim.cup_match(final_probe).is_empty())
	var final_result: Dictionary = final_state["cup"]["results"].back()
	_assert_bo3(final_result)
	assert(int(final_state["played"])-before_maps==final_result["maps"].size())
	assert(int(Pro.state(final_probe)["balance"])==before_prize+(80 if final_result["winner"]=="you" else 20))
	assert(Aim.cup_match(final_probe).is_empty())
	var own_matches := int(Aim.state(c)["played"])
	var own_elo := int(Aim.state(c)["elo"])
	var before_energy := int(Calendar.state(c)["energy"])
	c["day"]=17
	Calendar.state(c)["minute"]=19*60+24
	var ready:=Aim._ordinary_pool(c,Aim.state(c),17,19*60+24,[])
	var completed := Aim.advance_npc_duels(c,17)
	assert(completed>0 and completed==floori(float(ready.size())/2.0))
	assert(Aim.advance_npc_duels(c,17)==0)
	var later := 19*60+27
	Calendar.state(c)["minute"]=later
	var second_wave := Aim.advance_npc_duels(c,17,[],later)
	assert(second_wave>=0 and int(Aim.state(c)["npc_duel_day_count"])==completed+second_wave)
	assert(Aim.advance_npc_duels(c,17,[],later)==0)
	assert(int(Aim.state(c)["played"])==own_matches and int(Aim.state(c)["elo"])==own_elo)
	assert(int(c["elo"])==elo and int(Calendar.state(c)["energy"])==before_energy)
	var latest: Dictionary = Aim.state(c)["npc_history"][0]
	assert(latest["a"]!=latest["b"] and latest["a"]!="you" and latest["b"]!="you")
	assert(Aim.state(c)["npc_stats"][latest["a"]]["played"]>=1)
	assert(Aim.state(c)["npc_stats"][latest["b"]]["played"]>=1)
	# Integration: a crossed three-minute poll is dispatched exactly once.
	c["day"] = 18
	Calendar.state(c)["minute"] = 19*60+23
	Calendar.advance(c,1,true)
	assert(int(Aim.state(c)["npc_last_day"])==18 and int(Aim.state(c)["npc_duel_stamp"])==17*1440+19*60+24)
	var history_count: int = Aim.state(c)["npc_history"].size()
	Calendar.advance(c,1,true)
	assert(Aim.state(c)["npc_history"].size()==history_count)
	Calendar.state(c)["minute"] = 480
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))
	save.free()
	for i in range(6):
		assert(Calendar.begin(c,"AIM_DUEL"))
	assert(not Calendar.begin(c,"AIM_DUEL"))
	assert(int(Calendar.state(c)["energy"])==52)
	for i in range(5):
		assert(Calendar.begin(c,"AIM_DUEL",true))
	assert(not Calendar.begin(c,"AIM_DUEL",true))
	assert(int(Calendar.state(c)["energy"])==12)
	print("PASS: stat weighting, 300 duels, independent Elo, eight-player bracket and calendar limits.")
	quit(int(Parity.run()!=0))

func _check_cancelled_duel() -> void:
	var probe := Data.fresh_career()
	assert(Calendar.begin(probe,"AIM_DUEL"))
	Calendar.state(probe)["minute"]=int(Calendar.state(probe)["minute"])+15
	assert(Calendar.begin(probe,"AIM_DUEL"))
	assert(Calendar.recent_count(probe,"AIM")==2)
	assert(Calendar.cancel_aim_start(probe))
	assert(Calendar.recent_count(probe,"AIM")==1)
	assert(int(Calendar.state(probe)["aim"])==1)
	assert(int(Calendar.state(probe)["energy"])==100-Calendar.AIM_ENERGY)
	assert(not Calendar.cancel_aim_start(probe),"Cancelled or older start refunded twice")
	print("PASS: failed AIM start refunds energy and rolling activity quota exactly once")

func _assert_bo3(result: Dictionary) -> void:
	assert(result["best_of"]==3)
	var maps: Array = result["maps"]
	assert(maps.size() in [2,3])
	var wins := [0,0]
	for played in maps:
		assert(maxi(wins[0],wins[1])<2,"Map played after series was decided")
		assert(maxi(int(played["our_score"]),int(played["enemy_score"]))==13)
		assert(played["rounds"].size()==int(played["our_score"])+int(played["enemy_score"]))
		wins[0 if played["won"] else 1] += 1
	assert(maxi(wins[0],wins[1])==2 and mini(wins[0],wins[1])<=1)
	assert(result["score"]=="%d:%d"%wins)
	assert(result["winner"]==(result["a"] if wins[0]==2 else result["b"]))

func _legacy_registration(c: Dictionary, day: int, index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = day*7919+3659+index*1723
	var capacity: int = int([4,8,8][posmod(day,3)] if index==0 else [8,16,16][posmod(day,3)])
	var first := int([40,60,80][posmod(day,3)]) if index==0 else int([160,240,500][posmod(day,3)])
	var second := 250 if first>=500 else roundi(float(first)*0.25)
	var day_start := (day-1)*1440
	var opens := day_start+(480 if index==0 else 840)
	var closes := day_start+(720 if index==0 else 1140)
	var max_elo := int([1350,1250,0][posmod(day,3)]) if index==0 else 0
	var queue := Aim._cup_candidates(c,rng,capacity,[],first,max_elo,index==1)
	var slots: Array = []
	# A varying signup rush can fill the bracket well before the cutoff.
	var span := rng.randi_range(90,closes-opens-1)
	for i in range(queue.size()):
		slots.append(opens+mini(closes-opens-1,floori(float(i)*span/maxi(1,capacity-1))))
	return {"id":"%d-%d"%[day,index],"day":day,"week":floori(float(day-1)/7.0),"capacity":capacity,"max_elo":max_elo,"first_prize":first,"second_prize":second,"open":opens,"close":closes,"deadline_stamp":day_start+(1020 if index==0 else 1380),"seed":rng.randi(),"mode":Aim.MODES[(day+index-1)%Aim.MODES.size()],"status":"PENDING","roster":[],"queue":queue,"slots":slots,"bracket":{}}

func _install_legacy_day(c: Dictionary,day: int) -> void:
	var s := Aim.state(c)
	s["daily_cup_day"]=day
	s["daily_cups"]=[_legacy_registration(c,day,0),_legacy_registration(c,day,1)]
	s["registration"]={}

# Pure schedule/draw assertions; no matches are simulated by this helper.
func _check_evening_layout() -> void:
	var probe := {}
	var events := Aim.daily_events(probe)
	assert(events.size()==3)
	for i in range(3):
		var reg: Dictionary=events[i]
		var capacity: int=[16,32,64][i]
		assert(int(reg["capacity"])==capacity)
		assert(Aim.prize_pool(reg)==[10,50,200][i])
		assert(int(reg["close"])==[1020,1140,1260][i])
		assert(int(reg["deadline_stamp"])-int(reg["close"])==120)
		var order := Aim.draw_order(capacity)
		assert(order.size()==capacity and order[0]==0 and order[1]==capacity>>1)
		var seen := {}
		for slot in order:
			assert(not seen.has(slot) and slot>=0 and slot<capacity)
			seen[slot]=true
		reg["roster"]=["you","npc_fixture"]
		var draw := Aim.draw_slots(reg)
		assert(draw[0]=="you" and draw[capacity>>1]=="npc_fixture")
		assert(draw.count("")==capacity-2)
		var cup := {"format_version":Aim.EVENING_VERSION,"capacity":capacity,"remaining":draw,"roster":draw,"stage":0,"seed":1,"deadline":9,"mode":"RIFLE","results":[],"status":"ACTIVE"}
		assert(Aim._valid_active_cup(cup))
		assert(Aim.next_opponent(cup).is_empty())
		assert(Aim._record_bye(cup,"you","",0)=="you")
		assert(cup["results"][0]["rounds"].is_empty() and cup["results"][0]["bye"])
		var stages := AimSkin.cup_pairs(cup)
		assert(stages.size()==[4,5,6][i] and stages[0].size()==capacity>>1)
		assert(stages[0][0]["winner"]=="you")
	print("PASS: fixed evening funds, capacities, stable distributed draw, no fake maps for byes")
