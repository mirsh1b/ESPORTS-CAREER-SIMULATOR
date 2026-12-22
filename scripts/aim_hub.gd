extends RefCounted
const SimBatch = preload("res://scripts/simulation_batches.gd")
const SharedQueue = preload("res://scripts/shared_faceit_queue.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Special = preload("res://scripts/special_npc.gd")

const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Pro = preload("res://scripts/career_contract_data.gd")
const ProCareer = preload("res://scripts/pro_career.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Schema = preload("res://scripts/save_schema.gd")
const MODES = ["RIFLE", "PISTOL", "AWP"]
# Armor-adjusted reference damage for the cosmetic 1v1 kill-cam. These values
# drive only the hit display/HP animation; they never alter round winners.
const DUEL_TARGET_HP := 100
const DUEL_DAMAGE_PER_SHOT := {
	"RIFLE":{"HEAD":111,"BODY":27,"LEGS":21},
	"PISTOL":{"HEAD":70,"BODY":35,"LEGS":26},
	"AWP":{"HEAD":459,"BODY":85,"LEGS":65}
}
const WEIGHTS = {
	"RIFLE": {"aim": 0.30, "reaction": 0.16, "spray": 0.25, "movement": 0.12, "crosshair": 0.12, "clutch": 0.05},
	"PISTOL": {"aim": 0.30, "reaction": 0.22, "movement": 0.20, "crosshair": 0.18, "clutch": 0.10},
	"AWP": {"aim": 0.27, "reaction": 0.35, "movement": 0.08, "crosshair": 0.18, "positioning": 0.07, "clutch": 0.05}
}
# Dedicated Counter-Strike 2 Workshop maps for AIM 1v1 duels.
# Workshop item IDs are kept in comments so every displayed name is traceable.
# RIFLE: aim_redline (3162558887), 1v1 aim map (3401556007)
# PISTOL: 1v1 Pistol Aim Pro (3076226447), aim_pistol_cs2 (3778249348)
# AWP: AWP LEGO 2 (official) (3077655898), awp_india (3070290869)
const MAP_POOLS = {
	"RIFLE": ["aim_redline", "1v1 aim map"],
	"PISTOL": ["1v1 Pistol Aim Pro", "aim_pistol_cs2"],
	"AWP": ["AWP LEGO 2 (official)", "awp_india"]
}

# First Workshop map is the default label used by AIM mode-selection cards.
const MAPS = {
	"RIFLE": "aim_redline",
	"PISTOL": "1v1 Pistol Aim Pro",
	"AWP": "AWP LEGO 2 (official)"
}

static func map_for_mode(mode: String, seed_value: int) -> String:
	var pool: Array = MAP_POOLS.get(mode, MAP_POOLS["RIFLE"])
	return str(pool[posmod(seed_value, pool.size())])

static func map_pool_label(mode: String) -> String:
	var pool: Array = MAP_POOLS.get(mode, MAP_POOLS["RIFLE"])
	return str(pool[0]) + " +%d" % maxi(0,pool.size()-1)

static func map_pool_description(mode: String) -> String:
	var pool: Array = MAP_POOLS.get(mode, MAP_POOLS["RIFLE"])
	var names := PackedStringArray()
	for map_name in pool:
		names.append(str(map_name))
	return ", ".join(names)
const PRIZES = [0, 0, 50, 200]
const CUP_CAPACITY := 8 # legacy saved cups
const EVENING_CAPACITIES := [16,32,64]
const EVENING_FUNDS := [10,50,200]
const EVENING_STARTS := [1020,1140,1260]
const EVENING_VERSION := 2
const ROOKIE_FILTER_VERSION := 3
const ROOKIE_PRO_CHANCE := 0.002
const ROOKIE_MEDIA_CHANCE := 0.0005
const ROOKIE_WORKER_MULTIPLIER := 1.5
const ROOKIE_WORKER_CASH_LIMIT := 1500
const ROOKIE_WORKER_DAILY_INCOME_LIMIT := 80.0
const CUP_OPEN_MINUTE := 480
const CUP_CLOSE_OFFSET := 2 * 1440 + 1080
const RANKED_POLL_MINUTES := 3
const NPC_DUEL_MINUTES := 15
# Activity.reserve_aim adds a 15 minute break after the session. A confirmed
# cup must still be reachable after that break, not only after the last round.
const NPC_DUEL_RESERVE := NPC_DUEL_MINUTES+15
static var _cup_match_in_progress := false

# Compatibility only: the archived, pre-career generator has its own RNG
# stream. No live dispatch reads this timetable or its sample size.
static func _archive_duel_hour(day: int) -> int:
	return 12+Activity.life_roll({"id":"aim-community"},day,"daily-duel-time",5)

static func _archive_duel_windows(day: int) -> Array:
	var identity := {"id":"aim-community"}
	var windows: Array = [(7+Activity.life_roll(identity,day,"morning-wave",4))*60,_archive_duel_hour(day)*60,(18+Activity.life_roll(identity,day,"evening-wave",6))*60]
	if Activity.weekend(day):
		for hour in [10,11,17,21,23]:
			if not hour*60 in windows: windows.append(hour*60)
	windows.sort()
	return windows

static func archive_duel_limit(day: int) -> int:
	return 40 if Activity.weekend(day) else 20
const DailyProfile = preload("res://scripts/mode_daily_stats.gd")
const CupDates = preload("res://scripts/career_dates.gd")
const Monthly = preload("res://scripts/aim_monthly.gd")
const NPC_HISTORY_LIMIT := 40
const RATING_VERSION := 2
const PREHISTORY_DAYS := 90

const _STATE_TEMPLATE := {"played": 0, "wins": 0, "losses": 0, "streak": 0, "history": [], "npc_delta": {}, "npc_stats": {}, "npc_history": [], "npc_last_day": 0, "registration": {}, "daily_cups": [], "daily_cup_day": 0, "npc_cups": [], "cup": {}, "cups": [], "titles": 0, "prize": 0, "next_cup_day": 1, "mode_stats": {}, "serial": 0}

static func state(c: Dictionary) -> Dictionary:
	var raw_state: Variant=c.get("aim_hub")
	var s: Dictionary=raw_state if raw_state is Dictionary else {}
	# Keep legacy version detection ahead of all inserted fields, and keep
	# the historical order of these four dynamic/default entries.
	if not Schema.compatible(s.get("rating_version"),0):
		s["rating_version"]=1 if s.has("elo") or s.has("npc_delta") else RATING_VERSION
	var initial:=0 if int(s["rating_version"])>=RATING_VERSION else 1000
	if not Schema.compatible(s.get("ranked_played"),0): s["ranked_played"]=0
	if not Schema.compatible(s.get("elo"),0): s["elo"]=initial
	if not Schema.compatible(s.get("peak"),0): s["peak"]=initial
	Schema.fill_template(s,_STATE_TEMPLATE)
	s["elo"] = clampi(int(s["elo"]),0 if int(s["rating_version"])>=RATING_VERSION else 100,4000)
	s["peak"] = maxi(int(s["elo"]),int(s["peak"]))
	var cup: Dictionary = s["cup"]
	var registration: Dictionary = s["registration"]
	if not registration.is_empty() and not _valid_registration(registration):
		s["legacy_registration"] = registration.duplicate(true)
		s["registration"] = {}
	if cup.get("status","") == "ACTIVE" and not _valid_active_cup(cup):
		s["legacy_cup"] = cup.duplicate(true)
		s["cup"] = {}
	c["aim_hub"] = s
	return s

static func _valid_registration(reg: Dictionary) -> bool:
	for key in ["week","open","close","seed"]:
		if not Schema.compatible(reg.get(key),0):
			return false
	if not reg.get("mode","") in MODES or not reg.get("status","") in ["OPEN","PENDING","STARTED","FINISHED","CANCELLED"]:
		return false
	if not reg.get("roster") is Array or not reg.get("queue") is Array or not reg.get("slots") is Array or not reg.get("bracket",{}) is Dictionary:
		return false
	var capacity := int(reg.get("capacity",8))
	if not capacity in [2,4,8,16,32,64] or reg["roster"].size()>capacity or reg["queue"].size()!=reg["slots"].size() or (int(reg.get("interest_version",0))<6 and reg["queue"].size()>capacity*(2 if int(reg.get("interest_version",0))>=2 else 1)):
		return false
	var seen := {}
	for id in reg["roster"]:
		if not id is String or str(id).is_empty() or seen.has(id):
			return false
		seen[id] = true
	# v6 queues can contain the whole interested population. Check each
	# entry on consumption instead of rescanning every queue per stats call.
	if int(reg.get("interest_version",0))>=6:
		return int(reg["close"])>int(reg["open"]) and Schema.compatible(reg.get("cursor",0),0)
	for i in range(reg["queue"].size()):
		if not reg["queue"][i] is String or not Schema.compatible(reg["slots"][i],0):
			return false
	return int(reg["close"])>int(reg["open"])

static func _valid_active_cup(cup: Dictionary) -> bool:
	for key in ["stage","deadline","seed"]:
		if not Schema.compatible(cup.get(key),0):
			return false
	var stage := int(cup["stage"])
	var capacity := int(cup.get("capacity",8))
	if not capacity in [2,4,8,16,32,64] or stage < 0 or stage >= rounds_for(capacity) or not cup.get("mode","") in MODES or not cup.get("remaining") is Array or not cup.get("results") is Array:
		return false
	var remaining: Array = cup["remaining"]
	if remaining.size() != (capacity >> stage) or not remaining.has("you"):
		return false
	var seen := {}
	for id in remaining:
		if not id is String: return false
		if str(id).is_empty():
			if int(cup.get("format_version",0))!=EVENING_VERSION: return false
			continue
		if seen.has(id): return false
		seen[id] = true
	return true

static func rounds_for(capacity: int) -> int:
	var rounds := 0
	var size := capacity
	while size>1:
		size >>= 1
		rounds += 1
	return rounds

static func evening_boundaries() -> Array:
	# Registration opens/closes and scheduled arrival slots must be processed
	# at the same timestamps during ordinary play and long calendar skips.
	var points: Array=[900]
	for minute in range(915,1381,15):
		if minute in EVENING_STARTS: points.append(minute-1)
		points.append(minute)
	return points

# Return the next persisted AIM event boundary: NPC-only bracket rounds or
# the deadline at which an unattended human cup must forfeit and release its
# NPC opponent. The calendar uses absolute timestamps across midnight.
static func next_event_boundary(c: Dictionary,after: int) -> int:
	var next := -1
	var s:=state(c)
	var human_cup: Dictionary=s.get("cup",{}) if s.get("cup",{}) is Dictionary else {}
	if human_cup.get("status","")=="ACTIVE":
		var due:=int(human_cup.get("next_round_at",-1))
		if due>after: next=due
	if human_cup.get("status","")=="ACTIVE" and not _cup_match_in_progress and not human_cup.get("awaiting_round",false):
		var deadline:=deadline_stamp(human_cup)
		if deadline>after and (next<0 or deadline<next): next=deadline
	var events: Variant=s.get("daily_cups",[])
	if not events is Array: return next
	for reg in events:
		if not reg is Dictionary or str(reg.get("status",""))!="STARTED": continue
		var cup: Variant=reg.get("bracket",{})
		if not cup is Dictionary or str(cup.get("status",""))!="ACTIVE": continue
		var due := int(cup.get("next_round_at",-1))
		if due>after and (next<0 or due<next): next=due
	return next

# Paid evening cups distribute retained fees; existing started cups keep their awards.
static func pooled_prizes(cup: Dictionary) -> bool:
	return bool(cup.get("pooled_prizes",false)) or (int(cup.get("format_version",0))==EVENING_VERSION and int(cup.get("entry_fee",0))>0 and cup.get("status","") in ["PENDING","OPEN"])

static func collected_fees(cup: Dictionary) -> int:
	if cup.has("locked_pool"): return maxi(0,int(cup["locked_pool"]))
	var paid: Dictionary=cup.get("entry_paid",{})
	var seen := {}
	var total := 0
	for raw in cup.get("roster",[]):
		var id := str(raw)
		if id.is_empty() or seen.has(id): continue
		seen[id]=true
		total+=maxi(0,int(paid.get(id,0)))
	return total

static func prize_pool(cup: Dictionary) -> int:
	if pooled_prizes(cup): return collected_fees(cup)
	return prize_for(cup,true)+prize_for(cup,false)+2*semifinal_prize(cup)

static func semifinal_prize(cup: Dictionary) -> int:
	return 100 if not pooled_prizes(cup) and int(cup.get("first_prize",200))>=500 else 0

# Candidate interest retains the existing event-class baseline.
static func recruitment_prize(cup: Dictionary) -> int:
	return int(cup.get("first_prize",200))

# Bit-reversed slot order spreads early entrants across both halves, then
# quarters. Confirmed slots are stable; an incomplete draw needs no fake NPCs.
static func draw_order(capacity: int) -> Array:
	var order: Array = []
	for i in range(capacity):
		var value := i
		var slot := 0
		for _bit in range(rounds_for(capacity)):
			slot = (slot<<1)|(value&1)
			value >>= 1
		order.append(slot)
	return order

static func prize_for(cup: Dictionary, champion: bool) -> int:
	if pooled_prizes(cup):
		var total := collected_fees(cup)
		var runner := floori(float(total)*0.20)
		return total-runner if champion else runner
	return int(cup.get("first_prize",200)) if champion else int(cup.get("second_prize",50))

static func deadline_stamp(cup: Dictionary) -> int:
	return int(cup.get("deadline_stamp",int(cup.get("deadline",1))*1440))

static func next_opponent(cup: Dictionary) -> String:
	var remaining: Array = cup.get("remaining",[])
	var index := remaining.find("you")
	return str(remaining[index ^ 1]) if index>=0 and (index ^ 1)<remaining.size() else ""

static func is_final(cup: Dictionary, stage: int = -1) -> bool:
	return (int(cup.get("stage",0)) if stage<0 else stage)==rounds_for(int(cup.get("capacity",8)))-1

# A player final advances one map per action, so the existing calendar charges
# exactly one duel's time and energy and persists the series between maps.
static func final_series(cup: Dictionary) -> Dictionary:
	var series: Dictionary = cup.get("final_series",{}) if cup.get("final_series",{}) is Dictionary else {}
	var remaining: Array = cup.get("remaining",[])
	if remaining.size()!=2:
		return {}
	var maps: Array = series.get("maps",[]) if series.get("maps",[]) is Array else []
	var score := [0,0]
	var valid: Array = []
	if str(series.get("a",""))==str(remaining[0]) and str(series.get("b",""))==str(remaining[1]):
		for map_result in maps:
			if not map_result is Dictionary or valid.size()>=3 or maxi(score[0],score[1])>=2:
				break
			var a_score := int(map_result.get("our_score",-1))
			var b_score := int(map_result.get("enemy_score",-1))
			var timeline = map_result.get("rounds",[])
			if mini(a_score,b_score)<0 or maxi(a_score,b_score)!=13 or mini(a_score,b_score)>=13 or not timeline is Array or timeline.size()!=a_score+b_score:
				break
			# JSON loads numeric array entries as floats. Validate their values,
			# then restore integer round IDs before counting or replaying maps.
			var normalized: Array = []
			for round_winner in timeline:
				if not Schema.compatible(round_winner,0) or (float(round_winner)!=0.0 and float(round_winner)!=1.0):
					break
				normalized.append(int(round_winner))
			if normalized.size()!=timeline.size() or normalized.count(0)!=a_score or normalized.count(1)!=b_score:
				break
			var restored: Dictionary = map_result.duplicate(true)
			restored["rounds"] = normalized
			score[0 if a_score>b_score else 1] += 1
			valid.append(restored)
	return {"a":str(remaining[0]),"b":str(remaining[1]),"wins":score,"maps":valid}

static func _series_map(a: Dictionary,b: Dictionary,cup: Dictionary,stage: int,index: int,map_index: int) -> Dictionary:
	return simulate(a,b,str(cup["mode"]),int(cup["seed"])+stage*100+index+map_index*1009)

static func _own_result(result: Dictionary, a: Dictionary, a_id: String, b_id: String) -> Dictionary:
	if a_id=="you":
		return result.duplicate(true)
	if b_id!="you":
		return {}
	var own := result.duplicate(true)
	own["a"] = "you"
	own["b"] = a_id
	own["name"] = str(a.get("name",a_id))
	own["our_score"] = result["enemy_score"]
	own["enemy_score"] = result["our_score"]
	own["won"] = not bool(result["won"])
	own["rounds"] = result["rounds"].map(func(w): return 1-int(w))
	return own

static func power(p: Dictionary, mode: String) -> float:
	return Special.duel_power(str(p.get("id","you")),_weighted(Attributes.ensure(p)["attributes"],mode))

static func _weighted(a: Dictionary, mode: String) -> float:
	var weights: Dictionary = WEIGHTS.get(mode, WEIGHTS["RIFLE"])
	var value := 0.0
	for key in weights:
		value += float(a.get(key, 35.0)) * float(weights[key])
	return value

static func rating(c: Dictionary, p: Dictionary) -> int:
	return _rating_from_state(state(c),p)

# The caller owns a normalized AIM state for a synchronous operation.
static func _rating_from_state(s: Dictionary,p: Dictionary) -> int:
	if p.get("id", "you") == "you":
		return int(s["elo"])
	# In v2 the offset is the entire rating measured from zero, not a skill estimate.
	if int(s["rating_version"])>=RATING_VERSION:
		return clampi(int(s["npc_delta"].get(str(p["id"]),0)),0,4000)
	var a := Attributes.ensure(p)
	var average := (_weighted(a["attributes"], "RIFLE") + _weighted(a["attributes"], "PISTOL") + _weighted(a["attributes"], "AWP")) / 3.0
	return clampi(roundi(1000.0 + (average - 35.0) * 24.0) + int(s["npc_delta"].get(p["id"], 0)) + int((float(a.get("consistency", 50.0)) - 50.0) * 2.0), 100, 4000)

# Participation follows the player's actual competitive tier, not celebrity names or raw aim.
static func activity_group(c: Dictionary, p: Dictionary) -> String:
	var life: Dictionary = p.get("career_life",{}) if p.get("career_life",{}) is Dictionary else {}
	var tag := str(life.get("club",""))
	if not tag.is_empty():
		var market: Dictionary = c.get("club_market",{}).get("clubs",{}).get(tag,{})
		if not market.is_empty():
			return ["T3","T2","T1"][clampi(int(market.get("tier",0)),0,2)]
		var tier := str(c.get("living_world",{}).get("clubs",{}).get(tag,{}).get("tier","T3"))
		return tier if tier in ["T1","T2","T3"] else "T3"

	# The human career's stage preserves professional history after a contract ends.
	if p.has("player_name"):
		var stage := ProCareer.stage(p)
		if stage == 2: return "SEMI_PRO"
		if stage >= 3: return ["T3","T2","T1"][clampi(stage-3,0,2)]

	# NPC mix players and amateur-circuit entrants are semi-professionals even
	# when their FACEIT Elo or match count is still modest.
	var pro_career: Variant=p.get("pro_career",{})
	if pro_career is Dictionary:
		var contract: Variant=pro_career.get("contract",{})
		if contract is Dictionary and not str(contract.get("tag","")).is_empty():
			var contract_tier := str(contract.get("tier","T3"))
			return contract_tier if contract_tier in ["T1","T2","T3"] else "T3"
		var amateur: Variant=pro_career.get("amateur",{})
		if amateur is Dictionary and not amateur.is_empty(): return "SEMI_PRO"
		var amateur_circuit: Variant=pro_career.get("amateur_circuit",{})
		if amateur_circuit is Dictionary and not amateur_circuit.is_empty(): return "SEMI_PRO"

	var category := Activity.category(p)
	if category == "SEMI_PRO": return "SEMI_PRO"
	if category in ["T1","T2","T3"]: return category
	if int(p.get("elo",650))>=1800 or int(p.get("matches",0))>=650 or bool(p.get("streamer_pack",false)):
		return "GRINDER"
	return "FREE"

# The first evening cup is a rookie event. Human eligibility stays strict;
# the NPC exceptions below are deliberately tiny and deterministic.
static func novice_cup_eligible(c: Dictionary,p: Dictionary) -> bool:
	return activity_group(c,p)=="FREE"

static func rookie_cup_special_chance(c: Dictionary,p: Dictionary) -> float:
	var npc_category := str(p.get("npc_category","")).to_upper()
	var occupation := str(p.get("npc_occupation","")).to_upper()
	var performer_schedule := str(p.get("performer_schedule_profile","")).to_upper()
	if npc_category=="STREAMER" or bool(p.get("streamer_pack",false)) or occupation=="PERFORMER" or performer_schedule in ["SCREEN","MUSIC"]:
		return ROOKIE_MEDIA_CHANCE
	if npc_category in ["PRO","SEMI_PRO"]:
		return ROOKIE_PRO_CHANCE
	var group := activity_group(c,p)
	return ROOKIE_PRO_CHANCE if group in ["SEMI_PRO","T1","T2","T3"] else 0.0

static func rookie_cup_worker_multiplier(c: Dictionary,p: Dictionary,wallet: Dictionary) -> float:
	if activity_group(c,p)!="FREE":
		return 1.0
	var npc_category := str(p.get("npc_category","")).to_upper()
	var occupation := str(p.get("npc_occupation","")).to_upper()
	if npc_category in ["PRO","STREAMER"] or bool(p.get("streamer_pack",false)) or occupation=="PERFORMER":
		return 1.0
	if Activity.category(p) not in ["CASUAL","STUDENT","VETERAN"]:
		return 1.0
	if int(wallet.get("balance",0))>ROOKIE_WORKER_CASH_LIMIT:
		return 1.0
	if _cup_daily_income(c,p,wallet)>ROOKIE_WORKER_DAILY_INCOME_LIMIT:
		return 1.0
	return ROOKIE_WORKER_MULTIPLIER

static func _rookie_cup_npc_allowed(c: Dictionary,p: Dictionary,reg: Dictionary) -> bool:
	var id := str(p.get("id",""))
	if id.is_empty() or id=="you":
		return novice_cup_eligible(c,p)
	var chance := rookie_cup_special_chance(c,p)
	if chance<=0.0:
		return novice_cup_eligible(c,p)
	var day := int(reg.get("day",c.get("day",1)))
	var roll := float(Activity.life_roll(p,day,"cup-choice/"+str(reg.get("id","")),10000))/10000.0
	return roll<chance

static func _club_played_today(c: Dictionary, p: Dictionary, day: int) -> bool:
	var tag := str(p.get("career_life",{}).get("club",""))
	if tag.is_empty():
		return false
	for event in c.get("tournaments",{}).get("events",[]):
		if not event is Dictionary or not tag in event.get("teams",[]):
			continue
		for fixture in event.get("matches",[]):
			if fixture is Dictionary and int(fixture.get("day",-1))==day and tag in [str(fixture.get("a","")),str(fixture.get("b",""))]:
				return true
	return false

# The live AIM ledger stops extra motivation immediately on reaching a goal,
# even before the next staggered profile review.
static func _ambition_weight(c: Dictionary,p: Dictionary,day: int,cup: bool = false) -> float:
	var identity: Variant=p.get("link_identity",{})
	if not identity is Dictionary: return 1.0
	var row: Variant=identity.get("profile_ambition",{})
	if not row is Dictionary: return 1.0
	var kind := str(row.get("kind",""))
	var key := "cup_titles" if cup and kind=="AIM_CUPS" else ("played" if not cup and kind=="AIM_DUELS" else ("wins" if not cup and kind=="AIM_WINS" else ""))
	if key.is_empty(): return 1.0
	var stats: Dictionary=c.get("aim_hub",{}).get("npc_stats",{}).get(str(p.get("id","")),{})
	return Activity.ambition_interest(p,day,"AIM_CUP" if cup else "AIM",int(stats.get(key,0)))

const _DUEL_INTEREST_WEIGHTS := {"GRINDER":1.0,"FREE":0.30,"SEMI_PRO":0.28,"T3":0.265,"T2":0.125,"T1":0.060}
const _CUP_INTEREST_WEIGHTS := {"GRINDER":1.0,"FREE":0.22,"SEMI_PRO":0.15,"T3":0.095,"T2":0.040,"T1":0.022}

static func activity_weight(c: Dictionary, p: Dictionary, cup: bool = false, day: int = -2147483648, first_prize: int = 200) -> float:
	var activity_day := int(c.get("day",1)) if day==-2147483648 else day
	if p.has("retired_day") or Injuries.blocked(p,activity_day):
		return 0.0
	var group := activity_group(c,p)
	var weights := _CUP_INTEREST_WEIGHTS if cup else _DUEL_INTEREST_WEIGHTS
	var weight := float(weights[group])
	# Stable individual interests, so not every free agent is an AIM grinder.
	weight *= 0.75+float(posmod(str(p.get("id","")).hash(),51))/100.0
	if group in ["T1","T2","T3"]:
		var tag := str(p["career_life"]["club"])
		var club: Dictionary = c.get("club_market",{}).get("clubs",{}).get(tag,{})
		var roster: Variant=club.get("roster",[])
		# Ordinary duels never read the matched salary. Keep the legacy
		# iteration for unusual non-array data, and the original cup math.
		if cup or not roster is Array:
			for deal in roster:
				if deal is Dictionary and str(deal.get("id",""))==str(p.get("id","")):
					# Compare the actual winner prize with a week of salary.
					if cup:
						weight *= 0.15+0.85*clampf(float(first_prize)/maxf(float(first_prize),float(deal.get("daily",0))*7.0),0.0,1.0)
					break
	if cup:
		weight *= clampf((60.0-float(Form.ensure(p)["fatigue"]))/30.0,0.0,1.0)
	else:
		var fatigue := float(Form.ensure(p)["fatigue"])
		weight *= clampf((70.0-fatigue)/35.0,0.0,1.0)
	if not cup:
		weight *= Activity.daily_mode_interest(p,activity_day,"AIM") if activity_day!=1 else 1.0
	weight *= _ambition_weight(c,p,activity_day,cup)
	return clampf(weight,0.0,1.0)

# Weighted sampling without replacement; a low-weight pro can still enter.
static func cup_rating(c: Dictionary,p: Dictionary) -> int:
	return _cup_rating_from_state(state(c),p)

static func _cup_rating_from_state(s: Dictionary,p: Dictionary) -> int:
	if int(s["rating_version"])>=RATING_VERSION: return _rating_from_state(s,p)
	# A low earned AIM rating cannot disguise elite mechanics.
	var a := Attributes.ensure(p)
	var average := (_weighted(a["attributes"],"RIFLE")+_weighted(a["attributes"],"PISTOL")+_weighted(a["attributes"],"AWP"))/3.0
	var baseline := roundi(1000.0+(average-35.0)*24.0)
	return maxi(baseline,_rating_from_state(s,p))

# Private financial preference, stable per identity. No score/skill changes,
# no account aliases, no save mutation and no simulation RNG consumption.
static func _cup_trait(p: Dictionary,salt: String) -> float:
	return float(Activity.life_roll(p,0,"cup-personality/"+salt,10001))/10000.0

static func _cup_daily_income(c: Dictionary,p: Dictionary,wallet: Dictionary) -> float:
	var income := maxf(0.0,float(wallet.get("recent_salary",0))/7.0)
	var tag := str(p.get("career_life",{}).get("club",""))
	if not tag.is_empty():
		for deal in c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("roster",[]):
			if deal is Dictionary and str(deal.get("id",""))==str(p.get("id","")):
				income=maxf(income,float(deal.get("daily",0)))
				break
	return income

# At opening use the advertised ceiling to shortlist interested people.
# At their actual signup time estimate the final pot from paid fees plus a
# conservative forecast of the remaining window. It is not a guaranteed prize.
static func cup_interest_pool(reg: Dictionary,at: int,ceiling: bool=false) -> int:
	if not pooled_prizes(reg): return prize_pool(reg)
	var maximum := maxi(0,int(reg.get("capacity",0))*entry_fee(reg))
	if ceiling: return maximum
	var collected := collected_fees(reg)
	var span := maxi(1,int(reg.get("close",at))-int(reg.get("open",at)))
	var remaining := clampf(float(int(reg.get("close",at))-at)/float(span),0.0,1.0)
	if int(reg.get("interest_version",0))<2:
		return maxi(collected,mini(maximum,collected+roundi(float(maximum)*0.68*remaining)))
	# Blend an early conservative prior with the observed paid signup pace.
	# Count the potential entrant's own fee, without actually charging it.
	var elapsed := 1.0-remaining
	var observed := float(collected)/maxf(0.10,elapsed)
	var pace := lerpf(float(maximum)*0.68,observed,clampf(elapsed,0.0,1.0))
	var forecast := collected+roundi(pace*remaining)+entry_fee(reg)
	return maxi(collected,mini(maximum,forecast))

# Willingness is not a lottery weight that must eventually fill all slots.
# High-income players value their time; enthusiasts retain non-cash motives.
# A player's estimate uses public ranked performance, never hidden match
# power or a prediction from the duel engine. Unrated AIM accounts fall
# back to FACEIT Elo rather than being treated as mechanically helpless.
static func _cup_public_strength(c: Dictionary,p: Dictionary) -> float:
	var id := str(p.get("id",""))
	var s: Dictionary=c.get("aim_hub",{})
	var faceit := clampf(float(Accounts.value(c,"main","elo",650) if id=="you" else p.get("elo",650)),100.0,5000.0)
	var played := int(s.get("played",0)) if id=="you" else int(s.get("npc_stats",{}).get(id,{}).get("played",0))
	var aim_elo := float(s.get("elo",0)) if id=="you" else float(s.get("npc_delta",{}).get(id,0))
	# Earned AIM ratings starting at zero are not calibrated for new accounts.
	var evidence := clampf(float(played)/40.0,0.0,0.45) if int(s.get("rating_version",0))>=RATING_VERSION and aim_elo>=500.0 else 0.0
	return lerpf(faceit,clampf(aim_elo,100.0,4000.0),evidence)

static func _cup_public_field(c: Dictionary,reg: Dictionary) -> float:
	var total := 0.0
	var count := 0
	for raw in reg.get("roster",[]):
		var id := str(raw)
		var person: Dictionary=c if id=="you" else Accounts.owner(c,id)
		if person.is_empty(): continue
		# The career dictionary does not always contain the synthetic ID.
		if id=="you":
			person={"id":"you"}
		total+=_cup_public_strength(c,person)
		count+=1
	var baseline := 1200.0+float(int(reg.get("capacity",16))-16)*10.0
	# A handful of early signups is not a representative field.
	return (total+baseline*6.0)/float(count+6)

# Bounded memory of actual settled cups, separate from ordinary duel streaks.
# Recent costly losses discourage entry; there is no loss-chasing bonus.
static func _cup_experience_factor(c: Dictionary,p: Dictionary,reg: Dictionary,day: int) -> float:
	var stats: Dictionary=c.get("aim_hub",{}).get("npc_stats",{}).get(str(p.get("id","")),{})
	var history: Variant=stats.get("recent_cups",[])
	if not history is Array: return 1.0
	var fee := entry_fee(reg)
	var mode := str(reg.get("mode",""))
	var weight_sum := 0.0
	var disappointment := 0.0
	var satisfaction := 0.0
	var recent_load := 0.0
	for result in history:
		if not result is Dictionary: continue
		var age := day-int(result.get("day",day))
		if age<0 or age>28: continue
		var weight := pow(0.5,float(age)/7.0)
		var same_mode := str(result.get("mode",""))==mode
		var paid := maxi(0,int(result.get("fee",0)))
		var prize := maxi(0,int(result.get("prize",0)))
		var net := prize-paid
		if fee>0 and paid>0:
			weight_sum+=weight
			if net<0: disappointment+=weight
			elif net>0: satisfaction+=weight*minf(1.0,float(net)/maxf(1.0,float(paid)*4.0))
		if same_mode and age<=7 and int(result.get("wins",0))>0:
			satisfaction+=weight*0.12
		if age<=2: recent_load+=weight
	var caution := lerpf(0.16,0.42,1.0-_cup_trait(p,"risk"))
	var loss_factor := 1.0-caution*disappointment/(2.0+weight_sum)
	var success_factor := 1.0+minf(0.12,satisfaction*0.035)
	var variety_factor := 1.0-minf(0.20,recent_load*0.04)
	return clampf(loss_factor*success_factor*variety_factor,0.65,1.12)

# Use only the advertised AIM roster, established social bonds and actual
# prior cup pairings. Never inspect hidden aliases or the candidate queue.
static func _cup_social_factor(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,field: float) -> float:
	var id := str(p.get("id",""))
	var life: Dictionary=p.get("career_life",{})
	var bonds: Dictionary=life.get("social_bonds",{}) if life.get("social_bonds",{}) is Dictionary else {}
	var legacy: Dictionary=life.get("relations",{}) if life.get("relations",{}) is Dictionary else {}
	var known := {}
	var roster: Array=reg.get("roster",[])
	for raw in roster:
		var other := str(raw)
		if other.is_empty() or other==id or other.begins_with("npc_alt_"): continue
		known[other]=true
	if known.is_empty(): return 1.0
	var friend_pull := 0.0
	var friction := 0.0
	var sociability := _cup_trait(p,"social-cup")
	var competitive := _cup_trait(p,"competitive")
	for other in known:
		# Player-account social state can belong to an active alternate.
		# Only direct AIM encounters below may affect interest in "you".
		if other=="you": continue
		var record: Variant=bonds.get(other,{})
		if record is Dictionary and not record.is_empty():
			var trust := clampf(float(record.get("trust",40))/100.0,0.0,1.0)
			var tension := clampf(float(record.get("tension",0))/100.0,0.0,1.0)
			if record.get("status","")=="FRIEND":
				friend_pull+=trust*(1.0-tension)
			elif record.get("status","")=="FORMER" or tension>=0.55:
				friction+=tension
		elif legacy.has(other):
			var score := int(legacy[other])
			if score>=2: friend_pull+=minf(0.7,float(score)*0.10)
			elif score<0: friction+=minf(0.8,float(-score)*0.10)
	var history: Variant=c.get("aim_hub",{}).get("npc_stats",{}).get(id,{}).get("recent_cups",[])
	var encounters := {}
	if history is Array:
		for item in history:
			if not item is Dictionary: continue
			var age := day-int(item.get("day",day))
			if age<0 or age>28: continue
			var weight := pow(0.5,float(age)/10.0)
			var pairs: Variant=item.get("opponents",[])
			if not pairs is Array: continue
			for pair in pairs:
				if not pair is Dictionary: continue
				var other := str(pair.get("id",""))
				if not known.has(other): continue
				# Familiar opponents and a competitive rematch, not revenge
				# for a financial loss. Never reward the amount lost.
				var encounter_weight := weight*(1.0 if not bool(pair.get("won",false)) else 0.55)
				encounters[other]=maxf(float(encounters.get(other,0.0)),encounter_weight)
	var rematch := 0.0
	for other in encounters: rematch+=float(encounters[other])
	var own := _cup_public_strength(c,p)
	var strength_gap := clampf((field-own)/1400.0,-0.5,0.75)
	var prestige := strength_gap*lerpf(0.03,0.24,competitive)*minf(1.0,float(known.size())/6.0)
	# Weak fields can still appeal financially. Prestige is a small
	# independent sporting motive, not an actual change in match odds.
	var social := minf(0.16,friend_pull*lerpf(0.025,0.085,sociability))
	var rivalry := minf(0.15,rematch*lerpf(0.025,0.09,competitive))
	var avoidance := minf(0.18,friction*lerpf(0.10,0.045,competitive))
	return clampf(1.0+prestige+social+rivalry-avoidance,0.72,1.32)

static func cup_willingness(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,ceiling: bool=false,field: float=-1.0) -> float:
	var id := str(p.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or p.has("retired_day") or bool(p.get("retired",false)): return 0.0
	var rookie := str(reg.get("eligibility_band",""))=="ROOKIE"
	var special_chance := rookie_cup_special_chance(c,p) if rookie else 0.0
	if rookie and special_chance<=0.0 and not novice_cup_eligible(c,p): return 0.0
	var group := activity_group(c,p)
	var wallet: Dictionary=c.get("skin_market",{}).get("npc",{}).get(id,{})
	var fee := entry_fee(reg)
	var cash := maxi(0,int(wallet.get("balance",0)))
	if fee>cash: return 0.0
	# Pro/semi-pro and media identities have a fixed, extremely rare chance.
	# Their normal salary, fame and social factors must not inflate it.
	if special_chance>0.0: return special_chance
	var affinity := _cup_trait(p,"competitive")
	var money_drive := _cup_trait(p,"money")
	var risk := _cup_trait(p,"risk")
	var income := _cup_daily_income(c,p,wallet)
	var professional := group in ["T1","T2","T3"]
	var minimum := float({"FREE":12.0,"GRINDER":15.0,"SEMI_PRO":35.0,"T3":42.0,"T2":85.0,"T1":145.0}[group])
	# The same player can become more selective after earning a contract.
	minimum *= lerpf(0.55,1.65,_cup_trait(p,"reservation-price"))
	minimum += income*(0.75 if professional else 0.35)
	minimum += minf(75.0,sqrt(float(cash))*0.40)
	var prize := float(cup_interest_pool(reg,at,ceiling))
	var first := maxf(0.0,prize-float(floori(prize*0.20))-float(fee))
	var attraction := first/(first+maxf(1.0,minimum))
	if professional: attraction*=attraction
	# Estimate the chance of reaching the money over the projected draw.
	# This is subjective confidence, not an actual change to match odds.
	var capacity := maxi(2,int(reg.get("capacity",16)))
	var projected_count := capacity if ceiling else clampi(roundi(prize/float(maxi(1,fee))),2,capacity) if fee>0 else capacity
	var stages := maxi(1,ceili(log(float(projected_count))/log(2.0)))
	var opponent := field if field>=0.0 else _cup_public_field(c,reg)
	var confidence := lerpf(-160.0,160.0,_cup_trait(p,"confidence"))
	var single := clampf(1.0/(1.0+pow(10.0,(opponent-_cup_public_strength(c,p)-confidence)/950.0)),0.20,0.80)
	var final_chance := pow(single,maxi(0,stages-1))
	var winner_chance := final_chance*single
	var runner_chance := final_chance*(1.0-single)
	var expected := winner_chance*(prize-float(floori(prize*0.20)))+runner_chance*float(floori(prize*0.20))-float(fee)
	var odds_factor := clampf(0.55+final_chance*float(projected_count)*0.20,0.55,1.35)
	var value_factor := clampf(1.0+expected/maxf(12.0,minimum)*0.50,0.55,1.30)
	attraction*=odds_factor*value_factor
	# A long evening is more expensive for contracted pros and less
	# attractive when the NPC prefers a short practice session.
	var time_cost := float(stages+1)*15.0
	attraction*=1.0/(1.0+time_cost/(240.0 if professional else 480.0))
	
	# Savings goals raise the appeal of a meaningful payout, but a large
	# entry fee relative to liquid cash still discourages risk.
	var goal_cost := maxi(0,int(wallet.get("goal_cost",0)))
	var goal_day := int(wallet.get("goal_day",day+90))
	var urgency := 0.0
	if goal_cost>cash and goal_day>=day and goal_day-day<=30:
		urgency=clampf(float(goal_cost-cash)/maxf(1.0,float(goal_cost)),0.0,1.0)*0.20
	var financial := (0.65+0.70*money_drive+urgency)*attraction
	var sport := (0.012+0.075*affinity*affinity) if professional else (0.055+0.23*affinity)
	var base := float({"FREE":0.48,"GRINDER":0.94,"SEMI_PRO":0.62,"T3":0.60,"T2":0.53,"T1":0.46}[group])
	var willingness := base*(sport+financial)
	if fee>0:
		var share := float(fee)/maxf(1.0,float(cash))
		var caution := 1.15 if wallet.get("style","")=="SAVER" else 0.75
		willingness*=1.0-clampf(share*lerpf(1.65,0.65,risk)*caution,0.0,0.90)
	var fatigue := float(Form.ensure(p)["fatigue"])
	willingness*=clampf((60.0-fatigue)/30.0,0.0,1.0)
	willingness*=0.75+0.50*float(Activity.life_roll(p,day,"cup-mood",101))/100.0
	if int(reg.get("interest_version",0))>=3:
		# Weapons preference is independent of skill: an AWP specialist may
		# still enjoy pistol cups. It is never a hard restriction.
		var mode := str(reg.get("mode","RIFLE"))
		var affinity_for_mode := lerpf(0.80,1.20,_cup_trait(p,"mode/"+mode))
		var role := str(p.get("preferred_role","")).to_upper()
		if role=="AWP" and mode=="AWP": affinity_for_mode*=1.14
		willingness*=affinity_for_mode
	# The special identity retains a genuine competitive preference, but
	# never receives an unconditional invitation or a free entry.
	if Special.is_identity(id) and Special.wants_cup(day):
		willingness*=1.30
	if int(reg.get("interest_version",0))>=4:
		willingness*=_cup_experience_factor(c,p,reg,day)
	if int(reg.get("interest_version",0))>=5:
		# The opening shortlist is an upper bound: a friend or opponent
		# who signs up later may give a previously undecided NPC a reason.
		# Actual signup always uses the observed field and relationships.
		willingness*=1.32 if ceiling else _cup_social_factor(c,p,reg,day,opponent)
	if rookie:
		willingness*=rookie_cup_worker_multiplier(c,p,wallet)
	willingness*=_ambition_weight(c,p,day,true)
	return clampf(willingness,0.0,0.92)

# A second registration must not overwrite an existing booking. A knocked
# out player can register again even while the old bracket is still live.
static func _cup_entry_conflict(c: Dictionary,id: String,reg: Dictionary) -> bool:
	var start := int(reg.get("close",0))
	var finish := int(reg.get("deadline_stamp",start+120))
	for other in c.get("aim_hub",{}).get("daily_cups",[]):
		if not other is Dictionary or str(other.get("id",""))==str(reg.get("id","")): continue
		if other.get("status","") not in ["OPEN","STARTED"] or not id in other.get("roster",[]): continue
		if int(reg.get("interest_version",0))>=6:
			if other["status"]=="OPEN": return true
			var active: Dictionary=other.get("bracket",{})
			if active.is_empty(): active=c.get("aim_hub",{}).get("cup",{})
			if id in active.get("remaining",[]): return true
			continue
		var other_start := int(other.get("close",0))
		var other_finish := int(other.get("deadline_stamp",other_start+120))
		if start<other_finish and other_start<finish: return true
	return false

# Optional preference for saving one's evening for a later, more attractive
# cup. The comparison uses only public event information, not other NPCs'
# hidden intentions. A possible future event is not a guaranteed seat.
static func _prefers_later_cup(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,current: float) -> bool:
	var id := str(p.get("id",""))
	var start := int(reg.get("close",0))
	var finish := int(reg.get("deadline_stamp",start+120))
	var best := current
	for other in c.get("aim_hub",{}).get("daily_cups",[]):
		if not other is Dictionary or other.get("status","") not in ["OPEN","PENDING"]: continue
		if int(other.get("format_version",0))!=EVENING_VERSION or str(other.get("id",""))==str(reg.get("id","")): continue
		var later := int(other.get("close",0))
		if later<=start or later<=at or later>=day*1440: continue
		if other.get("roster",[]).size()>=int(other.get("capacity",0)) or id in other.get("roster",[]): continue
		if _cup_entry_conflict(c,id,other): continue
		if not Activity.commitment(c,p,day,posmod(later,1440)).is_empty(): continue
		var evaluation_at := maxi(at,int(other.get("open",at)))
		# Pending events use the same new preference model before their
		# own shortlist has been generated; never mutate their real state.
		var offer: Dictionary=other
		if not bool(other.get("queue_ready",false)):
			offer=other.duplicate()
			offer["interest_version"]=5
		var chance := cup_willingness(c,p,offer,day,evaluation_at,false)
		var choice := float(Activity.life_roll(p,day,"cup-choice/"+str(other.get("id","")),10000))/10000.0
		if choice>=chance: continue
		# Waiting and uncertain availability reduce the value of the alternative.
		var patience := _cup_trait(p,"wait-for-prize")
		var delay := float(later-start)
		var overlap := later<finish+30
		var discount := lerpf(0.65,0.93,patience)/(1.0+delay/960.0)
		if not overlap: discount*=0.78
		best=maxf(best,chance*discount)
	if best<=current+0.015: return false
	var preference := clampf((best-current)/maxf(0.05,best)*lerpf(0.55,1.0,_cup_trait(p,"wait-for-prize")),0.0,0.90)
	return float(Activity.life_roll(p,day,"cup-defer/"+str(reg.get("id","")),10000))/10000.0<preference

static func _wants_evening_cup(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,ceiling: bool=false,field: float=-1.0) -> bool:
	var roll := float(Activity.life_roll(p,day,"cup-choice/"+str(reg.get("id","")),10000))/10000.0
	return roll<cup_willingness(c,p,reg,day,at,ceiling,field)

static func _cup_candidates(c: Dictionary, rng: RandomNumberGenerator, count: int, excluded: Array = [], first_prize: int = 200, max_elo: int = 0, prefer_special: bool = false, evening: Dictionary = {}, order_at_registration: bool = false) -> Array:
	var candidates: Array = []
	# One snapshot for this synchronous selection: no match can begin/end
	# while the candidates are being collected. Preserve the same owner IDs,
	# filters, iteration order, weights and RNG consumption.
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",480))
	var busy_index := Activity.faceit_busy_index(c)
	# Normalize the rating/cup ledger only when an eligible candidate needs
	# the cap. No state changes for uncapped or empty candidate selections.
	var aim_state: Dictionary = {}
	var public_field := _cup_public_field(c,evening) if not evening.is_empty() else -1.0
	var roster: Variant=c.get("faceit_players",[])
	# Only the evening opening asks for the entire filtered roster and then
	# sorts it by actual signup minute and ID. A bounded selection must keep
	# the random priority order, including its original tie behavior.
	var all_arrivals: bool=order_at_registration and not evening.is_empty() and roster is Array and count>=roster.size()
	var result: Array = []
	for p in roster:
		var id := str(p["id"])
		if id in excluded or Moderation.banned(c,id) or Injuries.blocked(p,day):
			continue
		# Rookie eligibility and rare pro/media exceptions are resolved by
		# cup_willingness; do not duplicate a hard filter in candidate selection.
		# Opening is only the moment the tournament becomes known. A player
		# currently in a match may still register later in the two-hour window.
		if evening.is_empty() or int(evening.get("interest_version",0))<3:
			if Activity.faceit_busy(c,id,busy_index) or Activity.dm_busy(c,id,day,minute) or Activity.aim_busy(p,day,minute) or not Activity.commitment(c,p,day,minute).is_empty(): continue
		var weight := activity_weight(c,p,true,day,first_prize)
		if weight<=0.0: continue
		if max_elo>0:
			if aim_state.is_empty(): aim_state=state(c)
			if _cup_rating_from_state(aim_state,p)>max_elo: continue
		if not evening.is_empty():
			if not _wants_evening_cup(c,p,evening,day,int(evening.get("open",0)),true,public_field): continue
			# Once interested, all candidates compete for an arrival slot on
			# equal terms; don't apply the old pro penalty a second time.
			weight=1.0
		var draw := rng.randf()
		if all_arrivals:
			# Retain the exact old RNG consumption and all eligibility work.
			# The floating priority cannot affect the canonical signup order.
			result.append(id)
			continue
		var priority := -log(maxf(0.0000001,draw))/weight
		if evening.is_empty() and prefer_special and Special.is_identity(id) and Special.wants_cup(day):
			if not id in World.live_ids(c) and not Activity.dm_busy(c,id,day,minute):
				priority=-1.0
		candidates.append({"id":id,"priority":priority})
	if all_arrivals: return result
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a["priority"])<float(b["priority"]))
	for i in range(mini(count,candidates.size())):
		result.append(candidates[i]["id"])
	return result

static func eligible_players(c: Dictionary) -> Array:
	var pool: Array = []
	var blocked: Array = Rules.social(c)["blocked"]
	var live := World.live_ids(c)
	var hour := Rules.queue_hour(c)
	var day := int(c["day"])
	var busy_index := Activity.faceit_busy_index(c)
	for p in c.get("faceit_players", []):
		var id := str(p["id"])
		if id in blocked or id in live or p.has("retired_day") or Moderation.banned(c,id) or not Activity.can_train_aim(c,p,day,int(c.get("calendar",{}).get("minute",hour*60)),busy_index):
			continue
		pool.append(p)
	return pool

# The old per-discipline projection is still needed for cash invitations and
# historical diagnostics. Ranked duels use all arrivals, not that projection.
static func _cash_arrival_end(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	var hour := floori(float(minute)/60.0)
	var interest := float(Activity.life_roll(p,day,"aim-arrival/%d"%hour,10000))/10000.0
	if interest>=activity_weight(c,p): return -1
	var arrival := Activity.life_roll(p,day,"aim-minute/%d"%hour,48)
	var patience := 5+Activity.life_roll(p,day,"aim-patience/%d"%hour,8)
	if minute%60<arrival or minute%60>=arrival+patience: return -1
	return (day-1)*1440+hour*60+arrival+patience

# Ranked arrivals use all 60 minutes. The time to live is tied to the
# source hour/day, not to the hour in which the UI happens to poll.
const RANKED_MAX_PATIENCE := 12

static func _ranked_window(c: Dictionary,p: Dictionary,start: int,now: int,after: int,minute_roll: int=-1) -> Vector2i:
	if start<0 or after>=start+59: return Vector2i.ZERO
	var day := floori(float(start)/1440.0)+1
	var hour := floori(float(start%1440)/60.0)
	var arrival := start+(minute_roll if minute_roll>=0 else Activity.life_roll(p,day,"aim-minute/%d"%hour,60))
	if arrival<=after or now<arrival or now>=arrival+RANKED_MAX_PATIENCE: return Vector2i.ZERO
	var until := arrival+5+Activity.life_roll(p,day,"aim-patience/%d"%hour,8)
	if now>=until: return Vector2i.ZERO
	var interest := float(Activity.life_roll(p,day,"aim-arrival/%d"%hour,10000))/10000.0
	return Vector2i(arrival,until) if interest<activity_weight(c,p,false,day) else Vector2i.ZERO

static func _arrival(c: Dictionary,p: Dictionary,now: int,after: int=-1,current_roll: int=-1) -> Vector2i:
	var start := now-posmod(now,60)
	# If two windows overlap, keep the first invitation's original deadline.
	if now-start<RANKED_MAX_PATIENCE-1:
		var carry := _ranked_window(c,p,start-60,now,after)
		if carry.y>now: return carry
	# The cached minute belongs only to the current hour, never its tail.
	return _ranked_window(c,p,start,now,after,current_roll)

static func _arrival_end(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	var window:=_arrival(c,p,(day-1)*1440+minute)
	return window.y if window.y>0 else -1

static func queue_snapshot(c: Dictionary) -> Dictionary:
	var pools := {"RIFLE":[],"PISTOL":[],"AWP":[]}
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))
	var hour := floori(float(minute)/60.0)
	for p in eligible_players(c):
		if _cash_arrival_end(c,p,day,minute)<0: continue
		var preferred: String = MODES[Activity.life_roll(p,day,"aim-mode/%d"%hour,MODES.size())]
		pools[preferred].append(p)
	return pools

const DECLINE_MINUTES := 30
const DECLINE_ELO := 5

static func _restricted_until(s: Dictionary,id: String) -> int:
	var limits: Variant=s.get("ranked_suspensions")
	if not limits is Dictionary or not Schema.compatible(limits.get(id),0): return 0
	return int(limits[id])

static func ranked_wait(c: Dictionary,id: String="you") -> int:
	return maxi(0,_restricted_until(state(c),id)-_stamp(c))

static func _last_dispatch(s: Dictionary) -> int:
	return int(s.npc_duel_stamp) if Schema.compatible(s.get("npc_duel_stamp"),0) and s.get("npc_waiting") is Dictionary else -1

static func ranked_pool(c: Dictionary,for_display: bool=false) -> Array:
	var s:=state(c)
	var pool: Array=[]
	var day:=int(c.get("day",1))
	var minute:=int(c.get("calendar",{}).get("minute",480))
	var previous:=_last_dispatch(s)
	var blocked: Array=Rules.social(c)["blocked"]
	var candidates: Variant=null
	# In a settled minute _scan_arrivals rejects every non-waiter. Only
	# the counter can ignore roster order. Pairing and unsampled minutes
	# always use the full ordered scan. Never count the waiting map raw:
	# blocks, other commitments, expiry and the human reserve still apply.
	if for_display and previous>=0 and previous==(day-1)*1440+minute and not c.has("_calendar_checkpoint_inflight"):
		var waiting: Dictionary=s["npc_waiting"]
		if waiting.is_empty(): return pool
		# Normal dispatch leaves at most a spare and a held offer. A long
		# legacy list uses one linear scan, not many fallback ID lookups.
		if waiting.size()<=2:
			var roster: Array=c.get("faceit_players",[])
			candidates=[]
			for id in waiting:
				var person:=Accounts.RosterLookup.active(roster,str(id))
				if not person.is_empty(): candidates.append(person)
	_scan_arrivals(c,s,day,minute,previous,blocked,pool,{},false,null,candidates)
	return pool

# The owner of a match draws once, after finding two different opponents.
# Neither a participant's choice of training/cash mode nor ability enters it.
static func draw_ranked_mode(rng: RandomNumberGenerator) -> String:
	return MODES[rng.randi_range(0,MODES.size()-1)]

static func _ranked_partner(s: Dictionary,anchor: Dictionary,pool: Array,offset: int=0,unavailable_to_human: Dictionary={}) -> int:
	var index := -1
	var distance := 999999
	var id := str(anchor.get("id","you"))
	var target := _rating_from_state(s,anchor)
	var human_rating: Variant=s.get("elo")
	var current_rating: bool=int(s.get("rating_version",0))>=RATING_VERSION and s.get("npc_delta") is Dictionary and human_rating is int and human_rating>=0 and human_rating<=4000
	var count:=pool.size()
	for j in range(count):
		var i := j if offset==0 else posmod(offset+j,count)
		var peer: Dictionary=pool[i]
		var peer_id:=str(peer.get("id",""))
		if peer_id.is_empty() or peer_id==id: continue
		if (id=="you" and unavailable_to_human.has(peer_id)) or (peer_id=="you" and unavailable_to_human.has(id)): continue
		var gap := absi(_rating_from_state(s,peer)-target)
		if gap<distance:
			index=i
			distance=gap
			# Zero cannot be beaten, and the original comparison retains
			# the first tie in this exact wrapped order. Legacy ratings can
			# normalize later profiles via Attributes.ensure: keep all of them.
			if current_rating and gap==0: break
	return index

# One saved offer per career, shared by every browser tab and the coach.
# Unavailability ends the pairing, not the draw: waiting for the NPC to walk
# away cannot reroll the discipline. No extra timeout or unattended penalty.
static func ranked_offer(c: Dictionary) -> Dictionary:
	var s := state(c)
	var saved: Variant=s.get("ranked_offer")
	if not saved is Dictionary or saved.is_empty(): return {}
	for key in ["ticket","created","until"]:
		if not Schema.compatible(saved.get(key),0): return {}
	if not Schema.compatible(s.get("ranked_ticket"),0) or int(saved.ticket)<=0 or int(saved.ticket)!=int(s.ranked_ticket): return {}
	var id := str(saved.get("id",""))
	var now := _stamp(c)
	if id in ["","you"] or not saved.get("mode","") in MODES or int(saved.created)>now or int(saved.until)<=now: return {}
	if _restricted_until(s,"you")>now or _restricted_until(s,id)>now: return {}
	var p := World.profile(c,id)
	if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id) or Rules.is_blocked(c,id) or id in World.live_ids(c): return {}
	var day := int(c.get("day",1))
	var minute := now-(day-1)*1440
	# An issued ticket keeps its persisted deadline, including a ticket
	# drawn by the previous 48-minute schedule. Still check real availability.
	if int(saved.until)-int(saved.created)>RANKED_MAX_PATIENCE: return {}
	if not Activity.can_train_aim(c,p,day,minute): return {}
	return saved.duplicate()

static func find_ranked(c: Dictionary,seed_value: int) -> Dictionary:
	if ranked_wait(c)>0 or Injuries.blocked(c,int(c.get("day",1))): return {}
	var existing := ranked_offer(c)
	if not existing.is_empty(): return existing
	var s := state(c)
	var pool := ranked_pool(c)
	if pool.is_empty(): return {}
	var index := _ranked_partner(s,c,pool,posmod(seed_value,pool.size()))
	if index<0: return {}
	return _issue_ranked(c,s,pool[index],seed_value)

static func _issue_ranked(c: Dictionary,s: Dictionary,p: Dictionary,seed_value: int) -> Dictionary:
	var now := _stamp(c)
	var day := int(c.get("day",1))
	var until := _arrival_end(c,p,day,now-(day-1)*1440)
	if until<=now: return {}
	var mode := str(s.get("ranked_draw",""))
	if not mode in MODES:
		var rng := RandomNumberGenerator.new()
		rng.seed=seed_value ^ 0x41D97
		mode=draw_ranked_mode(rng)
		s["ranked_draw"]=mode
	var serial := int(s.ranked_ticket) if Schema.compatible(s.get("ranked_ticket"),0) else 0
	s["ranked_ticket"]=maxi(0,serial)+1
	s["ranked_offer"]={"id":str(p.id),"mode":mode,"ticket":s.ranked_ticket,"created":now,"until":until}
	return s.ranked_offer.duplicate()

# Consume only after the career clock has actually reserved the activity.
# A stale click, tab close, or failed reservation cannot consume a new offer.
static func take_ranked(c: Dictionary,ticket: int) -> bool:
	var s := state(c)
	var pending: Variant=s.get("ranked_offer")
	if ticket<=0 or not pending is Dictionary or int(pending.get("ticket",0))!=ticket: return false
	s.erase("ranked_offer")
	s.erase("ranked_draw")
	return true

static func decline_ranked(c: Dictionary,ticket: int,actor: String="you") -> Dictionary:
	var offer := ranked_offer(c)
	if offer.is_empty() or int(offer.ticket)!=ticket or actor not in ["you",str(offer.id)]: return {}
	var person := c if actor=="you" else World.profile(c,actor)
	if person.is_empty() or not take_ranked(c,ticket): return {}
	var s := state(c)
	var old := _rating_from_state(s,person)
	var modern := int(s.rating_version)>=RATING_VERSION
	var next := maxi(0 if modern else 100,old-DECLINE_ELO)
	if actor=="you":
		s.elo=next
	elif modern:
		s.npc_delta[actor]=next
	else:
		s.npc_delta[actor]=clampi(int(s.npc_delta.get(actor,0))+next-old,-800,800)
	var until := _stamp(c)+DECLINE_MINUTES
	if not s.get("ranked_suspensions") is Dictionary: s["ranked_suspensions"]={}
	s.ranked_suspensions[actor]=until
	# The other party was never booked for play: their original search
	# window remains intact. Do not write a loss, practice or duel history.
	return {"actor":actor,"until":until,"delta":_rating_from_state(s,person)-old}

static func queue_pool(c: Dictionary,mode: String = "RIFLE") -> Array:
	if not mode in MODES: return []
	return queue_snapshot(c)[mode]

static func opponents(c: Dictionary, count: int, seed_value: int, mode: String = "RIFLE") -> Array:
	if count<=0 or not mode in MODES: return []
	var pool := queue_pool(c,mode)
	var candidates: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var aim_state := state(c)
	var target := int(aim_state["elo"])
	var own_power := power(c, mode)
	for p in pool:
		var id := str(p["id"])
		# Stable availability for the current hour prevents endless search rerolls
		# from forcing an elite professional into the queue.
		candidates.append({"id": id, "distance": absf(float(_rating_from_state(aim_state,p) - target)) + absf(power(p, mode) - own_power) * 3.0 + rng.randf_range(0.0, 180.0)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["distance"]) < float(b["distance"]))
	var ids: Array = []
	for row in candidates:
		var id := str(row["id"])
		if not Moderation.banned(c, id):
			ids.append(id)
		if ids.size() >= count:
			break
	return ids

# A worker owns one task, including its RNG and result. Resolve attributes
# and form on the coordinator in pairing order before releasing the profiles.
class DuelTask:
	var sa: float
	var sb: float
	var av: float
	var bv: float
	var seed_value: int
	var a: String
	var b: String
	var name: String
	var mode: String
	var result: Dictionary={}

static func _prepare_duel(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> DuelTask:
	if a.is_empty() or b.is_empty() or not mode in MODES: return null
	var task:=DuelTask.new()
	task.sa=power(a,mode)+Form.modifier(Form.ensure(a))*0.65
	task.sb=power(b,mode)+Form.modifier(Form.ensure(b))*0.65
	task.av=float(Attributes.ensure(a).get("consistency",50.0))
	task.bv=float(Attributes.ensure(b).get("consistency",50.0))
	task.a=str(a.get("id","you"))
	task.b=str(b.get("id","you"))
	task.name=str(b.get("name",b.get("player_name","")))
	task.mode=mode
	task.seed_value=seed_value
	return task

static func _seed_duel(task: DuelTask) -> Dictionary:
	if task==null: return {}
	var rng:=RandomNumberGenerator.new()
	rng.seed=task.seed_value
	var sa:=task.sa+rng.randfn(0.0,5.0-task.av*0.035)
	var sb:=task.sb+rng.randfn(0.0,5.0-task.bv*0.035)
	return {"rng":rng,"seed":task.seed_value,"sa":sa,"sb":sb,"score":[0,0],"rounds":[],"momentum":0.0,"a":task.a,"b":task.b,"name":task.name,"mode":task.mode,"map":map_for_mode(task.mode,task.seed_value)}

static func create_duel_session(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> Dictionary:
	return _seed_duel(_prepare_duel(a,b,mode,seed_value))

# Only for fresh NPC duels. Interactive rounds can be paused, restored
# or request cosmetic events, and keep the full per-round validation.
static func _run_duel_task(task: DuelTask) -> void:
	if task==null: return
	var session:=_seed_duel(task)
	var rng: RandomNumberGenerator=session.rng
	var difference:=float(session.sa)-float(session.sb)
	var momentum:=0.0
	var score: Array=session.score
	var rounds: Array=session.rounds
	while score[0]<13 and score[1]<13:
		var winner:=_duel_winner(rng,difference,momentum)
		score[winner]+=1
		momentum=_duel_momentum(momentum,winner)
		rounds.append(winner)
	session.momentum=momentum
	task.result=duel_result(session)

static func _duel_winner(rng: RandomNumberGenerator,difference: float,momentum: float) -> int:
	var chance:=1.0/(1.0+exp(-(difference+momentum)/22.0))
	return 0 if rng.randf()<clampf(chance,0.08,0.92) else 1

static func _duel_momentum(momentum: float,winner: int) -> float:
	return clampf(momentum*0.6+(1.2 if winner==0 else -1.2),-3.0,3.0)

# Cosmetic kill-cam details use an independent seed. They never consume the
# match RNG, so scores, Elo and every existing duel outcome remain unchanged.
static func _duel_visual_damage(weapon: String, zone: String) -> int:
	var weapon_damage: Dictionary = DUEL_DAMAGE_PER_SHOT.get(weapon,DUEL_DAMAGE_PER_SHOT["RIFLE"])
	var damage := maxi(1,int(weapon_damage.get(zone,weapon_damage.get("BODY",27))))
	# A leg hit is never lethal in one bullet. AWP body hits also need a follow-up.
	if zone == "LEGS" or (weapon == "AWP" and zone == "BODY"):
		damage = mini(damage,DUEL_TARGET_HP-1)
	return damage

static func _duel_round_visual_event(session: Dictionary, winner: int) -> Dictionary:
	var rounds: Array = session.get("rounds", [])
	var round_number := rounds.size()
	var mode := str(session.get("mode", "RIFLE"))
	var event_rng := RandomNumberGenerator.new()
	var event_seed := posmod(int(session.get("seed", 1)) * 104729 + round_number * 13007 + 7919, 2147483647) + 1
	event_rng.seed = event_seed
	# The lobby has exactly three duel classes; never invent individual gun models.
	var weapon := mode if mode in MODES else "RIFLE"
	var zone_roll := event_rng.randf()
	var zone := "BODY"
	if mode == "AWP":
		zone = "HEAD" if zone_roll < 0.62 else ("BODY" if zone_roll < 0.92 else "LEGS")
	elif mode == "PISTOL":
		zone = "HEAD" if zone_roll < 0.28 else ("BODY" if zone_roll < 0.93 else "LEGS")
	else:
		zone = "HEAD" if zone_roll < 0.31 else ("BODY" if zone_roll < 0.93 else "LEGS")
	var damage_per_shot := _duel_visual_damage(weapon,zone)
	var shots := maxi(1,ceili(float(DUEL_TARGET_HP)/float(damage_per_shot)))
	var total_damage := mini(DUEL_TARGET_HP,damage_per_shot*shots)
	return {"round":round_number,"winner":winner,"loser":1-winner,"mode":mode,"weapon":weapon,"zone":zone,"shots":shots,"damage_per_shot":damage_per_shot,"total_damage":total_damage,"target_hp":DUEL_TARGET_HP,"reaction_ms":event_rng.randi_range(145,285)}

# A single shared round engine keeps live duels and background NPC matches deterministic.
static func play_duel_round(session: Dictionary) -> int:
	if session.is_empty(): return -1
	var rng_value: Variant = session.get("rng")
	if not rng_value is RandomNumberGenerator: return -1
	var score: Array = session.get("score",[])
	if score.size()!=2 or maxi(int(score[0]),int(score[1]))>=13: return -1
	var rng: RandomNumberGenerator = rng_value
	var sa := float(session.get("sa",0.0))
	var sb := float(session.get("sb",0.0))
	var momentum := float(session.get("momentum",0.0))
	var winner:=_duel_winner(rng,sa-sb,momentum)
	score[winner] = int(score[winner])+1
	momentum=_duel_momentum(momentum,winner)
	var timeline: Array = session.get("rounds",[])
	timeline.append(winner)
	session["score"] = score
	session["rounds"] = timeline
	session["momentum"] = momentum
	if bool(session.get("visual_events_enabled", false)):
		session["last_event"] = _duel_round_visual_event(session, winner)
	return winner

static func duel_finished(session: Dictionary) -> bool:
	var score: Array = session.get("score",[])
	return score.size()==2 and maxi(int(score[0]),int(score[1]))>=13

static func duel_result(session: Dictionary) -> Dictionary:
	if not duel_finished(session): return {}
	var score: Array = session.get("score",[])
	var timeline: Array = session.get("rounds",[])
	var counted := [0,0]
	for raw in timeline:
		if raw not in [0,1] or maxi(counted[0],counted[1])>=13: return {}
		counted[int(raw)]+=1
	if counted[0]!=int(score[0]) or counted[1]!=int(score[1]) or maxi(counted[0],counted[1])!=13: return {}
	var result := {"a":str(session.get("a","you")),"b":str(session.get("b","you")),"name":str(session.get("name","")),"mode":str(session.get("mode","RIFLE")),"map":str(session.get("map",map_for_mode(str(session.get("mode","RIFLE")),0))),"our_score":int(score[0]),"enemy_score":int(score[1]),"won":int(score[0])>int(score[1]),"rounds":timeline.duplicate()}
	if str(session.get("session_kind",""))=="CUP":
		for key in ["cup_seed","cup_stage","cup_map"]: result[key]=session.get(key,-1)
	return result

static func _play_session_to_end(session: Dictionary) -> Dictionary:
	if session.is_empty(): return {}
	while not duel_finished(session):
		if play_duel_round(session)<0: break
	return duel_result(session)

static func simulate(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> Dictionary:
	return _play_session_to_end(create_duel_session(a,b,mode,seed_value))

# NPC rankings and player rankings share the same Elo offsets, but personal
# career history, energy and FACEIT rating are never changed by NPC duels.
static func _record_npc(c: Dictionary, p: Dictionary, won: bool, delta: int, duel: Dictionary = {}, side_a: bool = true) -> void:
	var s := state(c)
	var id := str(p["id"])
	var offsets: Dictionary = s["npc_delta"]
	var old := _rating_from_state(s,p)
	var stats: Dictionary = s["npc_stats"].get(id,{}) if s["npc_stats"].get(id,{}) is Dictionary else {}
	Schema.fill(stats,{"played":0,"wins":0,"losses":0,"peak":old})
	if int(s["rating_version"])>=RATING_VERSION:
		offsets[id] = clampi(old+delta,0,4000)
		if bool(duel.get("ranked",not bool(duel.get("friendly_challenge",false)))):
			stats["ranked_played"] = int(stats.get("ranked_played",0))+1
	else:
		offsets[id] = clampi(int(offsets.get(id,0))+delta,-800,800)
	stats["played"] = int(stats["played"])+1
	stats["wins"] = int(stats["wins"])+int(won)
	stats["losses"] = int(stats["losses"])+int(not won)
	var new_rating := _rating_from_state(s,p)
	stats["peak"] = maxi(int(stats["peak"]),new_rating)
	DailyProfile.duel(s,id,int(duel.get("day",c.get("day",1))),str(duel.get("mode","")),won,maxi(old,new_rating))
	if not duel.is_empty():
		var modes: Dictionary = stats.get("mode_stats",{}) if stats.get("mode_stats",{}) is Dictionary else {}
		var mode := str(duel.get("mode",""))
		var mode_row: Dictionary = modes.get(mode,{"played":0,"wins":0})
		mode_row["played"] = int(mode_row["played"])+1
		mode_row["wins"] = int(mode_row["wins"])+int(won)
		modes[mode] = mode_row
		stats["mode_stats"] = modes
		var recent: Array = stats.get("recent",[]) if stats.get("recent",[]) is Array else []
		var opponent := str(duel.get("b","")) if side_a else str(duel.get("a",""))
		var opponent_name := str(duel.get("name",opponent)) if side_a else str(duel.get("a_name",opponent))
		recent.push_front({"day":int(duel.get("day",c.get("day",1))),"opponent":opponent,"name":opponent_name,"mode":mode,"score":int(duel["our_score"] if side_a else duel["enemy_score"]),"against":int(duel["enemy_score"] if side_a else duel["our_score"]),"won":won,"ranked":bool(duel.get("ranked",not bool(duel.get("friendly_challenge",false)))),"delta":new_rating-old})
		while recent.size()>20: recent.pop_back()
		stats["recent"] = recent
	s["npc_stats"][id] = stats

static func advance_npc_duels(c: Dictionary, day: int, excluded: Array = [], at_minute: int = -1, archive: Dictionary = {}, search: Dictionary = {}, dispatch: Variant = null) -> int:
	var result: Dictionary={}
	# With no tree there is no suspension point (including prehistory).
	_begin_npc_duels(c,day,excluded,at_minute,archive,null,search,result,dispatch)
	return int(result.get("completed",0))

# The bucket holds only immutable slot numbers from one physical roster.
# Merge last poll's waiters at their original positions; a carried arrival
# can also be due this minute. Do not iterate in hash or deadline order.
static func _poll_rows(roster: Array,dispatch: Variant,waiting: Dictionary,offset: int,prepared: Variant=null) -> Array:
	var slots: Array=prepared if prepared is Array else dispatch.aim.due.get(offset,[])
	if not waiting.is_empty():
		slots=slots.duplicate()
		for id in waiting:
			var position:=int(dispatch.slot_of.get(id,-1))
			if position<0: continue
			var insertion:=slots.bsearch(position)
			if insertion==slots.size() or slots[insertion]!=position:
				slots.insert(insertion,position)
	var rows: Array=[]
	for slot in slots: rows.append(roster[slot])
	return rows

# Both searches read the same rolling supply. A new arrival is checked once;
# only genuinely waiting entrants may carry over into a later poll. Recheck
# their original expiry, interest, suspension and physical calendar every time.
# Busy people never join retroactively merely because they became free.
static func _scan_arrivals(c: Dictionary,s: Dictionary,day: int,minute: int,previous: int,excluded: Array,pool: Array,entered: Dictionary,autonomous: bool,tree: SceneTree=null,candidates: Variant=null, dispatch: Variant = null) -> void:
	var now := (day-1)*1440+minute
	var waiting: Dictionary=s.npc_waiting if previous>=0 else {}
	# Fast path for a regular poll: the clock and salt are common to the
	# whole cohort. Only newly due IDs and carry-overs need full life checks.
	var hour_start:=now-posmod(now,60)
	var salt:="aim-minute/%d"%floori(float(minute)/60.0)
	var reserve:=NPC_DUEL_RESERVE if autonomous else Activity.AIM_RESERVE
	var deadline: int=Time.get_ticks_usec()+4000 if dispatch==null else dispatch.frame.scan_deadline()
	var roster: Array=candidates if candidates is Array else c.get("faceit_players",[])
	var pre_career := bool(c.get("_world_generation_active",false))
	# Use the clock index only for adjacent polls. At :00, waiters and
	# :58/:59 of the indexed previous hour retain their original windows.
	# Jumps, date/roster changes and UI requests keep the broad lookup.
	var adjacent: bool=dispatch!=null and (tree!=null or pre_career) and autonomous and candidates==null and previous>=0 and now-previous==RANKED_POLL_MINUTES and minute%RANKED_POLL_MINUTES==0 and dispatch.prepare(c)
	var regular: bool=adjacent and previous>=hour_start
	var grouped: bool=regular and dispatch.aim.hour==hour_start
	var world_seed:=str(c.get("world_seed","")) if adjacent else ""
	# The ordered group only knows when to check each slot. Reuse its
	# exact arrival-minute roll only for the same identity/date/salt.
	# A rewind or detached career goes through the original formula.
	var same_roll_source: bool=grouped and dispatch.aim.roll_day==day and dispatch.aim.roll_salt==salt and dispatch.aim.roll_seed==world_seed
	var available_rolls: Dictionary=dispatch.aim.minute_rolls if same_roll_source and dispatch.aim.roll_poll==previous else {}
	# Manual MAX advances by just one poll. Build on that first scan too,
	# then reuse only the ordered slot numbers for the same absolute hour.
	var building: bool=adjacent and not grouped
	var prepared_minutes: Dictionary={}
	var prepared: Dictionary={}
	if building and dispatch.aim.rolls!=null:
		prepared=dispatch.aim.rolls.at(day,minute)
		prepared_minutes=prepared.get("aim",{})
	var wrapped: bool=adjacent and now==hour_start and dispatch.aim.hour==hour_start-60
	var tail: Dictionary={}
	if wrapped:
		for position in dispatch.aim.due.get(60,[]): tail[roster[position]["id"]]=true
	var version: int=int(dispatch.revision) if building else -1
	var buckets: Dictionary={}
	var minute_rolls: Dictionary={}
	var slot: int=-1
	# On a normal hour change, only :58/:59 from the previous hour,
	# :00 now and current waiters can have a live invitation. Without
	# the previous index keep the complete scan, including after a jump.
	var indexed: bool=building and (regular or wrapped) and prepared.get("poll_minutes")==RANKED_POLL_MINUTES and prepared.get("ids")==dispatch.aim.ids and prepared_minutes.size()==roster.size()
	if indexed:
		buckets=prepared["due"]
		minute_rolls=prepared_minutes
		var carry_ids:=waiting
		if wrapped and not tail.is_empty():
			carry_ids=waiting.duplicate()
			carry_ids.merge(tail)
		roster=_poll_rows(roster,dispatch,carry_ids,0,buckets.get(now-hour_start,[]))
	if grouped:
		roster=_poll_rows(roster,dispatch,waiting,now-hour_start)
		if roster.is_empty():
			if same_roll_source: dispatch.aim.roll_poll=now
			return
	var members: Variant=dispatch.room_members(c) if dispatch is Object and dispatch.has_method("room_members") else null
	var busy := Activity.faceit_busy_index(c,members)
	for id in excluded: busy[Accounts.owner_id(str(id))]=true
	busy["you"]=true
	# Carry-overs and hour boundaries retain the original two-window path.
	var native:=grouped and regular and SimBatch.enabled and SimBatch.clock_batches and reserve<=Activity.CUP_FACEIT_RESERVE and not pre_career
	var answers:=PackedFloat64Array()
	var first:=0
	var inputs: SharedQueue._ScanInputs=null
	for pos in roster.size():
		var p: Variant=roster[pos]
		if tree!=null and Time.get_ticks_usec()>=deadline:
			answers.clear()
			inputs=null
			await tree.process_frame
			deadline=Time.get_ticks_usec()+4000 if dispatch==null else dispatch.frame.scan_deadline()
		var id := str(p.get("id",""))
		var carry:=waiting.has(id)
		var arrival:=int(available_rolls.get(id,-1)) if grouped else -1
		if indexed:
			arrival=int(prepared_minutes[id])
		elif building:
			# Learn the deterministic due slot on the first normal scan.
			# Include waiters too: they can leave before their own arrival.
			slot+=1
			arrival=int(prepared_minutes.get(id,-1))
			if arrival<0: arrival=Activity.life_roll(p,day,salt,60)
			minute_rolls[id]=arrival
			var poll:=arrival+posmod(-arrival,RANKED_POLL_MINUTES)
			if not buckets.has(poll): buckets[poll]=[]
			buckets[poll].append(slot)
		if pre_career and not _present_in_prehistory(p): continue
		if not grouped and not carry and previous>=hour_start:
			if previous==now: continue
			var due:=hour_start+(arrival if building else Activity.life_roll(p,day,salt,60))
			if due<=previous or due>now: continue
		if id.is_empty() or busy.has(id) or p.has("retired_day") or Accounts.owner_id(id)!=id: continue
		# Other owners have no prior invitation after the last poll. Only a
		# zero-minute roll in this hour can yield a fresh arrival now.
		if wrapped and not carry and not tail.has(id):
			if arrival<0: arrival=Activity.life_roll(p,day,salt,60)
			if arrival!=0: continue
		if native and not carry:
			if pos>=first+answers.size():
				first=pos
				if inputs==null: inputs=SharedQueue._scan_inputs(c,day,minute,false)
				var last:=mini(first+64,roster.size())
				if not inputs.guards.is_empty():
					answers=SimBatch.run(roster,[SimBatch.DUELS,day,minute,inputs.guards,first,last,busy,waiting,previous])
				if answers.size()!=last-first:
					answers.clear()
					native=false
			if native and answers[pos-first]>=0 and not p.is_read_only() and p.get("condition") is Dictionary and not p.condition.is_read_only():
				var encoded:=int(answers[pos-first])
				if encoded>0 and _restricted_until(s,id)<=now and not Moderation.banned(c,id,day):
					pool.append(p)
					entered[id]=encoded-1
					busy[id]=true
				continue
		var window:=_arrival(c,p,now,-1 if carry else previous,arrival)
		if window.y<=now or _restricted_until(s,id)>now or int(p.get("npc_activity",{}).get("until",0))>now: continue
		if Moderation.banned(c,id,day) or not Activity.can_train_aim(c,p,day,minute,busy,reserve): continue
		pool.append(p)
		entered[id]=window.x
		busy[id]=true
	if building and dispatch.prepare(c) and version==dispatch.revision:
		dispatch.aim.due=buckets
		dispatch.aim.hour=hour_start
		dispatch.aim.minute_rolls=minute_rolls
		dispatch.aim.roll_day=day
		dispatch.aim.roll_salt=salt
		dispatch.aim.roll_seed=world_seed
		dispatch.aim.roll_poll=now
	elif same_roll_source and dispatch.aim.hour==hour_start and dispatch.aim.roll_day==day and dispatch.aim.roll_salt==salt and dispatch.aim.roll_seed==world_seed:
		dispatch.aim.roll_poll=now

static func _ordinary_pool(c: Dictionary,s: Dictionary,day: int,minute: int,excluded: Array) -> Array:
	var pool: Array=[]
	_scan_arrivals(c,s,day,minute,_last_dispatch(s),excluded,pool,{},true)
	return pool

static func _present_in_prehistory(p: Variant) -> bool:
	return not p is Dictionary or not bool(p.get("cs2_media_live_debut_v1",false))

static func _archive_pool(c: Dictionary,s: Dictionary,day: int,minute: int,excluded: Array,rng: RandomNumberGenerator) -> Array:
	var players: Array=c.get("faceit_players",[])
	# Filter before random picks, not after: the old ordered pool, draw
	# range and RNG consumption must not change when tagged guests append.
	players=players.filter(_present_in_prehistory)
	if players.is_empty(): return []
	var unavailable: Dictionary={}
	for id in World.live_ids(c)+excluded: unavailable[str(id)]=true
	var pool: Array=[]
	var busy:=Activity.faceit_busy_index(c)
	var target:=mini(archive_duel_limit(day)-int(s.get("npc_duel_day_count",0)),rng.randi_range(4,8))
	for attempt in range(mini(players.size()*2,240)):
		var p: Dictionary=players[rng.randi_range(0,players.size()-1)]
		var id:=str(p["id"])
		if Special.is_identity(id) or (p.has("debut_day") and int(p["debut_day"])>day): continue
		if unavailable.has(id) or p.has("retired_day") or Moderation.banned(c,id,day) or not Activity.can_train_aim(c,p,day,minute,busy): continue
		unavailable[id]=true
		if rng.randf()>=activity_weight(c,p,false,day): continue
		pool.append(p)
		if pool.size()>=target*2: break
	return pool

static func _claim_dispatch(s: Dictionary,day: int,minute: int,historical: bool) -> bool:
	var previous:=int(s["npc_last_day"])
	if day<previous or minute<0 or minute>=1440: return false
	if day>previous:
		s["npc_duel_day_count"]=0
		s["npc_last_day"]=day
	if historical:
		if day>previous or not s.get("npc_duel_windows") is Array: s["npc_duel_windows"]=[]
		if minute in s["npc_duel_windows"] or int(s.get("npc_duel_day_count",0))>=archive_duel_limit(day): return false
		s["npc_duel_windows"].append(minute)
		return true
	# Persist a single absolute cursor rather than accumulating poll records.
	# Do not replay old batches on migration, or catch up on elapsed hours.
	var at := (day-1)*1440+minute
	if Schema.compatible(s.get("npc_duel_stamp"),0):
		if at<=int(s["npc_duel_stamp"]): return false
	elif day==previous:
		var old: Variant=s.get("npc_duel_windows")
		if not old is Array or minute in old:
			s["npc_duel_stamp"]=at
			s["npc_waiting"]={}
			s.erase("npc_duel_windows")
			return false
	s["npc_duel_stamp"]=at
	s.erase("npc_duel_windows")
	return true

static func _begin_npc_duels(c: Dictionary,day: int,excluded: Array,at_minute: int,archive: Dictionary,tree: SceneTree,search: Dictionary,out: Dictionary, dispatch: Variant = null) -> void:
	var historical := not archive.is_empty()
	var s := state(c)
	var duel_minute := int(c.get("calendar",{}).get("minute",480)) if at_minute<0 else at_minute
	var previous:=_last_dispatch(s)
	if (day<1)!=historical or not _claim_dispatch(s,day,duel_minute,historical):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day*9137+127+duel_minute*193+int(str(archive.get("seed","0")))
	var pool: Array=[]
	var denied: Dictionary={}
	var waiting: Dictionary={}
	var seeking:=false
	if historical:
		pool=_archive_pool(c,s,day,duel_minute,excluded,rng)
	else:
		var entered: Dictionary={}
		var ticket:=ranked_offer(c) if s.has("ranked_offer") else {}
		if not ticket.is_empty():
			excluded=excluded+[ticket.id]
			waiting[ticket.id]=true
		if tree!=null: await _scan_arrivals(c,s,day,duel_minute,previous,excluded,pool,entered,true,tree,null,dispatch)
		else: _scan_arrivals(c,s,day,duel_minute,previous,excluded,pool,entered,true,null,null,dispatch)
		var now:=(day-1)*1440+duel_minute
		# A live search is ephemeral. Only the resulting offer is persistent.
		# A personal block affects the human pair, never two other people's game.
		if not search.is_empty() and ticket.is_empty():
			var age:=now-int(search.since)
			seeking=age>=0 and age<=30 and _restricted_until(s,"you")<=now and not Injuries.blocked(c,day) and bool(search.active.call())
		if seeking:
			entered["you"]=int(search.since)
			pool.append({"id":"you"})
			for id in Rules.social(c)["blocked"]: denied[Accounts.owner_id(str(id))]=true
			# A live player session can take longer. If only a short gap is
			# free, keep the NPC in the pool for a compatible NPC peer.
			for p in pool:
				if p.id!="you" and Activity.cup_overlaps(p,day,duel_minute,Activity.AIM_RESERVE): denied[p.id]=true
		for p in pool:
			if p.id!="you": waiting[p.id]=true
		s["npc_waiting"]=waiting
		# Oldest initiates. Ties rotate deterministically; nearest Elo wins.
		if pool.size()>=2:
			var priority: Dictionary={}
			var order_salt:="ranked-order/%d"%duel_minute
			for p in pool: priority[p.id]=Activity.life_roll(p,day,order_salt,2147483647)
			pool.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
				if entered[a.id]!=entered[b.id]: return entered[a.id]>entered[b.id]
				return priority[a.id]>priority[b.id])
	var completed := 0
	# Only the calendar owner can suspend settlement. Historical generation
	# and callers without that checkpoint keep the original synchronous route.
	var cooperative:=tree!=null and pool.size()>=4 and Scheduler.capacity()>=2
	# A regular NPC poll admits each physical ID once. Until publication
	# v2 ratings are read-only. Keep them aligned with the sorted pool.
	var ratings: Array[int]=[]
	if cooperative and not historical and not seeking and pool.size()>=8 and int(s["rating_version"])>=RATING_VERSION:
		for peer in pool: ratings.append(_rating_from_state(s,peer))
	var jobs: Array[Dictionary]=[]
	var frame:=Time.get_ticks_usec()
	while pool.size()>=2:
		if tree!=null and Time.get_ticks_usec()-frame>=4000:
			await tree.process_frame
			frame=Time.get_ticks_usec()
			ratings.clear()
		var a: Dictionary = pool.pop_back()
		if seeking and not bool(search.active.call()):
			seeking=false
			if a.id=="you": continue
			for i in range(pool.size()):
				if pool[i].id=="you":
					pool.remove_at(i)
					break
		var best:=-1
		var cached_rating:=-1
		if ratings.is_empty():
			best=_ranked_partner(s,a,pool,0,denied)
		else:
			cached_rating=ratings.pop_back()
			var distance:=4001
			for i in range(ratings.size()):
				var gap:=absi(ratings[i]-cached_rating)
				if gap<distance:
					best=i
					distance=gap
					if gap==0: break
			ratings.remove_at(best)
		if best<0: continue
		var b: Dictionary = pool.pop_at(best)
		if a.id=="you" or b.id=="you":
			seeking=false
			_issue_ranked(c,s,b if a.id=="you" else a,int(search.seed))
			continue
		var a_rating:=cached_rating if cached_rating>=0 else _rating_from_state(s,a)
		waiting.erase(a.id)
		waiting.erase(b.id)
		var mode := draw_ranked_mode(rng)
		Activity.reserve_aim(a,day,duel_minute,NPC_DUEL_MINUTES)
		Activity.reserve_aim(b,day,duel_minute,NPC_DUEL_MINUTES)
		var duel_seed := rng.randi()
		if cooperative:
			# The pairing pool contains distinct physical NPCs. Session creation
			# normalizes their attributes on the coordinator before workers run.
			# The private RNG, rounds and scores are the only worker-owned data.
			jobs.append({"a":a,"b":b,"a_rating":a_rating,"mode":mode,"seed":duel_seed,"task":_prepare_duel(a,b,mode,duel_seed)})
			continue
		var result := simulate(a,b,mode,duel_seed)
		_settle_npc_duel(c,s,a,b,a_rating,mode,duel_seed,result,day,duel_minute,historical,archive)
		completed += 1
	s["npc_duel_day_count"] = int(s.get("npc_duel_day_count",0))+completed
	out["completed"]=completed
	out["jobs"]=jobs

static func advance_npc_duels_cooperative(c: Dictionary,day: int,excluded: Array,duel_minute: int,tree: SceneTree,search: Dictionary={}, dispatch: Variant = null) -> int:
	if tree==null or not c.has("_calendar_checkpoint_inflight") or OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return advance_npc_duels(c,day,excluded,duel_minute,{},search)
	var prepared: Dictionary={}
	await _begin_npc_duels(c,day,excluded,duel_minute,{},tree,search,prepared,dispatch)
	var completed:=int(prepared.get("completed",0))
	var jobs: Array=prepared.get("jobs",[])
	if jobs.is_empty(): return completed
	var s:=state(c)
	var parallel_completed:=0
	if jobs.size()==1 and dispatch!=null and Time.get_ticks_usec()+1000<dispatch.frame.scan_deadline():
		var only: Dictionary=jobs[0]
		var task: DuelTask=only["task"]
		_run_duel_task(task)
		var single:=task.result if task!=null else {}
		if single.is_empty(): single=simulate(only["a"],only["b"],only["mode"],only["seed"])
		_settle_npc_duel(c,s,only["a"],only["b"],only["a_rating"],only["mode"],only["seed"],single,day,duel_minute,false,{})
		parallel_completed=1
	else:
		var tasks: Array[DuelTask]=[]
		for job in jobs: tasks.append(job["task"])
		var execute:=func(index: int):
			_run_duel_task(tasks[index])
		# Use the remaining MAX slice for one bounded duel (at most 25
		# rounds) while the pool computes its peers. Only private sessions
		# are touched; the coordinator still publishes in pairing order.
		var capacity:=Scheduler.capacity()
		if dispatch!=null and capacity>=2 and Time.get_ticks_usec()+1000<dispatch.frame.scan_deadline():
			var last:=tasks.size()-1
			var handle:=Scheduler.begin_cooperative(execute,last,capacity-1,Scheduler.WORLD,"Independent NPC AIM duels")
			execute.call(last)
			await Scheduler.finish_cooperative(handle,tree)
		else:
			await Scheduler.run_cooperative(execute,tasks.size(),capacity,tree,Scheduler.WORLD,"Independent NPC AIM duels")
		# Publish each duel exactly once, in the original pairing order.
		var frame:=Time.get_ticks_usec()
		for index in range(jobs.size()):
			if Time.get_ticks_usec()-frame>=4000:
				await tree.process_frame
				frame=Time.get_ticks_usec()
			var job: Dictionary=jobs[index]
			var result: Dictionary=tasks[index].result if tasks[index]!=null else {}
			if result.is_empty(): result=simulate(job["a"],job["b"],job["mode"],job["seed"])
			_settle_npc_duel(c,s,job["a"],job["b"],job["a_rating"],job["mode"],job["seed"],result,day,duel_minute,false,{})
			parallel_completed+=1
	s["npc_duel_day_count"] = int(s.get("npc_duel_day_count",0))+parallel_completed
	return completed+parallel_completed

static func _settle_npc_duel(c: Dictionary,s: Dictionary,a: Dictionary,b: Dictionary,a_rating: int,mode: String,duel_seed: int,result: Dictionary,day: int,duel_minute: int,historical: bool,archive: Dictionary) -> void:
	var won := bool(result["won"])
	result["ranked"] = true
	# The initial archive is ranked only; it must not create cash transactions.
	if not historical and money_wants(a,day,floori(float(duel_minute)/60.0)) and money_wants(b,day,floori(float(duel_minute)/60.0)) and _money_settle(c,str(a["id"]),str(b["id"]),5,won):
		result["money_stake"] = 5
		result["ranked"] = false
	var b_rating := rating(c,b)
	var expected := 1.0/(1.0+pow(10.0,float(b_rating-a_rating)/400.0))
	var delta := roundi(32.0*(float(int(won))-expected)) if bool(result["ranked"]) else 0
	# The current rating lookup is read-only after normalizing the ledger.
	# No receipt or Elo depends on a second normalization before either
	# profile is settled. Preserve the legacy Attributes.ensure path.
	if int(s.get("rating_version",0))<RATING_VERSION: b_rating=rating(c,b)
	result["day"] = day
	result["a_name"] = str(a["name"])
	_record_npc(c,a,won,delta,result,true)
	_record_npc(c,b,not won,-delta,result,false)
	Monthly.record(c,result,str(a["id"]),str(a["name"]),str(b["id"]),str(b["name"]))
	Attributes.practice_aim(a,mode,day)
	Form.update(a,"AIM_DUEL",day,1.0+float(int(result["our_score"])-int(result["enemy_score"]))/26.0,won,result["rounds"].size(),true)
	Attributes.practice_aim(b,mode,day)
	Form.update(b,"AIM_DUEL",day,1.0+float(int(result["enemy_score"])-int(result["our_score"]))/26.0,not won,result["rounds"].size(),true)
	result["day"] = day
	result["minute"] = duel_minute
	result["a_group"] = activity_group(c,a)
	result["b_group"] = activity_group(c,b)
	result["a_name"] = str(a["name"])
	result["a_delta"] = rating(c,a)-a_rating
	result["b_delta"] = rating(c,b)-b_rating
	if historical:
		result["seed"] = duel_seed
		result["a_before"] = a_rating
		result["b_before"] = b_rating
		result["a_after"] = rating(c,a)
		result["b_after"] = rating(c,b)
		archive["maps"].append(result.duplicate(true))
		archive["rounds"] = int(archive["rounds"])+result["rounds"].size()
	s["npc_history"].push_front(result)
	while s["npc_history"].size()>NPC_HISTORY_LIMIT:
		s["npc_history"].pop_back()


static func begin_prehistory(c: Dictionary, seed_value: int) -> Dictionary:
	var s := state(c)
	if int(s["rating_version"])<RATING_VERSION or s.has("prehistory") or int(s["played"])!=0 or not s["npc_stats"].is_empty(): return {}
	s["npc_last_day"] = -PREHISTORY_DAYS
	return {"version":RATING_VERSION,"seed":str(seed_value),"first_day":1-PREHISTORY_DAYS,"last_day":0,"maps":[],"rounds":0}

static func prehistory_day(c: Dictionary, day: int, archive: Dictionary) -> void:
	if archive.is_empty(): return
	for minute in _archive_duel_windows(day):
		advance_npc_duels(c,day,[],int(minute),archive)

static func finish_prehistory(c: Dictionary, archive: Dictionary) -> void:
	if archive.is_empty(): return
	var s := state(c)
	archive["match_count"] = archive["maps"].size()
	# The full map archive belongs to the immutable world history, not every autosave snapshot.
	var summary := archive.duplicate()
	summary.erase("maps")
	s["prehistory"] = summary
	s["npc_last_day"] = 0
	s["npc_duel_windows"] = []
	s["npc_duel_day_count"] = 0
	print("AIM PREHISTORY: ",archive["match_count"]," real maps / ",archive["rounds"]," rounds; ",s["npc_stats"].size()," participating NPCs")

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
	if ranked_wait(c)>0 or ranked_wait(c,id)>0: return {}
	var pending := ranked_offer(c)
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
		mode=draw_ranked_mode(rng)
	var p := World.profile(c,id)
	if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id) or Rules.is_blocked(c,id) or id in World.live_ids(c) or not Activity.can_train_aim(c,p,int(c.get("day",1)),int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))): return {}
	var session: Dictionary = create_duel_session(c,p,mode,seed_value)
	session["session_kind"] = "RANKED"
	if not pending.is_empty(): session["ranked_ticket"]=int(pending.ticket)
	return session

static func settle_ranked_session(c: Dictionary,session: Dictionary) -> Dictionary:
	if str(session.get("session_kind",""))!="RANKED" or bool(session.get("_settled",false)): return {}
	var result: Dictionary = duel_result(session)
	if result.is_empty() or World.profile(c,str(result["b"])).is_empty(): return {}
	session["_settled"]=true
	_remember(c,result,true)
	return result

static func ranked(c: Dictionary,id: String,mode: String,seed_value: int) -> Dictionary:
	var session: Dictionary = prepare_ranked_session(c,id,mode,seed_value)
	if session.is_empty(): return {}
	if session.has("ranked_ticket") and not take_ranked(c,int(session.ranked_ticket)): return {}
	_play_session_to_end(session)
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
	var session: Dictionary = create_duel_session(c,p,mode,seed_value)
	session["session_kind"] = "CHALLENGE"
	session["challenge_id"] = id
	return session

static func settle_challenge_session(c: Dictionary,session: Dictionary) -> Dictionary:
	if str(session.get("session_kind",""))!="CHALLENGE" or bool(session.get("_settled",false)): return {}
	var id := str(session.get("challenge_id",session.get("b","")))
	var p := World.profile(c,id)
	var result: Dictionary = duel_result(session)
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
	_play_session_to_end(session)
	return settle_challenge_session(c,session)

static func set_cup_match_in_progress(value: bool) -> void:
	_cup_match_in_progress = value

static func expire(c: Dictionary) -> void:
	var s := state(c)
	var cup: Dictionary = s["cup"]
	if cup.get("status", "") == "ACTIVE" and not _cup_match_in_progress and _stamp(c)>=deadline_stamp(cup):
		if cup.get("clocked",false):
			if not cup.get("awaiting_round",false): _clock_human(c,cup,{},true)
			return
		var remaining: Array = cup["remaining"]
		var stage := int(cup["stage"])
		# Mark the human out before recording NPC maps: state() validates active brackets.
		cup["status"] = "EXPIRED"
		# The absent player forfeits; NPC opponents still finish their bracket.
		var winners: Array = []
		for i in range(0, remaining.size(), 2):
			var a_id := str(remaining[i])
			var b_id := str(remaining[i+1])
			if a_id == "you" or b_id == "you":
				var winner := b_id if a_id=="you" else a_id
				var record := {"stage":stage,"a":a_id,"b":b_id,"score":"0:13" if a_id=="you" else "13:0","winner":winner,"forfeit":true}
				if is_final(cup,stage):
					var series := final_series(cup)
					var wins: Array = series["wins"]
					wins[1 if a_id=="you" else 0] = 2
					record["score"] = "%d:%d" % wins
					record["best_of"] = 3
					record["maps"] = series["maps"]
					cup.erase("final_series")
				cup["results"].append(record)
				winners.append(winner)
			else:
				winners.append(_npc_cup_pair(c, cup, a_id, b_id, stage, i))
		cup["stage"] = stage + 1
		_finish_npc_bracket(c, cup, winners)
		_finish_cup(c, "EXPIRED", 0)
		if int(cup.get("format_version",0))==EVENING_VERSION:
			_reserve_completed_rounds(c,cup,stage,_stamp(c))

static func _stamp(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",480))

# Three fixed evening events. The prize fund includes both paid places.
# Candidate recruitment begins when registration opens, not at midnight.
static func _new_registration(_c: Dictionary, day: int, index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = day*7919+3659+index*1723
	var first: int = [8,40,160][index]
	var at := (day-1)*1440+int(EVENING_STARTS[index])
	return {"id":"%d-evening-%d"%[day,index],"format_version":EVENING_VERSION,"eligibility_band":"ROOKIE" if index==0 else "OPEN","rookie_filter_version":ROOKIE_FILTER_VERSION,"day":day,"week":floori(float(day-1)/7.0),"capacity":int(EVENING_CAPACITIES[index]),"entry_fee":[0,2,5][index],"max_elo":0,"first_prize":int(first),"second_prize":int(EVENING_FUNDS[index])-int(first),"open":at-120,"close":at,"deadline_stamp":at+120,"seed":rng.randi(),"mode":MODES[(day+index-1)%MODES.size()],"status":"PENDING","roster":[],"queue":[],"slots":[],"queue_ready":false,"bracket":{}}

static func _recruit_evening(c: Dictionary,reg: Dictionary) -> void:
	if int(reg.get("format_version",0))!=EVENING_VERSION or bool(reg.get("queue_ready",false)): return
	reg["queue_ready"]=true
	var rng := RandomNumberGenerator.new()
	rng.seed=int(reg["seed"])+137
	var capacity := int(reg["capacity"])
	# No artificial refill at closing time. The initially interested, eligible
	# candidates can register; withdrawals leave actual vacant slots.
	reg["interest_version"]=6
	# More people may consider registering than there are seats. They are
	# private intentions, not entrants; a full cup closes their attempts.
	var queue := _cup_candidates(c,rng,c.get("faceit_players",[]).size(),[],recruitment_prize(reg),int(reg.get("max_elo",0)),capacity==64,reg,true)
	var slots: Array=[]
	var arrivals: Array=[]
	var opens := int(reg["open"])
	var day := int(reg.get("day",1))
	var salt := "cup-arrival/"+str(reg["id"]) if not queue.is_empty() else ""
	var window := maxi(1,int(reg["close"])-opens)
	for raw in queue:
		var id := str(raw)
		var offset := Activity.life_roll({"id":id},day,salt,window)
		arrivals.append({"id":id,"at":opens+offset})
	arrivals.sort_custom(func(x:Dictionary,y:Dictionary)->bool: return int(x["at"])<int(y["at"]) if x["at"]!=y["at"] else str(x["id"])<str(y["id"]))
	queue.clear()
	for arrival in arrivals:
		queue.append(arrival["id"])
		slots.append(arrival["at"])
	reg["queue"]=queue
	reg["slots"]=slots

# Each confirmed entrant keeps their slot, even if somebody withdraws.
static func draw_slots(reg: Dictionary) -> Array:
	var capacity := int(reg.get("capacity",8))
	var roster: Array = reg["roster"]
	var draw: Array = reg.get("draw",[]) if reg.get("draw",[]) is Array else []
	if draw.size()!=capacity:
		draw = []
		draw.resize(capacity)
		draw.fill("")
	var seen := {}
	for i in range(draw.size()):
		var id := str(draw[i])
		if id.is_empty() or not roster.has(id) or seen.has(id):
			draw[i] = ""
		else:
			seen[id] = true
	var order: Array = draw_order(capacity) if int(reg.get("format_version",0))==EVENING_VERSION else range(capacity)
	for id in roster:
		if not seen.has(id):
			for slot in order:
				if str(draw[slot]).is_empty():
					draw[slot] = id
					seen[id] = true
					break
	reg["draw"] = draw
	return draw

static func preview_bracket(reg: Dictionary) -> Dictionary:
	# The candidate queue is private scheduling intent, not a confirmed draw.
	# Registration never exposes seeded opponents.
	return {"capacity":int(reg.get("capacity",8)),"roster":[],"results":[],"projected":[]}

static func _confirmed_draw(reg: Dictionary) -> Array:
	if int(reg.get("format_version",0))!=EVENING_VERSION: return draw_slots(reg).duplicate()
	var entrants: Array=reg["roster"].duplicate()
	var capacity:=2
	while capacity<entrants.size(): capacity*=2
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(reg["seed"])+6229
	# Deterministic shuffle performed once on confirmed participants only.
	for i in range(entrants.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var tmp: Variant=entrants[i]
		entrants[i]=entrants[j]
		entrants[j]=tmp
	var draw: Array=[]
	draw.resize(capacity)
	draw.fill("")
	var order:=draw_order(capacity)
	for i in range(entrants.size()): draw[order[i]]=entrants[i]
	return draw

# The advertised deadline is an arrival cut-off, not the end of a
# 2–3 map series. Once seated, finish each real map and offer a bounded
# interval for the next one. Idling still results in a walkover.
const NEXT_MAP_WINDOW := 15

static func cup_start_block(c: Dictionary,cup: Dictionary) -> String:
	if cup.get("status","")!="ACTIVE": return "Кубок уже завершён."
	var now:=_stamp(c)
	if bool(cup.get("awaiting_round",false)): return "Дождись завершения остальных матчей раунда."
	if not cup.get("clocked",false):
		return "Для старта карты нужен запас в %d мин."%Activity.AIM_RESERVE if now+Activity.AIM_RESERVE>deadline_stamp(cup) else ""
	if now>=deadline_stamp(cup): return "Время на выход к игре истекло."
	if _human_occupied(c): return "Сначала заверши текущую активность."
	var opponent:=next_opponent(cup)
	if not opponent.is_empty() and _map_conflict(c,opponent,now):
		return "Соперник занят. Дождись его освобождения."
	return ""

static func begin_cup_map(c: Dictionary) -> void:
	var cup: Dictionary=state(c)["cup"]
	if cup.get("clocked",false):
		# This is a real clock reservation, not the check-in deadline.
		# Keep the rest of the live bracket seated until the slowest pair
		# is done. Only the two actual players receive an activity interval.
		cup["checked_in"]=true
		_hold_participants(c,cup,cup["remaining"],maxi(deadline_stamp(cup),_stamp(c)+Activity.AIM_RESERVE))
	_cup_match_in_progress=true

static func _map_conflict(c: Dictionary,id: String,at: int) -> bool:
	var p:=Accounts.owner(c,id)
	if p.is_empty() or p.has("retired_day"): return true
	var day:=floori(float(at)/1440.0)+1
	var minute:=posmod(at,1440)
	if Injuries.blocked(p,day) or Activity.faceit_busy(c,id) or Activity.dm_busy(c,id,day,minute): return true
	var end:=at+Activity.AIM_RESERVE
	for span in Activity.LifeTime.entries(p):
		if not span is Dictionary: continue
		if at<int(span.get("end",0)) and int(span.get("start",0))<end: return true
	if Activity.Athlete.is_athlete(p):
		for tick in range(at,end):
			if not Activity.Athlete.duty(p,tick/1440+1,tick%1440).is_empty(): return true
	# Do not reserve a real fixture's participants for another map.
	for d in range(day,floori(float(end-1)/1440.0)+2):
		var origin: int=(d-1)*1440
		var work:=Activity.work_window(p,d)
		if work!=Vector2i.ZERO and at<origin+work.y and origin+work.x<end: return true
		for block in Activity._pending_blocks(c,p,d):
			if block["kind"] in ["TRAINING","SLEEPING"]: continue
			var span: Vector2i=block["span"]
			if at<origin+span.y and origin+span.x<end: return true
	return false

# Persist sealed engine results separately from the visible bracket.
# The same warm-up and round lengths apply to both sides of every pair.
# Only the due boundary may credit a map, expose its score or start another.
static func _stage_clock(c: Dictionary,cup: Dictionary,at: int) -> void:
	var ids: Array=cup["remaining"]
	var stage:=int(cup["stage"])
	var tasks: Array=[]
	var slots: Array=[]
	var human:=ids.has("you")
	cup["awaiting_round"]=false
	var next_map:=0
	if is_final(cup): next_map=final_series(cup).get("maps",[]).size()
	if human:
		if stage>0 or next_map>0:
			var first_deadline:=int(cup["checkin_deadline"]) if not cup.get("checked_in",false) else 0
			cup["deadline_stamp"]=maxi(first_deadline,at+NEXT_MAP_WINDOW)
		_hold_participants(c,cup,ids,maxi(deadline_stamp(cup),at+Activity.AIM_RESERVE))
	else:
		_hold_participants(c,cup,ids,at+Activity.AIM_RESERVE)
	for i in range(0,ids.size(),2):
		var left:=str(ids[i])
		var right:=str(ids[i+1])
		if left.is_empty() or right.is_empty():
			var winner:=right if left.is_empty() else left
			slots.append({"stage":stage,"a":left,"b":right,"score":"—:—","winner":winner,"bye":true,"best_of":1,"rounds":[]})
			if winner=="you": cup["awaiting_round"]=true
			continue
		if left=="you" or right=="you":
			slots.append({})
			continue
		var unavailable_a:=_map_conflict(c,left,at)
		var unavailable_b:=_map_conflict(c,right,at)
		if unavailable_a or unavailable_b:
			var winner:="" if unavailable_a and unavailable_b else (right if unavailable_a else left)
			var walkover:={"stage":stage,"a":left,"b":right,"score":"—:—","winner":winner,"forfeit":true}
			if is_final(cup):
				walkover["best_of"]=3
				walkover["maps"]=final_series(cup).get("maps",[])
			slots.append(walkover)
			continue
		var a:=World.profile(c,left)
		var b:=World.profile(c,right)
		var played:=_series_map(a,b,cup,stage,i,next_map)
		played["a_name"]=str(a.get("name",left))
		played["ranked"]=false
		var length: int=Activity.AIM_WARMUP+played["rounds"].size()*Activity.AIM_ROUND
		played["start_stamp"]=at
		played["end_stamp"]=at+length
		for id in [left,right]:
			Activity.reserve_aim(Accounts.owner(c,id),floori(float(at)/1440.0)+1,posmod(at,1440),length)
		tasks.append({"slot":i>>1,"at":at+length,"map":played})
		slots.append({})
	tasks.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return int(a["at"])<int(b["at"]) if int(a["at"])!=int(b["at"]) else int(a["slot"])<int(b["slot"]))
	cup["clock_tasks"]=tasks
	cup["clock_slots"]=slots
	cup.erase("next_round_at")
	if not tasks.is_empty(): cup["next_round_at"]=tasks[0]["at"]

static func _clock_record(c: Dictionary,cup: Dictionary,task: Dictionary) -> void:
	var played: Dictionary=task["map"]
	var at:=int(task["at"])
	var a:=str(played["a"])
	var b:=str(played["b"])
	played["day"]=floori(float(at)/1440.0)+1
	_record_cup_map(c,Accounts.owner(c,a),played,true)
	_record_cup_map(c,Accounts.owner(c,b),played,false)
	var row:={"stage":int(cup["stage"]),"a":a,"b":b,"start_stamp":int(played["start_stamp"]),"end_stamp":at,"winner":a if played["won"] else b}
	if is_final(cup):
		var series:=final_series(cup)
		var wins: Array=series["wins"]
		series["maps"].append(played)
		wins[0 if played["won"] else 1]+=1
		cup["final_series"]=series
		if maxi(wins[0],wins[1])<2:
			_stage_clock(c,cup,at)
			return
		row["best_of"]=3
		row["maps"]=series["maps"]
		row["start_stamp"]=series["maps"][0]["start_stamp"]
		row["score"]="%d:%d"%wins
		cup.erase("final_series")
	else:
		row["best_of"]=1
		row["rounds"]=played["rounds"]
		row["score"]="%d:%d"%[int(played["our_score"]),int(played["enemy_score"])]
	cup["clock_slots"][int(task["slot"])]=row

static func _clock_finish(c: Dictionary,cup: Dictionary,reg: Dictionary,at: int) -> void:
	var winner:=str(cup["remaining"][0])
	cup["champion"]=winner
	cup.erase("final_series")
	if not cup.get("human_settled",false) and "you" in cup["roster"]:
		if winner=="you": _finish_cup(c,"CHAMPION",prize_for(cup,true))
		else: _finish_cup(c,"EXPIRED",0)
		return
	_release_participants(c,cup,[],at)
	cup["status"]="FINISHED" if not winner.is_empty() else "CANCELLED"
	reg["status"]=cup["status"]
	if winner.is_empty():
		for id in reg["roster"]: _refund_entry(c,reg,str(id))
		reg["locked_pool"]=0
		cup["locked_pool"]=0
		return
	_award_npc_cup(c,cup)
	var s:=state(c)
	if cup.get("human_settled",false):
		# The eliminated player may already be registered elsewhere.
		for copy in s["cups"]+[s["cup"]]:
			if copy.get("id","")!=cup["id"]: continue
			var own_status:=str(copy["status"])
			copy.merge(cup.duplicate(true),true)
			copy["status"]=own_status
	else:
		s["npc_cups"].push_front(cup.duplicate(true))
		while s["npc_cups"].size()>24: s["npc_cups"].pop_back()

# A human loss releases the player, never auto-finishes the remaining
# matches. The event, not the player's current cup, owns those timers.
static func _handoff_bracket(c: Dictionary,cup: Dictionary,reg: Dictionary,status: String) -> void:
	var continuation:=cup.duplicate(true)
	for key in ["clock_tasks","clock_slots","next_round_at","awaiting_round"]: cup.erase(key)
	_finish_cup(c,status,0,true)
	continuation["human_settled"]=true
	continuation["prize"]=0
	reg["bracket"]=continuation
	reg["status"]="STARTED"

static func _clock_update(c: Dictionary,cup: Dictionary,reg: Dictionary,now: int) -> void:
	var at:=now
	while cup.get("status","")=="ACTIVE" and cup.has("clock_slots"):
		var tasks: Array=cup["clock_tasks"]
		if not tasks.is_empty():
			var due:=int(tasks[0]["at"])
			cup["next_round_at"]=due
			if due>now: return
			at=due
			_clock_record(c,cup,tasks.pop_front())
			continue
		cup.erase("next_round_at")
		var slots: Array=cup["clock_slots"]
		if slots.any(func(row): return row.is_empty()): return
		var winners: Array=[]
		for row in slots:
			winners.append(row["winner"])
			at=maxi(at,int(row.get("end_stamp",0)))
		cup["results"].append_array(slots)
		cup.erase("clock_slots")
		cup.erase("clock_tasks")
		cup.erase("awaiting_round")
		cup["remaining"]=winners
		cup["stage"]=int(cup["stage"])+1
		_release_participants(c,cup,winners,at)
		if winners.size()==1:
			_clock_finish(c,cup,reg,at)
			return
		_stage_clock(c,cup,at)

static func _cup_event(c: Dictionary,cup: Dictionary) -> Dictionary:
	for reg in c.get("aim_hub",{}).get("daily_cups",[]):
		if reg.get("id","")==cup.get("id",""): return reg
	return {}

static func _clock_human(c: Dictionary,cup: Dictionary,result: Dictionary,expired: bool=false) -> Dictionary:
	var reg:=_cup_event(c,cup)
	var ids: Array=cup["remaining"]
	var index:=ids.find("you")
	if index<0 or reg.is_empty() or cup.get("awaiting_round",false): return {}
	var other:=str(ids[index^1])
	var a_id:=str(ids[index & ~1])
	var b_id:=str(ids[index | 1])
	var row:={"stage":int(cup["stage"]),"a":a_id,"b":b_id,"score":"—:—","winner":other,"forfeit":expired}
	var own: Dictionary={}
	if expired:
		row["end_stamp"]=deadline_stamp(cup)
		if is_final(cup):
			var series:=final_series(cup)
			var wins: Array=series["wins"]
			wins[1 if a_id=="you" else 0]=2
			row["score"]="%d:%d"%wins
			row["best_of"]=3
			row["maps"]=series["maps"]
			cup.erase("final_series")
	else:
		if result.is_empty(): return {}
		var played:=result.duplicate(true)
		played["a_name"]=str(c.get("player_name","Игрок") if a_id=="you" else World.profile(c,a_id).get("name",a_id))
		played["ranked"]=false
		played["end_stamp"]=_stamp(c)
		played["start_stamp"]=_stamp(c)-Activity.AIM_WARMUP-played["rounds"].size()*Activity.AIM_ROUND
		own=_own_result(played,c if a_id=="you" else World.profile(c,a_id),a_id,b_id)
		_remember(c,own,false)
		_record_cup_map(c,Accounts.owner(c,other),played,a_id!="you")
		row["winner"]=a_id if played["won"] else b_id
		row["best_of"]=1
		row["score"]="%d:%d"%[int(played["our_score"]),int(played["enemy_score"])]
		for key in ["start_stamp","end_stamp","rounds"]: row[key]=played[key]
	cup["clock_slots"][index>>1]=row
	cup["awaiting_round"]=true
	if row["winner"]!="you" and not is_final(cup):
		_handoff_bracket(c,cup,reg,"EXPIRED" if expired else "ELIMINATED")
		_clock_update(c,reg["bracket"],reg,_stamp(c))
	else:
		_clock_update(c,cup,reg,_stamp(c))
	return own

# Saved pre-clock events retain their original per-stage timers.
# Persist next_round_at so a save/reload cannot award or replay a round.
static func _advance_unattended(c: Dictionary,reg: Dictionary,now: int) -> void:
	var cup: Dictionary=reg.get("bracket",{})
	if cup.get("status","")!="ACTIVE" or not cup.has("next_round_at"): return
	while cup.get("status","")=="ACTIVE" and now>=int(cup["next_round_at"]):
		var at:=int(cup["next_round_at"])
		var remaining: Array=cup["remaining"]
		if remaining.size()<2: return
		var stage:=int(cup["stage"])
		var winners: Array=[]
		if is_final(cup) and not str(remaining[0]).is_empty() and not str(remaining[1]).is_empty():
			var a_id:=str(remaining[0])
			var b_id:=str(remaining[1])
			var a:=World.profile(c,a_id)
			var b:=World.profile(c,b_id)
			if not a.is_empty() and not b.is_empty():
				var series:=final_series(cup)
				var maps: Array=series["maps"]
				var wins: Array=series["wins"]
				if maxi(wins[0],wins[1])<2:
					var played:=_series_map(a,b,cup,stage,0,maps.size())
					played["a_name"]=str(a.get("name",a_id))
					played["ranked"]=false
					maps.append(played)
					wins[0 if played["won"] else 1]+=1
					_record_cup_map(c,a,played,true)
					_record_cup_map(c,b,played,false)
					cup["final_series"]=series
				if maxi(wins[0],wins[1])<2:
					cup["next_round_at"]=at+15
					continue
				var winner:=a_id if int(wins[0])==2 else b_id
				cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"%d:%d"%wins,"winner":winner,"best_of":3,"maps":maps.duplicate(true)})
				cup.erase("final_series")
				winners.append(winner)
			else:
				winners.append(_npc_cup_pair(c,cup,a_id,b_id,stage,0))
		else:
			for i in range(0,remaining.size(),2):
				winners.append(_npc_cup_pair(c,cup,str(remaining[i]),str(remaining[i+1]),stage,i))
		cup["remaining"]=winners
		cup["stage"]=stage+1
		_release_participants(c,cup,winners,at)
		if winners.size()==1:
			cup["champion"]=winners[0]
			cup["status"]="FINISHED"
			reg["status"]="FINISHED"
			_release_participants(c,cup,[],at)
			_award_npc_cup(c,cup)
			var s:=state(c)
			s["npc_cups"].push_front(cup.duplicate(true))
			while s["npc_cups"].size()>24: s["npc_cups"].pop_back()
		else:
			cup["next_round_at"]=at+15

static func _start_registered_cup(c: Dictionary, reg: Dictionary) -> void:
	var s := state(c)
	var roster: Array = reg["roster"]
	var capacity := int(reg.get("capacity",8))
	var modern := int(reg.get("format_version",0))==EVENING_VERSION
	if pooled_prizes(reg): reg["pooled_prizes"]=true
	if (modern and roster.size()<2) or (not modern and roster.size()!=capacity):
		for id in roster: _refund_entry(c,reg,str(id))
		if pooled_prizes(reg): reg["locked_pool"]=0
		reg["status"] = "CANCELLED"
		return
	if pooled_prizes(reg): reg["locked_pool"]=collected_fees(reg)
	var human := roster.has("you")
	var draw := _confirmed_draw(reg)
	capacity=draw.size()
	var start_day := floori(float(reg["close"])/1440.0)+1
	var bracket := {"format_version":int(reg.get("format_version",0)),"entrant_count":roster.size(),"entry_fee":entry_fee(reg),"id":str(reg.get("id","legacy")),"status":"ACTIVE","mode":reg["mode"],"capacity":capacity,"first_prize":prize_for(reg,true),"second_prize":prize_for(reg,false),"roster":draw.duplicate(),"remaining":draw.duplicate(),"stage":0,"results":[],"start":start_day,"deadline":start_day+4,"deadline_stamp":int(reg.get("deadline_stamp",(start_day+4)*1440)),"seed":reg["seed"]}
	if pooled_prizes(reg):
		bracket["pooled_prizes"]=true
		bracket["locked_pool"]=int(reg["locked_pool"])
	reg["status"] = "STARTED"
	if modern:
		# Preserve real paid amounts even when registration is pruned.
		bracket["cup_entry_snapshot"]=reg.get("entry_paid",{}).duplicate()
		bracket["clocked"]=true
		bracket["checkin_deadline"]=deadline_stamp(bracket)
		if human: s["cup"]=bracket
		else: reg["bracket"]=bracket
		_stage_clock(c,bracket,int(reg["close"]))
		_clock_update(c,bracket,reg,_stamp(c))
	elif human:
		s["cup"] = bracket
		_advance_human_byes(c,bracket)
	else:
		_finish_npc_bracket(c,bracket,draw.duplicate())
		bracket["status"] = "FINISHED"
		_award_npc_cup(c,bracket)
		reg["status"] = "FINISHED"
		reg["bracket"] = bracket
		s["npc_cups"].push_front(bracket.duplicate(true))
		while s["npc_cups"].size()>24:
			s["npc_cups"].pop_back()

static func _migrate_rookie_registration(c: Dictionary,reg: Dictionary) -> void:
	if not str(reg.get("id","")).ends_with("-evening-0"): return
	reg["eligibility_band"]="ROOKIE"
	if int(reg.get("rookie_filter_version",0))>=ROOKIE_FILTER_VERSION: return
	reg["rookie_filter_version"]=ROOKIE_FILTER_VERSION
	# Never rewrite a started or finished bracket. Recheck pending/open cups
	# once with the versioned rare-exception policy, preserving legitimate signups.
	if str(reg.get("status","")) not in ["PENDING","OPEN"]: return
	var kept: Array=[]
	for raw in reg.get("roster",[]):
		var id:=str(raw)
		if id=="you":
			if novice_cup_eligible(c,c): kept.append(id)
			continue
		var profile:=World.profile(c,id)
		if not profile.is_empty() and _rookie_cup_npc_allowed(c,profile,reg): kept.append(id)
	reg["roster"]=kept
	reg["queue"]=[]
	reg["slots"]=[]
	reg["attempted"]={}
	reg["queue_ready"]=false

static func _before_evening_open(event: Dictionary,now: int) -> bool:
	if event.get("status")!="PENDING" or not Schema.compatible(event.get("open"),0) or now>=int(event["open"]): return false
	if not Schema.compatible(event.get("format_version"),0) or int(event["format_version"])!=EVENING_VERSION: return false
	return not str(event["id"]).ends_with("-evening-0") or (event.get("eligibility_band")=="ROOKIE" and int(event.get("rookie_filter_version",0))>=ROOKIE_FILTER_VERSION)

static func daily_events(c: Dictionary) -> Array:
	expire(c)
	var s := state(c)
	var now := _stamp(c)
	var day := int(c.get("day",1))
	var events: Array = s["daily_cups"]
	events = events.filter(func(e): return e is Dictionary and _valid_registration(e) and not str(e.get("id","")).is_empty())
	s["daily_cups"] = events
	# Overnight the current plans are often all waiting for registration.
	# After validating every row and expiring the human cup above, a pending
	# plan before opening has no work. Keep migration, active/legacy brackets,
	# rollover and the exact opening minute on the full path.
	if int(s["daily_cup_day"])==day and not events.is_empty() and s["cup"].get("status","")!="ACTIVE":
		var dormant:=true
		for event in events:
			if not _before_evening_open(event,now):
				dormant=false
				break
		if dormant: return events
	if int(s["daily_cup_day"])!=day or events.is_empty():
		# Preserve a registered legacy weekly event instead of silently dropping it.
		var old: Dictionary = s["registration"]
		if int(s["daily_cup_day"])==0 and not old.is_empty() and old.get("roster",[]).has("you") and old.get("status","") in ["OPEN","PENDING","STARTED"]:
			old["id"] = "legacy"
			old["capacity"] = 8
			if old["status"]=="STARTED" and s["cup"].get("status","")=="ACTIVE":
				s["cup"]["id"] = "legacy"
			events.append(old)
		for event in events:
			if event is Dictionary and _valid_registration(event):
				_update_registration(c,event,now)
				expire(c)
		events = events.filter(func(e): return e is Dictionary and _valid_registration(e) and ((e.get("roster",[]).has("you") and e.get("status","") in ["OPEN","PENDING","STARTED"]) or (e.get("status","")=="STARTED" and e.get("bracket",{}).get("status","")=="ACTIVE")))
		# Older active saves without a registration still keep their own bracket.
		var active: Dictionary = s["cup"]
		if active.get("status","")=="ACTIVE" and events.is_empty():
			active["id"] = str(active.get("id","legacy"))
			events.append({"id":active["id"],"week":0,"open":(int(active.get("start",day))-1)*1440,"close":(int(active.get("start",day))-1)*1440+1,"seed":active["seed"],"capacity":int(active.get("capacity",8)),"mode":active["mode"],"status":"STARTED","roster":active.get("roster",active["remaining"]).duplicate(),"queue":[],"slots":[],"bracket":{}})
		for index in range(EVENING_STARTS.size()):
			events.append(_new_registration(c,day,index))
		s["daily_cups"] = events
		s["daily_cup_day"] = day
		s["next_cup_day"] = day+1
	for event in events:
		if event is Dictionary and _valid_registration(event):
			_migrate_rookie_registration(c,event)
			_update_registration(c,event,now)
			expire(c)
	return events

# Common calendar case before the first registration: no round can expire
# and no signup can arrive. Check the live rows each call, then preserve the
# usual shallow array replacement. Nothing is cached across a minute or save.
static func _preopening_rows(c: Dictionary) -> Array:
	var raw: Variant=c.get("aim_hub")
	if not raw is Dictionary: return []
	var day: Variant=raw.get("daily_cup_day")
	if not Schema.compatible(day,0) or int(day)!=int(c.get("day",1)): return []
	var cup: Variant=raw.get("cup")
	if not cup is Dictionary or cup.get("status","")=="ACTIVE": return []
	var events: Variant=raw.get("daily_cups")
	if not events is Array or events.is_empty() or events.is_typed(): return []
	var now:=_stamp(c)
	for event in events:
		if not event is Dictionary or not event.get("id") is String or event["id"].is_empty(): return []
		if not Schema.compatible(event.get("capacity",8),0) or not Schema.compatible(event.get("interest_version",0),0): return []
		if event["id"].ends_with("-evening-0") and not Schema.compatible(event.get("rookie_filter_version",0),0): return []
		if not _before_evening_open(event,now) or not _valid_registration(event): return []
	return events.duplicate()

static func sync_cups(c: Dictionary, event_id: String = "") -> Dictionary:
	var events:=_preopening_rows(c)
	var normalized: Dictionary={}
	if events.is_empty():
		events=daily_events(c)
	else:
		# expire() would only normalize this state. No event mutation follows
		# until an exact opening/deadline, so one normalization is sufficient.
		normalized=state(c)
		normalized["daily_cups"]=events
	var selected: Dictionary = {}
	for event in events:
		if str(event.get("id",""))==event_id and not event_id.is_empty():
			selected = event
			break
	if selected.is_empty() and event_id.is_empty():
		for event in events:
			if event.get("roster",[]).has("you") and event.get("status","") in ["OPEN","STARTED"] and not event.get("bracket",{}).get("human_settled",false):
				selected = event
				break
		if selected.is_empty():
			for event in events:
				if event.get("status","") in ["OPEN","PENDING"]:
					selected = event
					break
		if selected.is_empty() and not events.is_empty():
			selected = events.back()
	if event_id.is_empty() and not selected.is_empty():
		if normalized.is_empty(): normalized=state(c)
		normalized["registration"] = selected
	return selected

static func entry_fee(reg: Dictionary) -> int:
	# Lock the fee when an event is created; existing registrations retain their terms.
	if reg.has("entry_fee"): return maxi(0,int(reg["entry_fee"]))
	return 100 if prize_for(reg,true)>=500 else 0

static func _cup_wallet(c: Dictionary,id: String) -> Dictionary:
	if id=="you": return Pro.state(c)
	return load("res://scripts/skin_market.gd").finance(c,World.profile(c,id))

# Cash duels are unranked and settle both wallets in one synchronous transaction.
# Stable personality: a tiny minority actively seeks cash duels.
static func money_enthusiast(p: Dictionary) -> bool:
	return posmod(str(p.get("id","")).hash(),1000)<6

static func money_wants(p: Dictionary,day: int,hour: int) -> bool:
	var roll := Activity.life_roll(p,day,"cash-interest/%d"%hour,10000)
	return roll<(2400 if money_enthusiast(p) else 16)

static func money_search(c: Dictionary,mode: String,stake: int) -> Dictionary:
	if not mode in MODES or not stake in [5,25,50,100,250]: return {}
	if int(Pro.state(c).get("balance",0))<stake: return {}
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))
	var hour := floori(float(minute)/60.0)
	var live := World.live_ids(c)
	for p in c.get("faceit_players",[]):
		var id := str(p["id"])
		if not money_wants(p,day,hour): continue
		if p.has("retired_day") or id in live or Moderation.banned(c,id) or Rules.is_blocked(c,id): continue
		if not Activity.can_train_aim(c,p,day,minute): continue
		if MODES[Activity.life_roll(p,day,"cash-mode/%d"%hour,MODES.size())]!=mode: continue
		var arrival := Activity.life_roll(p,day,"cash-arrival/%d"%hour,45)
		if minute%60<arrival or minute%60>=arrival+15: continue
		var cash := int(_cup_wallet(c,id).get("balance",0))
		if cash<stake*5 or absi(rating(c,p)-int(state(c)["elo"]))>600: continue
		var s := state(c)
		s["money_offer_day"] = day
		s["money_offer"] = {"id":id,"stake":stake,"mode":mode,"expires":minute+5,"text":load("res://scripts/aim_money_dialogue.gd").offer(Activity.life_roll(p,day,"cash-style",3),stake,Activity.life_roll(p,day,"cash-text/%d"%hour,1000000))}
		return s["money_offer"]
	return {}

static func money_offer(c: Dictionary) -> Dictionary:
	var s := state(c)
	var day := int(c.get("day",1))
	if int(s.get("money_offer_day",-1))==day:
		var existing: Dictionary = s.get("money_offer",{}) if s.get("money_offer",{}) is Dictionary else {}
		if not existing.is_empty() and int(existing.get("expires",-1))<int(c.get("calendar",{}).get("minute",0)):
			s["money_offer"] = {}
			return {}
		return existing
	s["money_offer_day"] = day
	s["money_offer"] = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = day*7919+441
	if rng.randf()>0.22: return {}
	var pool := queue_pool(c,"RIFLE")
	for p in pool:
		var id := str(p["id"])
		var cash := mini(int(_cup_wallet(c,id).get("balance",0)),int(Pro.state(c).get("balance",0)))
		if not money_wants(p,day,Rules.queue_hour(c)) or cash<25 or absi(rating(c,p)-int(s["elo"]))>450: continue
		var stake := 5 if cash<125 else (25 if cash<500 else 50)
		var style := rng.randi_range(0,2)
		s["money_offer"] = {"id":id,"stake":stake,"mode":"RIFLE","expires":int(c.get("calendar",{}).get("minute",0))+10,"text":load("res://scripts/aim_money_dialogue.gd").offer(style,stake,rng.randi())}
		break
	return s["money_offer"]

static func _money_settle(c: Dictionary,a: String,b: String,stake: int,won: bool) -> bool:
	if a==b or not stake in [5,25,50,100,250]: return false
	var wa := _cup_wallet(c,a)
	var wb := _cup_wallet(c,b)
	if is_same(wa,wb) or int(wa.get("balance",0))<stake or int(wb.get("balance",0))<stake: return false
	wa["balance"] = int(wa["balance"])-stake
	wb["balance"] = int(wb["balance"])-stake
	if a!="you": wa["goals_spent"] = int(wa.get("goals_spent",0))+stake
	if b!="you": wb["goals_spent"] = int(wb.get("goals_spent",0))+stake
	var winner := wa if won else wb
	winner["balance"] = int(winner["balance"])+2*stake
	if (a if won else b)!="you": winner["prizes"] = int(winner.get("prizes",0))+2*stake
	return true

static func prepare_money_session(c: Dictionary,seed_value: int) -> Dictionary:
	var offer := money_offer(c)
	if offer.is_empty(): return {}
	var id := str(offer["id"])
	var p := World.profile(c,id)
	if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id) or Rules.is_blocked(c,id) or id in World.live_ids(c) or not Activity.can_train_aim(c,p,int(c["day"]),int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))): return {}
	var session: Dictionary = create_duel_session(c,p,str(offer["mode"]),seed_value)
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
	var result: Dictionary = duel_result(session)
	if p.is_empty() or result.is_empty() or not _money_settle(c,"you",id,stake,bool(result["won"])): return {}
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
	_play_session_to_end(session)
	return settle_money_session(c,session)

static func _charge_entry(c: Dictionary,reg: Dictionary,id: String) -> bool:
	var fee := entry_fee(reg)
	if fee==0: return true
	var paid: Dictionary = reg.get("entry_paid",{})
	if paid.has(id): return true
	var wallet := _cup_wallet(c,id)
	if int(wallet.get("balance",0))<fee: return false
	wallet["balance"] = int(wallet["balance"])-fee
	if id!="you": wallet["goals_spent"] = int(wallet.get("goals_spent",0))+fee
	paid[id] = fee
	reg["entry_paid"] = paid
	return true

static func _refund_entry(c: Dictionary,reg: Dictionary,id: String) -> void:
	var paid: Dictionary = reg.get("entry_paid",{})
	if not paid.has(id): return
	var wallet := _cup_wallet(c,id)
	if not wallet.is_empty():
		wallet["balance"] = int(wallet.get("balance",0))+int(paid[id])
		if id!="you": wallet["goals_spent"] = int(wallet.get("goals_spent",0))-int(paid[id])
	paid.erase(id)

# Read-only: never advance the draw or charge a fee from a UI probe.
static func booking_reason(c: Dictionary,duration: int,allow_withdraw: bool=false) -> String:
	var hub: Variant=c.get("aim_hub")
	if not hub is Dictionary: return ""
	if hub.get("cup",{}).get("status","")=="ACTIVE" and hub["cup"].get("clocked",false):
		return "Идёт твой кубок AIM. Продолжи его в AIM HUB → Кубки."
	if allow_withdraw: return ""
	for reg in hub.get("daily_cups",[]):
		if not reg is Dictionary or reg.get("status","")!="OPEN" or not "you" in reg.get("roster",[]): continue
		var draw:=int(reg.get("close",0))
		if _stamp(c)+duration>=draw:
			return "Кубок AIM в %02d:%02d. Оставь время или отмени заявку в AIM HUB → Кубки."%[posmod(draw,1440)/60,posmod(draw,60)]
	return ""

static func _human_occupied(c: Dictionary) -> bool:
	var day:=int(c.get("day",1))
	var minute:=posmod(_stamp(c),1440)
	return Activity.faceit_busy(c,"you") or not c.get("cybershoke",{}).get("session",{}).is_empty() or not Activity.LifeTime.status(c,day,minute).is_empty()

# Register an intent once at the candidate's actual visit. A busy person
# can return to the same decision; only a free, paid seat enters the draw.
static func _signup_visits(c: Dictionary,reg: Dictionary,now: int) -> void:
	var roster: Array=reg["roster"]
	var capacity:=int(reg["capacity"])
	if now>=int(reg["close"]) or roster.size()>=capacity: return
	if int(reg.get("visited_at",-1))==now and int(reg.get("visited_size",-1))==roster.size(): return
	var queue: Array=reg["queue"]
	var slots: Array=reg["slots"]
	var cursor:=clampi(int(reg.get("cursor",0)),0,queue.size())
	var waiting: Array=reg.get("waiting",[]) if reg.get("waiting") is Array else []
	var next_try:=int(reg.get("next_try",0))
	var retry:=not waiting.is_empty() and (now>=next_try or now==int(reg["close"])-1)
	var arrivals: Array=[]
	while cursor<slots.size():
		if not queue[cursor] is String or not Schema.compatible(slots[cursor],0):
			cursor+=1
			continue
		var arrival:=int(slots[cursor])
		if arrival>now: break
		if arrival>=int(reg["open"]): arrivals.append(cursor)
		cursor+=1
	reg["cursor"]=cursor
	if arrivals.is_empty() and not retry: return
	var busy:=Activity.faceit_busy_index(c)
	var day:=int(c.get("day",1))
	var minute:=posmod(now,1440)
	var due: Array=waiting.duplicate() if retry else []
	if retry: waiting.clear()
	if retry or next_try<=now: reg["next_try"]=now+5
	var fresh:=due.size()
	due.append_array(arrivals)
	var field:=-1.0
	for k in range(due.size()):
		var i:=int(due[k])
		if i<0 or i>=slots.size() or not queue[i] is String: continue
		var id:=str(queue[i])
		if id in roster or id.is_empty() or id=="you" or id.begins_with("npc_alt_"): continue
		if roster.size()>=capacity:
			if k<fresh: waiting.append(i)
			else:
				# Unvisited arrivals keep their original slot if a seat reopens.
				reg["cursor"]=i
				break
			continue
		var p:=Accounts.owner(c,id)
		if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)) or Moderation.banned(c,id,day) or Injuries.blocked(p,day): continue
		if k>=fresh:
			var at:=int(slots[i])
			if field<0.0: field=_cup_public_field(c,reg)
			var willingness:=cup_willingness(c,p,reg,day,at,false,field)
			var choice:=float(Activity.life_roll(p,day,"cup-choice/"+str(reg["id"]),10000))/10000.0
			if choice>=willingness: continue
			var rare:=str(reg.get("eligibility_band",""))=="ROOKIE" and rookie_cup_special_chance(c,p)>0.0
			if not rare and _prefers_later_cup(c,p,reg,day,at,willingness): continue
		if _cup_entry_conflict(c,id,reg) or not Activity.can_train_aim(c,p,day,minute,busy,0):
			waiting.append(i)
			continue
		if str(reg.get("eligibility_band",""))=="ROOKIE" and not _rookie_cup_npc_allowed(c,p,reg): continue
		var cap:=int(reg.get("max_elo",0))
		if cap>0 and cup_rating(c,p)>cap: continue
		if activity_weight(c,p,true,day,recruitment_prize(reg))<=0.0 or not _charge_entry(c,reg,id): continue
		roster.append(id)
		Activity.ledger(p)["cup_checkin"]=int(reg["close"])
		field=-1.0
	reg["waiting"]=waiting
	reg["visited_at"]=now
	reg["visited_size"]=roster.size()

static func _update_registration(c: Dictionary, reg: Dictionary, now: int) -> void:
	if reg["status"]=="STARTED":
		var bracket: Dictionary=reg.get("bracket",{})
		if bracket.is_empty() and "you" in reg["roster"]:
			bracket=c.get("aim_hub",{}).get("cup",{})
		if bracket.get("clocked",false) and bracket.get("id","")==reg["id"]:
			if bracket.has("next_round_at") and now>=int(bracket["next_round_at"]):
				_clock_update(c,bracket,reg,now)
			return
		_advance_unattended(c,reg,now)
		return
	if not reg["status"] in ["PENDING","OPEN"]:
		return
	if now<int(reg["open"]):
		return
	_recruit_evening(c,reg)
	reg["status"] = "OPEN"
	var current:=int(reg.get("interest_version",0))>=6
	if current:
		_signup_visits(c,reg,now)
	else:
		_legacy_signup_visits(c,reg,now)
	if now>=int(reg["close"]):
		if current:
			# The private waitlist expires. Do not recruit replacements at draw.
			reg["queue"]=[]
			reg["slots"]=[]
			reg.erase("waiting")
			reg.erase("cursor")
		_close_registration(c,reg)

static func _legacy_signup_visits(c: Dictionary,reg: Dictionary,now: int) -> void:
	var roster: Array=reg["roster"]
	var capacity:=int(reg.get("capacity",8))
	var modern_registration:=int(reg.get("format_version",0))==EVENING_VERSION
	var attempted: Dictionary=reg.get("attempted",{}) if reg.get("attempted",{}) is Dictionary else {}
	var registration_busy: Dictionary={}
	var registration_busy_ready:=false
	var day_at:=int(c.get("day",1))
	var minute_at:=int(c.get("calendar",{}).get("minute",480))
	for i in range(reg["queue"].size()):
		var id: String = reg["queue"][i]
		var arrival := int(reg["slots"][i])
		# Catch up only registration attempts scheduled within the actual window.
		if arrival<int(reg["open"]) or arrival>=int(reg["close"]) or arrival>now or roster.has(id) or (modern_registration and attempted.has(id)): continue
		# Each NPC has one registration attempt, not a fresh roll on every UI tick.
		if modern_registration: attempted[id]=true
		if roster.size()>=capacity: continue
		var p := World.profile(c,id)
		if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id): continue
		if modern_registration:
			if not registration_busy_ready:
				registration_busy=Activity.faceit_busy_index(c)
				registration_busy_ready=true
			if Injuries.blocked(p,day_at) or Activity.faceit_busy(c,id,registration_busy) or Activity.dm_busy(c,id,day_at,minute_at) or Activity.aim_busy(p,day_at,minute_at) or not Activity.commitment(c,p,day_at,minute_at).is_empty() or activity_weight(c,p,true,day_at,recruitment_prize(reg))<=0.0: continue
		if modern_registration and int(reg.get("interest_version",0))>=2:
			if not Activity.can_train_aim(c,p,day_at,minute_at,registration_busy): continue
		if modern_registration and int(reg.get("interest_version",0))>=3:
			if _cup_entry_conflict(c,id,reg): continue
			var decision_day := floori(float(arrival)/1440.0)+1
			var willingness := cup_willingness(c,p,reg,decision_day,arrival)
			var roll := float(Activity.life_roll(p,decision_day,"cup-choice/"+str(reg.get("id","")),10000))/10000.0
			if roll>=willingness: continue
			var special_rookie := str(reg.get("eligibility_band",""))=="ROOKIE" and rookie_cup_special_chance(c,p)>0.0
			if not special_rookie and _prefers_later_cup(c,p,reg,decision_day,arrival,willingness): continue
		elif modern_registration and int(reg.get("interest_version",0))>=1:
			# Preserve the previous rules for already-created registration queues.
			if not _wants_evening_cup(c,p,reg,floori(float(arrival)/1440.0)+1,arrival): continue
		if _charge_entry(c,reg,id):
			roster.append(id)
			if not modern_registration: draw_slots(reg)
	if modern_registration: reg["attempted"]=attempted

static func _close_registration(c: Dictionary,reg: Dictionary) -> void:
	var roster: Array=reg["roster"]
	var capacity:=int(reg.get("capacity",8))
	# New cups retain real vacancies. Legacy paid/old brackets keep their
	# original refund and replacement rules.
	var modern := int(reg.get("format_version",0))==EVENING_VERSION
	var busy_index := Activity.faceit_busy_index(c) if modern else {}
	var day_now := int(c.get("day",1))
	var minute_now := int(c.get("calendar",{}).get("minute",480))
	for id in roster.duplicate():
		if id=="you":
			# Match the UI's normal eligibility at the draw too. In
			# particular, don't charge for a clash with an official game.
			if modern and (_human_occupied(c) or not load("res://scripts/career_calendar.gd").reason(c,"AIM_DUEL",true).is_empty()):
				_refund_entry(c,reg,"you")
				roster.erase("you")
			continue
		if modern:
			var owner:=Accounts.owner(c,str(id))
			if not owner.is_empty() and int(owner.get("npc_activity",{}).get("cup_checkin",-1))==int(reg["close"]):
				Activity.ledger(owner).erase("cup_checkin")
		var entrant := World.profile(c,str(id))
		var special_busy := false
		if Special.is_identity(str(id)):
			var day := int(c.get("day",1))
			var minute := int(c.get("calendar",{}).get("minute",480))
			special_busy = str(id) in World.live_ids(c) or Activity.dm_busy(c,str(id),day,minute)
		var occupied := modern and not entrant.is_empty() and (Activity.faceit_busy(c,str(id),busy_index) or Activity.dm_busy(c,str(id),day_now,minute_now) or Activity.aim_busy(entrant,day_now,minute_now) or not Activity.commitment(c,entrant,day_now,minute_now).is_empty())
		var unavailable := false
		if modern and int(reg.get("interest_version",0))>=3 and not entrant.is_empty() and not occupied:
			# Check actual starting availability, not merely the absence of
			# another live match. A real-life errand or work can intervene.
			unavailable=not Activity.can_train_aim(c,entrant,day_now,minute_now,busy_index,0)
			if not unavailable: unavailable=_map_conflict(c,str(id),_stamp(c))
		if entrant.is_empty() or Moderation.banned(c,str(id)) or Injuries.blocked(entrant,day_now) or activity_weight(c,entrant,true,-1,recruitment_prize(reg))<=0.0 or special_busy or occupied or unavailable:
			_refund_entry(c,reg,str(id))
			roster.erase(id)
	if not modern and roster.size()<capacity:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(reg["seed"])+9871
		if entry_fee(reg)==0:
			roster.append_array(_cup_candidates(c,rng,capacity-roster.size(),roster,prize_for(reg,true),int(reg.get("max_elo",0))))
	_start_registered_cup(c,reg)

static func entry_reason(c: Dictionary, event_id: String = "") -> String:
	if Injuries.blocked(c,int(c.get("day",1))): return "INJURED"
	var reg := sync_cups(c,event_id)
	return entry_reason_for(c,reg,state(c))

# The LIVE view consumes settled data; it must not start a match on refresh.
static func entry_reason_for(c: Dictionary,reg: Dictionary,s: Dictionary) -> String:
	if Injuries.blocked(c,int(c.get("day",1))): return "INJURED"
	if reg.is_empty():
		return "CLOSED"
	if reg["status"]=="OPEN" and reg["roster"].has("you"):
		return "REGISTERED"
	if reg["status"]=="FINISHED" and reg["roster"].has("you"):
		return "COMPLETED"
	if s["cup"].get("status","")=="ACTIVE":
		return "ACTIVE_CUP"
	for other in s["daily_cups"]:
		if other.get("id","")!=reg.get("id","") and other.get("status","")=="OPEN" and other.get("roster",[]).has("you"):
			return "ACTIVE_CUP"
	if reg["status"]=="PENDING":
		return "NOT_OPEN"
	if reg["status"]!="OPEN":
		return "CLOSED"
	if reg["roster"].size()>=int(reg.get("capacity",8)):
		return "FULL"
	if int(reg.get("interest_version",0))>=6 and _human_occupied(c): return "BUSY"
	if int(s["played"])<5:
		return "QUALIFICATION"
	if str(reg.get("eligibility_band",""))=="ROOKIE" and not novice_cup_eligible(c,c):
		return "RATING_LIMIT"
	if int(reg.get("max_elo",0))>0 and _cup_rating_from_state(s,c)>int(reg["max_elo"]):
		return "RATING_LIMIT"
	if int(Pro.state(c).get("balance",0))<entry_fee(reg): return "NO_MONEY"
	return ""

static func enter_cup(c: Dictionary, mode: String, _seed_value: int, event_id: String = "") -> bool:
	var reg := sync_cups(c,event_id)
	if reg.is_empty() or mode!=str(reg["mode"]) or not entry_reason(c,str(reg["id"])).is_empty():
		return false
	if not _charge_entry(c,reg,"you"): return false
	reg["roster"].append("you")
	if int(reg.get("format_version",0))!=EVENING_VERSION: draw_slots(reg)
	return true

static func leave_cup(c: Dictionary, event_id: String = "") -> bool:
	var reg := sync_cups(c,event_id)
	if reg.is_empty() or reg["status"]!="OPEN" or not reg["roster"].has("you"):
		return false
	_refund_entry(c,reg,"you")
	reg["roster"].erase("you")
	if int(reg.get("format_version",0))!=EVENING_VERSION: draw_slots(reg)
	_update_registration(c,reg,_stamp(c))
	return true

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

static func prepare_cup_session(c: Dictionary) -> Dictionary:
	if Injuries.blocked(c,int(c.get("day",1))): return {}
	var cup: Dictionary = state(c)["cup"]
	if cup.get("status","")!="ACTIVE" or cup.get("awaiting_round",false): return {}
	var stage := int(cup["stage"])
	var a_id := ""
	var b_id := ""
	var seed_value := 0
	var map_index := 0
	if is_final(cup,stage):
		var series := final_series(cup)
		if series.is_empty(): return {"session_kind":"CUP_AUTO"}
		var wins: Array = series["wins"]
		if maxi(int(wins[0]),int(wins[1]))>=2: return {"session_kind":"CUP_AUTO"}
		a_id = str(series["a"])
		b_id = str(series["b"])
		map_index=int(series["maps"].size())
		seed_value = int(cup["seed"])+stage*100+map_index*1009
	else:
		var remaining: Array = cup.get("remaining",[])
		for i in range(0,remaining.size(),2):
			if i+1>=remaining.size(): continue
			var candidate_a := str(remaining[i])
			var candidate_b := str(remaining[i+1])
			if candidate_a=="you" or candidate_b=="you":
				a_id = candidate_a
				b_id = candidate_b
				if a_id.is_empty() or b_id.is_empty(): return {"session_kind":"CUP_BYE"}
				seed_value = int(cup["seed"])+stage*100+i
				break
	if a_id.is_empty() or b_id.is_empty(): return {}
	var a: Dictionary = c if a_id=="you" else World.profile(c,a_id)
	var b: Dictionary = c if b_id=="you" else World.profile(c,b_id)
	if a.is_empty() or b.is_empty(): return {"session_kind":"CUP_AUTO"}
	var session: Dictionary = create_duel_session(a,b,str(cup["mode"]),seed_value)
	if session.is_empty(): return {"session_kind":"CUP_AUTO"}
	session["session_kind"] = "CUP"
	session["cup_a"] = a_id
	session["cup_b"] = b_id
	session["cup_stage"] = stage
	session["cup_seed"] = int(cup["seed"])
	session["cup_map"] = map_index
	return session

# A completed live duel is valid only for the exact saved bracket/map.
# Never reuse a previous final map simply because the opponents are the same.
static func _prepared_cup_valid(cup: Dictionary,result: Dictionary) -> bool:
	if result.is_empty(): return true
	var stage := int(cup["stage"])
	if int(result.get("cup_seed",-1))!=int(cup["seed"]) or int(result.get("cup_stage",-1))!=stage: return false
	var a := str(result.get("a",""))
	var b := str(result.get("b",""))
	if a!="you" and b!="you": return false
	if str(result.get("mode",""))!=str(cup["mode"]): return false
	var rounds: Variant = result.get("rounds")
	if not rounds is Array: return false
	var counts := [0,0]
	for raw in rounds:
		if raw not in [0,1] or maxi(counts[0],counts[1])>=13: return false
		counts[int(raw)]+=1
	if maxi(counts[0],counts[1])!=13 or result.get("our_score")!=counts[0] or result.get("enemy_score")!=counts[1] or result.get("won")!=(counts[0]>counts[1]): return false
	if is_final(cup,stage):
		var series := final_series(cup)
		return not series.is_empty() and int(result.get("cup_map",-1))==series["maps"].size() and series["a"]==a and series["b"]==b
	if int(result.get("cup_map",-1))!=0: return false
	var remaining: Array = cup.get("remaining",[])
	for i in range(0,remaining.size()-1,2):
		if remaining[i]==a and remaining[i+1]==b: return true
	return false

static func cup_match(c: Dictionary,prepared_result: Dictionary = {}) -> Dictionary:
	if Injuries.blocked(c,int(c.get("day",1))): return {}
	expire(c)
	var cup: Dictionary = state(c)["cup"]
	if cup.get("status", "") != "ACTIVE" or not _prepared_cup_valid(cup,prepared_result):
		return {}
	if cup.get("clocked",false):
		if cup.get("awaiting_round",false) or prepared_result.is_empty(): return {}
		if not is_final(cup): return _clock_human(c,cup,prepared_result)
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
			winners.append(_record_bye(cup,a_id,b_id,stage))
			continue
		var a: Dictionary = c if a_id == "you" else World.profile(c, a_id)
		var b: Dictionary = c if b_id=="you" else World.profile(c,b_id)
		if a.is_empty() or b.is_empty():
			_finish_cup(c, "EXPIRED", 0)
			return {}
		var result: Dictionary = prepared_result.duplicate(true) if not prepared_result.is_empty() and str(prepared_result.get("a",""))==a_id and str(prepared_result.get("b",""))==b_id else simulate(a,b,str(cup["mode"]),int(cup["seed"])+stage*100+i)
		result["a_name"] = str(a.get("name",a.get("player_name",a_id)))
		result["ranked"] = false
		cup["results"].append({"stage": stage, "a": a_id, "b": b_id, "score": "%d:%d" % [result["our_score"], result["enemy_score"]], "winner": a_id if result["won"] else b_id,"best_of":1,"rounds":result["rounds"].duplicate()})
		winners.append(a_id if result["won"] else b_id)
		if a_id!="you":
			_record_cup_map(c,a,result,true)
		if b_id!="you":
			_record_cup_map(c,b,result,false)
		if a_id=="you" or b_id=="you":
			own = _own_result(result,a,a_id,b_id)
	if not own.is_empty():
		_remember(c, own, false)
	cup["remaining"] = winners
	cup["stage"] = stage + 1
	if int(cup.get("format_version",0))==EVENING_VERSION:
		_release_participants(c,cup,winners,_stamp(c)+15)
	if winners.size() == 1:
		cup["champion"] = winners[0]
		_finish_cup(c, "CHAMPION" if winners[0] == "you" else "ELIMINATED", prize_for(cup,winners[0]=="you"))
	elif not "you" in winners:
		# A resolving NPC-only bracket is no longer an active human cup.
		cup["status"] = "ELIMINATED"
		_finish_npc_bracket(c, cup, winners)
		_finish_cup(c,"ELIMINATED",semifinal_prize(cup) if remaining.size()==4 else 0)
		if int(cup.get("format_version",0))==EVENING_VERSION:
			_reserve_completed_rounds(c,cup,stage+1,_stamp(c)+15)
	else:
		_advance_human_byes(c,cup)
	return own

static func _play_final_map(c: Dictionary,cup: Dictionary,prepared_result: Dictionary = {}) -> Dictionary:
	var series := final_series(cup)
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
	var result: Dictionary = prepared_result.duplicate(true) if not prepared_result.is_empty() and str(prepared_result.get("a",""))==a_id and str(prepared_result.get("b",""))==b_id else _series_map(a,b,cup,stage,0,maps.size())
	result["a_name"] = str(a.get("name",a.get("player_name",a_id)))
	result["ranked"] = false
	maps.append(result.duplicate(true))
	wins[0 if result["won"] else 1] += 1
	cup["final_series"] = series
	var own := _own_result(result,a,a_id,b_id)
	own["best_of"] = 3
	own["series_map"] = maps.size()
	own["series_score"] = "%d:%d" % (wins if a_id=="you" else [wins[1],wins[0]])
	_remember(c,own,false)
	var opponent: Dictionary = b if a_id=="you" else a
	_record_cup_map(c,opponent,result,a_id!="you")
	if maxi(wins[0],wins[1])<2:
		if cup.get("clocked",false):
			cup["deadline_stamp"]=_stamp(c)+NEXT_MAP_WINDOW
			_hold_participants(c,cup,[next_opponent(cup)],deadline_stamp(cup))
		return own
	var winner := a_id if wins[0]==2 else b_id
	cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"%d:%d"%wins,"winner":winner,"best_of":3,"maps":maps.duplicate(true)})
	cup["remaining"] = [winner]
	cup["stage"] = stage+1
	cup["champion"] = winner
	cup.erase("final_series")
	_finish_cup(c,"CHAMPION" if winner=="you" else "ELIMINATED",prize_for(cup,winner=="you"))
	return own

# Count only played maps, never a bracket walkover. Cup maps are unranked.
static func _record_cup_map(c: Dictionary,p: Dictionary,result: Dictionary,side_a: bool) -> void:
	_record_npc(c,p,bool(result["won"])==side_a,0,result,side_a)
	_cup_load(p,result,side_a,int(result.get("day",c["day"])))

static func _cup_load(p: Dictionary,result: Dictionary,side_a: bool,day: int) -> void:
	Attributes.practice_aim(p,str(result.get("mode","RIFLE")),day)
	var margin := float(int(result["our_score"])-int(result["enemy_score"]))*(1.0 if side_a else -1.0)
	Form.update(p,"AIM_DUEL",day,1.0+margin/26.0,bool(result["won"])==side_a,result["rounds"].size(),true)

# Physical NPCs cannot join FACEIT, DM or another AIM session while committed
# to an active evening cup. These holds never count as played duels.
static func _hold_participants(c: Dictionary,cup: Dictionary,ids: Array,until: int) -> void:
	for raw in ids:
		var id := str(raw)
		if id.is_empty() or id=="you": continue
		var p := Accounts.owner(c,id)
		if p.is_empty(): continue
		var ledger := Activity.ledger(p)
		ledger["aim_cup_id"]=str(cup["id"])
		ledger["aim_cup_start"]=_stamp(c)
		ledger["aim_cup_until"]=until

static func _release_participants(c: Dictionary,cup: Dictionary,keep: Array,until: int) -> void:
	for raw in cup.get("roster",[]):
		var id := str(raw)
		if id.is_empty() or id=="you" or id in keep: continue
		var p := Accounts.owner(c,id)
		if p.is_empty(): continue
		var ledger := Activity.ledger(p)
		if str(ledger.get("aim_cup_id",""))==str(cup.get("id","")):
			var old_end:=int(ledger.get("aim_cup_until",until))
			var end:=mini(old_end,until)
			ledger["aim_cup_until"]=end
			# Do not create a new recovery window each time an eliminated player is visited.
			if not cup.get("clocked",false) and old_end>_stamp(c) and end>=_stamp(c):
				Activity.LifeTime.record_elapsed(p,int(ledger.get("aim_cup_start",Activity.LifeTime.NONE)),end,"AIM DUEL")
				Activity.mark_activity_end(p,end)

# The unattended bracket uses the existing real duel engine. Reserve the
# time represented by completed maps, without inventing matches for BYEs.
static func _reserve_completed_rounds(c: Dictionary,cup: Dictionary,from_stage: int,start: int) -> void:
	var ends := {}
	for result in cup.get("results",[]):
		var stage := int(result.get("stage",-1))
		if stage<from_stage or bool(result.get("bye",false)) or bool(result.get("forfeit",false)): continue
		var maps: int = result.get("maps",[]).size() if int(result.get("best_of",1))==3 else 1
		var until := start+(stage-from_stage+maps)*15
		for id in [str(result.get("a","")),str(result.get("b",""))]:
			if id.is_empty() or id=="you": continue
			ends[id]=maxi(int(ends.get(id,0)),until)
	for id in ends:
		_hold_participants(c,cup,[id],int(ends[id]))

# A vacant slot is not a duel, never generates rounds, and never changes
# stats, fatigue, Elo or the random stream of actual maps.
static func _record_bye(cup: Dictionary,a_id: String,b_id: String,stage: int) -> String:
	var winner := b_id if a_id.is_empty() else a_id
	cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"—:—","winner":winner,"bye":true,"best_of":1,"rounds":[]})
	return winner

# Resolve the whole round when the human has a free pass. The player does
# not spend energy/time clicking an empty opponent. NPC pairs still play.
static func _advance_human_byes(c: Dictionary,cup: Dictionary) -> void:
	if int(cup.get("format_version",0))!=EVENING_VERSION: return
	while cup.get("status","")=="ACTIVE" and next_opponent(cup).is_empty() and cup["remaining"].size()>1:
		var remaining: Array=cup["remaining"]
		var stage := int(cup["stage"])
		var winners: Array=[]
		for i in range(0,remaining.size(),2):
			var a_id := str(remaining[i])
			var b_id := str(remaining[i+1])
			winners.append(_record_bye(cup,a_id,b_id,stage) if a_id.is_empty() or b_id.is_empty() else _npc_cup_pair(c,cup,a_id,b_id,stage,i))
		cup["remaining"]=winners
		cup["stage"]=stage+1
		_release_participants(c,cup,winners,_stamp(c)+15)
		if winners.size()==1:
			cup["champion"]=winners[0]
			_finish_cup(c,"CHAMPION",prize_for(cup,true))

static func _npc_cup_pair(c: Dictionary, cup: Dictionary, a_id: String, b_id: String, stage: int, index: int) -> String:
	if a_id.is_empty() or b_id.is_empty(): return _record_bye(cup,a_id,b_id,stage)
	var a := World.profile(c, a_id)
	var b := World.profile(c, b_id)
	if is_final(cup,stage):
		var maps: Array = []
		var wins := [0,0]
		var missing := a.is_empty() or b.is_empty()
		if missing:
			wins[1 if a.is_empty() else 0] = 2
		else:
			while maxi(wins[0],wins[1])<2:
				var played := _series_map(a,b,cup,stage,index,maps.size())
				played["a_name"] = str(a.get("name",a_id))
				played["ranked"] = false
				maps.append(played)
				wins[0 if played["won"] else 1] += 1
				_record_cup_map(c,a,played,true)
				_record_cup_map(c,b,played,false)
		var champion := a_id if wins[0]==2 else b_id
		cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"%d:%d"%wins,"winner":champion,"best_of":3,"maps":maps,"forfeit":missing})
		return champion
	# Archived or missing contestants cannot crash an unattended bracket.
	var result := simulate(a,b,str(cup["mode"]),int(cup["seed"])+stage*100+index) if not a.is_empty() and not b.is_empty() else {"won":not a.is_empty(),"our_score":13 if not a.is_empty() else 0,"enemy_score":0 if not a.is_empty() else 13}
	if not a.is_empty() and not b.is_empty():
		result["a_name"] = str(a.get("name",a_id))
		result["ranked"] = false
		_record_cup_map(c,a,result,true)
		_record_cup_map(c,b,result,false)
	var winner := a_id if result["won"] else b_id
	cup["results"].append({"stage": stage, "a": a_id, "b": b_id, "score": "%d:%d" % [result["our_score"], result["enemy_score"]], "winner": winner,"best_of":1,"rounds":result.get("rounds",[]).duplicate(),"forfeit":a.is_empty() or b.is_empty()})
	return winner

static func _finish_npc_bracket(c: Dictionary, cup: Dictionary, winners: Array) -> void:
	while winners.size() > 1:
		var next: Array = []
		for i in range(0, winners.size(), 2):
			next.append(_npc_cup_pair(c, cup, str(winners[i]), str(winners[i+1]), int(cup["stage"]), i))
		winners = next
		cup["stage"] = int(cup["stage"]) + 1
	cup["remaining"] = winners
	if winners.size() == 1:
		cup["champion"] = winners[0]

static func ladder(c: Dictionary) -> Array:
	var s := state(c)
	var legacy := int(s["rating_version"])<RATING_VERSION
	var rows: Array = [{"id":"you","name":str(c["player_name"]),"elo":int(s["elo"]),"ranked":legacy or int(s["ranked_played"])>0}]
	for p in c.get("faceit_players", []):
		var stats: Dictionary = s["npc_stats"].get(p["id"],{})
		rows.append({"id":p["id"],"name":p["name"],"elo":_rating_from_state(s,p),"ranked":legacy or int(stats.get("ranked_played",0))>0})
	return _ordered_ladder(rows)

static func _reference_ladder_order(rows: Array) -> Array:
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if bool(a["ranked"])!=bool(b["ranked"]): return bool(a["ranked"])
		return int(a["elo"])>int(b["elo"]) if int(a["elo"])!=int(b["elo"]) else str(a["id"])<str(b["id"]))
	return rows

# The visible ladder order is ranked first, Elo high to low, then literal
# string ID (not localized display name). Give each exact unique ID a
# lexical ordinal, and sort integers without Dictionary lookups in each
# comparator. Old ambiguous rows keep the original engine tie behavior.
static func _ordered_ladder(rows: Array) -> Array:
	var n := rows.size()
	if n<128 or n>65536: return _reference_ladder_order(rows)
	var by_id := {}
	for row in rows:
		var id: Variant=row["id"]
		if not id is String or by_id.has(id): return _reference_ladder_order(rows)
		by_id[id]=row
	var ids:=by_id.keys()
	ids.sort()
	var order:=PackedInt64Array()
	if order.resize(n)!=OK: return _reference_ladder_order(rows)
	for i in range(n):
		var row: Dictionary=by_id[ids[i]]
		var elo: Variant=row["elo"]
		if not elo is int or elo<0 or elo>4000 or not row["ranked"] is bool:
			return _reference_ladder_order(rows)
		if i>0 and not ids[i-1]<ids[i]: return _reference_ladder_order(rows)
		var band:=4000-int(elo)+(0 if row["ranked"] else 4001)
		order[i]=band*n+i
	order.sort()
	for i in range(n): rows[i]=by_id[ids[order[i]%n]]
	return rows
