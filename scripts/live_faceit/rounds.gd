extends RefCounted

const MatchIdentity = preload("res://scripts/identity_match_session.gd")
const CombatSnapshot = preload("res://scripts/match_input_snapshot.gd")
const RankedPolicy = preload("res://scripts/ranked_search_policy.gd")
const SimBatch=preload("res://scripts/simulation_batches.gd")
const LiveBand = preload("res://scripts/ranked_live_band.gd")
const CSMeta = preload("res://scripts/cs_meta.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const LFG = preload("res://scripts/underground_lfg.gd")
const DarknetDuo = preload("res://scripts/darknet_duo.gd")
const DarknetWork = preload("res://scripts/darknet_work_history.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")

const World = preload("res://scripts/faceit_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Simulator = preload("res://scripts/match_simulator.gd")
# Presentation and worker batches are bounded; the world is not.
const FEED_PAGE_SIZE := 8
const ROUND_BATCH_TARGET := 24
const DISPATCH_SLICE_US := 4000
const RECENT_LIMIT := 20
const SPAWN_INTERVAL := Queue.POLL_MINUTES
const ROUND_MINUTES := Simulator.ScoreRules.ROUND_MINUTES
const RoundBatch = preload("res://scripts/npc_match_batch.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const Cuda = preload("res://scripts/cuda_hybrid.gd")
const ROUND_GROUP_SIZE := 12
const MIN_PARALLEL_ROOMS := 8
const GENERATION_PARALLEL_ROOMS := 2
const COOPERATIVE_PARALLEL_ROOMS := 2
var parallel_rounds := true
# The new-world Thread owns its career and can join independent pool tasks.
# Never enable this for an arbitrary pool worker (nested waits may deadlock).
var dedicated_coordinator := false
var round_worker_limit := 0
# Diagnostic A/B switch; affects dispatch only, not the clock or a match.
var coalesce_cpu_rounds := OS.get_environment("NR_LIVE_CPU_SHARDS")!="0"
var transfer_owned_offers := OS.get_environment("NR_LIVE_OWNED_OFFERS")!="0"
var wide_cpu_shards := OS.get_environment("NR_LIVE_WIDE_SHARDS")!="0"
var balance_cpu_jobs := OS.get_environment("NR_LIVE_BALANCE_JOBS")!="0"
var index_ordinary_anchors := OS.get_environment("NR_LIVE_ELO_BAND_INDEX")!="0"
var early_boot := OS.get_environment("NR_LIVE_EARLY_BOOT")!="0"
var fuse_zero_round_boot := OS.get_environment("NR_LIVE_FUSE_BOOT")!="0"
var _cpu_shard_groups := 0
var _cpu_shard_rounds := 0
var _cpu_shard_slots := 0
var _fused_boot_rounds := 0

var simulators: Dictionary = {}
# Detached, last-settled views used by UI while a private engine is in flight.
var _round_views: Dictionary = {}
# Ephemeral scheduling hints. Never part of the room, save or RNG.
var _round_cost_us: Dictionary={}

static func _heavy_first(rooms: Array,costs: Dictionary) -> Array:
	var order:=range(rooms.size())
	var weights:=PackedInt64Array()
	for room in rooms: weights.append(int(costs.get(room.id,0)))
	order.sort_custom(func(a: int,b: int):
		return a<b if weights[a]==weights[b] else weights[a]>weights[b])
	return order
var _restoring_ids: Dictionary = {}
# Runtime only: one speculative, already-reserved LIVE round per calendar segment.
var _early_round: Dictionary = {}
# Bound the cheap view path; a malformed or unusually long ledger still
# takes the conservative detached snapshot used before.
const VIEW_CACHE_ROUNDS := 64

# Only independent, already initialized engines enter the worker pool. No
# scene, career, shared queue or persisted room is touched by these tasks.
# Join synchronously before publishing/settling, so UI cannot read live engines
# while they are being mutated. Settlement always keeps original room order.
# Small whole ticks retain the proven serial threshold. For larger ticks,
# distribute rooms evenly over batches, avoiding an undersized serial tail.
# Scale each batch with the CPU budget; the plan always covers every room.
# Duplicate IDs may alias a Simulator, so they remain serial.
static func _round_group_plan(games: Array,workers: int,min_rooms: int=MIN_PARALLEL_ROOMS,generation: bool=false) -> Array[int]:
	var count:=games.size()
	var groups: Array[int]=[]
	if count==0: return groups
	var seen: Dictionary={}
	var serial:=workers<=1 or count<min_rooms
	if not serial:
		for game in games:
			var id:=str(game["id"])
			if seen.has(id):
				serial=true
				break
			seen[id]=true
	if serial:
		groups.resize(count)
		groups.fill(1)
		return groups
	# The private coordinator needs no UI-sized room batches. All already
	# reserved unique rooms can calculate together; never spawn extra rooms.
	if generation:
		groups.append(count)
		return groups
	var target:=clampi(maxi(ROUND_GROUP_SIZE,workers*2),ROUND_GROUP_SIZE,maxi(ROUND_BATCH_TARGET,workers))
	var batches:=mini(ceili(float(count)/float(target)),maxi(1,floori(float(count)/float(min_rooms))))
	var base:=floori(float(count)/float(batches))
	var extra:=count%batches
	for i in range(batches): groups.append(base+int(i<extra))
	return groups

# Compatibility for diagnostics that only ask about the first group.
static func _round_group_size(games: Array,workers: int) -> int:
	var plan:=_round_group_plan(games,workers)
	return 1 if plan.is_empty() else plan[0]

func _play_round_group(engines: Array, workers: int) -> void:
	var minimum := GENERATION_PARALLEL_ROOMS if dedicated_coordinator and Scheduler.generation_coordinator() else MIN_PARALLEL_ROOMS
	if workers>1 and engines.size()>=minimum and (dedicated_coordinator or OS.get_thread_caller_id()==OS.get_main_thread_id()):
		# Only private generation may wait for active GPU candidates here.
		# Synchronous UI callers remain CPU/shadow only.
		var scope := 2 if dedicated_coordinator and Scheduler.generation_coordinator() else 1
		var play := func(i: int):
			var sim: Simulator = engines[i]
			sim.cuda_batch_scope=scope
			if not sim.finished: sim.play_round()
			sim.cuda_batch_scope=0
		Scheduler.run_sync(play,engines.size(),workers,Scheduler.world_priority(),"LIVE independent rounds")
	else:
		for sim in engines:
			if not sim.finished: sim.play_round()


# The coordinator publishes scalar scores before submitting a room. Its
# worker seals the full view before touching the engine. A detail request
# that beats the worker can seal it first under the same per-room lock.
# No lock spans play_round(), a scheduler call, a yield or another room.
class RoundView:
	var summary: Dictionary
	var starts_ct: bool
	var _lock := Mutex.new()
	var _copy: Callable
	var _sealed: Dictionary
	var elapsed_us:=0

	func seal() -> Dictionary:
		_lock.lock()
		if _copy.is_valid():
			_sealed=_copy.call()
			_copy=Callable()
		var snapshot := _sealed
		_lock.unlock()
		return snapshot

static func _capture_view(sim: Simulator) -> RoundView:
	var view := RoundView.new()
	view.starts_ct=sim.starts_ct
	view.summary=_score_summary(sim.result,sim.starts_ct)
	view._copy=_snapshot_result.bind(sim.result)
	return view

func _stage_view(id: String,sim: Simulator) -> RoundView:
	var view:=_capture_view(sim)
	_round_views[id]=view
	return view

# Headless and graphical CPU both benefit from not feeding a queued
# one-room suffix back through another rendered-frame poll. Only a group
# already reserved for this exact boundary can share worker *slots*. Require
# separate engine objects, unique room IDs and disjoint physical owners;
# any ambiguous, human, legacy or CUDA job gets the ordinary scheduler path.
static func _verified_rosters(rooms: Array, boards: Array, owners_checked: bool) -> bool:
	if not SimBatch.enabled or not SimBatch.world or not SimBatch.clock_batches: return false
	var proof:=SimBatch.run(rooms,[SimBatch.ROOM_ROSTERS,boards,int(owners_checked)])
	return proof.size()==1 and proof[0]==1.0

static func _cpu_shard_count(rooms: Array,engines: Array,workers: int,owners_checked: bool=false) -> int:
	var count:=engines.size()
	if workers<2 or count<=workers or count>workers*6 or rooms.size()!=count:
		return count
	var engine_ids: Dictionary={}
	var boards: Array=[]
	for sim: Simulator in engines:
		if sim==null or engine_ids.has(sim.get_instance_id()):
			return count
		if sim.round_balance_model<Simulator.MatchPerformanceModel.LOW_VARIANCE_VERSION:
			return count
		engine_ids[sim.get_instance_id()]=true
		boards.append(sim.result.get("scoreboard"))
	if _verified_rosters(rooms,boards,owners_checked): return workers
	var room_ids: Dictionary={}
	var owners: Dictionary={}
	for index in range(count):
		var room: Dictionary=rooms[index]
		var id:=str(room.get("id",""))
		if id.is_empty() or room_ids.has(id): return count
		room_ids[id]=true
		var lobby: Variant=room.get("lobby")
		var board: Variant=boards[index]
		if not lobby is Dictionary or not board is Array or board.size()!=10:
			return count
		for side in range(2):
			var team: Variant=lobby.get("ours" if side==0 else "theirs")
			if not team is Array or team.size()!=5: return count
			for member in range(5):
				var player: Variant=team[member]
				if not player is Dictionary or not player.get("id") is String: return count
				var account: String=player["id"]
				var row: Variant=board[side*5+member]
				if not row is Dictionary or row.get("id")!=account: return count
				if not owners_checked:
					var owner:=Accounts.owner_id(account)
					if owner.is_empty() or owner=="you" or owners.has(owner): return count
					owners[owner]=true
	return workers

static func _cpu_shard_span(index: int,rounds: int,slots: int) -> Vector2i:
	@warning_ignore("integer_division")
	var base: int=rounds/slots
	var spare:=rounds%slots
	return Vector2i(index*base+mini(index,spare),base+int(index<spare))

# Only the slot cursor is shared. Never hold the mutex during a round.
# A long overtime or a first boot must not delay the rest of a fixed shard.
class JobCursor:
	var lock:=Mutex.new()
	var next:=0

	func take() -> int:
		lock.lock()
		var value:=next
		next+=1
		lock.unlock()
		return value

static func _play_ticket(ticket: Dictionary) -> void:
	var sim:=_start_engine(ticket,true)
	if not sim.owned_live_context or sim.finished: return
	var view:=_capture_view(sim)
	view.seal()
	sim.cuda_batch_scope=2
	sim.play_round()
	sim.cuda_batch_scope=0
	ticket["completed"]=sim
	ticket["view"]=view

func _round_jobs(rooms: Array,engines: Array,workers: int,play: Callable,owners_checked: bool=false) -> Dictionary:
	var count:=engines.size()
	var slots:=count
	# GPU admission uses per-round workers to make packets discoverable and
	# must not be changed by this CPU optimization.
	if coalesce_cpu_rounds and (wide_cpu_shards or count<=workers*3) and (Cuda.mode==0 or not Cuda.available(Cuda.FACEIT)):
		slots=_cpu_shard_count(rooms,engines,workers,owners_checked)
	if slots==count: return {"count":count,"play":play}
	_cpu_shard_groups+=1
	_cpu_shard_rounds+=count
	_cpu_shard_slots+=slots
	# A boot on a slot can outlast several ordinary rounds. Keep the
	# same independent-room validation for small and large groups.
	if balance_cpu_jobs:
		var cursor:=JobCursor.new()
		var balanced:=func(_slot: int):
			var index:=cursor.take()
			while index<count:
				play.call(index)
				index=cursor.take()
		return {"count":slots,"play":balanced}
	var shard:=func(index: int):
		var span:=_cpu_shard_span(index,count,slots)
		for room_index in range(span.x,span.x+span.y): play.call(room_index)
	return {"count":slots,"play":shard}

func cpu_round_dispatch_counts() -> Dictionary:
	return {"groups":_cpu_shard_groups,"round_calls":_cpu_shard_rounds,"worker_slots":_cpu_shard_slots}

# Dropping a view after the join cannot publish a round early. The
# getters always duplicate before returning; the private seal never escapes.
func _release_view(id: String) -> void:
	_round_views.erase(id)

# Only LIVE's private Simulator-owned result is eligible here. play_round()
# appends a new row and never rewrites an earlier one or the frozen lobby.
# Detach the ledger ARRAY (the worker appends to it), but borrow the sealed
# rows and lobby for reading only. Mutable result fields (board, chat,
# incidents and any future auxiliary containers) are deeply detached.
# A caller asking for the detailed view still receives a full deep copy.
static func _snapshot_result(result: Dictionary) -> Dictionary:
	var source: Variant=result.get("rounds")
	if not source is Array or source.size()>VIEW_CACHE_ROUNDS:
		return result.duplicate(true)
	var rounds: Array=source
	var frozen: Variant=result.get("lobby")
	var snapshot:=result.duplicate()
	# Match the previous in-flight field order.
	snapshot.erase("rounds")
	if frozen is Dictionary: snapshot["lobby"]=null
	snapshot=snapshot.duplicate(true)
	if frozen is Dictionary: snapshot["lobby"]=frozen
	snapshot["rounds"]=rounds.duplicate()
	return snapshot

func _forget_engine(id: String) -> void:
	_round_cost_us.erase(id)
	simulators.erase(id)

func _release_joined_group(games: Array,offset: int,last: int,played: Dictionary,retain_views: bool=false) -> bool:
	# Validation rejected duplicate IDs and checked engine identity after join.
	# Mixed and cold groups still need the regular restore/dispatch path.
	if played.size()<last-offset: return false
	for i in range(offset,last):
		var id:=str(games[i]["id"])
		if not played.has(id) or not simulators.has(id): return false
	if not retain_views:
		for i in range(offset,last): _release_view(str(games[i]["id"]))
	return true

# These copies are UI-only; worker RNG, equipment and round state remain
# inside the original engine. UI cannot accidentally mutate worker results.
func _play_round_group_cooperative(games: Array,offset: int,engines: Array,workers: int,tree: SceneTree,already_played: Dictionary={}) -> void:
	var pending: Array=[]
	var pending_rooms: Array=[]
	var views: Array[RoundView]=[]
	for i in range(engines.size()):
		var sim: Simulator=engines[i]
		var room: Dictionary=games[offset+i]
		var id:=str(room["id"])
		if already_played.has(id): continue
		views.append(_stage_view(id,sim))
		pending.append(sim)
		pending_rooms.append(room)
	var play:=func(i: int):
		views[i].seal()
		var sim: Simulator=pending[i]
		sim.cuda_batch_scope=2
		if not sim.finished: sim.play_round()
		sim.cuda_batch_scope=0
	if not pending.is_empty():
		var jobs:=_round_jobs(pending_rooms,pending,workers,play)
		await Scheduler.run_cooperative(jobs["play"],jobs["count"],workers,tree,Scheduler.WORLD,"LIVE independent rounds")
	# Preserve any detached views for early rooms in later groups.
	for i in range(engines.size()): _release_view(str(games[offset+i]["id"]))

# One timing cell per submitted slot. Workers never write the profile
# dictionary or share a mutable clock. Read only after the scheduler joins.
class SlotClock:
	var finished_us:=0

var _trace_slots:=OS.get_environment("NR_PROFILE_MAX")=="1"

const _STATE_TEMPLATE := {"active": [], "recent": [], "serial": 0, "carry": 0, "last_spawn": -1, "daily_completed": {}, "completed_maps": 0, "completed_rounds": 0, "following": [], "follow_news": []}

# This is an instance-local validation, not a persisted trust flag. A career
# reload, array replacement or population count change revalidates the full
# extended roster. Normal generation replacements preserve their slot.
var _validated_extended_roster: Array=[]
var _validated_extended_size := -1

# Shared constructor for ordinary viewing and private replay jobs. It owns
# its engine and never writes to the live cache or persisted room.
static func _career_input_snapshot(career: Dictionary, fallback_day: int) -> Dictionary:
	var snapshot := {
		"player_name": str(career.get("player_name", "ROOKIE")),
		"elo": int(career.get("elo", 650)),
		"skill": float(career.get("skill", 34.0)),
		"day": int(career.get("day", fallback_day)),
		"matches": int(career.get("matches", 0)),
		"preferred_role": str(career.get("preferred_role", "ENTRY"))
	}
	for key in ["calendar", "development", "condition", "role_skills", "role_matches", "dynamic_career", "ranked_psychology"]:
		var value: Variant = career.get(key, {})
		if not value is Dictionary:
			snapshot[key]={}
		elif key=="calendar":
			# The match engine reads the calendar minute, not the career diary.
			var calendar_input: Dictionary=value.duplicate()
			calendar_input.erase("history")
			calendar_input.erase("activity_starts")
			snapshot[key]=calendar_input.duplicate(true)
		else:
			# Same projection already used by start_match(). Do not duplicate
			# years of development and condition diaries into every LIVE room.
			snapshot[key]=CombatSnapshot.field(key,value)
	return snapshot

# Snapshot only the immutable handoff payload before any yield. The engine
# takes ownership of these two detached inputs; the coordinator keeps only
# the identities and 'supplied history' bits used by finish_lobby_history.
# Do not deep copy the entire room and then each constructor input again.
static func _restore_ticket(game: Dictionary) -> Dictionary:
	var source: Dictionary=game["lobby"]
	var history: Dictionary={}
	for side: String in ["ours","theirs"]:
		var team: Array=[]
		for person: Dictionary in source.get(side,[]):
			var prior: Variant=person.get("development")
			var member: Dictionary={"id":person.get("id")}
			if prior is Dictionary and prior.has("history_v1"):
				member["development"]={"history_v1":true}
			team.append(member)
		history[side]=team
	var career_input: Variant=game.get("career_input",{})
	return {"id":game["id"],"seed":game["seed"],"rounds":game["rounds"],
		"lobby":source.duplicate(true),"career_input":career_input.duplicate(true) if career_input is Dictionary else {},
		"history_source":history}

static func _has_owned_live_context(lobby: Dictionary) -> bool:
	var model:=int(lobby["round_balance_model"])
	if model<Simulator.MatchPerformanceModel.LOW_VARIANCE_VERSION or model>Simulator.ROUND_BALANCE_VERSION: return false
	var ids: Dictionary={}
	for side in ["ours","theirs"]:
		var team: Variant=lobby.get(side)
		if not team is Array or team.size()!=5: return false
		for p in team:
			if not p is Dictionary or not p.get("id") is String or p["id"] in ["","you"]: return false
			if ids.has(p["id"]): return false
			ids[p["id"]]=true
	return true

static func _start_engine(game: Dictionary, owns_inputs: bool=false) -> Simulator:
	var match_engine := Simulator.new()
	var frozen: Dictionary = game["lobby"]
	# Missing versions belong to rooms saved before those rule changes.
	# Never mutate the persisted lobby during deterministic replay.
	if not frozen.has("round_balance_model") or not frozen.has("overtime_rules_version") or not frozen.has("rating_model_version"):
		if not owns_inputs: frozen=frozen.duplicate()
		if not frozen.has("rating_model_version"):
			frozen["rating_model_version"] = Simulator.RatingV2.LEGACY
		if not frozen.has("round_balance_model"):
			frozen["round_balance_model"] = 1
		if not frozen.has("overtime_rules_version"):
			frozen["overtime_rules_version"] = Simulator.ScoreRules.LEGACY
	# Only the modern autonomous LIVE engine borrows factors between rounds.
	# Legacy replays and interactive/general-purpose engines remain unchanged.
	match_engine.owned_live_context=_has_owned_live_context(frozen)
	match_engine.fast_live_incident_ranks=match_engine.owned_live_context and OS.get_environment("NR_LIVE_INCIDENT_RANKS")!="0"
	match_engine.reuse_owned_live_factors=match_engine.owned_live_context and OS.get_environment("NR_LIVE_CPU_FACTORS")!="0"
	match_engine.compact_owned_live_start=match_engine.owned_live_context and OS.get_environment("NR_LIVE_NPC_START")!="0"
	match_engine.compact_live_role_search=match_engine.owned_live_context and OS.get_environment("NR_LIVE_ROLE_SEARCH")!="0"
	match_engine.flat_live_rating=match_engine.owned_live_context and OS.get_environment("NR_LIVE_FLAT_RATING")!="0"
	var career_input: Dictionary = {}
	var saved_career_input: Variant = game.get("career_input", {})
	if saved_career_input is Dictionary:
		career_input = saved_career_input if owns_inputs else saved_career_input.duplicate(true)
	if owns_inputs:
		match_engine.start_owned_match(career_input,str(frozen["map"]),int(game["seed"]),frozen)
	else:
		match_engine.start_match(career_input,str(frozen["map"]),int(game["seed"]),frozen)
	return match_engine

static func _restore_engine(game: Dictionary,started: Simulator=null,owns_inputs: bool=false) -> Simulator:
	var match_engine := started if started!=null else _start_engine(game,owns_inputs)
	for i in range(int(game["rounds"])):
		if match_engine.finished:
			break
		match_engine.play_round()
	return match_engine

# Models 1..5 use pow() for the initial variation draw. On Windows its
# last bit can differ on pool threads. Start these legacy engines on the
# same thread as a serial restore, then replay every round in the pool.
static func _legacy_start(room: Dictionary,owns_inputs: bool=false) -> Simulator:
	if int(room["lobby"].get("round_balance_model",1))>=Simulator.MatchPerformanceModel.LOW_VARIANCE_VERSION:
		return null
	return _start_engine(room,owns_inputs)

func engine(game: Dictionary) -> Simulator:
	var id:=str(game["id"])
	if not simulators.has(id):
		simulators[id]=_restore_engine(game)
	return simulators[id]

# Restore only missing engines. Tasks use immutable room inputs while the
# coordinator is synchronously joined, then publish in original room order.
# Never schedule a duplicate room ID or enter the pool from a pool worker.
func _prepare_round_group(games: Array,offset: int,last: int,workers: int) -> Array:
	var missing: Array=[]
	var seen: Dictionary={}
	for i in range(offset,last):
		var game: Dictionary=games[i]
		var id:=str(game["id"])
		if seen.has(id): return []
		seen[id]=true
		if not simulators.has(id): missing.append(game)
	if workers>1 and missing.size()>=2 and (dedicated_coordinator or OS.get_thread_caller_id()==OS.get_main_thread_id()):
		Simulator.RoleSystem.warm_cache()
		var starts: Array[Simulator]=[]
		for room in missing: starts.append(_legacy_start(room))
		var restored: Array=[]
		restored.resize(missing.size())
		var lock:=Mutex.new()
		var replay:=func(i: int):
			var sim:=_restore_engine(missing[i],starts[i])
			lock.lock()
			restored[i]=sim
			lock.unlock()
		Scheduler.run_sync(replay,missing.size(),workers,Scheduler.world_priority(),"Restore independent LIVE matches")
		for i in range(missing.size()):
			if restored[i] is Simulator:
				var id:=str(missing[i]["id"])
				CombatSnapshot.finish_lobby_history(missing[i]["lobby"],restored[i].result["lobby"])
				simulators[id]=restored[i]
	var engines: Array=[]
	for i in range(offset,last): engines.append(engine(games[i]))
	return engines


# UI reads a detached result; never allow a widget to retain a mutable
# engine dictionary across process_frame while worker computation is active.
# Score-only reads never duplicate the round ledger, combat events or
# scoreboard. The same published state is used by cards and full detail.
# Only scalar values escape; callers cannot mutate the engine.
static func _score_summary(result: Dictionary,starts_ct: bool) -> Dictionary:
	if not result.has("our_score") or not result.has("enemy_score"): return {}
	var rounds: Array=result.get("rounds",[])
	var side: String=""
	if not rounds.is_empty(): side=str(rounds.back().get("side",""))
	return {"our_score":int(result["our_score"]),"enemy_score":int(result["enemy_score"]),"round_count":rounds.size(),"last_side":side,"starts_ct":starts_ct,"overtime_rules_version":Simulator.ScoreRules.version_of(result)}

func cached_score_summary(game: Dictionary) -> Dictionary:
	var id:=str(game["id"])
	if _round_views.has(id):
		var view: RoundView=_round_views[id]
		return view.summary.duplicate()
	if _restoring_ids.has(id) or not simulators.has(id): return {}
	var sim: Simulator=simulators[id]
	if not sim.settled_summary.is_empty(): return sim.settled_summary.duplicate()
	return _score_summary(sim.result,sim.starts_ct)

func score_summary(game: Dictionary) -> Dictionary:
	var id:=str(game["id"])
	if _round_views.has(id) or _restoring_ids.has(id) or simulators.has(id): return cached_score_summary(game)
	var sim:=engine(game)
	return _score_summary(sim.result,sim.starts_ct)

func cached_match_result(game: Dictionary) -> Dictionary:
	var id:=str(game["id"])
	if _round_views.has(id): return _round_views[id].seal().duplicate(true)
	if _restoring_ids.has(id) or not simulators.has(id): return {}
	var sim: Simulator=simulators[id]
	return sim.detached_result()

func match_result(game: Dictionary) -> Dictionary:
	var id:=str(game["id"])
	if _round_views.has(id): return _round_views[id].seal().duplicate(true)
	if _restoring_ids.has(id): return {}
	return engine(game).detached_result()

func match_starts_ct(game: Dictionary) -> bool:
	var id:=str(game["id"])
	if _round_views.has(id): return bool(_round_views[id]["starts_ct"])
	if _restoring_ids.has(id): return false
	return engine(game).starts_ct
