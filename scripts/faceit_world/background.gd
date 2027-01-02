extends "res://scripts/faceit_world/common.gd"

const Matchmaking = preload("res://scripts/faceit_world/matchmaking.gd")
const Parties = preload("res://scripts/faceit_world/parties.gd")
const Population = preload("res://scripts/faceit_world/population.gd")

static func advance_world(career: Dictionary, excluded: Array = [], target_day: int = -1, tree: SceneTree = null, clock_driven: bool = false, profile: Dictionary = {}) -> void:
	# Daily life, transfers, ranked settlement and chronicle all belong to
	# one world-advance checkpoint. A nested pass cannot publish half a day.
	if not IdentityCheckpoint.begin(career): return
	Population.ensure_world(career)
	var s := Life.ensure(career)
	var today := int(career.get("day", 1)) if target_day < 0 else target_day
	for day in range(int(s["last_day"]) + 1, today + 1):
		var reserved := live_ids(career)
		# The human room is also an active ranked reservation. Include both
		# account slots and owners, even in a midnight/long overtime transition.
		if day==today:
			reserved.append_array(excluded)
			reserved.append_array(Queue.reserved(career))
			for id in reserved.duplicate():
				var owner := Accounts.owner_id(str(id))
				if not reserved.has(owner): reserved.append(owner)
		if tree!=null:
			await Life.daily(career,day,reserved,tree,clock_driven and day==today,profile)
		else:
			Life.daily(career,day,reserved,null,clock_driven and day==today,profile)
		if tree!=null: await tree.process_frame
		Accounts.daily(career, day)
		if tree!=null: await tree.process_frame
		var load_started:=Time.get_ticks_usec() if profile.has("trace_max") else 0
		var trading = load("res://scripts/darknet_trade.gd")
		if load_started>0: profile["day_load_us"]=int(profile.get("day_load_us",0))+Time.get_ticks_usec()-load_started
		trading.daily(career,day,reserved)
		if tree!=null: await tree.process_frame
		Moderation.review(career, day)
		if tree!=null: await tree.process_frame
		# Reserve the actual team calendar before forecasting or assigning
		# paid shifts. Otherwise a morning plan could overlap an appointment
		# created later in the same day. Existing live gates still apply.
		if day==int(career["day"]) and not bool(career.get("_world_generation_active",false)):
			var team_life=load("res://scripts/team_life.gd")
			if tree!=null: await team_life.plan(career,day,clock_driven,tree)
			else: team_life.plan(career,day,clock_driven)
		if load_started>0: load_started=Time.get_ticks_usec()
		var services = load("res://scripts/darknet_service.gd")
		if load_started>0: profile["day_load_us"]=int(profile.get("day_load_us",0))+Time.get_ticks_usec()-load_started
		if tree!=null: await services.daily(career,day,reserved,tree)
		else: services.daily(career,day,reserved)
		if tree!=null: await tree.process_frame
		AntiCheat.daily(career,day)
		if tree!=null: await tree.process_frame
		if not clock_driven:
			if tree!=null:
				await _background_day_impl(career,excluded if day==today else [],day,tree)
			else:
				_background_day_impl(career,excluded if day==today else [],day)
		else:
			var totals: Dictionary = career.get("background_simulation",{})
			totals["last_day"] = day
			totals["last_maps"] = 0
			totals["last_rounds"] = 0
			career["background_simulation"] = totals
		var status_snapshot := LinkProfileStatus.faceit_snapshot(career,true) if not bool(career.get("_world_generation_active",false)) else {}
		var chronicle_budget: int=Time.get_ticks_usec()
		for p in career["faceit_players"]:
			Chronicle.observe(p,day)
			if not bool(career.get("_world_generation_active",false)):
				LinkIdentity.review_appearance(p,career.get("annual_awards",{}).get("honors",{}).get(str(p["id"]),{}),day)
				LinkProfileStatus.weekly(career,p,day,status_snapshot)
			if tree!=null and Time.get_ticks_usec()-chronicle_budget>=8000:
				await tree.process_frame
				chronicle_budget=Time.get_ticks_usec()
		Respect.refresh_ladder(career)
	IdentityCheckpoint.finish(career)

static func _background_day(career: Dictionary, excluded: Array, day: int, tree: SceneTree = null) -> void:
	if not IdentityCheckpoint.begin(career): return
	if tree!=null:
		await _background_day_impl(career,excluded,day,tree)
	else:
		_background_day_impl(career,excluded,day)
	IdentityCheckpoint.finish(career)

# The offline resolver never yields between search attempts. For a queue of
# unique physical owners with no registered/paid groups, a successful offer
# merely removes those owners. The surviving anchor keys, ages, priorities
# and tie order are identical to rebuilding; earlier keys are attempted.
# Group/duplicate cases and every refusal retain the exact general rebuild.
class OfflineAnchorOrder:
	var anchors: Array=[]
	var attempted: Dictionary={}
	var cursor:=0
	var reuse_enabled: bool
	var reuse:=false

	func _init(enable_reuse: bool=true) -> void:
		reuse_enabled=enable_reuse

	func _can_reuse(career: Dictionary,players: Array,duo_loans: Array) -> bool:
		if not reuse_enabled or players.size()<64 or not duo_loans.is_empty(): return false
		var lfg: Variant=career.get("underground_lfg",{})
		if not lfg is Dictionary: return false
		var groups: Variant=lfg.get("groups",{})
		if not groups is Dictionary or not groups.is_empty(): return false
		var owners: Dictionary={}
		for p in players:
			var owner:=Accounts.owner_id(str(p["id"]))
			if owner.is_empty() or owners.has(owner): return false
			owners[owner]=true
		return true

	func rebuild(career: Dictionary,players: Array,duo_loans: Array,now: int) -> void:
		anchors=Matchmaking.ranked_anchors(career,players,duo_loans,now)
		cursor=0
		reuse=_can_reuse(career,players,duo_loans)

	func next(career: Dictionary) -> Dictionary:
		while cursor<anchors.size():
			var search: Dictionary=anchors[cursor]
			cursor+=1
			if attempted.has(search["key"]): continue
			if reuse and not Queue.entries_of(career).has(search["key"]): continue
			attempted[search["key"]]=true
			return search
		return {}

	func accepted(career: Dictionary,players: Array,duo_loans: Array,now: int) -> void:
		if not reuse: rebuild(career,players,duo_loans,now)

static func _background_day_impl(career: Dictionary, excluded: Array, day: int, tree: SceneTree = null) -> void:
	if BackgroundIdentity.completed(career,day): return
	var meta_snapshot := CSMeta.snapshot(day)
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 739391 + 593
	var busy := live_ids(career)
	# The offline daily resolver joins the same persisted owner-level queue used
	# by player search and LIVE. It does not create a parallel NPC-only pool.
	if tree!=null:
		await Queue.refresh(career,day,1080,busy,excluded,tree)
	else:
		Queue.refresh(career,day,1080,busy,excluded)
	# The daily fallback observes one real search poll three game minutes
	# after the evening arrivals, rather than granting an instant lobby.
	var search_minute := 1080+RankedPolicy.POLL_MINUTES
	Queue.refresh(career,day,search_minute,busy,excluded)
	var excluded_owners := {}
	for id in excluded + busy + Queue.reserved(career):
		excluded_owners[Accounts.owner_id(str(id))] = true
	var queued_entries := Queue.entries_of(career)
	var players: Array = []
	var persons := {}
	var aliases := Accounts.aliases_by_owner(career)
	for p in career["faceit_players"]:
		persons[p["id"]] = p
		if bool(p.get("faceit_no_account",false)) or excluded_owners.has(p["id"]) or not queued_entries.has(Accounts.owner_id(str(p["id"]))) or Moderation.banned(career, str(p["id"]), day):
			continue
		if not Activity.commitment(career,p,day,search_minute,true).is_empty():
			continue
		if Activity.day_type(p,day) in ["LATE NIGHT","DAY LEAVE","MARATHON"]:
			continue
		# Offline day simulation respects the same autonomous ranked intent as
		# the shared live queue. Availability alone is not consent to play FACEIT.
		if not Activity.can_play(career,p,day,search_minute,true) or Form.background_rest(p,day):
			Form.update(p,"REST",day,1.0,false,0,true,480,240)
			continue
		# Queue membership is the authoritative intent decision here; it
		# also includes NPCs entering through an active ranked-work contract.
		var profile:=Accounts.background_profile(career,p,day,aliases,search_minute)
		if not profile.is_empty(): players.append(profile)
	# Keep duo loans out of ordinary draws. A pair is admitted only together.
	var duo_loans:=players.filter(func(p):return DarknetDuo.loan(p))
	players=players.filter(func(p):return not DarknetDuo.loan(p))
	# Resolve only searches that are viable at the actual daily snapshot;
	# unlike the old resolver, never skip ahead through Elo stages.
	var jobs: Array = []
	var contract_snapshots: Array = []
	var groups: Array = []
	var group_parties: Array = []
	var now := Queue.stamp(day,search_minute)
	var anchor_order:=OfflineAnchorOrder.new()
	anchor_order.rebuild(career,players,duo_loans,now)
	while players.size()>=9 or players.size()+duo_loans.size()>=10:
		var search:=anchor_order.next(career)
		if search.is_empty(): break
		var assembled := Parties.ranked_attempt(career,search,players,duo_loans,[],day,search_minute,rng,[],null,false)
		if assembled.is_empty(): continue
		var center := float(assembled["center"])
		var radius := int(assembled["radius"])
		var group: Array = assembled["ours"]+assembled["theirs"]
		var queue_lobby := {"ours":assembled["ours"],"theirs":assembled["theirs"],"party_groups":assembled["party_groups"]}
		var rejected := Queue.invite(career,queue_lobby,day,search_minute)
		if not rejected.is_empty():
			players=players.filter(func(p): return Queue.queued(career,str(p["id"])))
			duo_loans=duo_loans.filter(func(p): return Queue.queued(career,str(p["id"])))
			anchor_order.rebuild(career,players,duo_loans,now)
			continue
		Queue.consume(career,queue_lobby,now)
		var selected: Dictionary = {}
		for p in group: selected[Accounts.owner_id(str(p["id"]))]=true
		players=players.filter(func(p): return not selected.has(Accounts.owner_id(str(p["id"]))))
		duo_loans=duo_loans.filter(func(p): return not selected.has(Accounts.owner_id(str(p["id"]))))
		anchor_order.accepted(career,players,duo_loans,now)
		group_parties.append(assembled["party_groups"])
		var map_name: String = Attributes.MAPS[rng.randi_range(0, Attributes.MAPS.size() - 1)]
		groups.append(group)
		var job := Batch.job(group.slice(0, 5), group.slice(5, 10), map_name, int(rng.randi()),career)
		job["lobby"]["party_groups"]=group_parties[-1]
		job["lobby"]["search_center"]=center
		job["lobby"]["search_range"]=radius
		job["lobby"]["search_wait_minutes"]=now-int(search["since"])
		job["lobby"]["search_hour"]=18
		job["lobby"]["autonomous_search"]=true
		job["lobby"]["simulation_day"]=day
		job["lobby"]["ranked_grief_v1"]=day>0
		job["lobby"]["grief_day"]=day
		job["lobby"]["cs_meta"]=meta_snapshot
		Chemistry.freeze(career,job["lobby"],day)
		contract_snapshots.append(BackgroundContract.freeze(career,job))
		jobs.append(job)
	var batch := Batch.new()
	var results: Array = []
	if tree!=null:
		results = await batch.run_cooperative(jobs,tree)
	else:
		results = batch.run(jobs)
	var budget_start := Time.get_ticks_usec()
	var claimed := {}
	var follower_ranks := Followers.ranks(career)
	for n in range(mini(results.size(),jobs.size())):
		var result: Dictionary = results[n]
		var group: Array = groups[n]
		# Validate frozen identity before any per-match mutation. Preserve the
		# rejected compact result and its original inputs for reconciliation.
		var receipt := BackgroundReceipt.prepare(jobs[n],result,day)
		var proof_conflict := "INVALID_RECEIPT_INPUT" if day>0 and receipt.is_empty() else BackgroundReceipt.conflict(career,receipt)
		if proof_conflict=="ALREADY_SETTLED":
			BackgroundIdentity.mark_settled(jobs[n],claimed)
			continue
		if not proof_conflict.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,proof_conflict)
			continue
		var contract_conflict := BackgroundContract.verify(career,jobs[n],contract_snapshots[n])
		if not contract_conflict.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,contract_conflict)
			continue
		var conflict := BackgroundIdentity.prepare(career,jobs[n],result,group,persons,claimed)
		if not conflict.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,conflict)
			continue
		var job_lobby: Dictionary=jobs[n].get("lobby",{})
		if job_lobby.has("match_start") and result.get("lobby") is Dictionary and not result["lobby"].has("match_start"): result["lobby"]["match_start"]=job_lobby["match_start"]
		var started_at: Variant=job_lobby.get("match_start",result.get("lobby",{}).get("match_start",-1))
		var match_id := MatchArchive.record(career,result,day)
		if match_id.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,"ARCHIVE_RECORD_REJECTED")
			continue
		var a: Array = group.slice(0, 5)
		var b: Array = group.slice(5, 10)
		var won := bool(result["won"])
		var deltas := Balance.npc_deltas(a, b, int(result["elo_delta"]))
		Generations.recycle_win(career,deltas,a if int(result["elo_delta"])>0 else b)
		var aa: Array = a.map(func(p: Dictionary) -> Dictionary: return persons[Accounts.owner_id(str(p["id"]))])
		var bb: Array = b.map(func(p: Dictionary) -> Dictionary: return persons[Accounts.owner_id(str(p["id"]))])
		Chemistry.record(career,result,day)
		RankedContacts.record(career,result,day)
		Life.social_match(aa, bb, won, rng,career,day)
		if not group_parties[n].is_empty():
			Life.party_match(career,{"ours":a,"theirs":b,"party_groups":group_parties[n]},won,rng,persons,day)
		var report_rows := {}
		var rounds := int(result["round_count"])
		var news_card := NewsSnapshot.match_card(result) if day>0 and result["scoreboard"].any(func(p): return int(p.get("kills",0))>=35) else {}
		for row in result["scoreboard"]:
			var entry: Dictionary = row.duplicate()
			var id := str(entry["id"])
			var side := int(entry["team"])
			entry["won"] = won == (side == 0)
			entry["rounds"] = rounds
			entry["overtime_rules_version"] = int(result.get("overtime_rules_version",2))
			entry["map"] = result["map"]
			entry["score"] = "%d:%d" % [int(result["our_score"]), int(result["enemy_score"])] if side == 0 else "%d:%d" % [int(result["enemy_score"]), int(result["our_score"])]
			entry["profile_match_id"] = match_id
			entry["engine_version"] = result["engine_version"]
			entry["cs_meta_version"] = int(result.get("cs_meta_version",0))
			entry["day"] = day
			if MatchDate.valid_stamp(started_at): entry["started_at"]=int(started_at)
			entry["seed"] = result["seed"]
			entry["elo_delta"] = int(deltas[id])
			if int(entry.get("kills",0))>=35 and not news_card.is_empty(): entry["news_match"]=news_card
			report_rows[id] = entry
			var person: Dictionary = persons[Accounts.owner_id(id)]
			var record: Dictionary = Accounts.alias_record(career, id) if id != person["id"] else person
			var before_elo:=int(record["elo"])
			_append(record, entry, int(deltas[id]))
			Accounts.record_alt_usage(person,record,entry,jobs[n]["lobby"],true,career)
			MatchArchive.record_elo(career,match_id,entry)
			Moderation.record_npc_loss(career,record,entry,result,day)
			if bool(record.get("darknet_contract",false)):
				var services = load("res://scripts/darknet_service.gd")
				entry["elo_delta"]=int(record["elo"])-before_elo
				services.record_npc_match(career,record,str(match_id),int(record["elo"])-before_elo,day,result)
			if day>0: TrainingPlan.observe(person,entry,day)
			if not bool(record.get("darknet_contract",false)):
				MonthlyLadder.record(career,person,id,bool(entry["won"]),day,match_id)
			Activity.record(person,day,0,true)
			Roles.experience(person, str(entry["role"]), 0.45 if bool(entry["won"]) else 0.30)
			Attributes.practice(person, str(result["map"]), str(entry["role"]), float(entry["rating"]), true,"FACEIT",rounds,day)
			Form.update(person, "MATCH", day, float(entry["rating"]), bool(entry["won"]), rounds, true)
			NPCParties.record_ranked(person,1 if bool(entry["won"]) else -1,day)
		Followers.observe(career,result,follower_ranks,day)
		Moderation.observe_anticheat(career,result,day,"background:%d:%s" % [day,result["seed"]])
		Moderation.observe(career, group, report_rows, day, rng, false)
		if day>0: LinkChannels.observe(career,str(match_id),result,persons,day,1080)
		BackgroundIdentity.mark_settled(jobs[n],claimed)
		if not BackgroundReceipt.record(career,receipt,match_id):
			# Settlement already ran. Retain the evidence; never replay it
			# automatically just because the completion proof could not link.
			BackgroundIdentity.preserve(career,jobs[n],result,day,"RECEIPT_WRITE_FAILED")
			push_error("Background match settled but receipt could not link: "+match_id)
		# Publish aggregate credit in the same synchronous slice as the match
		# effects and receipt. A checkpoint between slices must not lose totals.
		var checkpoint: Dictionary = career.get("background_simulation", {})
		checkpoint["maps"] = int(checkpoint.get("maps",0))+1
		checkpoint["rounds"] = int(checkpoint.get("rounds",0))+rounds
		if int(checkpoint.get("last_day",-1))!=day:
			checkpoint["last_maps"]=0
			checkpoint["last_rounds"]=0
		checkpoint["last_day"]=day
		checkpoint["last_maps"]=int(checkpoint.get("last_maps",0))+1
		checkpoint["last_rounds"]=int(checkpoint.get("last_rounds",0))+rounds
		career["background_simulation"]=checkpoint
		if tree!=null and Time.get_ticks_usec()-budget_start>=4000:
			await tree.process_frame
			budget_start = Time.get_ticks_usec()
	var totals: Dictionary = career.get("background_simulation", {})
	if int(totals.get("last_day",-1))!=day:
		totals["last_day"]=day
		totals["last_maps"]=0
		totals["last_rounds"]=0
	if results.size()==jobs.size(): totals["identity_completed_day"]=day
	career["background_simulation"] = totals
