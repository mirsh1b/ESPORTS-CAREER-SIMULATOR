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
# Club staff play in short evening windows. One stable choice per person
# and date keeps polling, reloads and alternate accounts on the same plan.
static func staff_mode(p:Dictionary,day:int)->String:
	var id:=str(p.id)
	var choice:=posmod(hash([id,day,"off-duty"]),1000)
	if choice<25: return "DM"
	if choice<50: return "AIM"
	var interest:=(140 if preload("res://scripts/club_staff_catalog.gd").PEOPLE.get(id,{}).get("job","")=="Скаут" else 190)+posmod(id.hash(),81)
	return "FACEIT" if choice<50+interest else ""

static func staff_window(p:Dictionary,day:int)->Vector2i:
	if staff_mode(p,day).is_empty(): return Vector2i.ZERO
	var seed:=posmod(hash([p.id,day,"evening"]),12)
	var start:=maxi(18*60,(int(p.staff_start)+9)*60)+15+15*(seed%3)
	return Vector2i(start,mini(1440,start+90+15*(seed%4)))

static func work_window(p: Dictionary,day: int) -> Vector2i:
	if p.has("staff_start"):
		var start:=int(p.staff_start)*60
		return Vector2i(start,start+540)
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
	if p.has("staff_start") or plan==null or plan.kind=="SEMI_PRO": return work_status(p,day,minute)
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

static func rating_reaction(p: Dictionary, day: int) -> String:
	var state: Dictionary = p.get("ranked_psychology",_EMPTY_READ)
	if day>int(state.get("until",0)): return ""
	return str(state.get("reaction",""))

const RANKED_ARRIVAL_BASE := {"T1":16,"T2":20,"T3":25,"GRINDER":38,"TALENT":35,"SEMI_PRO":28,"STREAMER":31,"STUDENT":24,"CASUAL":22,"VETERAN":15}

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

# An independent, synchronous rejection may avoid a presence probe only
# when that probe cannot migrate anything. This checks the actual ledger,
# form and team plan every time; no saved flag or eligibility is inferred.
const _PROBE_NUMERIC_CONDITION := ["form","fatigue","confidence","trend","steps","sleep_debt","sleep_debt_minutes"]
const AdaptiveTraining = preload("res://scripts/npc_training_plan.gd")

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
	if p.has("staff_start"): return staff_window(p,day)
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

# Two different weekdays per grinder. Extend an ordinary free window,
# never a booking, a day off or a promise to play a match.
static func _grinder_minutes(p: Dictionary,day: int) -> int:
	if day<=1 or weekend(day): return 0
	var offset:=posmod(weekday(day)-life_roll(p,0,"grinder-weekdays",5),5)
	return 90 if offset==0 or offset==2 else 0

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
	if kind=="GRINDER" and not weekend(day): free_time=_grinder_minutes(p,day)
	# Keep overnight chronotypes and at least seven hours between possible
	# night sessions. No automatic recovery or removal of fatigue limits.
	match mode:
		"PRO":
			return Vector2i(clampi(17*60+drift-free_time,12*60 if weekend(day) else 15*60,19*60),clampi(22*60+roundi(float(offset)/2.0)+roundi(float(variation)/2.0),20*60,23*60+30))
		"NIGHT":
			return Vector2i(clampi((19+shift)*60+drift-free_time,15*60 if free_time>0 else 17*60,23*60),clampi((4+shift)*60+roundi(float(drift)/2.0),3*60,7*60))
		"MORNING":
			return Vector2i(clampi((5+shift)*60+drift,4*60,8*60),clampi((15+shift)*60+roundi(float(drift)/2.0)+free_time,13*60,21*60 if free_time>0 else 18*60))
		_:
			return Vector2i(clampi((10+personal_roll(p,"day-start",7))*60+drift-free_time,8*60,18*60),clampi((22*60 if kind in ["CASUAL","VETERAN"] else 1350)+roundi(float(offset)/2.0)+roundi(float(variation)/2.0),20*60,23*60+30))

# A confirmed signup is a future booking, not a played duel, fatigue or a
# current online status. Queries use the physical owner for every account.
const CUP_FACEIT_RESERVE := 90
const AIM_WARMUP := 10
const AIM_ROUND := 3
const AIM_RESERVE := AIM_WARMUP + 25*AIM_ROUND

# Read-only membership sources. Iterate the two sides in their original
# order rather than concatenating an array per room on every world poll.
const _BUSY_SIDES := ["ours","theirs"]
const _BUSY_GROUPS := ["ids","party"]
const _BUSY_EMPTY := []
