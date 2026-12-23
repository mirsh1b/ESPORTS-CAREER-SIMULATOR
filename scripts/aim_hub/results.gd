extends "res://scripts/aim_hub/common.gd"

const Duel = preload("res://scripts/aim_hub/duel.gd")
const Money = preload("res://scripts/aim_hub/money.gd")
const Ranked = preload("res://scripts/aim_hub/ranked.gd")

static func _remember(c: Dictionary, result: Dictionary, ranked: bool) -> void:
	var s := state(c)
	result["day"] = int(c["day"])
	result["ranked"] = ranked
	result["a_name"] = str(c.get("player_name","You"))
	var won := bool(result["won"])
	var mode: String = result["mode"]
	var stats: Dictionary = s["mode_stats"].get(mode, {}) if s["mode_stats"].get(mode,{}) is Dictionary else {}
	Schema.fill(stats,{"played":0,"wins":0})
	stats["played"] = int(stats["played"]) + 1
	stats["wins"] = int(stats["wins"]) + int(won)
	s["mode_stats"][mode] = stats
	s["played"] = int(s["played"]) + 1
	s["wins"] = int(s["wins"]) + int(won)
	s["losses"] = int(s["losses"]) + int(not won)
	s["streak"] = maxi(0, int(s["streak"])) + 1 if won else mini(0, int(s["streak"])) - 1
	s["serial"] = int(s["serial"]) + 1
	result["elo_delta"] = 0
	if ranked:
		var opponent := World.profile(c, str(result["b"]))
		var old := int(s["elo"])
		var expected := 1.0 / (1.0 + pow(10.0, float(rating(c, opponent) - old) / 400.0))
		var delta := roundi(32.0 * (float(int(won)) - expected))
		s["elo"] = clampi(old + delta, 0 if int(s["rating_version"])>=RATING_VERSION else 100, 4000)
		s["ranked_played"] = int(s["ranked_played"])+1
		result["elo_delta"] = int(s["elo"]) - old
		_record_npc(c,opponent,not won,-delta if int(s["rating_version"])>=RATING_VERSION else -int(result["elo_delta"]),result,false)
		Monthly.record(c,result,"you",str(c.get("player_name","You")),str(opponent["id"]),str(opponent["name"]))
		Attributes.practice_aim(opponent,mode,int(c["day"]))
		Form.update(opponent,"AIM_DUEL",int(c["day"]),1.0+float(int(result["enemy_score"])-int(result["our_score"]))/26.0,not won,result["rounds"].size(),true)
		s["peak"] = maxi(int(s["peak"]), int(s["elo"]))
	DailyProfile.duel(s,"you",int(result["day"]),mode,won,maxi(int(s["elo"]),int(s["elo"])-int(result["elo_delta"])))
	s["history"].push_front(result.duplicate(true))
	# Keep every recorded personal duel. The separate community feed stays bounded.
	Attributes.practice_aim(c,mode,int(c["day"]))
	Form.update(c, "AIM_DUEL", int(c["day"]), 1.0 + float(int(result["our_score"]) - int(result["enemy_score"])) / 26.0, won, result["rounds"].size())

static func prepare_ranked_session(c: Dictionary,id: String,mode: String,seed_value: int) -> Dictionary:
	if not mode in MODES or id=="you" or Injuries.blocked(c,int(c.get("day",1))): return {}
	if Ranked.ranked_wait(c)>0 or Ranked.ranked_wait(c,id)>0: return {}
	var pending := Ranked.ranked_offer(c)
	if not pending.is_empty():
		if str(pending.id)!=id: return {}
		mode=str(pending.mode)
	elif state(c).has("ranked_draw"):
		# Stale pairing. The player/coach must rematch, keeping the draw.
		return {}
	else:
		# Compatibility with old direct ranked callers. A caller-provided
		# weapon never becomes a new ranked selection.
		var rng := RandomNumberGenerator.new()
		rng.seed=seed_value ^ 0x41D97
		mode=Ranked.draw_ranked_mode(rng)
	var p := World.profile(c,id)
	if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id) or Rules.is_blocked(c,id) or id in World.live_ids(c) or not Activity.can_train_aim(c,p,int(c.get("day",1)),int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))): return {}
	var session: Dictionary = Duel.create_duel_session(c,p,mode,seed_value)
	session["session_kind"] = "RANKED"
	if not pending.is_empty(): session["ranked_ticket"]=int(pending.ticket)
	return session

static func settle_ranked_session(c: Dictionary,session: Dictionary) -> Dictionary:
	if str(session.get("session_kind",""))!="RANKED" or bool(session.get("_settled",false)): return {}
	var result: Dictionary = Duel.duel_result(session)
	if result.is_empty() or World.profile(c,str(result["b"])).is_empty(): return {}
	session["_settled"]=true
	_remember(c,result,true)
	return result

static func ranked(c: Dictionary,id: String,mode: String,seed_value: int) -> Dictionary:
	var session: Dictionary = prepare_ranked_session(c,id,mode,seed_value)
	if session.is_empty(): return {}
	if session.has("ranked_ticket") and not Ranked.take_ranked(c,int(session.ranked_ticket)): return {}
	Duel._play_session_to_end(session)
	return settle_ranked_session(c,session)

# Direct challenges are deliberately unranked: consenting to a rematch
# cannot be used to select opponents for repeated Elo farming.
static func prepare_challenge_session(c: Dictionary,id: String,seed_value: int) -> Dictionary:
	if not Rules.duel_offer_reason(c,id).is_empty() or Injuries.blocked(c,int(c.get("day",1))): return {}
	var p := World.profile(c,id)
	if p.is_empty(): return {}
	var social: Dictionary = Rules.social(c)
	var mode := str(social["duel_offers"][id].get("mode","RIFLE"))
	if not mode in MODES: return {}
	var session: Dictionary = Duel.create_duel_session(c,p,mode,seed_value)
	session["session_kind"] = "CHALLENGE"
	session["challenge_id"] = id
	return session

static func settle_challenge_session(c: Dictionary,session: Dictionary) -> Dictionary:
	if str(session.get("session_kind",""))!="CHALLENGE" or bool(session.get("_settled",false)): return {}
	var id := str(session.get("challenge_id",session.get("b","")))
	var p := World.profile(c,id)
	var result: Dictionary = Duel.duel_result(session)
	if p.is_empty() or result.is_empty(): return {}
	session["_settled"]=true
	result["friendly_challenge"] = true
	result["a_name"] = str(c.get("player_name","You"))
	Rules.close_duel_offer(c,id,"PLAYED")
	var social: Dictionary = Rules.social(c)
	social["opponent_contact_until"][id] = int(c.get("day",1))+3
	_remember(c,result,false)
	_record_npc(c,p,not bool(result["won"]),0,result,false)
	_cup_load(p,result,false,int(c["day"]))
	return result

static func play_challenge(c: Dictionary,id: String,seed_value: int) -> Dictionary:
	var session: Dictionary = prepare_challenge_session(c,id,seed_value)
	if session.is_empty(): return {}
	Duel._play_session_to_end(session)
	return settle_challenge_session(c,session)

static func prepare_money_session(c: Dictionary,seed_value: int) -> Dictionary:
	var offer := Money.money_offer(c)
	if offer.is_empty(): return {}
	var id := str(offer["id"])
	var p := World.profile(c,id)
	if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id) or Rules.is_blocked(c,id) or id in World.live_ids(c) or not Activity.can_train_aim(c,p,int(c["day"]),int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))): return {}
	var session: Dictionary = Duel.create_duel_session(c,p,str(offer["mode"]),seed_value)
	if session.is_empty(): return {}
	session["session_kind"] = "MONEY"
	session["money_offer"] = offer.duplicate(true)
	return session

static func settle_money_session(c: Dictionary,session: Dictionary) -> Dictionary:
	if str(session.get("session_kind",""))!="MONEY" or bool(session.get("_settled",false)): return {}
	var offer: Dictionary = session.get("money_offer",{})
	var id := str(offer.get("id",session.get("b","")))
	var stake := int(offer.get("stake",0))
	var p := World.profile(c,id)
	var result: Dictionary = Duel.duel_result(session)
	if p.is_empty() or result.is_empty() or not Money._money_settle(c,"you",id,stake,bool(result["won"])): return {}
	session["_settled"]=true
	result["money_stake"] = stake
	result["money_profit"] = stake*(1 if result["won"] else -1)
	result["friendly_challenge"] = true
	result["a_name"] = str(c.get("player_name","You"))
	_record_npc(c,p,not bool(result["won"]),0,result,false)
	_cup_load(p,result,false,int(c["day"]))
	state(c)["money_offer"] = {}
	_remember(c,result,false)
	return result

static func play_money(c: Dictionary,seed_value: int) -> Dictionary:
	var session: Dictionary = prepare_money_session(c,seed_value)
	if session.is_empty(): return {}
	Duel._play_session_to_end(session)
	return settle_money_session(c,session)
