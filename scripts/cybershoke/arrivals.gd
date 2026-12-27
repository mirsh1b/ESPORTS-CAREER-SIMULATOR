extends "res://scripts/cybershoke/common.gd"

const HabitsModule = preload("res://scripts/cybershoke/habits.gd")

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
	var offset := HabitsModule._stable_choice(p,StableDmChoice.TIME_OFFSET)+Activity.life_roll(p,day,"pro-dm-jitter",61)-30
	var habit := HabitsModule._stable_choice(p,StableDmChoice.PRO_HABIT)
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
	if p.has("staff_start") and (Activity.staff_mode(p,day)!="DM" or not Activity.scheduled_at(p,day,minute)): return false
	var clear: bool=faceit_clear and presence!=null and presence.native_clear and presence.now==(day-1)*1440+minute and SharedQueue._simple_presence(p,str(p.id),day,minute,presence)
	if not clear:
		if Activity.cup_overlaps(p,day,minute,WINDOW): return false
		if not faceit_clear and Activity.faceit_busy(c,str(p.get("id","")),busy_index): return false
	if HabitsModule.npc_minutes(p,day)>=NPC_DM_LIMIT or (not clear and Injuries.blocked(p,day)): return false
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
			var early := 30+HabitsModule._stable_choice(p,StableDmChoice.EARLY)
			var late := 30+HabitsModule._stable_choice(p,StableDmChoice.LATE)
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
	return int(PRO_DAILY_DM_CHANCE.get(category,16))+HabitsModule._stable_choice(p,StableDmChoice.PRO_AFFINITY)-8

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
		return HabitsModule._daily_choice(p,day,DailyDmChoice.SPECIAL_INTENT)<Special.DM_DAY_CHANCE
	var weekend: bool=Activity.weekend(day)
	if category in Activity.PRO_KINDS:
		var pro_draw:=((draws>>7)&127) if draws>=0 else HabitsModule._daily_choice(p,day,DailyDmChoice.PRO_INTENT)
		var upper:=60 if weekend else 40
		# These are the existing final clamp bounds: no possible motivation,
		# weekend boost or personal affinity can change these two decisions.
		if pro_draw<2 or pro_draw>=upper: return pro_draw<2
		return pro_draw<clampi(roundi(float(pro_dm_chance(p,category))*TrainingPlan.motivation(p,day)*Activity.weekend_interest(p,day)),2,upper)
	var draw:=(draws&127) if draws>=0 else HabitsModule._daily_choice(p,day,DailyDmChoice.INTENT)
	if draw<5 or draw>=98: return draw<5
	var chance := int(DAILY_DM_CHANCE.get(category,60))
	if weekend:
		chance = mini(98,roundi(float(chance)*Activity.weekend_interest(p,day)))
	return draw<clampi(roundi(float(chance)*TrainingPlan.motivation(p,day)),5,98)

static func _arrival_time_factor(minute: int) -> float:
	var hour := float(minute)/60.0
	var evening := exp(-pow((hour-19.5)/5.0,2.0))
	var daytime := exp(-pow((hour-13.0)/6.0,2.0))
	return 0.52+0.54*daytime+0.68*evening

static func wants(c: Dictionary, p: Dictionary, day: int, minute: int, bucket: int,busy_index: Variant = null, profile: Dictionary = {}, camp_hint: int = -2, time_factor: float = -1.0, pending_sleep: Variant = null,faceit_clear: bool = false,try_prefilter: bool = false,fixtures: Activity.FixtureView = null,draws: int=-1,presence: Variant=null,arrival_packet: Variant=null,admission: int=-1) -> bool:
	# DM_ROUTE code 2 includes rest, daily minutes, reserved sleep,
	# availability and daily intent for this uninterrupted roster slice.
	# Still draw the separate arrival decision with the live profile.
	var profile_enabled := not profile.is_empty()
	if admission!=2 or camp_hint!=-1 or profile_enabled:
		if bucket<int(p.get("dm_rest_until",-1)) or NPC_DM_LIMIT-HabitsModule.npc_minutes(p,day)<15:
			return false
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
	var affinity := (((draws>>21)&63) if draws>=0 else HabitsModule._stable_choice(p,StableDmChoice.ARRIVAL_AFFINITY))-20
	# The evening preference raises actual willingness to start; night owls
	# can still train during their own waking hours. No hard occupancy floor.
	var hour := float(minute)/60.0
	var factor := _arrival_time_factor(minute) if time_factor<0.0 else time_factor
	if draws>=0:
		var pro:=category in Activity.PRO_KINDS
		# The schedule, interest roll and weekend multiplier are fields of
		# the same immutable daily profile. Read mutable goals and phase
		# at the usual decision point, including for a new plan mid-day.
		var daily:=Activity._native_day(p,day,category) if Activity.native_daily_enabled and not p.has("staff_start") else PackedFloat64Array()
		var hours:=Vector2i(-1,-1)
		if not pro:
			hours=Vector2i(int(daily[1]),int(daily[2])) if not daily.is_empty() else Activity.schedule(p,day)
		var interest:=Activity.Habits._apply_interest(p,day,"DM",daily[8]) if not daily.is_empty() else Activity.daily_mode_interest(p,day,"DM")
		var weekend:=daily[9] if not daily.is_empty() else Activity.weekend_interest(p,day)
		var args:=PackedFloat64Array([draws,minute,baseline,factor,hours.x,posmod(hours.y-hours.x,1440),
			int((minute>=1380 or minute<360) and Activity.chronotype(p)=="NIGHT"),HabitsModule.npc_minutes(p,day),interest,
			TrainingPlan.motivation(p,day),Habits.interest(HabitsModule._habit_for(p,day,pro)),weekend,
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
		var preferred := posmod(window.x+roundi(float(duration)*(0.16+0.80*float(((draws>>14)&127) if draws>=0 else HabitsModule._daily_choice(p,day,DailyDmChoice.PREFERRED_TIME))/100.0)),1440)
		var distance := absi(posmod(minute-preferred+720,1440)-720)
		chance *= _preferred_distance[distance]
	if Activity.chronotype(p)=="NIGHT" and (hour>=23.0 or hour<6.0):
		chance *= 1.30
	# Players who have already done a meaningful warm-up are less likely
	# to begin a second one. The daily 90-minute safety limit is unchanged.
	chance *= lerpf(1.0,0.43,float(HabitsModule.npc_minutes(p,day))/NPC_DM_LIMIT)
	# Availability may update activity/Form schema, but not category or club.
	chance *= Activity.daily_mode_interest(p,day,"DM")*TrainingPlan.motivation(p,day)*Habits.interest(HabitsModule._habit_for(p,day,category in Activity.PRO_KINDS))*Activity.weekend_interest(p,day)
	if Activity.count(p,day)>0:
		chance *= 1.12
	if Activity.casual_age_factor(p,"DM")<1.0:
		return ((draws>>34) if draws>=0 else HabitsModule._personal_choice(p,"dm-arrival/%d"%bucket,10000))<clampi(roundi(chance*100.0),0,9000)
	return (((draws>>27)&127) if draws>=0 else HabitsModule._personal_choice(p,"dm-arrival/%d"%bucket,100))<clampi(roundi(chance),2,90)

# A modern explicit paid drill does not need the discarded automatic
# weapon selection. Legacy stamps still let the old fallback normalize
# attributes as before, and weapon/style keys are resolved independently.
static func _admission_weapon(p: Dictionary,day: int,at: int,drill: Dictionary) -> String:
	if day>=1 and at>=0 and drill.has("weapon"): return str(drill["weapon"])
	return str(drill.get("weapon",HabitsModule.npc_weapon(p,day,at)))

static func _style_uses_attributes(p: Dictionary,weapon: String,day: int) -> bool:
	return TrainingPlan.current(p,day).get("focus","")!="OPENING" or not "TAP" in _styles_read(weapon)

static func _admission_data(p: Dictionary,weapon: String,day: int) -> Variant:
	if p.has("day") or OS.get_thread_caller_id()!=OS.get_main_thread_id(): return null
	var data: Variant=p.get("development")
	if not data is Dictionary or not data.get("age_day") is int or not _style_uses_attributes(p,weapon,day): return null
	return data if Attributes._can_skip_age_numeric(p,data,data.age_day) else null

static func _admission_style(p: Dictionary,weapon: String,day: int,drill: Dictionary) -> String:
	if not drill.has("style"): return HabitsModule.npc_style(p,weapon,day)
	# Dictionary.get's old eager npc_style() had a real migration side
	# effect, except when an opening plan selected TAP before looking up
	# mechanics. Preserve exactly that normalization; only omit the
	# automatic scoring of options discarded by this explicit drill.
	if _style_uses_attributes(p,weapon,day):
		Attributes.ensure(p)
	return str(drill["style"])

static func npc_pass(c: Dictionary,p: Dictionary,at: int) -> bool:
	return npc_status(c,p,at)!="FREE"

# Different people have different warm-up habits, with per-session variation.
# Most train for a substantial block; a small minority do a short warm-up.
static func session_duration(p: Dictionary,at: int) -> int:
	var bucket := floori(float(at)/WINDOW)
	var salt := "dm-session-v4/%d"%bucket
	var habit := HabitsModule._stable_choice(p,StableDmChoice.SESSION_HABIT)-10
	var roll := HabitsModule._personal_choice(p,salt,101)
	var day := floori(float(at)/1440.0)+1
	var personality := HabitsModule.npc_habit(p,day)
	if personality=="HARDWORKER": return 60+Habits.roll(str(p["id"]),salt+"/hardwork",31)
	if personality=="PRO_WARMUP": return 15+Habits.roll(str(p["id"]),salt+"/warmup",16)
	if roll<6:
		return 15+HabitsModule._personal_choice(p,salt+"/quick",10)
	var kind := Activity.category(p)
	var base := int({"CASUAL":32,"STUDENT":36,"VETERAN":30,"STREAMER":42,"T1":38,"T2":44,"T3":47,"SEMI_PRO":46,"GRINDER":55,"TALENT":57}.get(kind,40))
	return clampi(base+habit+HabitsModule._personal_choice(p,salt+"/length",31),30,90)

# Return an absolute departure boundary, measured from the actual entry time
# rather than from the start of the current 15-minute roster bucket. Do not
# admit someone whose remaining daily budget / timetable permits only a few
# minutes. Inspect future boundaries before joining, not on every UI refresh.
static func _departure_bucket(c: Dictionary,p: Dictionary,at: int,busy_index: Variant = null,fixtures: Activity.FixtureView = null,faceit_clear: bool=false,presence: Variant=null) -> int:
	var day := floori(float(at)/1440.0)+1
	var minute := posmod(at,1440)
	var desired := session_duration(p,at)
	var minimum := 15 if desired<30 else 25
	var remaining := NPC_DM_LIMIT-HabitsModule.npc_minutes(p,day)
	var fatigue_room := floori(maxf(0.0,60.0-Activity.available_fatigue(p,day,minute))/0.16)
	var budget := mini(remaining,fatigue_room)
	var end_bucket := mini(ceili(float(at+desired)/WINDOW),floori(float(at+budget)/WINDOW))
	if end_bucket*WINDOW-at<minimum:
		return -1
	var first := floori(float(at)/WINDOW)+1
	# The owner was just cleared. Only a current, uninterrupted admission
	# may borrow the guards. Cross-midnight and special profiles replay.
	if first<end_bucket and faceit_clear and presence!=null and presence.now==at and not presence.guards.is_empty() and SimBatch.enabled and SimBatch.clock_batches and WINDOW==15 and not p.is_read_only() and p.get("condition") is Dictionary and not p.condition.is_read_only():
		var forecast:=SimBatch.run([p],[SimBatch.DM_DEPARTURE,at,end_bucket,presence.guards])
		if forecast.size()==1:
			var stop:=int(forecast[0])
			return stop if stop*WINDOW-at>=minimum else -1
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
	p["dm_rest_until"]=maxi(int(p.get("dm_rest_until",-1)),bucket+2+HabitsModule._personal_choice(p,"dm-rest-v4/%d"%bucket,3))
	p["dm_last_end"]=at
	Activity.LifeTime.record_elapsed(p,joined_at,at,"DEATHMATCH")
	Activity.mark_activity_end(p,at)
