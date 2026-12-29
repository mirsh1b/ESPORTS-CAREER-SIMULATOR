extends RefCounted
const Special = preload("res://scripts/special_npc.gd")

# Account-local rival records reuse the existing FACEIT social ledger. Career
# milestones belong to the save itself, not to an alternate FACEIT account.
const MILESTONES := ["FIRST_CONTRACT","FIRST_TROPHY","FIRST_PRO_WIN","WORLD_TOP20","MILLION","MAJOR"]

static func dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func array(value: Variant) -> Array:
	return value if value is Array else []

static func rivals(s: Dictionary, result: Dictionary, day: int, personalities: Dictionary) -> void:
	var records := dictionary(s.get("rivals"))
	s["rivals"] = records
	var board := array(result.get("scoreboard"))
	var own := -1
	for i in range(board.size()):
		if str(dictionary(board[i]).get("id","")) == "you":
			own = i
			break
	var kills := {}
	var deaths := {}
	var has_ledger := false
	for raw_round in array(result.get("rounds")):
		for raw_event in array(dictionary(raw_round).get("events")):
			var event := dictionary(raw_event)
			if str(event.get("type","")) != "kill": continue
			var actor := int(event.get("actor",-1))
			var target := int(event.get("target",-1))
			if actor < 0 or target < 0 or actor >= board.size() or target >= board.size() or actor == target: continue
			has_ledger = true
			if own < 0: continue
			if actor == own:
				var id := str(dictionary(board[target]).get("id",""))
				kills[id] = int(kills.get(id,0))+1
			elif target == own:
				var id := str(dictionary(board[actor]).get("id",""))
				deaths[id] = int(deaths.get(id,0))+1
	var notes: Array = []
	var seen := {}
	var won := bool(result.get("won",false))
	for raw in array(dictionary(result.get("lobby")).get("theirs")):
		var p := dictionary(raw)
		var id := str(p.get("id",""))
		if id.is_empty() or id == "you" or seen.has(id): continue
		seen[id] = true
		var r := dictionary(records.get(id))
		var before := int(r.get("streak",0))
		r["played"] = int(r.get("played",0))+1
		r["wins"] = int(r.get("wins",0))+int(won)
		r["name"] = str(p.get("name",id))
		r["last_day"] = day
		r["streak"] = maxi(0,before)+1 if won else mini(0,before)-1
		var k := int(kills.get(id,0))
		var d := int(deaths.get(id,0))
		var known := has_ledger and own >= 0
		if known:
			r["kills"] = int(r.get("kills",0))+k
			r["deaths"] = int(r.get("deaths",0))+d
			r["tracked"] = int(r.get("tracked",0))+1
		var entry := {"day":day,"map":str(result.get("map","")),"score":"%d:%d"%[int(result.get("our_score",0)),int(result.get("enemy_score",0))],"won":won,"known":known,"kills":k,"deaths":d}
		# One non-intrusive remark across the account per seven days at most.
		if not Special.is_identity(id) and int(r["played"]) >= 3 and notes.is_empty() and day-int(s.get("rival_remark_day",-10000)) >= 7 and not id in array(s.get("blocked")) and not id in array(s.get("muted")):
			var kind := ""
			if won and before <= -2: kind = "REVENGE"
			elif known and k-d >= 3: kind = "RESPECT"
			elif known and d-k >= 3 and str(personalities.get(id,"")) == "TOXIC": kind = "TEASE"
			elif int(r["played"]) == 3: kind = "FAMILIAR"
			if not kind.is_empty():
				entry["remark"] = kind
				var news_card := preload("res://scripts/news_event_snapshot.gd").match_card(result)
				if not news_card.is_empty(): entry["news_match"]=news_card
				notes.append({"id":id,"name":r["name"],"kind":kind})
				s["rival_remark_day"] = day
		if Special.is_identity(id) and not won and int(result.get("enemy_score",0))>int(result.get("our_score",0)) and not id in array(s.get("blocked")) and not id in array(s.get("muted")):
			entry["remark"]=Special.REMARK
			notes.append({"id":id,"name":r["name"],"kind":Special.REMARK})
		var recent := array(r.get("recent"))
		recent.append(entry)
		r["recent"] = recent
		records[id] = r
	result["rival_notes"] = notes

static func rivalry_status(s: Dictionary, id: String, day: int) -> String:
	var r := dictionary(dictionary(s.get("rivals")).get(id))
	if int(r.get("played",0)) < 3: return "ENCOUNTER"
	if id in array(s.get("blocked")): return "BLOCKED"
	if id in array(s.get("friends")): return "FRIEND"
	if day-int(r.get("last_day",day)) > 90: return "DORMANT"
	var bond := dictionary(dictionary(s.get("bonds")).get(id))
	if int(bond.get("tension",0)) >= 35 or int(dictionary(s.get("relationships")).get(id,0)) <= -4: return "TENSE"
	if int(bond.get("trust",40)) >= 55: return "RESPECT"
	return "RIVAL"

static func museum(c: Dictionary) -> Dictionary:
	var m := dictionary(c.get("career_museum"))
	m["unlocked"] = dictionary(m.get("unlocked"))
	m["best"] = dictionary(m.get("best"))
	c["career_museum"] = m
	return m

static func unlock(c: Dictionary, key: String, day: int, detail: String) -> void:
	if not key in MILESTONES: return
	var entries: Dictionary = museum(c)["unlocked"]
	if not entries.has(key): entries[key] = {"day":maxi(0,day),"detail":detail}

static func best(c: Dictionary, row: Dictionary) -> void:
	var rating := float(row.get("rating",-1.0))
	if not is_finite(rating) or rating < 0.0: return
	var m := museum(c)
	var old: Dictionary = m["best"]
	if rating > float(old.get("rating",-1.0)) or (is_equal_approx(rating,float(old.get("rating",-1.0))) and int(row.get("kills",-1)) > int(old.get("kills",-1))):
		m["best"] = row.duplicate(true)

static func match_result(c: Dictionary, result: Dictionary, source: String) -> void:
	if array(result.get("rounds")).is_empty(): return
	for raw in array(result.get("scoreboard")):
		var p := dictionary(raw)
		if str(p.get("id","")) != "you": continue
		var side := int(p.get("team",0))
		var a := int(result.get("our_score",0))
		var b := int(result.get("enemy_score",0))
		best(c,{"day":int(c.get("day",1)),"source":source,"map":str(result.get("map","")),"rating":float(p.get("rating",-1.0)),"kills":int(p.get("kills",-1)),"deaths":int(p.get("deaths",-1)),"score":"%d:%d"%([a,b] if side==0 else [b,a])})
		preload("res://scripts/grani/rounds.gd").record(c,result,source,result.scoreboard.find(raw))
		if source == "FACEIT" and bool(result.get("won",false)):
			for raw_enemy in array(dictionary(result.get("lobby")).get("theirs")):
				var enemy := dictionary(raw_enemy)
				if not str(enemy.get("club","")).is_empty() and not str(enemy.get("id","")).begins_with("npc_alt_"):
					unlock(c,"FIRST_PRO_WIN",int(c.get("day",1)),"%s · %s"%[enemy.get("name",""),enemy["club"]])
					break
		break

static func income(c: Dictionary) -> int:
	var p := dictionary(c.get("pro_career"))
	var aim := dictionary(c.get("aim_hub"))
	var monthly_faceit := dictionary(c.get("monthly_faceit_ladder"))
	var cybershoke := dictionary(c.get("cybershoke"))
	var dm_awards := dictionary(cybershoke.get("season_awards"))
	var dm_earned := int(dictionary(dm_awards.get("earned")).get("you",0))
	return int(p.get("earned",0))+int(p.get("win_bonuses",0))+int(p.get("darknet_service_earned",0))+int(dictionary(c.get("tournaments")).get("player_prize",0))+int(dictionary(c.get("career_museum")).get("amateur_income",0))+int(aim.get("prize",0))+int(monthly_faceit.get("income",0))+int(monthly_faceit.get("global_income",0))+dm_earned

static func income_changed(c: Dictionary, before: int) -> void:
	if before < 1000000 and income(c) >= 1000000: unlock(c,"MILLION",int(c.get("day",1)),"$1,000,000")

static func legacy(c: Dictionary, main_data: Dictionary) -> Dictionary:
	var p := dictionary(c.get("pro_career"))
	var tournament := dictionary(c.get("tournaments"))
	var honors := dictionary(dictionary(dictionary(c.get("annual_awards")).get("honors")).get("you"))
	if int(p.get("highest_tier",-1)) >= 0 or not dictionary(p.get("contract")).is_empty(): unlock(c,"FIRST_CONTRACT",0,"")
	if int(tournament.get("player_titles",0))+int(dictionary(p.get("amateur")).get("titles",0))+int(honors.get("titles",0)) > 0: unlock(c,"FIRST_TROPHY",0,"")
	if int(honors.get("top20",0)) > 0: unlock(c,"WORLD_TOP20",0,"")
	if income(c) >= 1000000: unlock(c,"MILLION",0,"$1,000,000")
	for raw in array(main_data.get("match_archive")):
		var row := dictionary(raw)
		best(c,{"day":int(row.get("day",0)),"source":"FACEIT","map":str(row.get("map","")),"rating":float(row.get("rating",-1.0)),"kills":int(row.get("kills",-1)),"deaths":int(row.get("deaths",-1)),"score":str(row.get("score",""))})
	var faceit_best := float(dictionary(main_data.get("stats_totals")).get("best_rating",0.0))
	if faceit_best > 0.0: best(c,{"day":0,"source":"FACEIT","rating":faceit_best})
	var pro_best := float(p.get("best_rating",0.0))
	if pro_best > 0.0: best(c,{"day":0,"source":"OFFICIAL","rating":pro_best})
	return museum(c)
