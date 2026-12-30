extends "res://scripts/npc_activity/common.gd"

const Fixtures = preload("res://scripts/npc_activity/fixtures.gd")
const Habits = preload("res://scripts/npc_activity/habits.gd")
const Presence = preload("res://scripts/npc_activity/presence.gd")

const FixtureView = Fixtures.FixtureView
const RankedWindow = Habits.RankedWindow
const _RankedHabit = Habits._RankedHabit

static func forecast_ranked_minutes(p: Dictionary,day: int,from_minute: int=0) -> int:
	var total:=0
	for span in Presence.forecast_ranked_windows(p,day,from_minute):
		total+=int(span.y)-int(span.x)
	return total

# Expose the exact existing gate for contract telemetry; do not make a
# second availability decision or change any player's eligibility.
static func ranked_status(c: Dictionary,p: Dictionary,day: int,minute: int,fixtures: Fixtures.FixtureView = null) -> String:
	if bool(p.get("faceit_no_account",false)): return "NO_ACCOUNT"
	if p.has("staff_start") and staff_mode(p,day)!="FACEIT": return "OFFLINE"
	if Presence.dm_busy(c,str(p.get("id","")),day,minute): return "DEATHMATCH"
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
static func routine_status(c: Dictionary, p: Dictionary, day: int, minute: int, background: bool = false, personal_checks_done: bool = false, ignore_team_reservation: bool = false, commitment_clear: bool = false, fixtures: Fixtures.FixtureView = null, aim_ledger: Variant = null, queue_clear: bool = false, known_kind: String = "") -> String:
	if p.is_empty():
		return "OFFLINE"
	if p.has("retired_day") or bool(p.get("retired",false)) or c.get("npc_generations",_EMPTY_READ).get("retired",_EMPTY_READ).has(str(p.get("id",""))):
		return "RETIRED"
	if not commitment_clear:
		var reserved := Presence.commitment(c,p,day,minute,background,ignore_team_reservation,fixtures)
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
		if Presence._aim_active(personal,LifeTime.stamp(day,minute)): return "AIM DUEL"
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
			# The generic daytime practice estimate must not block the team's
			# actual appointment. Real obligations were checked above.
			if not clocked_day and not (ignore_team_reservation and kind in PRO_KINDS) and hour>=11 and hour<(17 if kind in PRO_KINDS else 13) and not marathon(p,day) and Presence._training_eligible(p,day,kind):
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

static func cup_overlaps(p: Dictionary,day: int,minute: int,duration: int) -> bool:
	var data: Variant=p.get("npc_activity")
	if not data is Dictionary or duration<=0: return false
	var now:=LifeTime.stamp(day,minute)
	var booked:=int(data.get("cup_checkin",LifeTime.NONE))
	if now<=booked and now+duration>=booked: return true
	return now<int(data.get("aim_cup_until",LifeTime.NONE)) and now+duration>int(data.get("aim_cup_start",LifeTime.NONE))

static func can_play(c: Dictionary, p: Dictionary, day: int, minute: int, background: bool = false, fixtures: Fixtures.FixtureView = null, commitment_clear: bool = false) -> bool:
	if p.has("staff_start") and (staff_mode(p,day)!="FACEIT" or not scheduled_at(p,day,minute)): return false
	return not bool(p.get("faceit_no_account",false)) and not cup_overlaps(p,day,minute,CUP_FACEIT_RESERVE) and not Presence.dm_busy(c,str(p.get("id","")),day,minute) and routine_status(c,p,day,minute,background,false,false,commitment_clear,fixtures)=="ONLINE"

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
	if p.has("staff_start") and (staff_mode(p,day)!="AIM" or not scheduled_at(p,day,minute)): return false
	if cup_overlaps(p,day,minute,duration): return false
	var id:=str(p.get("id",""))
	if faceit_busy(c,id,busy_index): return false
	var s := ledger(p)
	if Presence._aim_active(s,LifeTime.stamp(day,minute)) or Presence.dm_busy(c,id,day,minute): return false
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
	if result not in ["INJURED","RETIRED","IN TOURNAMENT","TEAM MATCH DAY","PREPARING FOR TOURNAMENT","TEAM PRACTICE"] and Presence.dm_busy(c,Accounts.owner_id(id),day,minute):
		return "DEATHMATCH"
	return "PLAYER BUSY" if Accounts.owner_id(id)!=id and result in ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY","TEAM PRACTICE"] else result

# Short breaks restore some fatigue once, based on actual elapsed clock time.
# Read-only presence queries never repeatedly grant recovery.
static func mark_activity_end(p: Dictionary,at: int) -> void:
	var s:=ledger(p)
	s["last_end"]=maxi(int(s.get("last_end",LifeTime.NONE)),at)

static func break_recovery(p: Dictionary, day: int, minute: int) -> float:
	var duration := Habits._break_minutes(p,day,minute)
	if duration<=0: return 0.0
	var condition := Form.ensure(p)
	return maxf(0.0,float(condition["fatigue"])-Form.rest_fatigue(condition,duration))

static func available_fatigue(p: Dictionary, day: int, minute: int) -> float:
	var condition := Form.ensure(p)
	var duration := Habits._break_minutes(p,day,minute,condition)
	return Form.rest_fatigue(condition,duration) if duration>0 else float(condition["fatigue"])

static func _fatigue_blocks(p: Dictionary,day: int,minute: int,background: bool) -> bool:
	var condition:=Form.ensure(p)
	var fatigue:=float(condition["fatigue"])
	if background: return fatigue>=60.0
	# At least one whole rest minute lowers fatigue by >=0.133; rounding
	# to tenths and the <=12 strain floor cannot lift it from below 60.
	# Keep initialization/repair above and exact recovery for high fatigue.
	if fatigue<60.0: return false
	var duration:=Habits._break_minutes(p,day,minute,condition)
	return (Form.rest_fatigue(condition,duration) if duration>0 else fatigue)>=60.0

static func recover_break(p: Dictionary, day: int, minute: int) -> void:
	Form.sync_npc_awake(p,(day-1)*1440+minute)
	var duration := Habits._break_minutes(p,day,minute)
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

static func tournament(c: Dictionary, p: Dictionary, day: int) -> String:
	return Fixtures.tournament(c, p, day)

static func club_day(c: Dictionary, p: Dictionary, day: int) -> bool:
	return Fixtures.club_day(c, p, day)

static func amateur_day(p: Dictionary, day: int) -> bool:
	return Fixtures.amateur_day(p, day)

static func cup_start_on_or_after(day: int) -> int:
	return Fixtures.cup_start_on_or_after(day)

static func regular_matchday(c: Dictionary,day: int) -> bool:
	return Fixtures.regular_matchday(c, day)

static func regular_opponent(tag: String,day: int,c: Dictionary={}) -> String:
	return Fixtures.regular_opponent(tag, day, c)

static func regular_fixture(c: Dictionary,day: int,club: String = "") -> Dictionary:
	return Fixtures.regular_fixture(c, day, club)

static func regular_fixtures(c: Dictionary,day: int) -> Array:
	return Fixtures.regular_fixtures(c, day)

static func pending_club_fixture(c: Dictionary,p: Dictionary,day: int) -> Dictionary:
	return Fixtures.pending_club_fixture(c, p, day)

static func pending_amateur_maps(c: Dictionary,p: Dictionary,day: int) -> int:
	return Fixtures.pending_amateur_maps(c, p, day)

static func pending_mix_fixture(c: Dictionary,p: Dictionary,day: int) -> bool:
	return Fixtures.pending_mix_fixture(c, p, day)

static func fixture_view(minute: int) -> FixtureView:
	return Fixtures.fixture_view(minute)

static func _projected_club(c: Dictionary,p: Dictionary,day: int,view: FixtureView) -> Dictionary:
	return Fixtures._projected_club(c, p, day, view)

static func _projected_mix(c: Dictionary,p: Dictionary,day: int,view: FixtureView) -> bool:
	return Fixtures._projected_mix(c, p, day, view)

static func _pending_blocks(c: Dictionary,p: Dictionary,day: int,ignore_team_reservation: bool=false) -> Array:
	return Fixtures._pending_blocks(c, p, day, ignore_team_reservation)

static func sleep_guard(c: Dictionary,day: int) -> Variant:
	return Fixtures.sleep_guard(c, day)

static func commitment_probe_readonly(c: Dictionary,day: int) -> bool:
	return Presence.commitment_probe_readonly(c, day)

static func presence_probe_idempotent(c: Dictionary,p: Dictionary,day: int) -> bool:
	return Presence.presence_probe_idempotent(c, p, day)

static func sleep_blocks_arrival(c: Dictionary,p: Dictionary,day: int,minute: int,pending_view: Variant=null) -> bool:
	return Presence.sleep_blocks_arrival(c, p, day, minute, pending_view)

static func _pending_status(c: Dictionary,p: Dictionary,day: int,minute: int,background: bool,ignore_team_reservation: bool,fixtures: FixtureView = null) -> String:
	return Presence._pending_status(c, p, day, minute, background, ignore_team_reservation, fixtures)

static func reserve_activity(p: Dictionary,day: int,minute: int,duration: int,kind: String) -> void:
	Presence.reserve_activity(p, day, minute, duration, kind)

static func fixture_unavailable(c: Dictionary,p: Dictionary,day: int,minute: int,live: Array,include_pending: bool=false) -> bool:
	return Presence.fixture_unavailable(c, p, day, minute, live, include_pending)

static func reserve_roster(c: Dictionary,board: Array,day: int,minute: int,duration: int,kind: String,include_human: bool=true) -> void:
	Presence.reserve_roster(c, board, day, minute, duration, kind, include_human)

static func commitment(c: Dictionary, p: Dictionary, day: int, minute: int = 0, background: bool = false, ignore_team_reservation: bool = false, fixtures: FixtureView = null, intervals_clear: bool = false) -> String:
	return Presence.commitment(c, p, day, minute, background, ignore_team_reservation, fixtures, intervals_clear)

static func commitment_for(c: Dictionary, id: String, day: int, minute: int = 0, background: bool = false) -> String:
	return Presence.commitment_for(c, id, day, minute, background)

static func training_focus(p: Dictionary,day: int) -> int:
	return Presence.training_focus(p, day)

static func training_plan_minute(p: Dictionary,day: int) -> int:
	return Presence.training_plan_minute(p, day)

static func sleep_window(p: Dictionary,day: int) -> Vector2i:
	return Presence.sleep_window(p, day)

static func training_today(c: Dictionary, p: Dictionary, day: int) -> bool:
	return Presence.training_today(c, p, day)

static func _training_eligible(p: Dictionary,day: int,kind: String) -> bool:
	return Presence._training_eligible(p, day, kind)

static func forecast_ranked_windows(p: Dictionary,day: int,from_minute: int=0,c: Dictionary={}) -> Array:
	return Presence.forecast_ranked_windows(p, day, from_minute, c)

static func aim_busy(p: Dictionary,day: int,minute: int) -> bool:
	return Presence.aim_busy(p, day, minute)

static func _aim_active(s: Dictionary,at: int) -> bool:
	return Presence._aim_active(s, at)

static func dm_busy(c: Dictionary, id: String, day: int, minute: int) -> bool:
	return Presence.dm_busy(c, id, day, minute)

static func personal_busy(p: Dictionary,day: int,minute: int,known_kind: String="") -> bool:
	return Habits.personal_busy(p, day, minute, known_kind)

static func ambition_interest(p: Dictionary,day: int,mode: String,observed: int = -1) -> float:
	return Habits.ambition_interest(p, day, mode, observed)

static func casual_age_factor(p: Dictionary,mode: String) -> float:
	return Habits.casual_age_factor(p, mode)

static func daily_mode_interest(p: Dictionary,day: int,mode: String) -> float:
	return Habits.daily_mode_interest(p, day, mode)

static func monthly_ladder_interest(p: Dictionary,kind: String,day: int,minute: int) -> bool:
	return Habits.monthly_ladder_interest(p, kind, day, minute)

static func ranked_time_factor(minute: int) -> float:
	return Habits.ranked_time_factor(minute)

static func ranked_window(day: int,minute: int,time_factor: float = -1.0) -> RankedWindow:
	return Habits.ranked_window(day, minute, time_factor)

static func wants_ranked(p: Dictionary,day: int,minute: int) -> bool:
	return Habits.wants_ranked(p, day, minute)

static func ranked_preference(p: Dictionary,kind: String,athlete: Variant=null) -> float:
	return Habits.ranked_preference(p, kind, athlete)

static func ranked_free_minutes(p: Dictionary,day: int,minute: int) -> int:
	return Habits.ranked_free_minutes(p, day, minute)

static func ranked_session_scale(p: Dictionary,day: int,minute: int,party: bool=false) -> float:
	return Habits.ranked_session_scale(p, day, minute, party)

static func _wants_ranked(p: Dictionary,day: int,minute: int,time_factor: float) -> bool:
	return Habits._wants_ranked(p, day, minute, time_factor)

static func _wants_ranked_in_window(p: Dictionary,window: RankedWindow,id: String="",packet: Variant=null,batch_rolls: int=-1) -> bool:
	return Habits._wants_ranked_in_window(p, window, id, packet, batch_rolls)

static func _break_minutes(p: Dictionary, day: int, minute: int,known_condition: Variant=null) -> int:
	return Habits._break_minutes(p, day, minute, known_condition)
