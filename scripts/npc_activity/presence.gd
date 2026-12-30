extends "res://scripts/npc_activity/common.gd"

const Fixtures = preload("res://scripts/npc_activity/fixtures.gd")

# The only migration in a commitment query is TeamLife's absent member
# index. Scoped callers may move that query only when this guard holds.
static func commitment_probe_readonly(c: Dictionary,day: int) -> bool:
	var teams: Variant=c.get("team_life",_EMPTY_READ)
	if not teams is Dictionary: return false
	var plan: Variant=teams.get("plan",_EMPTY_READ)
	if not plan is Dictionary: return false
	return int(plan.get("day",0))!=day or bool(plan.get("settled",false)) or plan.get("by_person") is Dictionary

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
	if not personal is Dictionary or not Fixtures._reserved_sleep(personal,day,minute,false): return false
	if not personal.get("days") is Dictionary or not personal.get("weeks") is Dictionary or not bool(personal.get("calendar_dec_2026",false)): return false
	var until_value: Variant=personal.get("until")
	if not (until_value is int or until_value is float): return false
	var pending: Variant=pending_view if pending_view is Dictionary else Fixtures.sleep_guard(c,day)
	if not pending is Dictionary or pending.has(str(p.get("id",""))): return false
	return LifeTime.status(p,day,minute).is_empty()

# Hot-path equivalent of _pending_blocks, in the same priority order.
# Do not allocate a list of dictionaries just to answer an availability
# query. Full block lists remain available for calendar/planner displays.
static func _pending_status(c: Dictionary,p: Dictionary,day: int,minute: int,background: bool,ignore_team_reservation: bool,fixtures: Fixtures.FixtureView = null) -> String:
	if background or (minute>=LifeTime.PREP_START and minute<1440):
		if c.has("streamers_battle") and preload("res://scripts/battle_schedule.gd").maps(c,day,str(p.get("id","")))>0: return "TEAM MATCH DAY"
		# Club fixtures and amateur bookings are mutually exclusive. Read
		# the live tag even for a bench player or a mid-day transfer.
		var life: Dictionary=p.get("career_life",_EMPTY_READ)
		if not str(life.get("club","")).is_empty():
			var phase: Dictionary=p.get("life_phase_v1",_EMPTY_READ)
			if int(phase.get("day",0))!=day or not bool(phase.get("bench",false)):
				var fixture:=Fixtures.pending_club_fixture(c,p,day) if fixtures==null else Fixtures._projected_club(c,p,day,fixtures)
				var maps:=int(fixture.get("maps",0))
				if maps>0 and (background or minute<mini(1440,CupSchedule.club_time(c,day)+maps*100)):
					return str(fixture["kind"])
		else:
			var amateur:=Fixtures.pending_amateur_maps(c,p,day)
			if (amateur>0 or (Fixtures.pending_mix_fixture(c,p,day) if fixtures==null else Fixtures._projected_mix(c,p,day,fixtures))) and (background or minute<mini(1440,LifeTime.FIXTURE_TIME+maxi(1,amateur)*100)):
				return "TEAM MATCH DAY"
	if not ignore_team_reservation:
		if TeamLife.reserved(c,str(p.get("id","")),day,minute,background): return "TEAM PRACTICE"
	var personal: Dictionary=p.get("npc_activity",_EMPTY_READ)
	if int(personal.get("training_plan_day",LifeTime.NONE))==day:
		var start:=int(personal.get("training_plan_minute",0))
		if background or (minute>=start and minute<start+LifeTime.TRAIN_MINUTES): return "TRAINING"
	if Fixtures._reserved_sleep(personal,day,minute,background): return "SLEEPING"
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
	return not fixture_block(c,p,day,minute,live,include_pending).is_empty()

static func fixture_block(c: Dictionary,p: Dictionary,day: int,minute: int,live: Array,include_pending: bool=false) -> String:
	if p.is_empty(): return "нет профиля"
	var id:=Accounts.owner_id(str(p.get("id","")))
	var owner:=Accounts.owner(c,id)
	if owner.is_empty(): return "нет профиля"
	if id in live: return "матч FACEIT"
	if id in c.get("shared_faceit_queue",{}).get("human",{}).get("ids",[]): return "очередь FACEIT"
	if Injuries.blocked(owner,day): return "травма"
	if owner.has("retired_day") or bool(owner.get("retired",false)): return "завершил карьеру"
	if bool(c.get("clock_faceit_v2",false)) and day==int(c.get("day",day)):
		if not work_status(owner,day,minute).is_empty(): return "работа или учёба"
		if LifePhase.event_busy(owner,day,minute,true): return "срочные дела"
		var personal: Dictionary=owner.get("npc_activity",{})
		var at:=LifeTime.stamp(day,minute)
		if int(personal.get("sleep_plan_day",LifeTime.NONE))==day and at>=int(personal.get("sleep_plan_start",at+1)) and at<int(personal.get("sleep_plan_end",at)): return "сон"
	var pending: Dictionary=c.get("tournaments",{}).get("pending_people",{}).get(id,{})
	if not pending.is_empty() and LifeTime.stamp(day,minute)<=int(pending.get("end",LifeTime.NONE)): return "другой турнир"
	var actual:=LifeTime.status(owner,day,minute)
	if not actual.is_empty():
		return {"IN MATCH":"матч FACEIT","SLEEPING":"сон","TRAINING":"тренировка","DEATHMATCH":"DM","AIM DUEL":"дуэль AIM","TEAM MATCH DAY":"командный матч"}.get(actual,"другая активность")
	if dm_busy(c,id,day,minute): return "DM"
	if aim_busy(owner,day,minute): return "дуэль AIM"
	if include_pending and not commitment(c,owner,day,minute).is_empty(): return "другое обязательство"
	return ""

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

static func commitment(c: Dictionary, p: Dictionary, day: int, minute: int = 0, background: bool = false, ignore_team_reservation: bool = false, fixtures: Fixtures.FixtureView = null, intervals_clear: bool = false) -> String:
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
		if Fixtures.club_day(c,p,day): return "IN TOURNAMENT"
		if not str(p.get("career_life",{}).get("club","")).is_empty() and not Fixtures.regular_fixture(c,day,str(p["career_life"]["club"])).is_empty(): return "TEAM MATCH DAY"
		if Fixtures.pending_amateur_maps(c,p,day)>0 or Fixtures.amateur_day(p,day): return "TEAM MATCH DAY"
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

# Ordinary individual practice is a single 30-minute appointment, never
# the whole 11:00–17:00 block previously displayed as team practice.
# Both training paths check day off and marathon against the same
# identity, rank reaction and date. Read the daily record just once.
static func _training_day(p: Dictionary,day: int,kind: String) -> bool:
	if native_daily_enabled:
		var daily:=_native_day(p,day,kind)
		if not daily.is_empty():
			return daily[4]!=1.0 and NATIVE_DAY_TYPES[int(daily[0])] not in ["DAY LEAVE","MARATHON"]
	var mode:=day_type(p,day)
	if mode in ["DAY LEAVE","MARATHON"]: return false
	return day==1 or mode!="NORMAL" or not _day_off_roll(p,day,kind)

static func training_plan_minute(p: Dictionary,day: int) -> int:
	if Athlete.is_athlete(p) or p.has("retired_day") or bool(p.get("retired",false)) or Injuries.blocked(p,day): return -1
	var kind:=category(p)
	if not _training_day(p,day,kind) or not _training_eligible(p,day,kind): return -1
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
		# _training_day already excluded DAY LEAVE.
		if personal=="CASUAL": return 600 if _chronotype_for(p,kind)=="MORNING" else 1140
	if kind in PRO_KINDS: return 660 if life_roll(p,day,"individual-practice-time",2)==0 else 780
	if _chronotype_for(p,kind)=="NIGHT": return 1020
	return 600 if life_roll(p,day,"individual-practice-time",2)==0 else 660

# Sleep is credited at the wake boundary, not the moment midnight is crossed.
# Overnight queue windows naturally postpone bedtime into the following day.
static func sleep_window(p: Dictionary,day: int) -> Vector2i:
	# Only a morning sleeper without an overnight session needs the
	# second schedule. The category belongs to this single planning call.
	var athlete:=Athlete.is_athlete(p)
	var kind:=category(p) if not athlete else ""
	var previous:=Athlete.window(p,day-1) if athlete else _schedule_for(p,day-1,kind)
	var duration:=Form.npc_sleep_target(p,day)
	var start:=previous.y+30 if previous.x>previous.y else clampi(previous.y-1440+30,-360,0)
	if previous.x<=previous.y and (chronotype(p) if athlete else _chronotype_for(p,kind))=="MORNING":
		var today:=Athlete.window(p,day) if athlete else _schedule_for(p,day,kind)
		start=mini(start,today.x-duration)
	var end:=clampi(ceili(float(start+duration)/15.0)*15,15,1440-15)
	var work:=work_window(p,day)
	if athlete: end=420
	elif work!=Vector2i.ZERO: end=mini(end,work.x)
	if (athlete or work!=Vector2i.ZERO) and start+duration>end:
		# An optional late queue window is not a played match. Plan backwards
		# from the commute. Actual bookings still shorten sleep at settlement.
		start=end-duration
		if start<0 and not athlete:
			var prior:=work_window(p,day-1)
			start=maxi(start,prior.y-1440)
	return Vector2i(start,end)

static func training_today(c: Dictionary, p: Dictionary, day: int) -> bool:
	if Athlete.is_athlete(p): return false
	if not commitment(c,p,day,0,true).is_empty(): return false
	var kind:=category(p)
	return _training_day(p,day,kind) and _training_eligible(p,day,kind)

# The caller has already checked same-day commitments, personal day off and
# marathon. All plan/attribute-dependent values are still read live.
static func _training_eligible(p: Dictionary,day: int,kind: String) -> bool:
	var chance: int = {"T1":82,"T2":75,"T3":68,"SEMI_PRO":64,"TALENT":72,"GRINDER":54,"STREAMER":38,"STUDENT":34,"CASUAL":24,"VETERAN":22}[kind]
	if rating_reaction(p,day)=="TRAIN": chance += 25
	if Form.ControllerRules.temperament(p)=="Трудоголик": chance+=8
	if bool(p.get("faceit_no_account",false)) and p.get("faceit_reentry",{}).get("decision")=="TRAIN":
		chance+=20
	chance = clampi(roundi(float(chance+training_focus(p,day)*10+Attributes.prospect_training_bonus(p,day))*AdaptiveTraining.motivation(p,day)*LifePhase.factor(p,day,"TRAIN")),5,95)
	return _roll(p,day,"training")<chance

# Forecast of scheduled minutes only: no queue, energy or future result
# is generated here. Use the same current and previous overnight windows.
static func forecast_ranked_windows(p: Dictionary,day: int,from_minute: int=0,c: Dictionary={}) -> Array:
	var window:=schedule(p,day)
	var previous:=schedule(p,maxi(1,day-1))
	var kind:=category(p)
	var blocks: Array=LifeTime.blocks(p,day)
	if not c.is_empty():
		for block in Fixtures._pending_blocks(c,p,day): blocks.append(block["span"])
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

static func aim_busy(p: Dictionary,day: int,minute: int) -> bool:
	return _aim_active(ledger(p),LifeTime.stamp(day,minute))

static func _aim_active(s: Dictionary,at: int) -> bool:
	return (at>=int(s.get("aim_start",-1)) and at<int(s.get("aim_until",-1))) or (at>=int(s.get("aim_cup_start",-1)) and at<int(s.get("aim_cup_until",-1)))

static func dm_busy(c: Dictionary, id: String, day: int, minute: int) -> bool:
	var dm: Variant=c.get("cybershoke")
	if not dm is Dictionary: return false
	var at := (day-1)*1440+minute
	var until := int(dm.get("roster_until",-1))
	var ids: Variant=dm.get("ids")
	return ids is Dictionary and at>=until-15 and at<until and ids.has(Accounts.owner_id(id))
