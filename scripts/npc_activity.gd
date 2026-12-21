extends RefCounted
const Dates = preload("res://scripts/career_dates.gd")
const Special = preload("res://scripts/special_npc.gd")
const Athlete = preload("res://scripts/athlete_life.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const LifeTime = preload("res://scripts/life_activity_time.gd")
const LifePhase = preload("res://scripts/npc_life_phase.gd")
const CupSchedule = preload("res://scripts/pro_cup_schedule.gd")

const TeamLife = preload("res://scripts/team_life.gd")
const Data = preload("res://scripts/game_data.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Form = preload("res://scripts/player_form.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
static var tiers: Dictionary = {}
static var division_tags: Dictionary = {}
# Pure schedule/day-type memoization. The main thread owns its usual cache.
# A dedicated world-generation coordinator owns a separate bounded cache;
# pool workers never access either mutable cache. No career state is stored.
static var _day_type_days: Dictionary = {}
static var _schedule_days: Dictionary = {}
static var _ranked_days: Dictionary = {}
static var _presence_days: Dictionary = {}
static var _cup_start_dates: Dictionary = {}
const MEMO_DAYS := 4
const MEMO_PLAYERS := 4096
# Read-only defaults only. Never assign these to a save or a player's ledger.
const _EMPTY_READ := {}
const _DAY_OFF_CHANCE := {"T1":3,"T2":3,"T3":4,"GRINDER":4,"TALENT":4,"SEMI_PRO":5,"STREAMER":5,"STUDENT":8,"CASUAL":12,"VETERAN":14}

static func _memo_day(cache: Dictionary,day: int) -> Dictionary:
	if not cache.has(day):
		if cache.size()>=MEMO_DAYS: cache.clear()
		cache[day] = {}
	var bucket: Dictionary = cache[day]
	if bucket.size()>=MEMO_PLAYERS: bucket.clear()
	return bucket

# Clear only main-thread deterministic caches at career boundaries.
static func clear_runtime_memos() -> void:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id(): return
	_day_type_days.clear()
	_schedule_days.clear()
	_ranked_days.clear()
	_presence_days.clear()
	_cup_start_dates.clear()
	_native_days.clear()

static var _generation_memo_lock := Mutex.new()
static var _generation_memos: Dictionary = {}

# Only the dedicated Thread that owns an entire newly generated career opts in.
# The lock protects registration/lookup; each returned dictionary has exactly
# one writer. Pool tasks and unrelated threads retain the uncached path.
static func begin_generation_memo() -> void:
	var thread_id := OS.get_thread_caller_id()
	if thread_id==OS.get_main_thread_id(): return
	_generation_memo_lock.lock()
	_generation_memos[thread_id] = {"day_type":{},"schedule":{},"native":{},"ranked":{},"presence":{},"cup_start":{}}
	_generation_memo_lock.unlock()

static func end_generation_memo() -> void:
	var thread_id := OS.get_thread_caller_id()
	if thread_id==OS.get_main_thread_id(): return
	_generation_memo_lock.lock()
	_generation_memos.erase(thread_id)
	_generation_memo_lock.unlock()

static func _memo_cache(kind: String) -> Variant:
	var thread_id := OS.get_thread_caller_id()
	if thread_id==OS.get_main_thread_id():
		match kind:
			"day_type": return _day_type_days
			"schedule": return _schedule_days
			"ranked": return _ranked_days
			"presence": return _presence_days
			"cup_start": return _cup_start_dates
			"native": return _native_days
		return null
	_generation_memo_lock.lock()
	var scope: Dictionary = _generation_memos.get(thread_id,{})
	var cache: Variant = scope.get(kind,null)
	_generation_memo_lock.unlock()
	return cache

static func _memo_allowed() -> bool:
	return _memo_cache("native") is Dictionary

const CUP_NAMES := {"T3":"Challenger Cup","T2":"Masters Cup","T1":"Premier Cup"}
const CUP_DAYS := 4
const CUP_INTERVAL := 14
const PRO_KINDS := ["T1","T2","T3"]
const CALENDAR_KEYS := ["pro_individual_sessions","pro_individual_minutes","pro_team_sessions","pro_team_minutes","pro_demo","pro_tactics","pro_opponent","pro_bootcamp","pro_scrims"]
const STARTER_IDS := ["npc_0000","npc_0001","npc_0002","npc_0003"]
# The native module is opt-in and not shipped with stable builds.
const NATIVE_RANK_KINDS := ["T1","T2","T3","GRINDER","TALENT","SEMI_PRO","STREAMER","STUDENT","CASUAL","VETERAN"]
static var native_ranked_enabled := ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"compute")
# Cache only deterministic daily inputs. Injury, rest, tournament commitments,
# actual queue usage, fatigue and all training progress remain live.
static var _native_days: Dictionary = {}
static var native_daily_enabled := _native_daily_supported()
const NATIVE_DAY_TYPES := ["NORMAL","LATE NIGHT","FLEX DAY","DAY LEAVE","MARATHON"]

static func _native_daily_supported() -> bool:
	if not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"compute"): return false
	var probe = ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",4,PackedFloat64Array([1,1,3,0,0,0]))
	return probe is PackedFloat64Array and probe.size()==10

static func _native_day(p:Dictionary,day:int,kind:String="") -> PackedFloat64Array:
	if day<1 or day>10000000 or Athlete.is_athlete(p): return PackedFloat64Array()
	var cache: Variant = _memo_cache("native")
	if not cache is Dictionary: return PackedFloat64Array()
	var id := str(p.get("id",""))
	if kind.is_empty(): kind=category(p)
	var reaction := rating_reaction(p,day)
	var bucket := _memo_day(cache,day)
	var cached: Array = bucket.get(id,[])
	if cached.size()==3 and cached[0]==kind and cached[1]==reaction: return cached[2]
	var code := NATIVE_RANK_KINDS.find(kind)
	if code<0: return PackedFloat64Array()
	var data = ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",4,PackedFloat64Array([id.hash(),day,code,int(reaction=="CHASE"),int(id in STARTER_IDS),int(Special.is_identity(id))]))
	if not data is PackedFloat64Array or data.size()!=10: return PackedFloat64Array()
	for value in data:
		if not is_finite(value): return PackedFloat64Array()
	if data[0]<0 or data[0]>=NATIVE_DAY_TYPES.size() or data[0]!=floorf(data[0]) or data[1]<0 or data[1]>=1440 or data[2]<0 or data[2]>=1440 or data[3]<0 or data[3]>10 or data[4] not in [0.0,1.0] or data[5]< -1 or data[5]>=1440 or data[6]<0 or data[6]>120: return PackedFloat64Array()
	bucket[id]=[kind,reaction,data]
	return data


# Identity-specific probability and a daily deterministic roll. No UI rerolls,
# no save/load rerolls, and different weekday and weekend behavior.
# Day 1 is Tuesday, 2026-12-01. Use the same origin as the UI.
static func weekday(day: int) -> int:
	return Dates.weekday(day)

static func weekend(day: int) -> bool:
	return weekday(day)>=5

# More free time, not a change to the match or skill formulas. Stable
# individual variation keeps weekend crowds from moving in lockstep.
static func weekend_interest(p: Dictionary, day: int) -> float:
	if not weekend(day): return 1.0
	var kind := category(p)
	if native_daily_enabled:
		var native := _native_day(p,day,kind)
		if not native.is_empty(): return native[9]
	var base := 1.25 if kind in PRO_KINDS else (1.45 if kind in ["GRINDER","STREAMER","TALENT"] else 1.70)
	return base+float(personal_roll(p,"weekend-interest",31))/100.0

static func personal_roll(p: Dictionary, salt: String, modulo: int) -> int:
	return posmod((str(p.get("id",""))+"/"+salt).hash()*1103515245+12345,modulo)

# New daily life decisions use mixed identity/date/salt bits; sequential NPC
# names and consecutive days must not produce correlated arrival waves.
static func life_roll(p: Dictionary,day: int,salt: String,modulo: int = 100,prepared_prefix: String = "") -> int:
	# Ranked admission can reuse the exact same identity/date bytes for
	# three salts. Unprepared callers still build their original key.
	var key := ("%s/%d/%s"%[str(p.get("id","")),day,salt]) if prepared_prefix.is_empty() else prepared_prefix+salt
	var x := key.hash() & 0xffffffff
	x = ((x ^ (x >> 16))*0x45d9f3b) & 0xffffffff
	x = ((x ^ (x >> 16))*0x45d9f3b) & 0xffffffff
	x = x ^ (x >> 16)
	return posmod(x,maxi(1,modulo))

# Personal days away from the game are distinct from a preference not to queue.
# Keep the introductory friends and exceptional marathon/leave days intact.
static func personal_day_off(p: Dictionary,day: int) -> bool:
	if native_daily_enabled:
		var native := _native_day(p,day)
		if not native.is_empty(): return native[4]==1.0
	if day==1 or day_type(p,day)!="NORMAL":
		return false
	var kind := category(p)
	var chance := int(_DAY_OFF_CHANCE.get(kind,8))
	return life_roll(p,day,"real-life-day-off")<chance

# A profession is not a Counter-Strike combat role or a skill bonus.
# The same physical person retains this career background across accounts.
static func dota_occupation(p: Dictionary) -> String:
	var kind := str(p.get("npc_occupation",""))
	if kind in ["DOTA_PRO","DOTA_STREAMER"]: return kind
	# Compatibility for old saves and transient snapshots.
	if kind=="PERFORMER" and str(p.get("performer_schedule_profile","")) in ["DOTA_PRO","DOTA_FLEX"]:
		return "DOTA_STREAMER" if str(p.get("npc_occupation_label_ru","")).begins_with("Стример") else "DOTA_PRO"
	return ""

static func dota_occupation_label(p: Dictionary,ru: bool) -> String:
	if bool(p.get("is_alias",false)) or str(p.get("id","")).begins_with("npc_alt_"): return ""
	match dota_occupation(p):
		"DOTA_PRO": return "Профессиональный игрок в Доту" if ru else "Professional Dota 2 player"
		"DOTA_STREAMER": return "Стример Dota 2" if ru else "Dota 2 streamer"
	return ""

# Performers have identity-seeded production schedules. These are fictional
# calendar commitments, not claims about a public person's private itinerary.
static func _performer_work_window(p: Dictionary,day: int) -> Vector2i:
	var profile := str(p.get("performer_schedule_profile","SCREEN"))
	# Other esports are real time commitments, not CS practice. Use the same
	# deterministic work-window gate as other occupations; no extra daily simulation.
	if profile in ["DOTA_PRO","DOTA_FLEX"]:
		var full_time := profile=="DOTA_PRO"
		var week_day := posmod(day-1,7)
		var intensive_week := life_roll(p,day-week_day,"dota-intensive-week",100)<24
		var chance_dota := (97 if full_time else 79) if not weekend(day) else (72 if full_time else 45)
		if intensive_week: chance_dota=99 if full_time else 87
		if life_roll(p,day,"dota-duty",100)>=chance_dota: return Vector2i.ZERO
		var start_dota := 10*60+15*life_roll(p,day,"dota-start",9)
		var duration_dota := (8*60 if full_time else 5*60)+15*life_roll(p,day,"dota-duration",9)
		if intensive_week: duration_dota+=90
		return Vector2i(start_dota,mini(1440,start_dota+duration_dota))
	var music := profile=="MUSIC"
	var is_weekend := weekend(day)
	var chance := 90
	if music: chance=86
	if is_weekend: chance=72 if music else 54
	if life_roll(p,day,"performer-work",100)>=chance: return Vector2i.ZERO
	var start := 0
	var duration := 0
	if music:
		start=10*60+15*life_roll(p,day,"performer-start",13)
		duration=7*60+15*life_roll(p,day,"performer-duration",17)
		if is_weekend and life_roll(p,day,"performer-show",100)<55:
			start=15*60+15*life_roll(p,day,"performer-show-start",5)
			duration=6*60+15*life_roll(p,day,"performer-show-duration",9)
	else:
		var start_hour := 7
		var duration_hours := 9
		var duration_steps := 13
		if is_weekend:
			start_hour=8
			duration_hours=8
			duration_steps=9
		start=start_hour*60+15*life_roll(p,day,"performer-start",9)
		duration=duration_hours*60+15*life_roll(p,day,"performer-duration",duration_steps)
	return Vector2i(start,mini(1440,start+duration))

# Work and school are obligations, unlike a voluntary queue preference.
# Commuting is included in the appointment, not treated as an all-day lock.
static func work_window(p: Dictionary,day: int) -> Vector2i:
	if Athlete.is_athlete(p): return Vector2i.ZERO
	if not dota_occupation(p).is_empty():
		# A legitimately earned CS club contract takes priority over the old
		# Dota occupation. Do not invent simultaneous full-time jobs.
		if not str(p.get("career_life",{}).get("club","")).is_empty(): return Vector2i.ZERO
		return _performer_work_window(p,day)
	if str(p.get("npc_occupation",""))=="PERFORMER": return _performer_work_window(p,day)
	if weekend(day): return Vector2i.ZERO
	return _ordinary_work_span(p,day,category(p,true))

static func _ordinary_work_span(p: Dictionary,day: int,kind: String) -> Vector2i:
	if kind!="STUDENT" and kind!="CASUAL": return Vector2i.ZERO
	if day==1 and str(p.get("id","")) in STARTER_IDS: return Vector2i.ZERO
	if kind=="CASUAL" and day_type(p,day)=="DAY LEAVE": return Vector2i.ZERO
	var travel:=15+15*personal_roll(p,"commute-minutes",2)
	if kind=="STUDENT": return Vector2i(480-travel,900+travel)
	var start:=((12 if chronotype(p)=="MORNING" else 8)+personal_roll(p,"work-shift",3))*60
	return Vector2i(start-travel,mini(1440,start+480+travel))

static func work_status(p: Dictionary,day: int,minute: int) -> String:
	var span:=work_window(p,day)
	if minute<span.x or minute>=span.y: return ""
	return "AT SCHOOL" if category(p,true)=="STUDENT" else "AT WORK"

# Pure identity/date choices. An errand that crosses midnight is not
# recreated as a second errand in the morning of its starting day.
static func errand_window(p: Dictionary,day: int) -> Vector2i:
	if native_daily_enabled:
		var native:=_native_day(p,day)
		if not native.is_empty():
			if native[5]<0.0: return Vector2i.ZERO
			var start:=int(native[5])
			var window:=schedule(p,day)
			if window.x>window.y and start<window.y: start+=1440
			return Vector2i(start,start+int(native[6]))
	if day==1 or day_type(p,day)!="NORMAL" or life_roll(p,day,"real-life-errand")>=38: return Vector2i.ZERO
	var window:=schedule(p,day)
	var span:=posmod(window.y-window.x,1440)
	if span<240: return Vector2i.ZERO
	var start:=window.x+60+life_roll(p,day,"errand-start",maxi(1,span-180))
	return Vector2i(start,start+30+15*life_roll(p,day,"errand-length",7))

# Clocked FACEIT checks read the same two dates repeatedly. Only cache
# deterministic identity/day rolls, never availability or the player itself.
# Today and yesterday can have different reactions after a same-day change.
class _PresenceDay:
	var date: int
	var kind: String
	var reaction: String
	var prior_reaction: String
	var native_daily: bool
	var day_off: bool
	var errands_ready := false
	var errand: Vector2i
	var prior_errand: Vector2i
	var windows_ready := false
	var window: Vector2i
	var prior_window: Vector2i
	var lunch_base: Vector2i
	var dinner_base: Vector2i
	var ordinary_work_ready := false
	var ordinary_work: Vector2i
	# Only an exact schedule intersection (ordinary shift + ranked hours).
	# Never store a successful availability decision.
	var open_minute: int=-1

static func _presence_day(p: Dictionary,day: int,kind: String,reaction: String) -> _PresenceDay:
	if day<1: return null
	var cache: Variant=_memo_cache("presence")
	if not cache is Dictionary: return null
	var id:=str(p.get("id",""))
	if id.is_empty(): return null
	var prior:=rating_reaction(p,day-1) if day!=1 else reaction
	# Keep one plan per identity; replace it on first use, not a bulk
	# destruction of every NPC's plan on the same calendar tick.
	var plan: _PresenceDay=cache.get(id)
	if plan!=null and plan.date==day and plan.kind==kind and plan.reaction==reaction and plan.prior_reaction==prior and plan.native_daily==native_daily_enabled:
		return plan
	if plan==null and cache.size()>=MEMO_PLAYERS: return null
	plan=_PresenceDay.new()
	plan.date=day
	plan.kind=kind
	plan.reaction=reaction
	plan.prior_reaction=prior
	plan.native_daily=native_daily_enabled
	plan.day_off=personal_day_off(p,day)
	cache[id]=plan
	return plan

# Within an already-verified daily plan the normal commute depends only on
# its stable seed/category/reaction. Mix membership can hide a different
# category for work; Dota and performers have their own live profession.
static func _presence_work_status(p: Dictionary,day: int,minute: int,plan: _PresenceDay) -> String:
	if plan==null or plan.kind=="SEMI_PRO": return work_status(p,day,minute)
	var occupation:=str(p.get("npc_occupation",""))
	if occupation=="PERFORMER" or occupation=="DOTA_PRO" or occupation=="DOTA_STREAMER": return work_status(p,day,minute)
	if not plan.ordinary_work_ready:
		plan.ordinary_work=Vector2i.ZERO if weekend(day) else _ordinary_work_span(p,day,plan.kind)
		plan.ordinary_work_ready=true
	var span:=plan.ordinary_work
	if minute<span.x or minute>=span.y: return ""
	return "AT SCHOOL" if plan.kind=="STUDENT" else "AT WORK"

static func _personal_errand(p: Dictionary,day: int,minute: int,plan: _PresenceDay=null) -> bool:
	if plan!=null and not plan.errands_ready:
		plan.errand=errand_window(p,day)
		plan.prior_errand=errand_window(p,day-1) if day!=1 else Vector2i.ZERO
		plan.errands_ready=true
	var today:=plan.errand if plan!=null else errand_window(p,day)
	if minute>=today.x and minute<today.y: return true
	if day==1: return false
	var previous:=plan.prior_errand if plan!=null else errand_window(p,day-1)
	return previous.y>1440 and minute>=maxi(0,previous.x-1440) and minute<previous.y-1440

static func _meal_base(p: Dictionary,day: int,evening: bool,plan: _PresenceDay) -> Vector2i:
	var base:=Vector2i.ZERO
	if plan!=null: base=plan.dinner_base if evening else plan.lunch_base
	if base.y==0:
		base.x=(1080 if evening else 720)+15*life_roll(p,day,"meal-evening" if evening else "meal-midday",5)
		if not evening and chronotype(p)=="NIGHT": base.x+=120
		base.y=15+15*personal_roll(p,"meal-length",2)
		if plan!=null:
			if evening: plan.dinner_base=base
			else: plan.lunch_base=base
	return base

# Meals are flexible: a real ongoing activity takes priority. Reservations
# can move a meal on the very next call, even at the same game minute.
static func _shift_meal(p: Dictionary,day: int,base: Vector2i,latest_start: int=1440) -> Vector2i:
	var start:=base.x
	var duration:=base.y
	if start>latest_start: return Vector2i.ZERO
	var origin:=LifeTime.stamp(day,0)
	# At most a few recent intervals; walk until the meal no longer overlaps.
	var intervals := LifeTime.entries(p)
	if LifeTime.native_queries_enabled and intervals.size()>=LifeTime.NATIVE_MIN_ROWS:
		var shifted:=LifeTime.query_native(intervals,LifeTime.IntervalQuery.MEAL,origin+start,duration,origin+latest_start)
		if shifted==LifeTime.NATIVE_BLOCKED: return Vector2i.ZERO
		if shifted!=LifeTime.NATIVE_REFUSED:
			start=shifted-origin
			return Vector2i(start,mini(1440,start+duration)) if start<1440 else Vector2i.ZERO
	for pass_index in range(intervals.size()+1):
		var shifted:=start
		for row in intervals:
			if not row is Dictionary or str(row.get("kind",""))=="SLEEPING": continue
			var left:=int(row.get("start",LifeTime.NONE))-origin
			var right:=int(row.get("end",LifeTime.NONE))-origin
			if start<right and left<start+duration: shifted=maxi(shifted,right)
		if shifted==start: break
		if shifted>latest_start: return Vector2i.ZERO
		start=shifted
	return Vector2i(start,mini(1440,start+duration)) if start<1440 else Vector2i.ZERO

static func meal_window(p: Dictionary,day: int,evening: bool,plan: _PresenceDay=null) -> Vector2i:
	if day==1 or Athlete.is_athlete(p): return Vector2i.ZERO
	return _shift_meal(p,day,_meal_base(p,day,evening,plan))

enum PersonalGate { FREE, BUSY, INTERVALS_CLEAR }

# DM only, at the same clock instant as commitment(). A shifted meal starts
# at its base or at a non-sleeping interval's end. If both bases plus their
# real durations are past and every end is <= now - the longer duration,
# neither meal can cover now. No interval can be active either. A failed
# proof is never a busy decision; it executes the original queries below.
static func _dm_past_intervals(p: Dictionary,day: int,minute: int,plan: _PresenceDay,lunch: Vector2i) -> bool:
	if not LifeTime.native_dm_intervals_enabled or plan==null or day<=1 or day>10000000 or minute<1080 or minute>=1440 or minute<lunch.x+lunch.y or p.is_read_only(): return false
	var id: Variant=p.get("id")
	if not id is String or not id.begins_with("npc_") or id.length()<=4 or bool(p.get("is_alias",false)): return false
	var suffix: String=id.substr(4)
	if suffix.unicode_at(0)<48 or suffix.unicode_at(0)>57 or not suffix.is_valid_int(): return false
	var state: Variant=p.get("npc_activity")
	if not state is Dictionary or state.is_read_only() or state.get("calendar_dec_2026")!=true or not state.get("days") is Dictionary or not state.get("weeks") is Dictionary: return false
	if not (state.get("until") is int or state.get("until") is float): return false
	var rows: Variant=p.get("life_intervals")
	if not rows is Array or rows.size()<LifeTime.NATIVE_MIN_ROWS or rows.size()>64: return false
	# Do not advance the old lazily memoized dinner on a failed lunch proof.
	var dinner:=plan.dinner_base if plan.dinner_base.y!=0 else _meal_base(p,day,true,null)
	if lunch.y<=0 or dinner.y<=0 or minute<dinner.x+dinner.y: return false
	var cutoff:=LifeTime.stamp(day,minute-maxi(lunch.y,dinner.y))
	if ClassDB.class_call_static(&"NRNativeCoreV1",&"dm_past_intervals_v1",rows,cutoff)!=true: return false
	plan.dinner_base=dinner # The original clear path reached dinner as well.
	return true

static func _flexible_gate(p: Dictionary,day: int,minute: int,plan: _PresenceDay,dm_intervals: bool) -> int:
	# The introductory day has no life events, errands or meals.
	if day==1: return PersonalGate.FREE
	if LifePhase.event_busy(p,day,minute) or _personal_errand(p,day,minute,plan): return PersonalGate.BUSY
	# Meals can shift later, never earlier than noon / 18:00.
	if minute<720 or Athlete.is_athlete(p): return PersonalGate.FREE
	var lunch:=_meal_base(p,day,false,plan)
	if dm_intervals and _dm_past_intervals(p,day,minute,plan,lunch): return PersonalGate.INTERVALS_CLEAR
	var midday := _shift_meal(p,day,lunch,minute)
	if minute>=midday.x and minute<midday.y: return PersonalGate.BUSY
	if minute>=1080:
		var dinner := _shift_meal(p,day,_meal_base(p,day,true,plan),minute)
		if minute>=dinner.x and minute<dinner.y: return PersonalGate.BUSY
	return PersonalGate.FREE

static func flexible_busy(p: Dictionary,day: int,minute: int,plan: _PresenceDay=null) -> bool:
	return _flexible_gate(p,day,minute,plan,false)==PersonalGate.BUSY

static func personal_gate(p: Dictionary,day: int,minute: int,dm_intervals: bool,known_kind: String="") -> int:
	if Athlete.is_athlete(p): return PersonalGate.BUSY if not Athlete.duty(p,day,minute).is_empty() else PersonalGate.FREE
	var plan:=_presence_day(p,day,category(p) if known_kind.is_empty() else known_kind,rating_reaction(p,day))
	var off:=plan.day_off if plan!=null else personal_day_off(p,day)
	if off or not _presence_work_status(p,day,minute,plan).is_empty(): return PersonalGate.BUSY
	return _flexible_gate(p,day,minute,plan,dm_intervals)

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

static func rating_reaction(p: Dictionary, day: int) -> String:
	var state: Dictionary = p.get("ranked_psychology",_EMPTY_READ)
	if day>int(state.get("until",0)): return ""
	return str(state.get("reaction",""))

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

const RANKED_ARRIVAL_BASE := {"T1":16,"T2":20,"T3":25,"GRINDER":38,"TALENT":35,"SEMI_PRO":28,"STREAMER":31,"STUDENT":24,"CASUAL":22,"VETERAN":15}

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
	if kind=="GRINDER": return 1.38
	if kind=="STREAMER" and p.get("npc_occupation","")!="PERFORMER": return 0.88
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
		chance *= weekend_interest(p,day)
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

static func day_type(p: Dictionary, day: int) -> String:
	if Athlete.is_athlete(p): return "NORMAL"
	var kind := category(p)
	if native_daily_enabled:
		var native := _native_day(p,day,kind)
		if not native.is_empty(): return NATIVE_DAY_TYPES[int(native[0])]
	var id := str(p.get("id",""))
	var reaction := rating_reaction(p,day)
	var cache: Variant = _memo_cache("day_type")
	if not cache is Dictionary: return _day_type_uncached(p,day,kind,reaction)
	var bucket := _memo_day(cache,day)
	var cached: Array = bucket.get(id,[])
	if cached.size()==3 and cached[0]==kind and cached[1]==reaction:
		return str(cached[2])
	var result := _day_type_uncached(p,day,kind,reaction)
	bucket[id] = [kind,reaction,result]
	return result

static func _day_type_uncached(p: Dictionary,day: int,kind: String,reaction: String) -> String:
	if day==1 and str(p.get("id","")) in STARTER_IDS:
		return "NORMAL"
	if reaction=="CHASE": return "LATE NIGHT"
	var is_workday := not weekend(day)
	var chance := _roll(p,day,"exception-v2")
	if kind in PRO_KINDS:
		# Rare fictional late-night session, never overrides club commitments.
		if chance < 4:
			return "LATE NIGHT"
		if chance < 9:
			return "FLEX DAY"
		return "NORMAL"
	if kind=="CASUAL" and is_workday and chance<3:
		return "DAY LEAVE"
	if not is_workday and kind in ["CASUAL","STUDENT","GRINDER","STREAMER","TALENT","SEMI_PRO"] and chance<18:
		return "MARATHON"
	if chance<12:
		return "FLEX DAY"
	return "NORMAL"

static func marathon(p: Dictionary, day: int) -> bool:
	return day_type(p,day) in ["DAY LEAVE","MARATHON"]

static func _load_clubs() -> void:
	if not division_tags.is_empty():
		return
	for division in Data.scene_rosters():
		var tags: Array = []
		for team in division["teams"]:
			var tag := str(team["tag"])
			tiers[tag] = str(division["tier"])
			tags.append(tag)
		division_tags[str(division["tier"])] = tags

static func entrants(teams: Array, edition: int) -> Array:
	var tags: Array = []
	if teams.is_empty():
		return tags
	var offset := posmod((edition-1)*3,teams.size())
	for i in range(mini(3,teams.size())):
		var team = teams[(offset+i)%teams.size()]
		tags.append(str(team["tag"]) if team is Dictionary else str(team))
	return tags

static func category(p: Dictionary,ignore_mix: bool=false) -> String:
	var life: Dictionary=p.get("career_life",_EMPTY_READ)
	var club := str(life.get("club", ""))
	if not club.is_empty():
		_load_clubs()
		return str(life.get("club_tier",tiers.get(club,"T3")))
	if str(p.get("npc_category", "")) == "STREAMER" or bool(p.get("streamer_pack", false)):
		return "STREAMER"
	var development: Dictionary=p.get("development",_EMPTY_READ)
	var age := int(development.get("age", 23))
	if not ignore_mix and not str(life.get("mix","")).is_empty():
		return "SEMI_PRO"
	if age >= 32:
		return "VETERAN"
	# Adult entrants do not all lose their competitive ambition at 21.
	# School-age behavior, established club/mix schedules, actual fatigue,
	# injury, daily/weekly budgets and free-time gates remain authoritative.
	var spec: Variant=p.get("generation_v2")
	if spec is Dictionary and not spec.is_empty() and age>=21:
		var direction := Attributes.GenerationBlueprint.career_direction(spec)
		if direction=="CASUAL": return "CASUAL"
		if direction=="COMPETITIVE" and age<29:
			if str(development.get("talent_class","")) in ["PRODIGY","TALENT"] and float(p.get("skill",0.0))>=45.0:
				return "TALENT"
			return "GRINDER"
	if age <= 20 and float(p.get("skill", 0.0)) >= 60.0:
		return "TALENT"
	if str(p.get("npc_category",""))=="GRINDER" or absi(str(p.get("id","")).hash()) % 100 < 18:
		return "GRINDER"
	return "STUDENT" if age<21 else "CASUAL"

static func _roll(p: Dictionary, day: int, salt: String) -> int:
	return absi(("%s/%d/%s" % [p.get("id",""), day, salt]).hash()) % 100

# One physical person owns the ledger, not the FACEIT account. Retain two
# weeks so a map crossing midnight never resets another day's usage.
static func ledger(p: Dictionary) -> Dictionary:
	var raw: Variant=p.get("npc_activity")
	var s: Dictionary = raw if raw is Dictionary else {}
	if not s.get("days") is Dictionary:
		s["days"] = {}
	if not s.get("weeks") is Dictionary or not bool(s.get("calendar_dec_2026",false)):
		# Rebuild from retained exact daily usage when week boundaries change.
		s["weeks"] = {}
		for key in s["days"]:
			var wk := str(Dates.week(int(key)))
			s["weeks"][wk] = int(s["weeks"].get(wk,0))+int(s["days"][key])
		s["calendar_dec_2026"] = true
	if not (s.get("until") is int or s.get("until") is float):
		s["until"] = 0
	# All migration above already touched the actual dictionary when it
	# existed. Replacing the same writable key with the same object is a
	# no-op; new/invalid ledgers and read-only input retain the old write.
	if not raw is Dictionary or p.is_read_only(): p["npc_activity"] = s
	return s

# Record only completed professional work. Scheduled or cancelled activities
# never create calendar entries; queue counters keep their separate two-week retention.
static func record_calendar(p: Dictionary,day: int,key: String,amount: int=1) -> void:
	if p.is_empty() or day<1 or amount<=0 or not (key in CALENDAR_KEYS): return
	var s:=ledger(p)
	var raw_calendar: Variant=s.get("calendar",{})
	var calendar: Dictionary={}
	if raw_calendar is Dictionary: calendar=raw_calendar
	var stamp:=str(day)
	var raw_entry: Variant=calendar.get(stamp,{})
	var entry: Dictionary={}
	if raw_entry is Dictionary: entry=raw_entry
	var raw_value: Variant=entry.get(key,0)
	var previous:=0
	if raw_value is int or raw_value is float:
		if is_finite(float(raw_value)): previous=maxi(0,int(raw_value))
	entry[key]=previous+amount
	calendar[stamp]=entry
	s["calendar"]=calendar

static func week(day: int) -> int:
	return Dates.week(day)

static func display_category(p: Dictionary) -> String:
	return "ATHLETE" if Athlete.is_athlete(p) else category(p)

static func count(p: Dictionary, day: int) -> int:
	return int(ledger(p)["days"].get(str(day),0))

static func week_count(p: Dictionary, day: int) -> int:
	return int(ledger(p)["weeks"].get(str(week(day)),0))

# The complete event is reserved, including group-stage off-days and
# the final day. Archives also cover queries during clock catch-up.
static func tournament(c: Dictionary, p: Dictionary, day: int) -> String:
	var club := str(p.get("career_life",{}).get("club",""))
	if club.is_empty():
		return ""
	var cups: Dictionary = c.get("tournaments",{})
	# Do not allocate a merged archive for every player; filter by date first.
	var planned_format := CupSchedule.enabled(cups) and day>=int(cups["pro_calendar"]["first_anchor"])-1
	for events in [cups.get("events",[]),cups.get("archive",[])]:
		for event in events:
			if not event is Dictionary: continue
			if CupSchedule.is_playoff(event):
				if CupSchedule.maps_on(event,club,day)>0: return str(event["name"])
				continue
			var stage := day-int(event.get("start",-100))
			if stage>=0 and stage<CUP_DAYS and club in event.get("teams",[]):
				return str(event.get("name","Club tournament"))
	if planned_format: return ""
	var upcoming := int(cups.get("next_start",-1))
	if upcoming>0: upcoming=cup_start_on_or_after(upcoming)
	if upcoming>0 and day>=upcoming:
		var cycle:=0
		while day>=upcoming+CUP_INTERVAL:
			upcoming=cup_start_on_or_after(upcoming+CUP_INTERVAL)
			cycle+=1
		var stage:=day-upcoming
		if stage>=0 and stage<CUP_DAYS:
			_load_clubs()
			var tier := Data.current_tier(c,club,str(tiers.get(club,"")))
			if club in entrants(_division(c,tier),int(cups.get("edition",0))+1+cycle):
				return str(CUP_NAMES.get(tier,"Club tournament"))
	return ""

static func club_day(c: Dictionary, p: Dictionary, day: int) -> bool:
	return not tournament(c,p,day).is_empty()

static func amateur_day(p: Dictionary, day: int) -> bool:
	return weekend(day) and not str(p.get("career_life",{}).get("mix","")).is_empty() and str(p.get("career_life",{}).get("club","")).is_empty()

# Every division uses the same deterministic rotating schedule, whether or
# not the human has a contract. Wednesday is the midweek round; weekends
# have two rounds. Existing cup days remain protected from double-booking.
static func cup_start_on_or_after(day: int) -> int:
	# Only the weekday and fixed calendar breaks determine this conversion.
	# Do not memoize tournament entries, standings, bookings, or matchdays.
	var cache: Variant=_memo_cache("cup_start")
	if not cache is Dictionary: return LifePhase.cup_start(day)
	if cache.has(day): return int(cache[day])
	var start:=LifePhase.cup_start(day)
	if cache.size()>=64: cache.clear()
	cache[day]=start
	return start

static func regular_matchday(c: Dictionary,day: int) -> bool:
	if weekday(day) not in [2,5,6] or LifePhase.offseason(day): return false
	var cups: Dictionary=c.get("tournaments",{})
	if CupSchedule.enabled(cups) and day>=int(cups["pro_calendar"]["first_anchor"])-1:
		for tier: String in CupSchedule.TIERS:
			if CupSchedule.regular_allowed(cups,tier,day): return true
		return false
	for e in cups.get("events",[]):
		if CupSchedule.is_playoff(e): continue
		var stage := day-int(e.get("start",day+1))
		if stage>=0 and stage<CUP_DAYS: return false
	for e in cups.get("archive",[]):
		if CupSchedule.is_playoff(e): continue
		var stage := day-int(e.get("start",day+1))
		if stage>=0 and stage<CUP_DAYS: return false
	# Dictionary.get evaluates a fallback eagerly, even for known schedules.
	var next := int(cups["next_start"]) if cups.has("next_start") else cup_start_on_or_after(int(c.get("day",1))+2)
	next=cup_start_on_or_after(next)
	while day>=next+CUP_INTERVAL: next=cup_start_on_or_after(next+CUP_INTERVAL)
	return day<next or day-next>=CUP_DAYS

# Static tables are seed data only. Another save may have promoted a
# different eight clubs, including in the same simulated week.
static func _division(c: Dictionary,tier: String) -> Array:
	return Data.division_slots(c,tier,division_tags.get(tier,[]))

# Circle rotation: each club has exactly one symmetric opponent per round;
# an odd division has a rotating bye instead of a duplicated participant.
static func regular_opponent(tag: String,day: int,c: Dictionary={}) -> String:
	_load_clubs()
	var pool := _division(c,Data.current_tier(c,tag,str(tiers.get(tag,""))))
	var index := pool.find(tag)
	if index<0 or pool.size()<2: return ""
	var size := pool.size()+posmod(pool.size(),2)
	var rotation := week(day)*3+([2,5,6].find(weekday(day)))
	var slot := 0 if index==0 else 1+posmod(index-1-rotation,size-1)
	var other_slot := size-1-slot
	var other := 0 if other_slot==0 else 1+posmod(other_slot-1+rotation,size-1)
	return str(pool[other]) if other<pool.size() else ""

static func regular_fixture(c: Dictionary,day: int,club: String = "") -> Dictionary:
	var tag := club
	if tag.is_empty():
		var deal: Dictionary=c.get("pro_career",{}).get("contract",{})
		tag=str(deal.get("tag",""))
		if tag.is_empty() or day<int(deal.get("start",1)) or day>=int(deal.get("end",0)): return {}
	if not regular_matchday(c,day): return {}
	_load_clubs()
	var tier := Data.current_tier(c,tag,str(tiers.get(tag,"")))
	if not CupSchedule.regular_allowed(c.get("tournaments",{}),tier,day): return {}
	var opponent := regular_opponent(tag,day,c)
	if opponent.is_empty(): return {}
	return {"tag":tag,"opponent":opponent,"tier":tier}

static func regular_fixtures(c: Dictionary,day: int) -> Array:
	var fixtures: Array = []
	if not regular_matchday(c,day): return fixtures
	_load_clubs()
	var cups: Dictionary = c.get("tournaments",{})
	for tier in ["T1","T2","T3"]:
		if not CupSchedule.regular_allowed(cups,tier,day): continue
		for tag in _division(c,tier):
			var other := regular_opponent(str(tag),day,c)
			if not other.is_empty() and str(tag)<other:
				fixtures.append({"tag":str(tag),"opponent":other,"tier":tier})
	return fixtures

# The group stage has three actual pairings, not four days of blanket lockout.
# Future finals are tentative until all group results exist.
static func _cup_maps_for(club: String,tags: Array,stage: int,event: Dictionary={}) -> int:
	if tags.size()<3 or not club in tags: return 0
	if stage>=0 and stage<3:
		var pair: Array=[[0,1],[1,2],[0,2]][stage]
		return 1 if club in [tags[pair[0]],tags[pair[1]]] else 0
	if stage==3:
		if event.get("matches",[]).size()>=3:
			var cup=load("res://scripts/tournaments.gd")
			return 3 if club in cup.standings(event).slice(0,2) else 0
		return 3
	return 0

static func pending_club_fixture(c: Dictionary,p: Dictionary,day: int) -> Dictionary:
	var club:=str(p.get("career_life",{}).get("club",""))
	if club.is_empty(): return {}
	var cups: Dictionary=c.get("tournaments",{})
	if day<=int(cups.get("last_day",-2147483648)): return {}
	for event in cups.get("events",[]):
		if not event is Dictionary or bool(event.get("finished",false)) or bool(event.get("recovery_blocked",false)): continue
		if CupSchedule.is_playoff(event):
			var knockout_maps := CupSchedule.maps_on(event,club,day)
			if knockout_maps>0: return {"kind":"IN TOURNAMENT","maps":knockout_maps}
			continue
		var stage:=day-int(event.get("start",day+1))
		if stage<0 or stage>=CUP_DAYS: continue
		var maps:=_cup_maps_for(club,event.get("teams",[]),stage,event)
		if maps>0: return {"kind":"IN TOURNAMENT","maps":maps}
	if CupSchedule.enabled(cups) and day>=int(cups["pro_calendar"]["first_anchor"])-1:
		if not regular_fixture(c,day,club).is_empty(): return {"kind":"TEAM MATCH DAY","maps":1}
		return {}
	var upcoming:=int(cups.get("next_start",-2147483648))
	if upcoming!=-2147483648: upcoming=cup_start_on_or_after(upcoming)
	if upcoming!=-2147483648 and day>=upcoming:
		var cycle:=0
		while day>=upcoming+CUP_INTERVAL:
			upcoming=cup_start_on_or_after(upcoming+CUP_INTERVAL)
			cycle+=1
		var stage:=day-upcoming
		if stage<CUP_DAYS:
			_load_clubs()
			var tier := Data.current_tier(c,club,str(tiers.get(club,"")))
			var tags:=entrants(_division(c,tier),int(cups.get("edition",0))+1+cycle)
			var maps:=_cup_maps_for(club,tags,stage)
			if maps>0: return {"kind":"IN TOURNAMENT","maps":maps}
	if not regular_fixture(c,day,club).is_empty(): return {"kind":"TEAM MATCH DAY","maps":1}
	return {}

static func pending_amateur_maps(c: Dictionary,p: Dictionary,day: int) -> int:
	var life: Dictionary=p.get("career_life",{})
	if not str(life.get("club","")).is_empty(): return 0
	var event: Dictionary=c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{})
	var id:=str(p.get("id",""))
	var reserved: Dictionary=event.get("reserved",{})
	if int(event.get("day",-2147483648))==day and reserved.has(id) and str(life.get("mix",""))==str(reserved[id]):
		return 3 if int(event.get("round",0))==1 and int(event.get("final_bo",1))==3 else 1
	return 0

# A weekend mix is booked only if its actual pairing exists. Do not book
# teams already entered in the amateur cup, or replay legacy daily fixtures.
static func pending_mix_fixture(c: Dictionary,p: Dictionary,day: int) -> bool:
	if not amateur_day(p,day): return false
	var world: Dictionary=c.get("living_world",{})
	if day<=int(c.get("day",day)) and int(world.get("mix_fixture_pending_day",LifeTime.NONE))!=day: return false
	var event: Dictionary=c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{})
	var reserved: Array=event.get("reserved",{}).values() if int(event.get("day",LifeTime.NONE))==day else []
	var tag:=str(p.get("career_life",{}).get("mix",""))
	var keys: Array=world.get("mixes",{}).keys().filter(func(key):return not str(key) in reserved)
	var index:=keys.find(tag)
	return index>=0 and (index%2==1 or index+1<keys.size())

# Only for one read-only fixture scan between yields. These keys describe
# team-wide bookings, not eligibility. Callers must still read each person's
# current club/mix, bench flag, reservations and condition before deciding.
class FixtureView:
	var clubs: Dictionary = {}
	var paired_mixes: Dictionary = {}
	var mixes_ready := false
	var mixes_canonical := true

static func fixture_view(minute: int) -> FixtureView:
	return FixtureView.new() if minute>=LifeTime.PREP_START and minute<1440 else null

static func _projected_club(c: Dictionary,p: Dictionary,day: int,view: FixtureView) -> Dictionary:
	var club:=str(p.get("career_life",_EMPTY_READ).get("club",""))
	if club.is_empty(): return _EMPTY_READ
	if not view.clubs.has(club): view.clubs[club]=pending_club_fixture(c,p,day)
	return view.clubs[club]

static func _projected_mix(c: Dictionary,p: Dictionary,day: int,view: FixtureView) -> bool:
	if not amateur_day(p,day): return false
	var world: Dictionary=c.get("living_world",_EMPTY_READ)
	if day<=int(c.get("day",day)) and int(world.get("mix_fixture_pending_day",LifeTime.NONE))!=day: return false
	if not view.mixes_ready:
		view.mixes_ready=true
		var event: Dictionary=c.get("pro_career",_EMPTY_READ).get("amateur_circuit",_EMPTY_READ).get("event",_EMPTY_READ)
		var reserved: Array=event.get("reserved",_EMPTY_READ).values() if int(event.get("day",LifeTime.NONE))==day else []
		var count:=0
		var last: String=""
		for key in world.get("mixes",_EMPTY_READ):
			# Retain Variant comparison semantics for noncanonical saves.
			if not key is String:
				view.mixes_canonical=false
				view.paired_mixes.clear()
				break
			if key in reserved: continue
			view.paired_mixes[key]=true
			last=key
			count+=1
		# The original even/odd test excludes only the final unpaired team.
		if count%2==1: view.paired_mixes.erase(last)
	if not view.mixes_canonical: return pending_mix_fixture(c,p,day)
	return view.paired_mixes.has(str(p.get("career_life",_EMPTY_READ).get("mix","")))

static func _pending_blocks(c: Dictionary,p: Dictionary,day: int,ignore_team_reservation: bool=false) -> Array:
	var blocks: Array=[]
	var fixture:=pending_club_fixture(c,p,day)
	var phase: Dictionary=p.get("life_phase_v1",{})
	var bench:=int(phase.get("day",0))==day and bool(phase.get("bench",false))
	var maps:=0 if bench else int(fixture.get("maps",0))
	if maps>0:
		blocks.append({"kind":str(fixture["kind"]),"span":Vector2i(LifeTime.PREP_START,mini(1440,LifeTime.FIXTURE_TIME+maps*100))})
	var amateur:=pending_amateur_maps(c,p,day)
	if amateur>0 or pending_mix_fixture(c,p,day): blocks.append({"kind":"TEAM MATCH DAY","span":Vector2i(LifeTime.PREP_START,mini(1440,LifeTime.FIXTURE_TIME+maxi(1,amateur)*100))})
	var id:=str(p.get("id",""))
	if not ignore_team_reservation:
		for span in TeamLife.session_spans(c,id,day):
			blocks.append({"kind":"TEAM PRACTICE","span":span})
	var personal: Dictionary=p.get("npc_activity",{})
	if int(personal.get("training_plan_day",LifeTime.NONE))==day:
		var start:=int(personal.get("training_plan_minute",0))
		blocks.append({"kind":"TRAINING","span":Vector2i(start,start+LifeTime.TRAIN_MINUTES)})
	if int(personal.get("sleep_plan_day",LifeTime.NONE))==day:
		var day_start:=LifeTime.stamp(day,0)
		var left:=maxi(0,int(personal.get("sleep_plan_start",day_start))-day_start)
		var right:=mini(1440,int(personal.get("sleep_plan_end",day_start))-day_start)
		if left<right: blocks.append({"kind":"SLEEPING","span":Vector2i(left,right)})
	return blocks

# Keep the half-open interval shared with the status/priority path below.
# A plan can start on the previous day and its wake credit can change the
# right edge during this very poll. Never infer a bedtime from the hour.
static func _reserved_sleep(personal: Dictionary,day: int,minute: int,background: bool) -> bool:
	if int(personal.get("sleep_plan_day",LifeTime.NONE))!=day: return false
	var day_start:=LifeTime.stamp(day,0)
	var left:=maxi(0,int(personal.get("sleep_plan_start",day_start))-day_start)
	var right:=mini(1440,int(personal.get("sleep_plan_end",day_start))-day_start)
	return left<right and (background or (minute>=left and minute<right))

# Borrow the tournament ledger for one synchronous admission pass. Re-enter
# after each yield. Missing legacy team indexes must first run the ordinary
# availability code that builds them. No person's eligibility is cached.
static func sleep_guard(c: Dictionary,day: int) -> Variant:
	var teams: Variant=c.get("team_life",_EMPTY_READ)
	var cups: Variant=c.get("tournaments",_EMPTY_READ)
	if not teams is Dictionary or not cups is Dictionary: return null
	var plan: Variant=teams.get("plan",_EMPTY_READ)
	if not plan is Dictionary or (int(plan.get("day",0))==day and not bool(plan.get("settled",false)) and not plan.has("by_person")): return null
	var pending: Variant=cups.get("pending_people",_EMPTY_READ)
	return pending if pending is Dictionary else null

# The only migration in a commitment query is TeamLife's absent member
# index. Scoped callers may move that query only when this guard holds.
static func commitment_probe_readonly(c: Dictionary,day: int) -> bool:
	var teams: Variant=c.get("team_life",_EMPTY_READ)
	if not teams is Dictionary: return false
	var plan: Variant=teams.get("plan",_EMPTY_READ)
	if not plan is Dictionary: return false
	return int(plan.get("day",0))!=day or bool(plan.get("settled",false)) or plan.get("by_person") is Dictionary

# An independent, synchronous rejection may avoid a presence probe only
# when that probe cannot migrate anything. This checks the actual ledger,
# form and team plan every time; no saved flag or eligibility is inferred.
const _PROBE_NUMERIC_CONDITION := ["form","fatigue","confidence","trend","steps","sleep_debt","sleep_debt_minutes"]

static func presence_probe_idempotent(c: Dictionary,p: Dictionary,day: int) -> bool:
	if day<1 or p.is_empty() or p.is_read_only(): return false
	var personal: Variant=p.get("npc_activity")
	if not personal is Dictionary or personal.is_read_only(): return false
	if not personal.get("days") is Dictionary or not personal.get("weeks") is Dictionary or not bool(personal.get("calendar_dec_2026",false)): return false
	var until_value: Variant=personal.get("until")
	if not (until_value is int or until_value is float): return false
	var condition: Variant=p.get("condition")
	if not condition is Dictionary or condition.is_read_only(): return false
	if int(condition.get("history_schema_version",0))!=1 or not condition.get("history") is Array: return false
	var strain: Variant=condition.get("strain")
	if not strain is float or not is_finite(strain) or strain<0.0 or strain>Form.STRAIN_MAX: return false
	for field in _PROBE_NUMERIC_CONDITION:
		var number: Variant=condition.get(field)
		if not (number is int or number is float): return false
	return commitment_probe_readonly(c,day)

# Admission only, never for a status label or an existing queue/room.
# A booked sleeper cannot pass commitment(). Preserve the original path
# for legacy ledgers/plan indexes that could still need migration, and for
# simultaneous recorded events whose own status takes priority.
static func sleep_blocks_arrival(c: Dictionary,p: Dictionary,day: int,minute: int,pending_view: Variant=null) -> bool:
	var personal: Variant=p.get("npc_activity")
	if not personal is Dictionary or not _reserved_sleep(personal,day,minute,false): return false
	if not personal.get("days") is Dictionary or not personal.get("weeks") is Dictionary or not bool(personal.get("calendar_dec_2026",false)): return false
	var until_value: Variant=personal.get("until")
	if not (until_value is int or until_value is float): return false
	var pending: Variant=pending_view if pending_view is Dictionary else sleep_guard(c,day)
	if not pending is Dictionary or pending.has(str(p.get("id",""))): return false
	return LifeTime.status(p,day,minute).is_empty()

# Hot-path equivalent of _pending_blocks, in the same priority order.
# Do not allocate a list of dictionaries just to answer an availability
# query. Full block lists remain available for calendar/planner displays.
static func _pending_status(c: Dictionary,p: Dictionary,day: int,minute: int,background: bool,ignore_team_reservation: bool,fixtures: FixtureView = null) -> String:
	if background or (minute>=LifeTime.PREP_START and minute<1440):
		var phase: Dictionary=p.get("life_phase_v1",_EMPTY_READ)
		var bench:=int(phase.get("day",0))==day and bool(phase.get("bench",false))
		if not bench:
			var fixture:=pending_club_fixture(c,p,day) if fixtures==null else _projected_club(c,p,day,fixtures)
			var maps:=int(fixture.get("maps",0))
			if maps>0 and (background or minute<mini(1440,LifeTime.FIXTURE_TIME+maps*100)):
				return str(fixture["kind"])
		var amateur:=pending_amateur_maps(c,p,day)
		if (amateur>0 or (pending_mix_fixture(c,p,day) if fixtures==null else _projected_mix(c,p,day,fixtures))) and (background or minute<mini(1440,LifeTime.FIXTURE_TIME+maxi(1,amateur)*100)):
			return "TEAM MATCH DAY"
	if not ignore_team_reservation:
		if TeamLife.reserved(c,str(p.get("id","")),day,minute,background): return "TEAM PRACTICE"
	var personal: Dictionary=p.get("npc_activity",_EMPTY_READ)
	if int(personal.get("training_plan_day",LifeTime.NONE))==day:
		var start:=int(personal.get("training_plan_minute",0))
		if background or (minute>=start and minute<start+LifeTime.TRAIN_MINUTES): return "TRAINING"
	if _reserved_sleep(personal,day,minute,background): return "SLEEPING"
	return ""

# One physical owner is occupied even when a different FACEIT account is used.
static func reserve_activity(p: Dictionary,day: int,minute: int,duration: int,kind: String) -> void:
	LifeTime.reserve(p,day,minute,duration,kind)
	if p.is_empty() or duration<=0: return
	var s:=ledger(p)
	var end:=LifeTime.stamp(day,minute+duration)
	if end>=int(s.get("last_end",LifeTime.NONE)):
		s["last_end"]=end
		s["until"]=end+15 if day<1 and int(s["until"])==0 else maxi(int(s["until"]),end+15)

# Fixture selection checks physical occupancy, not queue interest or the fixture's own reservation.
static func fixture_unavailable(c: Dictionary,p: Dictionary,day: int,minute: int,live: Array,include_pending: bool=false) -> bool:
	if p.is_empty(): return true
	var id:=Accounts.owner_id(str(p.get("id","")))
	var owner:=Accounts.owner(c,id)
	if owner.is_empty(): return true
	if id in live or id in c.get("shared_faceit_queue",{}).get("human",{}).get("ids",[]) or Injuries.blocked(owner,day) or owner.has("retired_day") or bool(owner.get("retired",false)): return true
	if bool(c.get("clock_faceit_v2",false)) and day==int(c.get("day",day)):
		if not work_status(owner,day,minute).is_empty() or LifePhase.event_busy(owner,day,minute,true): return true
		var personal: Dictionary=owner.get("npc_activity",{})
		var at:=LifeTime.stamp(day,minute)
		if int(personal.get("sleep_plan_day",LifeTime.NONE))==day and at>=int(personal.get("sleep_plan_start",at+1)) and at<int(personal.get("sleep_plan_end",at)): return true
	var pending: Dictionary=c.get("tournaments",{}).get("pending_people",{}).get(id,{})
	if not pending.is_empty() and LifeTime.stamp(day,minute)<=int(pending.get("end",LifeTime.NONE)): return true
	if not LifeTime.status(owner,day,minute).is_empty() or dm_busy(c,id,day,minute) or aim_busy(owner,day,minute): return true
	if include_pending and not commitment(c,owner,day,minute).is_empty(): return true
	return false

static func reserve_roster(c: Dictionary,board: Array,day: int,minute: int,duration: int,kind: String,include_human: bool=true) -> void:
	var seen: Dictionary={}
	for row in board:
		if not row is Dictionary: continue
		var id:=Accounts.owner_id(str(row.get("id","")))
		if id.is_empty() or seen.has(id): continue
		seen[id]=true
		if id=="you":
			if include_human: LifeTime.reserve(c,day,minute,duration,kind)
		else: reserve_activity(Accounts.owner(c,id),day,minute,duration,kind)

static func commitment(c: Dictionary, p: Dictionary, day: int, minute: int = 0, background: bool = false, ignore_team_reservation: bool = false, fixtures: FixtureView = null, intervals_clear: bool = false) -> String:
	if Injuries.blocked(p,day): return "INJURED"
	# Only the synchronous DM caller supplies the interval proof, before
	# any reservation edit or yield. All other duties still run unchanged.
	if not intervals_clear:
		var actual:=LifeTime.status(p,day,minute)
		if not actual.is_empty(): return actual
	var id:=str(p.get("id",""))
	var pending: Dictionary=c.get("tournaments",_EMPTY_READ).get("pending_people",_EMPTY_READ).get(id,_EMPTY_READ)
	var at:=LifeTime.stamp(day,minute)
	if not pending.is_empty() and at==int(pending.get("end",LifeTime.NONE)): return str(pending.get("kind","IN TOURNAMENT"))
	if int(c.get("team_life",_EMPTY_READ).get("pending_people",_EMPTY_READ).get(id,LifeTime.NONE))==at: return "TEAM PRACTICE"
	var personal: Dictionary=p.get("npc_activity",_EMPTY_READ)
	if int(personal.get("training_started_day",LifeTime.NONE))==day and int(personal.get("last_end",LifeTime.NONE))==at: return "TRAINING"
	if Athlete.is_athlete(p):
		var duty:=Athlete.duty(p,day,minute)
		if not duty.is_empty(): return duty
	# Legacy non-clocked callers have no intra-day match starts. Preserve
	# conservative exclusivity there; normal clocked play uses actual windows.
	if background:
		if club_day(c,p,day): return "IN TOURNAMENT"
		if not str(p.get("career_life",{}).get("club","")).is_empty() and not regular_fixture(c,day,str(p["career_life"]["club"])).is_empty(): return "TEAM MATCH DAY"
		if pending_amateur_maps(c,p,day)>0 or amateur_day(p,day): return "TEAM MATCH DAY"
	var planned:=_pending_status(c,p,day,minute,background,ignore_team_reservation,fixtures)
	if not planned.is_empty(): return planned
	# Work must also constrain background/unrestricted ranked searches.
	# Already committed real sessions above retain their original priority.
	if day>=1 and not dota_occupation(p).is_empty():
		return work_status(p,day,minute)
	return ""

static func commitment_for(c: Dictionary, id: String, day: int, minute: int = 0, background: bool = false) -> String:
	var result := commitment(c,Accounts.owner(c,id),day,minute,background)
	return "PLAYER BUSY" if not result.is_empty() and result!="INJURED" and Accounts.owner_id(id)!=id else result

# One low, normal and high focus phase per 168-day cycle. The identity
# offset prevents the whole ladder from improving or stagnating together.
static func training_focus(p: Dictionary,day: int) -> int:
	var phase := life_roll(p,0,"career-focus-phase",3)
	var offset := personal_roll(p,"career-focus-offset",56)
	return posmod(floori(float(day+offset-1)/56.0)+phase,3)-1

const AdaptiveTraining = preload("res://scripts/npc_training_plan.gd")

# Ordinary individual practice is a single 30-minute appointment, never
# the whole 11:00–17:00 block previously displayed as team practice.
static func training_plan_minute(p: Dictionary,day: int) -> int:
	if Athlete.is_athlete(p) or p.has("retired_day") or bool(p.get("retired",false)) or Injuries.blocked(p,day) or personal_day_off(p,day) or marathon(p,day): return -1
	var kind:=category(p)
	if not _training_eligible(p,day,kind): return -1
	if not dota_occupation(p).is_empty():
		var work:=work_window(p,day)
		if work!=Vector2i.ZERO:
			# Find one ordinary practice slot around Dota work. The existing
			# sleep, fatigue, injury and actual reservation gates still apply.
			var duration:=LifeTime.TRAIN_MINUTES
			var before:=work.x-duration-15
			var after:=work.y+15
			var wake:=sleep_window(p,day).y
			if before>=maxi(480,wake) and before+duration<=work.x: return before
			if after>=wake and after+duration<=1260: return after
			return -1
	var personal:=category(p,true)
	if not weekend(day):
		if personal=="STUDENT": return 930
		if personal=="CASUAL" and day_type(p,day)!="DAY LEAVE": return 600 if chronotype(p)=="MORNING" else 1140
	if kind in PRO_KINDS: return 660 if life_roll(p,day,"individual-practice-time",2)==0 else 780
	if chronotype(p)=="NIGHT": return 1020
	return 600 if life_roll(p,day,"individual-practice-time",2)==0 else 660

# Sleep is credited at the wake boundary, not the moment midnight is crossed.
# Overnight queue windows naturally postpone bedtime into the following day.
static func sleep_window(p: Dictionary,day: int) -> Vector2i:
	var previous:=schedule(p,day-1)
	var today:=schedule(p,day)
	var duration:=Form.npc_sleep_target(p,day)
	var start:=previous.y+30 if previous.x>previous.y else clampi(previous.y-1440+30,-360,0)
	if previous.x<=previous.y and chronotype(p)=="MORNING":
		start=mini(start,today.x-duration)
	var end:=clampi(ceili(float(start+duration)/15.0)*15,15,1440-15)
	var work:=work_window(p,day)
	if work!=Vector2i.ZERO: end=mini(end,work.x)
	if Athlete.is_athlete(p): end=420
	return Vector2i(start,end)

static func training_today(c: Dictionary, p: Dictionary, day: int) -> bool:
	if Athlete.is_athlete(p): return false
	if not commitment(c,p,day,0,true).is_empty() or personal_day_off(p,day):
		return false
	if marathon(p,day):
		return false
	return _training_eligible(p,day,category(p))

# The caller has already checked same-day commitments, personal day off and
# marathon. All plan/attribute-dependent values are still read live.
static func _training_eligible(p: Dictionary,day: int,kind: String) -> bool:
	var chance: int = {"T1":82,"T2":75,"T3":68,"SEMI_PRO":64,"TALENT":72,"GRINDER":54,"STREAMER":38,"STUDENT":34,"CASUAL":24,"VETERAN":22}[kind]
	if rating_reaction(p,day)=="TRAIN": chance += 25
	if bool(p.get("faceit_no_account",false)) and p.get("faceit_reentry",{}).get("decision")=="TRAIN":
		chance+=20
	chance = clampi(roundi(float(chance+training_focus(p,day)*10+Attributes.prospect_training_bonus(p,day))*AdaptiveTraining.motivation(p,day)*LifePhase.factor(p,day,"TRAIN")),5,95)
	return _roll(p,day,"training")<chance

# Fictional, stable individual queue schedules with overnight wraparound.
static func chronotype(p: Dictionary) -> String:
	if Special.is_identity(str(p.get("id",""))): return "NIGHT"
	var kind := category(p)
	if kind in ["T1","T2","T3"]:
		return "PRO"
	var roll := posmod((str(p.get("id",""))+"/chronotype-v1").hash(),100)
	var night_share := 40 if kind in ["GRINDER","STREAMER"] else (25 if kind=="TALENT" else (10 if kind=="VETERAN" else 20))
	if roll<night_share:
		return "NIGHT"
	if roll<night_share+25:
		return "MORNING"
	return "DAY"

static func schedule(p: Dictionary, day: int) -> Vector2i:
	if Athlete.is_athlete(p): return Athlete.window(p,day)
	return _schedule_for(p,day,category(p))

static func _schedule_for(p: Dictionary,day: int,kind: String) -> Vector2i:
	if native_daily_enabled:
		var native := _native_day(p,day,kind)
		if not native.is_empty(): return Vector2i(int(native[1]),int(native[2]))
	var id := str(p.get("id",""))
	var reaction := rating_reaction(p,day)
	var cache: Variant = _memo_cache("schedule")
	if not cache is Dictionary: return _schedule_uncached(p,day,kind)
	var bucket := _memo_day(cache,day)
	var cached: Array = bucket.get(id,[])
	# Category and reaction may change even during the same game day.
	# Everything else in the schedule formula is a pure identity/date roll.
	if cached.size()==3 and cached[0]==kind and cached[1]==reaction:
		return cached[2]
	var result := _schedule_uncached(p,day,kind)
	bucket[id] = [kind,reaction,result]
	return result

static func _schedule_uncached(p: Dictionary,day: int,kind: String) -> Vector2i:
	if day==1 and str(p.get("id","")) in ["npc_0000","npc_0001","npc_0002","npc_0003"] and not kind in ["T1","T2","T3"]:
		return Vector2i(8*60,22*60)
	var mode := chronotype(p)
	var kind_today := day_type(p,day)
	var offset := personal_roll(p,"queue-offset-v2",121)-60
	var variation := _roll(p,day,"queue-jitter-v2")-50 if day==1 else life_roll(p,day,"queue-jitter-v3",151)-75
	var drift := offset+variation
	if kind_today in ["DAY LEAVE","MARATHON"]:
		return Vector2i(7*60+personal_roll(p,"marathon-start",61),23*60+30)
	if kind_today=="LATE NIGHT":
		return Vector2i(20*60+personal_roll(p,"night-start",46),4*60+30+personal_roll(p,"night-end",61))
	if kind_today=="FLEX DAY":
		drift += (_roll(p,day,"flex-shift")-50)*3
		# Even pros have occasional earlier free time; team practice still blocks.
	var shift := personal_roll(p,"queue-shift-v1",3) if day==1 else life_roll(p,0,"queue-shift-v3",3)
	var free_time := (60+personal_roll(p,"weekend-free-time",121)) if weekend(day) else 0
	# Keep overnight chronotypes and at least seven hours between possible
	# night sessions. No automatic recovery or removal of fatigue limits.
	match mode:
		"PRO":
			return Vector2i(clampi(17*60+drift-free_time,12*60 if weekend(day) else 15*60,19*60),clampi(22*60+roundi(float(offset)/2.0)+roundi(float(variation)/2.0),20*60,23*60+30))
		"NIGHT":
			return Vector2i(clampi((19+shift)*60+drift-free_time,15*60 if weekend(day) else 17*60,23*60),clampi((4+shift)*60+roundi(float(drift)/2.0),3*60,7*60))
		"MORNING":
			return Vector2i(clampi((5+shift)*60+drift,4*60,8*60),clampi((15+shift)*60+roundi(float(drift)/2.0)+free_time,13*60,21*60 if weekend(day) else 18*60))
		_:
			return Vector2i(clampi((10+personal_roll(p,"day-start",7))*60+drift-free_time,8*60,18*60),clampi((22*60 if kind in ["CASUAL","VETERAN"] else 1350)+roundi(float(offset)/2.0)+roundi(float(variation)/2.0),20*60,23*60+30))

# Forecast of scheduled minutes only: no queue, energy or future result
# is generated here. Use the same current and previous overnight windows.
static func forecast_ranked_windows(p: Dictionary,day: int,from_minute: int=0,c: Dictionary={}) -> Array:
	var window:=schedule(p,day)
	var previous:=schedule(p,maxi(1,day-1))
	var kind:=category(p)
	var blocks: Array=LifeTime.blocks(p,day)
	if not c.is_empty():
		for block in _pending_blocks(c,p,day): blocks.append(block["span"])
	var work:=work_window(p,day)
	if work!=Vector2i.ZERO: blocks.append(work)
	if not Athlete.is_athlete(p):
		var event:=LifePhase.event(p,day)
		if not event.is_empty(): blocks.append(Vector2i(int(event["start"]),int(event["end"])))
		var errand:=errand_window(p,day)
		if errand!=Vector2i.ZERO: blocks.append(errand)
		var carry:=errand_window(p,day-1)
		if day!=1 and carry.y>1440: blocks.append(Vector2i(maxi(0,carry.x-1440),carry.y-1440))
		for evening in [false,true]:
			var meal:=meal_window(p,day,evening)
			if meal!=Vector2i.ZERO: blocks.append(meal)
		var personal: Dictionary=p.get("npc_activity",{})
		if int(personal.get("sleep_plan_day",LifeTime.NONE))!=day:
			var sleep:=sleep_window(p,day)
			if sleep.y>maxi(0,sleep.x): blocks.append(Vector2i(maxi(0,sleep.x),sleep.y))
		if int(personal.get("training_plan_day",LifeTime.NONE))!=day and day>int(c.get("day",day)):
			var practice:=training_plan_minute(p,day)
			if practice>=0: blocks.append(Vector2i(practice,practice+LifeTime.TRAIN_MINUTES))
	var origin:=LifeTime.stamp(day,0)
	var ledger_data: Dictionary=p.get("npc_activity",{})
	for fields in [["aim_start","aim_until"],["aim_cup_start","aim_cup_until"]]:
		var span:=LifeTime.clip_span(day,int(ledger_data.get(fields[0],LifeTime.NONE)),int(ledger_data.get(fields[1],LifeTime.NONE)))
		if span!=Vector2i.ZERO: blocks.append(span)
	var rest_end:=int(ledger_data.get("until",LifeTime.NONE))-origin
	var last_end:=int(ledger_data.get("last_end",LifeTime.NONE))-origin
	if rest_end>maxi(0,last_end): blocks.append(Vector2i(maxi(0,last_end),mini(1440,rest_end)))
	var shift=load("res://scripts/darknet_shift_plan.gd")
	return shift.windows(window,previous,day,from_minute,blocks)

static func forecast_ranked_minutes(p: Dictionary,day: int,from_minute: int=0) -> int:
	var total:=0
	for span in forecast_ranked_windows(p,day,from_minute):
		total+=int(span.y)-int(span.x)
	return total

# Expose the exact existing gate for contract telemetry; do not make a
# second availability decision or change any player's eligibility.
static func ranked_status(c: Dictionary,p: Dictionary,day: int,minute: int,fixtures: FixtureView = null) -> String:
	if bool(p.get("faceit_no_account",false)): return "NO_ACCOUNT"
	if dm_busy(c,str(p.get("id","")),day,minute): return "DEATHMATCH"
	if cup_overlaps(p,day,minute,CUP_FACEIT_RESERVE): return "AIM DUEL"
	return routine_status(c,p,day,minute,false,false,false,false,fixtures)

static func scheduled_at(p: Dictionary, day: int, minute: int) -> bool:
	var window := schedule(p,day)
	var previous := schedule(p,day-1) if day!=1 else window
	return _scheduled_at_windows(day,minute,window,previous)

static func _scheduled_at_windows(day: int, minute: int, window: Vector2i, previous: Vector2i) -> bool:
	var at := posmod(minute,1440)
	if day!=1 and previous.x>previous.y and at<previous.y: return true
	if window.x>window.y:
		return at>=window.x or (day==1 and at<window.y)
	return at>=window.x and at<window.y

# personal_checks_done is only for a synchronous caller that just checked
# personal_busy() and aim_busy() at this exact day/minute. Never cache status.
# commitment_clear is restricted to a synchronous caller that just checked
# commitment() with identical arguments, before any mutation or yield.
# Only AIM or the verified queue probe may supply aim_ledger: both
# checked the shared ledger for an active duel at this minute. An
# actual commitment still prohibits AIM even if its label is "TRAINING".
static func routine_status(c: Dictionary, p: Dictionary, day: int, minute: int, background: bool = false, personal_checks_done: bool = false, ignore_team_reservation: bool = false, commitment_clear: bool = false, fixtures: FixtureView = null, aim_ledger: Variant = null, queue_clear: bool = false, known_kind: String = "") -> String:
	if p.is_empty():
		return "OFFLINE"
	if p.has("retired_day") or bool(p.get("retired",false)) or c.get("npc_generations",_EMPTY_READ).get("retired",_EMPTY_READ).has(str(p.get("id",""))):
		return "RETIRED"
	if not commitment_clear:
		var reserved := commitment(c,p,day,minute,background,ignore_team_reservation,fixtures)
		if not reserved.is_empty():
			return reserved if aim_ledger==null else ""
	var kind := category(p) if known_kind.is_empty() else known_kind
	var reaction:=rating_reaction(p,day)
	if reaction=="REST": return "RECOVERING"
	var athlete:=Athlete.is_athlete(p)
	# DM already checked personal_busy. Reuse its identity/day windows,
	# still reading live fatigue, duties and reservations on every query.
	var plan: _PresenceDay=null
	if not background and not athlete and (not personal_checks_done or commitment_clear):
		plan=_presence_day(p,day,kind,reaction)
	if not personal_checks_done and not athlete:
		if (plan.day_off if plan!=null else personal_day_off(p,day)): return "OFFLINE"
		if not background and flexible_busy(p,day,minute,plan): return "OFFLINE"
	var personal: Variant=aim_ledger
	if not personal_checks_done and personal==null:
		personal=ledger(p)
		if _aim_active(personal,LifeTime.stamp(day,minute)): return "AIM DUEL"
	if not queue_clear and _fatigue_blocks(p,day,minute,background):
		return "RECOVERING"
	if not background and not athlete:
		# A poll after the previous round can revisit this minute. Both the
		# native guard and the flexible event/meal checks above still run.
		# The plan key includes occupation category and both rating reactions.
		var clocked_day:=int(c.get("living_world",_EMPTY_READ).get("personal_clock_day",LifeTime.NONE))==day
		var reuse_shift:=(queue_clear and commitment_clear and not personal_checks_done
			and personal!=null and plan!=null and clocked_day and minute>=0 and minute<1440
			and kind!="SEMI_PRO" and str(p.get("npc_occupation","")) not in ["PERFORMER","DOTA_PRO","DOTA_STREAMER"])
		if reuse_shift and plan.open_minute==minute:
			return "ON BREAK" if LifeTime.stamp(day,minute)<int(personal["until"]) else "ONLINE"
		var hour := float(minute)/60.0
		var starter := day==1 and str(p.get("id","")) in STARTER_IDS and not kind in PRO_KINDS
		# Both windows describe this same owner. No yield or category
		# mutation occurs between them. The previous day's reaction is live.
		var window: Vector2i
		var previous_window: Vector2i
		if plan!=null and plan.windows_ready:
			window=plan.window
			previous_window=plan.prior_window
		else:
			window=_schedule_for(p,day,kind)
			previous_window=_schedule_for(p,day-1,kind) if day!=1 else window
			if plan!=null:
				plan.window=window
				plan.prior_window=previous_window
				plan.windows_ready=true
		var scheduled := _scheduled_at_windows(day,minute,window,previous_window)
		var activity: Dictionary=p.get("npc_activity",_EMPTY_READ) if personal==null else personal
		# Morning players have a later work shift; night players can queue
		# across midnight. Do not overwrite the stable personal chronotype.
		if not starter:
			# DM calls this immediately after personal_busy and commitment,
			# both false. Other callers keep their full work/school check.
			if not (personal_checks_done and commitment_clear):
				var work:=_presence_work_status(p,day,minute,plan)
				if not work.is_empty(): return work
			if int(activity.get("sleep_plan_day",LifeTime.NONE))!=day and not clocked_day:
				var mode := chronotype(p)
				var late_finish := previous_window.x>previous_window.y and minute>=previous_window.y and minute<mini(1440,previous_window.y+7*60)
				if (weekend(day) and late_finish) or (not scheduled and (late_finish or (mode=="NIGHT" and hour>=7 and hour<14) or (mode!="NIGHT" and hour<8))):
					return "SLEEPING"
			if not clocked_day and hour>=11 and hour<(17 if kind in PRO_KINDS else 13) and not marathon(p,day) and _training_eligible(p,day,kind):
				return "TEAM PRACTICE" if kind in ["T1","T2","T3","SEMI_PRO"] else "TRAINING"
		if not scheduled:
			return "STREAMING" if kind=="STREAMER" and hour>=14 and hour<22 else "OFFLINE"
		if reuse_shift: plan.open_minute=minute
	if personal==null: personal=ledger(p)
	var until := int(personal["until"])
	if (not background or athlete) and (day>=1 or until!=0) and (day-1)*1440+minute<until:
		return "ON BREAK"
	# Match counts are statistics, never eligibility gates.
	return "ONLINE"

# A confirmed signup is a future booking, not a played duel, fatigue or a
# current online status. Queries use the physical owner for every account.
const CUP_FACEIT_RESERVE := 90
const AIM_WARMUP := 10
const AIM_ROUND := 3
const AIM_RESERVE := AIM_WARMUP + 25*AIM_ROUND

static func cup_overlaps(p: Dictionary,day: int,minute: int,duration: int) -> bool:
	var data: Variant=p.get("npc_activity")
	if not data is Dictionary or duration<=0: return false
	var now:=LifeTime.stamp(day,minute)
	var booked:=int(data.get("cup_checkin",LifeTime.NONE))
	if now<=booked and now+duration>=booked: return true
	return now<int(data.get("aim_cup_until",LifeTime.NONE)) and now+duration>int(data.get("aim_cup_start",LifeTime.NONE))

static func can_play(c: Dictionary, p: Dictionary, day: int, minute: int, background: bool = false, fixtures: FixtureView = null, commitment_clear: bool = false) -> bool:
	return not bool(p.get("faceit_no_account",false)) and not cup_overlaps(p,day,minute,CUP_FACEIT_RESERVE) and not dm_busy(c,str(p.get("id","")),day,minute) and routine_status(c,p,day,minute,background,false,false,commitment_clear,fixtures)=="ONLINE"

static func aim_busy(p: Dictionary,day: int,minute: int) -> bool:
	return _aim_active(ledger(p),LifeTime.stamp(day,minute))

static func _aim_active(s: Dictionary,at: int) -> bool:
	return (at>=int(s.get("aim_start",-1)) and at<int(s.get("aim_until",-1))) or (at>=int(s.get("aim_cup_start",-1)) and at<int(s.get("aim_cup_until",-1)))

static func reserve_aim(p: Dictionary,day: int,minute: int,duration: int) -> void:
	var s := ledger(p)
	var at := (day-1)*1440+minute
	if int(s.get("aim_start",-1))!=at:
		s["aim_count"] = (int(s.get("aim_count",0)) if int(s.get("aim_day",0))==day else 0)+1
		s["aim_day"] = day
	s["aim_start"] = at
	s["aim_until"] = at+duration
	LifeTime.record_elapsed(p,at,at+duration,"AIM DUEL")
	mark_activity_end(p,at+duration)
	s["until"] = at+duration+15 if day<1 and int(s["until"])==0 else maxi(int(s["until"]),at+duration+15)

static func finish_aim(p: Dictionary,day: int,minute: int,reserved_duration: int,actual_duration: int) -> void:
	if p.is_empty(): return
	var s: Dictionary = ledger(p)
	var at := (day-1)*1440+minute
	var reserved_end := at+maxi(0,reserved_duration)
	var actual_end := at+maxi(0,actual_duration)
	if int(s.get("aim_start",-1))==at:
		s["aim_until"] = actual_end
	var kept: Array = []
	for row in LifeTime.entries(p):
		if row is Dictionary and str(row.get("kind",""))=="AIM DUEL" and int(row.get("start",LifeTime.NONE))==at:
			continue
		kept.append(row)
	if actual_duration>0:
		kept.append({"start":at,"end":actual_end,"kind":"AIM DUEL"})
	p["life_intervals"] = kept
	if int(s.get("last_end",LifeTime.NONE))==reserved_end:
		s["last_end"] = actual_end
	if int(s.get("until",0))==reserved_end+15:
		s["until"] = actual_end+15

static func can_train_aim(c: Dictionary,p: Dictionary,day: int,minute: int,busy_index: Variant = null,duration: int=AIM_RESERVE) -> bool:
	if cup_overlaps(p,day,minute,duration): return false
	var id:=str(p.get("id",""))
	if faceit_busy(c,id,busy_index): return false
	var s := ledger(p)
	if _aim_active(s,LifeTime.stamp(day,minute)) or dm_busy(c,id,day,minute): return false
	if int(s.get("aim_day",0))==day and int(s.get("aim_count",0))>=6: return false
	# routine_status evaluates (and rejects) the live commitment itself.
	# No roster/cup state is written on its uncommitted path. The old
	# final commitment probe therefore only repeated the same decision.
	var status := routine_status(c,p,day,minute,false,false,false,false,null,s)
	return status=="ONLINE" or status=="TRAINING"

static func can_account(c: Dictionary, id: String, day: int, minute: int) -> bool:
	return can_play(c,Accounts.owner(c,id),day,minute)

static func public_status(c: Dictionary, id: String, day: int, minute: int) -> String:
	return public_status_for(c,id,Accounts.owner(c,id),day,minute)

# The caller may already have checked the owner's current commitment.
static func public_status_for(c: Dictionary,id: String,person: Dictionary,day: int,minute: int,commitment_clear: bool=false) -> String:
	var result := routine_status(c,person,day,minute,false,false,false,commitment_clear)
	if result not in ["INJURED","RETIRED","IN TOURNAMENT","TEAM MATCH DAY","PREPARING FOR TOURNAMENT","TEAM PRACTICE"] and dm_busy(c,Accounts.owner_id(id),day,minute):
		return "DEATHMATCH"
	return "PLAYER BUSY" if Accounts.owner_id(id)!=id and result in ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY","TEAM PRACTICE"] else result

# Short breaks restore some fatigue once, based on actual elapsed clock time.
# Read-only presence queries never repeatedly grant recovery.
static func mark_activity_end(p: Dictionary,at: int) -> void:
	var s:=ledger(p)
	s["last_end"]=maxi(int(s.get("last_end",LifeTime.NONE)),at)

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

static func break_recovery(p: Dictionary, day: int, minute: int) -> float:
	var duration := _break_minutes(p,day,minute)
	if duration<=0: return 0.0
	var condition := Form.ensure(p)
	return maxf(0.0,float(condition["fatigue"])-Form.rest_fatigue(condition,duration))

static func available_fatigue(p: Dictionary, day: int, minute: int) -> float:
	var condition := Form.ensure(p)
	var duration := _break_minutes(p,day,minute,condition)
	return Form.rest_fatigue(condition,duration) if duration>0 else float(condition["fatigue"])

static func _fatigue_blocks(p: Dictionary,day: int,minute: int,background: bool) -> bool:
	var condition:=Form.ensure(p)
	var fatigue:=float(condition["fatigue"])
	if background: return fatigue>=60.0
	# At least one whole rest minute lowers fatigue by >=0.133; rounding
	# to tenths and the <=12 strain floor cannot lift it from below 60.
	# Keep initialization/repair above and exact recovery for high fatigue.
	if fatigue<60.0: return false
	var duration:=_break_minutes(p,day,minute,condition)
	return (Form.rest_fatigue(condition,duration) if duration>0 else fatigue)>=60.0

static func recover_break(p: Dictionary, day: int, minute: int) -> void:
	Form.sync_npc_awake(p,(day-1)*1440+minute)
	var duration := _break_minutes(p,day,minute)
	if duration>0:
		Form.update(p,"REST",day,1.0,false,24,true,480,duration)
		ledger(p).erase("last_end")

static func record(p: Dictionary, day: int, minute: int, background: bool = false) -> void:
	var s := ledger(p)
	var key := str(day)
	var week_number := week(day)
	var wk := str(week_number)
	var today := int(s["days"].get(key,0))+1
	s["days"][key] = today
	s["weeks"][wk] = int(s["weeks"].get(wk,0))+1
	if not background:
		var rest := 15+_roll(p,day+today,"break")%(16 if marathon(p,day) else 76)
		if day>1: rest=roundi(float(rest)*LifePhase.discipline(p)*LifePhase.interest_trait(p,"REST"))
		var ended := (day-1)*1440+minute
		s["last_end"] = ended
		s["until"] = maxi(int(s["until"]),ended+rest)
	for old in s["days"].keys():
		if int(old)<day-14:
			s["days"].erase(old)
	for old in s["weeks"].keys():
		if int(old)<week_number-2:
			s["weeks"].erase(old)


# Read-only membership sources. Iterate the two sides in their original
# order rather than concatenating an array per room on every world poll.
const _BUSY_SIDES := ["ours","theirs"]
const _BUSY_GROUPS := ["ids","party"]
const _BUSY_EMPTY := []

# Snapshot only for one synchronous roster/eligibility scan. Never retain across ticks.
static func faceit_busy_index(c: Dictionary,live_owners: Variant = null) -> Dictionary:
	var ids: Dictionary = live_owners.duplicate() if live_owners is Dictionary else {}
	if live_owners==null:
		for game in c.get("live_faceit",_EMPTY_READ).get("active",_BUSY_EMPTY):
			if not game is Dictionary: continue
			var lobby: Dictionary = game.get("lobby",_EMPTY_READ)
			for side in _BUSY_SIDES:
				for row in lobby.get(side,_BUSY_EMPTY):
					if row is Dictionary:
						ids[Accounts.owner_id(str(row.get("id","")))]=true
	var queue: Dictionary = c.get("shared_faceit_queue",_EMPTY_READ)
	var human: Dictionary = queue.get("human",_EMPTY_READ)
	for field in _BUSY_GROUPS:
		for id in human.get(field,_BUSY_EMPTY):
			ids[Accounts.owner_id(str(id))]=true
	for id in queue.get("entries",_EMPTY_READ):
		ids[id]=true
	return ids

static func faceit_busy(c: Dictionary,id: String,busy_index: Variant = null) -> bool:
	var owner := Accounts.owner_id(id)
	if busy_index is Dictionary: return busy_index.has(owner)
	var queue: Dictionary = c.get("shared_faceit_queue",_EMPTY_READ)
	var human: Dictionary = queue.get("human",_EMPTY_READ)
	for field in _BUSY_GROUPS:
		for member in human.get(field,_BUSY_EMPTY):
			if Accounts.owner_id(str(member))==owner: return true
	if queue.get("entries",_EMPTY_READ).has(owner): return true
	var live: Dictionary = c.get("live_faceit",_EMPTY_READ)
	for game in live.get("active",_BUSY_EMPTY):
		var lobby: Dictionary = game.get("lobby",_EMPTY_READ)
		for side in _BUSY_SIDES:
			for row in lobby.get(side,_BUSY_EMPTY):
				if Accounts.owner_id(str(row.get("id","")))==owner: return true
	return false

static func dm_busy(c: Dictionary, id: String, day: int, minute: int) -> bool:
	var dm: Variant=c.get("cybershoke")
	if not dm is Dictionary: return false
	var at := (day-1)*1440+minute
	var until := int(dm.get("roster_until",-1))
	var ids: Variant=dm.get("ids")
	return ids is Dictionary and at>=until-15 and at<until and ids.has(Accounts.owner_id(id))
