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

const _DUEL_INTEREST_WEIGHTS := {"GRINDER":1.0,"FREE":0.30,"SEMI_PRO":0.28,"T3":0.265,"T2":0.125,"T1":0.060}
const _CUP_INTEREST_WEIGHTS := {"GRINDER":1.0,"FREE":0.22,"SEMI_PRO":0.15,"T3":0.095,"T2":0.040,"T1":0.022}

# Ranked arrivals use all 60 minutes. The time to live is tied to the
# source hour/day, not to the hour in which the UI happens to poll.
const RANKED_MAX_PATIENCE := 12
const DECLINE_MINUTES := 30
const DECLINE_ELO := 5

# NPC rankings and player rankings share the same Elo offsets, but personal
# career history, energy and FACEIT rating are never changed by NPC duels.
static func _record_npc(c: Dictionary, p: Dictionary, won: bool, delta: int, duel: Dictionary = {}, side_a: bool = true) -> void:
	_record_npc_in_state(c,state(c),p,won,delta,duel,side_a)

static func _record_npc_in_state(c: Dictionary,s: Dictionary,p: Dictionary,won: bool,delta: int,duel: Dictionary,side_a: bool) -> void:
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

static func _stamp(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",480))

# The advertised deadline is an arrival cut-off, not the end of a
# 2–3 map series. Once seated, finish each real map and offer a bounded
# interval for the next one. Idling still results in a walkover.
const NEXT_MAP_WINDOW := 15

static func entry_fee(reg: Dictionary) -> int:
	# Lock the fee when an event is created; existing registrations retain their terms.
	if reg.has("entry_fee"): return maxi(0,int(reg["entry_fee"]))
	return 100 if prize_for(reg,true)>=500 else 0

static func _cup_wallet(c: Dictionary,id: String) -> Dictionary:
	if id=="you": return Pro.state(c)
	return load("res://scripts/skin_market.gd").finance(c,World.profile(c,id))

static func _refund_entry(c: Dictionary,reg: Dictionary,id: String) -> void:
	var paid: Dictionary = reg.get("entry_paid",{})
	if not paid.has(id): return
	var wallet := _cup_wallet(c,id)
	if not wallet.is_empty():
		wallet["balance"] = int(wallet.get("balance",0))+int(paid[id])
		if id!="you": wallet["goals_spent"] = int(wallet.get("goals_spent",0))-int(paid[id])
	paid.erase(id)

static func _human_occupied(c: Dictionary) -> bool:
	var day:=int(c.get("day",1))
	var minute:=posmod(_stamp(c),1440)
	return Activity.faceit_busy(c,"you") or not c.get("cybershoke",{}).get("session",{}).is_empty() or not Activity.LifeTime.status(c,day,minute).is_empty()

static func _cup_load(p: Dictionary,result: Dictionary,side_a: bool,day: int) -> void:
	Attributes.practice_aim(p,str(result.get("mode","RIFLE")),day)
	var margin := float(int(result["our_score"])-int(result["enemy_score"]))*(1.0 if side_a else -1.0)
	Form.update(p,"AIM_DUEL",day,1.0+margin/26.0,bool(result["won"])==side_a,result["rounds"].size(),true)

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
