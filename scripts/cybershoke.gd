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

static func state(c: Dictionary) -> Dictionary:
	var raw: Variant = c.get("cybershoke")
	var s: Dictionary = raw if raw is Dictionary else {}
	Schema.fill_template(s,_STATE_TEMPLATE)
	if not s["servers"] is Array or s["servers"].size()!=MAPS.size():
		s["servers"] = [empty_server(),empty_server(),empty_server()]
		s["bucket"] = -1
		s["ids"] = {}
	# Guard legacy and partially written saves before any state is consumed.
	for key in _STATE_DICTIONARIES:
		if not s[key] is Dictionary:
			s[key] = {}
	s["opponent_analysis_monthly_since"] = maxi(0,int(s.get("opponent_analysis_monthly_since",0)))
	if not s["history"] is Array:
		s["history"] = []
	# Old PREMIUM already included PRO access; retain that entitlement.
	if not bool(s.get("plans_v2",false)):
		s["subscription"] = {"LITE":"PREMIUM","PREMIUM":"ELITE"}.get(str(s["subscription"]),"FREE")
		s["plans_v2"] = true
	if not str(s["subscription"]) in TIERS:
		s["subscription"] = "FREE"
	s["credit_cents"] = clampi(int(s.get("credit_cents",0)),0,99)
	if not s.has("pro_alerts"):
		s["pro_alerts"] = true
	c["cybershoke"] = s
	_migrate_records(s)
	_migrate_combat_records(s)
	if not s.has("dust_rotation"):
		# A partially counted Ancient window must not become a Dust II PB.
		# Keep cumulative scores, completed records and ongoing visits intact.
		var old: Variant = s["servers"][2]
		if old is Dictionary and old.get("rows") is Array:
			for participant in old.rows:
				if participant is Dictionary and int(participant.get("sample_minutes",0)) > 0:
					_reset_sample(participant)
		s["dust_rotation"] = true
	CareerDM.migrate_rankings(s,int(c.get("day",1)))
	if not s.get("comparison_samples") is Dictionary:
		s["comparison_samples"] = {}
	if not s.get("npc_totals") is Dictionary:
		s["npc_totals"] = {}
	RecordPodium.ensure(s,false,WEAPONS)
	if s.get("arena_records") is Dictionary and not s["arena_records"].get("record_podium") is Dictionary:
		record_book(s,true,true)
	if not s.get("program") is Dictionary:
		s["program"] = {}
	return s

# Retain valid NPC rows and their scores. A reload ends the user's live
# connection exactly once; it never simulates offline time or credits XP again.
static func recover(c: Dictionary) -> void:
	var s := state(c)
	for i in range(MAPS.size()):
		if not s["servers"][i] is Dictionary or not s["servers"][i].get("rows") is Array:
			s["servers"][i] = empty_server()
	if not s["session"].is_empty():
		var active: Dictionary = s["session"]
		var index := int(active.get("server",-1))
		if index>=0 and index<MAPS.size() and (int(active.get("minutes",0))>0 or int(active.get("elapsed_ticks",0))>0):
			# Recover only completed training steps, never simulate offline time.
			for key in ["gain","encounters","weapon_stats"]:
				if not active.get(key) is Dictionary:
					active[key] = {}
			finish(c)
		else:
			DMRoute.stop(active)
			s["session"] = {}
	var now := stamp(c)
	CareerDM.sync_awards(c,s,floori(float(now)/1440.0)+1)
	var valid_bucket := floori(float(now)/WINDOW)
	var known := {}
	for p in c.get("faceit_players",[]):
		if p is Dictionary:
			known[str(p.get("id",""))] = p
	var used := {}
	for i in range(MAPS.size()):
		var server = s["servers"][i]
		if not server is Dictionary or not server.get("rows") is Array:
			s["servers"][i] = empty_server()
			continue
		var rows := []
		for old in server["rows"]:
			if not old is Dictionary:
				continue
			var id := str(old.get("id",""))
			if id=="you" or used.has(id) or not known.has(id) or rows.size()>=CAPACITY:
				continue
			var p: Dictionary = known[id]
			if p.get("retired",false) or p.has("retired_day") or c.get("npc_generations",{}).get("retired",{}).has(id):
				continue
			var weapon := str(old.get("weapon","AK-47"))
			if weapon not in WEAPONS:
				weapon = "AK-47"
			var style := str(old.get("style","BALANCED"))
			if style not in _styles_read(weapon):
				style = "BALANCED"
			var clean := row(p,weapon,style)
			if old.has("departure_bucket"):
				clean["departure_bucket"] = clampi(int(old["departure_bucket"]),valid_bucket,valid_bucket+6)
			if old.get("rhythm") is Dictionary:
				clean["rhythm"] = old["rhythm"].duplicate(true)
			if str(old.get("camp",""))==str(clean.get("club","")):
				clean["camp"]=str(old.get("camp",""))
			if str(old.get("training_focus","")) in ["OPENING","MECHANICS"]:
				clean["training_focus"]=str(old["training_focus"])
			if str(old.get("habit","")) in Habits.KINDS+["PRO_WARMUP"]:
				clean["habit"]=str(old["habit"])
			for key in ["death_streak","worst_streak"]:
				clean[key]=clampi(int(old.get(key,0)),0,10000)
			clean["record_extension"]=bool(old.get("record_extension",false))
			clean["record_pressure_until"]=clampi(int(old.get("record_pressure_until",0)),0,now+WINDOW)
			if old.has("joined_at"):
				clean["joined_at"] = clampi(int(old["joined_at"]),maxi(0,now-NPC_DM_LIMIT),now)
			for key in ["k","d","hs","sample_k","sample_d","sample_hs","sample_minutes"]:
				clean[key] = maxi(0,int(old.get(key,0)))
			clean["hs"] = mini(clean["hs"],clean["k"])
			clean["sample_hs"] = mini(clean["sample_hs"],clean["sample_k"])
			clean["sample_density"] = clampi(int(old.get("sample_density",0)),0,int(clean["sample_minutes"])*CAPACITY)
			clean["sample_opposition"] = clampf(float(old.get("sample_opposition",0.0)),0.0,float(clean["sample_minutes"])*100.0)
			# Reload ends a live arena. Never finish its partial sample in
			# background combat, even if the session itself was incomplete.
			if bool(old.get("sample_arena",false)):
				clean.erase("record_pressure_until")
				_reset_sample(clean)
			elif int(clean["sample_minutes"])>=WINDOW or int(s["bucket"])!=valid_bucket:
				_reset_sample(clean)
			rows.append(clean)
			used[id] = true
		server["rows"] = rows
		# No offline accrual, including legacy saves with a stale last timestamp.
		server["last"] = clampi(int(server.get("last",now)),maxi(0,now-WINDOW),now) if int(s["bucket"])==valid_bucket else now
	if int(s["bucket"])!=valid_bucket:
		s["bucket"] = -1
		s["roster_until"] = -1
	# UI wait loops are transient; cancellation cannot keep a phantom reservation.
	s["queue_server"] = -1
	_reindex(s)
	_prune_records(s,int(c.get("day",1)))
	if s.get("arena_records") is Dictionary:
		_prune_records(record_book(s,true),int(c.get("day",1)))

static func _tier_at(s: Dictionary,at: int) -> String:
	return str(s["subscription"]) if int(s["expires"])>at else "FREE"

static func tier(c: Dictionary) -> String:
	var s := state(c)
	return _tier_at(s,stamp(c))

# PRO is a verified status, not a paid tier or a skill bonus.
static func player_pro(c: Dictionary) -> bool:
	return Membership.player_pro(c,int(c.get("day",1)))

static func status(c: Dictionary) -> String:
	return "PRO" if player_pro(c) else tier(c)

static func npc_status(c: Dictionary,p: Dictionary,at: int) -> String:
	if p.is_empty() or p.has("retired_day"): return "FREE"
	# Only a club can confer T1. Avoid classifying every free candidate
	# while the remaining seats require a pass.
	if not str(p.get("career_life",EMPTY_RECORD).get("club","")).is_empty() and Activity.category(p)=="T1": return "PRO"
	var f: Dictionary = c.get("skin_market",EMPTY_RECORD).get("npc",EMPTY_RECORD).get(str(p.get("id","")),EMPTY_RECORD)
	return "FREE" if f.is_empty() else Membership.paid(f,at)

# Career standing and paid membership are independent CYBERSHOKE labels.
static func career_status(c: Dictionary,p: Dictionary,at: int) -> String:
	if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)):
		return "FREE AGENT"
	var id:=str(p.get("id",""))
	if id=="you" or p.has("pro_career"):
		var pro: Dictionary=c.get("pro_career",{}) if c.get("pro_career",{}) is Dictionary else {}
		var deal: Dictionary=pro.get("contract",{}) if pro.get("contract",{}) is Dictionary else {}
		var day:=int(c.get("day",1))
		if not deal.is_empty() and not str(deal.get("tag","")).is_empty() and day>=int(deal.get("start",1)) and day<int(deal.get("end",0)):
			var tier_name:=str(deal.get("tier","")).to_upper()
			if tier_name in ["T1","T2","T3"]:
				return tier_name+" PRO"
		var amateur: Dictionary=pro.get("amateur",{}) if pro.get("amateur",{}) is Dictionary else {}
		if not amateur.is_empty() and not bool(amateur.get("archived",false)):
			return "ACADEMY"
		return "FREE AGENT"
	var category:=Activity.category(p)
	if category in Activity.PRO_KINDS:
		return category+" PRO"
	if category=="SEMI_PRO" or not str(p.get("career_life",{}).get("mix","")).is_empty():
		return "ACADEMY"
	return "FREE AGENT"

static func subscription_status(c: Dictionary,p: Dictionary,at: int) -> String:
	if str(p.get("id",""))=="you" or p.has("pro_career"):
		return tier(c)
	var f: Dictionary=c.get("skin_market",{}).get("npc",{}).get(str(p.get("id","")),{})
	return Membership.paid(f,at)

static func display_status(c: Dictionary,p: Dictionary,at: int) -> String:
	var career:=career_status(c,p,at)
	var paid:=subscription_status(c,p,at)
	return career+((" · "+paid) if paid!="FREE" else "")

static func reserve_access(c: Dictionary) -> bool:
	return player_pro(c) or tier(c)!="FREE"

static func price_label(plan: String) -> String:
	return "$%.2f"%(float(PRICES.get(plan,0))/100.0)

static func wallet_cents(c: Dictionary) -> int:
	return int(Contracts.state(c)["balance"])*100+int(state(c)["credit_cents"])

static func purchase_cost(c: Dictionary,plan: String) -> int:
	var current := tier(c)
	if plan not in ["PREMIUM","ELITE"] or TIERS.find(plan)<TIERS.find(current):
		return -1
	if current=="PREMIUM" and plan=="ELITE":
		return maxi(1,ceili(float(int(PRICES[plan])-int(PRICES[current]))*float(int(state(c)["expires"])-stamp(c))/(30.0*1440.0)))
	return int(PRICES[plan])

static func buy(c: Dictionary, plan: String) -> bool:
	var s := state(c)
	var cost := purchase_cost(c,plan)
	if cost<0 or not s["session"].is_empty() or wallet_cents(c)<cost:
		return false
	var old := tier(c)
	var until := stamp(c)+30*1440
	if old==plan:
		until = int(s["expires"])+30*1440
	elif old=="PREMIUM" and plan=="ELITE":
		until = int(s["expires"])
	var remainder := wallet_cents(c)-cost
	# Keep sub-dollar change in the CYBERSHOKE wallet, so other whole-dollar
	# economy operations cannot silently round away cents.
	Contracts.state(c)["balance"] = floori(float(remainder)/100.0)
	s["credit_cents"] = posmod(remainder,100)
	s["subscription"] = plan
	s["expires"] = until
	return true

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

static func power(p: Dictionary, weapon: String, style: String) -> float:
	return _effective_power(p,weapon,mechanical_strength(p,weapon,style))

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

static func _personal_choice(p: Dictionary,salt: String,count: int) -> int:
	# Activity.personal_roll multiplies by a multiple of 3; modulo 3 was
	# always zero. Use a seeded RNG for independent three-way choices.
	var rng := _main_choice_rng if OS.get_thread_caller_id()==OS.get_main_thread_id() else RandomNumberGenerator.new()
	rng.seed = (str(p.get("id",""))+"/"+salt).hash()
	return rng.randi_range(0,maxi(0,count-1))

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

static func _stable_choice(p: Dictionary,kind: int) -> int:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return _personal_choice(p,_STABLE_CHOICE_STEMS[kind],_STABLE_CHOICE_COUNTS[kind])
	var bucket: Dictionary=_stable_choice_memos[kind]
	var id:=str(p.get("id",""))
	var cached:=int(bucket.get(id,-1))
	if cached>=0: return cached
	if bucket.size()>=_DAILY_CHOICE_LIMIT: bucket.clear()
	_main_choice_rng.seed=(id+"/"+str(_STABLE_CHOICE_STEMS[kind])).hash()
	var draw:=_main_choice_rng.randi_range(0,int(_STABLE_CHOICE_COUNTS[kind])-1)
	bucket[id]=draw
	return draw

static func _daily_choice(p: Dictionary,day: int,kind: int) -> int:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return _personal_choice(p,"%s/%d"%[_DAILY_CHOICE_STEMS[kind],day],_DAILY_CHOICE_COUNTS[kind])
	if _daily_choice_day!=day:
		_daily_choice_day=day
		for memo in _daily_choice_memos: memo.clear()
	var bucket: Dictionary=_daily_choice_memos[kind]
	var id:=str(p.get("id",""))
	var cached:=int(bucket.get(id,-1))
	if cached>=0: return cached
	if bucket.size()>=_DAILY_CHOICE_LIMIT: bucket.clear()
	_main_choice_rng.seed=(id+("/%s/%d"%[_DAILY_CHOICE_STEMS[kind],day])).hash()
	var draw:=_main_choice_rng.randi_range(0,int(_DAILY_CHOICE_COUNTS[kind])-1)
	bucket[id]=draw
	return draw

static func tempo(p: Dictionary,weapon: String) -> float:
	var data: Dictionary = p.get("development",{})
	var style := MatchPerf.playing_style(data,str(p.get("preferred_role","RIFLER")))
	return _tempo_from_style(style,weapon)

static func _tempo_from_style(style: String,weapon: String) -> float:
	var minimum := 0.48 if weapon=="AWP" else 0.70
	return clampf(float(CAREER_TEMPO.get(style,1.0))*float(WEAPON_TEMPO.get(weapon,1.0)),minimum,1.40)

static func _window_variation(id: String,stability: float,end: int,samples: Variant=null) -> float:
	# Memos are scoped to this exact seed window (live or idle).
	if samples!=null:
		var cached: Variant = samples.get(id)
		if cached!=null and float(cached[0])==stability: return float(cached[1])
	# Maintain a hot/cold spell for the full 15-minute window. Independent
	# noise every three minutes averaged away almost all consistency effects.
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/dm-form/%d"%[id,floori(float(maxi(0,end-1))/WINDOW)]).hash()
	var shock := variation(rng,stability)
	if samples!=null: samples[id] = [stability,shock]
	return shock

static func _weighted_index(prefix: Array[float],value: float) -> int:
	return clampi(prefix.bsearch(value,false),0,prefix.size()-1)

static func hit_chance(p: float, other: float, population: int = CAPACITY) -> float:
	# Clear encounters reward mechanics; messy encounters are less predictable
	# (spawn timing, existing damage, awkward angles, third-party fights).
	# Even 1v1 DM has uneven spawns. More opponents increase uncertainty.
	return CombatKernel.hit_chance(p,other,population)

# Personality is pure identity/date/pro-kind data. Recheck the actual
# category every time someone may have trained, joined a club or switched
# roles; never store the mutable category along with this stable draw.
static var _habit_day := 0
static var _habit_memos: Array[Dictionary] = [{},{}]

static func npc_habit(p: Dictionary,day: int) -> String:
	return _habit_for(p,day,Activity.category(p) in Activity.PRO_KINDS)

static func _habit_for(p: Dictionary,day: int,is_pro: bool) -> String:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return Habits.habit(p,day,is_pro)
	if _habit_day!=day:
		_habit_day=day
		for memo in _habit_memos: memo.clear()
	var bucket: Dictionary=_habit_memos[int(is_pro)]
	var id:=str(p.get("id",""))
	var cached: Variant=bucket.get(id)
	if cached is String: return cached
	if bucket.size()>=_DAILY_CHOICE_LIMIT: bucket.clear()
	var chosen:=Habits.habit(p,day,is_pro)
	bucket[id]=chosen
	return chosen

static func npc_weapon(p: Dictionary,day: int = -1,visit_start: int = -1) -> String:
	var training := TrainingPlan.current(p,day)
	if training.get("focus","")=="OPENING": return "AK-47"
	# Only actual, modern admissions rotate. Legacy callers keep their old pick.
	if day>=1 and visit_start>=0:
		return _npc_visit_weapon(p,day,visit_start,str(training.get("focus","")))
	if day>=1 and npc_habit(p,day)=="SNIPER" and Habits.roll(str(p["id"]),"sniper/%d"%day,100)<88: return "AWP"
	var data := Attributes.ensure(p)
	var a: Dictionary = data["attributes"]
	var seed_value := _personal_choice(p,"dm-weapon-v2",100)
	# Most players warm up with a rifle; mechanically strong flickers are
	# more likely to choose AWP, while pistol practice remains occasional.
	var awp_chance := clampi(roundi(18.0+(float(a["reaction"])-float(a["spray"]))*0.6),6,42)
	if seed_value<awp_chance:
		return "AWP"
	if seed_value<awp_chance+16:
		return str(WEAPONS[4+_personal_choice(p,"dm-pistol",3)])
	return str(WEAPONS[_personal_choice(p,"dm-rifle",3)])

# Read-only visit selection: a separate salted roll never advances combat or
# roster RNG. The admitted row stores the weapon; do not call this on refresh.
static func _npc_visit_weapon(p: Dictionary,day: int,visit_start: int,training_focus: String) -> String:
	var id := str(p["id"])
	var role := str(p.get("preferred_role","RIFLER"))
	var life: Variant = p.get("career_life")
	# Match LivingWorld's active contract-role rule: a stale duty on a free agent
	# cannot change their training preference.
	if life is Dictionary and not str(life.get("club","")).is_empty():
		var contracted := str(life.get("club_role",""))
		if contracted in Attributes.ROLES: role = contracted
	var awp_chance := 68
	if role!="AWP":
		var development: Variant = p.get("development")
		var stats: Variant = development.get("attributes") if development is Dictionary else null
		var bias := 0.0
		if stats is Dictionary:
			var reaction: Variant = stats.get("reaction")
			var spray: Variant = stats.get("spray")
			if (reaction is int or reaction is float) and (spray is int or spray is float) and is_finite(float(reaction)) and is_finite(float(spray)):
				bias = clampf(float(reaction),0.0,100.0)-clampf(float(spray),0.0,100.0)
		var habit_bonus := 6 if npc_habit(p,day)=="SNIPER" else 0
		awp_chance = clampi(roundi(14.0+0.45*bias)+habit_bonus,6,39)
	var pistol_chance := (10 if role=="AWP" else 16)+(5 if training_focus=="MECHANICS" else 0)
	var visit := "dm-weapon-visit-v3/%d"%visit_start
	var family := Habits.roll(id,visit+"/family",100)
	if family<awp_chance: return "AWP"
	var first := 4 if family<awp_chance+pistol_chance else 0
	# Each NPC has one soft favourite in each group (2:1:1), not a locked weapon.
	var favourite := Habits.roll(id,"dm-weapon-favourite-v3/%d"%first,3)
	var choice := Habits.roll(id,visit+"/choice",4)
	return str(WEAPONS[first+posmod(favourite+(0 if choice<2 else choice-1),3)])

static func npc_style(p: Dictionary, weapon: String,day: int = -1) -> String:
	var training := TrainingPlan.current(p,day)
	if training.get("focus","")=="OPENING" and "TAP" in _styles_read(weapon): return "TAP"
	if training.get("focus","")=="MECHANICS" or (day>=1 and npc_habit(p,day)=="PERFECTIONIST"):
		var weak: Dictionary = Attributes.ensure(p)["attributes"]
		var choice := "BALANCED"
		var least := 999.0
		for candidate in _styles_read(weapon):
			var value := Attributes.average(weak,_focus_read(weapon,str(candidate)))
			if value<least:
				least=value
				choice=str(candidate)
		return choice
	# A stable personal preference, biased toward the player's strongest skill.
	var a: Dictionary = Attributes.ensure(p)["attributes"]
	var options := _styles_read(weapon)
	var best := "BALANCED"
	var best_value := -1.0
	for candidate in options:
		var value := Attributes.average(a,_focus_read(weapon,str(candidate)))+float(posmod((str(p["id"])+"/dm/"+str(candidate)).hash(),15))-7.0
		if value>best_value:
			best_value = value
			best = str(candidate)
	return best

static func npc_minutes(p: Dictionary,day: int) -> int:
	var ledger: Variant=p.get("dm_practice")
	if not ledger is Dictionary: return 0
	return int(ledger.get("minutes",0)) if int(ledger.get("day",-1))==day else 0

# Same fatigue/strain per three-minute DM step for every physical player.
static func _dm_condition_load(form: Dictionary,minutes: int) -> void:
	var units := float(minutes)/float(STEP)
	form["fatigue"] = minf(100.0,float(form["fatigue"])+0.8*units)
	form["strain"] = minf(60.0,Form.strain(form)+0.08*units)

static func _npc_load(p: Dictionary,weapon: String,style: String,day: int,minutes: int,opponents: int,loads: PackedFloat64Array=PackedFloat64Array(),start: int=-1) -> Dictionary:
	if minutes<=0 or opponents<1:
		return {}
	var before := npc_minutes(p,day)
	var credit := mini(minutes,maxi(0,NPC_DM_LIMIT-before))
	if start>=0 and loads[start+2]!=before: start=-1
	p["dm_practice"] = {"day":day,"minutes":int(loads[start+3]) if start>=0 else mini(NPC_DM_LIMIT,before+minutes)}
	var form := Form.ensure(p)
	if start>=0 and (loads[start]!=form.fatigue or loads[start+1]!=form.strain): start=-1
	var data: Dictionary = Attributes.ensure(p) if credit>0 and opponents>=2 else {}
	var keys := _focus_read(weapon,style)
	var quality := clampf(float(opponents)/10.0,0.65,1.0)
	var remaining := minutes
	var practice_remaining := credit
	var history_due := false
	var ledger: Variant=Attributes.progress_state(data,day) if not data.is_empty() else null
	while remaining>0:
		var step := mini(STEP,remaining)
		if start>=0:
			form.fatigue=loads[start+4]
			form.strain=loads[start+5]
			start+=2
		else: _dm_condition_load(form,step)
		if practice_remaining>0 and not data.is_empty():
			var trained := mini(step,practice_remaining)
			if Attributes.practice_dm_credit_deferred(p,data,keys,quality,day,float(trained)/float(STEP),ledger):
				history_due=true
			practice_remaining-=trained
		remaining-=step
	# One same-day history row is overwritten by every successful step;
	# no yield or observer can see intermediate rows inside this window.
	if history_due: Attributes.record_history(p)
	if credit>0 and opponents>=2:
		TrainingPlan.practice(p,day,credit,true)
	return form

static func _row_profile(c: Dictionary,r: Dictionary) -> Dictionary:
	if str(r["id"])=="you":
		return c
	var slot := int(r.get("slot",-1))
	var players: Array = c.get("faceit_players",_EMPTY_ROWS)
	if slot>=0 and slot<players.size() and str(players[slot].get("id",""))==str(r["id"]):
		return players[slot]
	return World.profile(c,str(r["id"]))

static func _refresh_power(p: Dictionary,r: Dictionary,normalized_form: Variant = null,normalized_data: Variant=null) -> float:
	# All values belong to the same synchronous combat slice. Normalize once,
	# reuse the live attributes only until this function returns (never cache
	# across combat, practice, recovery or a career-day boundary).
	var weapon := str(r["weapon"])
	var style := str(r["style"])
	var data: Dictionary=normalized_data if normalized_data!=null and is_same(p.get("development"),normalized_data) else Attributes.ensure(p)
	var attrs: Dictionary = data["attributes"]
	var mechanics := _mechanics_from_attributes(attrs,weapon,style)
	var form: Dictionary = normalized_form if normalized_form is Dictionary and not normalized_form.is_empty() and is_same(p.get("condition"),normalized_form) else Form.ensure(p)
	var fatigue:=float(form["fatigue"])
	var playing_style := MatchPerf.playing_style(data,str(p.get("preferred_role","RIFLER")))
	r["power"] = _power_from_form(weapon,mechanics,form)
	r["mechanics"] = mechanics
	r["club"] = TrainingPlan.club(p) if str(r["id"])!="you" else ""
	r["hs_rate"] = _headshot_from_attributes(attrs,weapon,style,fatigue)
	r["consistency"] = clampf(float(data.get("consistency",60.0)),0.0,100.0)
	r["tempo"] = _tempo_from_style(playing_style,weapon)
	r["playing_style"] = playing_style
	r["specialist"] = false # Ignore the legacy marker on every refresh.
	r["elo"] = int(p.get("elo",r["elo"]))
	r["slot"] = int(p.get("population_slot",-1))
	if str(r["id"])!="you":
		r["pro"] = Activity.category(p) in Activity.PRO_KINDS
	return fatigue

static func mechanical_strength(p: Dictionary,weapon: String,style: String) -> float:
	return _mechanics_from_attributes(Attributes.ensure(p)["attributes"],weapon,style)

static func _mechanics_from_attributes(attrs: Dictionary,weapon: String,style: String) -> float:
	var by_style: Dictionary = _mechanics_weights.get(weapon,EMPTY_RECORD)
	var weights: Dictionary = by_style.get(style,EMPTY_RECORD)
	# Unknown legacy loadouts retain the original fallback normalization.
	if weights.is_empty(): weights=skill_weights(weapon,style)
	var total := 0.0
	for key in weights: total += float(attrs[key])*float(weights[key])
	return clampf(total,0.0,100.0)

static func row(p: Dictionary, weapon: String, style: String = "BALANCED") -> Dictionary:
	var mechanics := mechanical_strength(p,weapon,style)
	# Keep Attributes.ensure in its historical order, including for a
	# freshly restored profile. It never mutates this normalized Form.
	var form := Form.ensure(p)
	var strength := _power_from_form(weapon,mechanics,form)
	var data := Attributes.ensure(p)
	var attrs: Dictionary=data["attributes"]
	var hs_rate := _headshot_from_attributes(attrs,weapon,style,float(form["fatigue"]))
	return {"id": str(p["id"]), "slot": int(p.get("population_slot",-1)), "name": str(p.get("name",p["id"])), "elo": int(p.get("elo",650)), "pro": Activity.category(p) in Activity.PRO_KINDS, "weapon": weapon, "style": style, "power": strength, "mechanics":mechanics,"club":TrainingPlan.club(p) if str(p["id"])!="you" else "", "hs_rate": hs_rate,"consistency":clampf(float(data.get("consistency",60.0)),0.0,100.0),"tempo":tempo(p,weapon),"playing_style":MatchPerf.playing_style(data,str(p.get("preferred_role","RIFLER"))),"specialist":false,"k":0,"d":0,"hs":0,"sample_k":0,"sample_d":0,"sample_hs":0,"sample_minutes":0}

static func target_load(server: int, at: int) -> int:
	var hour := posmod(at,1440)/60.0
	# Activity forecast only, not a population quota. Actual occupancy is
	# produced by independent NPC arrivals, available seats and departures.
	var peak := exp(-pow((hour-19.0)/6.0,2.0))
	var noise := posmod(("dm/%d/%d"%[server,floori(float(at)/WINDOW)]).hash(),5)-2
	return clampi(roundi(9.0+peak*10.0)+noise,0,CAPACITY)

# Stable differences in interest, not ELO gates. Club training and real FACEIT
# rooms take precedence; a person can appear on only one DM server.
# Fictional, identity-specific habits. Official fixtures retain priority;
# the evening before a tournament can be used for a short warm-up.
static func pro_window(c: Dictionary,p: Dictionary,day: int) -> Vector2i:
	if camp_for(c,p,day): return Vector2i(19*60,21*60)
	var offset := _stable_choice(p,StableDmChoice.TIME_OFFSET)+Activity.life_roll(p,day,"pro-dm-jitter",61)-30
	var habit := _stable_choice(p,StableDmChoice.PRO_HABIT)
	if Activity.life_roll(p,day,"pro-dm-change")<14:
		habit = Activity.life_roll(p,day,"pro-dm-alternate",3)
	match habit:
		0: return Vector2i(8*60+offset,10*60+30+offset)
		1: return Vector2i(22*60+offset,60+offset)
		_: return Vector2i(17*60+offset,21*60+offset)

static func in_window(minute: int,window: Vector2i) -> bool:
	return (minute>=window.x or minute<window.y) if window.x>window.y else (minute>=window.x and minute<window.y)

# faceit_clear is only the immediately preceding negative check in the
# same synchronous admission scan. Retention/forecast callers recheck.
static func dm_available(c: Dictionary,p: Dictionary,day: int,minute: int,busy_index: Variant = null,faceit_clear: bool = false,fixtures: Activity.FixtureView = null,known_kind: String = "",presence: Variant=null) -> bool:
	var clear: bool=faceit_clear and presence!=null and presence.native_clear and presence.now==(day-1)*1440+minute and SharedQueue._simple_presence(p,str(p.id),day,minute,presence)
	if not clear:
		if Activity.cup_overlaps(p,day,minute,WINDOW): return false
		if not faceit_clear and Activity.faceit_busy(c,str(p.get("id","")),busy_index): return false
	if npc_minutes(p,day)>=NPC_DM_LIMIT or (not clear and Injuries.blocked(p,day)): return false
	if SimBatch.enabled and known_kind.is_empty(): known_kind=Activity.category(p)
	# The owner-level presence shortcut already handled the booking.
	# Share the two meal reads and the reservation scan only on its fallback.
	var intervals_clear:=false
	if not clear and Activity.LifeTime.native_dm_intervals_enabled and minute>=1080 and minute<1440-WINDOW and c.get("day")==day:
		var personal:=Activity.personal_gate(p,day,minute,true,known_kind)
		if personal==Activity.PersonalGate.BUSY: return false
		intervals_clear=personal==Activity.PersonalGate.INTERVALS_CLEAR
	elif Activity.personal_busy(p,day,minute,known_kind): return false
	if not clear and (Activity.aim_busy(p,day,minute) or not Activity.commitment(c,p,day,minute,false,false,fixtures,intervals_clear).is_empty()): return false
	# Keep work, personal days off, recovery and actual team obligations live.
	var status := Activity.routine_status(c,p,day,minute,false,true,false,true,fixtures,p["npc_activity"] if clear else null,clear,known_kind)
	if minute>=19*60 and minute<21*60 and status not in ["ONLINE"] and camp_for(c,p,day):
		return false
	if (Activity.category(p) if known_kind.is_empty() else known_kind) not in Activity.PRO_KINDS:
		if status in ["ONLINE","TRAINING"]:
			# DM is one kind of individual mechanical practice, not a second
			# simultaneous FACEIT match. Team practice and real duties still win.
			return true
		if status=="OFFLINE":
			# Some warm up before their usual queue, or play a little DM after
			# ranked hours. Routine_status already excluded work/school/sleep.
			var window := Activity.schedule(p,day)
			var before := posmod(window.x-minute,1440)
			var after := posmod(minute-window.y,1440)
			var early := 30+_stable_choice(p,StableDmChoice.EARLY)
			var late := 30+_stable_choice(p,StableDmChoice.LATE)
			return before<=early or after<=late
		return false
	# With commitment/personal checks already done, routine_status has
	# applied this exact fatigue threshold before its normal labels. REST
	# and retirement can return earlier: retain the original Form read
	# for both, and preserve the old low-fatigue REST decision.
	if (status=="RECOVERING" or status=="RETIRED") and Activity.available_fatigue(p,day,minute)>=60.0:
		return false
	if status in ["TEAM PRACTICE","TRAINING","ON BREAK","RETIRED","INJURED"]:
		return false
	return in_window(minute,pro_window(c,p,day))

# Stable differences between professional players who prefer public DM
# and those who primarily train privately or play matches.
static func pro_dm_chance(p: Dictionary,category: String) -> int:
	return int(PRO_DAILY_DM_CHANCE.get(category,16))+_stable_choice(p,StableDmChoice.PRO_AFFINITY)-8

# Personal daily training intentions; not a fill-to-target population rule.
# The same career/day/player always makes the same decisions.
static func camp_for(c: Dictionary,p: Dictionary,day: int) -> bool:
	var tag := TrainingPlan.club(p)
	if tag.is_empty() or Activity.category(p) not in Activity.PRO_KINDS or Special.is_identity(str(p.get("id",""))) or not TrainingPlan.camp_member(p,day):
		return false
	var club: Dictionary = c.get("club_market",{}).get("clubs",{}).get(tag,{})
	for deal in club.get("roster",[]):
		if str(deal.get("id",""))==str(p["id"]): return true
	return false

static func camp_target(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	if minute<19*60 or minute>=20*60 or not camp_for(c,p,day): return -1
	return TrainingPlan.camp_map(TrainingPlan.club(p),day)

static func daily_dm_intent(p: Dictionary,day: int,category: String,draws: int=-1) -> bool:
	if Activity.Athlete.is_athlete(p):
		return Activity.Athlete.window(p,day)!=Vector2i.ZERO and Activity.Athlete.roll(p,day,"dm")<(48 if str(p["id"])=="npc_900153" else 18)
	if Special.is_identity(str(p.get("id",""))):
		return _daily_choice(p,day,DailyDmChoice.SPECIAL_INTENT)<Special.DM_DAY_CHANCE
	var weekend: bool=Activity.weekend(day)
	if category in Activity.PRO_KINDS:
		var pro_draw:=((draws>>7)&127) if draws>=0 else _daily_choice(p,day,DailyDmChoice.PRO_INTENT)
		var upper:=60 if weekend else 40
		# These are the existing final clamp bounds: no possible motivation,
		# weekend boost or personal affinity can change these two decisions.
		if pro_draw<2 or pro_draw>=upper: return pro_draw<2
		return pro_draw<clampi(roundi(float(pro_dm_chance(p,category))*TrainingPlan.motivation(p,day)*Activity.weekend_interest(p,day)),2,upper)
	var draw:=(draws&127) if draws>=0 else _daily_choice(p,day,DailyDmChoice.INTENT)
	if draw<5 or draw>=98: return draw<5
	var chance := int(DAILY_DM_CHANCE.get(category,60))
	if weekend:
		chance = mini(98,roundi(float(chance)*Activity.weekend_interest(p,day)))
	return draw<clampi(roundi(float(chance)*TrainingPlan.motivation(p,day)),5,98)

static func _preferred_distance_factor(minutes: int) -> float:
	return 0.38+1.35*exp(-pow(float(minutes)/145.0,2.0))

static func _arrival_time_factor(minute: int) -> float:
	var hour := float(minute)/60.0
	var evening := exp(-pow((hour-19.5)/5.0,2.0))
	var daytime := exp(-pow((hour-13.0)/6.0,2.0))
	return 0.52+0.54*daytime+0.68*evening

static func wants(c: Dictionary, p: Dictionary, day: int, minute: int, bucket: int,busy_index: Variant = null, profile: Dictionary = {}, camp_hint: int = -2, time_factor: float = -1.0, pending_sleep: Variant = null,faceit_clear: bool = false,try_prefilter: bool = false,fixtures: Activity.FixtureView = null,draws: int=-1,presence: Variant=null,arrival_packet: Variant=null,admission: int=-1) -> bool:
	if bucket<int(p.get("dm_rest_until",-1)) or NPC_DM_LIMIT-npc_minutes(p,day)<15:
		return false
	var profile_enabled := not profile.is_empty()
	# Roster retention/departure and occupancy stay in sync(). Only new
	# arrivals can bypass the identity-seeded interest/availability scan,
	# and only when their actual sleep reservation already blocks DM.
	if not profile_enabled and Activity.sleep_blocks_arrival(c,p,day,minute,pending_sleep): return false
	var category := Activity.category(p)
	var camp := (camp_target(c,p,day,minute) if camp_hint==-2 else camp_hint)>=0
	# Most NPCs do not intend to warm up in this 15-minute window. Check that
	# deterministic intent before the more expensive availability/routine scan.
	if not camp and admission!=2:
		if profile_enabled:
			profile["intent_checks"] = int(profile.get("intent_checks",0))+1
		if not daily_dm_intent(p,day,category,draws):
			return false
	# Both DM lotteries have a hard upper bound. Only skip the normal
	# presence path if it cannot migrate any legacy activity data.
	if arrival_packet!=null and draws>=0 and not camp:
		var regular:=(draws>>27)&127
		var reduced:=draws>>34
		if (regular>=90 or reduced>=9000) and _can_quote_arrival_before_presence(c,p,day):
			if (reduced>=9000 if Activity.casual_age_factor(p,"DM")<1.0 else regular>=90):
				if _dm_measure_on_coordinator():
					_dm_route_totals["interest_capped"]=int(_dm_route_totals.get("interest_capped",0))+1
				return false
	var prequalified:=false
	# A voluntary bad draw cannot become an arrival. Ordinary queries and
	# legacy/mutable probes keep the reference order; a forced Camp seat
	# never takes this shortcut. Even a good draw still checks real duties.
	if try_prefilter and not profile_enabled and not camp:
		var measure:=_dm_measure_on_coordinator()
		if _can_quote_arrival_before_presence(c,p,day):
			prequalified=_arrival_wins(p,day,minute,bucket,category,time_factor,draws)
			if not prequalified:
				if measure: _dm_route_totals["roster_prefilter_rejected"]=int(_dm_route_totals.get("roster_prefilter_rejected",0))+1
				return false
			if measure: _dm_route_totals["roster_prefilter_qualified"]=int(_dm_route_totals.get("roster_prefilter_qualified",0))+1
		elif measure:
			_dm_route_totals["roster_prefilter_legacy"]=int(_dm_route_totals.get("roster_prefilter_legacy",0))+1
	if profile_enabled:
		profile["availability_checks"] = int(profile.get("availability_checks",0))+1
	if admission==0: return false
	if admission<0 and not dm_available(c,p,day,minute,busy_index,faceit_clear,fixtures,category if SimBatch.enabled else "",presence):
		return false
	if camp and Activity.routine_status(c,p,day,minute,false,false,false,false,fixtures) in ["ONLINE"]:
		return true
	if camp:
		if profile_enabled:
			profile["intent_checks"] = int(profile.get("intent_checks",0))+1
		if not daily_dm_intent(p,day,category,draws):
			return false
	return prequalified or _arrival_wins(p,day,minute,bucket,category,time_factor,draws,arrival_packet)

# Extra validation for the *pretended arrival*, separately from proving
# no availability migration. Preserve the order of legacy reads when an
# unavailable person could still lack their saved daily rhythm/ledger.
const _ARRIVAL_GOAL_FIELDS := ["started","target","base","completed","last_progress","progress_day"]

static func _quote_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _can_quote_arrival_before_presence(c: Dictionary,p: Dictionary,day: int) -> bool:
	var rhythm: Variant=p.get("life_rhythm_v2")
	if not rhythm is Dictionary or rhythm.get("day")!=day or not rhythm.get("factors") is Dictionary:
		return false
	if not _quote_number(rhythm["factors"].get("DM",1.0)):
		return false
	var id: Variant=p.get("id")
	if not id is String or id=="you" or id.is_empty() or id.begins_with("npc_alt_") or Special.is_identity(id) or Activity.Athlete.is_athlete(p):
		return false
	var phase: Variant=p.get("life_phase_v1",EMPTY_RECORD)
	if not phase is Dictionary or not _quote_number(phase.get("day",0)):
		return false
	var development: Variant=p.get("development")
	if not development is Dictionary or not _quote_number(development.get("age",23)):
		return false
	if not Activity.presence_probe_idempotent(c,p,day):
		return false
	var own_activity: Dictionary=p["npc_activity"]
	if not _quote_number(own_activity["days"].get(str(day),0)) or not _quote_number(own_activity["until"]):
		return false
	var identity: Variant=p.get("link_identity")
	var goal: Variant=identity.get("profile_ambition") if identity is Dictionary else null
	if goal is Dictionary and goal.get("version")==1:
		for field: String in _ARRIVAL_GOAL_FIELDS:
			if not _quote_number(goal.get(field,0)): return false
	return true

static func _arrival_wins(p: Dictionary,day: int,minute: int,bucket: int,category: String,time_factor: float,draws: int=-1,packet: Variant=null) -> bool:
	var baseline := int(DM_ARRIVAL_BASE.get(category,28))
	var affinity := (((draws>>21)&63) if draws>=0 else _stable_choice(p,StableDmChoice.ARRIVAL_AFFINITY))-20
	# The evening preference raises actual willingness to start; night owls
	# can still train during their own waking hours. No hard occupancy floor.
	var hour := float(minute)/60.0
	var factor := _arrival_time_factor(minute) if time_factor<0.0 else time_factor
	if draws>=0:
		var pro:=category in Activity.PRO_KINDS
		var hours:=Vector2i(-1,-1) if pro else Activity.schedule(p,day)
		var args:=PackedFloat64Array([draws,minute,baseline,factor,hours.x,posmod(hours.y-hours.x,1440),
			int(Activity.chronotype(p)=="NIGHT"),npc_minutes(p,day),Activity.daily_mode_interest(p,day,"DM"),
			TrainingPlan.motivation(p,day),Habits.interest(_habit_for(p,day,pro)),Activity.weekend_interest(p,day),
			int(Activity.count(p,day)>0),int(Activity.casual_age_factor(p,"DM")<1.0),NPC_DM_LIMIT])
		if packet!=null:
			packet.append_array(args)
			return true # Pending, never a permission to enter the server.
		var answer:=SimBatch.run([args,_preferred_distance],[SimBatch.INTEREST])
		if answer.size()==1: return answer[0]==1
	var chance := float(baseline+affinity)*factor
	if category not in Activity.PRO_KINDS:
		# Distribute actual first sessions across waking hours instead of
		# exhausting everybody's budget at the beginning of their FACEIT window.
		var window := Activity.schedule(p,day)
		var duration := posmod(window.y-window.x,1440)
		var preferred := posmod(window.x+roundi(float(duration)*(0.16+0.80*float(((draws>>14)&127) if draws>=0 else _daily_choice(p,day,DailyDmChoice.PREFERRED_TIME))/100.0)),1440)
		var distance := absi(posmod(minute-preferred+720,1440)-720)
		chance *= _preferred_distance[distance]
	if Activity.chronotype(p)=="NIGHT" and (hour>=23.0 or hour<6.0):
		chance *= 1.30
	# Players who have already done a meaningful warm-up are less likely
	# to begin a second one. The daily 90-minute safety limit is unchanged.
	chance *= lerpf(1.0,0.43,float(npc_minutes(p,day))/NPC_DM_LIMIT)
	# Availability may update activity/Form schema, but not category or club.
	chance *= Activity.daily_mode_interest(p,day,"DM")*TrainingPlan.motivation(p,day)*Habits.interest(_habit_for(p,day,category in Activity.PRO_KINDS))*Activity.weekend_interest(p,day)
	if Activity.count(p,day)>0:
		chance *= 1.12
	if Activity.casual_age_factor(p,"DM")<1.0:
		return ((draws>>34) if draws>=0 else _personal_choice(p,"dm-arrival/%d"%bucket,10000))<clampi(roundi(chance*100.0),0,9000)
	return (((draws>>27)&127) if draws>=0 else _personal_choice(p,"dm-arrival/%d"%bucket,100))<clampi(roundi(chance),2,90)

# A modern explicit paid drill does not need the discarded automatic
# weapon selection. Legacy stamps still let the old fallback normalize
# attributes as before, and weapon/style keys are resolved independently.
static func _admission_weapon(p: Dictionary,day: int,at: int,drill: Dictionary) -> String:
	if day>=1 and at>=0 and drill.has("weapon"): return str(drill["weapon"])
	return str(drill.get("weapon",npc_weapon(p,day,at)))

static func _admission_style(p: Dictionary,weapon: String,day: int,drill: Dictionary) -> String:
	if not drill.has("style"): return npc_style(p,weapon,day)
	# Dictionary.get's old eager npc_style() had a real migration side
	# effect, except when an opening plan selected TAP before looking up
	# mechanics. Preserve exactly that normalization; only omit the
	# automatic scoring of options discarded by this explicit drill.
	if TrainingPlan.current(p,day).get("focus","")!="OPENING" or not "TAP" in _styles_read(weapon):
		Attributes.ensure(p)
	return str(drill["style"])

static func npc_pass(c: Dictionary,p: Dictionary,at: int) -> bool:
	return npc_status(c,p,at)!="FREE"

# Different people have different warm-up habits, with per-session variation.
# Most train for a substantial block; a small minority do a short warm-up.
static func session_duration(p: Dictionary,at: int) -> int:
	var bucket := floori(float(at)/WINDOW)
	var salt := "dm-session-v4/%d"%bucket
	var habit := _stable_choice(p,StableDmChoice.SESSION_HABIT)-10
	var roll := _personal_choice(p,salt,101)
	var day := floori(float(at)/1440.0)+1
	var personality := npc_habit(p,day)
	if personality=="HARDWORKER": return 60+Habits.roll(str(p["id"]),salt+"/hardwork",31)
	if personality=="PRO_WARMUP": return 15+Habits.roll(str(p["id"]),salt+"/warmup",16)
	if roll<6:
		return 15+_personal_choice(p,salt+"/quick",10)
	var kind := Activity.category(p)
	var base := int({"CASUAL":32,"STUDENT":36,"VETERAN":30,"STREAMER":42,"T1":38,"T2":44,"T3":47,"SEMI_PRO":46,"GRINDER":55,"TALENT":57}.get(kind,40))
	return clampi(base+habit+_personal_choice(p,salt+"/length",31),30,90)

# Return an absolute departure boundary, measured from the actual entry time
# rather than from the start of the current 15-minute roster bucket. Do not
# admit someone whose remaining daily budget / timetable permits only a few
# minutes. Inspect future boundaries before joining, not on every UI refresh.
static func _departure_bucket(c: Dictionary,p: Dictionary,at: int,busy_index: Variant = null,fixtures: Activity.FixtureView = null,faceit_clear: bool=false) -> int:
	var day := floori(float(at)/1440.0)+1
	var minute := posmod(at,1440)
	var desired := session_duration(p,at)
	var minimum := 15 if desired<30 else 25
	var remaining := NPC_DM_LIMIT-npc_minutes(p,day)
	var fatigue_room := floori(maxf(0.0,60.0-Activity.available_fatigue(p,day,minute))/0.16)
	var budget := mini(remaining,fatigue_room)
	var end_bucket := mini(ceili(float(at+desired)/WINDOW),floori(float(at+budget)/WINDOW))
	if end_bucket*WINDOW-at<minimum:
		return -1
	var first := floori(float(at)/WINDOW)+1
	for boundary in range(first,end_bucket):
		var next_at := boundary*WINDOW
		var next_day:=floori(float(next_at)/1440.0)+1
		# The original forecast reused this same current FACEIT snapshot
		# even for another day. Borrow only that negative owner lookup,
		# never a booking, minute eligibility or future fatigue decision.
		if not dm_available(c,p,next_day,posmod(next_at,1440),busy_index,faceit_clear,fixtures if next_day==day else null):
			end_bucket=boundary
			break
	return end_bucket if end_bucket*WINDOW-at>=minimum else -1

static func _rest_after_dm(p: Dictionary,bucket: int,at: int,joined_at: int=Activity.LifeTime.NONE) -> void:
	if p.is_empty(): return
	# All departures, including a real-life interruption, have a cooldown.
	# Stable individual breaks of 30–60 game minutes (from bucket start).
	p["dm_rest_until"]=maxi(int(p.get("dm_rest_until",-1)),bucket+2+_personal_choice(p,"dm-rest-v4/%d"%bucket,3))
	p["dm_last_end"]=at
	Activity.LifeTime.record_elapsed(p,joined_at,at,"DEATHMATCH")
	Activity.mark_activity_end(p,at)

# Only an idle calendar transaction may suspend a roster scan. Direct
# callers (including generation) always finish in the calling stack.
const ROSTER_SLICE_US := 7000

static func sync(c: Dictionary, at: int, excluded: Array = [],use_busy_index: bool = true,dispatch: Variant = null) -> void:
	_sync_roster(c,at,excluded,use_busy_index,dispatch,null)

static func _roster_checkpoint(tree: SceneTree,started: int) -> int:
	var elapsed:=Time.get_ticks_usec()-started
	if _dm_measure_on_coordinator():
		_dm_route_totals["roster_slice_peak_us"]=maxi(elapsed,int(_dm_route_totals.get("roster_slice_peak_us",0)))
		_dm_route_totals["roster_yields"]=int(_dm_route_totals.get("roster_yields",0))+1
	await tree.process_frame
	return Time.get_ticks_usec()

static func _admit_row(c: Dictionary,p: Dictionary,at: int,day: int,minute: int,busy_index: Variant,fixtures: Activity.FixtureView,indexed_busy: bool,rows: Array,used: Dictionary,camp: bool) -> void:
	var departure := _departure_bucket(c,p,at,busy_index,fixtures,indexed_busy)
	if departure<0: return
	var drill := CareerDM.npc_drill(c,p,at)
	var w := _admission_weapon(p,day,at,drill)
	var selected_style := _admission_style(p,w,day,drill)
	if not selected_style in _styles_read(w): selected_style="BALANCED"
	Activity.recover_break(p,day,minute)
	var entry := row(p,w,selected_style)
	entry["joined_at"] = at
	entry["departure_bucket"] = departure
	entry["training_focus"] = str(TrainingPlan.current(p,day).get("focus",""))
	entry["habit"] = npc_habit(p,day)
	if camp: entry["camp"]=TrainingPlan.club(p)
	rows.append(entry)
	used[str(p["id"])] = true

# All pending profiles have passed availability. Never look beyond the
# remaining seats or across a reserve threshold, yield, camp or duplicate
# owner. Commit in route order, with the original per-person fallback.
static func _flush_interest(c: Dictionary,pending: Array,packet: PackedFloat64Array,at: int,day: int,minute: int,bucket: int,factor: float,busy: Dictionary,fixtures: Activity.FixtureView,rows: Array,used: Dictionary) -> void:
	var result:=SimBatch.run([packet,_preferred_distance],[SimBatch.DM_INTEREST])
	var valid:=result.size()==pending.size()
	if valid and _dm_measure_on_coordinator():
		_dm_route_totals["interest_batches"]=int(_dm_route_totals.get("interest_batches",0))+1
		_dm_route_totals["interest_rows"]=int(_dm_route_totals.get("interest_rows",0))+pending.size()
	for i in pending.size():
		var person: Dictionary=pending[i]
		if valid and result[i] in [0.0,1.0]:
			if result[i]==0.0: continue
		elif not _arrival_wins(person,day,minute,bucket,Activity.category(person),factor,int(packet[i*15])):
			continue
		if not Moderation.banned(c,str(person["id"]),day):
			_admit_row(c,person,at,day,minute,busy,fixtures,true,rows,used,false)
	packet.clear()
	pending.clear()

# camp_for requires a roster deal with the same ID. Inspect only clubs
# scheduled today, then reconstruct exact physical slot order.
static func _camp_slots(c: Dictionary,day: int,dispatch: Variant) -> Array:
	var slots: Dictionary={}
	for tag in c.get("club_market",{}).get("clubs",{}):
		if not TrainingPlan.camp_day(str(tag),day): continue
		var club: Dictionary=c["club_market"]["clubs"][tag]
		for deal in club.get("roster",[]):
			var slot:=int(dispatch.slot_of.get(str(deal.get("id","")),-1))
			if slot>=0: slots[slot]=true
	var ordered:=slots.keys()
	ordered.sort()
	return ordered

static func _camp_routes(base: Array,camps: Dictionary,slots: Dictionary) -> Array:
	if camps.is_empty(): return base
	var routes:=base.duplicate(true)
	for id in camps:
		var old:=posmod((str(id)+"/dm-server").hash(),3)
		var dest:=int(camps[id])
		if dest==old: continue
		var slot: int=slots[id]
		routes[old].erase(slot)
		routes[dest].insert(routes[dest].bsearch(slot),slot)
	return routes

static func _sync_roster(c: Dictionary,at: int,excluded: Array,use_busy_index: bool,dispatch: Variant,tree: SceneTree,settled: Dictionary=EMPTY_RECORD) -> void:
	var slice_start:=Time.get_ticks_usec() if tree!=null else 0
	var s := state(c)
	var bucket := floori(float(at)/WINDOW)
	# A cooperative calendar step can publish the next roster before it
	# publishes the public clock. Never let an old view rewind that roster
	# or its last settled score. Restored careers reset their own bucket.
	if bucket<int(s["bucket"]): return
	var day := floori(float(at)/1440.0)+1
	CareerDM.sync_awards(c,s,day)
	var minute := posmod(at,1440)
	var shared: Variant=dispatch.room_members(c) if dispatch is Object and dispatch.has_method("room_members") else null
	var live_owners: Dictionary=shared if shared!=null else Rules.live_owners(c)
	# No aliasing write on the common empty-exclusions path. Every boundary
	# still re-reads current owners before touching or publishing a roster.
	# Build the busy index before extending this fresh local owner set. An
	# exclusion is not necessarily a FACEIT reservation.
	var same_bucket := int(s["bucket"]) == bucket
	var busy_index: Variant = Activity.faceit_busy_index(c,live_owners) if use_busy_index and not same_bucket else null
	var forbidden := live_owners
	for id in excluded:
		forbidden[str(id)] = true
	var active: Dictionary = s["session"]
	if same_bucket:
		if forbidden.is_empty():
			_reindex(s)
			_notify_pro(c,s,at)
			return
		# Party membership or another activity may change without advancing time.
		var server_id := int(active.get("server",-1))
		var changed := false
		for index in range(MAPS.size()):
			var server: Dictionary = s["servers"][index]
			var rows: Array = server["rows"]
			var sealed := false
			for i in range(rows.size()-1,-1,-1):
				if forbidden.has(str(rows[i]["id"])) and rows[i]["id"]!="you":
					if not sealed:
						if index!=server_id:
							_seal_background(c,s,index,at)
						elif _live and _live.matches(active):
							# A receipt belongs to the exact old rows. Do not
							# remove a member if this batch cannot be sealed.
							if not bool(_live.flush_pending.call(c)): break
							_live.invalidate()
						sealed = true
					_rest_after_dm(World.profile(c,str(rows[i]["id"])),bucket,at,int(rows[i].get("joined_at",Activity.LifeTime.NONE)))
					rows.remove_at(i)
					if server_id>=0 and server_id<s["servers"].size() and is_same(server,s["servers"][server_id]):
						changed = true
		if changed:
			DMRoute.roster(active,s["servers"][server_id]["rows"])
		_reindex(s)
		_notify_pro(c,s,at)
		return
	# Keep all three old rosters readable until the new membership and
	# ID index can be published together. A live session never yields here.
	if not active.is_empty(): tree=null
	var staged: Array[Array]=[]
	var players: Array = c.get("faceit_players",[])
	# Only default destinations are stable over multiple windows. Camp
	# choices and every admission decision must still read the live world.
	var camp_hour := minute>=19*60 and minute<20*60
	var indexed: bool = dispatch!=null and (not camp_hour or dispatch.idle_dm) and dispatch.prepare(c)
	# All existing visits get a retention check on their own server.
	# In particular, a 19:00 camp cannot pull an occupant from a later
	# server before that server has considered their normal departure.
	var already_here := {}
	for server in s["servers"]:
		for old in server["rows"]: already_here[str(old.get("id",""))]=true
	# Legacy duplicate IDs retain the original last-match lookup rule.
	# The fallback uses this table both for membership and for the last
	# matching profile. Replacing a value never changes key membership.
	var by_id: Dictionary = dispatch.by_id if indexed else already_here
	var used := forbidden.duplicate()
	var indexed_busy: bool=busy_index is Dictionary
	var try_prefilter: bool=indexed and indexed_busy and OS.get_thread_caller_id()==OS.get_main_thread_id() and OS.get_environment("NR_ENABLE_DM_INTENT_PREFILTER")=="1"
	# The calendar checkpoint owns the same-day schedules during this fill.
	# Personal commitments, queue owners and changing session flags stay live.
	var fixtures:=Activity.fixture_view(minute)
	var camp_candidates := [[],[],[]]
	var camp_maps := {}
	# Camp membership is stable during this calendar transaction. Cache only
	# this window's positive decisions; non-camp hours need no roster scan.
	if camp_hour:
		var candidates:=_camp_slots(c,day,dispatch) if indexed else range(players.size())
		for slot in candidates:
			var p: Dictionary=players[slot]
			if tree!=null and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
				slice_start=await _roster_checkpoint(tree,slice_start)
			var target := camp_target(c,p,day,minute)
			if target>=0:
				camp_candidates[target].append(p)
				camp_maps[str(p["id"])]=target
	var rng := RandomNumberGenerator.new()
	rng.seed = ("dm-roster/%d"%bucket).hash()
	# Calendar advances world services before publishing its new clock.
	# Use the timestamp of this fill, not the previous window's membership.
	var own_reserve: bool = Membership.player_pro(c,day) or _tier_at(s,at)!="FREE"
	var time_factor := _arrival_time_factor(minute)
	var pending_sleep: Variant=Activity.sleep_guard(c,day)
	# Build the ascending projection once per physical roster on MAX. Leave
	# temporarily forbidden slots in that projection: used.has below filters
	# them before any admission checks or draws, using this window's owners.
	var routes: Array = dispatch.dm_routes if indexed else []
	var population := players.size()
	if routes.is_empty():
		routes=[[],[],[]]
		var next_slot:=0
		var route_overrides: Dictionary={} if indexed else camp_maps
		var use_batch:=SimBatch.enabled and population>=32
		var skip: Dictionary={} if indexed else forbidden
		var current: Dictionary={} if indexed else by_id
		while next_slot<population:
			if tree!=null and next_slot%32==0 and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
				slice_start=await _roster_checkpoint(tree,slice_start)
			if use_batch:
				var stop:=mini(population,next_slot+256)
				if SimBatch.route_span(players,route_overrides,skip,current,routes,next_slot,stop):
					next_slot=stop
					continue
				use_batch=false
			var slot:=next_slot
			next_slot+=1
			var p: Dictionary = players[slot]
			var id := str(p["id"])
			if not indexed:
				if by_id.has(id): by_id[id]=p
				if forbidden.has(id): continue
			var destination := int(route_overrides.get(id,-1))
			if destination<0: destination=posmod((id+"/dm-server").hash(),3)
			routes[destination].append(slot)
		if indexed: dispatch.dm_routes=routes
	if indexed and camp_hour: routes=_camp_routes(routes,camp_maps,dispatch.slot_of)
	var scheduled:=PackedFloat64Array()
	if indexed and SimBatch.world and dispatch.aim.rolls!=null:
		var snapshot: Dictionary=dispatch.aim.rolls.at(day,minute)
		var quarter: int=(minute%60)/WINDOW
		if snapshot.get("dm",[]).size()>quarter and snapshot.get("ids")==dispatch.aim.ids:
			scheduled=snapshot.dm[quarter]
	for index in range(MAPS.size()):
		var server: Dictionary = s["servers"][index]
		var player_here := not active.is_empty() and int(active.get("server",-1))==index
		var scopes: Dictionary = record_book(s,player_here)["record_scopes"]
		var cap := CAPACITY-int(player_here)
		var target := cap
		var rows: Array = []
		# A queue claims the next naturally vacated eligible seat; never evict a
		# retained occupant just to admit a subscription holder.
		var queued := int(s["queue_server"])==index and not player_here
		var queue_limit := (PUBLIC_CAPACITY if not own_reserve else CAPACITY)-1
		var retained:=PackedFloat64Array()
		var occupants: Array=server["rows"]
		if indexed and indexed_busy and tree!=null and SimBatch.enabled and SimBatch.world and SimBatch.clock_batches and occupants.size()>=4 and minute>=0 and minute<1440 and (minute<1140 or minute>=1260):
			var guards: Array=SharedQueue._scan_inputs(c,day,minute,false).guards
			if not guards.is_empty():
				# DM occupants block FACEIT. For retention the exclusion is reversed.
				guards[4]=busy_index
				retained=SimBatch.run(occupants,[SimBatch.DM_RETAIN,day,minute,guards,0,occupants.size(),by_id])
		var member_slot:=-1
		for member in occupants:
			member_slot+=1
			if tree!=null and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
				retained.clear()
				slice_start=await _roster_checkpoint(tree,slice_start)
			var old: Dictionary=member.duplicate() if tree!=null else member
			var id := str(old.get("id",""))
			if id=="you" or not by_id.get(id) is Dictionary:
				continue
			var p: Dictionary = by_id[id]
			if used.has(id) or rows.size()>=target:
				if forbidden.has(id) or rows.size()>=target: _rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
				continue
			var decision:=int(retained[member_slot]) if member_slot<retained.size() else -1
			if decision>=0 and (p.is_read_only() or p.condition.is_read_only()): decision=-1
			var available:=decision==1 and npc_minutes(p,day)<NPC_DM_LIMIT if decision>=0 else dm_available(c,p,day,minute,busy_index,false,fixtures)
			if not available or Moderation.banned(c,id,day):
				_rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
				continue
			# Legacy rows have no actual start timestamp. Give them one valid
			# remaining session without clearing existing kills/deaths.
			if not old.has("joined_at") or not old.has("departure_bucket"):
				var departure := _departure_bucket(c,p,at,busy_index,fixtures,indexed_busy)
				if departure<0:
					_rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
					continue
				old["departure_bucket"]=departure
				old["joined_at"]=at
			if Habits.tilt_exit(old,at,WINDOW):
				_rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
				continue
			if not old.has("habit"): old["habit"]=npc_habit(p,day)
			if bucket>=int(old["departure_bucket"]):
				# Record hunters may stay for one extra interval only if their
				# measured pace is close to a real personal record.
				var probe := {"id":id,"map":MAPS[index],"weapon":old["weapon"],"elo":old["elo"]}
				var best: Dictionary = scopes.get(_record_key(probe),{})
				if (Habits.wants_record(old,best) or int(old.get("record_pressure_until",0))>=at) and not bool(old.get("record_extension",false)) and NPC_DM_LIMIT-npc_minutes(p,day)>=WINDOW and Activity.available_fatigue(p,day,minute)<55.0 and dm_available(c,p,day,minute+WINDOW-1,busy_index,false,fixtures):
					old["departure_bucket"]=bucket+1
					old["record_extension"]=true
				else:
					_rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
					continue
			# The just-settled window already normalized these profiles.
			# Keep reading live attributes and form after admission checks.
			# A replaced profile, a split slice or a new arrival normalizes
			# through the usual path.
			_refresh_power(p,old,null,settled.get(id))
			# Existing occupants keep their seats; only new admissions check reserves.
			rows.append(old)
			used[id] = true
		var fill_target := target
		var public_limit:=PUBLIC_CAPACITY-int(player_here and not own_reserve)
		if queued:
			fill_target = mini(target,queue_limit)
		if population>0:
			# Keep one draw per server, even if retained occupants fill it.
			var offset := rng.randi_range(0,population-1)
			var camp: Array = camp_candidates[index]
			var camp_count := camp.size()
			# The draw still spans the entire population. Lower bound gives
			# the first matching slot at/after it, then wrap in the same order.
			var route: Array=routes[index]
			var route_cursor := route.bsearch(offset)
			var presence=SharedQueue._scan_inputs(c,day,minute,false) if SimBatch.world and indexed_busy else null
			var decisions:=PackedFloat64Array()
			if scheduled.size()!=population and SimBatch.world and route.size()>=16 and rows.size()<fill_target:
				decisions=SimBatch.run(players,[SimBatch.DRAWS,route,day,bucket])
			var filter_route:=SimBatch.enabled and indexed_busy and route.size()>=32
			var paid_accounts: Variant=c.get("skin_market",EMPTY_RECORD).get("npc",EMPTY_RECORD)
			var accepted:=PackedFloat64Array()
			var first:=-1
			var next:=1
			var last:=0
			var pending: Array=[]
			var packet:=PackedFloat64Array()
			var grouped: bool=indexed and indexed_busy and tree!=null and not camp_hour and not try_prefilter and SimBatch.world and (scheduled.size()==population or decisions.size()==route.size()) and OS.get_environment("NR_DM_BATCH_INTEREST")!="0"
			for j in range(route.size()+camp_count):
				if rows.size()>=fill_target:
					break
				if tree!=null and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
					if not pending.is_empty():
						_flush_interest(c,pending,packet,at,day,minute,bucket,time_factor,busy_index,fixtures,rows,used)
						if rows.size()>=fill_target: break
					slice_start=await _roster_checkpoint(tree,slice_start)
					last=0 # discard speculative decisions on every yield
					if presence!=null: presence=SharedQueue._scan_inputs(c,day,minute,false)
					paid_accounts=c.get("skin_market",EMPTY_RECORD).get("npc",EMPTY_RECORD)
				# Camp priority is a separate pass. Keep its ordinary second
				# chance at the same wrapped slot and re-read mutable state.
				var slot := -1
				var admission:=-1
				if j>=camp_count:
					if route_cursor==route.size(): route_cursor=0
					if filter_route and j>=last:
						first=j
						last=mini(j+64,route.size()+camp_count)
						next=1
						var request: Array=[SimBatch.ADMISSION,route,route_cursor,last-j,day,bucket,NPC_DM_LIMIT,int(rows.size()>=public_limit),used,already_here,busy_index,paid_accounts]
						if SimBatch.world and SimBatch.updates and pending_sleep is Dictionary:
							request.append(pending_sleep)
							request.append(at)
						if request.size()==14 and SimBatch.clock_batches and presence!=null and not presence.guards.is_empty():
							request[0]=SimBatch.DM_ROUTE
							request.append(presence.guards)
						accepted=SimBatch.run(players,request)
						if accepted.is_empty() and request[0]==SimBatch.DM_ROUTE:
							request.pop_back()
							request[0]=SimBatch.ADMISSION
							accepted=SimBatch.run(players,request)
						if accepted.is_empty(): filter_route=false
					slot=int(route[route_cursor])
					route_cursor+=1
					if filter_route:
						if next>=accepted.size() or (int(accepted[next])&127)!=j-first: continue
						admission=(int(accepted[next])>>7)-1
						next+=1
				var p: Dictionary = camp[j] if slot<0 else players[slot]
				var id := str(p["id"])
				if used.has(id) or already_here.has(id): continue
				var camp_map := int(camp_maps.get(id,-1)) if camp_hour else -1
				if slot<0 and camp_map!=index: continue
				if admission>=0 and (p.is_read_only() or p.condition.is_read_only() or camp_map>=0): admission=-1
				if admission==0 or admission==3: continue
				# This is the same owner check dm_available would make from
				# this exact synchronous snapshot. All gates in front of it
				# are read-only (including cup bookings and daily intent).
				# Don't move this to retention or cache it between boundaries.
				# Once public seats are full, reject free accounts before
				# looking up the physical owner. Both reads are side-effect free.
				if rows.size()>=public_limit and not npc_pass(c,p,at):
					continue
				if indexed_busy and Activity.faceit_busy(c,id,busy_index):
					continue
				var draws:=-1
				if slot>=0:
					if scheduled.size()==population: draws=int(scheduled[slot])
					elif decisions.size()==route.size(): draws=int(decisions[route_cursor-1])
				if not wants(c,p,day,minute,bucket,busy_index,EMPTY_RECORD,camp_map,time_factor,pending_sleep,indexed_busy,try_prefilter,fixtures,draws,presence,packet if grouped else null,admission):
					continue
				if grouped:
					pending.append(p)
					var limit:=mini(fill_target,public_limit) if rows.size()<public_limit else fill_target
					if rows.size()+pending.size()>=limit:
						_flush_interest(c,pending,packet,at,day,minute,bucket,time_factor,busy_index,fixtures,rows,used)
					continue
				if Moderation.banned(c,id,day): continue
				_admit_row(c,p,at,day,minute,busy_index,fixtures,indexed_busy,rows,used,camp_map==index)
			if not pending.is_empty():
				_flush_interest(c,pending,packet,at,day,minute,bucket,time_factor,busy_index,fixtures,rows,used)
		if player_here:
			var own := row(World.player_profile(c),str(active["weapon"]),str(active["style"]))
			for old in server["rows"]:
				if old["id"]=="you":
					own = old
					break
			rows.append(own)
		if tree!=null:
			staged.append(rows)
		else:
			server["rows"] = rows
			if player_here: DMRoute.roster(active,rows)
			server["last"] = at
	if tree!=null:
		if _dm_measure_on_coordinator():
			_dm_route_totals["roster_slice_peak_us"]=maxi(Time.get_ticks_usec()-slice_start,int(_dm_route_totals.get("roster_slice_peak_us",0)))
		for index in range(staged.size()):
			s["servers"][index]["rows"]=staged[index]
			s["servers"][index]["last"]=at
	s["bucket"] = bucket
	s["roster_until"] = (bucket+1)*WINDOW
	_reindex(s)
	_notify_pro(c,s,at)

static func _notify_pro(c: Dictionary,s: Dictionary,at: int) -> void:
	var day := floori(float(at)/1440.0)+1
	if str(s["subscription"])!="ELITE" or int(s["expires"])<=at or not bool(s.get("pro_alerts",true)) or int(s.get("last_pro_alert_day",-1))>=day or not s["session"].is_empty():
		return
	# One alert per rolling day, including 23:59 → 00:00 and reloads.
	if at-int(s.get("last_pro_alert_at",-1440))<1440: return
	for index in range(MAPS.size()):
		var names: Array[String] = []
		for member in s["servers"][index]["rows"]:
			if bool(member.get("pro",false)) and str(member.get("id","")) not in ["you",""] and not str(member.get("name","")).is_empty():
				names.append(str(member["name"]))
				if names.size()==3: break
		if not names.is_empty():
			s["last_pro_alert_day"] = day
			s["last_pro_alert_at"] = at
			Mail.send(c,"dm-pro:%d"%day,"INFO","CYBERSHOKE","DM_PRO_ONLINE",", ".join(names),str(MAPS[index]),0,day,{"map":str(MAPS[index])},posmod(at,1440))
			return

static func _reindex(s: Dictionary) -> void:
	if SimBatch.world and SimBatch.updates:
		var result: Variant=SimBatch.roster_ids(s["servers"])
		if result is Dictionary:
			s["ids"]=result
			return
	var ids := {}
	for server in s["servers"]:
		for p in server["rows"]:
			if p["id"]!="you":
				ids[str(p["id"])] = true
	s["ids"] = ids

static func has_pro(c: Dictionary, server: int) -> bool:
	for p in state(c)["servers"][server]["rows"]:
		if p["id"]!="you" and bool(p.get("pro",false)):
			return true
	return false

static func queue(c: Dictionary,index: int) -> bool:
	var s := state(c)
	if index<0 or index>=MAPS.size() or not s["session"].is_empty() or not reason(c).is_empty():
		return false
	if int(s["queue_server"])>=0 and int(s["queue_server"])!=index:
		return false
	s["queue_server"] = index
	return true

static func cancel_queue(c: Dictionary) -> void:
	state(c)["queue_server"] = -1

static func owns_queued_seat(c: Dictionary,index: int) -> bool:
	if index<0 or index>=MAPS.size(): return false
	var s: Variant = c.get("cybershoke")
	if not s is Dictionary or s.get("queue_server",-1)!=index: return false
	var active: Variant = s.get("session")
	return active is Dictionary and active.is_empty()

# A click may arrive while the current calendar step is yielding. Release
# only this transient request, without normalizing or rebuilding the roster.
static func release_queued_seat(c: Dictionary,index: int) -> void:
	if owns_queued_seat(c,index): c["cybershoke"]["queue_server"] = -1

static func can_join(c: Dictionary, index: int) -> bool:
	return index>=0 and index<MAPS.size() and state(c)["session"].is_empty() and state(c)["servers"][index]["rows"].size()<(PUBLIC_CAPACITY if not reserve_access(c) else CAPACITY)

# Read-only metrics, from current rows only. ETA assumes currently planned
# departures; a real early exit can shorten it, changes can lengthen it.
static func server_summary(c: Dictionary,index: int) -> Dictionary:
	var s := state(c)
	if index<0 or index>=MAPS.size(): return {}
	var rows: Array = s["servers"][index]["rows"]
	return _summary_at(c,rows,stamp(c))

# The synchronous server cards already have the current minute and plan.
# Standalone callers still resolve access here, not from a previous view.
static func _summary_at(c: Dictionary,rows: Array,now: int,reserve_limit: int = -1) -> Dictionary:
	var total := 0
	var strength := 0.0
	var measured := 0
	var minutes := 0
	var timed := 0
	var pros := 0
	var verified_pros := 0
	var clubs := {}
	var camps := {}
	var departures: Array[int] = []
	var has_owner := false
	for member in rows:
		if member["id"]=="you":
			has_owner = true
			continue
		total += int(member["elo"])
		if member.has("mechanics"):
			strength += float(member["mechanics"])
			measured += 1
		pros += int(member.get("pro",false))
		if bool(member.get("pro",false)) and npc_status(c,_row_profile(c,member),now)=="PRO": verified_pros+=1
		if member.has("joined_at"):
			minutes += maxi(0,now-int(member["joined_at"]))
			timed += 1
		if member.has("departure_bucket") and int(member["departure_bucket"])*WINDOW>now:
			departures.append(int(member["departure_bucket"])*WINDOW-now)
		var tag := str(member.get("club",""))
		if not tag.is_empty() and bool(member.get("pro",false)):
			clubs[tag]=int(clubs.get(tag,0))+1
			if str(member.get("camp",""))==tag: camps[tag]=int(camps.get(tag,0))+1
	var n := rows.size()-int(has_owner)
	var groups := []
	for tag in clubs:
		if int(clubs[tag])>=2: groups.append("%s ×%d"%[tag,clubs[tag]])
	var camp_groups := []
	for tag in camps:
		if int(camps[tag])>=2: camp_groups.append("%s ×%d"%[tag,camps[tag]])
	var limit := reserve_limit if reserve_limit>=0 else (PUBLIC_CAPACITY if not reserve_access(c) else CAPACITY)
	var needed := maxi(0,rows.size()-limit+1)
	if needed>0: departures.sort()
	var eta := 0 if needed==0 else (departures[needed-1] if departures.size()>=needed else -1)
	return {"count":rows.size(),"avg_elo":roundi(float(total)/maxi(1,n)) if n>0 else -1,"mechanics":strength/maxi(1,measured) if measured>0 else -1.0,"avg_minutes":roundi(float(minutes)/maxi(1,timed)) if timed>0 else -1,"pros":pros,"verified_pros":verified_pros,"groups":groups,"camp_groups":camp_groups,"eta":eta}

static func reason(c: Dictionary) -> String:
	return _training_reason(c,STEP)

static func _training_reason(c: Dictionary,horizon: int) -> String:
	# The shared calendar blocks training during medical leave in newer careers.
	if c.get("condition",{}).has("injury") and Calendar.reason(c,"AIM_DUEL").begins_with("Injured."):
		return "INJURED"
	if int(Calendar.state(c)["energy"])<1:
		return "ENERGY"
	if float(Form.ensure(c)["fatigue"])>=Calendar.FATIGUE_LIMIT:
		return "FATIGUE"
	var minute := int(Calendar.state(c)["minute"])
	if not Calendar.Aim.booking_reason(c,horizon).is_empty(): return "AIM_CUP"
	if minute<Calendar.CUP_TIME and minute+horizon>=Calendar.CUP_TIME:
		var day := int(c["day"])
		if Cups.player_reserve(c,day)>0: return "CLUB"
		# An active DM minute is occupied to Calendar.advance. Keep the
		# same real amateur booking from becoming an unattended forfeit.
		if Calendar.AmateurCircuit.player_reserve(c,day)>0: return "AMATEUR_CUP"
	return ""

static func join(c: Dictionary, index: int, weapon: String, style: String) -> bool:
	if not can_join(c,index) or not reason(c).is_empty() or not weapon in WEAPONS or not style in _styles_read(weapon):
		return false
	var s := state(c)
	# Settle elapsed NPC time before joining; no backdated kills for the user.
	var server: Dictionary = s["servers"][index]
	var now := stamp(c)
	_seal_background(c,s,index,now)
	s["session"] = {"server":index,"map_id":Maps.IDS[index],"weapon":weapon,"style":style,"start":Calendar.stamp(c),"minutes":0,"k":0,"d":0,"hs":0,"energy":0,"gain":{},"encounters":{},"weapon_stats":{},"timeline":[],"timeline_minutes":0,"day":int(c.get("day",1))}
	var own := row(World.player_profile(c),weapon,style)
	own["joined_at"]=now
	server["rows"].append(own)
	for participant in server["rows"]:
		_set_record_pace(participant,true)
	cancel_queue(c)
	return true

static func change_loadout(c: Dictionary, weapon: String, style: String) -> bool:
	var s := state(c)
	var active: Dictionary = s["session"]
	if active.is_empty() or not weapon in WEAPONS or not style in _styles_read(weapon):
		return false
	if _live and _live.matches(active):
		active.erase("queued_setup")
		if active["weapon"]==weapon and active["style"]==style: return true
		if not _live.packet.is_empty() or int(active.live_ticks)==Trail.TICKS_PER_MINUTE:
			active["queued_setup"] = {"weapon":weapon,"style":style}
			return true
		_live.invalidate()
	if active["weapon"]==weapon and active["style"]==style:
		return true
	active["weapon"] = weapon
	active["style"] = style
	for p in s["servers"][int(active["server"])]["rows"]:
		if p["id"]=="you":
			var fresh := row(World.player_profile(c),weapon,style)
			for key in ["weapon","style","power","hs_rate","consistency","tempo","sample_k","sample_d","sample_hs","sample_minutes"]:
				p[key] = fresh[key]
			_reset_sample(p)
	return true

# The original book and its v1 archive keep their exact layout. The active
# arena has its own PBs, samples and independent DM LEGEND podium.
# Reading an empty arena in a menu never creates a book in the save.
static func record_book(s: Dictionary,arena: bool,create: bool = false) -> Dictionary:
	if not arena: return s
	var book: Dictionary = s["arena_records"] if s.get("arena_records") is Dictionary else {}
	for key in ["records","record_scopes","record_days","comparison_samples","legends"]:
		if not book.get(key) is Dictionary: book[key] = {}
	if create or s.get("arena_records") is Dictionary: RecordPodium.ensure(book,true,WEAPONS)
	if create: s["arena_records"] = book
	return book

static func _set_record_pace(p: Dictionary,arena: bool) -> void:
	if bool(p.get("sample_arena",false))==arena: return
	_reset_sample(p)
	p.erase("record_pressure_until")
	if arena: p["sample_arena"] = true
	else: p.erase("sample_arena")

# Store best windows by historical map, weapon and FACEIT level. A single
# overall PB cannot answer filtered queries. Daily buckets retain 30 days.
static func _better(a: Dictionary,b: Dictionary) -> bool:
	return int(a.get("k",0))>int(b.get("k",0)) if int(a.get("k",0))!=int(b.get("k",0)) else int(a.get("d",0))<int(b.get("d",0))

static func _record_key(r: Dictionary) -> String:
	return "%s|%s|%s|%d"%[str(r.get("id","")),str(r.get("map","")),str(r.get("weapon","")),Rules.level(int(r.get("elo",650)))]

static func _store_best(bucket: Dictionary,key: String,r: Dictionary) -> void:
	var old: Dictionary = bucket.get(key,EMPTY_RECORD)
	if old.is_empty() or _better(r,old):
		bucket[key] = r

static func _migrate_records(s: Dictionary) -> void:
	if not s.get("record_scopes") is Dictionary:
		s["record_scopes"] = {}
	if not s.get("record_days") is Dictionary:
		s["record_days"] = {}
	if bool(s.get("records_v2",false)):
		return
	for r in Schema.dictionary_rows(s["records"].values()):
		_store_best(s["record_scopes"],_record_key(r),r)
		var day := str(int(r.get("day",0)))
		if not s["record_days"].has(day):
			s["record_days"][day] = {}
		_store_best(s["record_days"][day],_record_key(r),r)
	s["records_v2"] = true

# Previous results remain accessible but cannot block new PBs under the
# corrected combat rules. Preserve all career/session totals and history.
static func _migrate_combat_records(s: Dictionary) -> void:
	if int(s.get("combat_records_version",0))>=2: return
	s["legacy_combat_records"] = s["record_scopes"]
	s["legacy_combat_absolute"] = s["records"]
	s["legacy_combat_days"] = s["record_days"]
	s["record_scopes"] = {}
	s["record_days"] = {}
	s["records"] = {}
	s["records_pruned_day"] = -1
	# Do not finish an old 15-minute window using two different combat models.
	for server in s["servers"]:
		if not server is Dictionary or not server.get("rows") is Array: continue
		for participant in server["rows"]:
			if participant is Dictionary: _reset_sample(participant)
	s["combat_records_version"] = 2

static func _scope_prune_reference(scopes: Dictionary,keys: Array) -> Array:
	keys.sort_custom(func(a,b): return _better(scopes[b],scopes[a]))
	return keys

# Scopes keep exactly the original weakest-first ordering. Project the
# integer fields once when mature saves cross the cap, rather than decode
# dictionary records at every comparison. The index sort starts in the
# very same insertion order and evaluates the same comparator, including
# ties; do not replace this with a new alphabetical tie-breaker.
static func _scope_prune_order(scopes: Dictionary,remove_count: int) -> Array:
	var keys:=scopes.keys()
	var n:=keys.size()
	var kills:=PackedInt64Array()
	var deaths:=PackedInt64Array()
	if kills.resize(n)!=OK or deaths.resize(n)!=OK:
		return _scope_prune_reference(scopes,keys)
	var weakest: int=-1
	var tied:=false
	for i in range(n):
		var raw: Variant=scopes[keys[i]]
		if not raw is Dictionary:
			return _scope_prune_reference(scopes,keys)
		var k: Variant=raw.get("k",0)
		var d: Variant=raw.get("d",0)
		if not _scope_order_number(k) or not _scope_order_number(d):
			return _scope_prune_reference(scopes,keys)
		kills[i]=int(k)
		deaths[i]=int(d)
		if remove_count!=1 or str(raw.get("id",""))=="you": continue
		if weakest<0 or kills[i]<kills[weakest] or (kills[i]==kills[weakest] and deaths[i]>deaths[weakest]):
			weakest=i
			tied=false
		elif kills[i]==kills[weakest] and deaths[i]==deaths[weakest]:
			tied=true
	# A unique non-player minimum is independent of every tie, even if a
	# protected player's record sorts before it.
	if weakest>=0 and not tied:
		return [keys[weakest]]
	var slots: Array=range(n)
	slots.sort_custom(func(a: int,b: int): return kills[a]<kills[b] if kills[a]!=kills[b] else deaths[a]>deaths[b])
	# A tied minimum still needs the exact old permutation, but a single
	# eviction need not materialize thousands of unused ordered keys.
	if remove_count==1:
		for slot in slots:
			var key: Variant=keys[slot]
			if str(scopes[key].get("id",""))!="you": return [key]
		return []
	var ordered:= []
	ordered.resize(n)
	for i in range(n): ordered[i]=keys[int(slots[i])]
	return ordered

static func _scope_order_number(value: Variant) -> bool:
	# Leave unexpected imports and unusual conversions to the reference
	# comparator. Ordinary save int and finite float counters are exact.
	return value is int or (value is float and is_finite(value) and absf(value)<9.22e18)

# A single server publishes at most CAPACITY scored rows per 15-minute window.
# Capture only the bottom of its mature scope book. Records which aren't in
# that bottom may only improve (_store_best); all later scored keys are
# watched explicitly. Never keep this across servers, yields or saves.
class ScopePruneFrontier:
	const BITS := 21
	const MASK := (1 << BITS)-1
	const ABOVE := 1 << (BITS*2)
	const KEEP := CAPACITY+1
	# Keep the opt-in native window experiment independent of the runtime
	# index. A window never owns or serializes the persistent cache.
	var reuse_index := OS.get_environment("NR_CPP_DM_FRONTIER")!="1"
	var captured := false
	var usable := false
	var omitted_floor := ABOVE
	var watched: Dictionary = {}
	var owner: Dictionary
	var cpp_rows := 0 # transient: positive only for an accepted native batch

	func _try_cpp(scopes: Dictionary,keys: Array) -> bool:
		if not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"dm_scope_frontier_v1"): return false
		# Same synchronous, single-writer point as capture. Dictionary keys and values
		# have matching insertion order; a maximum of 22 small numbers come back.
		var raw: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"dm_scope_frontier_v1",keys,scopes.values())
		if not raw is PackedFloat64Array or raw.is_empty() or raw.size()>KEEP+1: return false
		var floor_value: float=raw[0]
		if not is_finite(floor_value) or floor_value<0.0 or floor_value>ABOVE or floorf(floor_value)!=floor_value: return false
		var candidates: Dictionary={}
		for j in range(1,raw.size()):
			var slot: float=raw[j]
			if not is_finite(slot) or slot<0.0 or slot>=keys.size() or floorf(slot)!=slot: return false
			candidates[keys[int(slot)]]=true
		if candidates.size()!=raw.size()-1: return false
		watched=candidates
		omitted_floor=int(floor_value)
		cpp_rows=keys.size()
		usable=true
		return true

	func capture(scopes: Dictionary) -> void:
		captured = true
		owner = scopes
		var keys := scopes.keys()
		if keys.size()>MASK: return
		if OS.get_environment("NR_CPP_DM_FRONTIER")=="1" and _try_cpp(scopes,keys): return
		var ranks := PackedInt64Array()
		if ranks.resize(keys.size())!=OK: return
		var n := 0
		for i in keys.size():
			var key: Variant = keys[i]
			var row: Variant = scopes[key]
			if not key is String or key.is_empty() or not row is Dictionary: return
			var k: Variant = row.get("k",0)
			var d: Variant = row.get("d",0)
			if not (k is int and d is int):
				if not (k is int or (k is float and is_finite(k) and k>=0.0 and k<=MASK)): return
				if not (d is int or (d is float and is_finite(d) and d>=0.0 and d<=MASK)): return
			var kills := int(k)
			var deaths := int(d)
			if kills<0 or kills>MASK or deaths<0 or deaths>MASK: return
			if str(row.get("id",""))=="you": continue
			# Packing is only for the candidate set, never a tie-breaking rule.
			ranks[n] = (kills << (2*BITS)) | ((MASK-deaths) << BITS) | i
			n += 1
		ranks.resize(n)
		ranks.sort()
		for i in mini(KEEP,n):
			watched[keys[ranks[i]&MASK]] = true
		if n>KEEP: omitted_floor = ranks[KEEP] >> BITS
		usable = true

	func note_write(key: String,kills: int,deaths: int) -> void:
		if not usable: return
		if kills>MASK or deaths>MASK:
			usable=false
		else:
			watched[key]=true

	func unique_key(scopes: Dictionary) -> String:
		if not captured: capture(scopes)
		if not usable or not is_same(owner,scopes): return ""
		var best := ABOVE
		var selected := ""
		var unique := false
		for key: String in watched:
			if not scopes.has(key): continue
			var row: Dictionary = scopes[key]
			if str(row.get("id",""))=="you": continue
			var rank := (int(row.get("k",0)) << BITS) | (MASK-int(row.get("d",0)))
			if rank<best:
				best=rank
				selected=key
				unique=true
			elif rank==best:
				unique=false
		# An omitted equal score could change Godot's unstable tie order.
		# Let the original exact sort choose in both kinds of tie.
		return selected if unique and best<omitted_floor else ""

static func _prune_records(s: Dictionary,day: int,frontier: ScopePruneFrontier=null) -> void:
	if int(s.get("records_pruned_day",-1))==day and s["record_scopes"].size()<=RECORD_SCOPE_CAP:
		return
	s["records_pruned_day"] = day
	for key in s["record_days"].keys():
		if int(key)<day-29 or int(key)>day:
			s["record_days"].erase(key)
	# Bound long generational saves while keeping the player's own PBs.
	var scopes: Dictionary = s["record_scopes"]
	if scopes.size()>RECORD_SCOPE_CAP:
		var prune_started:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
		var first_capture := prune_started>0 and frontier!=null and not frontier.captured
		var indexed:=frontier==null or frontier.reuse_index
		var exact_key := ""
		if scopes.size()==RECORD_SCOPE_CAP+1:
			exact_key=ScopeIndex.weakest(s) if indexed else frontier.unique_key(scopes)
		else:
			ScopeIndex.invalidate(s)
		var order := [exact_key] if not exact_key.is_empty() else _scope_prune_order(scopes,scopes.size()-RECORD_SCOPE_CAP)
		for key in order:
			if scopes.size()<=RECORD_SCOPE_CAP:
				break
			if str(scopes[key].get("id",""))!="you":
				RecordPodium.removing(s,scopes[key],WEAPONS)
				scopes.erase(key)
				if key is String: ScopeIndex.changed(s,key)
		RecordPodium.after_pruning(s,WEAPONS)
		if prune_started>0:
			_record_time("scope_prune_us",prune_started)
			if indexed:
				var label := "scope_index_selected" if not exact_key.is_empty() else "scope_index_fallback"
				_dm_route_totals[label]=int(_dm_route_totals.get(label,0))+1
			if frontier!=null:
				if first_capture and frontier.cpp_rows>0:
					_dm_route_totals["scope_cpp_captures"]=int(_dm_route_totals.get("scope_cpp_captures",0))+1
					_dm_route_totals["scope_cpp_rows"]=int(_dm_route_totals.get("scope_cpp_rows",0))+frontier.cpp_rows
				var metric := "scope_frontier_selected" if not exact_key.is_empty() else "scope_frontier_fallback"
				_dm_route_totals[metric]=int(_dm_route_totals.get(metric,0))+1
			_dm_route_totals["scope_prunes"]=int(_dm_route_totals.get("scope_prunes",0))+1

static func _score(c: Dictionary, p: Dictionary, index: int, end: int, s: Dictionary = {},frontier: ScopePruneFrontier=null) -> void:
	if s.is_empty(): s=state(c)
	# A record is an actual completed, sufficiently populated 15-minute window.
	if int(p.get("sample_minutes",0))!=WINDOW or int(p.get("sample_density",0))<6*WINDOW: return
	if index<0 or index>=MAPS.size() or str(p.get("weapon","")) not in WEAPONS: return
	var kills := int(p.get("sample_k",0))
	var deaths := int(p.get("sample_d",0))
	var heads := int(p.get("sample_hs",0))
	if kills<0 or deaths<0 or heads<0 or heads>kills: return
	var key := str(p["id"])
	var day := floori(float(maxi(0,end-1))/1440.0)+1
	var arena := bool(p.get("sample_arena",false))
	var platform := s
	s = record_book(platform,arena,true)
	_prune_records(s,day,frontier)
	var r := {"id":key,"name":p["name"],"elo":p["elo"],"weapon":p["weapon"],"map":MAPS[index],"k":kills,"d":deaths,"hs":heads,"day":day,"combat_version":3 if arena else 2}
	_observe_window(s,p,index,day)
	if arena:
		# Daily minutes and K/D/HS already went through DailyProfile.dm once.
		_store_best(DailyProfile.bucket(platform,key,day),"arena_best",r.duplicate())
	else:
		DailyProfile.dm_best(s,key,day,r)
	_store_best(s["records"],key,r)
	var scope := _record_key(r)
	var previous: Dictionary = s["record_scopes"].get(scope,{})
	if p.get("habit","")=="RECORD_HUNTER" and int(previous.get("k",0))>0 and int(r["k"])<int(previous["k"]) and int(r["k"])*10>=int(previous["k"])*9:
		p["record_pressure_until"]=end+WINDOW
	_store_best(s["record_scopes"],scope,r)
	if is_same(s["record_scopes"][scope],r) and s["record_scopes"].size()>=RECORD_SCOPE_CAP:
		ScopeIndex.changed(s,scope)
	if frontier!=null: frontier.note_write(scope,kills,deaths)
	var day_key := str(day)
	if not s["record_days"].has(day_key):
		s["record_days"][day_key] = {}
	_store_best(s["record_days"][day_key],scope,r)
	# Only the settled full window credits a participant, never a camera or clock tick.
	RecordPodium.credited(s,r,previous.is_empty(),is_same(s["record_scopes"][scope],r))
	# Keep one compact receipt, never a copy of the book or podium.
	if arena and key=="you" and platform.get("session") is Dictionary and int(platform["session"].get("server",-1))==index:
		SessionReport.window_result(platform["session"],r,Rules.level(int(r["elo"])),previous.is_empty(),is_same(s["record_scopes"][scope],r),is_same(s["records"].get(key),r))
	# Keep legacy absolute PBs bounded as before.
	if s["records"].size()>1600:
		var weakest := ""
		var minimum := 100000
		for id in s["records"]:
			if id!="you" and int(s["records"][id].get("k",0))<minimum:
				minimum = int(s["records"][id].get("k",0))
				weakest = str(id)
		if not weakest.is_empty():
			s["records"].erase(weakest)

# Compare actual completed 15-minute records, never synthetic NPC statistics.
# A common map, weapon and FACEIT level are required; these are personal bests.
static func compare_records(c: Dictionary,npc_id: String,map_name: String,weapon: String,level: int,arena: bool = false) -> Dictionary:
	if npc_id.is_empty() or npc_id=="you" or npc_id.begins_with("npc_alt_") or map_name not in Maps.ARCHIVE or weapon not in WEAPONS or level<1 or level>10:
		return {}
	# Comparison needs only two personal bests, never the global sorted table.
	var best := _best_records(c,map_name,weapon,30,level,{"you":true,npc_id:true},arena)
	var own: Dictionary = best.get("you",{})
	var rival: Dictionary = best.get(npc_id,{})
	if own.is_empty() or rival.is_empty():
		return {}
	return {"player":_comparison_metrics(own),"npc":_comparison_metrics(rival),"map":map_name,"weapon":weapon,"level":level,"days":30,"minutes":WINDOW}

static func _comparison_metrics(record: Dictionary) -> Dictionary:
	var kills := int(record.get("k",0))
	var deaths := int(record.get("d",0))
	return {"k":kills,"d":deaths,"kd":float(kills)/maxf(1.0,float(deaths)),"hs_percent":100.0*float(record.get("hs",0))/maxf(1.0,float(kills)),"kpm":float(kills)/float(WINDOW),"day":int(record.get("day",0))}

static func _best_records(c: Dictionary,map_filter: String,weapon_filter: String,days: int,level: int,wanted: Dictionary = {},arena: bool = false) -> Dictionary:
	var s := record_book(state(c),arena)
	var today := int(c.get("day",1))
	_prune_records(s,today)
	var buckets: Array = []
	if days==-1:
		buckets.append(s.get("legacy_combat_records",{}))
	elif days==0:
		buckets.append(s["record_scopes"])
	else:
		for key in s["record_days"]:
			if int(key)>=today-clampi(days,1,30)+1 and int(key)<=today:
				buckets.append(s["record_days"][key])
	var best := {}
	# Iteration preserves insertion order, including the first PB on an
	# exact tie. Only the separate 'best' dictionary is modified.
	for bucket in buckets:
		if not bucket is Dictionary: continue
		for scope in bucket:
			var r: Variant = bucket[scope]
			if not r is Dictionary:
				continue
			var id := str(r.get("id",""))
			if not wanted.is_empty() and not wanted.has(id): continue
			if not map_filter.is_empty() and str(r.get("map",""))!=map_filter:
				continue
			if not weapon_filter.is_empty() and str(r.get("weapon",""))!=weapon_filter:
				continue
			if level>0 and Rules.level(int(r.get("elo",650)))!=level:
				continue
			_store_best(best,id,r)
	return best

static func records(c: Dictionary,map_filter: String = "",weapon_filter: String = "",days: int = 0,level: int = 0,arena: bool = false) -> Array:
	var rows := RecordPodium.ordered_rows(_best_records(c,map_filter,weapon_filter,days,level,{},arena))
	# Old PB dictionaries may carry permanent flags. Only decorate returned
	# copies; rotating titles must never rewrite a PB or tag the v1 archive.
	var holders: Dictionary = record_book(c["cybershoke"],arena)["legends"] if days>=0 else {}
	for i in rows.size():
		var best: Dictionary = rows[i]
		var active := holders.has(str(best.get("id","")))
		if best.has("legend") or active:
			var view := best.duplicate()
			if active: view["legend"] = true
			else: view.erase("legend")
			rows[i] = view
	return rows

# A deterministic individual rhythm. Only actual combat advances warm-up;
# short reconnects retain exposure and breaks gradually cool it down.
const RHYTHM_WINDOW := 6
const RHYTHM_MAX := 180.0

static func rhythm_traits(p: Dictionary) -> Dictionary:
	return _traits_for(p,consistency(p))

static func _traits_for(p: Dictionary,stability: float) -> Dictionary:
	var identity := {"id":str(p.get("id",p.get("player_name","you")))}
	var stable := stability/100.0
	var warm := 6.0+float(Activity.life_roll(identity,0,"dm-warmup",11))+3.0*(1.0-stable)
	var sustain := 18.0+float(Activity.life_roll(identity,0,"dm-sustain",17))+20.0*stable
	return {"warm":warm,"peak_end":warm+sustain,"stability":stable}

static func rhythm_preview(p: Dictionary,exposure: float) -> Dictionary:
	var traits := rhythm_traits(p)
	return _rhythm_from_traits(traits,exposure,float(Form.ensure(p)["fatigue"]))

static func _rhythm_from_traits(traits: Dictionary,exposure: float,fatigue: float) -> Dictionary:
	var warm := float(traits["warm"])
	var peak_end := float(traits["peak_end"])
	var stable := float(traits["stability"])
	var heat := clampf(exposure/warm,0.0,1.0)
	var decline := clampf((exposure-peak_end)/(32.0+20.0*stable),0.0,1.0)
	var focus := clampf(76.0+heat*20.0-decline*(35.0-12.0*stable)-fatigue*0.26,30.0,100.0)
	var phase := "COLD" if heat<0.35 else ("WARMING" if heat<1.0 else ("PEAK" if exposure<=peak_end else "FADING"))
	# Bounded additive modifier, no forced streaks or changes to scoreboard.
	# Global fatigue is already in power(); do not charge it twice.
	var modifier := lerpf(-5.0,3.8,smoothstep(0.0,1.0,heat))-decline*(10.0-2.0*stable)
	return {"phase":phase,"focus":focus,"modifier":modifier,"exposure":exposure,"warm":warm,"peak_end":peak_end}

static func _rhythm_step(p: Dictionary,minutes: int,end: int,combat: bool,commit: bool=true,normalized_fatigue: Variant = null,stability: float=-1.0) -> Dictionary:
	var saved: Dictionary = p.get("dm_rhythm",{}) if p.get("dm_rhythm",{}) is Dictionary else {}
	var start := end-minutes
	var last := int(saved.get("at",-1))
	var prior := 0.0
	if last>=0 and last<=start:
		prior = clampf(float(saved.get("exposure",0.0))-float(start-last)*0.55,0.0,RHYTHM_MAX)
	var after := clampf(prior+(float(minutes) if combat else -float(minutes)*0.55),0.0,RHYTHM_MAX)
	var snapshot := _rhythm_from_traits(_traits_for(p,stability) if stability>=0 else rhythm_traits(p),(prior+after)*0.5,float(normalized_fatigue)) if normalized_fatigue is float else rhythm_preview(p,(prior+after)*0.5)
	if commit: p["dm_rhythm"] = {"at":end,"exposure":after}
	if not combat:
		snapshot["phase"] = "IDLE"
		snapshot["modifier"] = 0.0
	return snapshot

# Store measured kills/deaths and the model actually applied during the same
# interval. No retroactive reconstruction of old session statistics.
static func _track_rhythm(active: Dictionary,snapshot: Dictionary,count: Array,minutes: int,opponents: int) -> void:
	var timeline: Array = active.get("timeline",[]) if active.get("timeline",[]) is Array else []
	var elapsed := int(active.get("timeline_minutes",0))
	var index := floori(float(elapsed)/RHYTHM_WINDOW)
	# A normal session cannot exceed 300 min (energy). Keep a hard save bound.
	index = mini(index,59)
	while timeline.size()<=index:
		timeline.append({"start":timeline.size()*RHYTHM_WINDOW,"minutes":0,"k":0,"d":0,"hs":0,"focus_sum":0.0,"modifier_sum":0.0,"opponents_sum":0,"combat_minutes":0})
	var entry: Dictionary = timeline[index]
	entry["minutes"] = int(entry["minutes"])+minutes
	entry["k"] = int(entry["k"])+int(count[0])
	entry["d"] = int(entry["d"])+int(count[1])
	entry["hs"] = int(entry["hs"])+int(count[2])
	entry["focus_sum"] = float(entry["focus_sum"])+float(snapshot["focus"])*minutes
	entry["modifier_sum"] = float(entry["modifier_sum"])+float(snapshot["modifier"])*minutes
	entry["opponents_sum"] = int(entry["opponents_sum"])+opponents*minutes
	entry["combat_minutes"] = int(entry["combat_minutes"])+(minutes if opponents>0 else 0)
	entry["phase"] = snapshot["phase"]
	active["timeline"] = timeline
	active["timeline_minutes"] = elapsed+minutes
	active["rhythm"] = snapshot.duplicate(true)

# An actual join or interruption, never a camera or UI switch. Settle the
# old NPC roster up to this instant before anyone enters or leaves. This
# includes a zero-gap hand-off after another live session. Drop eligibility
# never leaks across the 2<->3 participant boundary; the original credit
# routine clips paid time, applies the caps and rejects repeated minutes.
static func _seal_background(c: Dictionary,s: Dictionary,index: int,at: int) -> void:
	var server: Dictionary = s["servers"][index]
	var last := int(server.get("last",-1))
	if at<last: return # never rewind a server beyond its committed ledger
	if last>=0 and last<at:
		_simulate(c,index,mini(at-last,WINDOW),at,s)
	server["last"] = at
	var pending := BackgroundCadence.take_window(server,at,WINDOW)
	if pending.is_empty(): return
	var contacts: Dictionary = pending["contacts"]
	var start := int(pending["start"])
	for row in server["rows"]:
		if contacts.get(str(row["id"]),false)!=true: continue
		var profile := _row_profile(c,row)
		if not profile.is_empty() and row["id"]!="you":
			Drops.credit_npc(c,profile,maxi(start,int(row.get("joined_at",start))),at)

static func _simulate(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary = {}) -> void:
	# Joining halfway into a roster window can leave different sample offsets.
	# Split at the next completed 15-minute sample rather than dropping it.
	# No await or external roster replacement occurs inside this window.
	if minutes<=0: return
	if s.is_empty(): s=state(c)
	# A foreground visit has a single writer even if the calendar is forced
	# to a later boundary. Never feed this server to the aggregate sampler.
	if _live and _live.index==index and _live.matches(s.session): return
	# Split NPC windows have the same single writer as a detached packet.
	# Every participant can finish at most one sample before this call returns.
	var frontier: ScopePruneFrontier
	var seats: int=s["servers"][index]["rows"].size()
	if minutes<=WINDOW and seats>=6 and seats<=CAPACITY and s["session"].is_empty() and s["record_scopes"].size()+seats>RECORD_SCOPE_CAP:
		frontier=ScopePruneFrontier.new()
	var cursor := end-minutes
	while cursor<end:
		var step := end-cursor
		var rows: Array = s["servers"][index]["rows"]
		var active: Dictionary = s["session"]
		if not active.is_empty() and int(active.get("server",-1))==index:
			step = mini(step,STEP)
			step = mini(step,RHYTHM_WINDOW-posmod(int(active.get("timeline_minutes",0)),RHYTHM_WINDOW))
		if rows.size()>=6:
			for participant in rows:
				step = mini(step,WINDOW-clampi(int(participant.get("sample_minutes",0)),0,WINDOW-1))
		_simulate_slice(c,index,step,cursor+step,s,frontier)
		cursor += step

# Optional runtime diagnostics for the private QA driver. Not a save field
# or an admission policy. Only the main coordinator owns and aggregates it;
# each worker writes its own tiny context, read only after the join.
static var _measure_dm_route := false
static var _dm_route_totals: Dictionary = {}

static func set_dm_route_measurement(enabled: bool) -> void:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id(): return
	_measure_dm_route=enabled
	_dm_route_totals={}

static func dm_route_metrics() -> Dictionary:
	return _dm_route_totals.duplicate() if OS.get_thread_caller_id()==OS.get_main_thread_id() else {}

static func _dm_measure_on_coordinator() -> bool:
	return _measure_dm_route and OS.get_thread_caller_id()==OS.get_main_thread_id()

static func _record_time(label: String,started: int) -> void:
	if started>0:
		_dm_route_totals[label]=int(_dm_route_totals.get(label,0))+Time.get_ticks_usec()-started

static func _count_dm_route(context: Dictionary,events: int,pooled: bool) -> void:
	var backend := str(context.get("backend",""))
	if backend.is_empty() or events<=0: return
	var label := backend+("_pool" if pooled else "_serial")
	_dm_route_totals[label+"_jobs"]=int(_dm_route_totals.get(label+"_jobs",0))+1
	_dm_route_totals[label+"_events"]=int(_dm_route_totals.get(label+"_events",0))+events
	if bool(context.get("worker",false)):
		_dm_route_totals[label+"_worker_jobs"]=int(_dm_route_totals.get(label+"_worker_jobs",0))+1
	_dm_route_totals["max_events_per_job"]=maxi(int(_dm_route_totals.get("max_events_per_job",0)),events)
	for flag: String in ["native_rejected","cuda_rejected"]:
		if bool(context.get(flag,false)): _dm_route_totals[flag]=int(_dm_route_totals.get(flag,0))+1

static func _simulate_slice(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary = {},frontier: ScopePruneFrontier=null) -> void:
	if minutes<=0:
		return
	if s.is_empty(): s=state(c)
	var rows: Array = s["servers"][index]["rows"]
	var n := rows.size()
	if n<2:
		for p in rows:
			_reset_sample(p)
			var profile := _row_profile(c,p)
			if not profile.is_empty():
				var snapshot := _rhythm_step(profile,minutes,end,false)
				p["rhythm"] = snapshot
				if p["id"]!="you": Form.record_dm_warmup_at(profile,end,minutes,0)
				if p["id"]=="you" and not s["session"].is_empty():
					var prior: Array = [0,0,0]
					if _live and _live.index==index and _live.matches(s.session):
						# The last opponent may have left after an earlier receipt.
						prior = _live.totals.get("you",prior)
					_track_rhythm(s["session"],snapshot,prior,minutes,0)
		return
	var prepared := _prepare_slice_combat(c,index,minutes,end,s)
	var packet: Dictionary=prepared["packet"]
	if _dm_measure_on_coordinator():
		var context := {"measure_route":true}
		_roll_slice_packet(packet,context)
		_commit_slice_combat(c,index,minutes,end,s,prepared,false,frontier)
		_count_dm_route(context,int(packet["events"]),false)
	else:
		_roll_slice_packet(packet)
		_commit_slice_combat(c,index,minutes,end,s,prepared,false,frontier)

# Coordinator owns all normalization and personal rhythm updates. Workers
# receive only the independent contact calculation, never a career/profile.
static func _prepare_slice_combat(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary,detached: bool=false,live_ticks: int=0,samples: Variant=null) -> Dictionary:
	var rows: Array=s["servers"][index]["rows"]
	var n := rows.size()
	var rng: RandomNumberGenerator
	var counts := {}
	var active: Dictionary = s["session"]
	var connected := not active.is_empty() and int(active.get("server",-1))==index
	var encounters := {}
	if live_ticks<=0:
		rng = RandomNumberGenerator.new()
		rng.seed = ("dm-score/%d/%d/%d"%[index,end,minutes]).hash()
		if connected: encounters = active.get("encounters",{})
	var slice_pairs := {}
	var profiles := {}
	# Live score updates are not new ELITE qualification windows. Keep
	# the old end-of-roster and partial record-sample boundaries.
	var defer_contacts := not connected and n>=3 and active.has("live_ticks") and end%WINDOW!=0
	for p in rows:
		if defer_contacts and n>=6 and int(p.get("sample_minutes",0))+minutes==WINDOW:
			defer_contacts = false
		if live_ticks<=0: counts[p["id"]] = [0,0,0]
		var profile := _row_profile(c,p)
		if not profile.is_empty():
			profiles[p["id"]] = profile
			# The detached packet can reuse the consistency just normalized here.
			var fatigue:=_refresh_power(profile,p)
			p["rhythm"] = _rhythm_step(profile,minutes,end,n>=2,live_ticks==0,fatigue,float(p["consistency"]) if detached else -1.0)
	var total_base_power := 0.0
	var fluctuating := {}
	var prefix: Array[float] = []
	var weights: Array[float] = []
	var total_weight := 0.0
	var form_samples: Variant = samples
	if not detached and _live and _live.matches(active):
		form_samples = _live.window_samples(floori(float(maxi(0,end-1))/WINDOW))
	var packed:=PackedFloat64Array()
	if SimBatch.world and not connected and live_ticks==0 and n>=2 and n<=CAPACITY:
		var shocks:=PackedFloat64Array()
		for p in rows:
			shocks.append(_window_variation(str(p["id"]),float(p.get("consistency",60.0)),end,form_samples))
		packed=SimBatch.run(rows,[SimBatch.PREPARE,shocks,"AWP"])
	if packed.size()==3*n+2:
		total_base_power=packed[-2]
		total_weight=packed[-1]
		for i in n:
			fluctuating[rows[i].id]=packed[3*i]
			weights.append(packed[3*i+1])
			prefix.append(packed[3*i+2])
	else:
		for member in rows: total_base_power+=float(member["power"])
		for p in rows:
			var shock := _window_variation(str(p["id"]),float(p.get("consistency",60.0)),end,form_samples)
			var rhythm: Dictionary = p.get("rhythm",{})
			var modifier := float(rhythm.get("modifier",0.0))
			fluctuating[p["id"]] = float(p["power"])+shock+modifier
			var focus_factor := lerpf(0.88,1.04,clampf(float(rhythm.get("focus",80.0))/100.0,0.0,1.0))
			var sniper := str(p["weapon"])=="AWP"
			var minimum := 0.35 if sniper else 0.50
			var weight := clampf(float(p.get("tempo",1.0))*clampf(1.0+shock*0.012,0.78,1.22)*focus_factor,minimum,1.75)
			weights.append(weight)
			total_weight += weight
			prefix.append(total_weight)
	if live_ticks>0:
		# Inputs only. LiveMinute opens the route with its packet RNG before
		# sampling the first tick. Neither preparation nor the view rolls it.
		if not connected or detached: return {}
		var live := {"fluctuating":fluctuating,"prefix":prefix,"weights":weights,"total_weight":total_weight}
		return {"packet":live,"profiles":profiles,"base_power":total_base_power}
	# The planner and NPC-only servers settle whole minutes with the
	# same original budget, weights and combat seed as before.
	var budget := BackgroundCadence.budget(s["servers"][index],n,total_weight,minutes)
	var ranking := {}
	var packet := {"rows":CombatKernel.detached_wave_rows(rows) if detached else rows,"fluctuating":fluctuating,"prefix":prefix,"weights":weights,"total_weight":total_weight,"events":budget.x,"rng":rng,"counts":counts,"connected":connected,"encounters":encounters,"slice_pairs":slice_pairs,"ranking":ranking}
	packet[BackgroundCadence.FRACTION] = budget.y
	if defer_contacts: packet["defer_contacts"] = true
	return {"packet":packet,"profiles":profiles,"base_power":total_base_power}

static func _roll_slice_packet(packet: Dictionary,wave_context: Dictionary={}) -> void:
	if int(packet["events"])<=0: return
	if bool(wave_context.get("measure_route",false)):
		wave_context["worker"]=OS.get_thread_caller_id()!=OS.get_main_thread_id()
	var prefix: Array[float]=packet["prefix"]
	var weights: Array[float]=packet["weights"]
	# Reuse the validated CPU kernel on isolated NPC packets. Keep the
	# existing scheduler, GPU policy and explicit opt-outs intact.
	if SimBatch.world and not CombatKernel.native_dm_enabled and not packet.connected and OS.get_environment("NR_ENABLE_NATIVE_DM")!="0" and CombatKernel.native_available():
		if CombatKernel._try_native(packet.rows,packet.fluctuating,prefix,weights,packet.total_weight,packet.events,packet.rng,packet.counts,packet.ranking,WEAPON_POWER,wave_context): return
	CombatKernel.roll(packet["rows"],packet["fluctuating"],prefix,weights,float(packet["total_weight"]),int(packet["events"]),packet.get("rng"),packet["counts"],bool(packet["connected"]),packet["encounters"],packet["slice_pairs"],packet["ranking"],WEAPON_POWER,wave_context,packet.get("journey"))

# One fixed roster per settled slice. ELITE counts time in paid training,
# not personal kills: a participant can move for a whole slice without
# meeting anyone. Clip to the arrival of the host, third distinct player
# and each member. Never count empty seats, aliases or queue entries.
static func _arena_credit_starts(rows: Array,profiles: Dictionary,start: int,until: int) -> Dictionary:
	if until<=start or rows.size()<3 or not profiles.has("you"): return {}
	var starts := {}
	var arrivals: Array[int] = []
	for row in rows:
		var id := str(row.get("id",""))
		if id.is_empty() or starts.has(id) or not profiles.has(id): continue
		var person: Dictionary = profiles[id]
		if id!="you":
			if str(person.get("id",""))!=id or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): continue
			if bool(person.get("retired",false)) or person.has("retired_day"): continue
		var joined := maxi(start,int(row.get("joined_at",start)))
		if joined>=until: continue
		starts[id] = joined
		arrivals.append(joined)
	if arrivals.size()<3 or not starts.has("you"): return {}
	arrivals.sort()
	var ready := maxi(arrivals[2],int(starts["you"]))
	for id in starts:
		starts[id] = maxi(ready,int(starts[id]))
	return starts

# Publication retains server and participant order, including all ranking,
# equipment, practice, condition, market drops and historical records.
static func _commit_slice_combat(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary,prepared: Dictionary,detached: bool=false,frontier: ScopePruneFrontier=null) -> void:
	var rows: Array=s["servers"][index]["rows"]
	var n := rows.size()
	var packet: Dictionary=prepared["packet"]
	if packet.has(BackgroundCadence.FRACTION):
		s["servers"][index][BackgroundCadence.FRACTION] = packet[BackgroundCadence.FRACTION]
	if detached:
		var rolled: Array=packet["rows"]
		for i in range(n):
			for key in ["death_streak","worst_streak"]:
				if rolled[i].has(key): rows[i][key]=rolled[i][key]
	var counts: Dictionary=packet["counts"]
	var ranking: Dictionary=packet["ranking"]
	var profiles: Dictionary=prepared["profiles"]
	var total_base_power:=float(prepared["base_power"])
	var connected:=bool(packet["connected"])
	var active: Dictionary=s["session"]
	var encounters: Dictionary=packet["encounters"]
	var slice_pairs: Dictionary=packet["slice_pairs"]
	var combat_day := floori(float(maxi(0,end-1))/1440.0)+1
	var arena := connected and not detached
	var posted := bool(packet.get("posted",false))
	var credit_starts := {}
	var credit_until := end
	var npc_start := end-minutes
	var npc_contacts := {}
	var defer_contacts := bool(packet.get("defer_contacts",false))
	if not connected and n>=3:
		var server: Dictionary = s["servers"][index]
		var pending := BackgroundCadence.take_window(server,npc_start,WINDOW)
		if not pending.is_empty():
			npc_start = int(pending["start"])
			npc_contacts = pending["contacts"]
		if defer_contacts:
			server[BackgroundCadence.WINDOW_KEY] = {"start":npc_start,"end":end,"contacts":npc_contacts}
	if connected and not posted:
		DuelStats.observe_slice(active,rows,slice_pairs,combat_day)
	if arena:
		# Snapshot before _track_rhythm advances the human's timeline. All
		# members see the same interval regardless of their row order.
		var charged := clampi(int(active.get("minutes",0))-int(active.get("timeline_minutes",0)),0,minutes)
		credit_until = end-minutes+charged
		if not posted or _live.occupancy>=3:
			credit_starts = _arena_credit_starts(rows,profiles,end-minutes,credit_until)
	if detached and not connected and n>=6 and n<=CAPACITY and s["record_scopes"].size()+n>RECORD_SCOPE_CAP:
		frontier = ScopePruneFrontier.new()
	var ledger:=PackedFloat64Array()
	if SimBatch.world and not connected and not posted and n<=CAPACITY:
		var args: Array=[SimBatch.SETTLE,counts,minutes,WINDOW,total_base_power]
		if SimBatch.updates and detached:
			args.append(s["npc_totals"])
			if SimBatch.clock_batches and s.get("profile_days") is Dictionary:
				args.append(s.profile_days)
				args.append(str(combat_day))
		ledger=SimBatch.run(rows,args)
	var stride:=22 if ledger.size()==22*n else (18 if ledger.size()==18*n else 10)
	var compiled:=ledger.size()==stride*n
	var offset:=-stride
	var loads:=PackedFloat64Array()
	if compiled and detached and SimBatch.clock_batches and n>=3 and minutes==15 and STEP==3 and Form.STRAIN_MAX==60.0:
		loads=SimBatch.run(rows,[SimBatch.DM_LOAD,profiles,combat_day,minutes,NPC_DM_LIMIT])
	var load_offset:=-14
	var publication:=CareerDM.Publication.new() if detached and not connected else null
	for p in rows:
		load_offset+=14
		offset+=stride
		if posted and not _live.full(p.id):
			_reset_sample(p)
			continue
		var count: Array = counts[p["id"]]
		var opposing := ledger[offset] if compiled else (total_base_power-float(p["power"]))/float(n-1)
		var fresh: Array = [0,0,0] if posted else count
		var record: Dictionary = p
		if posted and p.id=="you" and _live.practiced.size()>1:
			record = p.duplicate(false)
			record.weapon = _live.setup().weapon
		_record_npc_combat(s,record,fresh,minutes,combat_day,ledger,offset+10 if stride>=18 else -1)
		if stride==22 and ledger[offset+18]>=0:
			var entry:=DailyProfile.bucket(s,p.id,combat_day)
			var values: Array=entry.weapons[record.weapon]
			for k in 4: values[k]=int(ledger[offset+18+k])
		else:
			DailyProfile.dm(s,str(p["id"]),combat_day,str(record["weapon"]),fresh,minutes)
		if p["id"]!="you" or connected:
			var rank_sample: Array=ranking.get(p["id"],_RANK_NO_CONTACTS if int(count[0])+int(count[1])==0 else _EMPTY_ROWS)
			var eligible: bool = (not posted or _live.occupancy>=6) and not Moderation.banned(c,str(p["id"]),combat_day)
			CareerDM.record(s,record,str(MAPS[index]),combat_day,minutes,count,n,opposing,rank_sample,eligible,posted,publication)
		if compiled:
			p.k=int(ledger[offset+4])
			p.d=int(ledger[offset+6])
			p.hs=int(ledger[offset+8])
			if ledger[offset+1]>0:
				p.sample_minutes=int(ledger[offset+1])
				p.sample_density=int(ledger[offset+2])
				p.sample_opposition=ledger[offset+3]
				p.sample_k=int(ledger[offset+5])
				p.sample_d=int(ledger[offset+7])
				p.sample_hs=int(ledger[offset+9])
				if p.sample_minutes==WINDOW:
					_score(c,p,index,end,s,frontier)
					_reset_sample(p)
			else:
				_reset_sample(p)
		else:
			if not posted:
				for i in range(3):
					var key: String = _COMBAT_COUNTERS[i]
					p[key] = int(p[key])+int(count[i])
			if connected or bool(p.get("sample_arena",false)): _set_record_pace(p,arena) # Includes new arrivals after a roster change.
			var comparable: bool = not posted or (_live.occupancy>=6 and (p.id!="you" or _live.practiced.size()==1))
			if comparable and n>=6 and int(p["sample_minutes"])+minutes<=WINDOW:
				p["sample_minutes"] = int(p["sample_minutes"])+minutes
				p["sample_density"] = int(p.get("sample_density",0))+n*minutes
				# Comparable conditions include actual mean opponent power, not Elo.
				p["sample_opposition"] = float(p.get("sample_opposition",0.0))+opposing*minutes
				p["sample_k"] = int(p["sample_k"])+int(count[0])
				p["sample_d"] = int(p["sample_d"])+int(count[1])
				p["sample_hs"] = int(p["sample_hs"])+int(count[2])
				if int(p["sample_minutes"])==WINDOW:
					_score(c,p,index,end,s,frontier)
					_reset_sample(p)
			else:
				_reset_sample(p)
		if p["id"]=="you" and connected:
			var by_weapon: Dictionary = active.get("weapon_stats",{})
			var weapon := str(p["weapon"])
			var weapon_stat: Dictionary = by_weapon.get(weapon,{"k":0,"d":0,"hs":0,"minutes":0})
			for i in range(3):
				var key: String = _COMBAT_COUNTERS[i]
				weapon_stat[key] = int(weapon_stat[key])+int(fresh[i])
			by_weapon[weapon] = weapon_stat
			active["weapon_stats"] = by_weapon
			active["k"] = p["k"]
			active["d"] = p["d"]
			active["hs"] = p["hs"]
			if p.get("rhythm") is Dictionary:
				_track_rhythm(active,p["rhythm"],count,minutes,n-1)
			if credit_starts.has("you"):
				Drops.credit(c,s,int(credit_starts["you"]),credit_until,str(MAPS[index]))
		elif profiles.has(p["id"]):
			var profile: Dictionary = profiles[p["id"]]
			# _npc_load normalizes development before training and records
			# the final skill/history. Reuse it only within this synchronous
			# NPC publication. Legacy/special profiles keep their migrations.
			var reuse: bool=(detached and n>=3 and npc_minutes(profile,combat_day)<NPC_DM_LIMIT
				and not Special.is_identity(str(p["id"])) and not profile.has("day")
				and not profile.has("pro_career") and not Activity.Athlete.is_athlete(profile))
			var condition:=_npc_load(profile,str(p["weapon"]),str(p["style"]),combat_day,minutes,n-1,loads,load_offset if loads.size()==14*n else -1)
			var trained_data: Variant=profile.get("development") if reuse else null
			# Same requirement as train_step: two or more opponents for effective warm-up.
			Form.record_dm_warmup_at(profile,end,minutes,minutes if n>=3 else 0,condition)
			if not connected and n>=3:
				var touched := int(count[0])+int(count[1])>0
				var owner_id := str(p["id"])
				if defer_contacts:
					if touched: npc_contacts[owner_id] = true
				elif touched or npc_contacts.get(owner_id,false)==true:
					Drops.credit_npc(c,profile,maxi(npc_start,int(p.get("joined_at",npc_start))),end)
			elif arena and credit_starts.has(p["id"]):
				Drops.credit_npc(c,profile,int(credit_starts[p["id"]]),credit_until)
			_refresh_power(profile,p,condition,trained_data)
	if connected:
		active["encounters"] = encounters

# Exact cumulative combat totals, independent of the bounded comparison
# windows. Track each simulated slice exactly once, never on a UI refresh.
static func _record_npc_combat(s: Dictionary,p: Dictionary,count: Array,minutes: int,day: int,sums: PackedFloat64Array=PackedFloat64Array(),start: int=-1) -> void:
	var id := str(p["id"])
	if id=="you" or minutes<0 or (minutes==0 and int(count[0])+int(count[1])==0): return
	var totals: Dictionary = s["npc_totals"]
	if start>=0 and sums[start]>=0:
		var existing: Dictionary=totals[id]
		var gun: Dictionary=existing["weapons"][p["weapon"]]
		existing["k"]=int(sums[start+2])
		gun["k"]=int(sums[start+3])
		existing["d"]=int(sums[start+4])
		gun["d"]=int(sums[start+5])
		existing["hs"]=int(sums[start+6])
		gun["hs"]=int(sums[start+7])
		existing["minutes"]=int(sums[start])
		gun["minutes"]=int(sums[start+1])
		return
	var total: Dictionary = totals[id] if totals.has(id) else {"since":day,"minutes":0,"k":0,"d":0,"hs":0,"weapons":{}}
	var weapon := str(p["weapon"])
	var weapons: Dictionary = total["weapons"]
	var weapon_totals: Dictionary = weapons[weapon] if weapons.has(weapon) else {"minutes":0,"k":0,"d":0,"hs":0}
	for i in range(3):
		var key: String = _COMBAT_COUNTERS[i]
		total[key] = int(total[key])+int(count[i])
		weapon_totals[key] = int(weapon_totals[key])+int(count[i])
	total["minutes"] = int(total["minutes"])+minutes
	weapon_totals["minutes"] = int(weapon_totals["minutes"])+minutes
	total["weapons"][weapon] = weapon_totals
	totals[id] = total

static func _reset_sample(p: Dictionary) -> void:
	for key in _SAMPLE_COUNTERS:
		p[key] = 0

# During a live session, other servers publish actual results alongside
# each completed calendar minute. Outside live play retain fast 15-minute
# batching. Foreground membership, not rendering or TAB, selects the path.
# Private generation and bounded cooperative waves. Every eligible server
# fits one original slice. No connected human, aliases, overlapping owners
# or partial sample boundaries may enter those worker packets.
static func _prepare_independent_dm_wave(c: Dictionary,s: Dictionary,stop: int,flexible: bool=false,samples: Variant=null,pipeline: bool=false) -> Dictionary:
	var seen: Dictionary={}
	var durations: Array[int]=[]
	var eligible: Array[bool]=[]
	var players: Array=c.get("faceit_players",[])
	for index in range(MAPS.size()):
		var server: Dictionary=s["servers"][index]
		var duration := clampi(stop-int(server["last"]),0,WINDOW)
		var rows: Array=server["rows"]
		# At most three normal server packets, each bounded by the existing
		# 20-seat/15-minute model. Legacy oversized rosters are not cropped;
		# they keep the original ordered serial fallback.
		if rows.size()>CAPACITY or (not flexible and (duration<=0 or rows.size()<6)): return {}
		var single_slice:=duration>0 and rows.size()>=2
		for row in rows:
			if not row is Dictionary: return {}
			var id:=str(row.get("id",""))
			var slot:=int(row.get("slot",-1))
			if not id.begins_with("npc_") or id.begins_with("npc_alt_") or seen.has(id) or slot<0 or slot>=players.size() or str(players[slot].get("id",""))!=id: return {}
			if rows.size()>=6 and WINDOW-clampi(int(row.get("sample_minutes",0)),0,WINDOW-1)<duration:
				if not flexible: return {}
				single_slice=false
			seen[id]=true
		durations.append(duration)
		eligible.append(single_slice)
	# Validate every participant before preparing any mutable profile input.
	# A split/empty server cannot disqualify an unrelated populated server.
	if not eligible.has(true): return {}
	var prepared: Array[Dictionary]=[]
	var packets: Array[Dictionary]=[]
	for index in range(MAPS.size()):
		if not eligible[index]:
			prepared.append({})
			continue
		var job := _prepare_slice_combat(c,index,durations[index],stop,s,true,0,samples)
		prepared.append(job)
		packets.append(job["packet"])
		if pipeline:
			# Capture only the detached packet, never the job's live profiles.
			var packet: Dictionary=job["packet"]
			var context: Dictionary={"measure_route":true} if _dm_measure_on_coordinator() else {}
			var roll:=func(_i: int): _roll_slice_packet(packet,context)
			job["context"]=context
			job["handle"]=Scheduler.begin_cooperative(roll,1,1,Scheduler.WORLD,"Independent NPC DM combat")
	return {"durations":durations,"prepared":prepared,"packets":packets}

static func _publish_independent_dm_wave(c: Dictionary,s: Dictionary,stop: int,wave: Dictionary) -> void:
	var durations: Array=wave["durations"]
	var prepared: Array=wave["prepared"]
	for index in range(MAPS.size()):
		if int(durations[index])<=0: continue
		if prepared[index].is_empty():
			# Preserve the original split logic for ineligible server windows.
			_simulate(c,index,durations[index],stop,s)
		else:
			_commit_slice_combat(c,index,durations[index],stop,s,prepared[index],true)
		s["servers"][index]["last"]=stop


static func _generation_dm_wave(c: Dictionary,s: Dictionary,stop: int) -> bool:
	if not bool(c.get("_world_generation_active",false)) or not Scheduler.generation_coordinator() or Scheduler.capacity(true)<2 or not s["session"].is_empty() or (CombatKernel.native_dm_enabled and not CombatKernel.cuda_wave_enabled()): return false
	var wave:=_prepare_independent_dm_wave(c,s,stop)
	if wave.is_empty(): return false
	var packets: Array=wave["packets"]
	var contexts: Array=[]
	if CombatKernel.cuda_wave_enabled(): contexts=CombatKernel.prepare_cuda_wave(packets)
	var execute := func(i: int): _roll_slice_packet(packets[i],contexts[i] if contexts.size()==packets.size() else {})
	Scheduler.run_sync(execute,packets.size(),Scheduler.capacity(true),Scheduler.GENERATION,"Independent NPC DM combat",SimBatch.world)
	if not contexts.is_empty(): CombatKernel.observe_cuda_wave(contexts)
	_publish_independent_dm_wave(c,s,stop,wave)
	return true

static func advance(c: Dictionary,start: int,minutes: int,excluded: Array = [],dispatch: Variant = null) -> Array:
	var s := state(c)
	var occupied := {}
	var cursor := start
	var end := start+maxi(0,minutes)
	while cursor<end:
		sync(c,cursor,excluded,true,dispatch)
		occupied.merge(s["ids"])
		var boundary := (floori(float(cursor)/WINDOW)+1)*WINDOW
		var stop := mini(end,boundary)
		if stop==boundary and _generation_dm_wave(c,s,stop):
			cursor=stop
			continue
		for index in range(MAPS.size()):
			var server: Dictionary = s["servers"][index]
			var playing: bool = not s["session"].is_empty() and int(s["session"]["server"])==index
			if stop==boundary or playing or s["session"].has("live_ticks"):
				var duration := clampi(stop-int(server["last"]),0,WINDOW)
				if duration<=0: continue
				_simulate(c,index,duration,stop,s)
				server["last"]=stop
		cursor=stop
	if end%WINDOW==0:
		sync(c,end,excluded,true,dispatch)
	occupied.merge(s["ids"])
	return occupied.keys()


# Server N rolls while the coordinator prepares N+1. Commit in map order,
# overlapping later rolls with earlier publication. Even on pause or close
# every submitted handle must be joined before the calendar can resume.
static func _finish_idle_wave(c: Dictionary,s: Dictionary,stop: int,wave: Dictionary,tree: SceneTree,settled: Dictionary) -> void:
	var measure:=_dm_measure_on_coordinator()
	if measure:
		_dm_route_totals["pool_waves"]=int(_dm_route_totals.get("pool_waves",0))+1
		_dm_route_totals["max_jobs_per_wave"]=maxi(int(_dm_route_totals.get("max_jobs_per_wave",0)),wave["packets"].size())
	# Leave room for one complete server. The renderer gets a turn
	# after preparation and between expensive publications.
	for index in range(MAPS.size()):
		var duration: int=wave["durations"][index]
		if duration<=0: continue
		var job: Dictionary=wave["prepared"][index]
		if not job.is_empty():
			var wait_start:=Time.get_ticks_usec() if measure else 0
			await Scheduler.finish_cooperative(job["handle"],tree)
			_record_time("join_us",wait_start)
			if measure: _count_dm_route(job["context"],int(job["packet"]["events"]),true)
		var publish_start:=Time.get_ticks_usec()
		if job.is_empty():
			_simulate(c,index,duration,stop,s)
		else:
			_commit_slice_combat(c,index,duration,stop,s,job,true)
			for id in job["profiles"]:
				settled[id]=job["profiles"][id].get("development")
		if measure: _record_time("serial_us" if job.is_empty() else "publish_us",publish_start)
		s["servers"][index]["last"]=stop
		# As in the serial path, yield only between complete servers.
		if Time.get_ticks_usec()-publish_start>=4000:
			await tree.process_frame

# Independent script-combat waves use the common CPU pool during gameplay.
# Native/CUDA remains opt-in; callers without a calendar boundary stay synchronous.
static func _cooperative_dm_wave(c: Dictionary,s: Dictionary,stop: int,tree: SceneTree,samples: Variant=null,settled: Dictionary={}) -> bool:
	# Native CPU and CUDA are independent routes. advance_cooperative has
	# already required explicit opt-in for native DM pools; unavailable
	# CUDA must not disable that CPU experiment. Both use the same frozen
	# full-slice admission checks and original ordered commit.
	if Scheduler.capacity()<2 or not s["session"].is_empty():
		if _dm_measure_on_coordinator():
			_dm_route_totals["fallback"]="capacity" if Scheduler.capacity()<2 else "session"
		return false
	var prepare_us:=Time.get_ticks_usec()
	var pipeline:=samples!=null and not CombatKernel.native_dm_enabled
	var wave:=_prepare_independent_dm_wave(c,s,stop,not CombatKernel.native_dm_enabled,samples,pipeline)
	if _dm_measure_on_coordinator(): _record_time("prepare_us",prepare_us)
	if wave.is_empty():
		if _dm_measure_on_coordinator(): _dm_route_totals["fallback"]="roster"
		return false
	var packets: Array=wave["packets"]
	if pipeline:
		if _dm_measure_on_coordinator():
			_dm_route_totals["idle_waves"]=int(_dm_route_totals.get("idle_waves",0))+1
		if Time.get_ticks_usec()-prepare_us>=4000:
			await tree.process_frame
		await _finish_idle_wave(c,s,stop,wave,tree,settled)
		return true
	var contexts: Array=[]
	if CombatKernel.cuda_wave_enabled():
		var prepare:=func(_i: int): contexts.append_array(CombatKernel.prepare_cuda_wave(packets))
		await Scheduler.run_cooperative(prepare,1,1,tree,Scheduler.WORLD,"DM CUDA packet preparation")
	var cuda_contexts := not contexts.is_empty()
	var measure := _dm_measure_on_coordinator()
	if measure:
		if contexts.is_empty():
			for _i in range(packets.size()): contexts.append({})
		for context: Dictionary in contexts: context["measure_route"]=true
	var execute:=func(i: int): _roll_slice_packet(packets[i],contexts[i] if contexts.size()==packets.size() else {})
	var join_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
	await Scheduler.run_cooperative(execute,packets.size(),mini(packets.size(),Scheduler.capacity()),tree,Scheduler.WORLD,"Independent NPC DM combat")
	_record_time("join_us",join_us)
	if cuda_contexts:
		await Scheduler.run_cooperative(func(_i: int): CombatKernel.observe_cuda_wave(contexts),1,1,tree,Scheduler.BACKGROUND,"DM reference wave")
	var publish_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
	_publish_independent_dm_wave(c,s,stop,wave)
	_record_time("publish_us",publish_us)
	if measure:
		_dm_route_totals["pool_waves"]=int(_dm_route_totals.get("pool_waves",0))+1
		_dm_route_totals["max_jobs_per_wave"]=maxi(int(_dm_route_totals.get("max_jobs_per_wave",0)),packets.size())
		for i in range(packets.size()):
			_count_dm_route(contexts[i],int(packets[i]["events"]),true)
	return true

static func advance_cooperative(c: Dictionary,start: int,minutes: int,excluded: Array,tree: SceneTree,dispatch: Variant = null) -> Array:
	if tree==null or OS.get_thread_caller_id()!=OS.get_main_thread_id() or not c.has("_calendar_checkpoint_inflight"):
		return advance(c,start,minutes,excluded)
	var s := state(c)
	var occupied := {}
	var cursor := start
	# The existing wave admission proves unique physical owners, full slices,
	# and no connected human. Native/CUDA needs its separate experimental gate.
	var parallel_setting:=OS.get_environment("NR_ENABLE_PARALLEL_DM")
	var allow_parallel:=parallel_setting!="0" and (not CombatKernel.native_dm_enabled or parallel_setting=="1")
	var budget_started:=Time.get_ticks_usec()
	var roster_tree:=tree if dispatch!=null and dispatch.idle_dm else null
	# Identity guards for the immediate roster refresh only. No cached
	# attribute values or availability decisions survive a calendar step.
	var settled: Dictionary={}
	var end := start+maxi(0,minutes)
	while cursor<end:
		var sync_start_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
		await _sync_roster(c,cursor,excluded,true,dispatch,roster_tree,settled)
		settled.clear()
		_record_time("sync_start_us",sync_start_us)
		occupied.merge(s["ids"])
		var boundary := (floori(float(cursor)/WINDOW)+1)*WINDOW
		var stop := mini(end,boundary)
		# Prepare one server per earlier clock tick. Only the identity-seeded
		# draw is reusable. The actual slice rechecks consistency and roster.
		if stop<boundary and allow_parallel and dispatch!=null and dispatch.idle_dm and s["session"].is_empty():
			var schedule = dispatch.aim
			if schedule.dm_sample_end!=boundary:
				schedule.dm_sample_end=boundary
				schedule.dm_sample_index=0
				schedule.dm_samples.clear()
			if schedule.dm_sample_index<MAPS.size():
				var rows: Array=s["servers"][schedule.dm_sample_index]["rows"]
				schedule.dm_sample_index+=1
				if rows.size()<=CAPACITY:
					for member in rows:
						_window_variation(str(member["id"]),float(member.get("consistency",60.0)),boundary,schedule.dm_samples)
		if stop==boundary and not allow_parallel and _dm_measure_on_coordinator():
			_dm_route_totals["fallback"]="disabled" if parallel_setting=="0" else "native"
		if stop==boundary and allow_parallel:
			var started:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
			var samples: Variant=null
			if dispatch!=null and dispatch.idle_dm:
				# Resume directly on a boundary even without earlier warm-up ticks.
				samples=dispatch.aim.dm_samples if dispatch.aim.dm_sample_end==stop else {}
			var pooled:=await _cooperative_dm_wave(c,s,stop,tree,samples,settled)
			_record_time("wave_us",started)
			if pooled:
				cursor=stop
				continue
		for index in range(MAPS.size()):
			var server: Dictionary = s["servers"][index]
			var playing: bool = not s["session"].is_empty() and int(s["session"]["server"])==index
			if stop==boundary or playing or s["session"].has("live_ticks"):
				var duration := clampi(stop-int(server["last"]),0,WINDOW)
				if duration<=0: continue
				var serial_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
				_simulate(c,index,duration,stop,s)
				_record_time("serial_us",serial_us)
				server["last"] = stop
				# Default/native/connected paths retain exact combat and settlement.
				# Do not leave a half-settled server or drop any combat window.
				if Time.get_ticks_usec()-budget_started>=4000:
					await tree.process_frame
					budget_started=Time.get_ticks_usec()
		cursor = stop
	if end%WINDOW==0:
		var sync_end_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
		await _sync_roster(c,end,excluded,true,dispatch,roster_tree,settled)
		_record_time("sync_end_us",sync_end_us)
	occupied.merge(s["ids"])
	return occupied.keys()

static func train_step(c: Dictionary) -> bool:
	var s := state(c)
	var active: Dictionary = s["session"]
	if active.is_empty() or active.has("live_ticks") or not reason(c).is_empty():
		return false
	var server: Dictionary = s["servers"][int(active["server"])]
	var opponents: int = server["rows"].size()-1
	Calendar.add_energy(c,-1)
	active["energy"] = int(active["energy"])+1
	active["minutes"] = int(active["minutes"])+STEP
	if opponents>=2:
		active["combat_minutes"] = int(active.get("combat_minutes",0))+STEP
		if active["weapon"]=="AK-47" and active["style"]=="TAP":
			active["opening_drill_minutes"] = int(active.get("opening_drill_minutes",0))+STEP
	var by_weapon: Dictionary = active.get("weapon_stats",{})
	var weapon := str(active["weapon"])
	var weapon_stat: Dictionary = by_weapon.get(weapon,{"k":0,"d":0,"hs":0,"minutes":0})
	weapon_stat["minutes"] = int(weapon_stat["minutes"])+STEP
	by_weapon[weapon] = weapon_stat
	active["weapon_stats"] = by_weapon
	var form := Form.ensure(c)
	_dm_condition_load(form,STEP)
	if opponents>=2:
		var gains := Attributes.practice_dm(c,_focus_read(str(active["weapon"]),str(active["style"])),clampf(float(opponents)/10.0,0.65,1.0))
		for key in gains:
			active["gain"][key] = float(active["gain"].get(key,0.0))+float(gains[key])
	for p in server["rows"]:
		if p["id"]=="you":
			p["power"] = power(c,str(active["weapon"]),str(active["style"]))
	return true

static func finish(c: Dictionary) -> Dictionary:
	var s := state(c)
	var active: Dictionary = s["session"]
	if active.is_empty():
		return {}
	if _live and _live.matches(active):
		_live.flush_pending.call(c)
		_live = null
	DMRoute.stop(active)
	if active.has("live_ticks"):
		active["elapsed_seconds"] = float(active.get("elapsed_ticks",0))/float(Trail.HZ)
		for key in ["live_ticks","spent","queued_setup"]: active.erase(key)
	var index := int(active.get("server",-1))
	if index>=0 and index<MAPS.size():
		var rows: Array = s["servers"][index]["rows"]
		for i in range(rows.size()-1,-1,-1):
			if not rows[i] is Dictionary or str(rows[i].get("id",""))=="you":
				rows.remove_at(i)
			else:
				_set_record_pace(rows[i],false)
	if int(active.get("minutes",0))>0 or int(active.get("elapsed_ticks",0))>0:
		active["map"] = Maps.history_label(active)
		Progress.record_session(s,active,int(c.get("day",1)))
		_update_personal(s,active)
		DuelStats.finish(s,active)
		# Aggregate analytics are persisted once, not copied into every history row.
		for key in ["rival_pairs","rival_names","opponent_types","classified_duels","analytics_since","opponent_analysis_months","analytics_monthly_since"]: active.erase(key)
		if int(active.get("minutes",0))>0:
			Form.record_dm_warmup(c,int(active.get("minutes",0)),int(active.get("combat_minutes",0)))
			_credit_program(c,active)
		if int(active.get("minutes",0))>=15:
			Rules.record_dm_encounters(c,active.get("encounters",{}))
		if active.has("dm_report"):
			SessionReport.seal(active,c,Form.RoundV4.warmup_bonus(c.get("condition",{}),Form.dm_clock(c)),Attributes.DAILY_PRACTICE_LIMIT)
		s["last_session"] = active.duplicate(true)
		s["history"].push_front(active.duplicate(true))
		while s["history"].size()>20:
			s["history"].pop_back()
		var length := "%d мин"%int(active.get("minutes",0))
		if active.has("elapsed_seconds"):
			length = "%d:%02d"%[int(active.minutes),int(active.elapsed_seconds)%60]
			var tenth := int(active.get("elapsed_ticks",0))%Trail.HZ
			if tenth>0: length += ","+str(tenth)
		Calendar.record(c,"DEATHMATCH",str(active.get("start","")),"%s · %d/%d"%[length,int(active.get("k",0)),int(active.get("d",0))])
	s["session"] = {}
	_reindex(s)
	return active

# Lifetime totals are exact for new sessions. Older saves can recover only
# the most recent sessions they actually retained, never invent missing history.
static func opponent_analysis(c: Dictionary,period_key: String = "ALL") -> Dictionary:
	return DuelStats.period(state(c),period_key)

static func opponent_analysis_months(c: Dictionary) -> Array:
	return DuelStats.month_keys(state(c))

static func rivalries(c: Dictionary) -> Dictionary:
	return state(c).get("rivalries",{})

static func personal(c: Dictionary) -> Dictionary:
	var s := state(c)
	if not s.get("personal") is Dictionary:
		s["personal"] = {"sessions":0,"minutes":0,"k":0,"d":0,"hs":0,"energy":0,"gain":{}}
		for session in Schema.dictionary_rows(s["history"]):
			_update_personal(s,session)
	return s["personal"]

static func _update_personal(s: Dictionary,session: Dictionary) -> void:
	if not s.get("personal") is Dictionary:
		s["personal"] = {"sessions":0,"minutes":0,"k":0,"d":0,"hs":0,"energy":0,"gain":{}}
		for old in Schema.dictionary_rows(s["history"]):
			_update_personal(s,old)
	var total: Dictionary = s["personal"]
	total["sessions"] = int(total.get("sessions",0))+1
	SessionClock.account(total,session)
	if session.has("elapsed_ticks"):
		total["live_elapsed_ticks"] = int(total.get("live_elapsed_ticks",0))+int(session.elapsed_ticks)
	for key in ["minutes","k","d","hs","energy"]:
		total[key] = int(total.get(key,0))+int(session.get(key,0))
	for key in session.get("gain",{}):
		total["gain"][key] = float(total["gain"].get(key,0.0))+float(session["gain"][key])

# Exact loadout splits are only available for newly recorded sessions.
# Legacy sessions retain their aggregate scoreboard; don't invent a split.
static func weapon_history(c: Dictionary) -> Dictionary:
	var totals := {}
	for session in Schema.dictionary_rows(state(c)["history"]):
		if not session.get("weapon_stats") is Dictionary:
			continue
		for weapon in session["weapon_stats"]:
			if not session["weapon_stats"][weapon] is Dictionary:
				continue
			var stat: Dictionary = totals.get(weapon,{"k":0,"d":0,"hs":0,"minutes":0})
			var row_stat: Dictionary = session["weapon_stats"][weapon]
			for key in ["k","d","hs","minutes"]:
				stat[key] = int(stat[key])+int(row_stat.get(key,0))
			SessionClock.account_split(stat,session,row_stat)
			totals[weapon] = stat
	return totals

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

static func _window_totals(rows: Array) -> Dictionary:
	return Comparison.totals(rows,WINDOW)

static func comparison(c: Dictionary,id: String,arena: bool = false) -> Dictionary:
	var samples: Dictionary = record_book(state(c),arena)["comparison_samples"]
	return Comparison.compare(samples,id,int(c.get("day",1)),WEAPONS,WINDOW)

# Coaching is opt-in and based only on analyzed FACEIT round ledgers.
# One program: three short first-shot drills, then reviewed real matches.
static func start_program(c: Dictionary,report: Dictionary) -> bool:
	var s := state(c)
	var previous: Dictionary = s["program"]
	if not previous.is_empty() and str(previous.get("status","")) in ["TRAINING","REVIEW"]:
		return true
	var match_number := int(c.get("matches",0))
	if not previous.is_empty() and int(previous.get("match",-1))>=match_number:
		return false
	var suggested := false
	for rec in report.get("recommendations",[]):
		if rec is Dictionary and rec.get("reason","")=="opening_loss":
			suggested = true
	if not suggested or int(report.get("valid",0))<12:
		return false
	var metrics: Dictionary = report.get("metrics",{})
	var wins := int(metrics.get("opening_win",0))
	var losses := int(metrics.get("opening_loss",0))
	if wins+losses<4:
		return false
	s["program"] = {"status":"TRAINING","match":match_number,"start_day":int(c.get("day",1)),"sessions":0,"last_session_day":-1,"baseline_w":wins,"baseline_l":losses,"review_matches":0,"review_w":0,"review_l":0}
	return true

static func _credit_program(c: Dictionary,active: Dictionary) -> void:
	var p: Dictionary = state(c)["program"]
	if p.get("status","")!="TRAINING":
		return
	var day := int(c.get("day",1))
	# One decision per settled visit. Old history and completed programs are not re-scored.
	var result := "CREDITED"
	if day==int(p.get("last_session_day",-1)):
		result = "ALREADY"
	elif int(active.get("minutes",0))>OPENING_MAX:
		result = "LONG"
	elif int(active.get("opening_drill_minutes",0))<OPENING_REQUIRED:
		result = "SHORT"
	else:
		p["sessions"] = mini(OPENING_DAYS,int(p.get("sessions",0))+1)
		p["last_session_day"] = day
		if int(p["sessions"])>=OPENING_DAYS:
			p["status"] = "REVIEW"
	active["opening_result"] = {
		"state":result,"day":day,"days":int(p.get("sessions",0)),
		"goal":OPENING_DAYS,"required":OPENING_REQUIRED,"limit":OPENING_MAX
	}

static func review_program(c: Dictionary,report: Dictionary) -> void:
	var p: Dictionary = state(c)["program"]
	var number := int(c.get("matches",0))
	if p.get("status","")!="REVIEW" or int(report.get("valid",0))<12 or int(p.get("last_review_match",-1))>=number:
		return
	if int(report.get("valid",0))*5<int(report.get("total",0))*4:
		return
	var m: Dictionary = report.get("metrics",{})
	p["last_review_match"] = number
	p["review_matches"] = int(p.get("review_matches",0))+1
	p["review_w"] = int(p.get("review_w",0))+int(m.get("opening_win",0))
	p["review_l"] = int(p.get("review_l",0))+int(m.get("opening_loss",0))
	if int(p["review_matches"])>=3 and int(p["review_w"])+int(p["review_l"])>=12:
		p["status"] = "COMPLETE"
