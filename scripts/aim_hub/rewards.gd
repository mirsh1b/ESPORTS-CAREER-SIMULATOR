extends "res://scripts/aim_hub/common.gd"

# Individual NPC prize earnings live in AIM Hub, not the user's bank or club budget.
# Persistent compact career totals. The recent experience window can expire
# without losing historical participation, earnings or personal records.
static func _cup_career_add(row: Dictionary,entry: Dictionary) -> void:
	row["entered"]=int(row.get("entered",0))+1
	row["titles"]=int(row.get("titles",0))+int(entry["champion"])
	row["finals"]=int(row.get("finals",0))+int(entry["finalist"])
	row["wins"]=int(row.get("wins",0))+int(entry["wins"])
	row["fees"]=int(row.get("fees",0))+int(entry["fee"])
	row["prizes"]=int(row.get("prizes",0))+int(entry["prize"])
	row["best_prize"]=maxi(int(row.get("best_prize",0)),int(entry["prize"]))
	if bool(entry["champion"]):
		row["largest_title"]=maxi(int(row.get("largest_title",0)),int(entry["entrants"]))

static func _cup_career_record(s: Dictionary,id: String,entry: Dictionary) -> void:
	if not s.get("cup_career") is Dictionary: s["cup_career"]={}
	var ledger: Dictionary=s["cup_career"]
	var book: Dictionary=ledger.get(id,{})
	var day := int(entry["day"])
	# One record per settled cup. The bracket's existing payout guard
	# provides the durable exactly-once boundary.
	book["since"]=mini(int(book.get("since",day)),day)
	var total: Dictionary=book.get("total",{})
	_cup_career_add(total,entry)
	book["total"]=total
	var months: Dictionary=book.get("months",{})
	var month := str(CupDates.month_bounds(day).x)
	var bucket: Dictionary=months.get(month,{})
	_cup_career_add(bucket,entry)
	months[month]=bucket
	book["months"]=months
	var modes: Dictionary=book.get("modes",{})
	var mode := str(entry["mode"])
	var mode_row: Dictionary=modes.get(mode,{})
	_cup_career_add(mode_row,entry)
	modes[mode]=mode_row
	book["modes"]=modes
	ledger[id]=book

# Read-only public competition statistics. No hidden motives or balances.
static func cup_career_report(c: Dictionary,id: String) -> Dictionary:
	if id.is_empty() or id.begins_with("npc_alt_"): return {}
	var book: Variant=c.get("aim_hub",{}).get("cup_career",{}).get(id,{})
	return book.duplicate(true) if book is Dictionary else {}

static func _remember_cup_experience(s: Dictionary,cup: Dictionary,day: int,paid_awards: Dictionary) -> void:
	if not cup.get("cup_entry_snapshot") is Dictionary: return
	var snapshot: Dictionary=cup["cup_entry_snapshot"]
	var champion := str(cup.get("champion",""))
	var roster: Array=cup.get("roster",[])
	if champion.is_empty() or not champion in roster: return
	var wins := {}
	var opponents := {}
	var finalists := {}
	var entrants := 0
	for raw in roster:
		if not str(raw).is_empty(): entrants+=1
	for result in cup.get("results",[]):
		if not result is Dictionary or bool(result.get("bye",false)) or bool(result.get("forfeit",false)): continue
		var winner := str(result.get("winner",""))
		var left := str(result.get("a",""))
		var right := str(result.get("b",""))
		if left.is_empty() or right.is_empty() or left==right or left.begins_with("npc_alt_") or right.begins_with("npc_alt_"): continue
		if winner!=left and winner!=right: continue
		if not left in roster or not right in roster: continue
		wins[winner]=int(wins.get(winner,0))+1
		for pair in [[left,right],[right,left]]:
			var entrant := str(pair[0])
			var played: Array=opponents.get(entrant,[])
			played.append({"id":str(pair[1]),"won":winner==entrant})
			opponents[entrant]=played
	# Finals count actual finalists even if the deciding pairing was a forfeit.
	for result in cup.get("results",[]):
		if not result is Dictionary or int(result.get("stage",-1))!=rounds_for(int(cup.get("capacity",8)))-1: continue
		for key in ["a","b"]:
			var finalist := str(result.get(key,""))
			if not finalist.is_empty() and finalist in roster: finalists[finalist]=true
	finalists[champion]=true
	var seen := {}
	var event := str(cup.get("id",""))+"/"+str(cup.get("seed",0))
	for raw in roster:
		var id := str(raw)
		if id.is_empty() or id.begins_with("npc_alt_") or seen.has(id): continue
		seen[id]=true
		var entry := {"event":event,"day":day,"mode":str(cup.get("mode","")),"fee":maxi(0,int(snapshot.get(id,0))),"prize":maxi(0,int(cup.get("prize",0) if id=="you" else paid_awards.get(id,0))),"wins":int(wins.get(id,0)),"champion":id==champion,"finalist":finalists.has(id),"entrants":entrants,"opponents":opponents.get(id,[])}
		if id=="you":
			var personal: Array=s.get("recent_cups",[]) if s.get("recent_cups",[]) is Array else []
			if personal.any(func(row): return row is Dictionary and str(row.get("event",""))==event): continue
			personal.push_front(entry)
			while personal.size()>12: personal.pop_back()
			s["recent_cups"]=personal
			_cup_career_record(s,id,entry)
			continue
		var stats: Dictionary=s["npc_stats"].get(id,{}) if s["npc_stats"].get(id,{}) is Dictionary else {}
		# An entrant eliminated by forfeit still has a real fee and outcome.
		Schema.fill(stats,{"played":0,"wins":0,"losses":0,"peak":int(s.get("npc_delta",{}).get(id,0))})
		var history: Array=stats.get("recent_cups",[]) if stats.get("recent_cups",[]) is Array else []
		if history.any(func(row): return row is Dictionary and str(row.get("event",""))==event): continue
		history.push_front(entry)
		_cup_career_record(s,id,entry)
		while history.size()>12: history.pop_back()
		stats["recent_cups"]=history
		s["npc_stats"][id]=stats

static func _award_npc_cup(c: Dictionary, cup: Dictionary) -> void:
	if bool(cup.get("npc_prizes_paid",false)):
		return
	var champion := str(cup.get("champion",""))
	if champion.is_empty():
		return
	var runner := ""
	for result in cup.get("results",[]):
		if result is Dictionary and int(result.get("stage",-1))==rounds_for(int(cup.get("capacity",8)))-1:
			runner = str(result["b"] if str(result["a"])==champion else result["a"])
			break
	var s := state(c)
	var awards := {champion:prize_for(cup,true)}
	if not runner.is_empty(): awards[runner] = prize_for(cup,false)
	if semifinal_prize(cup)>0:
		for result in cup.get("results",[]):
			if result is Dictionary and int(result.get("stage",-1))==rounds_for(int(cup.get("capacity",8)))-2:
				var loser := str(result["b"] if result["winner"]==result["a"] else result["a"])
				awards[loser] = semifinal_prize(cup)
	var paid_awards := {}
	for id in awards:
		if id.is_empty() or id=="you":
			continue
		var profile := World.profile(c,id)
		if profile.is_empty():
			continue
		var stats: Dictionary = s["npc_stats"].get(id,{}) if s["npc_stats"].get(id,{}) is Dictionary else {}
		Schema.fill(stats,{"played":0,"wins":0,"losses":0,"peak":rating(c,profile),"cup_prize":0,"cup_titles":0})
		var amount := int(awards[id])
		stats["cup_prize"] = int(stats["cup_prize"])+amount
		var wallet := _cup_wallet(c,id)
		if not wallet.is_empty():
			wallet["balance"] = int(wallet.get("balance",0))+amount
			wallet["prizes"] = int(wallet.get("prizes",0))+amount
			paid_awards[id]=amount
		stats["cup_titles"] = int(stats["cup_titles"])+int(id==champion)
		DailyProfile.cup(s,str(id),int(c.get("day",1)),id==champion,amount)
		s["npc_stats"][id] = stats
	_remember_cup_experience(s,cup,int(c.get("day",1)),paid_awards)
	cup["npc_prizes_paid"] = true

static func _finish_cup(c: Dictionary, status: String, prize: int, continuing: bool=false) -> void:
	var s: Dictionary = c["aim_hub"]
	var cup: Dictionary = s["cup"]
	# A repeated completion callback must not credit the human twice.
	if bool(cup.get("human_settled",false)): return
	var before_income := Memories.income(c)
	cup["status"] = status
	if int(cup.get("format_version",0))==EVENING_VERSION and not continuing:
		_release_participants(c,cup,[],_stamp(c) if cup.get("clocked",false) else _stamp(c)+15)
		for key in ["clock_slots","clock_tasks","awaiting_round","next_round_at"]: cup.erase(key)
	cup["prize"] = prize
	_award_npc_cup(c,cup)
	s["prize"] = int(s["prize"]) + prize
	if prize > 0:
		var pro := Pro.state(c)
		pro["balance"] = int(pro["balance"]) + prize
	Memories.income_changed(c,before_income)
	if status == "CHAMPION":
		s["titles"] = int(s["titles"]) + 1
	DailyProfile.cup(s,"you",int(c.get("day",1)),status=="CHAMPION",prize)
	cup["human_settled"]=true
	for reg in s.get("daily_cups",[])+[s.get("registration",{})]:
		if reg.get("status","")=="STARTED" and reg.get("roster",[]).has("you") and int(cup.get("seed",-1))==int(reg.get("seed",-2)):
			reg["status"] = "FINISHED"
			reg["bracket"] = cup.duplicate(true)
	s["cups"].push_front(cup.duplicate(true))
	while s["cups"].size() > 12:
		s["cups"].pop_back()
