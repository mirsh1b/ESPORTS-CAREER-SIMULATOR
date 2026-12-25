extends "res://scripts/npc_activity/common.gd"

static func personal_busy(p: Dictionary,day: int,minute: int,known_kind: String="") -> bool:
	return personal_gate(p,day,minute,false,known_kind)==PersonalGate.BUSY

# Individual preferences move day to day. A ranked enthusiast might choose
# mechanical practice today and return to FACEIT tomorrow.
# Ambitions affect voluntary activity choice, never eligibility, results or XP.
# Read the existing identity record; no initialization, RNG or global scans.
static func ambition_interest(p: Dictionary,day: int,mode: String,observed: int = -1) -> float:
	if day<1 or p.get("id","")=="you" or p.has("retired_day") or bool(p.get("retired",false)): return 1.0
	var identity: Variant=p.get("link_identity",{})
	if not identity is Dictionary: return 1.0
	var row: Variant=identity.get("profile_ambition",{})
	if not row is Dictionary or row.get("version")!=1: return 1.0
	var kind := str(row.get("kind",""))
	var matches_mode := (mode=="AIM" and kind in ["AIM_DUELS","AIM_WINS"]) or (mode=="AIM_CUP" and kind=="AIM_CUPS") or (mode=="DM" and kind in ["DM_MINUTES","DM_KILLS"]) or (mode=="FACEIT" and kind=="FACEIT_WINS")
	if not matches_mode: return 1.0
	var started := int(row.get("started",0))
	var target := int(row.get("target",0))
	var base := int(row.get("base",-1))
	if started<1 or started>day or target<1 or base<0 or int(row.get("completed",0))>0: return 1.0
	if mode=="FACEIT":
		var uid := str(p.get("faceit_account_uid","faceit_primary_"+str(p.get("id",""))))
		if uid.is_empty() or row.get("account_uid","")!=uid or p.get("link_faceit_public_uid","")!=uid or bool(p.get("faceit_no_account",false)) or bool(p.get("locked",false)) or bool(p.get("darknet_contract",false)): return 1.0
		if bool(p.get("account_buyer",false)) and p.get("link_faceit_private_uid","")!=uid: return 1.0
	var progress := int(row.get("last_progress",0))
	if observed>=0:
		if observed<base: return 1.0
		progress=observed-base
	if progress>=target: return 1.0
	# Different personalities keep different degrees of commitment. A goal
	# creates a preference, not a reservation or guaranteed daily activity.
	var discipline := float(posmod((str(p.get("id",""))+"/ambition-drive").hash(),101))/100.0
	var stalled := maxi(0,day-int(row.get("progress_day",started)))
	var fade := lerpf(1.0,0.55,clampf(float(stalled-21)/90.0,0.0,1.0))
	var boost := lerpf(0.35,1.05,discipline)*fade
	return 1.0+boost

static func casual_age_factor(p: Dictionary,mode: String) -> float:
	if mode not in ["FACEIT","DM"]: return 1.0
	var age:=int(p.get("development",{}).get("age",23))
	var factor:=1.0
	if age>=40: factor=lerpf(1.0,0.18,clampf(float(age-40)/30.0,0.0,1.0))
	if p.has("pro_retired_day_v1"): factor*=0.65
	return factor

static func _mode_roll(p: Dictionary,day: int,mode: String) -> float:
	var personal := life_roll(p,0,"mode/"+mode,101)
	var today := life_roll(p,day,"mode/"+mode,101)
	return 0.60+0.004*float(personal)+0.006*float(today)

# Only the identity/date roll may be reused. Life phase, ambition progress
# and age are mutable and must be applied in the original multiplication order.
static func _apply_interest(p: Dictionary,day: int,mode: String,roll: float,seeded_fallback: float=-1.0) -> float:
	var goal_factor := ambition_interest(p,day,mode)*casual_age_factor(p,mode) if mode in ["FACEIT","DM"] else 1.0
	return roll*LifePhase.factor(p,day,mode,seeded_fallback)*goal_factor

static func daily_mode_interest(p: Dictionary,day: int,mode: String) -> float:
	if native_daily_enabled and mode in ["FACEIT","DM"]:
		var native := _native_day(p,day)
		if not native.is_empty(): return _apply_interest(p,day,mode,native[7 if mode=="FACEIT" else 8])
	return _apply_interest(p,day,mode,_mode_roll(p,day,mode))

# The cash ladder changes voluntary queue interest only. Availability, work,
# sleep, injuries, fatigue and all daily/weekly limits remain authoritative.
static func monthly_ladder_interest(p: Dictionary,kind: String,day: int,minute: int) -> bool:
	return _ladder_interest(p,kind,day,"monthly-ladder/%d"%floori(float(minute)/15.0))

static func _ladder_interest(p: Dictionary,kind: String,day: int,salt: String,athlete: Variant=null,prefix: String="",prepared_roll: int=-1) -> bool:
	if day<1 or kind in PRO_KINDS or (Athlete.is_athlete(p) if athlete==null else bool(athlete)) or bool(p.get("faceit_no_account",false)) or p.has("retired_day") or bool(p.get("retired",false)): return false
	var roll:=prepared_roll
	if roll<0:
		if personal_roll(p,"ladder-interest",100)>=65: return false
		roll=life_roll(p,day,salt,100,prefix)
	if roll>=12: return false
	return roll<6 or Dates.month_bounds(day).y-day<7

# Pure clock-only factor; safe to share across a cooperative queue scan.
static func ranked_time_factor(minute: int) -> float:
	var hour := float(minute)/60.0
	var peak := exp(-pow((hour-19.5)/5.5,2.0))
	return 0.50+0.65*peak

# Per-scan values depend only on this timestamp. Never hold a reference
# to a live player across queue yields or cache a decision to join.
class RankedWindow:
	var arrivals: Dictionary = {}
	var monthly_rolls: Dictionary = {}
	var by_id: Dictionary = {}
	var values:=PackedFloat64Array()
	var offset:=0

	func use_hour(hour: Dictionary,quarter: int) -> void:
		offset=quarter+1
		by_id=hour.get("by_id",{})
		values=hour.get("values",PackedFloat64Array())
		arrivals=hour.ranked[quarter] if hour.get("ranked",[]).size()>quarter else {}
		monthly_rolls=hour.monthly[quarter] if hour.get("monthly",[]).size()>quarter else {}

	func prepared_index(id: String) -> int:
		var slot:=int(by_id.get(id,-1))
		return slot*9+offset if slot>=0 else -1

	var day: int
	var minute: int
	var time_factor: float
	var monthly: String
	var ladder: String
	var arrival: String
	var day_suffix: String
	var habits: Dictionary
	var memoized := false

# Identity/date rolls. Transfers and psychology changes invalidate the
# category-dependent terms immediately, even in the middle of a day.
class _RankedHabit:
	var kind: String
	var reaction: String
	var native_daily: bool
	var mode: float
	var weekend: float
	var marathon: bool
	# Only the authored-preference fallback, seeded solely by identity.
	# Actual preferences, rhythm and phase are still read each time.
	var seeded_faceit_trait := -1.0

static func ranked_window(day: int,minute: int,time_factor: float = -1.0) -> RankedWindow:
	var window := RankedWindow.new()
	window.day=day
	window.minute=minute
	var tick := str(floori(float(minute)/15.0))
	window.time_factor=ranked_time_factor(minute) if time_factor<0.0 else time_factor
	window.monthly="monthly-ladder/"+tick
	window.ladder="ladder-life/"+tick
	window.arrival="ranked-arrival/"+tick
	window.day_suffix="/%d/"%day
	if day>=1:
		var cache: Variant=_memo_cache("ranked")
		if cache is Dictionary:
			window.memoized=true
			window.habits=_memo_day(cache,day)
	return window

# FACEIT only. General weekend interest also drives DM.
static func _ranked_weekend(kind: String,factor: float) -> float:
	if kind in ["STUDENT","CASUAL"] and factor>1.0: return factor-0.30
	return factor

static func _ranked_habit(p: Dictionary,day: int,kind: String,reaction: String,habits: Dictionary,id: String) -> _RankedHabit:
	var prior: _RankedHabit=habits.get(id)
	if prior!=null and prior.kind==kind and prior.reaction==reaction and prior.native_daily==native_daily_enabled: return prior
	var habit := _RankedHabit.new()
	habit.kind=kind
	habit.reaction=reaction
	habit.native_daily=native_daily_enabled
	if day>1 and not id.is_empty(): habit.seeded_faceit_trait=LifePhase.seeded_faceit_trait(id)
	# Native daily data already contains all three deterministic terms.
	# Keep the original operation order when applying live modifiers below.
	var native := _native_day(p,day,kind) if native_daily_enabled else PackedFloat64Array()
	if not native.is_empty():
		habit.mode=native[7]
		habit.weekend=native[9] if weekend(day) else 1.0
		habit.marathon=NATIVE_DAY_TYPES[int(native[0])] in ["DAY LEAVE","MARATHON"]
	else:
		habit.mode=_mode_roll(p,day,"FACEIT")
		habit.weekend=weekend_interest(p,day)
		habit.marathon=marathon(p,day)
	habit.weekend=_ranked_weekend(kind,habit.weekend)
	if habits.size()<MEMO_PLAYERS: habits[id]=habit
	return habit

static func wants_ranked(p: Dictionary,day: int,minute: int) -> bool:
	return _wants_ranked(p,day,minute,-1.0)

# A preference for using free time on CS, not a matchmaker weight. A CS
# contract supersedes the former occupation, as it does in work_window().
static func ranked_preference(p: Dictionary,kind: String,athlete: Variant=null) -> float:
	if kind in PRO_KINDS or (Athlete.is_athlete(p) if athlete==null else bool(athlete)): return 1.0
	match dota_occupation(p):
		"DOTA_PRO": return 0.55
		"DOTA_STREAMER": return 0.65
	# Apply once across solo, ladder and party intent. Keep staff shifts
	# and the separate Dota professions independent of entertainment cameos.
	if p.has("staff_start"): return 0.88 if kind=="STREAMER" else 1.0
	if kind=="GRINDER": return 1.65
	if kind=="STUDENT": return 0.78
	if kind=="CASUAL": return 0.62
	if kind=="STREAMER":
		if p.get("npc_occupation","")=="PERFORMER" or bool(p.get("reference_stats",_EMPTY_READ).get("media_pack_v1",false)): return 0.16
		return 0.88
	return 1.0

# Only the horizon of one typical map matters. Read the person's existing
# plans, not other players or all club fixtures. Exact eligibility still
# belongs to can_play(). An overnight window belongs to its starting day.
static func ranked_free_minutes(p: Dictionary,day: int,minute: int) -> int:
	var window:=schedule(p,day)
	var remaining:=window.y-minute
	if minute>=window.x and window.x>window.y:
		remaining+=1440
	elif minute<window.x:
		var previous:=schedule(p,day-1)
		remaining=previous.y-minute if previous.x>previous.y else 0
	if remaining<=0: return 0
	remaining=mini(remaining,LifeTime.map_minutes(25))
	var work:=work_window(p,day)
	if work.x>minute: remaining=mini(remaining,work.x-minute)
	if not Athlete.is_athlete(p):
		var event:=LifePhase.event(p,day)
		var start:=int(event.get("start",-1))
		if start>minute: remaining=mini(remaining,start-minute)
	var raw_state: Variant=p.get("npc_activity")
	var state: Dictionary=raw_state if raw_state is Dictionary else _EMPTY_READ
	if int(state.get("training_plan_day",-1))==day:
		var training:=int(state.get("training_plan_minute",-1))
		if training>minute: remaining=mini(remaining,training-minute)
	var now:=LifeTime.stamp(day,minute)
	for key in ["sleep_plan_start","aim_start","aim_cup_start"]:
		var at:=int(state.get(key,LifeTime.NONE))
		if at>now: remaining=mini(remaining,at-now)
	return LifeTime.minutes_before_next(LifeTime.entries(p),now,remaining)

# One soft opportunity cost per decision. Solo and ladder already use
# LifePhase interest; rematches already account for fatigue and streak length.
static func ranked_session_scale(p: Dictionary,day: int,minute: int,party: bool=false) -> float:
	if day<=1: return 1.0
	var free:=ranked_free_minutes(p,day,minute)
	var room:=lerpf(0.12,1.0,smoothstep(0.0,float(LifeTime.map_minutes(25)),float(free)))
	if party:
		var interest:=lerpf(1.0,clampf(daily_mode_interest(p,day,"FACEIT"),0.0,1.5),0.4)
		return room*ranked_preference(p,category(p))*interest
	var raw_condition: Variant=p.get("condition")
	var condition: Dictionary=raw_condition if raw_condition is Dictionary else _EMPTY_READ
	var fatigue:=float(condition.get("fatigue",0.0))
	if fatigue<=25.0: return room
	var rest:=_break_minutes(p,day,minute,condition)
	if rest>0: fatigue=Form.rest_fatigue(condition,rest)
	return room*(1.0-clampf(fatigue-25.0,0.0,35.0)*0.012)

# Keep the explicit-factor entry point: zero selects the ladder only.
static func _wants_ranked(p: Dictionary,day: int,minute: int,time_factor: float) -> bool:
	return _wants_ranked_in_window(p,ranked_window(day,minute,time_factor))

# A staged caller owns the packet until the next yield. If any words
# were appended, true means "pending", never permission to join.
static func _wants_ranked_in_window(p: Dictionary,window: RankedWindow,id: String="",packet: Variant=null,batch_rolls: int=-1) -> bool:
	var day := window.day
	var minute := window.minute
	if p.has("staff_start") and staff_mode(p,day)!="FACEIT": return false
	if id.is_empty(): id=str(p.get("id",""))
	var kind := category(p)
	var athlete:=Athlete.DATA.has(id)
	var preference:=ranked_preference(p,kind,athlete) if day>1 else 1.0
	var session:=-1.0
	# Native scan receipts already contain the same two immutable
	# quarter-hour draws. Avoid a second ID lookup for compact forecasts.
	var prepared:=-1 if window.values.is_empty() or (batch_rolls>=0 and preload("res://scripts/simulation_batches.gd").updates) else window.prepared_index(id)
	var monthly:=int(window.values[prepared+4]) if prepared>=0 else int(window.monthly_rolls.get(id,(batch_rolls>>14)&127 if batch_rolls>=0 else -1))
	# Defer the date prefix until a roll can actually qualify.
	if monthly<12 and _ladder_interest(p,kind,day,window.monthly,athlete,id+window.day_suffix,monthly):
		var ladder_roll:=batch_rolls>>21 if batch_rolls>=0 else life_roll(p,day,window.ladder,100,id+window.day_suffix)
		var interest:=minf(1.0,LifePhase.factor(p,day,"FACEIT")*casual_age_factor(p,"FACEIT")*preference)
		session=ranked_session_scale(p,day,minute)
		if ladder_roll<roundi(100.0*interest*session): return true
	# Read all mutable inputs at the exact decision point, never before a yield.
	# Only the pure intent formula is native; all actual availability stays here.
	if day<=1 and native_ranked_enabled and (window.memoized or _memo_allowed()) and not athlete and casual_age_factor(p,"FACEIT")==1.0:
		var code := NATIVE_RANK_KINDS.find(kind)
		if code>=0:
			if packet!=null:
				packet.append(id.hash())
				packet.append(code)
				var current:=rating_reaction(p,day)
				# On the introductory Tuesday only casual players can draw
				# day leave. Reuse the normal day-type rules for that category.
				var long_session:=marathon(p,day) if day!=1 or kind=="CASUAL" else false
				packet.append(int(long_session))
				packet.append(int(current=="CHASE"))
				return true
			var input := PackedFloat64Array([day,minute,id.hash(),code,int(marathon(p,day)),int(rating_reaction(p,day)=="CHASE")])
			var result = ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",1,input)
			if result is PackedFloat64Array and result.size()==1 and (result[0]==0.0 or result[0]==1.0):
				return result[0]==1.0
	var base := float(RANKED_ARRIVAL_BASE.get(kind,22))
	var reaction := rating_reaction(p,day)
	var habit := _ranked_habit(p,day,kind,reaction,window.habits,id) if window.memoized and not athlete else null
	var roll:=int(window.values[prepared]) if prepared>=0 else int(window.arrivals.get(id,batch_rolls&16383 if batch_rolls>=0 else -1))
	if roll<0: roll=life_roll(p,day,window.arrival,10000,id+window.day_suffix)
	# Later dates use a different probability scale. Ladder wins stay in
	# their original position, along with exceptional and unmemoized rows.
	if packet!=null and day>1 and habit!=null and session<0.0:
		packet.append(base*window.time_factor)
		packet.append(habit.mode)
		packet.append(habit.weekend)
		packet.append(habit.seeded_faceit_trait)
		packet.append(ambition_interest(p,day,"FACEIT")*casual_age_factor(p,"FACEIT"))
		packet.append(preference)
		packet.append(int(habit.marathon))
		packet.append(int(reaction=="CHASE"))
		packet.append(roll)
		return true
	var chance := base*window.time_factor
	if habit!=null:
		chance *= _apply_interest(p,day,"FACEIT",habit.mode,habit.seeded_faceit_trait)
		chance *= habit.weekend
	else:
		chance *= daily_mode_interest(p,day,"FACEIT")
		chance *= _ranked_weekend(kind,weekend_interest(p,day))
	if athlete:
		chance *= float(Athlete.DATA[id].get("chance",38))/100.0
	var marathon_today := habit.marathon if habit!=null else marathon(p,day)
	if marathon_today:
		chance *= 1.6
	if reaction=="CHASE": chance *= 1.35
	# The introductory rule uses the same mixed bits modulo 100.
	if day<=1 and casual_age_factor(p,"FACEIT")==1.0: return roll%100<clampi(roundi(chance),3,85)
	# No artificial minimum probability: a person can genuinely lose interest.
	# Defer the window lookup until the original roll could actually win.
	var threshold:=clampf(chance*100.0*preference,0.0,8500.0)
	if roll>=roundi(threshold): return false
	if session<0.0: session=ranked_session_scale(p,day,minute)
	return roll<roundi(threshold*session)

static func _break_minutes(p: Dictionary, day: int, minute: int,known_condition: Variant=null) -> int:
	var state: Variant=p.get("npc_activity")
	if not state is Dictionary: return 0
	var raw_end: Variant=state.get("last_end",-1)
	if not (raw_end is int or raw_end is float) or not is_finite(float(raw_end)): return 0
	var ended := int(raw_end)
	var now := (day-1)*1440+minute
	if ended<0 or now<=ended: return 0
	var condition: Dictionary=known_condition if known_condition is Dictionary else Form.ensure(p)
	if condition.has("last_npc_wake_at"):
		if ended<=int(condition["last_npc_wake_at"]): return 0
	elif floori(float(ended)/1440.0)+1<day and int(condition.get("last_npc_sleep_day",-1))>=day:
		return 0
	return clampi(now-ended,0,240)
