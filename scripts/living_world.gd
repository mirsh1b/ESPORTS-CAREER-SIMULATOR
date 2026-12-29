extends "res://scripts/living_world/common.gd"
const DailyPages=preload("res://scripts/daily_stat_pages.gd")

const Social = preload("res://scripts/living_world/social.gd")
const Training = preload("res://scripts/living_world/training.gd")

static func _add_slot(slots: Dictionary,minute: int,id: String) -> void:
	var key:=str(minute)
	if not slots.has(key): slots[key]=[]
	slots[key].append(id)

# Both existing people and debuting NPCs use the same appointment rules.
static func _plan_personal_sleep(s: Dictionary,p: Dictionary,day: int,newcomer: bool=false) -> void:
	var window:=Activity.sleep_window(p,day)
	var ledger:=Activity.ledger(p)
	ledger["sleep_plan_day"]=day
	ledger["sleep_target"]=Form.npc_sleep_target(p,day)
	# The new identity has no recorded time before its debut day.
	var start:=maxi(0,window.x) if newcomer else window.x
	ledger["sleep_plan_start"]=Activity.LifeTime.stamp(day,start)
	# Keep the wake boundary occupied until recovery has been credited.
	ledger["sleep_plan_end"]=Activity.LifeTime.stamp(day,window.y)+1
	_add_slot(s["sleep_slots"],window.y,str(p["id"]))

static func _plan_personal_training(s: Dictionary,p: Dictionary,day: int) -> void:
	var minute:=Activity.training_plan_minute(p,day)
	var ledger:=Activity.ledger(p)
	ledger["training_retries"]=0
	if minute>=0:
		ledger["training_plan_day"]=day
		ledger["training_plan_minute"]=minute
		_add_slot(s["training_slots"],minute,str(p["id"]))

static func personal_boundaries(c: Dictionary,day: int) -> Array:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("personal_clock_day",Activity.LifeTime.NONE))!=day: return []
	var result: Array=[]
	var seen: Dictionary={}
	for key in ["sleep_slots","training_slots","training_finish_slots"]:
		for minute in s.get(key,{}):
			var value:=int(minute)
			if not seen.has(value):
				seen[value]=true
				result.append(value)
	return result

# Calendar only needs the nearest strictly future boundary. Read live slots
# on every step because a completed activity can schedule a retry or finish.
static func next_personal_boundary(c: Dictionary,day: int,minute: int,limit: int, dispatch: Variant = null) -> int:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("personal_clock_day",Activity.LifeTime.NONE))!=day: return limit
	if limit<=minute+1: return limit
	# A regular AIM step can contain at most two interior minutes. Probe
	# live slot membership, so retries and new completions are seen at once.
	# Legacy noncanonical keys and longer ranges keep the exact full scan.
	if dispatch!=null and limit<=minute+3 and dispatch.canonical_slots(s,day):
		for probe in range(minute+1,limit):
			var lookup:=str(probe)
			if s["sleep_slots"].has(lookup) or s["training_slots"].has(lookup) or s["training_finish_slots"].has(lookup): return probe
		return limit
	var next:=limit
	for key in ["sleep_slots","training_slots","training_finish_slots"]:
		for raw in s.get(key,{}):
			var boundary:=int(raw)
			if boundary>minute and boundary<next:
				next=boundary
				if next==minute+1: return next
	return next

static func advance_personal(c: Dictionary,day: int,minute: int,excluded: Array=[],tree: SceneTree=null, dispatch: Variant = null) -> void:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("personal_clock_day",Activity.LifeTime.NONE))!=day: return
	var key:=str(minute)
	var sleeping: Dictionary=s.get("sleep_slots",{})
	var training: Dictionary=s.get("training_slots",{})
	var finishing: Dictionary=s.get("training_finish_slots",{})
	if not sleeping.has(key) and not training.has(key) and not finishing.has(key): return
	# Wake-ups, training starts and completions often occupy different
	# slots. Only build a roster for a phase that actually consumes it.
	var sleepers: Array=sleeping.get(key,[])
	var by_id: Dictionary=Training._appointment_index(c,sleepers,dispatch) if not sleepers.is_empty() else {}
	# Completion alone never consults the FACEIT/party exclusion snapshot.
	var busy := {}
	if not sleepers.is_empty() or not training.get(key,[]).is_empty():
		busy=Activity.faceit_busy_index(c)
		for id in excluded: busy[str(id)]=true
	var at:=Activity.LifeTime.stamp(day,minute)
	var started:=Time.get_ticks_usec()
	while not sleepers.is_empty():
		var id:=str(sleepers.pop_back())
		var p: Dictionary=by_id.get(id,{})
		if p.is_empty(): continue
		var ledger:=Activity.ledger(p)
		var start:=int(ledger.get("sleep_plan_start",at))
		start=maxi(start,Activity.LifeTime.latest_end(p))
		for field in ["last_end","aim_until","aim_cup_until"]:
			start=maxi(start,int(ledger.get(field,Activity.LifeTime.NONE)))
		start=maxi(start,int(p.get("dm_last_end",Activity.LifeTime.NONE)))
		var target:=int(ledger["sleep_target"]) if ledger.has("sleep_target") else Form.npc_sleep_target(p,day)
		var minutes:=mini(target,maxi(0,at-start))
		if busy.has(id) or Activity.dm_busy(c,id,day,minute) or Activity.aim_busy(p,day,minute): minutes=0
		ledger["sleep_plan_end"]=at
		Form.npc_sleep(p,day,minutes,at)
		if minutes>0: Activity.LifeTime.reserve(p,day,minute-minutes,minutes,"SLEEPING")
		if tree!=null and Time.get_ticks_usec()-started>=4000:
			await tree.process_frame
			started=Time.get_ticks_usec()
	sleeping.erase(key)
	# Progress is credited only when the reserved 30 minutes have elapsed.
	var finished: Array=finishing.get(key,[])
	if not finished.is_empty():
		if tree!=null: await Training._complete_person_training(c,finished,day,minute,tree,dispatch)
		else: Training._complete_person_training(c,finished,day,minute,null)
	# Settlement can yield. Resolve trainees against the current roster,
	# never a stale index captured before the wake-up/settlement phase.
	finishing.erase(key)
	var trainees: Array=training.get(key,[])
	if not trainees.is_empty(): by_id=Training._appointment_index(c,trainees,dispatch)
	started=Time.get_ticks_usec()
	# Club fixtures and mix membership are shared within a synchronous slice.
	# Each probe still checks its own timestamp, reservations and live ledger.
	var fixtures:=Activity.fixture_view(minute+29) if not trainees.is_empty() else null
	while not trainees.is_empty():
		# Failed starts and retries also consume the frame budget.
		if tree!=null and Time.get_ticks_usec()-started>=4000:
			await tree.process_frame
			started=Time.get_ticks_usec()
			by_id=Training._appointment_index(c,trainees,dispatch)
			fixtures=Activity.fixture_view(minute+29)
		var id:=str(trainees.pop_back())
		var p: Dictionary=by_id.get(id,{})
		if p.is_empty(): continue
		var ledger:=Activity.ledger(p)
		ledger.erase("training_plan_day")
		ledger.erase("training_plan_minute")
		if int(ledger.get("training_started_day",Activity.LifeTime.NONE))==day or int(ledger.get("training_completed_day",Activity.LifeTime.NONE))==day: continue
		var status:=Activity.routine_status(c,p,day,minute,false,false,false,false,fixtures)
		var unavailable:=busy.has(id) or Activity.dm_busy(c,id,day,minute) or Activity.aim_busy(p,day,minute) or Activity.cup_overlaps(p,day,minute,Activity.LifeTime.TRAIN_MINUTES) or Activity.personal_busy(p,day,minute) or not status in ["ONLINE","OFFLINE","TRAINING"]
		for offset in [15,29]:
			# Old saves can lazily build a team plan in commitment().
			if unavailable and Activity.commitment_probe_readonly(c,day): break
			var probe:=minute+int(offset)
			if not Activity.commitment(c,p,day,probe,false,false,fixtures).is_empty() or Activity.personal_busy(p,day,probe): unavailable=true
		if unavailable:
			var retry:=minute+60
			var attempts:=int(ledger.get("training_retries",0))
			if attempts<2 and retry<=1230 and not Injuries.blocked(p,day) and not Activity.personal_day_off(p,day):
				ledger["training_retries"]=attempts+1
				ledger["training_plan_day"]=day
				ledger["training_plan_minute"]=retry
				_add_slot(training,retry,id)
			continue
		Activity.recover_break(p,day,minute)
		Activity.reserve_activity(p,day,minute,Activity.LifeTime.TRAIN_MINUTES,"TRAINING")
		ledger["training_started_day"]=day
		_add_slot(finishing,minute+Activity.LifeTime.TRAIN_MINUTES,id)
		s["training_finish_slots"]=finishing
	training.erase(key)

static func advance_mix_fixtures(c: Dictionary,day: int,excluded: Array=[],tree: SceneTree=null) -> void:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("mix_fixture_pending_day",Activity.LifeTime.NONE))!=day: return
	# Consume the actual appointment once. Old saves with no pending marker
	# already settled their weekend matches at the old daily boundary.
	s.erase("mix_fixture_pending_day")
	if tree!=null: await Social._mix_fixtures(s,index(c),day,_rng("mix-fixtures/%d"%day),c,tree,true,excluded)
	else: Social._mix_fixtures(s,index(c),day,_rng("mix-fixtures/%d"%day),c,null,true,excluded)

static func daily(c: Dictionary, day: int, excluded: Array = [], tree: SceneTree = null, clocked: bool=false, profile: Dictionary={}) -> void:
	var s := ensure(c)
	Market.state(c)
	if day <= int(s["last_day"]):
		return
	# Check birthdays before any club lineups, team training or wages.
	Generations.enforce_pro_age_limit(c,day)
	if clocked:
		s["personal_clock_day"]=day
		s["sleep_slots"]={}
		s["training_slots"]={}
		s["training_finish_slots"]={}
		if Activity.weekend(day): s["mix_fixture_pending_day"]=day
		else: s.erase("mix_fixture_pending_day")
	var rng := _rng("career-day-%d" % day)
	var injury_seed := Injuries.seed_for(c)
	var by_id: Dictionary
	var starters: Dictionary={}
	var club_competition: Dictionary={}
	if clocked:
		# Market's index uses the same last-row rule as index(c), even on
		# legacy duplicates. No person update precedes this selection pass.
		var lineup_context:=Market.lineup_context(c,true)
		by_id=lineup_context["index"]
		var club_budget:=Time.get_ticks_usec()
		for tag in lineup_context["clubs"]:
			if tree!=null and Time.get_ticks_usec()-club_budget>=4000:
				await tree.process_frame
				club_budget=Time.get_ticks_usec()
			var human: bool=str(c.get("pro_career",{}).get("contract",{}).get("tag",""))==str(tag) and int(c.get("pro_career",{}).get("bench_since",0))==0
			for member in Market.lineup(c,str(tag),human,Callable(),lineup_context,true): starters[str(member.get("id",""))]=true
			club_competition[str(tag)]=not Activity.pending_club_fixture(c,{"career_life":{"club":str(tag)}},day).is_empty()
	else:
		by_id=index(c)
	var occupied := {}
	for id in excluded:
		occupied[str(id)] = true
	var today_hint:=Attributes.age_date(day)
	# Keep RNG order and every NPC update intact; only yield between people.
	var slice_started := Time.get_ticks_usec()
	for p in by_id.values():
		if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
			await tree.process_frame
			slice_started = Time.get_ticks_usec()
		# Stagger archival work across days. No RNG or simulation inputs.
		var archive_slot:=day+hash(p.get("id",""))
		if archive_slot%Attributes.NpcPages.LIVE_INTERVAL==0:
			Attributes.NpcPages.roll_profile(p,true,true)
		if archive_slot%DailyPages.INTERVAL==0:
			DailyPages.compact_person(c,str(p.get("id","")),day)
		# LifePhase.update (clocked) or npc_sleep (background) initializes
		# condition before it is consumed below; avoid a redundant full history
		# validation here; reuse the condition dictionary returned by the
		# clocked life-phase or background sleep transition below.
		var condition: Dictionary
		if clocked:
			var club:=str(p.get("career_life",{}).get("club",""))
			var competitive: bool=bool(club_competition.get(club,false)) if not club.is_empty() else Activity.category(p) in ["TALENT","GRINDER","SEMI_PRO"]
			var benched:=not club.is_empty() and not starters.has(str(p["id"]))
			var previous:=str(p.career_life.get("starting_for",""))
			if benched and previous==club and not Injuries.blocked(p,day):
				Form.ControllerRules.milestone(p,"BENCHED",day)
			p.career_life["starting_for"]="" if benched else club
			condition=Activity.LifePhase.update(p,day,club,benched,competitive)
		var medical := Injuries.daily(p,day,injury_seed)
		if not medical.is_empty():
			var e: Dictionary = medical["episode"]
			match str(medical["event"]):
				"INJURY": _note(s,p,day,"%s: %s (%d дн. до полного восстановления)." % [p["name"],Injuries.title(e,true),int(e["end"])-day])
				"RETURNED": _note(s,p,day,"%s вернулся к игре после травмы, восстановление продолжается." % p["name"])
				"RECOVERED": _note(s,p,day,"%s полностью восстановился после травмы." % p["name"])
		if clocked:
			_plan_personal_sleep(s,p,day)
		else: condition=Form.npc_sleep(p,day)
		Form.ControllerRules.daily(p,day)
		AdaptiveTraining.daily(p,day)
		var life: Dictionary = p["career_life"]
		# Age synchronization already normalizes/migrates development and
		# recalculates skill. Reuse its dictionary instead of repeating that
		# full pass for every NPC every day.
		var development: Dictionary = Attributes.sync_age(p,day,true,today_hint)
		life["peak_elo"] = maxi(int(life["peak_elo"]), int(p["elo"]))
		life["form"] = float(condition["form"])-55.0
		life["talent"] = Attributes.talent_rate(development)
		if not Attributes.prospect_kind(p).is_empty(): Chronicle.phase(p,day,Attributes.prospect_phase(p,day))
		Attributes.prospect_daily_decay(p,day)
		if clocked:
			_plan_personal_training(s,p,day)
		elif Activity.training_today(c,p,day) and float(Form.ensure(p)["fatigue"])<60.0 and not occupied.has(str(p["id"])):
			Training._train_person(p,day,rng)
		Roles.age_roles(p,day)
		if Special.is_identity(str(p["id"])):
			Special.daily_post(p,day)
		if day % 28 == 0:
			var rel: Dictionary = life["relations"]
			for id in rel.keys():
				var score := int(rel[id])
				score -= signi(score)
				if score == 0:
					rel.erase(id)
				else:
					rel[id] = score
		if day % 28 == 0:
			# Preserve the old world RNG draw; specialization itself now uses
			# accumulated match evidence instead of a random monthly flip.
			rng.randf()
			if not occupied.has(str(p["id"])):
				var next_role:=Roles.review_specialization(p,day)
				if not next_role.is_empty():
					_note(s,p,day,"%s switched role to %s."%[p["name"],next_role])
	if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
		await tree.process_frame
		slice_started = Time.get_ticks_usec()
	if tree != null:
		await Market.advance(c,day,tree,by_id)
	else:
		Market.advance(c,day,null,by_id)
	if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
		await tree.process_frame
	if clocked:
		# A transfer may change the phase after the morning evaluation.
		for p in by_id.values():
			var club:=str(p.get("career_life",{}).get("club",""))
			if club!=str(p.get("life_phase_v1",{}).get("club","")):
				Activity.LifePhase.update(p,day,club,false,not Activity.pending_club_fixture(c,p,day).is_empty())
	if tree != null:
		await SkinFinance.advance(c,day,tree)
	else:
		SkinFinance.advance(c,day)
	var trace_max:=profile.has("trace_max")
	var review_started:=Time.get_ticks_usec() if trace_max else 0
	if Generations.review(c, day, excluded) > 0:
		SkinFinance.bootstrap(c,day)
		var previous_ids:=by_id
		by_id = index(c)
		Schema.prune_npc_contacts(by_id)
		if clocked:
			# Review runs after the daily appointment pass. New identities
			# must participate in this day's clock, not wait until tomorrow.
			for id in by_id:
				if previous_ids.has(id): continue
				var fresh: Dictionary=by_id[id]
				var competitive:=Activity.category(fresh) in ["TALENT","GRINDER","SEMI_PRO"]
				Activity.LifePhase.update(fresh,day,"",false,competitive)
				_plan_personal_sleep(s,fresh,day,true)
				AdaptiveTraining.daily(fresh,day)
				_plan_personal_training(s,fresh,day)
	if trace_max: profile["review_us"]=int(profile.get("review_us",0))+Time.get_ticks_usec()-review_started
	var generation_state: Dictionary=Generations.state(c)
	var retired_profiles: Dictionary=generation_state.get("retired",{})
	var retired_ids: Array=retired_profiles.keys()
	retired_ids.sort()
	var retired_slice_started:=Time.get_ticks_usec()
	var retired_started:=retired_slice_started
	for retired_id in retired_ids:
		var retired_person: Variant=retired_profiles[retired_id]
		if not retired_person is Dictionary: continue
		_advance_retired_person(c,retired_person,day,today_hint)
		if tree!=null and Time.get_ticks_usec()-retired_slice_started>=4000:
			await tree.process_frame
			retired_slice_started=Time.get_ticks_usec()
	if trace_max:
		profile["retired_us"]=int(profile.get("retired_us",0))+Time.get_ticks_usec()-retired_started
		profile["retired_count"]=retired_ids.size()
	if Activity.weekday(day)==6:
		Social._review_mixes(s, by_id, day, rng, c)
	if Activity.weekend(day) and not clocked:
		if tree!=null:
			await Social._mix_fixtures(s,by_id,day,rng,c,tree)
		else:
			Social._mix_fixtures(s,by_id,day,rng,c)
	# Retired people leave competition, not the world. They keep aging and
	# remain part of the social graph, while the active roster stays unchanged.
	var social_started:=Time.get_ticks_usec() if trace_max else 0
	var social_by_id: Dictionary=by_id.duplicate() if not retired_profiles.is_empty() else by_id
	for retired_id in retired_profiles:
		var retired_person: Variant=retired_profiles[retired_id]
		if retired_person is Dictionary: social_by_id[str(retired_id)]=retired_person
	if tree != null:
		await Social.social_day(c,day,social_by_id,tree)
	else:
		Social.social_day(c,day,social_by_id)
	if trace_max: profile["social_day_us"]=int(profile.get("social_day_us",0))+Time.get_ticks_usec()-social_started
	s["last_day"] = day
	s["days"] = int(s["days"]) + 1

static func record_pro(c: Dictionary, tag: String, team: Array, won: bool, board: Array = [], map_name: String = "", source: String = "TEAM", played_day: int = -1, rounds: int = 24) -> void:
	var day := int(c["day"]) if played_day<0 else played_day
	var s := ensure(c)
	var by_id := index(c)
	if not s["clubs"].has(tag):
		return
	var club: Dictionary = s["clubs"][tag]
	club["maps"] = int(club["maps"]) + 1
	club["wins"] = int(club["wins"]) + int(won)
	var ratings := {}
	var round_counts := {}
	var recorded := {}
	for row in board:
		recorded[str(row["id"])] = row
		ratings[str(row["id"])] = float(row.get("rating", 1.0))
		round_counts[str(row["id"])] = int(row.get("rounds", 24))
	for entry in team:
		var id := str(entry["id"])
		if not by_id.has(id):
			continue
		var p: Dictionary = by_id[id]
		var life: Dictionary = p["career_life"]
		var rating := float(ratings.get(id, clampf(0.75 + float(p["skill"]) / 250.0 + Form.modifier(Form.ensure(p)) / 100.0 + (0.08 if won else -0.08), 0.3, 2.5)))
		# Only the actual participants learn, including emergency stand-ins.
		if recorded.has(id):
			var played: Dictionary = recorded[id]
			var actual_rounds := int(played.get("rounds",rounds))
			ProGame.record(Attributes.ensure(p),str(club.get("tier","")),actual_rounds)
			Attributes.practice(p,str(played.get("map",map_name)),str(played.get("role",p["preferred_role"])),rating,true,source,actual_rounds,day)
			Roles.experience(p,str(played.get("role",p["preferred_role"])),0.45)
		life["pro_maps"] = int(life["pro_maps"]) + 1
		life["pro_wins"] = int(life["pro_wins"]) + int(won)
		life["pro_rating_sum"] = float(life["pro_rating_sum"]) + rating
		if recorded.has(id):
			Chronicle.match_result(p,recorded[id],day,"PRO")
			Form.update(p,"MATCH",day,rating,won,int(recorded[id].get("rounds",rounds)),true)
		life["form"] = float(Form.ensure(p)["form"])-55.0

static func party_match(c: Dictionary, lobby: Dictionary, won: bool, rng: RandomNumberGenerator, known_players: Dictionary = {}, day: int = -1) -> void:
	Social.party_match(c, lobby, won, rng, known_players, day)

static func _social_order(by_id: Dictionary) -> Array:
	return Social._social_order(by_id)

static func social_day(c: Dictionary, day: int, known_players: Dictionary = {}, tree: SceneTree = null) -> void:
	await Social.social_day(c, day, known_players, tree)

static func recruit_for_cup(c: Dictionary, start: int, shortfall: int, rookie: bool) -> void:
	Social.recruit_for_cup(c, start, shortfall, rookie)

static func _review_mixes(s: Dictionary, by_id: Dictionary, day: int, rng: RandomNumberGenerator, c: Dictionary = {}) -> void:
	Social._review_mixes(s, by_id, day, rng, c)

static func _mix_fixtures(s: Dictionary, by_id: Dictionary, day: int, rng: RandomNumberGenerator, c: Dictionary = {}, tree: SceneTree = null, clocked: bool=false,excluded: Array=[]) -> void:
	await Social._mix_fixtures(s, by_id, day, rng, c, tree, clocked, excluded)

static func _train_person(p: Dictionary,day: int,rng: RandomNumberGenerator) -> void:
	Training._train_person(p, day, rng)

static func _appointment_index(c: Dictionary,owners: Array, dispatch: Variant = null) -> Dictionary:
	return Training._appointment_index(c, owners, dispatch)

static func _complete_person_training(c: Dictionary,finished: Array,day: int,minute: int,tree: SceneTree, dispatch: Variant = null) -> void:
	await Training._complete_person_training(c, finished, day, minute, tree, dispatch)
