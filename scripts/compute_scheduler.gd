extends RefCounted
## FTL computation coordinator. Only private, independent inputs may enter.
## Never submit live career dictionaries or scene nodes. Calendar reservations,
## dependent events and result publication belong to the calling coordinator.
const PLAYER := 0
const WORLD := 1
const BACKGROUND := 2
const GENERATION := 3

static var _mutex := Mutex.new()
static var _pending: Array[Dictionary] = []
static var _running: Array[Dictionary] = []
static var _coordinators: Dictionary = {}
static var _peak_workers := 0
static var _completed := 0
static var _generation_peak := 0
# Optional GUI dispatcher. The existing cooperative/synchronous polling
# remains the fallback; a stopped dispatcher never owns career state.
static var _dispatcher: Thread
static var _dispatcher_wake := Semaphore.new()
static var _dispatcher_stop := false

# Generation gets every logical CPU. Gameplay reserves exactly one logical
# slot on multi-threaded hosts, not a physical core or OS affinity mask.
# Explicit diagnostic and engine pool limits still apply.
static func worker_budget(logical_cpus: int,jobs: int,pool_limit: int=-1,requested_limit: int=0,generation: bool=false) -> int:
	if jobs<=0: return 0
	var cpus := maxi(1,logical_cpus)
	var reserve := 0 if generation else mini(1,cpus-1)
	var budget := maxi(1,cpus-reserve)
	if pool_limit>0: budget=mini(budget,pool_limit)
	if requested_limit>0: budget=mini(budget,requested_limit)
	return mini(budget,jobs)

static func _configured_limit() -> int:
	return int(ProjectSettings.get_setting("threading/worker_pool/max_threads",-1))

static func capacity(generation: bool=false) -> int:
	return worker_budget(OS.get_processor_count(),2147483647,_configured_limit(),0,generation)

# Only a dedicated private-world coordinator may join a pool from another
# thread. Arbitrary pool workers must execute nested work inline.
static func register_coordinator(generation: bool=false) -> void:
	_mutex.lock()
	if generation and not _coordinators.values().has(GENERATION): _generation_peak=0
	_coordinators[OS.get_thread_caller_id()]=GENERATION if generation else BACKGROUND
	_mutex.unlock()

static func unregister_coordinator() -> void:
	_mutex.lock()
	_coordinators.erase(OS.get_thread_caller_id())
	_mutex.unlock()

static func can_dispatch() -> bool:
	var id := OS.get_thread_caller_id()
	if id==OS.get_main_thread_id(): return true
	_mutex.lock()
	var allowed := _coordinators.has(id)
	_mutex.unlock()
	return allowed

static func world_priority() -> int:
	var id := OS.get_thread_caller_id()
	if id==OS.get_main_thread_id(): return WORLD
	_mutex.lock()
	var priority := int(_coordinators.get(id,BACKGROUND))
	_mutex.unlock()
	return priority

static func generation_coordinator() -> bool:
	return world_priority()==GENERATION

# One ticket owns a contiguous submitted prefix and may have multiple
# independent tasks in flight. All mutations are under the coordinator mutex.
# A whole independent LIVE wave can share one engine group. Reclaim its
# completed slots before dispatching competing work, including player jobs.
# Only the normal completion check can join and publish the ticket.
static func _pump_locked() -> void:
	var used := 0
	for i in range(_running.size()-1,-1,-1):
		var flight: Dictionary=_running[i]
		var ticket: Dictionary=flight["ticket"]
		var task:=int(flight["task"])
		if WorkerThreadPool.is_group_task_completed(task):
			WorkerThreadPool.wait_for_group_task_completion(task)
			_completed+=int(flight["wave_count"])
			ticket["inflight"]=int(ticket["inflight"])-int(flight["workers"])
			_running.remove_at(i)
			if int(ticket["inflight"])==0 and (bool(ticket["failed"]) or int(ticket["next"])>=int(ticket["count"])):
				ticket["done"]=true
				ticket.erase("work")
		else:
			if not _pending.is_empty() and int(flight["workers"])>1 and int(flight["priority"])==WORLD:
				# Exactly one element per slot. Never release a slot for a
				# callback still in progress. Keep the final slot until join.
				var left:=maxi(1,int(flight["wave_count"])-WorkerThreadPool.get_group_processed_element_count(task))
				var released:=int(flight["workers"])-left
				if released>0:
					flight["workers"]=left
					ticket["inflight"]=int(ticket["inflight"])-released
			used+=int(flight["workers"])
	# Finish/reap flights above even when every job has already been
	# submitted. Only pending work needs CPU and engine-limit queries.
	if _pending.is_empty(): return
	var cpus := OS.get_processor_count()
	var pool_limit := _configured_limit()
	var gameplay_limit:=worker_budget(cpus,2147483647,pool_limit,0,false)
	var generation_limit:=worker_budget(cpus,2147483647,pool_limit,0,true)
	while not _pending.is_empty():
		var best:=-1
		for i in range(_pending.size()):
			var candidate: Dictionary=_pending[i]
			if int(candidate["inflight"])>=int(candidate["requested"]): continue
			var candidate_limit:=generation_limit if int(candidate["priority"])==GENERATION else gameplay_limit
			if used>=candidate_limit: continue
			if best<0 or int(candidate["priority"])<int(_pending[best]["priority"]): best=i
		if best<0: break
		var ticket: Dictionary=_pending[best]
		var priority:=int(ticket["priority"])
		var limit:=generation_limit if priority==GENERATION else gameplay_limit
		var available:=limit-used
		if available<=0: break
		var offset:=int(ticket["next"])
		var remaining:=int(ticket["count"])-offset
		var allowance:=int(ticket["requested"])-int(ticket["inflight"])
		var workers:=mini(remaining,mini(available,allowance)) if priority==GENERATION else 1
		var wave_count:=mini(remaining,workers*3) if priority==GENERATION else 1
		var grouped:=ticket.has("full_cpu_wave") and offset==0 and remaining<=available and remaining<=allowance
		if grouped:
			workers=remaining
			wave_count=remaining
		var work: Callable=ticket["work"]
		var execute:=work
		if not grouped:
			execute=func(index: int): work.call(offset+index)
		var task:=WorkerThreadPool.add_group_task(execute,wave_count,workers,true,str(ticket["label"]))
		_pending.remove_at(best)
		if task<0:
			# Earlier accepted indices are still executing. Only after every
			# flight joins may the caller retry the never-submitted suffix.
			ticket["failed"]=true
			if int(ticket["inflight"])==0:
				ticket["done"]=true
				ticket.erase("work")
			continue
		ticket["next"]=offset+wave_count
		ticket["inflight"]=int(ticket["inflight"])+workers
		_running.append({"ticket":ticket,"task":task,"workers":workers,"wave_count":wave_count,"priority":priority})
		used+=workers
		_peak_workers=maxi(_peak_workers,used)
		if priority==GENERATION:
			var assigned:=0
			for flight in _running:
				if int(flight["priority"])==GENERATION: assigned+=int(flight["workers"])
			_generation_peak=maxi(_generation_peak,assigned)
		# Round-robin among equal-priority tickets. Every index is submitted
		# exactly once; pending tickets never hold an unsubmitted job hostage.
		if int(ticket["next"])<int(ticket["count"]): _pending.append(ticket)

# Fill released slots without waiting for the next rendered frame. Sleep
# when there is no queued suffix; there is no busy loop in an idle career.
static func _dispatch_loop() -> void:
	while true:
		_mutex.lock()
		if _dispatcher_stop:
			_mutex.unlock()
			return
		_pump_locked()
		var waiting:=not _pending.is_empty()
		_mutex.unlock()
		if waiting:
			OS.delay_usec(1000)
		else:
			_dispatcher_wake.wait()

static func start_dispatcher() -> bool:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id() or DisplayServer.get_name()=="headless" or OS.get_environment("NR_DISABLE_COMPUTE_DISPATCHER")=="1": return false
	_mutex.lock()
	if _dispatcher!=null:
		_mutex.unlock()
		return true
	_dispatcher_stop=false
	_dispatcher_wake=Semaphore.new()
	var thread:=Thread.new()
	var dispatch:=func(): _dispatch_loop()
	var error:=thread.start(dispatch,Thread.PRIORITY_LOW)
	if error==OK: _dispatcher=thread
	_mutex.unlock()
	return error==OK

static func stop_dispatcher() -> void:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id(): return
	_mutex.lock()
	var thread:=_dispatcher
	if thread==null:
		_mutex.unlock()
		return
	_dispatcher_stop=true
	_dispatcher_wake.post()
	_mutex.unlock()
	# Join only the dispatcher, not a possibly stalled simulation. Normal
	# calendar close already joins its work; emergency exit retains its
	# existing recovery semantics and never commits an unfinished result.
	thread.wait_to_finish()
	_mutex.lock()
	_dispatcher=null
	_mutex.unlock()

static func _submit(work: Callable,count: int,requested: int,priority: int,label: String,full_cpu_wave: bool=false) -> Dictionary:
	var ticket := {"work":work,"count":count,"next":0,"requested":clampi(requested,1,count),"priority":priority,"label":label,"inflight":0,"done":false,"failed":false}
	_mutex.lock()
	if full_cpu_wave and priority==WORLD and count>1 and requested>=count and _running.is_empty() and _pending.is_empty():
		ticket["full_cpu_wave"]=true
	_pending.append(ticket)
	_pump_locked()
	if _dispatcher!=null and not _dispatcher_stop and not _pending.is_empty(): _dispatcher_wake.post()
	_mutex.unlock()
	return ticket

static func _done(ticket: Dictionary) -> bool:
	_mutex.lock()
	_pump_locked()
	var complete := bool(ticket["done"])
	_mutex.unlock()
	return complete

static func _fallback_start(ticket: Dictionary) -> int:
	_mutex.lock()
	var start := int(ticket["next"]) if bool(ticket["failed"]) else int(ticket["count"])
	_mutex.unlock()
	return start

# Synchronous compatibility path for headless callers / dedicated coordinators.
# Never wait recursively inside a pool worker.
static func run_sync(work: Callable,count: int,requested: int,priority: int=WORLD,label: String="FTL compute",notify_wave: bool=false) -> void:
	if count<=0: return
	if not can_dispatch():
		for i in range(count): work.call(i)
		return
	# A short independent wave often finishes before the OS can service
	# one timer tick. Wait for callbacks only when ALL jobs have already
	# been submitted. Partial waves need the usual pump to free slots.
	var job:=work
	var finished: Semaphore
	if notify_wave and requested>=count:
		finished=Semaphore.new()
		job=func(i: int):
			work.call(i)
			finished.post()
	var ticket := _submit(job,count,requested,priority,label)
	if finished!=null:
		_mutex.lock()
		var submitted:=int(ticket["next"])==count
		_mutex.unlock()
		if submitted:
			for i in count: finished.wait()
			# The final callback posts just before the engine closes its
			# group. Only the normal pump may join and release those slots.
			for i in 4:
				if _done(ticket): return
	while not _done(ticket): OS.delay_usec(200 if priority==GENERATION else 500)
	for i in range(_fallback_start(ticket),count): work.call(i)

# The GUI caller yields while queued/running. Only the scheduler joins a
# completed group. A failure to create a pool task falls back without dropping
# a job or inventing a result.
static func begin_cooperative(work: Callable,count: int,requested: int,priority: int=WORLD,label: String="FTL compute",full_cpu_wave: bool=false) -> Dictionary:
	if count<=0 or OS.get_thread_caller_id()!=OS.get_main_thread_id(): return {}
	if priority==WORLD and notify_world:
		var pulse:=_WorldPulse.new()
		pulse.remaining=count
		var notify:=func(index: int):
			work.call(index)
			pulse.complete()
		return {"ticket":_submit(notify,count,requested,priority,label,full_cpu_wave),"work":work,"pulse":pulse,"joined":false}
	return {"ticket":_submit(work,count,requested,priority,label,full_cpu_wave),"work":work,"joined":false}

static var notify_world:=OS.get_environment("NR_WORLD_WAKE")!="0"

# The last worker posts a hint, never a join. It may finish before the
# coordinator even starts waiting, or while the pool is closing its task.
# In both cases _done remains authoritative. No worker touches the tree.
class _WorldPulse:
	signal reached
	var remaining:=0
	var lock:=Mutex.new()
	func complete() -> void:
		lock.lock()
		remaining-=1
		var last:=remaining==0
		lock.unlock()
		if last: wake.call_deferred()
	func wake() -> void:
		reached.emit()

# One extra chance to collect short jobs in the current idle flush. Never
# enqueue a deferred polling loop: slow jobs still give the renderer a frame.
class _IdleProbe:
	signal reached
	func wake() -> void:
		reached.emit()

static func finish_cooperative(handle: Dictionary,tree: SceneTree) -> void:
	if handle.is_empty() or bool(handle.get("joined",false)): return
	var ticket: Dictionary=handle["ticket"]
	var work: Callable=handle["work"]
	# The owner must join even when a pause/close was requested mid-step.
	var probe_idle:=tree!=null and int(ticket["priority"])==WORLD
	while not _done(ticket):
		if probe_idle:
			probe_idle=false
			var probe:=_IdleProbe.new()
			probe.wake.call_deferred()
			await probe.reached
		elif tree!=null and handle.has("pulse"):
			var pulse: _WorldPulse=handle.pulse
			# Retain a frame wake for partially dispatched waves, failed
			# submissions and callbacks posted before the pool has closed.
			tree.process_frame.connect(pulse.wake,CONNECT_ONE_SHOT)
			await pulse.reached
			if tree.process_frame.is_connected(pulse.wake):
				tree.process_frame.disconnect(pulse.wake)
			probe_idle=true
		elif tree!=null: await tree.process_frame
		else: OS.delay_usec(500)
	for index in range(_fallback_start(ticket),int(ticket["count"])):
		work.call(index)
		if tree!=null: await tree.process_frame
	handle["joined"]=true
	handle.erase("work")

static func run_cooperative(work: Callable,count: int,requested: int,tree: SceneTree,priority: int=WORLD,label: String="FTL compute") -> void:
	if count<=0: return
	if tree==null or OS.get_thread_caller_id()!=OS.get_main_thread_id():
		run_sync(work,count,requested,priority,label)
		return
	var handle:=begin_cooperative(work,count,requested,priority,label)
	await finish_cooperative(handle,tree)


# Sampling does not pump tasks from the render thread.
static func generation_metrics() -> Dictionary:
	_mutex.lock()
	var assigned := 0
	for ticket in _running:
		if int(ticket["priority"])==GENERATION: assigned+=int(ticket["workers"])
	var result := {"capacity":capacity(true),"assigned":assigned,"peak":_generation_peak}
	_mutex.unlock()
	return result

static func metrics() -> Dictionary:
	_mutex.lock()
	var used := 0
	var assigned := 0
	var queued_jobs := 0
	var active_groups := 0
	var by_system: Dictionary={}
	for flight in _running:
		assigned+=int(flight["workers"])
		if WorkerThreadPool.is_group_task_completed(int(flight["task"])): continue
		used+=int(flight["workers"])
		active_groups+=1
		var name:=str(flight["ticket"]["label"])
		by_system[name]=int(by_system.get(name,0))+int(flight["workers"])
	for ticket in _pending: queued_jobs+=int(ticket["count"])-int(ticket["next"])
	var result := {"capacity":capacity(),"active_workers":used,"assigned_workers":assigned,"queued_groups":_pending.size(),"running_groups":_running.size(),"active_groups":active_groups,"queued_jobs":queued_jobs,"peak_workers":_peak_workers,"completed_jobs":_completed,"workers_by_job":by_system,"dispatcher_enabled":_dispatcher!=null and not _dispatcher_stop}
	_mutex.unlock()
	return result
