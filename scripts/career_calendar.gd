extends RefCounted
const Battle=preload("res://scripts/streamers_battle.gd")
const Housing = preload("res://scripts/housing.gd")
const SimBatch=preload("res://scripts/simulation_batches.gd")
const RosterLookup=preload("res://scripts/roster_lookup.gd")
const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const PersonalNewsData = preload("res://scripts/personal_news_data.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Mail = preload("res://scripts/player_mail.gd")

const ContractData = preload("res://scripts/career_contract_data.gd")
const Schema = preload("res://scripts/save_schema.gd")

const World = preload("res://scripts/faceit_world.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const AgingRoles = preload("res://scripts/role_system.gd")
const Form = preload("res://scripts/player_form.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const AmateurCircuit = preload("res://scripts/amateur_circuit.gd")
const TeamLife = preload("res://scripts/team_life.gd")
const LifeTime = preload("res://scripts/life_activity_time.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Awards = preload("res://scripts/annual_awards.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const DM = preload("res://scripts/cybershoke.gd")
const MORNING := 480
const NIGHT := 1380
const CUP_TIME := 1080
const MIX_WARNING := CUP_TIME-60
const Ballot = preload("res://scripts/mix_ballot.gd")
const AIM_WARMUP_MINUTES := Aim.Activity.AIM_WARMUP
const AIM_ROUND_MINUTES := Aim.Activity.AIM_ROUND
const AIM_MINUTES := AIM_WARMUP_MINUTES + 13*AIM_ROUND_MINUTES
const AIM_MAX_MINUTES := AIM_WARMUP_MINUTES + 25*AIM_ROUND_MINUTES
const AIM_ENERGY := 8
const MAX_AIM := 6
# Two full cup paths may require eleven maps in one day (5 + 6).
const MAX_AIM_CUP := 11
const TRAIN_MINUTES := 90
const TRAIN_ENERGY := 28
const MATCH_RESERVE := Aim.Activity.CUP_FACEIT_RESERVE
const MATCH_ENERGY := 20
const REST_MINUTES := 60
const REST_ENERGY := 18
const MAX_TRAINING := 3
const FATIGUE_LIMIT := 60.0
const MIN_SLEEP_MINUTES := 360
const Dates = preload("res://scripts/career_dates.gd")
const EPOCH := Dates.EPOCH

static func aim_duration(rounds: int) -> int:
	return AIM_WARMUP_MINUTES+maxi(0,rounds)*AIM_ROUND_MINUTES

const _STATE_TEMPLATE := {"minute": MORNING, "energy": 100, "training": 0, "matches": 0, "aim": 0, "matches_since_break": 0, "last_sleep_minutes": 0, "awake_minutes": 0, "activity_starts": [], "history": []}

static func state(c: Dictionary) -> Dictionary:
	var raw_state: Variant=c.get("calendar")
	var s: Dictionary=raw_state if raw_state is Dictionary else {}
	Schema.fill_template(s,_STATE_TEMPLATE)
	s["minute"] = clampi(int(s["minute"]), 0, 1439)
	s["energy"] = clampi(int(s["energy"]), 0, 100)
	s["training"] = maxi(0, int(s["training"]))
	s["matches"] = maxi(0, int(s["matches"]))
	s["matches_since_break"] = maxi(0, int(s["matches_since_break"]))
	s["last_sleep_minutes"] = clampi(int(s["last_sleep_minutes"]), 0, 1440)
	s["aim"] = maxi(0, int(s["aim"]))
	if not s["history"] is Array:
		s["history"] = []
	c["calendar"] = s
	return s

static func clock_text(minute: int) -> String:
	return "%02d:%02d" % [floori(float(minute) / 60.0), minute % 60]

static func date_text(day: int) -> String:
	var d := Dates.date(maxi(1,day))
	return "%02d.%02d.%04d" % [int(d["day"]), int(d["month"]), int(d["year"])]

# A display-only weekday: raw timestamps remain compatible with old saves,
# history and any code that parses the existing date/time format.
static func weekday_text(day: int, _language: String = "ru") -> String:
	var names := ["Пн","Вт","Ср","Чт","Пт","Сб","Вс"]
	return names[Dates.weekday(maxi(1,day))]

static func display_date(day: int, language: String = "ru") -> String:
	return weekday_text(day,language)+" · "+date_text(day)

static func display_stamp(c: Dictionary, language: String = "ru") -> String:
	return display_date(int(c.get("day",1)),language)+"  "+clock_text(int(state(c)["minute"]))

static func stamp(c: Dictionary) -> String:
	return "%s  %s" % [date_text(int(c.get("day", 1))), clock_text(int(state(c)["minute"]))]

static func minutes_to_morning(c: Dictionary) -> int:
	var minute := int(state(c)["minute"])
	return MORNING - minute if minute < MORNING else 1440 - minute + MORNING

static func recent_count(c: Dictionary, kind: String) -> int:
	var s := state(c)
	var now := (int(c.get("day",1))-1)*1440+int(s["minute"])
	var entries: Array = s["activity_starts"] if s["activity_starts"] is Array else []
	var kept: Array = []
	var count := 0
	for entry in entries:
		if not entry is Dictionary: continue
		var elapsed := now-int(entry.get("at",-100000))
		if elapsed<0 or elapsed>=1440: continue
		kept.append(entry)
		if str(entry.get("kind",""))==kind: count+=1
	s["activity_starts"]=kept
	return count

static func charge_clocked_official(c: Dictionary) -> void:
	var s:=state(c)
	add_energy(c,-MATCH_ENERGY)
	s["matches"]=int(s["matches"])+1
	s["matches_since_break"]=int(s["matches_since_break"])+1
	mark_activity(c,"MATCH")

static func mark_activity(c: Dictionary, kind: String, count: int = 1) -> void:
	recent_count(c,kind)
	var s := state(c)
	var now := (int(c.get("day",1))-1)*1440+int(s["minute"])
	for i in range(count):
		s["activity_starts"].append({"at":now,"kind":kind})

static func booking_minute(c: Dictionary) -> int:
	var day:=int(c["day"])
	if Battle.reserve(c,day)>0 or AmateurCircuit.player_reserve(c,day)>0: return CUP_TIME
	return Cups.Schedule.club_time(c,day)

static func reason(c: Dictionary, kind: String, cup: bool = false, duration_override: int = -1,allow_withdraw: bool=false,npc_guest_ready: bool=false) -> String:
	# UI probes during scene handover must not initialize activities in a partial save.
	if not c.has("day"):
		return "Career is not loaded."
	if not kind in ["FACEIT","OFFICIAL","TRIAL","TEAM SCRIM","TRAINING","REST","AIM_DUEL"]:
		return "Unknown activity."
	if kind != "REST" and Injuries.blocked(c,int(c.get("day",1))):
		return "Injured. Rest or advance time to recover."
	var service: Dictionary = c.get("darknet_service",{}).get("active",{})
	if kind == "FACEIT" and not service.is_empty() and str(c.get("faceit_accounts",{}).get("active",""))==str(service.get("slot","")):
		if str(c.get("pro_career",{}).get("contract",{}).get("tier",""))=="T1":
			return "Игроки TIER 1 не выполняют заказы AnyELO. Верни аккаунт."
		if str(service.get("kind",""))!="BOOST" or int(service.get("target",0))<=int(service.get("start",0)):
			return "Этот вид заказа отключён. Верни аккаунт."
		if int(service.get("ready_day",0))>0:
			return "Заказ AnyELO выполнен. Верни аккаунт перед следующим матчем."
		if int(c.get("day",1))>int(service.get("deadline",0)):
			return "Срок заказа AnyELO истёк. Верни аккаунт перед следующим матчем."
	if kind == "FACEIT" and Moderation.banned(c, "you"):
		return "FACEIT matchmaking suspended."
	var s := state(c)
	var minute := int(s["minute"])
	if not LifeTime.status(c,int(c.get("day",1)),minute).is_empty(): return "Finish the current activity first."
	var duration := TRAIN_MINUTES if kind == "TRAINING" else (REST_MINUTES if kind == "REST" else MATCH_RESERVE)
	var cost := TRAIN_ENERGY if kind == "TRAINING" else (0 if kind == "REST" else MATCH_ENERGY)
	if kind == "AIM_DUEL":
		duration = AIM_MAX_MINUTES
		cost = AIM_ENERGY
		if maxi(int(s["aim"]),recent_count(c,"AIM")) >= (MAX_AIM_CUP if cup else MAX_AIM):
			return "Daily aim duel limit reached."
	if duration_override>0:
		duration = duration_override
	if not cup and kind in ["FACEIT","TRAINING","AIM_DUEL","TEAM SCRIM"]:
		var clash:=Aim.booking_reason(c,duration,allow_withdraw)
		if not clash.is_empty(): return clash
	if kind in ["OFFICIAL","TRIAL","TEAM SCRIM"] and (minute < MORNING or minute + duration > NIGHT):
		return "Not enough time today. Rest or advance to morning."
	# Explicit readiness in a guest FACEIT party only waives the base cost
	# floor. Fatigue, injuries, bookings and team reserves still apply.
	var guest_energy := npc_guest_ready and kind=="FACEIT" and not cup
	if int(s["energy"]) < cost and not guest_energy:
		return "Not enough energy. Take a break or sleep."
	if kind != "REST" and float(Form.ensure(c)["fatigue"]) >= FATIGUE_LIMIT:
		return "Too tired to play or train. Rest or sleep."
	if kind == "TRAINING" and maxi(int(s["training"]),recent_count(c,"TRAIN")) >= MAX_TRAINING:
		return "Daily training limit reached."
	if kind == "TRAINING" and Attributes.remaining_practice(c) <= 0.00001:
		return "Daily learning budget exhausted."
	# Manual rest checks in at kickoff. The planner guards its own full hour.
	if kind=="REST": return ""
	var kickoff:=booking_minute(c)
	var battle_maps:=Battle.reserve(c,c.day)
	if battle_maps>0 and minute<CUP_TIME:
		if minute+duration>=CUP_TIME or minute+duration>Battle.Schedule.PREP:
			return "В 18:00 Streamers Battle. С 16:00 оставь время на сбор команды."
		if int(s.energy)<cost+MATCH_ENERGY*battle_maps or float(Form.ensure(c).fatigue)+12.0*battle_maps>=FATIGUE_LIMIT:
			return "Побереги силы для Streamers Battle в 18:00."
	if minute < kickoff and minute + duration >= kickoff and Cups.player_reserve(c, int(c["day"])) + AmateurCircuit.player_reserve(c,int(c["day"])) > 0:
		return "В 18:00 матч микса. Оставь время на сбор команды." if AmateurCircuit.player_reserve(c,int(c["day"]))>0 else "В %s матч клуба. Оставь время на сбор команды."%clock_text(kickoff)
	var team_slot:=TeamLife.next_session(c,int(c["day"]),minute+1 if kind=="TEAM SCRIM" else minute)
	var team_kind:=str(team_slot.get("kind",""))
	var team_start:=int(team_slot.get("start",CUP_TIME))
	if not team_kind.is_empty():
		if minute+duration>=team_start: return "В %s сбор команды. Оставь время на него."%clock_text(team_start)
		var reserve_energy:=TRAIN_ENERGY if team_kind=="TRAIN" else MATCH_ENERGY
		if int(s["energy"])<cost+reserve_energy: return "Reserve energy for the next team practice."
		if team_kind=="TRAIN" and kind=="TRAINING" and maxi(int(s["training"]),recent_count(c,"TRAIN"))+1>=MAX_TRAINING: return "Reserve the last training slot for the team."
	return ""

static func begin(c: Dictionary, kind: String, cup: bool = false, duration_override: int = -1,npc_guest_ready: bool=false) -> bool:
	if not reason(c,kind,cup,duration_override,false,npc_guest_ready).is_empty():
		return false
	var s := state(c)
	if kind == "TRAINING":
		s["energy"] = int(s["energy"]) - TRAIN_ENERGY
		s["training"] = int(s["training"]) + 1
		mark_activity(c,"TRAIN")
	elif kind == "AIM_DUEL":
		s["energy"] = int(s["energy"]) - AIM_ENERGY
		s["aim"] = int(s["aim"]) + 1
		mark_activity(c,"AIM")
	elif kind in ["FACEIT", "OFFICIAL", "TRIAL","TEAM SCRIM"]:
		s["energy"] = maxi(0,int(s["energy"]) - MATCH_ENERGY)
		s["matches"] = int(s["matches"]) + 1
		mark_activity(c,"MATCH")
		s["matches_since_break"] = int(s["matches_since_break"]) + 1
	return true

# Undo the matching rolling activity entry as well as visible counters.
# A refused duel must not consume energy or the daily quota.
static func cancel_aim_start(c: Dictionary) -> bool:
	var s := state(c)
	var starts: Array=s["activity_starts"]
	if starts.is_empty() or int(s["aim"])<=0: return false
	var last: Variant=starts.back()
	var now := (int(c.get("day",1))-1)*1440+int(s["minute"])
	if not last is Dictionary or str(last.get("kind",""))!="AIM" or int(last.get("at",-1))!=now: return false
	starts.pop_back()
	s["aim"]=int(s["aim"])-1
	s["energy"]=mini(100,int(s["energy"])+AIM_ENERGY)
	return true

# A refused manual fixture has not consumed time, energy or a map.
static func cancel_match_start(c: Dictionary) -> bool:
	var s:=state(c)
	var starts: Array=s["activity_starts"]
	if starts.is_empty() or int(s["matches"])<=0: return false
	var last: Variant=starts.back()
	var now:=LifeTime.stamp(int(c["day"]),int(s["minute"]))
	if not last is Dictionary or str(last.get("kind",""))!="MATCH" or int(last.get("at",-1))!=now: return false
	starts.pop_back()
	s["matches"]=int(s["matches"])-1
	s["matches_since_break"]=maxi(0,int(s["matches_since_break"])-1)
	add_energy(c,MATCH_ENERGY)
	return true

static func add_energy(c: Dictionary, amount: int) -> void:
	var s := state(c)
	s["energy"] = clampi(int(s["energy"]) + amount, 0, 100)

# Recovery is credited only on completion of an explicit rest or sleep.
static func complete_rest(c: Dictionary, minutes: int = REST_MINUTES) -> void:
	var duration := clampi(minutes,0,REST_MINUTES)
	if duration<=0: return
	# Fractional breaks must not grant a full hour of energy or reset the
	# consecutive-match limit. Floor integer energy to prevent rounding abuse.
	add_energy(c, floori(float(REST_ENERGY)*duration/REST_MINUTES))
	Form.update(c, "REST", int(c.get("day", 1)),1.0,false,24,false,480,duration)
	if duration>=REST_MINUTES:
		state(c)["matches_since_break"] = 0

static func sync_sleep_debt(c: Dictionary) -> void:
	var awake := int(state(c)["awake_minutes"])
	# A stimulant masks up to two hours of extended wakefulness, never real sleep debt.
	if int(c.calendar.get("alert_minutes",0))>0: awake=maxi(0,awake-120)
	Form.sync_awake(c,awake)

# One requirement per wake date. Recompute from the opening debt so
# splitting sleep, even against the 12 h cap, cannot change the result.
static func sleep_projection(c: Dictionary,day: int,slept: int,nap: bool,elapsed: int=0) -> Dictionary:
	var s:=state(c)
	var condition:=Form.ensure(c)
	var opening:=float(condition["sleep_debt_minutes"])
	var previous:=0
	if int(s.get("sleep_credit_day",-1))==day:
		opening=float(s["sleep_opening_debt"])
		previous=int(s.get("sleep_credited",0))
	elif nap and not s.has("sleep_credit_day"):
		# Creation and a legacy morning can already include a settled night.
		var first:=int(c.get("development",{}).get("player_start_day",1))
		if day==first or s.get("history",[]).any(func(ev):return ev is Dictionary and ev.get("activity")=="SLEEP" and int(ev.get("day",0))==day):
			previous=480
	var total:=previous+slept
	var debt:=clampf(opening+480.0-total,0.0,720.0)
	var reset:=slept>=MIN_SLEEP_MINUTES or (previous<MIN_SLEEP_MINUTES and total>=MIN_SLEEP_MINUTES)
	var awake:=0 if reset else maxi(0,int(s["awake_minutes"])+elapsed-slept*2)
	return {"opening":opening,"total":total,"reset":reset,"awake":awake,"debt":debt,
		"hours":clampf((debt+maxi(0,awake-960))/60.0,0.0,12.0)}

static func complete_sleep(c: Dictionary, minutes: int, nap: bool=false) -> void:
	var slept := clampi(minutes, 0, 720)
	var s := state(c)
	s["last_sleep_minutes"] = slept
	if slept <= 0:
		return
	s.erase("alert_minutes")
	add_energy(c, roundi(float(slept) * 100.0 / 480.0))
	Form.update(c, "SLEEP", int(c.get("day", 1)), 1.0, false, 24, false, slept)
	var credit:=sleep_projection(c,int(c["day"]),slept,nap)
	s["sleep_credit_day"]=int(c["day"])
	s["sleep_opening_debt"]=credit.opening
	s["sleep_credited"]=credit.total
	Form.ensure(c)["sleep_debt_minutes"]=credit.debt
	s["awake_minutes"]=credit.awake
	if credit.reset: s["matches_since_break"]=0
	sync_sleep_debt(c)

static func fatigue_label(c: Dictionary) -> String:
	var value := float(Form.ensure(c)["fatigue"])
	if value >= FATIGUE_LIMIT:
		return "EXHAUSTED"
	if value >= 40.0:
		return "TIRED"
	if value >= 20.0:
		return "MODERATE FATIGUE"
	return "FRESH"

static func record(c: Dictionary, activity: String, start: String, detail: String = "", end_at: int=LifeTime.NONE) -> void:
	var history: Array = state(c)["history"]
	var finish:=stamp(c) if end_at==LifeTime.NONE else "%s  %s"%[date_text(floori(float(end_at)/1440.0)+1),clock_text(posmod(end_at,1440))]
	history.push_front({"activity": activity, "start": start, "end": finish, "day": int(c["day"]), "detail": detail})
	while history.size() > 100:
		history.pop_back()

# Scoped to a single calendar transaction. Hook process_frame before any
# nested await registers its continuation. On resume this keeps work already
# done in the current frame in budget, without charging the previous frame's wait.
# LIVE and training use this same stamp after cooperative worker joins.
class _ClockFrame:
	var started_us := 0
	# MAX can spend up to half a 60 Hz frame on an interruptible scan.
	# Nested scans share the deadline instead of starting another slice.
	const SCAN_US := 8000
	const BUSY_US := 6500
	const BUSY_ROOMS := 10
	static var adaptive := OS.get_environment("NR_LEGACY_CLOCK_BUDGET")!="1"
	var busy := false

	func configure(career: Dictionary, maximum: bool) -> void:
		# A small wave still fits the normal budget. Larger waves can close
		# several maps in order. Don't renew the budget between services.
		var live: Variant=career.get("live_faceit")
		var rooms: Variant=live.get("active") if live is Dictionary else null
		busy=maximum and adaptive and rooms is Array and rooms.size()>=BUSY_ROOMS
		budget_us=BUSY_US if busy else (SCAN_US if maximum else 4000)

	func needs_frame() -> bool:
		return busy and Time.get_ticks_usec()>=scan_deadline()

	var budget_us := SCAN_US

	func begin() -> void:
		started_us = Time.get_ticks_usec()

	func scan_deadline() -> int:
		return started_us+budget_us if started_us>0 else Time.get_ticks_usec()+4000

# The clock owns this cache. Reuse only roster layout and deterministic
# arrival slots. Never retain availability, waiting lists or decisions.
class AimSchedule:
	# Detached IDs only. Queue entries, exclusions and human parties stay
	# live. The ordered slots also cover alternate accounts and transfers.
	var rooms: Dictionary={}
	var rolls: RefCounted
	var roster: Array = []
	var positions: Dictionary = {}
	var profiles: Dictionary = {}
	var roster_day := -1
	var roster_births := -1
	# Only default DM destinations depend exclusively on ordered owner IDs.
	# Camp routes and every admission decision stay local to the current fill.
	var dm_routes: Array = []
	var dm_sample_end := -1
	var dm_sample_index := 0
	var dm_samples: Dictionary = {}

	# Only the ordered ID and physical owner maps survive clock boundaries.
	# Scan for in-place changes before reusing them. Never retain a decision.
	func update_owners(people: Array,day: int,births: int) -> bool:
		if not SimBatch.world or roster_day<0 or roster.size()!=ids.size() or people.size()<ids.size(): return false
		var changes:=SimBatch.run(people,[SimBatch.OWNERS,roster,ids])
		if changes.is_empty() or changes[0]!=ids.size(): return false
		var extra: Dictionary={}
		for i in range(ids.size(),people.size()):
			if not people[i] is Dictionary: return false
			var key: Variant=people[i].get("id")
			if not key is String or key.is_empty() or positions.has(key) or extra.has(key): return false
			extra[key]=i
		for i in range(1,changes.size()):
			var slot:=int(changes[i])
			roster[slot]=people[slot]
			profiles[ids[slot]]=people[slot]
		if not extra.is_empty():
			var ordered:=ids.duplicate()
			for key in extra:
				var slot: int=extra[key]
				ordered.append(key)
				positions[key]=slot
				profiles[key]=people[slot]
				roster.append(people[slot])
			bind_roster(ordered)
		roster_day=day
		roster_births=births
		return true

	func matches(people: Array,day: int,births: int) -> bool:
		if day!=roster_day or births!=roster_births or people.size()!=ids.size() or roster.size()!=ids.size(): return false
		# Validate replacements and in-place reorders, even at equal size.
		for i in range(people.size()):
			if not is_same(people[i],roster[i]) or people[i].get("id")!=ids[i]: return false
		return true

	var ids: Array = []
	var hour := -1
	var due: Dictionary = {}
	var minute_rolls: Dictionary = {}
	var roll_day := -1
	var roll_salt := ""
	var roll_seed := ""
	var roll_poll := -1

	func bind_roster(ordered_ids: Array) -> void:
		if ids==ordered_ids: return
		ids=ordered_ids
		dm_routes=[]
		hour=-1
		due={}
		minute_rolls={}
		roll_day=-1
		roll_salt=""
		roll_seed=""
		roll_poll=-1

# Single-writer, one advance only. Keep the physical roster and positions,
# never a decision, selected FACEIT account, availability or saved field.
# Roster mutations here are a new array (load/repair), appended returnees,
# or Generations.replace (same array and size, increments newcomers).
# Rebuild on every day change too. Unmigrated or ambiguous layouts use the
# original ordered scans. Workers never receive this object.
class DispatchIndex:
	var generation := false
	var idle_dm := false
	var max_profile: Dictionary={}
	var frame := _ClockFrame.new()
	var aim := AimSchedule.new()
	var _people: Array = []
	var _count := -1
	var _day := -1
	var _births := -1
	var _valid := false
	var revision := 0
	var by_id: Dictionary = {}
	var slot_of: Dictionary = {}
	var dm_routes: Array:
		get: return aim.dm_routes
		set(value): aim.dm_routes = value
	var _slot_day := -1
	var _slots: Array = []
	var _canonical := false
	var _team_day := -1
	var _sessions: Array = []
	var _team_starts: Array = []

	# TeamLife._book appends fixed starts; actual eligibility and completion
	# remain mutable. Include even completed sessions in the time index and
	# always consult the live plan if the interval could contain a start.
	func team_slot_between(c: Dictionary,day: int,first: int,last: int) -> bool:
		if first>last: return false
		var plan: Dictionary=c.get("team_life",{}).get("plan",{})
		if int(plan.get("day",0))!=day or bool(plan.get("settled",false)): return false
		var sessions: Variant=plan.get("sessions")
		if not sessions is Array: return true
		if _team_day!=day or not is_same(_sessions,sessions) or _team_starts.size()!=sessions.size():
			var starts: Array=[]
			for session in sessions:
				# Legacy plans without explicit starts use TeamLife's fallback.
				if not session is Dictionary or not session.has("start"): return true
				starts.append(int(session["start"]))
			starts.sort()
			_team_starts=starts
			_team_day=day
			_sessions=sessions
		var i:=_team_starts.bsearch(first)
		return i<_team_starts.size() and int(_team_starts[i])<=last

	# LivingWorld._add_slot writes decimal minute strings. Verify existing
	# keys once per plan, including restored saves, not once per tick.
	# Keep references only to compare plan identity, not to cache deadlines.
	func canonical_slots(s: Dictionary,day: int) -> bool:
		var wake: Variant=s.get("sleep_slots")
		var start: Variant=s.get("training_slots")
		var finish: Variant=s.get("training_finish_slots")
		if not wake is Dictionary or not start is Dictionary or not finish is Dictionary: return false
		if _slot_day==day and not _slots.is_empty() and is_same(_slots[0],wake) and is_same(_slots[1],start) and is_same(_slots[2],finish):
			return _canonical
		_slot_day=day
		_slots=[wake,start,finish]
		_canonical=false
		for group in _slots:
			for raw in group:
				if not raw is String or str(int(raw))!=raw: return false
		_canonical=true
		return true

	# Matchmaking also needs the presented accounts. Reuse both sets only
	# after comparing every occupied slot in place, even within one minute.
	func room_snapshot(c: Dictionary) -> Dictionary:
		if not SimBatch.world or not c.has("_calendar_checkpoint_inflight"): return {}
		var live: Variant=c.get("live_faceit")
		var active: Variant=live.get("active") if live is Dictionary else null
		if not active is Array or active.is_empty(): return {}
		if not aim.rooms.is_empty() and aim.rooms.ids.size()==active.size()*10:
			var same:=SimBatch.run(active,[SimBatch.SAME_ROOMS,aim.rooms.ids])
			if same.size()==1 and same[0]==1.0:
				if not max_profile.is_empty(): max_profile["live_index_hits"]=int(max_profile.get("live_index_hits",0))+1
				return aim.rooms
		var sets:=World.live_member_sets(active)
		# Older native modules have no slot vector. Never cache a partial
		# room or reconstruct a slot order from a set of physical owners.
		if not sets.get("ids") is Array or sets.ids.size()!=active.size()*10: return {}
		sets.owners.make_read_only()
		sets.busy.make_read_only()
		sets.ids.make_read_only()
		sets.make_read_only()
		aim.rooms=sets
		if not max_profile.is_empty(): max_profile["live_index_builds"]=int(max_profile.get("live_index_builds",0))+1
		return sets

	# DM extends this dictionary with exclusions. Give it a private copy.
	func room_members(c: Dictionary) -> Variant:
		var sets:=room_snapshot(c)
		return null if sets.is_empty() else sets.owners.duplicate()

	# Slots are hints only. RosterLookup checks the current row's ID too.
	func roster_slot(players: Array,id: String) -> int:
		if not _valid or players.size()!=_count or not is_same(players,_people): return -1
		return int(slot_of.get(id,-1))

	func prepare(c: Dictionary) -> bool:
		# The generation worker exclusively owns the unpublished career.
		if not c.has("_calendar_checkpoint_inflight") and not (generation and bool(c.get("_world_generation_active",false))): return false
		if not bool(c.get("population_schema_v4",false)) or not bool(c.get("catalog_media_removed_v2",false)):
			return false
		var people: Variant = c.get("faceit_players")
		var generations: Variant = c.get("npc_generations")
		if not people is Array or not generations is Dictionary or not generations.has("newcomers"): return false
		var day := int(c.get("day",1))
		var births := int(generations.get("newcomers",0))
		if _day==day and _births==births and _count==people.size() and is_same(_people,people): return _valid
		_people=people
		_count=people.size()
		_day=day
		_births=births
		_valid=false
		revision+=1
		if not generation: RosterLookup.bind_clock(self)
		if aim.update_owners(people,day,births) or aim.matches(people,day,births):
			by_id=aim.profiles
			slot_of=aim.positions
			_valid=true
			return true
		by_id={}
		slot_of={}
		for slot in range(_count):
			var person: Variant = _people[slot]
			if not person is Dictionary: return false
			var id: Variant = person.get("id")
			if not id is String or id.is_empty() or by_id.has(id): return false
			by_id[id]=person
			slot_of[id]=slot
		# Dictionary keys preserve insertion order. Compare all IDs, even
		# for a reordered or replaced roster with exactly the same size.
		aim.bind_roster(slot_of.keys())
		aim.roster=people.duplicate()
		aim.roster_day=day
		aim.roster_births=births
		aim.positions=slot_of
		aim.profiles=by_id
		_valid=true
		return true

# Shared across the 30-minute UI slices, never serialized. Settle recovery
# before eligibility checks, and before any forced time spent playing.
class ManualRest:
	var started: int
	var credit: Callable
	var done:=false
	var play_aim:=false

	func _init(c: Dictionary,recover: Callable) -> void:
		started=LifeTime.stamp(c.day,c.calendar.minute)
		credit=recover

	func finish(c: Dictionary) -> void:
		if done: return
		done=true
		var elapsed:=LifeTime.stamp(c.day,c.calendar.minute)-started
		if elapsed>0: credit.call(elapsed)

	func aim_ready(c: Dictionary) -> bool:
		var cup: Dictionary=c.get("aim_hub",{}).get("cup",{})
		return cup.get("status","")=="ACTIVE" and cup.get("clocked",false) and not cup.get("awaiting_round",false) and not Aim.next_opponent(cup).is_empty()

static func _check_aim_rest(rest: ManualRest,c: Dictionary,prompt: Callable) -> void:
	rest.finish(c)
	var cup: Dictionary=c.aim_hub.cup
	var reason_text:=Aim.cup_start_block(c,cup)
	if reason_text.is_empty(): reason_text=reason(c,"AIM_DUEL",true)
	var info:={"team":"AIM HUB","title":"Кубок AIM","details":"Раунд %d · %s"%[int(cup.stage)+1,cup.mode],
		"cost":AIM_ENERGY,"energy":c.calendar.energy,"consequence":"При отказе тебе засчитают техническое поражение."}
	if prompt.is_valid():
		var join: bool=await prompt.call(info,false,reason_text)
		if not reason_text.is_empty(): return
		if join: rest.play_aim=true
		else: Aim._clock_human(c,cup,{},true)

static func _confirm_fixture(c: Dictionary,prompt: Callable,title: String,maps: int,allowed: bool,consequence: String) -> bool:
	if not prompt.is_valid(): return false
	var info:={"team":"Карьера","title":title,"details":"Начало в "+clock_text(c.calendar.minute),
		"cost":MATCH_ENERGY*maps,"energy":c.calendar.energy,"consequence":consequence}
	var why:=""
	if not allowed:
		if Injuries.blocked(c,c.day): why="Травма мешает выйти на матч."
		elif info.energy<info.cost: why="Не хватает энергии на матч."
		else: why="Слишком высокая усталость для матча."
	var joined: bool=await prompt.call(info,false,why)
	return allowed and joined

# Only midnight advances salary, season and the independent NPC ladder.
# Scheduled club matches use their published start minute; a busy or tired player is replaced.
static func advance(c: Dictionary, minutes: int, occupied: bool = false, excluded: Array = [], tree: SceneTree = null, live_progress: Callable = Callable(), profile: Dictionary = {}, settled_progress: Callable = Callable(), stop_requested: Callable = Callable(), live_prepare: Callable = Callable(), aim_search: Dictionary = {}, idle_max: bool = false, dispatch: Variant = null, mix_prompt: Callable = Callable(), scrim_prompt: Callable = Callable(), cover_prompt: Callable = Callable(), cup_live: Callable = Callable(), rest: ManualRest = null) -> void:
	# One cooperative writer per career. SaveManager refuses intermediate
	# snapshots; independent identity checkpoints can still nest inside.
	if tree!=null:
		while c.has(Checkpoint.CALENDAR_KEY): await tree.process_frame
		c[Checkpoint.CALENDAR_KEY]=true
	elif c.has(Checkpoint.CALENDAR_KEY):
		push_error("Synchronous calendar advance attempted during an active step.")
		return
	var s := state(c)
	var npc_only:=bool(c.get("_world_generation_active",false))
	Aim.Monthly.sync(c)
	if not npc_only:
		TeamLife.migrate_invitations(c)
		if c.get("team_life",{}).has("scrim_slots"):
			load("res://scripts/team_scrims.gd").reconcile(c)
		if minutes>0 and not TeamLife.own_key(c).is_empty():
			load("res://scripts/scrim_captain.gd").tick(c)
	var remaining := maxi(0, minutes)
	var clock_driven := live_progress.is_valid()
	var clocked_clubs := clock_driven or cup_live.is_valid()
	var trace_max:=profile.has("trace_max")
	var phase_us:=0
	if clock_driven: c["clock_faceit_v2"] = true
	Aim.sync_cups(c)
	# Accumulate work across small steps; resetting on every step can starve rendering.
	var frame_started := Time.get_ticks_usec()
	var max_frame: _ClockFrame
	if tree!=null and (idle_max or dispatch!=null):
		max_frame = dispatch.frame if dispatch!=null else _ClockFrame.new()
		max_frame.configure(c,idle_max)
		max_frame.begin()
		tree.process_frame.connect(max_frame.begin)
		if dispatch!=null and dispatch.aim.rolls!=null and dispatch.prepare(c):
			dispatch.aim.rolls.request(int(c["day"]),int(s["minute"]),dispatch.aim.ids)
	# Only the private generator owns this short-lived look-ahead. Its
	# worker receives IDs only, and misses use the ordinary roll functions.
	var generation_rolls: Variant=null
	var requested_hour:=-1
	if tree==null and npc_only and dispatch!=null and dispatch.generation and dispatch.aim.rolls==null and OS.get_processor_count()>=4 and ClassDB.class_exists(&"NRNativeCoreV1"):
		generation_rolls=preload("res://scripts/calendar/arrival_rolls.gd").new()
		dispatch.aim.rolls=generation_rolls
	var first_step := true
	# Fixed, ascending cup boundaries: reuse for this advancement only.
	# Mutable team and personal schedules must still be read at every step.
	var cup_boundaries := Aim.evening_boundaries()
	var forced_until:=LifeTime.latest_end(c)
	var initial_at:=LifeTime.stamp(int(c["day"]),int(s["minute"]))
	if trace_max: phase_us=Time.get_ticks_usec()
	await Cups.finish_due(c,initial_at,tree,cup_live)
	if remaining>0:
		Cups.prepare_draw(c,int(c.day))
		if not npc_only: Battle.prepare(c,int(c.day))
	forced_until=maxi(forced_until,LifeTime.latest_end(c))
	if tree!=null: await TeamLife.finish_due(c,initial_at,tree)
	else: TeamLife.finish_due(c,initial_at)
	# A resumed save may already be exactly on the check-in boundary.
	if not npc_only and remaining>0 and c.get("team_life",{}).has("scrim_slots"):
		var due:=TeamLife.Slots.next(c,c.day,s.minute)
		if due.get("start")==s.minute:
			# A resumed roster may still contain DM visits from before the booking.
			var dm_ids: Dictionary=c.get("cybershoke",{}).get("ids",{})
			for id in dm_ids:
				if TeamLife.Slots.has(due,id):
					DM.sync(c,initial_at,excluded)
					break
			if rest!=null:
				rest.finish(c)
				remaining=0
				occupied=false
			await load("res://scripts/team_scrims.gd").arrive(c,due,scrim_prompt,occupied or forced_until>initial_at)
			forced_until=maxi(forced_until,LifeTime.latest_end(c))
	if trace_max: profile["teams_cups_us"]=int(profile.get("teams_cups_us",0))+Time.get_ticks_usec()-phase_us
	if rest!=null and not rest.done and rest.aim_ready(c):
		await _check_aim_rest(rest,c,mix_prompt)
		remaining=0
	while remaining>0 or forced_until>LifeTime.stamp(int(c["day"]),int(s["minute"])):
		var minute := int(s["minute"])
		var at:=LifeTime.stamp(int(c["day"]),minute)
		var forced:=forced_until>at
		if generation_rolls!=null and requested_hour!=at/60 and dispatch.prepare(c):
			requested_hour=at/60
			generation_rolls.request(int(c["day"]),minute,dispatch.aim.ids)
		# A settled scheduled match cannot be cancelled halfway through its clock time.
		if not forced and stop_requested.is_valid() and bool(stop_requested.call()): break
		var step := mini(maxi(remaining,forced_until-at),1440-minute)
		if forced: step=mini(step,forced_until-at)
		if not npc_only and c.get("team_life",{}).has("scrim_slots"):
			step=TeamLife.Slots.boundary(c,c.day,minute,minute+step)-minute
		var club_finish:=Cups.next_finish(c,at)
		if club_finish>at: step=mini(step,club_finish-at)
		var team_finish:=TeamLife.next_finish(c,at)
		if team_finish>at: step=mini(step,team_finish-at)
		if dispatch==null or dispatch.team_slot_between(c,int(c["day"]),minute+1,minute+step-1):
			step=TeamLife.next_boundary(c,int(c["day"]),minute,minute+step)-minute
		# AIM bracket rounds and absent-human cup deadlines can span midnight.
		# Their persisted timestamps are first-class calendar boundaries.
		var aim_event_boundary:=Aim.next_event_boundary(c,at)
		if aim_event_boundary>at:
			step=mini(step,aim_event_boundary-at)
		var club_minute:=Cups.Schedule.club_time(c,int(c["day"]))
		if minute<club_minute: step=mini(step,club_minute-minute)
		var mix_at:=CUP_TIME
		if minute<CUP_TIME: step=mini(step,CUP_TIME-minute)
		if not npc_only and mix_prompt.is_valid() and not Ballot.team(c).is_empty():
			var planned:=TeamLife.next_session(c,int(c.day),minute)
			if not planned.get("booked",false) and planned.get("flexible",false) and AmateurCircuit.player_reserve(c,int(c.day))==0:
				mix_at=int(planned.start)
			if minute<mix_at-60: step=mini(step,mix_at-60-minute)
		if int(c["day"])%2==0 and minute<AmateurCircuit.Format.CLOSE:
			step=mini(step,AmateurCircuit.Format.CLOSE-minute)
		# A long skip must hit exact registration/open/close times rather than
		# resolving evening cups only at an unrelated activity boundary.
		for cup_minute in cup_boundaries:
			if minute<int(cup_minute):
				step=mini(step,int(cup_minute)-minute)
				break
		# The shortest AIM invitation lives for five minutes. Visit every
		# three-minute poll even on long skips, never after other activities
		# have advanced past it. Rechecking an exact resume is idempotent.
		if c.get("faceit_players",[]).size()>=(2 if aim_search.is_empty() else 1):
			var offset:=minute%Aim.RANKED_POLL_MINUTES
			if first_step and offset==0:
				var aim_started:=Time.get_ticks_usec() if trace_max else 0
				var duels: int
				if tree!=null: duels=await Aim.advance_npc_duels_cooperative(c,int(c["day"]),excluded,minute,tree,aim_search,dispatch)
				else: duels=Aim.advance_npc_duels(c,int(c["day"]),excluded,minute,{},aim_search,dispatch)
				if trace_max:
					profile["aim_us"]+=Time.get_ticks_usec()-aim_started
					profile["aim_duels"]+=duels
			step=mini(step,Aim.RANKED_POLL_MINUTES-offset)
		first_step=false
		if trace_max: phase_us=Time.get_ticks_usec()
		if clock_driven:
			step=World.Life.next_personal_boundary(c,int(c["day"]),minute,minute+step,dispatch)-minute
		if trace_max: profile["schedule_us"]=int(profile.get("schedule_us",0))+Time.get_ticks_usec()-phase_us
		if live_progress.is_valid():
			step = mini(step,15)
		# Deathmatch is a world service, not a side effect of the main-scene
		# callback. Advance its NPC population for every calendar caller,
		# whether or not a human has an active session or the UI is on CYBERSHOKE.
		# Only already-reserved, private LIVE engines may compute ahead. DM
		# still settles first and supplies the real exclusions for matchmaking.
		if tree!=null and live_progress.is_valid() and live_prepare.is_valid():
			if trace_max: phase_us=Time.get_ticks_usec()
			live_prepare.call(at,step)
			if trace_max: profile["live_prepare_us"]=int(profile.get("live_prepare_us",0))+Time.get_ticks_usec()-phase_us
		if max_frame!=null and max_frame.needs_frame(): await tree.process_frame
		var dm_started:=Time.get_ticks_usec()
		var dm_occupied: Array=[]
		if tree!=null: dm_occupied=await DM.advance_cooperative(c,at,step,excluded,tree,dispatch)
		else: dm_occupied=DM.advance(c,at,step,excluded,dispatch)
		if profile.has("dm_us"):
			profile["dm_us"]=int(profile.get("dm_us",0))+Time.get_ticks_usec()-dm_started
		if max_frame!=null and max_frame.needs_frame(): await tree.process_frame
		var segment_excluded:=excluded.duplicate()
		segment_excluded.append_array(dm_occupied)
		if live_progress.is_valid():
			var faceit_started:=Time.get_ticks_usec() if trace_max else 0
			if tree != null:
				await live_progress.call(at,step,segment_excluded)
			else:
				live_progress.call(at,step,segment_excluded)
			if trace_max: profile["faceit_us"]+=Time.get_ticks_usec()-faceit_started
		if max_frame!=null and max_frame.needs_frame(): await tree.process_frame
		# Keep the boundary separate: state() normalizes the public clock to 0..1439.
		var next_minute := minute + step
		s["minute"] = mini(next_minute, 1439)
		if not npc_only:
			if s.has("alert_minutes"):
				s.alert_minutes=int(s.alert_minutes)-step
				if s.alert_minutes<=0: s.erase("alert_minutes")
			s["awake_minutes"] = mini(4320,int(s["awake_minutes"])+step)
			sync_sleep_debt(c)
		remaining = maxi(0,remaining-step)
		if trace_max: phase_us=Time.get_ticks_usec()
		if tree!=null: await TeamLife.finish_due(c,at+step,tree)
		else: TeamLife.finish_due(c,at+step)
		if next_minute<1440:
			await Cups.finish_due(c,at+step,tree,cup_live)
			forced_until=maxi(forced_until,LifeTime.latest_end(c))
			# Registration arrivals, closing times and unattended bracket rounds
			# are processed exactly when the calendar reaches their saved boundary.
			if next_minute in cup_boundaries or aim_event_boundary==at+step:
				# The draw itself checks energy and fatigue. Count elapsed rest
				# first when the player would otherwise be removed at check-in.
				var early_checkin:=false
				if rest!=null and not rest.done and (s.energy<AIM_ENERGY or Form.ensure(c).fatigue>=FATIGUE_LIMIT):
					for reg in c.get("aim_hub",{}).get("daily_cups",[]):
						if reg.get("close")==at+step and reg.get("status")=="OPEN" and "you" in reg.roster and reg.roster.size()>1:
							early_checkin=true
							rest.finish(c)
							remaining=0
							break
				Aim.sync_cups(c)
				if early_checkin and rest.aim_ready(c):
					await _check_aim_rest(rest,c,mix_prompt)
		if trace_max: profile["teams_cups_us"]=int(profile.get("teams_cups_us",0))+Time.get_ticks_usec()-phase_us
		if clock_driven:
			var personal_started:=Time.get_ticks_usec() if trace_max else 0
			if tree!=null: await World.Life.advance_personal(c,int(c["day"]),int(s["minute"]),excluded if occupied else [],tree,dispatch)
			else: World.Life.advance_personal(c,int(c["day"]),int(s["minute"]),excluded if occupied else [])
			if trace_max: profile["personal_us"]+=Time.get_ticks_usec()-personal_started
		if next_minute==AmateurCircuit.Format.CLOSE:
			AmateurCircuit.auto_schedule(c)
		var interrupted:=false
		var booked_scrim:=false
		var mix_asked:=false
		if rest!=null and not rest.done and next_minute<1440:
			# Check the live schedule, including new bookings and bracket changes.
			var session:=TeamLife.next_session(c,c.day,next_minute)
			booked_scrim=session.get("booked",false)
			var scrim_due: bool=session.get("kind")=="SCRIM" and session.get("start",TeamLife.TIME)==next_minute
			if next_minute==club_minute: Cups.prepare_draw(c,c.day)
			var official_due:=next_minute==club_minute and Cups.player_reserve(c,c.day)>0
			var cup_due:=next_minute==CUP_TIME and (AmateurCircuit.player_reserve(c,c.day)>0 or Battle.reserve(c,c.day)>0)
			if scrim_due or official_due or cup_due:
				rest.finish(c)
				remaining=0
				occupied=false
				interrupted=true
			elif rest.aim_ready(c):
				await _check_aim_rest(rest,c,mix_prompt)
				remaining=0
		var attend_mix:=true
		var absence:=""
		if not npc_only and mix_prompt.is_valid() and next_minute in [mix_at-60,mix_at] and (rest==null or interrupted):
			var info:=Ballot.match_info(c,mix_at)
			if not info.is_empty() and (next_minute!=mix_at or not info.get("training",false)):
				info.cost=TRAIN_ENERGY if info.get("training",false) else MATCH_ENERGY*int(info.maps)
				info.energy=int(s.energy)
				var reason_text:=""
				if occupied or forced_until>at+step: reason_text="Ты занят другой активностью."
				elif Injuries.blocked(c,int(c.day)): reason_text="Травма мешает выйти на матч."
				elif info.energy<info.cost: reason_text="Не хватает энергии на матч."
				elif float(Form.ensure(c)["fatigue"])+12.0*(int(info.maps)-1)>=FATIGUE_LIMIT: reason_text="Ты слишком устал для матча."
				if next_minute==mix_at-60:
					if info.energy<info.cost or float(Form.ensure(c)["fatigue"])>=48.0:
						reason_text="До сбора лучше отдохнуть. Проверь энергию и усталость."
					Ballot.post(c,"Через час сбор. "+str(info.title)+" · "+str(info.details),c.pro_career.amateur_circuit.event if bool(info.cup) else {})
				var choice: bool=await mix_prompt.call(info,next_minute==mix_at-60,reason_text)
				if next_minute==mix_at:
					mix_asked=true
					attend_mix=choice and reason_text.is_empty()
					if not attend_mix: absence=reason_text if not reason_text.is_empty() else "участие не подтверждено"
		var club_due:=next_minute==club_minute
		var mix_due:=next_minute==CUP_TIME
		if club_due or mix_due:
			var evening_started := Time.get_ticks_usec()
			var start := stamp(c)
			var before := int(ContractData.state(c)["matches"])
			if club_due: Cups.prepare_draw(c,int(c["day"]))
			var amateur_reserve := AmateurCircuit.player_reserve(c,int(c["day"])) if mix_due else 0
			var reserve := (Cups.player_reserve(c,int(c["day"])) if club_due else 0)+amateur_reserve
			var battle_reserve:=Battle.reserve(c,c.day) if mix_due and reserve==0 else 0
			var regular := not Cups.Activity.regular_fixture(c,int(c["day"])).is_empty()
			var initial_reserve:=1 if clocked_clubs and amateur_reserve==0 and reserve>0 else reserve
			var allowed := not npc_only and not occupied and forced_until<=LifeTime.stamp(int(c["day"]),next_minute) and not Injuries.blocked(c,int(c["day"])) and reserve > 0 and int(s["energy"]) >= MATCH_ENERGY * initial_reserve and float(Form.ensure(c)["fatigue"]) + 12.0 * float(maxi(0, initial_reserve - 1)) < FATIGUE_LIMIT
			if interrupted and reserve>0 and amateur_reserve==0:
				allowed=await _confirm_fixture(c,mix_prompt,"Официальный матч клуба",initial_reserve,allowed,"При отказе клуб сыграет без тебя. В календаре останется пропуск.")
			var battle_played:=0
			if mix_due and not npc_only and Battle.stage(c.day,c)>=0:
				var available_for_show:bool=battle_reserve>0 and not occupied and forced_until<=at+step and not Injuries.blocked(c,c.day) and s.energy>=MATCH_ENERGY*battle_reserve and Form.ensure(c).fatigue+12*(battle_reserve-1)<FATIGUE_LIMIT
				if interrupted and battle_reserve>0:
					available_for_show=await _confirm_fixture(c,mix_prompt,"Streamers Battle",battle_reserve,available_for_show,"При отказе вместо тебя выйдет запасной.")
				battle_played=await Battle.play(c,available_for_show,cup_live)
			if club_due:
				await Cups.advance(c,allowed,tree,clocked_clubs,cup_live)
			forced_until=maxi(forced_until,LifeTime.latest_end(c))
			var club_us := Time.get_ticks_usec()-evening_started
			var amateur_started := Time.get_ticks_usec()
			# Resolve ordinary paired mixes before the cup changes its reserved roster.
			if mix_due and clock_driven:
				if tree!=null: await World.Life.advance_mix_fixtures(c,int(c["day"]),excluded if occupied else [],tree)
				else: World.Life.advance_mix_fixtures(c,int(c["day"]),excluded if occupied else [])
			var event:=AmateurCircuit.current(c)
			var human:=AmateurCircuit.Format.human_index(event)
			var round_before:=int(event.get("round",0))
			var available:=attend_mix and allowed and forced_until<=LifeTime.stamp(int(c["day"]),CUP_TIME)
			if amateur_reserve>0 and not available and absence.is_empty():
				if npc_only: absence="неявка на матч"
				elif occupied or forced_until>LifeTime.stamp(int(c["day"]),CUP_TIME): absence="другая активность"
				elif Injuries.blocked(c,int(c.day)): absence="травма"
				elif int(s.energy)<MATCH_ENERGY*initial_reserve: absence="не хватает энергии"
				else: absence="слишком высокая усталость"
			var choices:={}
			if available and amateur_reserve>0 and cover_prompt.is_valid():
				choices=await AmateurCircuit.captain_choices(c,cover_prompt)
			var amateur_played:=(await AmateurCircuit.advance(c,available,absence,choices,cup_live)) if mix_due else 0
			var amateur_us:=Time.get_ticks_usec()-amateur_started
			if not profile.is_empty():
				profile["club_evening_us"]=int(profile.get("club_evening_us",0))+club_us
				profile["amateur_evening_us"]=int(profile.get("amateur_evening_us",0))+amateur_us
			# One diagnostic per slow evening, not per frame or match.
			if club_us+amateur_us>=150000:
				print("CLOCK_SLOW %s day=%d club_ms=%.1f amateur_ms=%.1f"%[clock_text(next_minute),int(c["day"]),float(club_us)/1000.0,float(amateur_us)/1000.0])
			var played := maxi(0, int(ContractData.state(c)["matches"]) - before) + amateur_played + battle_played
			if played > 0:
				add_energy(c, -MATCH_ENERGY * played)
				s["matches"] = int(s["matches"]) + played
				mark_activity(c,"MATCH",played)
				s["matches_since_break"] = int(s["matches_since_break"]) + played
				forced_until=maxi(forced_until,LifeTime.latest_end(c))
				record(c,"Streamers Battle" if battle_played>0 else "AMATEUR CUP" if amateur_played>0 else ("OFFICIAL" if regular else "CLUB TOURNAMENT"),start,"%d maps"%played,forced_until)
			elif reserve > 0 and (not allowed or amateur_reserve>0):
				if amateur_reserve>0:
					for row in event.get("results",[]):
						if int(row.round)==round_before and human in [int(row.a),int(row.b)]:
							var won:=int(row.winner)==human
							record(c,"AMATEUR CUP" if won else "MISSED AMATEUR CUP",start,AmateurCircuit.result_notice(row,human).strip_edges())
							break
				else: record(c,"MISSED CLUB MATCH",start,"Сыграл запасной")
		if trace_max: phase_us=Time.get_ticks_usec()
		var team_due: bool=dispatch==null or dispatch.team_slot_between(c,int(c["day"]),int(s["minute"]),int(s["minute"]))
		if team_due and TeamLife.has_boundary(c,int(c["day"]),int(s["minute"])):
			var team_minute:=int(s["minute"])
			var start:=stamp(c)
			var session_kind:=str(TeamLife.next_session(c,int(c["day"]),team_minute).get("kind",""))
			var session_allowed:=not npc_only and not occupied and forced_until<=LifeTime.stamp(int(c["day"]),team_minute) and not Injuries.blocked(c,int(c["day"])) and float(Form.ensure(c)["fatigue"])<FATIGUE_LIMIT
			if session_kind=="TRAIN": session_allowed=session_allowed and int(s["energy"])>=TRAIN_ENERGY and maxi(int(s["training"]),recent_count(c,"TRAIN"))<MAX_TRAINING and Attributes.remaining_practice(c)>0.00001
			elif session_kind=="SCRIM": session_allowed=attend_mix and session_allowed and int(s["energy"])>=MATCH_ENERGY
			if interrupted and session_kind=="SCRIM" and not booked_scrim and not mix_asked:
				session_allowed=await _confirm_fixture(c,mix_prompt,"Прак команды",1,session_allowed,"При отказе команда пропустит прак.")
			var team_result: Dictionary={}
			if tree!=null: team_result=await TeamLife.advance(c,int(c["day"]),session_allowed,tree,clock_driven,team_minute)
			else: team_result=await TeamLife.advance(c,int(c["day"]),session_allowed,null,clock_driven,team_minute)
			if not team_result.is_empty():
				var duration:=int(team_result["minutes"])
				var training: bool=team_result["kind"]=="TRAIN"
				add_energy(c,-TRAIN_ENERGY if training else -MATCH_ENERGY)
				if training:
					s["training"]=int(s["training"])+1
					mark_activity(c,"TRAIN")
				else:
					s["matches"]=int(s["matches"])+1
					s["matches_since_break"]=int(s["matches_since_break"])+1
					mark_activity(c,"MATCH")
				forced_until=maxi(forced_until,LifeTime.latest_end(c))
				record(c,"TEAM PRACTICE" if training else "TEAM SCRIM",start,"%d min"%duration if training else str(team_result.get("map",""))+" · "+str(team_result.get("score","")),forced_until)
		if trace_max: profile["teams_cups_us"]=int(profile.get("teams_cups_us",0))+Time.get_ticks_usec()-phase_us
		if not npc_only and c.get("team_life",{}).has("scrim_slots"):
			var booking:=TeamLife.Slots.next(c,c.day,next_minute)
			if not booking.is_empty() and next_minute in [TeamLife.Slots.reminder(booking),int(booking.start)]:
				var busy:=occupied or forced_until>at+step
				await load("res://scripts/team_scrims.gd").arrive(c,booking,scrim_prompt,busy)
				forced_until=maxi(forced_until,LifeTime.latest_end(c))
		if next_minute >= 1440:
			var midnight_started := Time.get_ticks_usec()
			# Recover a missed legacy fixture before advancing the date.
			if tree!=null:
				await Cups.advance(c,false,tree)
			else:
				Cups.advance(c, false)
			await AmateurCircuit.advance(c,false)
			if tree!=null: await tree.process_frame
			s["minute"] = next_minute - 1440
			# Midnight resets daily counters, never restores the player without sleep.
			var previous_age := int(Attributes.ensure(c)["age"])
			if not npc_only:
				Attributes.record_history(c,int(c["day"]))
			var previous_season := int(Rules.sync_season(c)["number"])
			c["day"] = int(c.get("day", 1)) + 1
			# Midnight counters reset before starting a possible next official map.
			s["training"]=0
			s["matches"]=0
			s["aim"]=0
			await Cups.finish_due(c,at+step,tree,cup_live)
			forced_until=maxi(forced_until,LifeTime.latest_end(c))
			Aim.Monthly.sync(c)
			World.MonthlyLadder.close_before(c,int(c["day"]))
			if tree!=null: await tree.process_frame
			if not npc_only: Pro.injury_day(c)
			Awards.close_before(c, int(c["day"]))
			if tree!=null: await tree.process_frame
			if not npc_only:
				Attributes.sync_age(c, int(c["day"]))
				AgingRoles.age_roles(c,int(c["day"]))
			var age := int(Attributes.ensure(c)["age"])
			if not npc_only and age > previous_age:
				record(c, "BIRTHDAY", stamp(c), "%d" % age)
				Mail.send(c,"birthday:%d"%age,"INFO","ESPORTS CAREER SIMULATOR","BIRTHDAY",str(age))
			# Archive the old season before any NPC plays on the new day.
			var season := Rules.sync_season(c)
			if int(season["number"]) != previous_season:
				record(c, "SEASON RESET", stamp(c), "%d · -%d ELO" % [int(season["number"]), int(season.get("last_reset", 0))])
			# Rolling points decay and expire even on days without a final.
			Cups.refresh_tiers(c,int(c.day))
			# Publish qualifiers before the teams plan their new day.
			Cups.prepare_draw(c,int(c.day))
			if not npc_only: Battle.prepare(c,int(c.day))
			var world_started:=Time.get_ticks_usec() if trace_max else 0
			if tree!=null:
				await World.advance_world(c,excluded,-1,tree,clock_driven,profile)
			else:
				World.advance_world(c,excluded,-1,null,clock_driven,profile)
			if trace_max: profile["world_us"]+=Time.get_ticks_usec()-world_started
			if not npc_only:
				Pro.tick(c)
				Housing.renew(c)
			if not npc_only: Ballot.propose(c)
			# World.advance_world already prepares the current day team plan.
			# Keep the second call until its post-scheduling dependencies are audited.
			if tree!=null: await tree.process_frame
			if not npc_only:
				if tree!=null: await TeamLife.plan(c,int(c["day"]),clock_driven,tree)
				else: TeamLife.plan(c,int(c["day"]),clock_driven)
				load("res://scripts/scrim_captain.gd").tick(c)
				Ballot.announce_scrim(c)
			if tree!=null: await tree.process_frame
			PersonalNewsData.capture(c)
			if profile.has("midnight_us"):
				profile["midnight_us"] = int(profile["midnight_us"])+Time.get_ticks_usec()-midnight_started
		Aim.sync_cups(c)
		# Evaluate real remaining free time only after higher-priority
		# commitments, including midnight rollover and saved cup events.
		if max_frame!=null and max_frame.needs_frame(): await tree.process_frame
		var arrived:=int(s["minute"])
		if arrived%Aim.RANKED_POLL_MINUTES==0 and c.get("faceit_players",[]).size()>=(2 if aim_search.is_empty() else 1):
			var aim_started:=Time.get_ticks_usec() if trace_max else 0
			var duels: int
			if tree!=null: duels=await Aim.advance_npc_duels_cooperative(c,int(c["day"]),excluded,arrived,tree,aim_search,dispatch)
			else: duels=Aim.advance_npc_duels(c,int(c["day"]),excluded,arrived,{},aim_search,dispatch)
			if trace_max:
				profile["aim_us"]+=Time.get_ticks_usec()-aim_started
				profile["aim_duels"]+=duels
		if settled_progress.is_valid():
			settled_progress.call((int(c["day"])-1)*1440+int(s["minute"]))
		var deadline := max_frame.scan_deadline() if max_frame!=null else frame_started+4000
		if tree != null and Time.get_ticks_usec()>=deadline:
			await tree.process_frame
			frame_started = Time.get_ticks_usec()
	if generation_rolls!=null:
		generation_rolls.close()
		dispatch.aim.rolls=null
	if max_frame != null:
		tree.process_frame.disconnect(max_frame.begin)
	if tree!=null: c.erase(Checkpoint.CALENDAR_KEY)
