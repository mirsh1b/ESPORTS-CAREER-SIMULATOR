extends "res://scripts/aim_hub/common.gd"

const CupMatches = preload("res://scripts/aim_hub/cup_matches.gd")
const Duel = preload("res://scripts/aim_hub/duel.gd")
const Ladder = preload("res://scripts/aim_hub/ladder.gd")
const Money = preload("res://scripts/aim_hub/money.gd")
const Motivation = preload("res://scripts/aim_hub/motivation.gd")
const NpcDuels = preload("res://scripts/aim_hub/npc_duels.gd")
const Ranked = preload("res://scripts/aim_hub/ranked.gd")
const Registration = preload("res://scripts/aim_hub/registration.gd")
const Results = preload("res://scripts/aim_hub/results.gd")
const Rewards = preload("res://scripts/aim_hub/rewards.gd")
const Tournament = preload("res://scripts/aim_hub/tournament.gd")

const DuelTask = Duel.DuelTask

static func cup_match(c: Dictionary,prepared_result: Dictionary = {}) -> Dictionary:
	if Injuries.blocked(c,int(c.get("day",1))): return {}
	Tournament.expire(c)
	var cup: Dictionary = state(c)["cup"]
	if cup.get("status", "") != "ACTIVE" or not CupMatches._prepared_cup_valid(cup,prepared_result):
		return {}
	if cup.get("clocked",false):
		if cup.get("awaiting_round",false) or prepared_result.is_empty(): return {}
		if not is_final(cup): return Tournament._clock_human(c,cup,prepared_result)
		prepared_result=prepared_result.duplicate()
		prepared_result["end_stamp"]=_stamp(c)
		prepared_result["start_stamp"]=_stamp(c)-Activity.AIM_WARMUP-prepared_result["rounds"].size()*Activity.AIM_ROUND
	if is_final(cup):
		return _play_final_map(c,cup,prepared_result)
	var remaining: Array = cup["remaining"]
	var stage := int(cup["stage"])
	var winners: Array = []
	var own := {}
	for i in range(0, remaining.size(), 2):
		var a_id := str(remaining[i])
		var b_id := str(remaining[i+1])
		if a_id.is_empty() or b_id.is_empty():
			winners.append(CupMatches._record_bye(cup,a_id,b_id,stage))
			continue
		var a: Dictionary = c if a_id == "you" else World.profile(c, a_id)
		var b: Dictionary = c if b_id=="you" else World.profile(c,b_id)
		if a.is_empty() or b.is_empty():
			Rewards._finish_cup(c, "EXPIRED", 0)
			return {}
		var result: Dictionary = prepared_result.duplicate(true) if not prepared_result.is_empty() and str(prepared_result.get("a",""))==a_id and str(prepared_result.get("b",""))==b_id else Duel.simulate(a,b,str(cup["mode"]),int(cup["seed"])+stage*100+i)
		result["a_name"] = str(a.get("name",a.get("player_name",a_id)))
		result["ranked"] = false
		cup["results"].append({"stage": stage, "a": a_id, "b": b_id, "score": "%d:%d" % [result["our_score"], result["enemy_score"]], "winner": a_id if result["won"] else b_id,"best_of":1,"rounds":result["rounds"].duplicate()})
		winners.append(a_id if result["won"] else b_id)
		if a_id!="you":
			CupMatches._record_cup_map(c,a,result,true)
		if b_id!="you":
			CupMatches._record_cup_map(c,b,result,false)
		if a_id=="you" or b_id=="you":
			own = _own_result(result,a,a_id,b_id)
	if not own.is_empty():
		Results._remember(c, own, false)
	cup["remaining"] = winners
	cup["stage"] = stage + 1
	if int(cup.get("format_version",0))==EVENING_VERSION:
		_release_participants(c,cup,winners,_stamp(c)+15)
	if winners.size() == 1:
		cup["champion"] = winners[0]
		Rewards._finish_cup(c, "CHAMPION" if winners[0] == "you" else "ELIMINATED", prize_for(cup,winners[0]=="you"))
	elif not "you" in winners:
		# A resolving NPC-only bracket is no longer an active human cup.
		cup["status"] = "ELIMINATED"
		CupMatches._finish_npc_bracket(c, cup, winners)
		Rewards._finish_cup(c,"ELIMINATED",semifinal_prize(cup) if remaining.size()==4 else 0)
		if int(cup.get("format_version",0))==EVENING_VERSION:
			CupMatches._reserve_completed_rounds(c,cup,stage+1,_stamp(c)+15)
	else:
		CupMatches._advance_human_byes(c,cup)
	return own

static func _play_final_map(c: Dictionary,cup: Dictionary,prepared_result: Dictionary = {}) -> Dictionary:
	var series := Duel.final_series(cup)
	if series.is_empty():
		return {}
	var a_id: String = series["a"]
	var b_id: String = series["b"]
	var a: Dictionary = c if a_id=="you" else World.profile(c,a_id)
	var b: Dictionary = c if b_id=="you" else World.profile(c,b_id)
	if a.is_empty() or b.is_empty():
		return {}
	var wins: Array = series["wins"]
	var maps: Array = series["maps"]
	if maxi(wins[0],wins[1])>=2:
		return {}
	var stage := int(cup["stage"])
	var result: Dictionary = prepared_result.duplicate(true) if not prepared_result.is_empty() and str(prepared_result.get("a",""))==a_id and str(prepared_result.get("b",""))==b_id else Duel._series_map(a,b,cup,stage,0,maps.size())
	result["a_name"] = str(a.get("name",a.get("player_name",a_id)))
	result["ranked"] = false
	maps.append(result.duplicate(true))
	wins[0 if result["won"] else 1] += 1
	cup["final_series"] = series
	var own := _own_result(result,a,a_id,b_id)
	own["best_of"] = 3
	own["series_map"] = maps.size()
	own["series_score"] = "%d:%d" % (wins if a_id=="you" else [wins[1],wins[0]])
	Results._remember(c,own,false)
	var opponent: Dictionary = b if a_id=="you" else a
	CupMatches._record_cup_map(c,opponent,result,a_id!="you")
	if maxi(wins[0],wins[1])<2:
		if cup.get("clocked",false):
			cup["deadline_stamp"]=_stamp(c)+NEXT_MAP_WINDOW
			CupMatches._hold_participants(c,cup,[next_opponent(cup)],deadline_stamp(cup))
		return own
	var winner := a_id if wins[0]==2 else b_id
	cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"%d:%d"%wins,"winner":winner,"best_of":3,"maps":maps.duplicate(true)})
	cup["remaining"] = [winner]
	cup["stage"] = stage+1
	cup["champion"] = winner
	cup.erase("final_series")
	Rewards._finish_cup(c,"CHAMPION" if winner=="you" else "ELIMINATED",prize_for(cup,winner=="you"))
	return own

static func activity_group(c: Dictionary, p: Dictionary) -> String:
	return Motivation.activity_group(c, p)

static func novice_cup_eligible(c: Dictionary,p: Dictionary) -> bool:
	return Motivation.novice_cup_eligible(c, p)

static func rookie_cup_special_chance(c: Dictionary,p: Dictionary) -> float:
	return Motivation.rookie_cup_special_chance(c, p)

static func rookie_cup_worker_multiplier(c: Dictionary,p: Dictionary,wallet: Dictionary) -> float:
	return Motivation.rookie_cup_worker_multiplier(c, p, wallet)

static func _rookie_cup_npc_allowed(c: Dictionary,p: Dictionary,reg: Dictionary) -> bool:
	return Motivation._rookie_cup_npc_allowed(c, p, reg)

static func activity_weight(c: Dictionary, p: Dictionary, cup: bool = false, day: int = -2147483648, first_prize: int = 200) -> float:
	return Motivation.activity_weight(c, p, cup, day, first_prize)

static func cup_rating(c: Dictionary,p: Dictionary) -> int:
	return Motivation.cup_rating(c, p)

static func cup_interest_pool(reg: Dictionary,at: int,ceiling: bool=false) -> int:
	return Motivation.cup_interest_pool(reg, at, ceiling)

static func cup_willingness(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,ceiling: bool=false,field: float=-1.0) -> float:
	return Motivation.cup_willingness(c, p, reg, day, at, ceiling, field)

static func _wants_evening_cup(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,ceiling: bool=false,field: float=-1.0) -> bool:
	return Motivation._wants_evening_cup(c, p, reg, day, at, ceiling, field)

static func _cup_candidates(c: Dictionary, rng: RandomNumberGenerator, count: int, excluded: Array = [], first_prize: int = 200, max_elo: int = 0, prefer_special: bool = false, evening: Dictionary = {}, order_at_registration: bool = false) -> Array:
	return Motivation._cup_candidates(c, rng, count, excluded, first_prize, max_elo, prefer_special, evening, order_at_registration)

static func eligible_players(c: Dictionary) -> Array:
	return Ranked.eligible_players(c)

static func _cash_arrival_end(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	return Ranked._cash_arrival_end(c, p, day, minute)

static func _arrival(c: Dictionary,p: Dictionary,now: int,after: int=-1,current_roll: int=-1) -> Vector2i:
	return Ranked._arrival(c, p, now, after, current_roll)

static func _arrival_end(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	return Ranked._arrival_end(c, p, day, minute)

static func queue_snapshot(c: Dictionary) -> Dictionary:
	return Ranked.queue_snapshot(c)

static func ranked_wait(c: Dictionary,id: String="you") -> int:
	return Ranked.ranked_wait(c, id)

static func ranked_pool(c: Dictionary,for_display: bool=false) -> Array:
	return Ranked.ranked_pool(c, for_display)

static func draw_ranked_mode(rng: RandomNumberGenerator) -> String:
	return Ranked.draw_ranked_mode(rng)

static func _ranked_partner(s: Dictionary,anchor: Dictionary,pool: Array,offset: int=0,unavailable_to_human: Dictionary={}) -> int:
	return Ranked._ranked_partner(s, anchor, pool, offset, unavailable_to_human)

static func ranked_offer(c: Dictionary) -> Dictionary:
	return Ranked.ranked_offer(c)

static func find_ranked(c: Dictionary,seed_value: int) -> Dictionary:
	return Ranked.find_ranked(c, seed_value)

static func take_ranked(c: Dictionary,ticket: int) -> bool:
	return Ranked.take_ranked(c, ticket)

static func decline_ranked(c: Dictionary,ticket: int,actor: String="you") -> Dictionary:
	return Ranked.decline_ranked(c, ticket, actor)

static func queue_pool(c: Dictionary,mode: String = "RIFLE") -> Array:
	return Ranked.queue_pool(c, mode)

static func opponents(c: Dictionary, count: int, seed_value: int, mode: String = "RIFLE") -> Array:
	return Ranked.opponents(c, count, seed_value, mode)

static func _scan_arrivals(c: Dictionary,s: Dictionary,day: int,minute: int,previous: int,excluded: Array,pool: Array,entered: Dictionary,autonomous: bool,tree: SceneTree=null,candidates: Variant=null, dispatch: Variant = null) -> void:
	await Ranked._scan_arrivals(c, s, day, minute, previous, excluded, pool, entered, autonomous, tree, candidates, dispatch)

static func final_series(cup: Dictionary) -> Dictionary:
	return Duel.final_series(cup)

static func _series_map(a: Dictionary,b: Dictionary,cup: Dictionary,stage: int,index: int,map_index: int) -> Dictionary:
	return Duel._series_map(a, b, cup, stage, index, map_index)

static func _prepare_duel(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> DuelTask:
	return Duel._prepare_duel(a, b, mode, seed_value)

static func create_duel_session(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> Dictionary:
	return Duel.create_duel_session(a, b, mode, seed_value)

static func _run_duel_task(task: DuelTask) -> void:
	Duel._run_duel_task(task)

static func _duel_visual_damage(weapon: String, zone: String) -> int:
	return Duel._duel_visual_damage(weapon, zone)

static func _duel_round_visual_event(session: Dictionary, winner: int) -> Dictionary:
	return Duel._duel_round_visual_event(session, winner)

static func play_duel_round(session: Dictionary) -> int:
	return Duel.play_duel_round(session)

static func duel_finished(session: Dictionary) -> bool:
	return Duel.duel_finished(session)

static func duel_result(session: Dictionary) -> Dictionary:
	return Duel.duel_result(session)

static func _play_session_to_end(session: Dictionary) -> Dictionary:
	return Duel._play_session_to_end(session)

static func simulate(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> Dictionary:
	return Duel.simulate(a, b, mode, seed_value)

static func advance_npc_duels(c: Dictionary, day: int, excluded: Array = [], at_minute: int = -1, archive: Dictionary = {}, search: Dictionary = {}, dispatch: Variant = null) -> int:
	return NpcDuels.advance_npc_duels(c, day, excluded, at_minute, archive, search, dispatch)

static func _ordinary_pool(c: Dictionary,s: Dictionary,day: int,minute: int,excluded: Array) -> Array:
	return NpcDuels._ordinary_pool(c, s, day, minute, excluded)

static func advance_npc_duels_cooperative(c: Dictionary,day: int,excluded: Array,duel_minute: int,tree: SceneTree,search: Dictionary={}, dispatch: Variant = null) -> int:
	return await NpcDuels.advance_npc_duels_cooperative(c, day, excluded, duel_minute, tree, search, dispatch)

static func begin_prehistory(c: Dictionary, seed_value: int) -> Dictionary:
	return NpcDuels.begin_prehistory(c, seed_value)

static func prehistory_day(c: Dictionary, day: int, archive: Dictionary) -> void:
	NpcDuels.prehistory_day(c, day, archive)

static func finish_prehistory(c: Dictionary, archive: Dictionary) -> void:
	NpcDuels.finish_prehistory(c, archive)

static func _remember(c: Dictionary, result: Dictionary, ranked: bool) -> void:
	Results._remember(c, result, ranked)

static func prepare_ranked_session(c: Dictionary,id: String,mode: String,seed_value: int) -> Dictionary:
	return Results.prepare_ranked_session(c, id, mode, seed_value)

static func settle_ranked_session(c: Dictionary,session: Dictionary) -> Dictionary:
	return Results.settle_ranked_session(c, session)

static func ranked(c: Dictionary,id: String,mode: String,seed_value: int) -> Dictionary:
	return Results.ranked(c, id, mode, seed_value)

static func prepare_challenge_session(c: Dictionary,id: String,seed_value: int) -> Dictionary:
	return Results.prepare_challenge_session(c, id, seed_value)

static func settle_challenge_session(c: Dictionary,session: Dictionary) -> Dictionary:
	return Results.settle_challenge_session(c, session)

static func play_challenge(c: Dictionary,id: String,seed_value: int) -> Dictionary:
	return Results.play_challenge(c, id, seed_value)

static func prepare_money_session(c: Dictionary,seed_value: int) -> Dictionary:
	return Results.prepare_money_session(c, seed_value)

static func settle_money_session(c: Dictionary,session: Dictionary) -> Dictionary:
	return Results.settle_money_session(c, session)

static func play_money(c: Dictionary,seed_value: int) -> Dictionary:
	return Results.play_money(c, seed_value)

static func set_cup_match_in_progress(value: bool) -> void:
	Tournament.set_cup_match_in_progress(value)

static func expire(c: Dictionary) -> void:
	Tournament.expire(c)

static func _new_registration(_c: Dictionary, day: int, index: int) -> Dictionary:
	return Tournament._new_registration(_c, day, index)

static func draw_slots(reg: Dictionary) -> Array:
	return Tournament.draw_slots(reg)

static func preview_bracket(reg: Dictionary) -> Dictionary:
	return Tournament.preview_bracket(reg)

static func cup_start_block(c: Dictionary,cup: Dictionary) -> String:
	return Tournament.cup_start_block(c, cup)

static func begin_cup_map(c: Dictionary) -> void:
	Tournament.begin_cup_map(c)

static func _map_conflict(c: Dictionary,id: String,at: int) -> bool:
	return Tournament._map_conflict(c, id, at)

static func _clock_human(c: Dictionary,cup: Dictionary,result: Dictionary,expired: bool=false) -> Dictionary:
	return Tournament._clock_human(c, cup, result, expired)

static func _start_registered_cup(c: Dictionary, reg: Dictionary) -> void:
	Tournament._start_registered_cup(c, reg)

static func _migrate_rookie_registration(c: Dictionary,reg: Dictionary) -> void:
	Tournament._migrate_rookie_registration(c, reg)

static func daily_events(c: Dictionary) -> Array:
	return Tournament.daily_events(c)

static func sync_cups(c: Dictionary, event_id: String = "") -> Dictionary:
	return Tournament.sync_cups(c, event_id)

static func _charge_entry(c: Dictionary,reg: Dictionary,id: String) -> bool:
	return Tournament._charge_entry(c, reg, id)

static func _update_registration(c: Dictionary, reg: Dictionary, now: int) -> void:
	Tournament._update_registration(c, reg, now)

static func money_enthusiast(p: Dictionary) -> bool:
	return Money.money_enthusiast(p)

static func money_wants(p: Dictionary,day: int,hour: int) -> bool:
	return Money.money_wants(p, day, hour)

static func money_search(c: Dictionary,mode: String,stake: int) -> Dictionary:
	return Money.money_search(c, mode, stake)

static func money_offer(c: Dictionary) -> Dictionary:
	return Money.money_offer(c)

static func booking_reason(c: Dictionary,duration: int,allow_withdraw: bool=false) -> String:
	return Registration.booking_reason(c, duration, allow_withdraw)

static func entry_reason(c: Dictionary, event_id: String = "") -> String:
	return Registration.entry_reason(c, event_id)

static func entry_reason_for(c: Dictionary,reg: Dictionary,s: Dictionary) -> String:
	return Registration.entry_reason_for(c, reg, s)

static func enter_cup(c: Dictionary, mode: String, _seed_value: int, event_id: String = "") -> bool:
	return Registration.enter_cup(c, mode, _seed_value, event_id)

static func leave_cup(c: Dictionary, event_id: String = "") -> bool:
	return Registration.leave_cup(c, event_id)

static func cup_career_report(c: Dictionary,id: String) -> Dictionary:
	return Rewards.cup_career_report(c, id)

static func _award_npc_cup(c: Dictionary, cup: Dictionary) -> void:
	Rewards._award_npc_cup(c, cup)

static func _finish_cup(c: Dictionary, status: String, prize: int, continuing: bool=false) -> void:
	Rewards._finish_cup(c, status, prize, continuing)

static func prepare_cup_session(c: Dictionary) -> Dictionary:
	return CupMatches.prepare_cup_session(c)

static func _prepared_cup_valid(cup: Dictionary,result: Dictionary) -> bool:
	return CupMatches._prepared_cup_valid(cup, result)

static func _record_cup_map(c: Dictionary,p: Dictionary,result: Dictionary,side_a: bool) -> void:
	CupMatches._record_cup_map(c, p, result, side_a)

static func _hold_participants(c: Dictionary,cup: Dictionary,ids: Array,until: int) -> void:
	CupMatches._hold_participants(c, cup, ids, until)

static func _reserve_completed_rounds(c: Dictionary,cup: Dictionary,from_stage: int,start: int) -> void:
	CupMatches._reserve_completed_rounds(c, cup, from_stage, start)

static func _record_bye(cup: Dictionary,a_id: String,b_id: String,stage: int) -> String:
	return CupMatches._record_bye(cup, a_id, b_id, stage)

static func _advance_human_byes(c: Dictionary,cup: Dictionary) -> void:
	CupMatches._advance_human_byes(c, cup)

static func _npc_cup_pair(c: Dictionary, cup: Dictionary, a_id: String, b_id: String, stage: int, index: int) -> String:
	return CupMatches._npc_cup_pair(c, cup, a_id, b_id, stage, index)

static func _finish_npc_bracket(c: Dictionary, cup: Dictionary, winners: Array) -> void:
	CupMatches._finish_npc_bracket(c, cup, winners)

static func ladder(c: Dictionary) -> Array:
	return Ladder.ladder(c)
