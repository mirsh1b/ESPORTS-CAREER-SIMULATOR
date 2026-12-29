extends "res://scripts/faceit_world/common.gd"

const RankedSnapshot=preload("res://scripts/profile_history_snapshot.gd")

static func rematch(career: Dictionary, previous: Dictionary, respect_schedule: bool = false) -> Dictionary:
	if previous.is_empty() or Injuries.blocked(career,int(career.get("day",1))) or Moderation.banned(career, "you"):
		return {}
	var old_party: Array = previous.get("party_ids", []) if previous.get("party_ids", []) is Array else []
	if not Rules.queue_party_reason(career,old_party).is_empty():
		return {}
	var by_id := {}
	var ranks := {}
	var live := {}
	for id in live_ids(career): live[id]=true
	var table := account_ladder(career)
	for i in range(table.size()):
		by_id[table[i]["id"]] = table[i]
		ranks[table[i]["id"]] = i+1
	var teams := [[], []]
	var used := {}
	for side in range(2):
		for old in previous.get("ours" if side == 0 else "theirs", []):
			var id: String = old["id"]
			var owner := Accounts.owner_id(id)
			if id == "you" and (str(old.get("account_id", Accounts.active_id(career))) != Accounts.active_id(career) or not MatchIdentity.matches_human(career,previous)):
				return {}
			if id!="you" and not Activity.commitment_for(career,id,int(career["day"]),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))).is_empty():
				return {}
			if respect_schedule and id != "you" and not Rules.available(career,id,int(career["day"]),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))):
				return {}
			if not by_id.has(id) or used.has(owner) or Rules.is_blocked(career, id) or Rules.is_blocked(career, owner) or live.has(owner) or Moderation.banned(career, id):
				return {}
			used[owner] = true
			teams[side].append(by_id[id])
	if teams[0].size() != 5 or teams[1].size() != 5 or not used.has("you"):
		return {}
	if respect_schedule:
		for player in teams[0]+teams[1]:
			if str(player["id"])!="you":
				Activity.recover_break(Accounts.owner(career,str(player["id"])),int(career["day"]),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60)))
	var a := average(teams[0])
	var b := average(teams[1])
	var mixed := Rules.mixed_party(career,old_party)
	var lobby := {"ranked_grief_v1":true,"grief_day":int(career.get("day",1)),"ours": _snapshot(teams[0], ranks), "theirs": _snapshot(teams[1], ranks), "our_avg": a, "enemy_avg": b, "gain": reward(a,b,true,mixed), "loss": reward(a,b,false,mixed), "mixed_party": mixed, "map": previous["map"], "server": "EU CENTRAL", "wide": true, "rematch": true, "party_ids": old_party.duplicate()}
	var party_evidence:=MatchParties.capture(previous,MatchParties.roster_board(previous))
	if not party_evidence.is_empty(): lobby.merge(party_evidence,true)
	MatchIdentity.freeze(career,lobby,teams[0],teams[1])
	Accounts.freeze_alt_motives(career,lobby,int(career.get("day",1)),teams,true)
	return lobby

static func _finish_live_player(person: Dictionary,row: Dictionary,day: int,won: bool,rounds: int,progress: PackedFloat64Array=PackedFloat64Array(),offset: int=-1) -> void:
	if offset>=0:
		Form._update_condition(person,Form.ensure(person),"MATCH",day,float(row.rating),won,rounds,true,480,-1,progress,offset)
	else:
		Form.update(person,"MATCH",day,float(row["rating"]),won,rounds,true)
	NPCParties.record_ranked(person,1 if won else -1,day)

static func settle_live(career: Dictionary, result: Dictionary, end_day: int = -1, end_minute: int = -1, roster_index: Dictionary = {},started_at: int=Activity.LifeTime.NONE,metrics: Dictionary={}) -> bool:
	var trace:=not metrics.is_empty()
	var phase:=Time.get_ticks_usec() if trace else 0
	var day := int(career["day"]) if end_day < 0 else end_day
	var minute := int(career.get("calendar",{}).get("minute",0)) if end_minute < 0 else end_minute
	var by_id := roster_index
	if by_id.is_empty():
		by_id={}
		for p in career["faceit_players"]:
			by_id[p["id"]] = p
	if not str(result.get("profile_match_id","")).is_empty() or not Batch._valid_result(result): return false
	var delta := int(result["elo_delta"])
	var teams := [[], []]
	var records := {}
	var lobby: Dictionary = result.get("lobby",{})
	var growth_profiles: Array=[]
	var batch_growth:=live_batch_growth and day>=1 and not bool(career.get("_world_generation_active",false))
	var actual_started_at:=started_at
	if actual_started_at<0: actual_started_at=int(lobby.get("match_start",Activity.LifeTime.NONE))
	if not result.get("scoreboard") is Array or result["scoreboard"].size()!=10: return false
	for row in result["scoreboard"]:
		if not row is Dictionary or not row.get("team") in [0,1]: return false
		var id := str(row.get("id",""))
		var owner := Accounts.owner_id(id)
		if not by_id.has(owner) or not MatchIdentity.matches_npc(career,lobby,id,by_id[owner]): return false
		var record: Dictionary = Accounts.alias_record(career,id) if id!=owner else by_id[owner]
		if record.is_empty() or records.has(owner): return false
		records[owner] = record
		# Paid work and alternate-account disclosure may affect other owners
		# mid-settlement. Preserve their original fully interleaved path.
		if id!=owner or record.get("darknet_contract",false) or record.get("id")!=id: batch_growth=false
		if batch_growth: growth_profiles.append(record)
		teams[int(row["team"])].append(record)
	if teams[0].size()!=5 or teams[1].size()!=5: return false
	if actual_started_at>=0 and result.get("lobby") is Dictionary and not result["lobby"].has("match_start"): result["lobby"]["match_start"]=actual_started_at
	var match_id := MatchArchive.record(career,result,day,end_minute if end_minute>=0 else int(career.get("calendar",{}).get("minute",-1)))
	# No Elo recycling, progress or statistics without a real archived map.
	if match_id.is_empty(): return false
	result["profile_match_id"]=match_id
	var deltas := Balance.npc_deltas(teams[0], teams[1], delta)
	Generations.recycle_win(career,deltas,teams[0] if delta>0 else teams[1])
	var news_card := NewsSnapshot.match_card(result) if result["scoreboard"].any(func(p): return int(p.get("kills",0))>=35) else {}
	var recorded_times:=MatchDate.stamps(career.get("profile_match_archive",{}).get("maps",{}).get(match_id,{}))
	if not news_card.is_empty(): news_card.merge(recorded_times,true)
	var batch_stats:=live_batch_stats and batch_growth and not records.has("you")
	var losses:=Moderation.live_loss_batch(result) if batch_stats else null
	var rounds: int=result["rounds"].size()
	var totals:=Accounts.DetailStats.LiveTotals.new(result)
	# Read-only preparation for ten distinct physical owners. Keep all
	# eventful writes in the original order, including per-map history.
	var progress:=PackedFloat64Array()
	if batch_stats and SimBatch.enabled and SimBatch.clock_batches:
		progress=SimBatch.run(growth_profiles,[SimBatch.PROGRESS,result.scoreboard,deltas,Roles.ROLES,int(result.won),rounds,FLOOR])
	var prepared:=progress.size()==110
	var offset:=-11
	if trace:
		if prepared: metrics["settle_progress_batches"]=int(metrics.get("settle_progress_batches",0))+1
		if batch_stats: metrics["settle_stats_batches"]=int(metrics.get("settle_stats_batches",0))+1
		metrics["settle_archive_us"]=int(metrics.get("settle_archive_us",0))+Time.get_ticks_usec()-phase
		phase=Time.get_ticks_usec()
	# The accepted ordinary NPC board settles synchronously. Alternate/paid
	# accounts keep the original standalone ladder path around their writes.
	var ladder_context:=MonthlyLadder.RecordContext.new(career,day,match_id) if batch_growth else null
	for row in result["scoreboard"]:
		var id := str(row["id"])
		var owner := Accounts.owner_id(id)
		var person: Dictionary = by_id[owner]
		var record: Dictionary = records[owner]
		var part:=Time.get_ticks_usec() if trace else 0
		var entry: Dictionary = row.duplicate(true)
		var side_a := int(row["team"]) == 0
		entry["won"] = bool(result["won"]) == side_a
		entry["map"] = result["map"]
		entry["day"] = day
		if actual_started_at>=0 and MatchDate.valid_stamp(actual_started_at): entry["started_at"]=actual_started_at
		entry.merge(recorded_times,true)
		entry["rounds"] = rounds
		entry["overtime_rules_version"] = int(result.get("overtime_rules_version",2))
		entry["score"] = totals.scores[int(row["team"])]
		entry["elo_delta"] = int(deltas.get(id,0))
		entry["profile_match_id"] = match_id
		if bool(career.get("_world_generation_active",false)): entry["generated_history"]=true
		if int(entry.get("kills",0))>=35 and not news_card.is_empty(): entry["news_match"]=news_card
		var before_elo:=int(record["elo"])
		if trace:
			metrics["settle_entry_us"]=int(metrics.get("settle_entry_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		offset+=11
		_append(record, entry, int(deltas.get(id, 0)),totals if batch_stats else null,int(progress[offset+1]) if prepared and progress[offset]==before_elo else -1)
		if trace:
			metrics["settle_stats_us"]=int(metrics.get("settle_stats_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		if not batch_stats: Accounts.record_alt_usage(person,record,entry,lobby,false,career)
		MatchArchive.record_elo(career,match_id,entry)
		Moderation.record_npc_loss(career,record,entry,result,day,losses)
		if bool(record.get("darknet_contract",false)):
			var services = load("res://scripts/darknet_service.gd")
			entry["elo_delta"]=int(record["elo"])-before_elo
			services.record_npc_match(career,record,str(match_id),int(record["elo"])-before_elo,day,result)
		if trace:
			metrics["settle_services_us"]=int(metrics.get("settle_services_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		TrainingPlan.observe(person,entry,day)
		if not bool(record.get("darknet_contract",false)):
			MonthlyLadder.record(career,person,id,bool(entry["won"]),day,match_id,ladder_context)
		# The main roster owns this detached entry. Any later moderation
		# correction replaces it, so a save can keep the settled version.
		if id==owner and RankedSnapshot.Restore.ranked_sample(entry): entry.make_read_only()
		if trace:
			metrics["settle_ladder_us"]=int(metrics.get("settle_ladder_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		Activity.LifeTime.record_elapsed(person,started_at,Activity.LifeTime.stamp(day,minute),"IN MATCH")
		Activity.record(person,day,minute)
		if prepared:
			var scores: Dictionary=person.role_skills
			for j in Roles.ROLES.size(): scores[Roles.ROLES[j]]=progress[offset+2+j]
			scores[row.role]=snappedf(scores[row.role],0.001)
			person.role_matches[row.role]=int(person.role_matches.get(row.role,0))+1
		else:
			Roles.experience(person, str(row["role"]), 0.45 if bool(entry["won"]) else 0.30)
		if trace:
			metrics["settle_activity_us"]=int(metrics.get("settle_activity_us",0))+Time.get_ticks_usec()-part
		if not batch_growth:
			Attributes.practice(person, str(result["map"]), str(row["role"]), float(row["rating"]), true,"FACEIT",result["rounds"].size(),day)
			_finish_live_player(person,row,day,bool(entry["won"]),result["rounds"].size())
	if batch_growth:
		var board: Array=result["scoreboard"]
		var growth_start:=Time.get_ticks_usec() if trace else 0
		var direct:=Attributes.practice_live_batch(growth_profiles,board,str(result["map"]),result["rounds"].size(),day)
		if trace:
			metrics["settle_growth_us"]=int(metrics.get("settle_growth_us",0))+Time.get_ticks_usec()-growth_start
			if direct: metrics["settle_direct"]=int(metrics.get("settle_direct",0))+1
		var form_start:=Time.get_ticks_usec() if trace else 0
		for index in board.size():
			var row: Dictionary=board[index]
			_finish_live_player(growth_profiles[index],row,day,bool(result["won"])==(int(row["team"])==0),rounds,progress,index*11+7 if prepared else -1)
		if trace: metrics["settle_form_us"]=int(metrics.get("settle_form_us",0))+Time.get_ticks_usec()-form_start
		if trace: metrics["settle_batches"]=int(metrics.get("settle_batches",0))+1
	if trace:
		metrics["settle_players_us"]=int(metrics.get("settle_players_us",0))+Time.get_ticks_usec()-phase
		phase=Time.get_ticks_usec()
	Followers.observe_live(career,result,day)
	if trace:
		metrics["settle_followers_us"]=int(metrics.get("settle_followers_us",0))+Time.get_ticks_usec()-phase
		phase=Time.get_ticks_usec()
	var social_rng := RandomNumberGenerator.new()
	social_rng.seed = int(result.get("seed",day*739391))
	Chemistry.record(career,result,day)
	RankedContacts.record(career,result,day)
	_record_party_social(career,result.get("lobby",{}),bool(result["won"]),social_rng,by_id,result.get("scoreboard",[]),Queue.stamp(day,minute))
	Moderation.observe_result(career, result, false, day)
	LinkChannels.observe(career,str(match_id),result,by_id,day,minute)
	if trace: metrics["settle_social_us"]=int(metrics.get("settle_social_us",0))+Time.get_ticks_usec()-phase
	return true
