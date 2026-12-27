extends RefCounted
const SimBatch = preload("res://scripts/simulation_batches.gd")

# A single owner-level registry shared by manual, planned and LIVE ranked
# matchmaking. No per-frame NPC timers or separate queue for the human.
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Policy = preload("res://scripts/ranked_search_policy.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const DarknetWork = preload("res://scripts/darknet_work_history.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Schema = preload("res://scripts/save_schema.gd")
const LFG = preload("res://scripts/underground_lfg.gd")
# A premade includes its captain. A match still has two sides of five.
const MAX_PARTY_SIZE := 3
const STEP := 15
const POLL_MINUTES := Policy.POLL_MINUTES
const MAX_WAIT_MINUTES := Policy.MAX_WAIT_MINUTES
const STATUS := "QUEUED FOR FACEIT"
const DECLINE_COOLDOWN := 30
const _EMPTY_ENTRY := {} # Read-only fallback, never inserted into the registry.
static var _probe_booked_before_intent := OS.get_environment("NR_QUEUE_BOOKED_BEFORE_INTENT")=="1"

const _STATE_TEMPLATE := {"entries":{},"cooldown":{},"tick":-1,"serial":0,"joined":0,"withdrawn":0,"offers":0,"declined":0,"matched":0,"human":{},"last_player_declines":0}

static func state(c: Dictionary) -> Dictionary:
	var raw_state: Variant=c.get("shared_faceit_queue")
	var s: Dictionary=raw_state if raw_state is Dictionary else {}
	Schema.fill_template(s,_STATE_TEMPLATE)
	c["shared_faceit_queue"] = s
	return s

static func stamp(day: int, minute: int) -> int:
	return (day-1)*1440+minute

static func entries_of(c: Dictionary) -> Dictionary:
	var s: Variant = c.get("shared_faceit_queue")
	var rows: Variant=s.get("entries") if s is Dictionary else null
	return rows if rows is Dictionary else {}

static func count(c: Dictionary) -> int:
	return entries_of(c).size()

static func cooldown_remaining(c: Dictionary,id: String,now: int) -> int:
	var cooldown: Variant=state(c).get("cooldown",{})
	if not cooldown is Dictionary: return 0
	return maxi(0,int(cooldown.get(Accounts.owner_id(id),0))-now)

static func queued(c: Dictionary, id: String) -> bool:
	return entries_of(c).has(Accounts.owner_id(id))

static func waiting(c: Dictionary, id: String, now: int) -> int:
	return waiting_in(entries_of(c),id,now)

# Synchronous callers can reuse the current registry reference. No snapshot
# of queue timestamps survives an invitation, refresh or simulation yield.
static func waiting_in(entries: Dictionary,id: String,now: int) -> int:
	var row: Variant = entries.get(Accounts.owner_id(id))
	return maxi(0,now-int(row.get("since",now))) if row is Dictionary else 0

# A group starts searching when its last member joins; older members
# cannot lend their expanded search to somebody who has only just arrived.
static func group_since(entries: Dictionary, group: Array, now: int) -> int:
	var since := -2147483648
	for person in group:
		var row: Dictionary = entries.get(Accounts.owner_id(str(person["id"])),_EMPTY_ENTRY)
		since=maxi(since,int(row.get("since",now)))
	return since if not group.is_empty() else now

static func compatible_candidate(entries: Dictionary, person: Dictionary, center: float, radius: int, now: int) -> bool:
	if radius<0: return false
	var row: Dictionary = entries.get(Accounts.owner_id(str(person["id"])),_EMPTY_ENTRY)
	if row.is_empty() or now>=int(row.get("until",0)): return false
	var elo := float(person["elo"])
	var gap := absf(elo-center)
	# The intersection can never be wider than the anchor's own radius.
	if gap>float(radius): return false
	var own_radius := Policy.radius_at(elo,int(row.get("since",now)),now)
	return own_radius>=0 and gap<=float(mini(radius,own_radius))

static func compatible_pool(entries: Dictionary, candidates: Array, center: float, radius: int, now: int) -> Array:
	var pool := candidates.filter(func(p: Dictionary) -> bool: return compatible_candidate(entries,p,center,radius,now))
	Policy.order_candidates(pool,center)
	return pool

# The controller registers intent; the dispatcher alone selects a lobby.
# Offers are transient on reload, just like an interrupted manual session.
static func begin_human(c: Dictionary, party: Array, now: int) -> void:
	if party.size()+1>MAX_PARTY_SIZE: return
	state(c)["human"] = {"phase":"SEARCHING","since":now,"party":party.duplicate(),"ids":[]}
	state(c)["last_player_declines"]=0

# A read-only scheduling view. Explicitly registered parties have the same
# start and deadline for every member; never manufacture persistent NPC arrivals.
static func scheduling_entries(c: Dictionary, registered_group: Array) -> Dictionary:
	var entries := entries_of(c)
	if registered_group.is_empty(): return entries
	var view := entries.duplicate()
	var since := int(state(c)["human"].get("since",0))
	for person in registered_group:
		view[Accounts.owner_id(str(person["id"]))]={"since":since,"until":since+MAX_WAIT_MINUTES}
	return view

static func publish_offer(c: Dictionary, lobby: Dictionary) -> void:
	reserve_human(c,lobby,false)
	state(c)["human"]["lobby"]=lobby

static func take_offer(c: Dictionary) -> Dictionary:
	var human: Dictionary=state(c)["human"]
	if human.get("phase","")!="OFFER": return {}
	var lobby: Dictionary=human.get("lobby",{})
	human.erase("lobby")
	return lobby

static func occupied_room(c: Dictionary) -> int:
	var phase := str(state(c)["human"].get("phase",""))
	return 1 if phase in ["OFFER","PLAYING"] else 0

static func set_human_radius(c: Dictionary, radius: int) -> void:
	var human: Dictionary = state(c)["human"]
	if human.get("phase","")=="SEARCHING":
		human["radius"]=radius

static func reserve_human(c: Dictionary, lobby: Dictionary, playing: bool) -> void:
	var human: Dictionary = state(c)["human"]
	var ids: Array = []
	for person in lobby.get("ours",[])+lobby.get("theirs",[]):
		var id := str(person.get("id",""))
		if id!="you" and not id.is_empty(): ids.append(Accounts.owner_id(id))
	human["ids"] = ids
	human["phase"] = "PLAYING" if playing else "OFFER"

static func release_human(c: Dictionary) -> void:
	var s := state(c)
	s["human"] = {}
	s["last_player_declines"]=0

static func human_status(c: Dictionary,id: String) -> String:
	var s: Variant = c.get("shared_faceit_queue",{})
	if not s is Dictionary or not s.get("human",{}) is Dictionary: return ""
	var human: Dictionary = s.get("human",{})
	if not Accounts.owner_id(id) in human.get("ids",[]): return ""
	return "IN MATCH" if human.get("phase","")=="PLAYING" else "FACEIT ACCEPTED"

static func reserved(c: Dictionary) -> Array:
	var s: Variant = c.get("shared_faceit_queue")
	var human: Variant = s.get("human") if s is Dictionary else null
	var ids: Variant = human.get("ids") if human is Dictionary else null
	return ids if ids is Array else []

static func leave(c: Dictionary, id: String, now: int, cooldown: int = 0) -> void:
	_leave_owner(state(c),Accounts.owner_id(id),now,cooldown)

static func _leave_owner(s: Dictionary, owner: String, now: int, cooldown: int = 0) -> void:
	if s["entries"].has(owner):
		s["entries"].erase(owner)
		s["withdrawn"] = int(s["withdrawn"])+1
	if cooldown>0:
		if not s.get("cooldown") is Dictionary: s["cooldown"]={}
		s["cooldown"][owner] = now+cooldown

static func _admit_ready_parties(c: Dictionary,s: Dictionary,busy: Dictionary,day: int,minute: int) -> void:
	var now:=stamp(day,minute)
	var entries: Dictionary=s["entries"]
	LFG.prune(c,entries,now)
	for ids in LFG.ready_continuations(c,day,minute,busy,s["cooldown"]):
		if not LFG.activate_continuation(c,ids,now,now+MAX_WAIT_MINUTES): continue
		for raw in ids:
			var id:=Accounts.owner_id(str(raw))
			if not entries.has(id): s["joined"]=int(s["joined"])+1
			entries[id]={"since":now,"until":now+MAX_WAIT_MINUTES}

# Replacements and returning players need not occupy their numeric ID
# slot. Check the actual owner at the calendar position and preserve the
# normal authoritative lookup, including retired records, for every miss.
static func _indexed_owner(c: Dictionary,id: String,dispatch: Variant) -> Dictionary:
	var owner:=Accounts.owner_id(id)
	var slot:=int(dispatch.slot_of.get(owner,-1))
	var players: Array=c["faceit_players"]
	if slot>=0 and slot<players.size() and players[slot].get("id")==owner:
		return players[slot]
	return Accounts.owner(c,id)

# These lookups describe the current read-only inputs, not candidate
# eligibility. The authoritative queue still validates every existing entry.
# Neither this view nor its party/fixture sources may survive a frame yield.
class _ScanInputs:
	var bans: Variant
	var bans_after: int
	var no_worker_jobs := false
	var worker_ids: Variant
	var probe_booked := false
	var sleep_guard: Variant
	var fixtures: Activity.FixtureView
	var native_clear:=false
	var team_pending: Dictionary
	var team_plan: Dictionary
	var cup_pending: Dictionary
	var amateur: Dictionary
	var now:=0
	var dm: Dictionary
	var resolved:=0
	var guards: Array=[]

static var native_online:=OS.get_environment("NR_FACEIT_NATIVE_ONLINE")!="0"
static var native_presence:=OS.get_environment("NR_FACEIT_NATIVE_PRESENCE")!="0"

# Borrow global bookings only for this synchronous scan. Local health,
# reservations, profession and team membership are reread on every visit.
static func _prepare_presence(c: Dictionary,day: int,minute: int,inputs: _ScanInputs) -> void:
	if not native_presence or day<1 or minute<0 or minute>=1440: return
	# v1 implements these constants in the compiled guard. If the rules
	# change independently, continue with the normal availability query.
	if Activity.CUP_FACEIT_RESERVE!=90 or Activity.LifeTime.TRAIN_MINUTES!=30 or Activity.Form.STRAIN_MAX!=60.0: return
	if not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_clear_v1"): return
	var pending: Variant=Activity.sleep_guard(c,day)
	if not pending is Dictionary: return
	inputs.cup_pending=pending
	var teams: Dictionary=c.get("team_life",_EMPTY_ENTRY)
	var people: Variant=teams.get("pending_people",_EMPTY_ENTRY)
	if not people is Dictionary: return
	inputs.team_pending=people
	var plan: Dictionary=teams.get("plan",_EMPTY_ENTRY)
	if int(plan.get("day",0))==day and not bool(plan.get("settled",false)):
		if not plan.get("by_person") is Dictionary: return
		inputs.team_plan=plan["by_person"]
	var event: Variant=c
	for key in ["pro_career","amateur_circuit","event"]:
		event=event.get(key,_EMPTY_ENTRY)
		if not event is Dictionary: return
	if int(event.get("day",-1))==day:
		var reserved: Variant=event.get("reserved",_EMPTY_ENTRY)
		if not reserved is Dictionary: return
		inputs.amateur=reserved
	inputs.now=stamp(day,minute)
	var dm: Variant=c.get("cybershoke")
	if dm is Dictionary and dm.get("ids") is Dictionary:
		var until:=int(dm.get("roster_until",-1))
		if inputs.now>=until-15 and inputs.now<until: inputs.dm=dm["ids"]
	inputs.native_clear=true
	if native_online and SimBatch.enabled and Activity.native_daily_enabled and Activity._memo_allowed() and int(c.get("living_world",_EMPTY_ENTRY).get("personal_clock_day",0))==day:
		inputs.guards=[inputs.cup_pending,inputs.team_pending,inputs.team_plan,inputs.amateur,inputs.dm,Activity.Athlete.DATA,c.get("npc_generations",_EMPTY_ENTRY).get("retired",_EMPTY_ENTRY)]

# Consume only in the current synchronous slice. Active reservations,
# incomplete ledgers and nonstandard profiles keep the point query.
static func _online_batch(rows: Array,first: int,day: int,minute: int,inputs: _ScanInputs,lookup: Variant=null) -> PackedFloat64Array:
	if inputs.guards.is_empty() or first>=rows.size(): return PackedFloat64Array()
	var last:=mini(rows.size(),first+64)
	var answers:=SimBatch.run(rows,[SimBatch.ONLINE,day,minute,inputs.guards+[Activity.tiers],first,last,lookup])
	return answers if answers.size()==last-first else PackedFloat64Array()

static func _online(c: Dictionary,p: Dictionary,day: int,minute: int,inputs: _ScanInputs,answer: float) -> bool:
	if (answer==0 or answer==1) and not p.is_read_only() and not p["condition"].is_read_only():
		inputs.resolved+=1
		# Club and mix schedules never override a live match. Preserve the bench,
		# tournament and half-open time rules from the original point query.
		if answer==1 and inputs.fixtures!=null and (p.career_life.get("club","")!="" or p.career_life.get("mix","")!=""):
			return Activity._pending_status(c,p,day,minute,false,false,inputs.fixtures).is_empty()
		return answer==1
	return _can_play(c,p,day,minute,inputs)

static func _simple_presence(p: Dictionary,id: String,day: int,minute: int,inputs: _ScanInputs) -> bool:
	if inputs.cup_pending.has(id) or inputs.team_pending.has(id) or inputs.team_plan.has(id) or inputs.amateur.has(id): return false
	if inputs.dm.has(Accounts.owner_id(id)) or Activity.Athlete.DATA.has(id): return false
	var life: Variant=p.get("career_life",_EMPTY_ENTRY)
	if not life is Dictionary or not str(life.get("club","")).is_empty() or not str(life.get("mix","")).is_empty(): return false
	if not Activity.dota_occupation(p).is_empty() or (p.has("life_intervals") and not Activity.LifeTime.status(p,day,minute).is_empty()): return false
	var personal: Variant=p.get("npc_activity")
	var condition: Variant=p.get("condition")
	if not personal is Dictionary or not condition is Dictionary or p.is_read_only() or condition.is_read_only(): return false
	return ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_clear_v1",personal,condition,day,inputs.now)==true

static func _can_play(c: Dictionary,p: Dictionary,day: int,minute: int,inputs: _ScanInputs,commitment_clear: bool=false) -> bool:
	if commitment_clear: return Activity.can_play(c,p,day,minute,false,inputs.fixtures,true)
	if p.has("staff_start") or not inputs.native_clear: return Activity.can_play(c,p,day,minute,false,inputs.fixtures)
	if p.is_empty() or bool(p.get("faceit_no_account",false)): return false
	if not _simple_presence(p,str(p.get("id","")),day,minute,inputs):
		return Activity.can_play(c,p,day,minute,false,inputs.fixtures)
	inputs.resolved+=1
	return Activity.routine_status(c,p,day,minute,false,false,false,true,inputs.fixtures,p["npc_activity"],true)=="ONLINE"

static func _scan_inputs(c: Dictionary,day: int,minute: int,arrivals: bool) -> _ScanInputs:
	var result:=_ScanInputs.new()
	var moderation: Variant=c.get("faceit_moderation",_EMPTY_ENTRY)
	if moderation is Dictionary:
		var rows: Variant=moderation.get("bans")
		result.bans=rows if rows is Dictionary else _EMPTY_ENTRY
	result.bans_after=maxi(0,int(c.get("day",1)) if day<0 else day)
	result.fixtures=Activity.fixture_view(minute)
	_prepare_presence(c,day,minute,result)
	if arrivals:
		var service: Variant=c.get("darknet_service",_EMPTY_ENTRY)
		var jobs: Variant=service.get("npc_active",_EMPTY_ENTRY) if service is Dictionary else null
		result.no_worker_jobs=jobs is Dictionary and jobs.is_empty()
		if jobs is Dictionary:
			var helpers: Variant=service.get("npc_helpers",_EMPTY_ENTRY)
			if result.no_worker_jobs:
				result.worker_ids=_EMPTY_ENTRY
			elif helpers is Dictionary and not jobs.has(""):
				# Only a membership filter. The live contract still decides
				# whether either person is actually working this shift.
				result.worker_ids=jobs.duplicate()
				result.worker_ids.merge(helpers)
		# Native presence already captured the same tournament ledger in
		# this synchronous slice. Legacy inputs retain their own read.
		result.sleep_guard=result.cup_pending if result.native_clear else Activity.sleep_guard(c,day)
		# Historical/unclocked callers retain their established probe order.
		result.probe_booked=_probe_booked_before_intent and day>=1 and bool(c.get("clock_faceit_v2",false)) and Activity.commitment_probe_readonly(c,day)
	return result

static func _scan_banned(c: Dictionary,id: String,day: int,inputs: _ScanInputs) -> bool:
	if not inputs.bans is Dictionary: return Moderation.banned(c,id,day)
	if inputs.bans.is_empty(): return false
	# ban_until returns 0 unless the expiry is both in the future and
	# positive. Keep account aliases resolved on every actual lookup.
	return int(inputs.bans.get(Moderation.identity(id),0))>inputs.bans_after

static var batch_intent:=OS.get_environment("NR_FACEIT_BATCH_INTENT")!="0"
static var reuse_arrivals:=OS.get_environment("NR_FACEIT_REUSE_ARRIVALS")!="0"

static func _join(s: Dictionary,seen: Dictionary,id: String,tick: int,now: int) -> void:
	var patience:=mini(MAX_WAIT_MINUTES,18+posmod(("%s/%d/patience" % [id,tick]).hash(),43))
	s["entries"][id]={"since":now,"until":now+patience}
	seen[id]=true
	s["joined"]=int(s["joined"])+1

# Introductory and later days have different packet formats and eligibility rules.
# Script-only positive decisions stay interleaved in the original order.
# Never retain a profile, decision or fixture view across a frame boundary.
class ArrivalBatch:
	var packet:=PackedFloat64Array()
	var people: Array[Dictionary]=[]
	var slots:=PackedInt32Array()
	var later_rows: Array=[]
	var accepted_native:=0
	var calls:=0
	var rows:=0

static func _flush_batch(batch: ArrivalBatch,c: Dictionary,s: Dictionary,seen: Dictionary,window: Activity.RankedWindow,inputs: _ScanInputs,checked: Variant) -> void:
	if batch.people.is_empty(): return
	var results: Variant=null
	var later:=window.day>1
	if later and not batch.later_rows.is_empty():
		results=SimBatch.run(batch.later_rows,[SimBatch.RANKED_CLOCK,window.day,batch.packet])
		if results.size()!=batch.later_rows.size():
			results=null
		else:
			batch.calls+=1
			batch.rows+=batch.later_rows.size()
	elif not later and batch.packet.size()>2:
		results=ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",1,batch.packet)
		batch.calls+=1
		batch.rows+=(batch.packet.size()-2)>>2
		if not results is PackedFloat64Array or results.size()*4+2!=batch.packet.size(): results=null
	var at:=stamp(window.day,window.minute)
	# A fused batch may already contain only confirmed volunteers. No
	# deferred roll means no filtering, but availability is still live.
	var willing:=batch.people
	if batch.packet.size()>(0 if later else 2):
		willing=[]
		for index in batch.people.size():
			var person:=batch.people[index]
			var slot:=batch.slots[index]
			if slot>=0 and later:
				var threshold:=float(results[slot]) if results!=null else -1.0
				if not is_finite(threshold) or threshold<0.0 or threshold>8500.0:
					if not Activity._wants_ranked_in_window(person,window,str(person["id"])): continue
				else:
					batch.accepted_native+=1
					if threshold==0.0: continue
					var roll:=int(batch.packet[slot*9+8])
					if roll>=roundi(threshold*Activity.ranked_session_scale(person,window.day,window.minute)): continue
			elif slot>=0:
				if results==null or (results[slot]!=0.0 and results[slot]!=1.0):
					if not Activity._wants_ranked_in_window(person,window,str(person["id"])): continue
				elif results[slot]==0.0: continue
			willing.append(person)
	var answers:=_online_batch(willing,0,window.day,window.minute,inputs)
	for i in willing.size():
		var person:=willing[i]
		if not _online(c,person,window.day,window.minute,inputs,answers[i] if i<answers.size() else -1.0): continue
		var id:=str(person["id"])
		_join(s,seen,id,int(s["tick"]),at)
		if checked!=null and reuse_arrivals: checked[id]=person
	batch.people.clear()
	batch.slots.clear()
	batch.later_rows.clear()
	batch.packet.resize(0 if later else 2)

static func refresh(c: Dictionary, day: int, minute: int, busy_ids: Array = [], excluded: Array = [], tree: SceneTree = null, profile: Dictionary = {}, dispatch: Variant = null, live_owners: Variant = null, checked: Variant = null) -> void:
	if checked!=null: checked.clear()
	var timings: Dictionary=dispatch.max_profile if dispatch!=null and "max_profile" in dispatch else {}
	var published := state(c)
	# Keep readers on the last complete queue during a cooperative refresh.
	# The smooth caller owns the simulation; a conflicting queue mutation
	# invalidates the staged refresh rather than overwriting invitations.
	var now := stamp(day,minute)
	var tick := floori(float(now)/STEP)
	# Cleanup only removes entries. Keep a journal until commit and
	# allocate a conflict snapshot only if we actually yield to a reader.
	# New waves still stage the full registry, including ordered additions.
	var cleanup:=int(published["tick"])==tick
	var staged: bool=tree!=null and (not cleanup or published["entries"].size()>32)
	var journal:=staged and cleanup
	var original:=published.duplicate(true) if staged and not journal else {}
	var removals: Dictionary={}
	# Keep one fully detached comparison snapshot. Refresh only replaces
	# entry rows, erases keys and writes scalar counters/cooldowns; it never
	# edits existing entry payloads or the human reservation dictionary.
	# Copy the two writable dictionaries, sharing only untouched values with
	# the private baseline (not with the published queue).
	var s := original.duplicate() if staged and not journal else published
	if staged and not journal:
		s["entries"]=original["entries"].duplicate()
		s["cooldown"]=original["cooldown"].duplicate()
	var entries: Dictionary = s["entries"]
	var cooldown: Dictionary = s["cooldown"]
	var profile_enabled := not profile.is_empty()
	if profile_enabled:
		profile["queue_snapshot_copies"] = int(profile.get("queue_snapshot_copies",0))+(1 if staged and not journal else 0)
	var reservations := reserved(c)
	# Borrow only the same captured LIVE owners. Retry reads fresh queue
	# reservations without mutating that snapshot or the matchmaker's set.
	var supplied:=live_owners is Dictionary
	var human: Dictionary = s["human"]
	var party: Array=human.get("party",[]) if human.get("phase","")=="SEARCHING" else []
	# A poll normally adds no reservations. Borrow the read-only owner set
	# in that case, and isolate it before adding any extra exclusions.
	var busy: Dictionary=live_owners if supplied else {}
	if not supplied or not (excluded.is_empty() and reservations.is_empty() and party.is_empty()):
		if supplied: busy=busy.duplicate()
		for group in [([] if supplied else busy_ids),excluded,reservations,party]:
			for raw in group:
				busy[Accounts.owner_id(str(raw))] = true
	# Immediate exclusion even between arrival ticks. Pending invitations
	# remain queued until claimed; in ordinary play the clock is paused.
	var pending: Array = reservations if human.get("phase","")=="OFFER" else []
	var preparing := LFG.preparing(c,now)
	# Walk the queue once, not every player already in a LIVE room.
	# Capture survivors in insertion order, before the first possible yield.
	var entry_ids:=entries.keys()
	var pruned:=PackedFloat64Array()
	if pending.is_empty() and entry_ids.size()>=16 and SimBatch.enabled and SimBatch.world and SimBatch.clock_batches:
		pruned=SimBatch.run(entry_ids,[SimBatch.QUEUE_PRUNE,entries,busy,preparing,now])
	if not pruned.is_empty():
		for i in range(1,pruned.size()):
			var removal:=int(pruned[i])
			var id: Variant=entry_ids[absi(removal)-1]
			if journal: removals[id]=-1 if removal<0 else STEP
			elif removal<0: entries.erase(id)
			else: _leave_owner(s,str(id),now,STEP)
	else:
		for id in entry_ids:
			if (busy.has(id) or preparing.has(id)) and not id in pending:
				if journal: removals[id]=-1
				else: entries.erase(id)
				continue
			var row = entries[id]
			if not row is Dictionary or now<int(row.get("since",now+1)) or (now>=int(row.get("until",0)) and not id in pending):
				if journal: removals[id]=STEP
				else: _leave_owner(s,str(id),now,STEP)
	if cleanup:
		# Work, school, practice and restrictions can change between arrival
		# ticks. Do not retain an unavailable player just because arrivals
		# are intentionally evaluated only once per fifteen minutes.
		var cleanup_started := Time.get_ticks_usec()
		var scan_start:=cleanup_started
		var any_left:=entries.size()>removals.size()
		var indexed: bool=dispatch!=null and any_left and dispatch.prepare(c)
		var inputs:=_scan_inputs(c,day,minute,false) if any_left else null
		var answers:=PackedFloat64Array()
		var slots:=PackedFloat64Array()
		var first:=0
		for i in entry_ids.size():
			var id: Variant=entry_ids[i]
			if removals.has(id) or (not journal and not entries.has(id)): continue
			if journal and Time.get_ticks_usec()-cleanup_started>=4000:
				if original.is_empty():
					original=published.duplicate(true)
					if profile_enabled: profile["queue_snapshot_copies"]+=1
					if not timings.is_empty(): timings["queue_cleanup_snapshots"]=int(timings.get("queue_cleanup_snapshots",0))+1
				if checked!=null: checked.clear()
				if not timings.is_empty(): timings["queue_verified"]=int(timings.get("queue_verified",0))+inputs.resolved
				answers.clear()
				slots.clear()
				inputs=null
				await tree.process_frame
				cleanup_started=Time.get_ticks_usec()
				if indexed: indexed=dispatch.prepare(c)
				inputs=_scan_inputs(c,day,minute,false)
			if id in pending: continue
			# One synchronous packet resolves the actual owner slot and its
			# availability. No persisted lookup or verdict crosses an await.
			if indexed and not inputs.guards.is_empty() and i>=first+maxi(answers.size(),slots.size()):
				first=i
				if SimBatch.clock_batches and SimBatch.world and entry_ids.size()>=16:
					slots=SimBatch.run(entry_ids,[SimBatch.QUEUE_SLOTS,day,minute,inputs.guards+[Activity.tiers],i,mini(i+64,entry_ids.size()),c.faceit_players,dispatch.slot_of])
				if slots.is_empty():
					answers=_online_batch(entry_ids,i,day,minute,inputs,dispatch.by_id)
					if answers.is_empty(): inputs.guards.clear()
			var code:=int(slots[i-first]) if i-first<slots.size() else 0
			var person: Dictionary
			var answer:=-1.0
			if code!=0:
				person=c.faceit_players[absi(code)-1]
				answer=1.0 if code>0 else 0.0
				# Nonzero slots have verified string keys. Positive club and
				# mix answers still need the fixture overlay in _online.
				# The physical ID has already been checked. An unrelated ban
				# needs no owner lookup. Keep aliases on the general path.
				var clear_ban: bool=inputs.bans is Dictionary and (inputs.bans.is_empty() or
					(id.begins_with("npc_") and not id.begins_with("npc_alt_") and not inputs.bans.has(id)))
				if clear_ban and (code<0 or inputs.fixtures==null or (person.career_life.get("club","")=="" and person.career_life.get("mix","")=="")) and not person.is_read_only() and not person.condition.is_read_only():
					inputs.resolved+=1
					if code<0:
						if journal: removals[id]=0
						else: _leave_owner(s,id,now)
					elif checked!=null: checked[id]=person
					continue
			var owner_key:=str(id)
			if code==0:
				person=_indexed_owner(c,owner_key,dispatch) if indexed else Accounts.owner(c,owner_key)
				if i-first<answers.size() and is_same(person,dispatch.by_id.get(id)): answer=answers[i-first]
			if _scan_banned(c,owner_key,day,inputs) or not _online(c,person,day,minute,inputs,answer):
				if journal: removals[id]=0
				else: _leave_owner(s,owner_key,now)
			elif checked!=null and indexed:
				checked[owner_key]=person
		if not timings.is_empty():
			if inputs!=null: timings["queue_verified"]=int(timings.get("queue_verified",0))+inputs.resolved
			timings["queue_recheck_us"]=int(timings.get("queue_recheck_us",0))+Time.get_ticks_usec()-scan_start
		if journal:
			# No published entries were touched while scanning. Validate once
			# at commit, even when a crowded queue needed several frames.
			if not original.is_empty():
				var current:=state(c)
				if current!=original:
					if checked!=null: checked.clear()
					if int(current["tick"])<=tick:
						refresh(c,day,minute,busy_ids,excluded,null,profile,null,live_owners)
					return
				s=current
				entries=current["entries"]
			for id in removals:
				if removals[id]<0: entries.erase(id)
				else: _leave_owner(s,str(id),now,removals[id])
			if not timings.is_empty():
				timings["queue_journal_polls"]=int(timings.get("queue_journal_polls",0))+1
				timings["queue_journal_changes"]=int(timings.get("queue_journal_changes",0))+removals.size()
		_admit_ready_parties(c,s,busy,day,minute)
		return
	if int(s["tick"])>tick:
		entries.clear()
		cooldown.clear()
	s["tick"] = tick
	for id in cooldown.keys():
		if int(cooldown[id])<=now: cooldown.erase(id)
	var seen := {}
	var contracts:=DarknetWork.active_queue_contracts(c,day)
	var observations: Dictionary={}
	for worker in contracts:
		if busy.has(worker): observations[worker]="RESERVED_OR_PLAYING"
	# Minute is fixed throughout this arrival tick; NPC state is still live.
	var window:=Activity.ranked_window(day,minute)
	if dispatch!=null and "aim" in dispatch and dispatch.aim.rolls!=null:
		var hour: Dictionary=dispatch.aim.rolls.at(day,minute)
		var quarter: int=(minute%60)/STEP
		window.use_hour(hour,quarter)
	var inputs:=_scan_inputs(c,day,minute,true)
	var scan_started:=Time.get_ticks_usec() if not timings.is_empty() else 0
	var batch: ArrivalBatch=null
	var later:=day>1 and SimBatch.world and window.memoized and OS.get_environment("NR_FACEIT_LATER_INTENT")!="0"
	var eligible:=later or (day==1 and contracts.is_empty() and inputs.no_worker_jobs)
	if batch_intent and eligible and Activity.native_ranked_enabled and dispatch!=null and (staged or (tree==null and bool(c.get("_world_generation_active",false)))) and not profile_enabled and not _probe_booked_before_intent and dispatch.prepare(c):
		batch=ArrivalBatch.new()
		if not later: batch.packet=PackedFloat64Array([day,minute])
	var deadline: int = Time.get_ticks_usec()+4000 if dispatch==null else dispatch.frame.scan_deadline()
	var population: Array=c.get("faceit_players",[])
	var cursor:=0
	var selection:=PackedFloat64Array()
	var index:=1
	var scan:=SimBatch.enabled and not profile_enabled and population.size()>=32
	while cursor<population.size():
		if tree != null and Time.get_ticks_usec()>=deadline:
			# The unconsumed suffix may have changed during the frame.
			selection.clear()
			if batch!=null: _flush_batch(batch,c,s,seen,window,inputs,checked)
			if checked!=null: checked.clear()
			if not timings.is_empty(): timings["queue_verified"]=int(timings.get("queue_verified",0))+inputs.resolved
			inputs=null
			await tree.process_frame
			deadline=Time.get_ticks_usec()+4000 if dispatch==null else dispatch.frame.scan_deadline()
			inputs=_scan_inputs(c,day,minute,true)
			if batch!=null and ((not later and not inputs.no_worker_jobs) or not dispatch.prepare(c)): batch=null
		if scan and selection.is_empty():
			var request: Array=[SimBatch.QUEUE,cursor,mini(cursor+128,population.size()),day,minute,busy,preparing,entries,cooldown,contracts]
			var sleep_check:=SimBatch.world and SimBatch.updates and inputs.sleep_guard is Dictionary
			if sleep_check: request.append(inputs.sleep_guard)
			var fused_later:=later and SimBatch.clock_batches and SimBatch.updates and inputs.worker_ids is Dictionary
			if batch!=null and (not later or fused_later) and not inputs.guards.is_empty():
				request[0]=SimBatch.VOLUNTEERS if later else SimBatch.ARRIVALS
				if not sleep_check: request.append(null)
				request.append(Activity.Athlete.DATA)
				if later:
					request.append(window.time_factor)
					request.append(Activity.LifeTime.map_minutes(25))
					request.append(inputs.guards+[Activity.tiers])
				# This only changes how the voluntary roll is computed. A
				# winning club member must still pass every fixture check.
				var protect_workers:=later and (not inputs.no_worker_jobs or not contracts.is_empty())
				if protect_workers or not Activity.tiers.is_empty(): request.append(Activity.tiers)
				# Older native payloads reject this shape and replay in script.
				if protect_workers: request.append(inputs.worker_ids)
				selection=SimBatch.run(population,request)
				if selection.is_empty():
					request.resize(11 if sleep_check else 10)
					request[0]=SimBatch.QUEUE
					inputs.guards.clear()
			if request[0]==SimBatch.QUEUE: selection=SimBatch.run(population,request)
			index=1
			if selection.is_empty(): scan=false
		var fresh:=false
		var rolls:=-1
		if scan:
			if index>=selection.size():
				cursor=int(selection[0])
				selection.clear()
				continue
			var code:=int(selection[index])
			rolls=int(selection[index+1])
			index+=2
			fresh=code<0
			cursor=-1-code if fresh else code
		var person: Dictionary=population[cursor]
		cursor+=1
		var id := str(person.get("id",""))
		if not scan and (id.is_empty() or busy.has(id) or preparing.has(id)): continue
		if profile_enabled:
			profile["population_checks"] = int(profile.get("population_checks",0))+1
		var existing := not fresh and entries.has(id)
		# Only surviving/new queue entries can need the final stale-ID check.
		if existing: seen[id]=true
		var tracked:=not fresh and contracts.has(id)
		var known:=not fresh and (existing or cooldown.has(id))
		# Fresh sleepers and people without FACEIT accounts cannot join.
		# Preserve existing entries, tracked/diagnostic reason priorities.
		if not fresh and not known and not tracked and not profile_enabled and (bool(person.get("faceit_no_account",false)) or Activity.sleep_blocks_arrival(c,person,day,minute,inputs.sleep_guard)): continue
		# A fresh native candidate already passed the account gate. A
		# missing or nonempty ban ledger still requires owner resolution.
		var verified:=fresh and SimBatch.world and SimBatch.updates
		var banned := false if verified and inputs.bans is Dictionary and inputs.bans.is_empty() else _scan_banned(c,id,day,inputs)
		if known:
			var availability: String=""
			if banned:
				if existing: _leave_owner(s,id,now)
				if tracked: observations[id]="BANNED"
			else:
				if tracked:
					availability=Activity.ranked_status(c,person,day,minute,inputs.fixtures)
				else:
					# Only known owners carry native online/offline markers.
					var answer:=1.0 if rolls==-3 else (0.0 if rolls==-4 else -1.0)
					availability="ONLINE" if _online(c,person,day,minute,inputs,answer) else "BLOCKED"
				if availability!="ONLINE":
					if existing: _leave_owner(s,id,now)
					if tracked: observations[id]=availability
				else:
					if profile_enabled:
						profile["availability_checks"] = int(profile.get("availability_checks",0))+1
					if tracked: observations[id]="QUEUE_WAIT" if existing else "COOLDOWN"
					elif existing and checked!=null and reuse_arrivals: checked[id]=person
			continue
		if banned or (not verified and bool(person.get("faceit_no_account",false))):
			if tracked: observations[id]="BANNED" if banned else "NO_ACCOUNT"
			continue
		# Paid workers must keep their separate work decision and observations.
		# Publish preceding volunteers first to preserve insertion order.
		var may_work: bool=not inputs.no_worker_jobs and (inputs.worker_ids==null or inputs.worker_ids.has(id))
		if batch!=null and later and (tracked or (may_work and DarknetWork.wants_work(c,id,day,minute))):
			_flush_batch(batch,c,s,seen,window,inputs,checked)
		elif batch!=null:
			var before:=batch.packet.size()
			if rolls==-2 or Activity._wants_ranked_in_window(person,window,id,batch.packet,rolls):
				batch.people.append(person)
				if later and rolls==-2: batch.accepted_native+=1
				if later and batch.packet.size()>before:
					batch.slots.append(batch.later_rows.size())
					batch.later_rows.append(person)
				else:
					batch.slots.append((before-2)>>2 if batch.packet.size()>before else -1)
				if batch.people.size()>=64: _flush_batch(batch,c,s,seen,window,inputs,checked)
			continue
		var commitment_clear:=false
		if inputs.probe_booked and not tracked and not profile_enabled:
			# Real commitments take precedence over voluntary ranked intent.
			# This query cannot initialize a team plan in this slice. A
			# nonstandard "ONLINE" reservation still uses the original path.
			var booked:=Activity.commitment(c,person,day,minute,false,false,inputs.fixtures)
			if not booked.is_empty() and booked!="ONLINE": continue
			commitment_clear=booked.is_empty()
		if profile_enabled:
			profile["intent_checks"] = int(profile.get("intent_checks",0))+1
		if not Activity._wants_ranked_in_window(person,window,id,null,rolls) and (not may_work or not DarknetWork.wants_work(c,id,day,minute)):
			if tracked: observations[id]="NO_INTENT"
			continue
		if profile_enabled:
			profile["availability_checks"] = int(profile.get("availability_checks",0))+1
		var status:=Activity.ranked_status(c,person,day,minute,inputs.fixtures) if tracked else ("ONLINE" if _can_play(c,person,day,minute,inputs,commitment_clear) else "BLOCKED")
		if status!="ONLINE":
			if tracked: observations[id]=status
			continue
		if tracked: observations[id]="QUEUE_JOIN"
		_join(s,seen,id,tick,now)
		if checked!=null and reuse_arrivals and not tracked: checked[id]=person
	if batch!=null:
		_flush_batch(batch,c,s,seen,window,inputs,checked)
		if not timings.is_empty():
			timings["queue_later_native"]=int(timings.get("queue_later_native",0))+batch.accepted_native
			timings["queue_batches"]=int(timings.get("queue_batches",0))+batch.calls
			timings["queue_batched_rows"]=int(timings.get("queue_batched_rows",0))+batch.rows
	if not timings.is_empty():
		timings["queue_verified"]=int(timings.get("queue_verified",0))+inputs.resolved
		timings["queue_scan_us"]=int(timings.get("queue_scan_us",0))+Time.get_ticks_usec()-scan_started
	for id in entries.keys():
		if not seen.has(id) and not id in pending: entries.erase(id)
	if tree != null:
		var latest := state(c)
		if latest != original:
			if checked!=null: checked.clear()
			# Another cooperative refresh may already have published this or
			# a newer tick. Never rewind it using the older busy-ID snapshot.
			if int(latest["tick"])>=tick and int(latest["tick"])!=int(original.get("tick",-1)): return
			# A user action may have changed reservations while yielding.
			refresh(c,day,minute,busy_ids,excluded,null,profile,null,live_owners)
			return
		else:
			latest.assign(s)
	# Joint intentions enter the same registry, with the ordinary search
	# deadline. Run only after the cooperative snapshot is committed.
	var committed := state(c)
	_admit_ready_parties(c,committed,busy,day,minute)
	LFG.refresh(c,committed["entries"],day,minute,tick,dispatch)
	# Only publish observations for the queue refresh that actually committed.
	for id in observations:
		DarknetWork.observe(contracts[id],str(id),tick,str(observations[id]))

# Each invitation is resolved once. The nonce is stored, so reopening a UI
# cannot reroll the same offer. Human-party members already agreed to queue.
static func invite(c: Dictionary, lobby: Dictionary, day: int, minute: int, require_queue: bool = true, entry_view: Variant = null) -> Array:
	if require_queue:
		var invalid:=LFG.invalid_members(c,lobby,stamp(day,minute))
		if not invalid.is_empty(): return invalid
	var s := state(c)
	var now := stamp(day,minute)
	var entries: Dictionary = entry_view if entry_view is Dictionary else s["entries"]
	var party: Array = lobby.get("party_ids",[])
	var rejected: Array = []
	s["serial"] = int(s["serial"])+1
	s["offers"] = int(s["offers"])+1
	for person in lobby.get("ours",[])+lobby.get("theirs",[]):
		var id := str(person.get("id",""))
		if id=="you" or id in party: continue
		var owner := Accounts.owner_id(id)
		var row: Dictionary = entries.get(owner,_EMPTY_ENTRY)
		if require_queue and (row.is_empty() or now>=int(row.get("until",0))):
			rejected.append(id)
			continue
		# Rare declined invitations, slightly more likely near the end of patience.
		var age := maxi(0,now-int(row.get("since",now)))
		var fatigue := float(person.get("condition",{}).get("fatigue",0.0))
		var chance := 5+mini(12,floori(float(age)/5.0))+mini(5,maxi(0,floori((fatigue-40.0)/4.0)))
		if posmod(("%s/%d/%d/accept" % [owner,now,int(s["serial"])]).hash(),1000)<chance:
			rejected.append(id)
	for id in rejected:
		_leave_owner(s,Accounts.owner_id(str(id)),now,DECLINE_COOLDOWN)
	s["declined"] = int(s["declined"])+rejected.size()
	if not rejected.is_empty(): LFG.prune(c,s["entries"],now)
	return rejected

static func consume(c: Dictionary, lobby: Dictionary,at: int=-2147483648) -> void:
	LFG.claim(c,lobby,at)
	var s := state(c)
	for person in lobby.get("ours",[])+lobby.get("theirs",[]):
		var id := Accounts.owner_id(str(person.get("id","")))
		if s["entries"].has(id):
			s["entries"].erase(id)
			s["matched"] = int(s["matched"])+1
