extends RefCounted

const SharedQueue=preload("res://scripts/shared_faceit_queue.gd")
const SimBatch = preload("res://scripts/simulation_batches.gd")
const Special = preload("res://scripts/special_npc.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const TrainingPlan = preload("res://scripts/npc_training_plan.gd")
const Habits = preload("res://scripts/dm_habits.gd")
const DuelStats = preload("res://scripts/dm_duel_stats.gd")
const Progress = preload("res://scripts/dm_progress.gd")
const SessionReport = preload("res://scripts/dm_session_report.gd")
const SessionClock = preload("res://scripts/dm_session_clock.gd")
const Membership = preload("res://scripts/dm_membership.gd")
const RecordPodium = preload("res://scripts/dm_record_legends.gd")
const EMPTY_RECORD := {}
const CareerDM = preload("res://scripts/dm_career.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const World = preload("res://scripts/faceit_world.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Contracts = preload("res://scripts/career_contract_data.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const NPC_DM_LIMIT := 90
const Maps = preload("res://scripts/dm_view/maps/catalog.gd")
const Comparison = preload("res://scripts/dm_comparison.gd")
const MAPS := Maps.NAMES
const DMRoute = preload("res://scripts/dm_view/cadence.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const LiveMinute = preload("res://scripts/dm_view/minute.gd")

static var _live: LiveMinute

const CombatKernel = preload("res://scripts/dm_combat_kernel.gd")
const BackgroundCadence = preload("res://scripts/dm_background_cadence.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const CAPACITY := 20
const PUBLIC_CAPACITY := 18

# Individual preference, not a population quota. Professional schedules,
# ordinary seat competition and fatigue determine actual attendance.
const PRO_DAILY_DM_CHANCE := {"T1":12,"T2":16,"T3":20}
const DAILY_DM_CHANCE := {"GRINDER":91,"TALENT":92,"STUDENT":72,"CASUAL":60,"STREAMER":78,"VETERAN":46,"SEMI_PRO":86}
const DM_ARRIVAL_BASE := {"T1":35,"T2":40,"T3":44,"GRINDER":46,"TALENT":48,"STUDENT":30,"CASUAL":25,"STREAMER":37,"VETERAN":20,"SEMI_PRO":40}
const STEP := 3
const OPENING_REQUIRED := 15
const OPENING_MAX := 30
const OPENING_DAYS := 3
const DailyProfile = preload("res://scripts/mode_daily_stats.gd")
const WINDOW := 15

# Prices are integer cents; the existing career wallet stores whole dollars.
const PRICES := Membership.PRICES
const TIERS := ["FREE","PREMIUM","ELITE"]
const Mail = preload("res://scripts/player_mail.gd")
const Drops = preload("res://scripts/cybershoke_drops.gd")
const MatchPerf = preload("res://scripts/match_performance.gd")
const _EMPTY_ROWS := []
const _RANK_NO_CONTACTS := [0.0,0.0]
const _COMBAT_COUNTERS := ["k","d","hs"]
const _SAMPLE_COUNTERS := ["sample_k","sample_d","sample_hs","sample_minutes","sample_density","sample_opposition"]
const COMPARISON_WINDOWS := 24
const PLAYER_COMPARISON_WINDOWS := 96
const RECORD_SCOPE_CAP := 8000
const ScopeIndex = preload("res://scripts/dm_scope_index.gd")

# Contact tempo changes encounter frequency, not the underlying skill score.
const CAREER_TEMPO := {"AGGRESSIVE":1.30,"PRECISION_AWP":0.87,"COMPLETE":1.0,"RIFLE_PRECISION":1.04,"POSITIONAL":0.90,"TEAM_SUPPORT":0.93,"TACTICIAN":0.96}

# Effective encounter cadence includes repositioning and time between shots.
# AWP is dangerous in a duel but cannot maintain automatic-rifle throughput.
const AWP_CONTACT_TEMPO := 0.62
const WEAPON_TEMPO := {"AK-47":1.0,"M4A1-S":0.97,"M4A4":1.03,"AWP":AWP_CONTACT_TEMPO,"Desert Eagle":0.94,"USP-S":0.90,"Glock-18":0.94}

# In mixed-weapon FFA, pistols trade stopping power for targeted practice.
const WEAPON_POWER := {"AK-47":0.0,"M4A1-S":-0.8,"M4A4":-0.5,"AWP":1.5,"Desert Eagle":-4.0,"USP-S":-6.0,"Glock-18":-6.5}
const BASE_WEIGHTS := {"aim":0.30,"reaction":0.20,"crosshair":0.15,"spray":0.15,"movement":0.10,"positioning":0.10}

# Modifiers are deliberately modest; skills dominate any loadout advantage.
const WEAPON_WEIGHTS := {
	"AK-47":[1.10,1.0,1.05,1.15,0.90,0.95],
	"M4A1-S":[0.95,1.0,1.05,1.25,0.90,1.0],
	"M4A4":[0.95,1.0,0.95,1.35,1.0,0.95],
	"AWP":[1.05,1.65,1.10,0.15,0.80,1.50],
	"Desert Eagle":[1.40,1.05,1.40,0.25,0.95,1.05],
	"USP-S":[1.30,1.10,1.25,0.35,1.05,0.90],
	"Glock-18":[1.10,1.20,0.95,0.60,1.40,0.90]
}
const STYLE_WEIGHTS := {"BALANCED":[1,1,1,1,1,1],"TAP":[1.15,0.95,1.30,0.65,1.0,1.0],"SPRAY":[1.0,0.95,0.90,1.50,0.95,1.0],"FLICK":[1.20,1.40,0.85,0.80,0.95,0.90],"MOVEMENT":[0.95,1.05,1.0,0.85,1.55,1.0]}
const SKILL_KEYS := ["aim","reaction","crosshair","spray","movement","positioning"]
const WEAPONS := ["AK-47", "M4A1-S", "M4A4", "AWP", "Desert Eagle", "USP-S", "Glock-18"]
const STYLES := ["BALANCED", "TAP", "SPRAY", "FLICK", "MOVEMENT"]

# Defaults are templates only. Schema supplies a fresh writable collection
# for each missing or incompatible field, never an aliased constant.
const _STATE_TEMPLATE := {"servers": [], "bucket": -1, "roster_until": -1, "queue_server": -1, "ids": {}, "subscription": "FREE", "expires": 0, "session": {}, "last_session": {}, "records": {}, "history": [], "opponent_analysis": {}, "opponent_analysis_months": {}, "opponent_analysis_monthly_since": 0}
const _STATE_DICTIONARIES := ["ids","session","last_session","records","opponent_analysis","opponent_analysis_months"]

static func stamp(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+int(Calendar.state(c)["minute"])

static func empty_server() -> Dictionary:
	return {"rows": [], "last": -1}

static func _tier_at(s: Dictionary,at: int) -> String:
	return str(s["subscription"]) if int(s["expires"])>at else "FREE"

static func npc_status(c: Dictionary,p: Dictionary,at: int) -> String:
	if p.is_empty() or p.has("retired_day"): return "FREE"
	# Only a club can confer T1. Avoid classifying every free candidate
	# while the remaining seats require a pass.
	if not str(p.get("career_life",EMPTY_RECORD).get("club","")).is_empty() and Activity.category(p)=="T1": return "PRO"
	var f: Dictionary = c.get("skin_market",EMPTY_RECORD).get("npc",EMPTY_RECORD).get(str(p.get("id","")),EMPTY_RECORD)
	return "FREE" if f.is_empty() else Membership.paid(f,at)

static func price_label(plan: String) -> String:
	return "$%.2f"%(float(PRICES.get(plan,0))/100.0)

# Read-only lists are reused during admission/commit. The public helpers
# still hand callers their own writable list (including legacy fallback).
const _RIFLE_WEAPONS := ["AK-47","M4A1-S","M4A4"]
const _STYLES_NO_SPRAY := ["BALANCED","TAP","FLICK","MOVEMENT"]
const _TAP_FOCUS := ["aim","crosshair"]
const _SPRAY_FOCUS := ["spray","aim"]
const _FLICK_FOCUS := ["reaction","aim"]
const _MOVE_FOCUS := ["movement","crosshair"]
const _BALANCED_FOCUS := {"AK-47":["aim","spray","crosshair"],"M4A1-S":["aim","spray","crosshair"],"M4A4":["aim","spray","movement"],"AWP":["reaction","aim","crosshair"],"Desert Eagle":["aim","crosshair","reaction"],"USP-S":["aim","crosshair","movement"],"Glock-18":["reaction","movement","aim"]}

static func weapon_mode(weapon: String) -> String:
	return "AWP" if weapon=="AWP" else ("RIFLE" if weapon in _RIFLE_WEAPONS else "PISTOL")

static func styles(weapon: String) -> Array:
	return _styles_read(weapon).duplicate()

static func _styles_read(weapon: String) -> Array:
	return STYLES if weapon_mode(weapon)=="RIFLE" else _STYLES_NO_SPRAY

static func focus(weapon: String, style: String) -> Array:
	return _focus_read(weapon,style).duplicate()

static func _focus_read(weapon: String, style: String) -> Array:
	match style:
		"TAP": return _TAP_FOCUS
		"SPRAY": return _SPRAY_FOCUS if weapon_mode(weapon)=="RIFLE" else _TAP_FOCUS
		"FLICK": return _FLICK_FOCUS
		"MOVEMENT": return _MOVE_FOCUS
		_: return _BALANCED_FOCUS.get(weapon,_TAP_FOCUS)

static func skill_weights(weapon: String,style: String) -> Dictionary:
	var weapon_mod: Array = WEAPON_WEIGHTS.get(weapon,[1,1,1,1,1,1])
	var style_mod: Array = STYLE_WEIGHTS.get(style,STYLE_WEIGHTS["BALANCED"])
	var weights := {}
	var sum := 0.0
	for i in range(SKILL_KEYS.size()):
		var key: String = SKILL_KEYS[i]
		var value := float(BASE_WEIGHTS[key])*float(weapon_mod[i])*float(style_mod[i])
		weights[key] = value
		sum += value
	for key in weights:
		weights[key] = float(weights[key])/sum
	return weights

# These normalized weights depend only on immutable weapon/style constants.
# Build once at script initialization, before any worker can read them.
# Public skill_weights still returns a fresh, independently mutable dictionary.
static var _mechanics_weights: Dictionary = {}

# Preferred starts have an integer circular distance of at most 720 min.
# Build once on this engine/CPU, using exactly the original float expression.
static var _preferred_distance := PackedFloat64Array()

static func _static_init() -> void:
	_preferred_distance.resize(721)
	for minutes in range(_preferred_distance.size()):
		_preferred_distance[minutes]=_preferred_distance_factor(minutes)
	for weapon in WEAPONS:
		var by_style := {}
		for style in STYLES:
			var weights := skill_weights(weapon,style)
			weights.make_read_only()
			by_style[style]=weights
		by_style.make_read_only()
		_mechanics_weights[weapon]=by_style
	_mechanics_weights.make_read_only()

static func _effective_power(p: Dictionary,weapon: String,mechanics: float) -> float:
	return _power_from_form(weapon,mechanics,Form.ensure(p))

static func _power_from_form(weapon: String,mechanics: float,form: Dictionary) -> float:
	# No overall rating, ELO, role label or subscription multiplier.
	return clampf(mechanics+float(WEAPON_POWER.get(weapon,0.0))+Form.modifier(form),1.0,100.0)

# Compatibility for existing reference callers. No profile receives a
# specialist modifier; the combat and attendance paths never call this.
static func specialist_bonus(_p: Dictionary) -> float:
	return 0.0

# Conditional chance that a kill is a headshot, not the chance to win a duel.
# Each profile: base, precision slope, fatigue penalty, TAP, SPRAY, FLICK,
# MOVEMENT, lower/upper probability bounds. Keep K/D and progression separate.
const HS_PROFILES := {
	"AK-47":[0.16,0.0050,0.0010,0.10,-0.05,0.00,-0.025,0.08,0.88],
	"M4A1-S":[0.14,0.0048,0.0009,0.075,-0.025,0.00,-0.020,0.08,0.85],
	"M4A4":[0.12,0.0048,0.0010,0.075,-0.035,0.00,-0.025,0.08,0.85],
	"AWP":[0.055,0.0012,0.00035,0.012,0.0,0.005,-0.012,0.035,0.23],
	"Desert Eagle":[0.25,0.0055,0.0011,0.10,0.0,0.015,-0.055,0.10,0.90],
	"USP-S":[0.28,0.0052,0.0010,0.09,0.0,0.005,-0.035,0.10,0.90],
	"Glock-18":[0.19,0.0048,0.0009,0.065,0.0,0.00,-0.010,0.08,0.85]
}

static func headshot_rate(p: Dictionary,weapon: String,style: String) -> float:
	var a: Dictionary = Attributes.ensure(p)["attributes"]
	return _headshot_from_attributes(a,weapon,style,float(Form.ensure(p)["fatigue"]))

static func _headshot_from_attributes(a: Dictionary,weapon: String,style: String,fatigue: float) -> float:
	var precision := clampf(float(a["aim"])*0.45+float(a["crosshair"])*0.35+float(a["reaction"])*0.20,0.0,100.0)
	var profile: Array = HS_PROFILES.get(weapon,HS_PROFILES["AK-47"])
	var style_bonus := 0.0
	match style:
		"TAP": style_bonus = float(profile[3])
		"SPRAY": style_bonus = float(profile[4])
		"FLICK": style_bonus = float(profile[5])
		"MOVEMENT": style_bonus = float(profile[6])
	return clampf(float(profile[0])+precision*float(profile[1])+style_bonus-clampf(fatigue,0.0,100.0)*float(profile[2]),float(profile[7]),float(profile[8]))

static func consistency(p: Dictionary) -> float:
	return clampf(float(Attributes.ensure(p).get("consistency",60.0)),0.0,100.0)

static func variation(rng: RandomNumberGenerator,stability: float) -> float:
	return clampf(rng.randfn(0.0,lerpf(12.0,2.5,clampf(stability,0.0,100.0)/100.0)),-22.0,22.0)

# Thousands of independent choices can fall on a roster boundary. On
# the main thread reuse the allocation only. Each choice still starts from
# its original seed; no yielding or other calls between seeding and drawing.
# Pool jobs and world-generation threads retain private generators.
static var _main_choice_rng := RandomNumberGenerator.new()

# DM availability can poll the same named daily rolls for almost every
# roster window. Memoize only the RNG draw, never the intention, admission,
# training plan, role, category or any other mutable career observation.
# One day, four fixed salt/count pairs, bounded by the current world scale.
enum DailyDmChoice { INTENT, PRO_INTENT, SPECIAL_INTENT, PREFERRED_TIME }

const _DAILY_CHOICE_STEMS := ["dm-day","dm-pro-public-day-v2","dm-rare-special","dm-preferred-time"]
const _DAILY_CHOICE_COUNTS := [100,100,100,101]
const _DAILY_CHOICE_LIMIT := 4096

static var _daily_choice_day := 0
static var _daily_choice_memos: Array[Dictionary] = [{},{},{},{}]

# Fixed identity/configuration draws (distinct from the daily draws).
# Only the rolled values live here; the actual current role is never cached.
enum StableDmChoice { TIME_OFFSET, PRO_HABIT, EARLY, LATE, PRO_AFFINITY, ARRIVAL_AFFINITY, SESSION_HABIT }

const _STABLE_CHOICE_STEMS := ["dm-time-offset","dm-pro-habit","dm-early","dm-late","dm-pro-affinity-v2","dm-affinity-v3","dm-session-habit-v4"]
const _STABLE_CHOICE_COUNTS := [31,3,61,61,17,41,21]

static var _stable_choice_memos: Array[Dictionary] = [{},{},{},{},{},{},{}]

# Personality is pure identity/date/pro-kind data. Recheck the actual
# category every time someone may have trained, joined a club or switched
# roles; never store the mutable category along with this stable draw.
static var _habit_day := 0
static var _habit_memos: Array[Dictionary] = [{},{}]

static func _preferred_distance_factor(minutes: int) -> float:
	return 0.38+1.35*exp(-pow(float(minutes)/145.0,2.0))

# Extra validation for the *pretended arrival*, separately from proving
# no availability migration. Preserve the order of legacy reads when an
# unavailable person could still lack their saved daily rhythm/ledger.
const _ARRIVAL_GOAL_FIELDS := ["started","target","base","completed","last_progress","progress_day"]

# Only an idle calendar transaction may suspend a roster scan. Direct
# callers (including generation) always finish in the calling stack.
const ROSTER_SLICE_US := 7000
static var shared_dm_inputs:=OS.get_environment("NR_LEGACY_DM")!="1"

# A deterministic individual rhythm. Only actual combat advances warm-up;
# short reconnects retain exposure and breaks gradually cool it down.
const RHYTHM_WINDOW := 6
const RHYTHM_MAX := 180.0

# Optional runtime diagnostics for the private QA driver. Not a save field
# or an admission policy. Only the main coordinator owns and aggregates it;
# each worker writes its own tiny context, read only after the join.
static var _measure_dm_route := false
static var _dm_route_totals: Dictionary = {}

static func _dm_measure_on_coordinator() -> bool:
	return _measure_dm_route and OS.get_thread_caller_id()==OS.get_main_thread_id()

static func _record_time(label: String,started: int) -> void:
	if started>0:
		_dm_route_totals[label]=int(_dm_route_totals.get(label,0))+Time.get_ticks_usec()-started

static func _reset_sample(p: Dictionary) -> void:
	for key in _SAMPLE_COUNTERS:
		p[key] = 0

# Each compact row is day, archive code, weapon, population band, opponent
# strength band, kills, deaths, headshots. No fabricated legacy windows.
static func _observe_window(s: Dictionary,p: Dictionary,index: int,day: int) -> void:
	var id := str(p["id"])
	var samples: Dictionary = s["comparison_samples"]
	var history: Array = samples.get(id,[]) if samples.get(id,[]) is Array else []
	var occupancy := float(p["sample_density"])/WINDOW
	var enemy_power := float(p["sample_opposition"])/WINDOW
	var density := 0 if occupancy<10.0 else (1 if occupancy<15.0 else 2)
	var sample := [day,Maps.WINDOW_CODES[index],str(p["weapon"]),density,clampi(floori(enemy_power/15.0),0,6),int(p["sample_k"]),int(p["sample_d"]),int(p["sample_hs"])]
	history.append(sample)
	var limit := PLAYER_COMPARISON_WINDOWS if id=="you" else COMPARISON_WINDOWS
	while history.size()>limit:
		history.pop_front()
	samples[id] = history
	# A rolling window can change even when its array and length stay the same.
	var revision: Variant = s.get("comparison_revision",0)
	s["comparison_revision"] = (int(revision) if revision is int or revision is float else 0)+1
	# Bounded population history, with old retired identities pruned by age.
	if samples.size()>1700:
		var oldest := ""
		var old_day := day+1
		for key in samples:
			var data: Array = samples[key]
			if key!="you" and (data.is_empty() or int(data[-1][0])<old_day):
				oldest = str(key)
				old_day = 0 if data.is_empty() else int(data[-1][0])
		if not oldest.is_empty():
			samples.erase(oldest)
