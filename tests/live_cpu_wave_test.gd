extends SceneTree

const Scheduler=preload("res://scripts/compute_scheduler.gd")
var failures:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL LIVE CPU wave ",label)

func _run() -> void:
	var capacity:=Scheduler.capacity()
	var count:=mini(4,capacity)
	var completed:=int(Scheduler.metrics().completed_jobs)
	for grouped in [false,true]:
		var calls: Array=[]
		calls.resize(count)
		calls.fill(0)
		var lock:=Mutex.new()
		var work:=func(i: int):
			lock.lock()
			calls[i]+=1
			lock.unlock()
		var handle:=Scheduler.begin_cooperative(work,count,count,Scheduler.WORLD,"LIVE test",grouped)
		var stats:=Scheduler.metrics()
		check(stats.running_groups==(1 if grouped else count),"dispatch shape")
		check(stats.assigned_workers==count and stats.queued_jobs==0,"worker budget")
		await Scheduler.finish_cooperative(handle,self)
		await Scheduler.finish_cooperative(handle,self)
		check(calls.count(1)==count,"each slot once")
		completed+=count
		check(Scheduler.metrics().completed_jobs==completed,"completed count")
	print("LIVE CPU wave slots=",count," completed=",completed)
	var noop:=func(_slot: int): pass
	var overflow:=Scheduler.begin_cooperative(noop,3,1,Scheduler.WORLD,"limited",true)
	check(overflow.ticket.next==1 and Scheduler.metrics().queued_jobs==2,"limited suffix")
	await Scheduler.finish_cooperative(overflow,self)
	if capacity>=2:
		# A later high-priority submission must be able to take a released
		# slot even while one of the original LIVE callbacks is still busy.
		var gate:=Semaphore.new()
		var hold:=func(slot: int):
			if slot==0: gate.wait()
		var wave:=Scheduler.begin_cooperative(hold,capacity,capacity,Scheduler.WORLD,"occupied",true)
		if Scheduler._running.size()==1:
			var task:=int(Scheduler._running[0].task)
			for frame in 120:
				if WorkerThreadPool.get_group_processed_element_count(task)>0: break
				await process_frame
		var player:=Scheduler.begin_cooperative(noop,1,1,Scheduler.PLAYER,"player")
		check(player.ticket.next==1 and Scheduler.metrics().assigned_workers<=capacity,"release while in flight")
		gate.post()
		await Scheduler.finish_cooperative(player,self)
		await Scheduler.finish_cooperative(wave,self)
	check(Scheduler.metrics().running_groups==0 and Scheduler.metrics().queued_groups==0,"all joined")
	if failures==0: print("PASS LIVE CPU wave")
	quit(0 if failures==0 else 1)
