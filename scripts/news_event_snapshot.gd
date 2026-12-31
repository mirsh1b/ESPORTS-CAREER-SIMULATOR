extends RefCounted
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")
# Compact immutable snapshots of settled results. No simulated replay, no
# live profile lookup, no RNG, and no copies of the round-event ledger.
static func match_card(result: Dictionary) -> Dictionary:
	var board = result.get("scoreboard",[])
	if not board is Array or board.size()!=10: return {}
	var rows: Array = []
	var ids := {}
	var sides := [0,0]
	for raw in board:
		if not raw is Dictionary: return {}
		if not raw.get("id") is String or not RatingV2.valid_count(raw.get("team"),1.0): return {}
		var id := str(raw["id"]).left(128)
		var side := int(raw["team"])
		if id.is_empty() or ids.has(id): return {}
		ids[id]=true
		sides[side]+=1
		var p := {"id":id.left(128),"name":str(raw.get("name",id)).left(100),"team":side}
		for key in ["kills","deaths","assists","rating","damage","headshots","rounds","kas","rating_model_version","impact_points","team_points","objective_points","elo","elo_at_start","elo_external_delta","elo_before","elo_after","elo_delta","elo_delta_actual","role","grief_target","grief_target_name","grief_round","griefed_by","griefed_by_name"]:
			var v = raw.get(key)
			if key=="rating_model_version": continue
			if key in ["role","grief_target","grief_target_name","griefed_by","griefed_by_name"]:
				if v is String: p[key]=v.left(80)
			elif key in ["elo_delta","elo_delta_actual","elo_external_delta"]:
				if (v is int or v is float) and is_finite(float(v)): p[key]=v
			elif RatingV2.valid_number(v): p[key]=v
		if raw.has("rating_model_version"): p["rating_model_version"]=RatingV2.recorded_version(raw)
		elif result.has("rating_model_version"): p["rating_model_version"]=RatingV2.recorded_version(result)
		var match_lobby: Variant=result.get("lobby",{})
		var public_tag:=str(raw.get("club_at_match",""))
		if public_tag.is_empty() and match_lobby is Dictionary:
			var chat: Variant=match_lobby.get("_faceit_chat_v1",{})
			if chat is Dictionary:
				var stamp: Variant=chat.get(id,{})
				if stamp is Dictionary: public_tag=str(stamp.get("public_club",""))
		if not public_tag.is_empty() and not id.begins_with("npc_alt_"):
			p["club_at_match"]=public_tag.left(32)
		rows.append(p)
	if sides!=[5,5]: return {}
	if not RatingV2.valid_count(result.get("our_score"),1000000.0) or not RatingV2.valid_count(result.get("enemy_score"),1000000.0): return {}
	var a := int(result["our_score"])
	var b := int(result["enemy_score"])
	var card := {"map":str(result.get("map","")).left(40),"our_score":a,"enemy_score":b,"scoreboard":rows}
	card.merge(MatchParties.capture(result,rows))
	if result.get("combat_rollback_v1",false)==true: card["combat_rollback_v1"]=true
	if result.has("combat_flow_version"):
		card["combat_flow_version"] = int(result["combat_flow_version"])
	var lobby: Variant=result.get("lobby",{})
	if lobby is Dictionary:
		var started: Variant=lobby.get("match_start",-1)
		if (started is int or started is float) and is_finite(float(started)) and floorf(float(started))==float(started) and float(started)>=0.0 and float(started)<1000000000.0:
			card["started_at"]=int(started)
	if RatingV2.valid_count(result.get("overtime_rules_version"),3.0) and int(result["overtime_rules_version"])>=1: card["overtime_rules_version"] = int(result["overtime_rules_version"])
	if result.has("rating_model_version"): card["rating_model_version"] = RatingV2.recorded_version(result)
	var mvp: Variant=result.get("mvp_index",-1)
	if RatingV2.valid_count(mvp,float(rows.size()-1)) and a+b>0 and (not result.has("mvp") or (result["mvp"] is String and not str(result["mvp"]).is_empty())):
		card["mvp_id"]=str(rows[int(mvp)]["id"])
	elif result.get("mvp_id") is String and not str(result["mvp_id"]).is_empty():
		# Retain a recorded identity even if its row is unavailable. The UI
		# must not silently crown a different player in a damaged archive.
		card["mvp_id"]=str(result["mvp_id"]).left(128)
	return card

# Keep only one character per real round, not the event ledger.
static func round_order(result: Dictionary) -> String:
	if not RatingV2.valid_count(result.get("our_score"),1000000.0) or not RatingV2.valid_count(result.get("enemy_score"),1000000.0): return ""
	var order := str(result.get("round_order",""))
	if order.is_empty():
		var rounds: Variant=result.get("rounds",[])
		if not rounds is Array: return ""
		for r in rounds:
			if not r is Dictionary: return ""
			var winner := str(r.get("winner",""))
			if winner not in ["YOU","OPPONENT"]: return ""
			order+="A" if winner=="YOU" else "B"
	if order.length()!=int(result.get("our_score",-1))+int(result.get("enemy_score",-1)): return ""
	if order.count("A")!=int(result.get("our_score",-1)) or order.count("B")!=int(result.get("enemy_score",-1)): return ""
	return order

static func cup_card(cup: Dictionary) -> Array:
	var result := []
	var matches = cup.get("matches",[])
	if not matches is Array: return result
	for raw in matches.slice(0,12):
		if not raw is Dictionary or not raw.has("a") or not raw.has("b"): continue
		var series := {"a":str(raw["a"]).left(80),"b":str(raw["b"]).left(80),"a_maps":int(raw.get("a_maps",0)),"b_maps":int(raw.get("b_maps",0)),"final":bool(raw.get("final",false)),"maps":[]}
		var maps = raw.get("maps",[])
		if maps is Array:
			for m in maps.slice(0,5):
				if m is Dictionary and m.has("map") and m.has("a") and m.has("b"):
					series["maps"].append({"map":str(m["map"]).left(40),"a":int(m["a"]),"b":int(m["b"]),"overtime_rules_version":int(m.get("overtime_rules_version",2))})
		result.append(series)
	return result

static func year_card(top: Variant) -> Array:
	var result := []
	if not top is Array: return result
	for raw in top.slice(0,20):
		if not raw is Dictionary or not raw.has("rank") or not raw.has("name"): continue
		var p := {"rank":int(raw["rank"]),"name":str(raw["name"]).left(100),"id":str(raw.get("id","")).left(128)}
		if raw.has("rating"): p["rating"]=float(raw["rating"])
		result.append(p)
	return result

# Old background simulations retain the same engine seed, day, map and
# original team on each participant's history entry. Reassemble only a complete,
# unambiguous ten-person scoreboard. Never infer from score/map alone.
static func legacy_match(c: Dictionary,story: Dictionary) -> Dictionary:
	var m: Dictionary=story.get("data",{})
	if not m.has("seed") or not m.has("engine_version") or not m.has("team") or not m.has("day") or not m.has("map"): return {}
	var score := str(m.get("score","")).split(":")
	var side := int(m["team"])
	if score.size()!=2 or not score[0].is_valid_int() or not score[1].is_valid_int() or side not in [0,1]: return {}
	var a := int(score[side])
	var b := int(score[1-side])
	var rows := []
	var ids := {}
	var found := false
	for p in c.get("faceit_players",[]):
		if not p is Dictionary: continue
		for e in p.get("history",[]):
			if not e is Dictionary or not e.has("seed") or not e.has("engine_version"): continue
			if int(e["seed"])!=int(m["seed"]) or int(e["engine_version"])!=int(m["engine_version"]) or int(e.get("day",-1))!=int(m["day"]) or str(e.get("map",""))!=str(m["map"]): continue
			var team := int(e.get("team",-1))
			var id := str(e.get("id",""))
			if team not in [0,1] or id.is_empty() or ids.has(id): return {}
			var expected := "%d:%d"%[a,b] if team==0 else "%d:%d"%[b,a]
			if str(e.get("score",""))!=expected: return {}
			ids[id]=true
			rows.append(e)
			if id==str(story.get("id","")):
				if int(e.get("kills",-1))!=int(m.get("kills",-2)) or team!=side: return {}
				found=true
	if not found: return {}
	return match_card({"map":m["map"],"our_score":a,"enemy_score":b,"scoreboard":rows})
