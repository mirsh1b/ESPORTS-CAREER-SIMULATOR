extends RefCounted
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
# Compact account-level totals; the rolling last 20 rows are not lifetime data.
const COUNTERS := ["kills","deaths","assists","damage","headshots","multi","kas"]
static func _valid_row(row: Dictionary) -> bool:
	if not row.get("map") is String or str(row["map"]).is_empty() or not row.get("won") is bool: return false
	if not RatingV2.valid_count(row.get("rounds"),1000000.0) or int(row["rounds"])<=0: return false
	var rounds:=int(row["rounds"])
	if not RatingV2.valid_count(row.get("kills"),5.0*rounds) or not RatingV2.valid_count(row.get("deaths"),rounds): return false
	if not RatingV2.valid_number(row.get("rating")) or not RatingV2.valid_count(row.get("damage")): return false
	for key in ["assists","headshots","multi","kas"]:
		var limit:=5.0*rounds if key=="assists" else (float(row["kills"]) if key=="headshots" else float(rounds))
		if row.has(key) and not RatingV2.valid_count(row[key],limit): return false
	return true

# One per accepted 5v5 board. Batch._valid_result verified the score,
# rounds and rules. Historical rows still parse their own recorded scores.
class LiveTotals:
	var rounds_won: Array[int]
	var scores: Array[String]
	var overtime: int

	func _init(result: Dictionary) -> void:
		rounds_won=[int(result["our_score"]),int(result["enemy_score"])]
		scores=["%d:%d"%[rounds_won[0],rounds_won[1]],"%d:%d"%[rounds_won[1],rounds_won[0]]]
		overtime=int(result["rounds"].size()>MatchFormat.regulation(MatchFormat.version_of(result)))

static func _add(s: Dictionary,row: Dictionary,live: LiveTotals=null) -> void:
	if not _valid_row(row): return
	var map_name:=str(row["map"])
	if map_name.is_empty(): return
	var bucket: Dictionary=s["map_stats"].get(map_name,{})
	var won_rounds:=0
	var overtime:=0
	if live!=null:
		won_rounds=live.rounds_won[int(row["team"])]
		overtime=live.overtime
	else:
		var scores:=str(row.get("score","")).split(":")
		if scores.size()==2 and scores[0].is_valid_int() and scores[1].is_valid_int() and int(scores[0])>=0 and int(scores[1])>=0 and int(scores[0])+int(scores[1])==int(row["rounds"]):
			won_rounds=int(scores[0])
		overtime=int(int(row["rounds"])>MatchFormat.regulation(MatchFormat.version_of(row)))
	for b in [s["stats_totals"],bucket]:
		RatingV2.record_rating(b,row)
		b["matches"]=int(b.get("matches",0))+1
		b["wins"]=int(b.get("wins",0))+int(bool(row["won"]))
		b["rounds"]=int(b.get("rounds",0))+int(row["rounds"])
		b["round_wins"]=int(b.get("round_wins",0))+won_rounds
		b["overtimes"]=int(b.get("overtimes",0))+overtime
		for key in COUNTERS: b[key]=int(b.get(key,0))+int(row.get(key,0))
		b["rating_sum"]=float(b.get("rating_sum",0.0))+float(row["rating"])
		b["best_kills"]=maxi(int(b.get("best_kills",0)),int(row["kills"]))
		b["best_rating"]=maxf(float(b.get("best_rating",0)),float(row["rating"]))
	s["map_stats"][map_name]=bucket

static func snapshot(record: Dictionary) -> Dictionary:
	var payload: Dictionary=record.get("faceit_account_payload",{})
	if payload.get("stats_totals",{}).get("matches",0)>0:
		return {"stats_totals":payload["stats_totals"],"map_stats":payload.get("map_stats",{}),"streak":int(payload.get("streak",0))}
	if record.get("faceit_detailed_stats") is Dictionary: return record["faceit_detailed_stats"]
	var s: Dictionary={"stats_totals":{},"map_stats":{},"streak":0}
	for row in record.get("history",[]):
		if not row is Dictionary: continue
		_add(s,row)
		if row.has("won"): s["streak"]=maxi(0,int(s["streak"]))+1 if bool(row["won"]) else mini(0,int(s["streak"]))-1
	return s

static func record_match(record: Dictionary,entry: Dictionary,delta: int,live: LiveTotals=null) -> void:
	var s:=snapshot(record)
	_add(s,entry,live)
	if entry.has("won"): s["streak"]=maxi(0,int(s["streak"]))+1 if bool(entry["won"]) else mini(0,int(s["streak"]))-1
	if record.has("faceit_account_payload"):
		var payload: Dictionary=record["faceit_account_payload"]
		payload.merge(s,true)
		# Transferred accounts keep the same bounded match archive as the hero.
		if _valid_row(entry):
			var archive: Array=payload.get("match_archive",[])
			var brief:=entry.duplicate(true)
			brief["number"]=int(record["matches"])
			brief["elo"]=int(record["elo"])
			brief["delta"]=int(entry.get("elo_delta_actual",delta))
			brief["adr"]=float(entry.get("damage",0))/maxf(1.0,float(entry.get("rounds",0)))
			brief["opponent"]=""
			archive.append(brief)
			if archive.size()>200: archive.pop_front()
			payload["match_archive"]=archive
	else: record["faceit_detailed_stats"]=s
