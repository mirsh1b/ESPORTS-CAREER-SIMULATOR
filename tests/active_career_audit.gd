extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
# End-to-end career using the shipping calendar, planner, match settlement,
# club and save APIs. No synthetic results, injected offers or attribute boosts.
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Life = preload("res://scripts/living_world.gd")
const Clock = preload("res://scripts/career_calendar.gd")
const Live = preload("res://scripts/live_faceit.gd")
const Planner = preload("res://scripts/career_planner.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Generations = preload("res://scripts/npc_generations.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Save = preload("res://scripts/save_manager.gd")
var c: Dictionary = {}
var live = Live.new()
var own_removed := 0
var signed_count := 0
var trial_count := 0
var renewals := 0
var attempts := 0
var started := 0
var day_stats: Array = []
var rating_sum := 0.0
var rated := 0
var min_rating := INF
var max_rating := 0.0
var peak_elo := 0
var peak_ovr := 0.0
var max_drift := 0
var initial_ledger := 0
var save: Node
var file: FileAccess
var trace:=OS.get_environment("NR_PROFILE_MAX")=="1"
var profile: Dictionary={}
var day_started:=0
var rounds_before:=0

func _start_profile() -> void:
	if not trace: return
	profile={"trace_max":true,"aim_us":0,"aim_duels":0,"faceit_us":0,"dm_us":0,"personal_us":0,"world_us":0,"midnight_us":0,"calendar_us":0,"room_rounds":0}
	rounds_before=int(c.get("live_faceit",{}).get("completed_rounds",0))
	day_started=Time.get_ticks_usec()

func _finish_profile(elapsed: int) -> void:
	if not trace: return
	var total:=Time.get_ticks_usec()-day_started
	var growth:=0
	var form:=0
	for person in c["faceit_players"]:
		growth+=person.get("development",{}).get("history_v1",[]).size()
		form+=person.get("condition",{}).get("history",[]).size()
	var archive: Dictionary=c.get("profile_match_archive",{})
	var cold: Dictionary=archive.get("cold_match_archive_v1",{})
	profile.merge({"day":elapsed,"total_us":total,"growth_rows":growth,"form_rows":form,
		"hot_maps":archive.get("maps",{}).size(),"cold_maps":cold.get("index",{}).size(),
		"cold_pages":cold.get("pages",{}).size(),"population":c["faceit_players"].size(),
		"rounds":int(c.get("live_faceit",{}).get("completed_rounds",0))-rounds_before,
		"memory_bytes":OS.get_static_memory_usage()})
	print("CAREER_DAY_PROFILE ",JSON.stringify(profile))
	_start_profile()

func _initialize() -> void:
	call_deferred("_run")

func advance(minutes: int, occupied: bool, excluded: Array) -> void:
	var old_resets := int(c.get("faceit_season_clock",{}).get("resets",0))
	var begin:=Time.get_ticks_usec() if trace else 0
	Clock.advance(c,minutes,occupied,excluded,null,Callable(self,"_live_segment"),profile)
	if not profile.is_empty(): profile["calendar_us"]+=Time.get_ticks_usec()-begin
	if int(c.get("faceit_season_clock",{}).get("resets",0))>old_resets:
		own_removed+=int(c.get("faceit_season",{}).get("last_reset",0))

func _live_segment(start: int, minutes: int, excluded: Array) -> void:
	# Clock.advance already settled DM and appended its reservations.
	live.advance(c,start,minutes,excluded,null,null,profile)

func ledger() -> int:
	var total := 0
	var a := Accounts.state(c)
	for slot in a["own"]:
		total+=int(c["elo"]) if slot==a["active"] else int(a["own"][slot]["data"].get("elo",650))
	for p in c["faceit_players"]:
		if not bool(p.get("faceit_no_account",false)): total+=int(p["elo"])
	for alias in a["npc"].values(): total+=int(alias["elo"])
	return total-int(a["minted_elo"])+int(c.get("faceit_season_clock",{}).get("npc_removed",0))+Generations.ledger_adjustment(c)+own_removed-int(c.get("faceit_moderation",{}).get("total_refunded_elo",0))

func check_world() -> String:
	var ids := Life.index(c)
	if ids.size()!=World.POPULATION: return "NPC population changed"
	var assigned := {}
	var world := Life.ensure(c)
	for kind in ["clubs","mixes"]:
		for tag in world[kind]:
			var roster: Array=world[kind][tag]["roster"]
			if not (roster.size()>=5 and roster.size()<=7 if kind=="clubs" else roster.size()==5): return "Invalid roster size: "+str(tag)
			for id in roster:
				if not ids.has(id) or assigned.has(id): return "Duplicate/missing roster identity: "+str(id)
				assigned[id]=true
	for p in c["faceit_players"]:
		var life: Dictionary=p["career_life"]
		if int(p["elo"])<400 or p["history"].size()>20 or life.get("relations",{}).size()>12 or life.get("social_bonds",{}).size()>32: return "NPC bounds: "+str(p["id"])
		var d := Attributes.ensure(p)
		if not is_finite(Attributes.overall(d)): return "Nonfinite skill"
		for other in life.get("social_bonds",{}):
			if not ids.has(other): return "Retired NPC still occupying active bond"
			var row: Dictionary=life["social_bonds"][other]
			var reverse: Dictionary=ids[other]["career_life"].get("social_bonds",{}).get(p["id"],{})
			if row!=reverse: return "Asymmetric bond: "+str(p["id"])+"/"+str(other)
	if int(c["matches"])!=int(c["wins"])+int(c["losses"]): return "Match accounting mismatch"
	if int(c["elo"])<400 or not is_finite(Attributes.overall(Attributes.ensure(c))): return "Player bounds"
	return ""

func checkpoint(elapsed: int) -> void:
	var npcs: Array=c["faceit_players"]
	var distribution := Balance.snapshot(npcs)
	var high := 0
	var elite := 0
	var bonds := 0
	var friends := 0
	var former := 0
	for p in npcs:
		high+=int(float(p["skill"])>=90.0)
		elite+=int(int(p["elo"])>=4000)
		for row in p["career_life"].get("social_bonds",{}).values():
			bonds+=1
			friends+=int(row["status"]=="FRIEND")
			former+=int(row["status"]=="FORMER")
	var p := Pro.state(c)
	var gen := Generations.state(c)
	var row := Planner.snapshot(c)
	row.merge({"elapsed_days":elapsed,"peak_elo":peak_elo,"peak_ovr":peak_ovr,"mean_rating":rating_sum/maxf(1.0,rated),"rating_min":min_rating if rated>0 else 0.0,"rating_max":max_rating,"winrate":float(c["wins"])/maxf(1.0,float(c["matches"])),"club":str(p["contract"].get("tag","FREE AGENT")),"tier":str(p["contract"].get("tier","NONE")),"highest_tier":int(p["highest_tier"]),"official_wins":int(p["wins"]),"official_rating":float(p["rating_sum"])/maxf(1.0,float(p["matches"])),"cash":int(p["balance"]),"salary_earned":int(p["earned"]),"contracts":signed_count,"trials_started":trial_count,"renewals":renewals,"npc_mean_elo":distribution["mean_elo"],"npc_median_elo":distribution["median_elo"],"npc_max_elo":distribution["max_elo"],"npc_elo_bands":distribution["bands"],"npc_4000":elite,"npc_90_ovr":high,"npc_mean_ovr":distribution["mean_skill"],"npc_retired":gen["retired_count"],"npc_newcomers":gen["newcomers"],"npc_bonds":bonds/2.0,"npc_friendships":friends/2.0,"npc_former":former/2.0,"npc_transfers":int(Life.ensure(c)["transfers"]),"mail_count":Mail.state(c)["messages"].size(),"elo_ledger_drift":ledger()-initial_ledger,"max_ledger_drift":max_drift,"runtime_ms":Time.get_ticks_msec()-started,"memory_bytes":OS.get_static_memory_usage()})
	var stars: Array=[]
	for p0 in npcs:
		if Attributes.Nicknames.GENIUSES.has(str(p0["id"])):
			var d0 := Attributes.ensure(p0)
			stars.append({"id":p0["id"],"name":p0["name"],"age":d0["age"],"ovr":Attributes.overall(d0),"peak_ovr":d0["peak_ovr"],"elo":p0["elo"],"phase":Attributes.prospect_phase(p0,int(c["day"])),"training":d0["training_sessions"]})
	row["stars"]=stars
	var line:=JSON.stringify(row)
	print("CAREER CHECKPOINT ",line)
	file.store_line(line)
	file.flush()

func _opportunity() -> bool:
	var p := Pro.state(c)
	if int(c["day"])%7==0 and Pro.renew(c): renewals+=1
	# Pursue an upgrade or a first contract; never churn through equivalent clubs.
	for offer in Pro.offers(c).duplicate():
		var tier := Pro.TIERS.find(str(offer.get("tier","")))
		var current := Pro.TIERS.find(str(p["contract"].get("tier","")))
		if p["contract"].is_empty() or tier>current:
			if Pro.sign(c,str(offer["tag"])):
				signed_count+=1
				return true
	if p["trial"].is_empty():
		for invite in p["invitations"].duplicate():
			var team := Pro.team(str(invite["tag"]),c)
			if not p["contract"].is_empty() and Pro.TIERS.find(str(team.get("tier","")))<=Pro.TIERS.find(str(p["contract"].get("tier",""))): continue
			if Pro.start_trial(c,str(invite["tag"])):
				trial_count+=1
				break
	# The same energy/time gates and match API as the manual career screen.
	if not p["trial"].is_empty() and not bool(p["trial"].get("offer",false)) and Clock.begin(c,"TRIAL"):
		var stamp := Clock.stamp(c)
		advance(60,true,[])
		if Pro.play(c,true,100000+attempts,false):
			Clock.record(c,"TRIAL",stamp)
		attempts+=1
		return true
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var days := int(args[0]) if not args.is_empty() else 730
	var policy := str(args[1]) if args.size()>1 else "balanced"
	var output := "res://test-output/career-"+policy+"-"+str(days)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	file=FileAccess.open(output+".jsonl",FileAccess.WRITE)
	if file==null:
		push_error("Cannot create audit report")
		quit(1)
		return
	started=Time.get_ticks_msec()
	c=Data.fresh_career()
	c["player_name"]="CareerQA"
	World.ensure_world(c)
	Clock.state(c)
	Rules.sync_season(c)
	Accounts.sign_in(c,"main")
	# Fixture only: these audits measure active play, not purchases. Cover the
	# requested horizon without editing balances, RNG or the production gate.
	Planner.Contract.state(c)["dm_coach_until"]=Planner.DM.stamp(c)+days*1440
	if policy=="grinder":
		for weekday in range(1,8):
			Planner.set_plan(c,weekday,{"training":["AIM","GAME SENSE"] if weekday<=6 else [],"matches":3 if weekday<=6 else 0,"map":"AUTO"},true)
	initial_ledger=ledger()
	peak_elo=int(c["elo"])
	peak_ovr=Attributes.overall(Attributes.ensure(c))
	save=Save.new()
	save.set("save_path","user://career_audit_"+str(Time.get_ticks_usec())+".json")
	checkpoint(0)
	var first_day := int(c["day"])
	var last := first_day
	var steps := 0
	_start_profile()
	while int(c["day"])<first_day+days:
		var old_day := int(c["day"])
		var old_minute := int(Clock.state(c)["minute"])
		var old_matches := int(c["matches"])
		var acted := _opportunity()
		if not acted:
			await Planner.step(c,Callable(self,"advance"))
		if int(c["matches"])>old_matches:
			var rating := float(c["last_match"].get("player_rating",0.0))
			rating_sum+=rating
			rated+=1
			min_rating=minf(min_rating,rating)
			max_rating=maxf(max_rating,rating)
		peak_elo=maxi(peak_elo,int(c["elo"]))
		peak_ovr=maxf(peak_ovr,Attributes.overall(Attributes.ensure(c)))
		steps+=1
		if not acted and int(c["day"])==old_day and int(Clock.state(c)["minute"])==old_minute:
			push_error("Planner did not advance")
			quit(1)
			return
		if steps>days*100:
			push_error("Exceeded activity budget")
			quit(1)
			return
		if int(c["day"])!=last:
			last=int(c["day"])
			var elapsed := last-first_day
			max_drift=maxi(max_drift,absi(ledger()-initial_ledger))
			Report.day(elapsed,days,{"elo":c["elo"],"matches":c["matches"],"rated_maps":rated,"population":c["faceit_players"].size(),"elapsed_ms":Time.get_ticks_msec()-started,"max_ledger_drift":max_drift})
			var check_start:=Time.get_ticks_usec() if trace else 0
			if elapsed%7==0 or elapsed==days:
				checkpoint(elapsed)
				var error := check_world()
				if not error.is_empty():
					push_error(error)
					quit(1)
					return
				if trace: profile["verify_us"]=Time.get_ticks_usec()-check_start
			if elapsed%30==0 or elapsed==days:
				var save_start:=Time.get_ticks_usec() if trace else 0
				var before := Planner.snapshot(c)
				if not save.call("save_career",c):
					push_error("Career save failed")
					quit(1)
					return
				var load_start:=Time.get_ticks_usec() if trace else 0
				if trace: profile["save_us"]=load_start-save_start
				var restored: Dictionary=save.call("load_career")
				if restored.is_empty() or Planner.snapshot(restored)!=before:
					push_error("Save/reload snapshot mismatch")
					quit(1)
					return
				c=restored
				World.ensure_world(c)
				live = Live.new()
				live.reconcile_restored_rooms(c)
				print("CAREER SAVE VERIFIED day=",elapsed," size=",FileAccess.open(str(save.get("save_path")),FileAccess.READ).get_length())
				if trace: profile["reload_us"]=Time.get_ticks_usec()-load_start
			_finish_profile(elapsed)
		if steps%10==0: await process_frame
	print("CAREER COMPLETE days=",days," policy=",policy," player maps=",rated," elapsed_ms=",Time.get_ticks_msec()-started," max_ledger_drift=",max_drift)
	file.close()
	save.free()
	quit(0)
