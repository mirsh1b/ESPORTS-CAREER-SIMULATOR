extends RefCounted

const Calendar = preload("res://scripts/career_calendar.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Dynamic = preload("res://scripts/dynamic_career.gd")
const Progress = preload("res://scripts/career_progress.gd")
const World = preload("res://scripts/faceit_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const SharedQueue = preload("res://scripts/shared_faceit_queue.gd")
const Simulator = preload("res://scripts/match_simulator.gd")
const Roles = preload("res://scripts/role_system.gd")
const AmateurCircuit = preload("res://scripts/amateur_circuit.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Contract = preload("res://scripts/career_contract_data.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Coach = preload("res://scripts/dm_career.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const MAX_DAYS := 3650
const MAX_DM_MINUTES := 90
const FOCUSES := ["AIM","UTILITY","GAME SENSE","MOVEMENT","CLUTCH","TEAM PLAY"]

# The shop owns the entitlement, including legacy BASIC licences. A server
# subscription is not a coach. Merely viewing a calendar never starts a term.
static func coach_tier(c: Dictionary) -> int:
	var wallet: Variant=c.get("pro_career")
	if not wallet is Dictionary or not wallet.has("dm_coach_until"): return 0
	return Coach.tier(wallet,DM.stamp(c))

static func has_coach(c: Dictionary) -> bool:
	return coach_tier(c)>0

static func coach_until(c: Dictionary) -> int:
	var wallet: Variant=c.get("pro_career")
	return Coach.expires_at(wallet) if wallet is Dictionary else 0

static func coach_minutes(c: Dictionary) -> int:
	return maxi(0,coach_until(c)-DM.stamp(c)) if has_coach(c) else 0

# Only idle time, queue polls and sleep are interruptible. Already committed
# practice, duels and matches must finish and settle exactly once.
static func _wait(c: Dictionary,advance: Callable,minutes: int,excluded: Array=[]) -> void:
	var duration := mini(minutes,coach_minutes(c))
	if duration>0: await advance.call(duration,false,excluded)

# Resolve at execution time so consecutive sessions use updated attributes.
static func automatic_focus(c: Dictionary) -> String:
	var data: Dictionary=Attributes.ensure(c)
	var values: Dictionary=data["attributes"]
	var role: String=str(c.get("preferred_role","RIFLER"))
	var role_keys: Array=Attributes.ROLE_KEYS.get(role,[])
	var best: String="AIM"
	var best_score: float=-1.0
	for focus in FOCUSES:
		var keys: Array=Attributes.FOCUS[focus]
		var score: float=0.0
		for key in keys:
			var current: float=float(values.get(key,34.0))
			var ceiling: float=minf(Attributes.attribute_limit(data,key),Attributes.age_ceiling(data))
			var room: float=maxf(0.0,ceiling-current)
			score+=room*(1.25 if key in role_keys else 1.0)
		score/=float(keys.size())
		if score>best_score:
			best_score=score
			best=focus
	return best

static func default_plan(weekday: int) -> Dictionary:
	return {"training": [FOCUSES[weekday % 4]] if weekday < 5 else [], "matches": 1 if weekday < 5 else 0, "map": "AUTO","dm_minutes":0,"dm_weapon":"AK-47","dm_style":"BALANCED","aim_duels":0,"aim_mode":"RIFLE"}

# Serialization/UI guard only: at most one requested activity per minute in a day.
# Actual play is governed by elapsed time, energy, fatigue and commitments.
const MAX_PLANNED_MATCHES := 1440

static func clean_plan(value: Variant) -> Dictionary:
	var p: Dictionary = value if value is Dictionary else {}
	var training: Array = []
	if p.get("training") is Array:
		for focus in p["training"]:
			if (focus in FOCUSES or focus=="AUTO") and training.size() < Calendar.MAX_TRAINING:
				training.append(str(focus))
	var count = p.get("matches",0)
	var map_name := str(p.get("map","AUTO"))
	var weapon := str(p.get("dm_weapon","AK-47"))
	if weapon not in DM.WEAPONS: weapon="AK-47"
	var style := str(p.get("dm_style","BALANCED"))
	if style not in DM.styles(weapon): style="BALANCED"
	var mode := str(p.get("aim_mode","RIFLE"))
	return {"training":training,"matches":bounded_count(count,MAX_PLANNED_MATCHES),"map":map_name if map_name in Attributes.MAPS or map_name=="AUTO" else "AUTO","dm_minutes":bounded_count(p.get("dm_minutes",0),MAX_DM_MINUTES)/DM.STEP*DM.STEP,"dm_weapon":weapon,"dm_style":style,"aim_duels":bounded_count(p.get("aim_duels",0),Calendar.MAX_AIM),"aim_mode":mode if mode in Aim.MODES else "RIFLE"}

static func bounded_count(value: Variant,maximum: int) -> int:
	return int(clampf(float(value),0.0,float(maximum))) if (value is int or value is float) and is_finite(float(value)) else 0

static func dm_today(c: Dictionary) -> int:
	# A daily target must include completed sessions outside the 20-entry
	# history. Use the same settled ledger as the DM progress page.
	var s := DM.state(c)
	var days: Variant=s.get("progress_days")
	if days is Dictionary:
		var daily: Variant=days.get(str(int(c["day"])),days.get(int(c["day"])))
		if daily is Dictionary and daily.has("minutes"):
			return maxi(0,int(daily["minutes"]))
	var minutes := 0
	for session in s["history"]:
		if session is Dictionary and int(session.get("day",0))==int(c["day"]):
			minutes += int(session.get("minutes",0))
	return minutes

# Use actual server admission, energy expenditure, training and calendar
# settlement. There is no separate fast-forward score generator.
static func _dm_session(c: Dictionary,p: Dictionary,advance: Callable,reserve: int,stop_requested: Callable=Callable()) -> String:
	if _stopping(c,stop_requested): return "STOPPED"
	var minutes_left := int(p["dm_minutes"])-dm_today(c)
	if minutes_left<DM.STEP: return ""
	if not DM.reason(c).is_empty(): return ""
	var minute := int(Calendar.state(c)["minute"])
	if minute+DM.STEP>Calendar.NIGHT or (reserve>0 and minute+DM.STEP>=Calendar.booking_minute(c)): return ""
	DM.sync(c,DM.stamp(c))
	var server := -1
	for index in range(DM.MAPS.size()):
		if DM.can_join(c,index):
			server = index
			break
	if server<0:
		DM.queue(c,0)
		await _wait(c,advance,DM.STEP)
		DM.cancel_queue(c)
		return "WAIT"
	if not DM.join(c,server,str(p["dm_weapon"]),str(p["dm_style"])): return ""
	var played := 0
	while played+DM.STEP<=minutes_left and DM.reason(c).is_empty():
		if _stopping(c,stop_requested): break
		var at := int(Calendar.state(c)["minute"])
		if at+DM.STEP>Calendar.NIGHT or (reserve>0 and at+DM.STEP>=Calendar.booking_minute(c)): break
		if int(Calendar.state(c)["energy"])<=reserve*Calendar.MATCH_ENERGY: break
		if reserve>0 and float(Form.ensure(c)["fatigue"])+0.8+12.0*float(maxi(0,reserve-1))>=Calendar.FATIGUE_LIMIT: break
		if not DM.train_step(c): break
		await advance.call(DM.STEP,true,[])
		played += DM.STEP
	DM.finish(c)
	return "DEATHMATCH" if played>0 else ""

static func _aim_session(c: Dictionary,_p: Dictionary,advance: Callable,reserve: int) -> String:
	if not has_coach(c): return "STOPPED"
	if Aim.ranked_wait(c)>0: return ""
	if not Calendar.reason(c,"AIM_DUEL").is_empty(): return ""
	var clock := Calendar.state(c)
	if int(clock["energy"])<Calendar.AIM_ENERGY+reserve*Calendar.MATCH_ENERGY: return ""
	if reserve>0 and float(Form.ensure(c)["fatigue"])+10.0+12.0*float(maxi(0,reserve-1))>=Calendar.FATIGUE_LIMIT: return ""
	var seed_value := randi()
	# A saved schedule does not get to select a ranked discipline.
	var offer := Aim.find_ranked(c,seed_value)
	if offer.is_empty():
		await _wait(c,advance,mini(3,Calendar.NIGHT-int(clock["minute"])))
		return "WAIT"
	if not Calendar.begin(c,"AIM_DUEL"): return ""
	var start := Calendar.stamp(c)
	var result := Aim.ranked(c,str(offer.id),str(offer.mode),seed_value)
	if result.is_empty():
		# Undo the rolling activity record too; refunding only the visible
		# counter leaves a phantom duel counted against the daily quota.
		if not Calendar.cancel_aim_start(c):
			push_warning("Planner AIM reservation could not be rolled back")
		await _wait(c,advance,3)
		return "WAIT"
	var person := World.profile(c,str(result["b"]))
	Activity.reserve_aim(person,int(c["day"]),int(clock["minute"]),Calendar.AIM_MINUTES)
	await advance.call(Calendar.AIM_MINUTES,true,[str(result["b"])])
	Calendar.record(c,"AIM_DUEL",start,"%s %d:%d"%[result["mode"],result["our_score"],result["enemy_score"]])
	return "AIM_DUEL"

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("career_planner",{}) if c.get("career_planner",{}) is Dictionary else {}
	if not s.get("week") is Array or s["week"].size()!=7:
		var week: Array = []
		for i in range(7):
			week.append(default_plan(i))
		s["week"] = week
	if not s.get("dates") is Dictionary:
		s["dates"] = {}
	if not s.get("last_run") is Dictionary:
		s["last_run"] = {}
	c["career_planner"] = s
	return s

static func plan(c: Dictionary, day: int) -> Dictionary:
	var s := state(c)
	var key := str(maxi(1,day))
	return clean_plan(s["dates"].get(key,s["week"][Calendar.Dates.weekday(maxi(1,day))]))

static func set_plan(c: Dictionary, day: int, value: Dictionary, weekly: bool) -> void:
	if not has_coach(c): return
	var s := state(c)
	if weekly:
		s["week"][Calendar.Dates.weekday(maxi(1,day))] = clean_plan(value)
		s["dates"].erase(str(day))
	elif day >= int(c.get("day",1)):
		s["dates"][str(day)] = clean_plan(value)

# Construct a date override without editing the weekly template, FACEIT,
# AIM or training. Rest means no scheduled DM; never start an activity here.
static func with_coach_dm(base: Dictionary,drill: Dictionary,minutes: int) -> Dictionary:
	var updated := clean_plan(base)
	updated["dm_minutes"]=minutes
	if minutes>0:
		updated["dm_weapon"]=drill["weapon"]
		updated["dm_style"]=drill["style"]
	return clean_plan(updated)

static func clear_date(c: Dictionary, day: int) -> void:
	if not has_coach(c): return
	state(c)["dates"].erase(str(day))

static func prune(c: Dictionary) -> void:
	if not has_coach(c): return
	var dates: Dictionary = state(c)["dates"]
	for key in dates.keys():
		if str(key).is_valid_int() and int(key) < int(c.get("day",1)):
			dates.erase(key)

static func _faceit_today(c: Dictionary) -> int:
	var count := 0
	for entry in Calendar.state(c)["history"]:
		if entry is Dictionary and int(entry.get("day",0)) == int(c["day"]) and entry.get("activity","")=="FACEIT":
			count += 1
	return count

static func _rest(c: Dictionary, advance: Callable) -> void:
	if not has_coach(c): return
	var start := Calendar.stamp(c)
	await advance.call(Calendar.REST_MINUTES,true,[])
	Calendar.complete_rest(c)
	Dynamic.activity(c,"REST")
	Calendar.record(c,"REST",start)

# Advance one bounded activity or wait. All mutations run on the main thread.
# The same calendar, match engine, settlement and training paths are used manually.
static func _contract_observe(c: Dictionary,reason: String) -> void:
	var service: Dictionary=c.get("darknet_service",{}).get("active",{})
	if service.is_empty() or Accounts.active_id(c)!=str(service.get("slot","")) or int(service.get("ready_day",0))>0: return
	var history=load("res://scripts/darknet_work_history.gd")
	history.observe(service,"you",(int(c.get("day",1))-1)*1440+int(Calendar.state(c)["minute"]),reason,"planner")

static func _stopping(c: Dictionary,stop_requested: Callable) -> bool:
	return not has_coach(c) or (stop_requested.is_valid() and bool(stop_requested.call()))

static func step(c: Dictionary, advance: Callable, stop_requested: Callable=Callable(), sleep_advance: Callable=Callable()) -> String:
	if _stopping(c,stop_requested): return "STOPPED"
	var service: Dictionary = c.get("darknet_service",{}).get("active",{})
	if not service.is_empty() and (str(service.get("kind",""))!="BOOST" or int(service.get("target",0))<=int(service.get("start",0)) or int(c.get("day",1))>int(service.get("deadline",0)) or Calendar.Moderation.banned(c,"you") or str(c.get("pro_career",{}).get("contract",{}).get("tier",""))=="T1"):
		var jobs = load("res://scripts/darknet_service.gd")
		jobs.close(c,false)
	var s := Calendar.state(c)
	var day := int(c["day"])
	var minute := int(s["minute"])
	if minute < Calendar.MORNING or minute >= Calendar.NIGHT:
		var start := Calendar.stamp(c)
		var slept := mini(Calendar.minutes_to_morning(c),coach_minutes(c))
		var start_minute := int(s["minute"])
		if sleep_advance.is_valid():
			await sleep_advance.call(slept,true,[])
		else:
			await advance.call(slept,true,[])
		# Credit only elapsed sleep when cancelled, not a full night's recovery.
		var elapsed := clampi((int(c["day"])-day)*1440+int(Calendar.state(c)["minute"])-start_minute,0,slept)
		if elapsed>0:
			Calendar.complete_sleep(c,elapsed)
			Dynamic.activity(c,"SLEEP")
			Calendar.record(c,"SLEEP",start)
		prune(c)
		return "SLEEP" if elapsed>0 else "STOPPED"
	var p := plan(c,day)
	var training_index := int(s["training"])
	var faceit_count := _faceit_today(c)
	var kind := ""
	if training_index < p["training"].size() and Attributes.remaining_practice(c) > 0.00001:
		kind = "TRAINING"
	elif faceit_count < int(p["matches"]) and Accounts.signed_in(c):
		kind = "FACEIT"
	var reserve := (Cups.player_reserve(c,day)+AmateurCircuit.player_reserve(c,day)+Calendar.Battle.reserve(c,day)) if minute < Calendar.booking_minute(c) else 0
	var rest_fits:=reserve==0 or minute+Calendar.REST_MINUTES<Calendar.booking_minute(c)
	if kind!="TRAINING":
		var dm_pending := dm_today(c)+DM.STEP<=int(p["dm_minutes"])
		var aim_pending := int(s["aim"])<int(p["aim_duels"])
		if dm_pending and int(s["energy"])>reserve*Calendar.MATCH_ENERGY:
			var dm_result := await _dm_session(c,p,advance,reserve,stop_requested)
			if not dm_result.is_empty(): return dm_result
			if _stopping(c,stop_requested): return "STOPPED"
		if aim_pending:
			var aim_result := await _aim_session(c,p,advance,reserve)
			if not aim_result.is_empty(): return aim_result
			if _stopping(c,stop_requested): return "STOPPED"
		if (dm_pending or aim_pending) and rest_fits and Calendar.reason(c,"REST").is_empty() and (int(s["energy"])<=Calendar.AIM_ENERGY+reserve*Calendar.MATCH_ENERGY or float(Form.ensure(c)["fatigue"])>=Calendar.FATIGUE_LIMIT):
			await _rest(c,advance)
			return "REST"
	if reserve>0 and kind.is_empty() and (int(s["energy"])<reserve*Calendar.MATCH_ENERGY or float(Form.ensure(c)["fatigue"])+12.0*float(maxi(0,reserve-1))>=Calendar.FATIGUE_LIMIT) and minute+Calendar.REST_MINUTES<Calendar.booking_minute(c):
		await _rest(c,advance)
		return "REST"
	if not kind.is_empty():
		var cost := Calendar.TRAIN_ENERGY if kind=="TRAINING" else Calendar.MATCH_ENERGY
		var duration := Calendar.TRAIN_MINUTES if kind=="TRAINING" else Calendar.MATCH_RESERVE
		var reason := Calendar.reason(c,kind)
		if kind=="FACEIT" and not reason.is_empty(): _contract_observe(c,reason)
		var enough := int(s["energy"]) >= cost + reserve * Calendar.MATCH_ENERGY
		var is_match := kind=="FACEIT"
		var fatigue := float(Form.ensure(c)["fatigue"])
		var fatigue_after := fatigue + (15.0 if is_match else 12.0)
		var protects_fixture := reserve==0 or (fatigue_after+12.0*float(maxi(0,reserve-1))<Calendar.FATIGUE_LIMIT)
		if reason.is_empty() and enough and protects_fixture:
			var start := Calendar.stamp(c)
			if kind=="TRAINING" and Calendar.begin(c,kind):
				await advance.call(duration,true,[])
				var focus: String=str(p["training"][training_index])
				if focus=="AUTO": focus=automatic_focus(c)
				Progress.apply_training(c,focus)
				Calendar.record(c,"TRAINING",start,focus)
				return "TRAINING"
			if kind=="FACEIT":
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				var seed_value := rng.randi()
				var map_name := str(p["map"])
				if map_name=="AUTO":
					map_name = str(Attributes.MAPS[rng.randi_range(0,Attributes.MAPS.size()-1)])
				var lobby: Dictionary = {}
				var party: Array=[]
				var contract: Dictionary=c.get("darknet_service",{}).get("active",{})
				var helper:=str(contract.get("helper_account",""))
				if not helper.is_empty() and Accounts.active_id(c)==str(contract.get("slot","")):
					if Rules.available(c,helper,day,minute) and Rules.request_party(c,helper,true,World.live_ids(c).has(Accounts.owner_id(helper)),false)=="PARTY INVITATION ACCEPTED":
						party=[helper]
					else:
						_contract_observe(c,"PARTNER_UNAVAILABLE")
						await _wait(c,advance,mini(30,Calendar.NIGHT-minute))
						return "WAIT"
				# Register intent; the common LIVE dispatcher delivers a completed offer.
				var ranges := Rules.search_ranges(c,party)
				if ranges.is_empty():
					_contract_observe(c,"NO_LOBBY")
					await _wait(c,advance,mini(30,Calendar.NIGHT-minute))
					return "WAIT"
				var search_start := SharedQueue.stamp(day,minute)
				var waited := 0
				SharedQueue.begin_human(c,party,search_start)
				SharedQueue.set_human_radius(c,int(ranges[0]))
				while waited<SharedQueue.MAX_WAIT_MINUTES:
					if _stopping(c,stop_requested) or not Calendar.reason(c,kind).is_empty(): break
					var current_minute := int(Calendar.state(c)["minute"])
					var wait_step := mini(SharedQueue.POLL_MINUTES,mini(SharedQueue.MAX_WAIT_MINUTES-waited,Calendar.NIGHT-current_minute))
					if wait_step<=0: break
					await _wait(c,advance,wait_step,party)
					var elapsed := SharedQueue.stamp(int(c["day"]),int(Calendar.state(c)["minute"]))-search_start
					if elapsed<=waited: break
					waited=elapsed
					if _stopping(c,stop_requested) or not Calendar.reason(c,kind).is_empty(): break
					if waited>=SharedQueue.MAX_WAIT_MINUTES and SharedQueue.state(c)["human"].get("phase","")!="OFFER": break
					var radius := SharedQueue.Policy.stage_radius(ranges,waited)
					SharedQueue.set_human_radius(c,radius)
					lobby=World.search_shared(c,party,map_name,seed_value,radius)
					if lobby.get("ours",[]).size()==5 and lobby.get("theirs",[]).size()==5: break
					lobby={}
				if _stopping(c,stop_requested):
					SharedQueue.release_human(c)
					return "STOPPED"
				if lobby.get("ours",[]).size()==5 and lobby.get("theirs",[]).size()==5 and Accounts.matches_session(c,lobby) and World.matches_npc_sessions(c,lobby) and Calendar.begin(c,kind):
					start=Calendar.stamp(c)
					World.claim_shared(c,lobby)
					SharedQueue.reserve_human(c,lobby,true)
					lobby["auto_role_seed"] = seed_value
					var excluded: Array = SharedQueue.reserved(c).duplicate()
					for side in ["ours","theirs"]:
						for member in lobby[side]:
							if member["id"]!="you" and not str(member["id"]) in excluded:
								excluded.append(str(member["id"]))
					# Same warm-up and absolute match start as the interactive room.
					await advance.call(10,true,excluded)
					lobby["match_start"]=Form.dm_clock(c)
					lobby["warmup_policy"]=Simulator.RoundV4.WARMUP_POLICY
					Roles.prepare(lobby,str(c.get("preferred_role","ENTRY")),false,"",map_name)
					var result := Simulator.new().simulate_match(c,map_name,seed_value,lobby)
					var version := Simulator.ScoreRules.version_of(result)
					var count: int = result["rounds"].size()
					var elapsed_minutes := count*Simulator.ScoreRules.ROUND_MINUTES if version>=Simulator.ScoreRules.CURRENT else count*2
					if version<Simulator.ScoreRules.CURRENT:
						for round_index in range(1,count):
							if round_index==Simulator.ScoreRules.half(version) or Simulator.ScoreRules.overtime_reset(round_index,version):
								elapsed_minutes+=5
					# Never compress overtime or release participants before settlement.
					await advance.call(elapsed_minutes,true,excluded)
					var settled := Progress.apply_faceit_result(c,lobby,result)
					SharedQueue.release_human(c)
					if not settled:
						return "WAIT"
					Calendar.record(c,"FACEIT",start,"%s  %d:%d" % [result["map"],result["our_score"],result["enemy_score"]])
					return "FACEIT"
				SharedQueue.release_human(c)
				# No viable lobby: don't charge energy, invent a result,
				# or add a second search wait after cancellation or timeout.
				_contract_observe(c,"NO_LOBBY")
				return "WAIT"
		elif rest_fits and Calendar.reason(c,"REST").is_empty() and (not enough or fatigue>=Calendar.FATIGUE_LIMIT or (reserve>0 and not protects_fixture and fatigue>0.0)):
			await _rest(c,advance)
			return "REST"
		# A scheduled club fixture wins over an optional activity.
		if reserve>0 and minute<Calendar.booking_minute(c):
			await _wait(c,advance,Calendar.booking_minute(c)-minute)
			return "WAIT"
	# Empty plan, unavailable account, suspension or exhausted day: idle until
	# bedtime. The ordinary calendar still settles professional fixtures.
	await _wait(c,advance,Calendar.NIGHT-minute if kind.is_empty() else mini(60,Calendar.NIGHT-minute))
	return "WAIT"

static func snapshot(c: Dictionary) -> Dictionary:
	var d := Attributes.ensure(c)
	return {"day":int(c["day"]),"elo":int(c["elo"]),"ovr":Attributes.overall(d),"training":int(d["training_sessions"]),"matches":int(c["matches"]),"wins":int(c["wins"]),"official":int(Contract.state(c)["matches"]),"dm_minutes":int(DM.personal(c).get("minutes",0)),"aim_duels":int(Aim.state(c)["played"])}

static func report(c: Dictionary, before: Dictionary, target: int, stopped: bool) -> Dictionary:
	var after := snapshot(c)
	var result := {"days":after["day"]-before["day"],"target":target,"stopped":stopped,"elo":after["elo"]-before["elo"],"ovr":snappedf(float(after["ovr"])-float(before["ovr"]),0.1),"training":after["training"]-before["training"],"matches":after["matches"]-before["matches"],"wins":after["wins"]-before["wins"],"official":after["official"]-before["official"]}
	result["dm_minutes"] = int(after["dm_minutes"])-int(before.get("dm_minutes",0))
	result["aim_duels"] = int(after["aim_duels"])-int(before.get("aim_duels",0))
	state(c)["last_run"] = result
	return result
