extends "res://scripts/cybershoke/common.gd"

const Combat = preload("res://scripts/cybershoke/combat.gd")
const HabitsModule = preload("res://scripts/cybershoke/habits.gd")
const Records = preload("res://scripts/cybershoke/records.gd")
const Roster = preload("res://scripts/cybershoke/roster.gd")

# During a live session, other servers publish actual results alongside
# each completed calendar minute. Outside live play retain fast 15-minute
# batching. Foreground membership, not rendering or TAB, selects the path.
# Private generation and bounded cooperative waves. Every eligible server
# fits one original slice. No connected human, aliases, overlapping owners
# or partial sample boundaries may enter those worker packets.
static func _prepare_independent_dm_wave(c: Dictionary,s: Dictionary,stop: int,flexible: bool=false,samples: Variant=null,pipeline: bool=false) -> Dictionary:
	var seen: Dictionary={}
	var durations: Array[int]=[]
	var eligible: Array[bool]=[]
	var players: Array=c.get("faceit_players",[])
	for index in range(MAPS.size()):
		var server: Dictionary=s["servers"][index]
		var duration := clampi(stop-int(server["last"]),0,WINDOW)
		var rows: Array=server["rows"]
		# At most three normal server packets, each bounded by the existing
		# 20-seat/15-minute model. Legacy oversized rosters are not cropped;
		# they keep the original ordered serial fallback.
		if rows.size()>CAPACITY or (not flexible and (duration<=0 or rows.size()<6)): return {}
		var single_slice:=duration>0 and rows.size()>=2
		for row in rows:
			if not row is Dictionary: return {}
			var id:=str(row.get("id",""))
			var slot:=int(row.get("slot",-1))
			if not id.begins_with("npc_") or id.begins_with("npc_alt_") or seen.has(id) or slot<0 or slot>=players.size() or str(players[slot].get("id",""))!=id: return {}
			if rows.size()>=6 and WINDOW-clampi(int(row.get("sample_minutes",0)),0,WINDOW-1)<duration:
				if not flexible: return {}
				single_slice=false
			seen[id]=true
		durations.append(duration)
		eligible.append(single_slice)
	# Validate every participant before preparing any mutable profile input.
	# A split/empty server cannot disqualify an unrelated populated server.
	if not eligible.has(true): return {}
	var prepared: Array[Dictionary]=[]
	var packets: Array[Dictionary]=[]
	for index in range(MAPS.size()):
		if not eligible[index]:
			prepared.append({})
			continue
		var job := Combat._prepare_slice_combat(c,index,durations[index],stop,s,true,0,samples)
		prepared.append(job)
		packets.append(job["packet"])
		if pipeline:
			# Capture only the detached packet, never the job's live profiles.
			var packet: Dictionary=job["packet"]
			var context: Dictionary={"measure_route":true} if _dm_measure_on_coordinator() else {}
			var roll:=func(_i: int): Combat._roll_slice_packet(packet,context)
			job["context"]=context
			job["handle"]=Scheduler.begin_cooperative(roll,1,1,Scheduler.WORLD,"Independent NPC DM combat")
	return {"durations":durations,"prepared":prepared,"packets":packets}

static func _publish_independent_dm_wave(c: Dictionary,s: Dictionary,stop: int,wave: Dictionary) -> void:
	var durations: Array=wave["durations"]
	var prepared: Array=wave["prepared"]
	for index in range(MAPS.size()):
		if int(durations[index])<=0: continue
		if prepared[index].is_empty():
			# Preserve the original split logic for ineligible server windows.
			Combat._simulate(c,index,durations[index],stop,s)
		else:
			Combat._commit_slice_combat(c,index,durations[index],stop,s,prepared[index],true)
		s["servers"][index]["last"]=stop

static func _generation_dm_wave(c: Dictionary,s: Dictionary,stop: int) -> bool:
	if not bool(c.get("_world_generation_active",false)) or not Scheduler.generation_coordinator() or Scheduler.capacity(true)<2 or not s["session"].is_empty() or (CombatKernel.native_dm_enabled and not CombatKernel.cuda_wave_enabled()): return false
	var wave:=_prepare_independent_dm_wave(c,s,stop)
	if wave.is_empty(): return false
	var packets: Array=wave["packets"]
	var contexts: Array=[]
	if CombatKernel.cuda_wave_enabled(): contexts=CombatKernel.prepare_cuda_wave(packets)
	var execute := func(i: int): Combat._roll_slice_packet(packets[i],contexts[i] if contexts.size()==packets.size() else {})
	Scheduler.run_sync(execute,packets.size(),Scheduler.capacity(true),Scheduler.GENERATION,"Independent NPC DM combat",SimBatch.world)
	if not contexts.is_empty(): CombatKernel.observe_cuda_wave(contexts)
	_publish_independent_dm_wave(c,s,stop,wave)
	return true

static func advance(c: Dictionary,start: int,minutes: int,excluded: Array = [],dispatch: Variant = null) -> Array:
	var s := Records.state(c)
	var occupied := {}
	var cursor := start
	var end := start+maxi(0,minutes)
	while cursor<end:
		Roster.sync(c,cursor,excluded,true,dispatch)
		occupied.merge(s["ids"])
		var boundary := (floori(float(cursor)/WINDOW)+1)*WINDOW
		var stop := mini(end,boundary)
		if stop==boundary and _generation_dm_wave(c,s,stop):
			cursor=stop
			continue
		for index in range(MAPS.size()):
			var server: Dictionary = s["servers"][index]
			var playing: bool = not s["session"].is_empty() and int(s["session"]["server"])==index
			if stop==boundary or playing or s["session"].has("live_ticks"):
				var duration := clampi(stop-int(server["last"]),0,WINDOW)
				if duration<=0: continue
				Combat._simulate(c,index,duration,stop,s)
				server["last"]=stop
		cursor=stop
	if end%WINDOW==0:
		Roster.sync(c,end,excluded,true,dispatch)
	occupied.merge(s["ids"])
	return occupied.keys()

# Server N rolls while the coordinator prepares N+1. Commit in map order,
# overlapping later rolls with earlier publication. Even on pause or close
# every submitted handle must be joined before the calendar can resume.
static func _finish_idle_wave(c: Dictionary,s: Dictionary,stop: int,wave: Dictionary,tree: SceneTree,settled: Dictionary,frame: Variant=null) -> void:
	var measure:=_dm_measure_on_coordinator()
	if measure:
		_dm_route_totals["pool_waves"]=int(_dm_route_totals.get("pool_waves",0))+1
		_dm_route_totals["max_jobs_per_wave"]=maxi(int(_dm_route_totals.get("max_jobs_per_wave",0)),wave["packets"].size())
	# Leave room for one complete server. The renderer gets a turn
	# after preparation and between expensive publications.
	for index in range(MAPS.size()):
		var duration: int=wave["durations"][index]
		if duration<=0: continue
		var job: Dictionary=wave["prepared"][index]
		if not job.is_empty():
			var wait_start:=Time.get_ticks_usec() if measure else 0
			await Scheduler.finish_cooperative(job["handle"],tree)
			_record_time("join_us",wait_start)
			if measure: Combat._count_dm_route(job["context"],int(job["packet"]["events"]),true)
		var publish_start:=Time.get_ticks_usec()
		if job.is_empty():
			Combat._simulate(c,index,duration,stop,s)
		else:
			Combat._commit_slice_combat(c,index,duration,stop,s,job,true)
			for id in job["profiles"]:
				settled[id]=job["profiles"][id].get("development")
		if measure: _record_time("serial_us" if job.is_empty() else "publish_us",publish_start)
		s["servers"][index]["last"]=stop
		# As in the serial path, yield only between complete servers.
		# Several individually short publications plus preparation can
		# exhaust a single clock frame. Only yield after a complete server.
		var now:=Time.get_ticks_usec()
		if now-publish_start>=4000 or (frame!=null and now>=frame.scan_deadline()):
			await tree.process_frame

# Independent script-combat waves use the common CPU pool during gameplay.
# Native/CUDA remains opt-in; callers without a calendar boundary stay synchronous.
static func _cooperative_dm_wave(c: Dictionary,s: Dictionary,stop: int,tree: SceneTree,samples: Variant=null,settled: Dictionary={},frame: Variant=null) -> bool:
	# Native CPU and CUDA are independent routes. advance_cooperative has
	# already required explicit opt-in for native DM pools; unavailable
	# CUDA must not disable that CPU experiment. Both use the same frozen
	# full-slice admission checks and original ordered commit.
	if Scheduler.capacity()<2 or not s["session"].is_empty():
		if _dm_measure_on_coordinator():
			_dm_route_totals["fallback"]="capacity" if Scheduler.capacity()<2 else "session"
		return false
	var prepare_us:=Time.get_ticks_usec()
	var pipeline:=samples!=null and not CombatKernel.native_dm_enabled
	var wave:=_prepare_independent_dm_wave(c,s,stop,not CombatKernel.native_dm_enabled,samples,pipeline)
	if _dm_measure_on_coordinator(): _record_time("prepare_us",prepare_us)
	if wave.is_empty():
		if _dm_measure_on_coordinator(): _dm_route_totals["fallback"]="roster"
		return false
	var packets: Array=wave["packets"]
	if pipeline:
		if _dm_measure_on_coordinator():
			_dm_route_totals["idle_waves"]=int(_dm_route_totals.get("idle_waves",0))+1
		var ready:=Time.get_ticks_usec()
		if ready-prepare_us>=4000 or (frame!=null and ready>=frame.scan_deadline()):
			await tree.process_frame
		await _finish_idle_wave(c,s,stop,wave,tree,settled,frame)
		return true
	var contexts: Array=[]
	if CombatKernel.cuda_wave_enabled():
		var prepare:=func(_i: int): contexts.append_array(CombatKernel.prepare_cuda_wave(packets))
		await Scheduler.run_cooperative(prepare,1,1,tree,Scheduler.WORLD,"DM CUDA packet preparation")
	var cuda_contexts := not contexts.is_empty()
	var measure := _dm_measure_on_coordinator()
	if measure:
		if contexts.is_empty():
			for _i in range(packets.size()): contexts.append({})
		for context: Dictionary in contexts: context["measure_route"]=true
	var execute:=func(i: int): Combat._roll_slice_packet(packets[i],contexts[i] if contexts.size()==packets.size() else {})
	var join_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
	await Scheduler.run_cooperative(execute,packets.size(),mini(packets.size(),Scheduler.capacity()),tree,Scheduler.WORLD,"Independent NPC DM combat")
	_record_time("join_us",join_us)
	if cuda_contexts:
		await Scheduler.run_cooperative(func(_i: int): CombatKernel.observe_cuda_wave(contexts),1,1,tree,Scheduler.BACKGROUND,"DM reference wave")
	var publish_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
	_publish_independent_dm_wave(c,s,stop,wave)
	_record_time("publish_us",publish_us)
	if measure:
		_dm_route_totals["pool_waves"]=int(_dm_route_totals.get("pool_waves",0))+1
		_dm_route_totals["max_jobs_per_wave"]=maxi(int(_dm_route_totals.get("max_jobs_per_wave",0)),packets.size())
		for i in range(packets.size()):
			Combat._count_dm_route(contexts[i],int(packets[i]["events"]),true)
	return true

static func advance_cooperative(c: Dictionary,start: int,minutes: int,excluded: Array,tree: SceneTree,dispatch: Variant = null) -> Array:
	if tree==null or OS.get_thread_caller_id()!=OS.get_main_thread_id() or not c.has("_calendar_checkpoint_inflight"):
		return advance(c,start,minutes,excluded)
	var s := Records.state(c)
	var occupied := {}
	var cursor := start
	# The existing wave admission proves unique physical owners, full slices,
	# and no connected human. Native/CUDA needs its separate experimental gate.
	var parallel_setting:=OS.get_environment("NR_ENABLE_PARALLEL_DM")
	var allow_parallel:=parallel_setting!="0" and (not CombatKernel.native_dm_enabled or parallel_setting=="1")
	var budget_started:=Time.get_ticks_usec()
	var roster_tree:=tree if dispatch!=null and dispatch.idle_dm else null
	var frame: Variant=dispatch.frame if shared_dm_inputs and roster_tree!=null and "frame" in dispatch else null
	# Identity guards for the immediate roster refresh only. No cached
	# attribute values or availability decisions survive a calendar step.
	var settled: Dictionary={}
	var end := start+maxi(0,minutes)
	while cursor<end:
		var sync_start_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
		# The entry point already normalized the state. Only the very first
		# synchronous handoff can borrow it. Re-read on every later boundary.
		var initial: Variant=s if shared_dm_inputs and cursor==start else null
		await Roster._sync_roster(c,cursor,excluded,true,dispatch,roster_tree,settled,initial)
		settled.clear()
		_record_time("sync_start_us",sync_start_us)
		occupied.merge(s["ids"])
		var boundary := (floori(float(cursor)/WINDOW)+1)*WINDOW
		var stop := mini(end,boundary)
		# Prepare one server per earlier clock tick. Only the identity-seeded
		# draw is reusable. The actual slice rechecks consistency and roster.
		if stop<boundary and allow_parallel and dispatch!=null and dispatch.idle_dm and s["session"].is_empty():
			var schedule = dispatch.aim
			if schedule.dm_sample_end!=boundary:
				schedule.dm_sample_end=boundary
				schedule.dm_sample_index=0
				schedule.dm_samples.clear()
			if schedule.dm_sample_index<MAPS.size():
				var rows: Array=s["servers"][schedule.dm_sample_index]["rows"]
				schedule.dm_sample_index+=1
				if rows.size()<=CAPACITY:
					for member in rows:
						HabitsModule._window_variation(str(member["id"]),float(member.get("consistency",60.0)),boundary,schedule.dm_samples)
		if stop==boundary and not allow_parallel and _dm_measure_on_coordinator():
			_dm_route_totals["fallback"]="disabled" if parallel_setting=="0" else "native"
		if stop==boundary and allow_parallel:
			var started:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
			var samples: Variant=null
			if dispatch!=null and dispatch.idle_dm:
				# Resume directly on a boundary even without earlier warm-up ticks.
				samples=dispatch.aim.dm_samples if dispatch.aim.dm_sample_end==stop else {}
			var pooled:=await _cooperative_dm_wave(c,s,stop,tree,samples,settled,frame)
			_record_time("wave_us",started)
			if pooled:
				cursor=stop
				continue
		for index in range(MAPS.size()):
			var server: Dictionary = s["servers"][index]
			var playing: bool = not s["session"].is_empty() and int(s["session"]["server"])==index
			if stop==boundary or playing or s["session"].has("live_ticks"):
				var duration := clampi(stop-int(server["last"]),0,WINDOW)
				if duration<=0: continue
				var serial_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
				Combat._simulate(c,index,duration,stop,s)
				_record_time("serial_us",serial_us)
				server["last"] = stop
				# Default/native/connected paths retain exact combat and settlement.
				# Do not leave a half-settled server or drop any combat window.
				if Time.get_ticks_usec()-budget_started>=4000:
					await tree.process_frame
					budget_started=Time.get_ticks_usec()
		cursor = stop
	if end%WINDOW==0:
		var sync_end_us:=Time.get_ticks_usec() if _dm_measure_on_coordinator() else 0
		await Roster._sync_roster(c,end,excluded,true,dispatch,roster_tree,settled)
		_record_time("sync_end_us",sync_end_us)
	occupied.merge(s["ids"])
	return occupied.keys()
