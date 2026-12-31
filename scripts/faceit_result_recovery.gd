extends RefCounted
# Historical repair only. No simulated matches, clock ticks or replayed social events.
const Schema = preload("res://scripts/save_schema.gd")
const Score = preload("res://scripts/match_score_rules.gd")
const Archive = preload("res://scripts/profile_match_archive.gd")
const Snapshot = preload("res://scripts/news_event_snapshot.gd")
const Identity = preload("res://scripts/identity_match_session.gd")
const Stats = preload("res://scripts/career_stats.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Dates = preload("res://scripts/match_datetime.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const RestoreChecks = preload("res://scripts/career_restore_checks.gd")

static func has_candidates(c: Dictionary) -> bool:
	return RestoreChecks.has_results(c)

# Require the complete final engine output and original account UID, not
# a nickname, recycled slot, screenshot, or a guessed result.
static func _candidate(c: Dictionary, raw: Variant) -> Dictionary:
	if not raw is Dictionary: return {}
	var r: Dictionary = raw
	if not str(r.get("profile_match_id","")).is_empty() or not Schema.valid_match(r): return {}
	if not r.get("won") is bool or not r.get("map") is String or not r.get("opponent") is String: return {}
	var lobby: Dictionary = r.get("lobby",{})
	var stamp: Variant = lobby.get("match_start")
	if not Dates.valid_stamp(stamp): return {}
	var current_day := int(c.get("day",1))
	var current_stamp := (current_day-1)*1440+int(c.get("calendar",{}).get("minute",0))
	if int(stamp)>current_stamp: return {}
	var board: Array = r["scoreboard"]
	if board.size()!=10 or Snapshot.match_card(r).is_empty() or Archive.EvidenceRules.invalid_legacy(r): return {}
	var human_index := -1
	var seen := {}
	for side in range(2):
		var team: Array = lobby["ours" if side==0 else "theirs"]
		for i in range(5):
			var person: Dictionary = team[i]
			var id := str(person["id"])
			if id.is_empty() or seen.has(id) or board[side*5+i].get("id")!=id or int(board[side*5+i]["team"])!=side: return {}
			seen[id]=true
			if id=="you":
				if side!=0: return {}
				human_index=i
			if not Dates.valid_stamp(person.get("elo")) or int(person["elo"])<400: return {}
	if human_index<0: return {}
	var a := int(r["our_score"])
	var b := int(r["enemy_score"])
	if a<0 or b<0 or not Score.finished(a,b,Score.version_of(r)) or bool(r["won"])!=(a>b): return {}
	var rounds: Array = r["rounds"]
	if rounds.size()!=a+b: return {}
	var won := 0
	var lost := 0
	for i in range(rounds.size()):
		var entry: Dictionary = rounds[i]
		var winner := str(entry.get("winner",""))
		if winner=="YOU": won+=1
		elif winner=="OPPONENT": lost+=1
		else: return {}
		if int(entry["number"])!=i+1 or int(entry["our_score"])!=won or int(entry["enemy_score"])!=lost: return {}
		if i<rounds.size()-1 and Score.finished(won,lost,Score.version_of(r)): return {}
	if won!=a or lost!=b: return {}
	var delta: Variant = r.get("elo_delta")
	if not (delta is int or delta is float) or not is_finite(float(delta)) or float(delta)!=floorf(float(delta)) or absi(int(delta))>100 or (int(delta)>0 and not r["won"]) or (int(delta)<0 and r["won"]): return {}
	var identity: Variant = lobby.get(Identity.KEY,{})
	if not identity is Dictionary or not identity.get("you") is Dictionary: return {}
	var human: Dictionary = identity["you"]
	var slot := str(human.get("slot",""))
	var uid := str(human.get("account_uid",""))
	if slot.is_empty() or uid.is_empty() or human.get("operator_id")!="you" or lobby["ours"][human_index].get("account_id")!=slot: return {}
	var accounts: Dictionary = c.get("faceit_accounts",{})
	var owned: Dictionary = accounts.get("own",{})
	var account: Variant = owned.get(slot)
	if not account is Dictionary or str(account.get("account_uid","faceit_you_"+slot))!=uid: return {}
	# Do not credit an account on loan or one now held by someone else.
	if human.get("owner_id")!="you" or bool(account.get("locked",false)) or bool(account.get("darknet_contract",false)): return {}
	var target: Dictionary = c if slot==accounts.get("active") else account.get("data",{})
	if target.is_empty() or not target.has_all(["elo","matches","wins","losses"]): return {}
	return {"slot":slot,"uid":uid,"stamp":int(stamp),"key":uid+"|"+str(int(stamp)),"result":r,"target":target,"human_index":human_index}

static func _already_present(c: Dictionary, target: Dictionary, item: Dictionary) -> bool:
	var stamp: int = item["stamp"]
	for field in ["faceit_history","match_archive","history"]:
		for row in target.get(field,[]):
			if not row is Dictionary: continue
			if row.get("recovery_key","")==item["key"]: return true
			var start: Variant = row.get("started_at",row.get("news_match",{}).get("started_at",-1) if row.get("news_match",{}) is Dictionary else -1)
			if Dates.valid_stamp(start) and int(start)==stamp: return true
	var last: Variant = target.get("last_match",{})
	if last is Dictionary and last.get("lobby",{}) is Dictionary and last.get("lobby",{}).get("match_start",-1)==stamp: return true
	var state: Dictionary = c.get("profile_match_archive",{})
	var evidence: Dictionary = state.get("identity_by_match",{})
	for id in evidence:
		var human: Variant = evidence[id].get("you",{}) if evidence[id] is Dictionary else {}
		if not human is Dictionary or human.get("account_uid")!=item["uid"]: continue
		var card: Variant = state.get("maps",{}).get(id,{})
		if card is Dictionary and card.get("started_at",-1)==stamp: return true
	return false

static func _entry_order(a: Dictionary,b: Dictionary) -> bool:
	var day_a := int(a.get("day",0))
	var day_b := int(b.get("day",0))
	if day_a!=day_b: return day_a<day_b
	var a_card: Variant = a.get("news_match",{})
	var b_card: Variant = b.get("news_match",{})
	var time_a := int(a.get("started_at",a_card.get("started_at",-1) if a_card is Dictionary else -1))
	var time_b := int(b.get("started_at",b_card.get("started_at",-1) if b_card is Dictionary else -1))
	if time_a==time_b: return int(a.get("number",0))<int(b.get("number",0))
	return time_a<time_b

static func _credit(c: Dictionary,item: Dictionary) -> bool:
	var target: Dictionary = item["target"]
	var r: Dictionary = item["result"].duplicate(true)
	var stamp: int = item["stamp"]
	var day := floori(float(stamp)/1440.0)+1
	var minute := -1
	var recorded_day: Variant = r.get("_settlement_day")
	var recorded_minute: Variant = r.get("_settlement_minute")
	if Dates.valid_stamp(recorded_day) and Dates.valid_stamp(recorded_minute) and int(recorded_minute)<1440 and int(recorded_day)>=day and (int(recorded_day)-1)*1440+int(recorded_minute)>=stamp and int(recorded_day)<=int(c.get("day",1)):
		day=int(recorded_day)
		minute=int(recorded_minute)
	var lobby: Dictionary = r["lobby"]
	# Original match-time Elo distribution, never current opponents' ratings.
	var deltas := Balance.npc_deltas(lobby["ours"],lobby["theirs"],int(r["elo_delta"]))
	var before := int(target["elo"])
	var after := maxi(400,before+int(deltas.get("you",r["elo_delta"])))
	r["elo_delta"]=after-before
	r.erase("_settlement_error")
	r["_recovered_faceit"]=true
	var match_id := Archive.record(c,r,day,minute)
	if match_id.is_empty(): return false
	r["profile_match_id"]=match_id
	var details := {}
	for row in r["scoreboard"]:
		var entry: Dictionary = row.duplicate(true)
		entry.merge({"won":bool(r["won"])==(int(row["team"])==0),"rounds":r["rounds"].size(),"map":r["map"],"day":day,"started_at":stamp,"profile_match_id":match_id,"overtime_rules_version":Score.version_of(r),"score":"%d:%d" % [r["our_score"],r["enemy_score"]] if int(row["team"])==0 else "%d:%d" % [r["enemy_score"],r["our_score"]]},true)
		if minute>=0: entry["finished_at"]=(day-1)*1440+minute
		details[row["id"]]=entry
	var own: Dictionary = details["you"]
	Archive.EvidenceRules.settle(own,before,after)
	own["recovery_key"]=item["key"]
	Archive.record_elo(c,match_id,own)
	r["player_stats"]=details
	target["elo"]=after
	target["matches"]=int(target["matches"])+1
	var counter := "wins" if r["won"] else "losses"
	target[counter]=int(target[counter])+1
	# Historical restoration must not rewrite a later streak or last match.
	var last: Dictionary = target.get("last_match",{})
	var last_lobby: Variant = last.get("lobby",{})
	var newest := last.is_empty() or (last_lobby is Dictionary and Dates.valid_stamp(last_lobby.get("match_start")) and int(last_lobby["match_start"])<stamp)
	if newest:
		# The original replay keeps index-based round data intact. Legacy
		# matches with the human in another slot remain available in history.
		if int(item["human_index"])==0: target["last_match"]=r
		target["streak"] = maxi(0,int(target.get("streak",0)))+1 if r["won"] else mini(0,int(target.get("streak",0)))-1
	var history: Array = target.get("history",[])
	history.append({"won":r["won"],"score":own["score"].replace(":","-"),"opponent":r["opponent"],"elo_delta":r["elo_delta"],"day":day,"started_at":stamp,"recovery_key":item["key"]})
	target["history"]=history.slice(maxi(0,history.size()-20))
	var recent: Array=target.get("faceit_history",[])
	recent.append(own)
	recent.sort_custom(_entry_order)
	target["faceit_history"]=recent.slice(maxi(0,recent.size()-20))
	# Keep map and lifetime totals and the real scoreboard, but do not replay
	# past NPC life, contracts, qualifications or calendar rewards.
	var stats_result := r.duplicate(false)
	var human_index: int = item["human_index"]
	if human_index!=0:
		var stats_board: Array = r["scoreboard"].duplicate()
		stats_board.push_front(stats_board.pop_at(human_index))
		stats_result["scoreboard"]=stats_board
		stats_result["mvp_index"]=0 if int(r.get("mvp_index",-1))==human_index else -1
	stats_result["_recovery_key"]=item["key"]
	Stats.record(target,stats_result,day,stamp)
	return true

static func apply(c: Dictionary) -> int:
	if not has_candidates(c): return 0
	var rows: Array = c["recovery_faceit_results"]
	var receipts: Dictionary = c.get("faceit_recovery_receipts_v1",{}) if c.get("faceit_recovery_receipts_v1",{}) is Dictionary else {}
	var items: Array = []
	var unresolved: Array = []
	for row in rows:
		var item := _candidate(c,row)
		if item.is_empty(): unresolved.append(row)
		else: items.append(item)
	items.sort_custom(func(a,b): return int(a["stamp"])<int(b["stamp"]))
	var restored := 0
	var seen_results := {}
	var conflicts := {}
	for item in items:
		var key: String = item["key"]
		var result: Dictionary = item["result"]
		var signature := JSON.stringify([result["map"],result["our_score"],result["enemy_score"],result["scoreboard"],Snapshot.round_order(result),result["elo_delta"]]).sha256_text()
		if seen_results.has(key) and seen_results[key]!=signature: conflicts[key]=true
		seen_results[key]=signature
	for item in items:
		if receipts.has(item["key"]): continue
		if conflicts.has(item["key"]):
			unresolved.append(item["result"])
			continue
		if _already_present(c,item["target"],item):
			unresolved.append(item["result"])
			continue
		if not _credit(c,item):
			unresolved.append(item["result"])
			continue
		receipts[item["key"]]=true
		restored+=1
	if restored>0:
		c["recovery_faceit_results"]=unresolved
		c["faceit_recovery_receipts_v1"]=receipts
		c["faceit_recovery_last_count"]=restored
		print("FACEIT recovered %d previously uncredited matches; %d records retained for review." % [restored,unresolved.size()])
	return restored
