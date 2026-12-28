extends RefCounted
const ControllerRules = preload("res://scripts/match_controller_rules.gd")
const RoundV4 = preload("res://scripts/faceit_round_model.gd")
const Injuries = preload("res://scripts/player_injuries.gd")

const _CONDITION_FIELDS := ["form", "fatigue", "confidence", "trend", "steps"]

# Assignment is unnecessary only when the old path would store the exact
# same float back into the same writable dictionary. Leave migration and
# the read-only/error path untouched. Bounds are inclusive (including -0).
static func _canonical_strain_write_is_noop(p: Dictionary,state: Dictionary) -> bool:
	var raw: Variant=state.get("strain")
	return raw is float and is_finite(raw) and raw>=0.0 and raw<=STRAIN_MAX and not p.is_read_only() and not state.is_read_only()

# Form is temporary and independent of permanent attributes and role mastery.
static func ensure(p: Dictionary, identity: String = "") -> Dictionary:
	var raw: Variant=p.get("condition")
	var state: Dictionary=raw if raw is Dictionary else {}
	# Old careers had no persistent NPC debt. Never invent past sleep duration.
	var debt_minutes: Variant=state.get("sleep_debt_minutes")
	if not (debt_minutes is int or debt_minutes is float): state["sleep_debt_minutes"]=0.0
	var debt: Variant=state.get("sleep_debt")
	if not (debt is int or debt is float): state["sleep_debt"]=0.0
	var history_valid := state.get("history",null) is Array
	# Validate/migrate history once. Never rescan an unbounded lifetime diary
	# on every NPC update; versioned rows are already normalized.
	if int(state.get("history_schema_version",0))!=1 or not history_valid:
		var history: Array=[]
		if history_valid:
			for entry in state["history"]:
				if entry is Dictionary and (entry.get("form") is int or entry.get("form") is float) and is_finite(float(entry["form"])):
					history.append(entry)
		state["history"]=history
		state["history_schema_version"]=1
	var complete := true
	for key in _CONDITION_FIELDS:
		var field: Variant=state.get(key)
		if not (field is int or field is float):
			complete = false
			break
	if complete:
		if _canonical_strain_write_is_noop(p,state): return state
		state["strain"] = strain(state)
		p["condition"]=state
		return state
	var id := identity if not identity.is_empty() else str(p.get("id","you"))
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()+31791
	var defaults := {"form": 55.0 if id=="you" else rng.randf_range(38.0,72.0), "fatigue": 0.0 if id=="you" else rng.randf_range(0.0,24.0), "confidence": 50.0 if id=="you" else rng.randf_range(35.0,65.0), "trend":0.0, "steps":0, "history":[]}
	for key in defaults:
		var value = state.get(key)
		if (not value is Array if key == "history" else not (value is int or value is float)):
			state[key] = defaults[key]
	var history: Array = []
	for entry in state["history"]:
		if entry is Dictionary and (entry.get("form") is int or entry.get("form") is float):
			history.append(entry)
	state["history"] = history
	state["strain"] = strain(state)
	p["condition"] = state
	return state

static func _rng(p: Dictionary, state: Dictionary, day: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/%d" % [str(p.get("id","you")),day,int(state["steps"])]).hash()
	return rng

static func _bound(x: float) -> float:
	return snappedf(clampf(x,0.0,100.0),0.1)

# Persistent overload is separate from the current day's fatigue. Old saves
# start at zero; invalid values cannot poison a career's condition.
const STRAIN_MAX := 60.0
const REST_STRAIN_PER_HOUR := 1.6
const SLEEP_STRAIN_PER_EIGHT_HOURS := 12.0
const STRAIN_FATIGUE_FLOOR := 0.20

static func minimum_fatigue(overload: float) -> float:
	return clampf(overload,0.0,STRAIN_MAX)*STRAIN_FATIGUE_FLOOR

# Shared deterministic recovery preview; neither changes the saved condition nor rolls form.
static func rest_strain(state: Dictionary, minutes: int) -> float:
	return snappedf(clampf(strain(state)-REST_STRAIN_PER_HOUR*clampf(float(minutes)/60.0,0.0,4.0),0.0,STRAIN_MAX),0.1)

static func rest_fatigue(state: Dictionary, minutes: int) -> float:
	var units := clampf(float(minutes)/60.0,0.0,4.0)
	return _bound(maxf(minimum_fatigue(rest_strain(state,minutes)),float(state.get("fatigue",0.0))-8.0*units))

static func strain(state: Dictionary) -> float:
	var value: Variant = state.get("strain",0.0)
	return clampf(float(value),0.0,STRAIN_MAX) if (value is int or value is float) and is_finite(float(value)) else 0.0

static func label(state: Dictionary) -> String:
	var v := float(state["form"])
	if v >= 80.0: return "ON FIRE"
	if v >= 65.0: return "GOOD"
	if v >= 45.0: return "STEADY"
	if v >= 30.0: return "OUT OF FORM"
	return "SLUMP"

# Additive duel-power modifier; fatigue remains costly even for elite players.
static func tilt_strength(p: Dictionary, day: int, continued: bool = false) -> float:
	var state: Dictionary = p.get("ranked_psychology",{})
	var reaction := str(state.get("reaction",""))
	if day>int(state.get("until",0)) or (reaction!="CHASE" and not (continued and reaction in ["REST","TRAIN"])): return 0.0
	var consistency := clampf(float(p.get("development",{}).get("consistency",60.0)),0.0,100.0)
	var losses := clampf(float(state.get("losses",3)),3.0,8.0)
	var experience := clampf(float(p.get("matches",0))/1000.0,0.0,1.0)
	var temperament := float(posmod((str(p.get("id",""))+"/tilt-temperament").hash(),101))/100.0
	return clampf(0.35+(losses-3.0)*0.10+(100.0-consistency)*0.003+temperament*0.15-experience*0.15-float(state.get("recovery_wins",0))*0.25,0.05,1.0)

# Eight hours of sleep per 24 hours; delayed sleep and missed sleep are
# accounted separately. Both controllers use the same capped combat penalty.
static func _sync_awake_state(s: Dictionary, awake_minutes: int) -> void:
	s["sleep_debt"]=clampf((float(s["sleep_debt_minutes"])+float(maxi(0,awake_minutes-960)))/60.0,0.0,12.0)

static func sync_awake(p: Dictionary, awake_minutes: int) -> void:
	_sync_awake_state(ensure(p),awake_minutes)

static func _settle_sleep_state(s: Dictionary, minutes: int) -> void:
	s["sleep_debt_minutes"]=clampf(float(s["sleep_debt_minutes"])+480.0-float(clampi(minutes,0,720)),0.0,720.0)
	_sync_awake_state(s,0)

static func settle_sleep_debt(p: Dictionary, minutes: int) -> void:
	_settle_sleep_state(ensure(p),minutes)

static func _sync_npc_awake_state(s: Dictionary, at: int) -> void:
	if not s.has("last_npc_wake_at"): return
	_sync_awake_state(s,maxi(0,at-int(s["last_npc_wake_at"])))

static func sync_npc_awake(p: Dictionary, at: int) -> void:
	_sync_npc_awake_state(ensure(p),at)

const SLEEP_PENALTIES := [0.0,0.2,0.5,1.0,1.7,2.5,3.5,4.7,6.0,7.4,8.9,10.4,12.0]

static func sleep_penalty(state: Dictionary) -> float:
	var hours:=clampf(float(state.get("sleep_debt",0.0)),0.0,12.0)
	var i:=mini(11,floori(hours))
	return lerpf(SLEEP_PENALTIES[i],SLEEP_PENALTIES[i+1],hours-i)

static func modifier(state: Dictionary) -> float:
	return (float(state["form"])-55.0)*0.46 + (float(state["confidence"])-50.0)*0.15 - float(state["fatigue"])*0.24 - strain(state)*0.10 - Injuries.penalty(state) - sleep_penalty(state) - clampf(float(state.get("practice_rust",0.0)),0.0,4.0)

# Versioned combat condition: frozen V1-V6 matches retain their exact modifier.
# V7 keeps form, confidence and fatigue meaningful without letting them dwarf skill.
const COMBAT_BALANCE_VERSION := 7
static func combat_modifier(state: Dictionary, model: int) -> float:
	if model < COMBAT_BALANCE_VERSION:
		return modifier(state)
	var form_effect := clampf((float(state["form"])-55.0)*0.22,-12.0,10.0)
	var confidence_effect := clampf((float(state["confidence"])-50.0)*0.08,-4.0,4.0)
	var fatigue_effect := clampf(float(state["fatigue"])*0.12,0.0,12.0)
	return form_effect+confidence_effect-fatigue_effect - strain(state)*0.10 - Injuries.penalty(state) - sleep_penalty(state) - clampf(float(state.get("practice_rust",0.0)),0.0,4.0)

static func effective_ovr(ovr: float, state: Dictionary, model: int = 0) -> float:
	return clampf(ovr+combat_modifier(state,model),1.0,100.0)

static func update(p: Dictionary, action: String, day: int, rating: float = 1.0, won: bool = false, rounds: int = 24, npc: bool = false, sleep_minutes: int = 480, activity_minutes: int = -1) -> void:
	_update_condition(p,ensure(p),action,day,rating,won,rounds,npc,sleep_minutes,activity_minutes)

# The caller owns a normalized condition. Never reuse it across a yield.
static func _update_condition(p: Dictionary,s: Dictionary,action: String,day: int,rating: float,won: bool,rounds: int,npc: bool,sleep_minutes: int,activity_minutes: int,progress: PackedFloat64Array=PackedFloat64Array(),offset: int=-1) -> void:
	var rng := _rng(p,s,day)
	var form := float(s["form"])
	var fatigue := float(s["fatigue"])
	var overload := strain(s)
	var confidence := float(s["confidence"])
	var consistency := float(p.get("development",{}).get("consistency",60.0))
	# Slowly changing hot/cold streaks; stronger consistency damps volatility.
	var volatility := 1.25-consistency*0.006
	var trend := clampf(float(s["trend"])*0.70 + rng.randfn(0.0,2.4)*volatility,-7.0,7.0)
	var performance := 0.0
	# Activity duration, not controller identity, determines temporary effects.
	var units := 1.0
	if action=="REST": units=clampf(float(60 if activity_minutes<0 else activity_minutes)/60.0,0.0,4.0)
	elif action=="TRAIN": units=clampf(float(90 if activity_minutes<0 else activity_minutes)/90.0,0.0,3.0)
	elif action=="SLEEP": units=clampf(float(sleep_minutes)/480.0,0.0,1.125)
	if units<=0.0: return
	match action:
		"MATCH":
			# One warm-up is spent by a completed match, regardless of controller.
			s.erase("dm_warmup")
			var tilt:=1.15 if tilt_strength(p,day,true)>0.0 else 1.0
			if offset>=0:
				fatigue+=progress[offset]*tilt
				overload+=progress[offset+1]
				performance=progress[offset+2]
				confidence+=progress[offset+3]
			else:
				fatigue += (12.0 + clampf((rounds-20)*0.24,-2.0,8.0)) * tilt
				overload += clampf(3.0 + (rounds-24)*0.05,2.0,4.5)
				performance = clampf((rating-1.0)*11.0,-5.0,5.0)
				confidence += clampf((rating-1.0)*9.0,-4.0,4.0) + (1.0 if won else -1.0)
		"AIM_DUEL":
			fatigue += 4.0
			overload += 0.6
			performance = clampf((rating-1.0)*5.0,-2.0,2.0)
			confidence += 0.7 if won else -0.5
		"TRAIN":
			fatigue += 12.0*units
			overload += 2.5*units
			performance = (1.5 if fatigue<60.0 else -2.0)*units
		"REST":
			var duration := 60 if activity_minutes<0 else activity_minutes
			overload = rest_strain(s,duration)
			fatigue = rest_fatigue(s,duration)
			performance = 0.8*units
			confidence += (50.0-confidence)*(1.0-pow(0.96,units))
		"SLEEP":
			var recovery := clampf(float(sleep_minutes) / 480.0, 0.0, 1.125)
			fatigue -= 48.0 * recovery
			overload -= SLEEP_STRAIN_PER_EIGHT_HOURS * recovery
			performance = 2.0 * recovery
			confidence += (50.0-confidence)*0.10 * recovery
		_:
			fatigue -= 12.0
	# Real rest and sleep reduce persistent load. Keep a smaller fatigue floor
	# so the separate direct combat penalty does not double-punish recovery.
	overload = snappedf(clampf(overload,0.0,STRAIN_MAX),0.1)
	fatigue = maxf(fatigue,minimum_fatigue(overload))
	s["strain"] = overload
	fatigue = _bound(fatigue)
	# Mean reversion prevents a permanent death spiral or infinite hot streak.
	# Retain the manual 60-minute recovery baseline; apply it to everyone.
	var scale := units*0.25 if action=="REST" else minf(1.0,units) if action=="SLEEP" else units
	form += ((55.0-form)*0.09 + trend + rng.randfn(0.0,3.8)*volatility - maxf(0.0,fatigue-45.0)*0.075)*scale + performance
	confidence += (50.0-confidence)*(1.0-pow(0.945,units))
	s["form"] = _bound(form)
	s["fatigue"] = fatigue
	s["confidence"] = _bound(confidence)
	s["trend"] = trend
	s["steps"] = int(s["steps"])+1
	if npc and action=="MATCH": ControllerRules.record_match(p,day,rating,won)
	if npc and (action=="SLEEP" or (action=="REST" and units>=1.0)): ControllerRules.record_recovery(p,day,action)
	if npc and action=="TRAIN": ControllerRules.record_training(p,day,fatigue,units)
	# Every persistent profile keeps its own complete form/fatigue/recovery timeline.
	var history: Array = s["history"]
	var event: Dictionary[String,Variant]={"day":day,"action":action,"form":s["form"],"fatigue":fatigue,"strain":overload,"confidence":s["confidence"]}
	if str(p.get("id","")).begins_with("npc_"): event.make_read_only()
	history.append(event)

# NPCs sleep overnight independently of FACEIT availability or club schedule.
# The stamp prevents loading a save, an extra world refresh, or catch-up
# simulation from granting the same night's recovery twice. Sleep is an
# actual condition transition for either controller.
static func npc_sleep_target(p: Dictionary,day: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/sleep/%d" % [str(p.get("id","")),day]).hash()
	var debt:=float(p.get("condition",{}).get("sleep_debt_minutes",0.0))
	return mini(540,rng.randi_range(360,540)+clampi(roundi(debt/2.0),0,120))

static func npc_sleep(p: Dictionary, day: int,actual_minutes: int=-1,wake_at: int=-2147483648) -> Dictionary:
	if str(p.get("id","you")) == "you": return ensure(p)
	var s := ensure(p)
	if int(s.get("last_npc_sleep_day",-2147483648)) >= day: return s
	var minutes:=npc_sleep_target(p,day) if actual_minutes<0 else maxi(0,actual_minutes)
	if minutes>0:
		_update_condition(p,s,"SLEEP",day,1.0,false,24,true,minutes,-1)
		s["strain"]=strain(s)
	_settle_sleep_state(s,minutes)
	# A missed sleep window cannot be credited again by save/load.
	# Keep the previous wake stamp if sleep was completely missed.
	if minutes>0 and wake_at!=-2147483648: s["last_npc_wake_at"]=wake_at
	elif wake_at!=-2147483648 and s.has("last_npc_wake_at"): _sync_npc_awake_state(s,wake_at)
	s["last_npc_sleep_day"]=day
	return s

# NPC sessions are shorter than the user's full training activity.
static func npc_training_load(p: Dictionary, day: int = -1) -> void:
	update(p,"TRAIN",day if day>=0 else int(p.get("day",1)),1.0,false,24,true,480,30)

static func freshness(state: Dictionary) -> float:
	return 100.0-clampf(float(state.get("fatigue",0.0)),0.0,100.0)

static func background_rest(p: Dictionary, day: int) -> bool:
	var s := ensure(p)
	return float(s["fatigue"])>=65.0 or _rng(p,s,day).randf()<0.27

# A short live DM warm-up affects the next match only. Consecutive sessions
# accumulate, so splitting a two-hour grind cannot refresh the bonus.
static func dm_clock(p: Dictionary) -> int:
	return (int(p.get("day",1))-1)*1440+int(p.get("calendar",{}).get("minute",0))

static func record_dm_warmup(p: Dictionary,minutes: int,combat_minutes: int) -> void:
	record_dm_warmup_at(p,dm_clock(p),minutes,combat_minutes)

# NPC combat slices and player sessions use the identical absolute clock.
# The optional form is only the one just normalized by synchronous NPC
# practice. If its owner changed, retain the ordinary normalization path.
static func record_dm_warmup_at(p: Dictionary,end: int,minutes: int,combat_minutes: int,normalized_form: Variant = null) -> void:
	if minutes<=0: return
	var f: Dictionary = normalized_form if normalized_form is Dictionary and not normalized_form.is_empty() and is_same(p.get("condition"),normalized_form) else ensure(p)
	var previous: Dictionary=f.get("dm_warmup",{}) if f.get("dm_warmup",{}) is Dictionary else {}
	f["dm_warmup"]=RoundV4.warmup_record(previous,end,minutes,combat_minutes)

static func dm_warmup_bonus(p: Dictionary) -> float:
	return RoundV4.warmup_bonus(ensure(p),dm_clock(p))

static func clear_dm_warmup(p: Dictionary) -> void:
	ensure(p).erase("dm_warmup")
