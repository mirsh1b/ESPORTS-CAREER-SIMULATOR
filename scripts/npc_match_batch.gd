extends RefCounted
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const CudaWaves = preload("res://scripts/cuda_match_wave.gd")
const CombatInputSnapshot = preload("res://scripts/match_input_snapshot.gd")
const MatchIdentity = preload("res://scripts/identity_match_session.gd")

const Snapshot = preload("res://scripts/news_event_snapshot.gd")
const ScoreRules = preload("res://scripts/match_score_rules.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const Roles = preload("res://scripts/role_system.gd")
const RankedGrief=preload("res://scripts/ranked_grief.gd")
const AntiCheat=preload("res://scripts/faceit_anticheat.gd")
## Zero means automatic. A positive limit is useful for diagnostics and restricted hosts.
var worker_limit: int = 0
var collect_worker_metrics := false
var _active_workers := 0
var _peak_workers := 0
var _thread_ids := {}
var _jobs: Array = []
var _results: Array = []
var _retry_indices: Array[int] = []
var _job_count := 0
var _worker_count := 0
var _engine: Script
var _detailed := false
var _cuda_cooperative := false
var _lock := Mutex.new()

# Only copy combat inputs. The persistent career, history, social graph and
# save manager are never shared with workers.
static func _snapshot(p: Dictionary) -> Dictionary:
	var out := {}
	for key in ["id", "name", "elo", "skill", "development", "condition", "preferred_role", "role_skills", "role_matches", "role", "role_skill", "ct_position", "respect", "requested_role", "requested_ct", "account_buyer", "potential_account_buyer", "potential_smurf", "_ac_mode", "ranked_psychology", "matches"]:
		if p.has(key):
			var value = p[key]
			out[key] = CombatInputSnapshot.field(key,value)
	out["_ac_mode"]=AntiCheat.mode(p)
	out["_ac_model"]=AntiCheat.EFFECTS_VERSION
	out["dynamic_career"]={"motivation":p.get("dynamic_career",{}).get("motivation",70.0)}
	out["grief_protected"]=RankedGrief.protected_player(p)
	return out

static func _average(team: Array) -> float:
	var total := 0.0
	for p in team:
		total += float(p["elo"])
	return total / maxf(1.0, team.size())

static func job(ours: Array, theirs: Array, map_name: String, seed_value: int, career: Dictionary = {}) -> Dictionary:
	var a: Array = []
	var b: Array = []
	for p in ours:
		a.append(_snapshot(p))
	for p in theirs:
		b.append(_snapshot(p))
	var lobby := {"ours": a, "theirs": b, "our_avg": _average(a), "enemy_avg": _average(b),"auto_role_seed":seed_value}
	if not career.is_empty(): MatchIdentity.freeze(career,lobby,ours,theirs)
	return {"seed": seed_value, "map": map_name, "lobby":lobby}

# Every job runs the same engine as the interactive match room. Full round
# events exist during simulation; only completed scoreboards are retained in
# the daily batch, unless a caller explicitly requests the full ledger.
func _execute(index: int) -> void:
	if collect_worker_metrics:
		_lock.lock()
		_active_workers += 1
		_peak_workers = maxi(_peak_workers,_active_workers)
		_thread_ids[OS.get_thread_caller_id()] = true
		_lock.unlock()
	# job() already freezes combat inputs. start_match() takes the one owned
	# deep lobby snapshot before any mutation; do not copy it a second time.
	var item: Dictionary = _jobs[index]
	var sim = _engine.new()
	# Independent engines own each match; no shared career mutation.
	sim.cuda_batch_scope=2 if _cuda_cooperative else 1
	var result: Dictionary=sim.simulate_match({},str(item["map"]),int(item["seed"]),item["lobby"])
	_store_result(index,result)
	if collect_worker_metrics:
		_lock.lock()
		_active_workers -= 1
		_lock.unlock()

# Compact completed wave results immediately. Never retain all full ledgers
# for a multi-wave generation batch; only detailed callers request them.
func _store_result(index: int,result: Dictionary) -> void:
	var item: Dictionary=_jobs[index]
	if not _valid_result(result) or not _matches_job(result,item): return
	var output: Dictionary = result if _detailed else {"won": result["won"], "map": result["map"], "our_score": result["our_score"], "enemy_score": result["enemy_score"], "elo_delta": result["elo_delta"], "scoreboard": result["scoreboard"], "round_count": result["rounds"].size(), "engine_version": result["engine_version"], "seed": item["seed"], "mvp": result["mvp"], "chemistry_evidence":result.get("chemistry_evidence",[]), "anticheat_evidence":result.get("anticheat_evidence",{}), "lobby":{"chemistry":result.get("lobby",{}).get("chemistry",{})}}
	# Preserve the original party evidence, including explicit solo lobbies.
	# A compact result must not give its caller a writable path into the job.
	if not _detailed:
		for key in ["party_groups","party_groups_complete","party_ids"]:
			if not item["lobby"].has(key): continue
			var value: Variant=item["lobby"][key]
			output["lobby"][key]=value.duplicate(true) if value is Array or value is Dictionary else value
	# The compact worker result omits the teams but must retain match-time evidence.
	if not _detailed and item["lobby"].has(MatchIdentity.KEY):
		output["lobby"][MatchIdentity.KEY]=item["lobby"][MatchIdentity.KEY].duplicate(true)
	output["overtime_rules_version"] = int(result["overtime_rules_version"])
	output["round_balance_model"] = int(result["round_balance_model"])
	output["rating_model_version"] = int(result["rating_model_version"])
	if result.has("cs_meta_version"): output["cs_meta_version"]=int(result["cs_meta_version"])
	output["mvp_index"] = int(result["mvp_index"])
	if not _detailed: output["round_order"]=Snapshot.round_order(result)
	_lock.lock()
	_results[index] = output
	_lock.unlock()

# Run on the main thread. Tasks are independent; join before applying results
# to the world. The ordered result array makes scheduling irrelevant to seeds.
func _prepare(jobs: Array, detailed: bool) -> bool:
	_engine = load("res://scripts/match_simulator.gd") as Script
	if _engine == null or not _engine.can_instantiate():
		push_error("NPC simulation engine could not compile; batch aborted.")
		return false
	Roles.warm_cache()
	_jobs = jobs
	_job_count = jobs.size()
	_worker_count = Scheduler.worker_budget(OS.get_processor_count(),_job_count,int(ProjectSettings.get_setting("threading/worker_pool/max_threads",-1)),worker_limit,Scheduler.generation_coordinator())
	_retry_indices = []
	_detailed = detailed
	_cuda_cooperative = false
	_results = []
	_results.resize(jobs.size())
	_active_workers = 0
	_peak_workers = 0
	_thread_ids.clear()
	return true

# No fixed six-thread ceiling. The budget counts logical processors, leaves
# at least two (or one on a dual-core host) for rendering/coordinator/save work,
# and increases the reserve on workstation-class CPUs.
static func worker_budget(logical_cpus: int, jobs: int, pool_limit: int = -1, requested_limit: int = 0) -> int:
	return Scheduler.worker_budget(logical_cpus,jobs,pool_limit,requested_limit)

func _workers() -> int:
	return _worker_count

# Read after run()/run_cooperative() has joined all tasks.
func worker_metrics() -> Dictionary:
	return {"logical_cpus":OS.get_processor_count(),"budget":_workers(),"peak":_peak_workers,"threads":_thread_ids.size(),"jobs":_job_count}

func _index_missing() -> void:
	_retry_indices.clear()
	for i in range(_results.size()):
		if not _results[i] is Dictionary: _retry_indices.append(i)

func _retry_missing(index: int) -> void:
	_execute(_retry_indices[index])

# Drop only this runner's references; the caller owns the returned results
# and original jobs. Keep scalar diagnostics available after joining.
func _release_batch() -> void:
	_jobs = []
	_results = []
	_retry_indices = []
	_cuda_cooperative=false

func _collect(retry: bool = true) -> Array:
	# Same full engine and seed for a missing worker result.
	for i in range(_results.size()):
		if retry and not _results[i] is Dictionary:
			_execute(i)
	for i in range(_results.size()):
		if not _results[i] is Dictionary:
			push_error("NPC match failed after deterministic retry; batch aborted at job %d." % i)
			_release_batch()
			return []
		if _detailed:
			CombatInputSnapshot.finish_lobby_history(_jobs[i]["lobby"],_results[i]["lobby"])
	var completed := _results
	_release_batch()
	return completed

func run(jobs: Array, parallel: bool = true, detailed: bool = false) -> Array:
	if jobs.is_empty() or not _prepare(jobs,detailed):
		return []
	var used_wave:=false
	if parallel and not collect_worker_metrics and _job_count>=8 and Scheduler.generation_coordinator():
		used_wave=CudaWaves.run_sync(_jobs,_workers(),Callable(self,"_store_result"))
	if used_wave:
		_index_missing()
		Scheduler.run_sync(Callable(self,"_retry_missing"),_retry_indices.size(),_workers(),Scheduler.world_priority(),"CPU fallback NPC matches")
	elif parallel and _workers()>1 and jobs.size()>1:
		Scheduler.run_sync(Callable(self,"_execute"),_job_count,_workers(),Scheduler.world_priority(),"Full NPC match simulation")
	else:
		for i in range(jobs.size()):
			_execute(i)
	return _collect()

# Used by an already locked gameplay activity. The caller yields while workers
# calculate the exact same jobs; all settlement remains ordered on main thread.
func run_cooperative(jobs: Array, tree: SceneTree, detailed: bool = false) -> Array:
	if jobs.is_empty() or not _prepare(jobs,detailed):
		return []
	_cuda_cooperative=tree!=null and OS.get_thread_caller_id()==OS.get_main_thread_id()
	var used_wave:=false
	if _cuda_cooperative and not collect_worker_metrics and _job_count>=8:
		used_wave=await CudaWaves.run(_jobs,_workers(),tree,Callable(self,"_store_result"))
	# Even one worker is useful: a low-core CPU must not run a full
	# simulated match on the UI thread between two rendered frames.
	if used_wave:
		_index_missing()
		await Scheduler.run_cooperative(Callable(self,"_retry_missing"),_retry_indices.size(),_workers(),tree,Scheduler.WORLD,"CPU fallback NPC matches")
	else:
		await Scheduler.run_cooperative(Callable(self,"_execute"),_job_count,_workers(),tree,Scheduler.WORLD,"Full NPC match simulation")
	# All initial tasks have joined. Dispatch only missing jobs, with the
	# same original index/seed and the existing per-batch worker budget.
	_index_missing()
	if not _retry_indices.is_empty():
		await Scheduler.run_cooperative(Callable(self,"_retry_missing"),_retry_indices.size(),_workers(),tree,Scheduler.WORLD,"Retry NPC matches")
	return _collect(false)

# A compact result is published only after the actual engine completed a
# legal full map. Reject incomplete or mismatched worker/GPU results; the
# existing missing-index path retries the original job, never a fake score.
static func _valid_result(result: Dictionary) -> bool:
	for key in ["won","map","our_score","enemy_score","elo_delta","scoreboard","rounds","engine_version","mvp","mvp_index","overtime_rules_version","round_balance_model","rating_model_version"]:
		if not result.has(key): return false
	if not result["scoreboard"] is Array or result["scoreboard"].size()!=10 or not result["rounds"] is Array or result["rounds"].is_empty(): return false
	if not RatingV2.valid_count(result["our_score"],1000000.0) or not RatingV2.valid_count(result["enemy_score"],1000000.0): return false
	if not RatingV2.valid_count(result["overtime_rules_version"],float(ScoreRules.CURRENT)) or int(result["overtime_rules_version"])<ScoreRules.LEGACY: return false
	if not RatingV2.valid_count(result["mvp_index"],9.0) or not result["won"] is bool or not result["mvp"] is String or str(result["mvp"]).is_empty(): return false
	var delta: Variant=result["elo_delta"]
	if not (delta is int or delta is float) or not is_finite(float(delta)) or float(delta)!=floorf(float(delta)): return false
	var a:=int(result["our_score"])
	var b:=int(result["enemy_score"])
	var version:=int(result["overtime_rules_version"])
	if a+b!=result["rounds"].size() or not ScoreRules.finished(a,b,version) or result["won"]!=(a>b): return false
	var replay_a:=0
	var replay_b:=0
	for round_row in result["rounds"]:
		if not round_row is Dictionary or ScoreRules.finished(replay_a,replay_b,version): return false
		match round_row.get("winner"):
			"YOU": replay_a+=1
			"OPPONENT": replay_b+=1
			_: return false
		if round_row.get("our_score")!=replay_a or round_row.get("enemy_score")!=replay_b: return false
	if replay_a!=a or replay_b!=b: return false
	var ids: Dictionary={}
	var sides: Array[int]=[0,0]
	for row in result["scoreboard"]:
		if not row is Dictionary or not row.get("id") is String or str(row["id"]).is_empty() or ids.has(row["id"]): return false
		if not RatingV2.valid_count(row.get("team"),1.0) or not row.get("role") is String or not RatingV2.valid_number(row.get("rating")): return false
		for field in ["kills","deaths","assists","damage","headshots","kas","multi"]:
			if not RatingV2.valid_number(row.get(field)): return false
		ids[row["id"]]=true
		sides[int(row["team"])]+=1
	return sides==[5,5]

static func _matches_job(result: Dictionary,item: Dictionary) -> bool:
	if result.get("map")!=item.get("map"): return false
	var lobby: Dictionary=item.get("lobby",{})
	var expected: Dictionary={}
	for side in range(2):
		var team: Array=lobby.get("ours" if side==0 else "theirs",[])
		if team.size()!=5: return false
		for person in team:
			if not person is Dictionary or not person.get("id") is String or expected.has(person["id"]): return false
			expected[person["id"]]=side
	for row in result["scoreboard"]:
		if expected.get(row["id"],-1)!=int(row["team"]): return false
	return true
