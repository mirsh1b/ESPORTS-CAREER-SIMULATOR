extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")
const Attributes := preload("res://scripts/player_attributes.gd")
const DAY := 33

var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE FUSED BOOT FAIL ",label)

func _room(n: int, elapsed: int, model: int) -> Dictionary:
	var rows: Array=[]
	for i in range(10):
		var player: Dictionary={"id":"npc_%04d"%(n*10+i),"name":"Cold %d/%d"%[n,i],
			"elo":983+i*97,"skill":37.0+i*4.3,"preferred_role":["AWP","IGL","ENTRY","RIFLER","SUPPORT"][i%5]}
		var dev:=Attributes.ensure(player)
		var age:=23.125 if i==0 else 34.375+float(i)*0.25
		dev["age"]=floori(age)
		dev["age_exact"]=age
		dev["birth_day"]=DAY-roundi(age*Attributes.YEAR_DAYS)
		dev["age_day"]=DAY
		dev["peak_age"]=23
		dev.erase("history_v1")
		dev.erase("history_version")
		if i in [3,7]: Attributes.record_history(player,DAY-3)
		rows.append(player)
	return {"id":"coldboot/%d"%n,"seed":397143+n*11,"rounds":elapsed,"finished":false,
		"career_input":{"day":DAY,"calendar":{"minute":1178}},
		"lobby":{"map":["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"][n%5],"round_balance_model":model,
			"rating_model_version":Match.RatingV2.CURRENT,"overtime_rules_version":Match.ScoreRules.CURRENT,
			"ours":rows.slice(0,5),"theirs":rows.slice(5,10),"our_avg":1177.0,"enemy_avg":1630.0,"auto_role_seed":493}}

func _state(sim: Match) -> Array:
	return [sim.result,sim.players,sim.score,sim.cohesion,sim.morale,sim.rng.state,sim.starts_ct,sim.finished,
		sim.pair_opportunities,sim.pair_trades,sim.pair_assists,sim.incident_history]

func _run() -> void:
	var order:=Live._heavy_first([{"id":"a"},{"id":"b"},{"id":"c"},{"id":"d"}],{"b":12,"a":2,"c":12})
	_check(order==[1,2,0,3],"slow rooms first, stable ties, unknown rooms last")
	var mode:int=Live.Cuda.mode
	Live.Cuda.mode=0
	var mixed_legacy:=_room(6,0,7)
	mixed_legacy["lobby"]["rating_model_version"]=Match.RatingV2.LEGACY
	mixed_legacy["lobby"]["overtime_rules_version"]=Match.ScoreRules.LEGACY
	var rooms: Array=[_room(1,0,6),_room(2,0,7),_room(3,3,7),_room(4,0,5),_room(5,0,7),mixed_legacy]
	var before_bytes:=var_to_bytes(rooms)
	var ref:=Live.new()
	var candidate:=Live.new()
	ref.fuse_zero_round_boot=false
	candidate.fuse_zero_round_boot=true
	var worker_ready: Dictionary={}
	var expected_ready: Dictionary={}
	var baseline: Array=await ref._prepare_round_group_cooperative(rooms,0,rooms.size(),4,self,expected_ready)
	var optimized: Array=await candidate._prepare_round_group_cooperative(rooms,0,rooms.size(),4,self,worker_ready)
	_check(expected_ready.is_empty() and worker_ready.keys()==[rooms[0]["id"],rooms[1]["id"],rooms[4]["id"]],"only modern zero-round reservations fused in order")
	_check(candidate.fused_boot_round_count()==3,"three real first rounds executed on restore workers")
	_check(var_to_bytes(rooms)==before_bytes,"worker did not commit any persisted room field")
	for i in range(rooms.size()):
		var kind: Dictionary=rooms[i]
		var expected_sim: Match=baseline[i]
		var actual_sim: Match=optimized[i]
		if worker_ready.has(kind["id"]):
			_check(actual_sim.result["rounds"].size()==1,"exactly one private new round exists before publication")
			_check(candidate.cached_score_summary(kind)["round_count"]==0,"visible score remains the old settled one")
			var view:=candidate.cached_match_result(kind)
			# The old in-flight view moves the detached rounds Array to the
			# end of the dictionary. Compare the same public UI API, not the
			# internals of an engine which has not staged a view yet.
			ref._stage_view(str(kind["id"]),expected_sim)
			var expected_view:=ref.cached_match_result(kind)
			ref._release_view(str(kind["id"]))
			_check(var_to_bytes(view)==var_to_bytes(expected_view),"exact original in-flight view field order and content")
			_check(var_to_bytes(view["lobby"])==var_to_bytes(expected_sim.result["lobby"]),"coordinator-corrected history must still match raw serial lobby")
			view["lobby"]["ours"][0]["name"]="not an input"
			_check(actual_sim.result["lobby"]["ours"][0]["name"]!="not an input","visible lobby is detached")
		else:
			_check(var_to_bytes(_state(actual_sim))==var_to_bytes(_state(expected_sim)),"legacy/nonzero restore retains original path")
	await ref._play_round_group_cooperative(rooms,0,baseline,4,self,expected_ready)
	await candidate._play_round_group_cooperative(rooms,0,optimized,4,self,worker_ready)
	for i in range(rooms.size()):
		_check(var_to_bytes(_state(baseline[i]))==var_to_bytes(_state(optimized[i])),"joined trace, players and RNG are byte-exact")
		_check(candidate.cached_score_summary(rooms[i])["round_count"]==int(rooms[i]["rounds"])+1,"new round appears only after join")
	var overlap: Array=rooms.duplicate(true)
	# Same physical operator, different visible account slot.
	overlap[1]["lobby"]["ours"][0]["id"]="npc_alt_0010_1"
	_check(not Live._unique_cold_boot_reservations(overlap),"shared alias owner cannot fuse even across groups")
	var overlap_ready: Dictionary={}
	await Live.new()._prepare_round_group_cooperative(overlap,0,2,4,self,overlap_ready)
	_check(overlap_ready.is_empty(),"actual restore path did not preplay overlapping reservations")
	await _early()
	await _mixed_early()
	_check_band()
	_check_members()
	_check_growth()
	Live.Cuda.mode=mode
	print("LIVE FUSED BOOT ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)

func _early() -> void:
	if Live.Scheduler.capacity()<2: return
	var rooms: Array=[_room(10,0,Match.ROUND_BALANCE_VERSION),_room(11,0,Match.ROUND_BALANCE_VERSION)]
	var career:={"live_faceit":{"active":rooms},"_calendar_checkpoint_inflight":true}
	var live:=Live.new()
	live.early_boot=true
	live.fuse_zero_round_boot=true
	var before:=var_to_bytes(rooms)
	live.begin_segment_round(career,12,3)
	var early:=live._early_round
	_check(not early.is_empty(),"zero-round reservations were submitted")
	if early.is_empty(): return
	await Live.Scheduler.finish_cooperative(early.handle,self)
	_check(var_to_bytes(rooms)==before and live.simulators.is_empty(),"no early publication")
	for room in rooms:
		if live._restoring_ids.has(room.id):
			_check(live.cached_match_result(room).is_empty(),"no in-flight private data")
	var accepted:=live._validate_early_round(early,career.live_faceit,12,3,true)
	live._early_round={}
	_check(not accepted.is_empty() and live._restoring_ids.is_empty(),"joined first rounds")
	for room in rooms:
		if not accepted.has(room.id): continue
		var reference:=Live.new().engine(room)
		reference.play_round()
		_check(var_to_bytes(_state(reference))==var_to_bytes(_state(live.engine(room))),"first round and RNG")
		_check(live.cached_score_summary(room).round_count==0,"hidden until publish")
		live._release_view(room.id)
	var stale:=Live.new()
	stale.early_boot=true
	stale.fuse_zero_round_boot=true
	stale.begin_segment_round(career,12,3)
	early=stale._early_round
	if early.is_empty():
		_check(false,"stale run submitted")
		return
	await Live.Scheduler.finish_cooperative(early.handle,self)
	for room in rooms: room.seed+=1
	_check(stale._validate_early_round(early,career.live_faceit,12,3,true).is_empty(),"changed seeds invalidate work")
	_check(stale.simulators.is_empty() and stale._restoring_ids.is_empty() and stale._round_views.is_empty(),"rejected jobs leave no views")

func _mixed_early() -> void:
	if Live.Scheduler.capacity()<2: return
	var live:=Live.new()
	live.early_boot=true
	live.fuse_zero_round_boot=true
	live.balance_cpu_jobs=true
	live.round_worker_limit=3
	for warm in [0,1,5]:
		var rooms: Array=[]
		var boots:=7 if warm==0 else 2
		for i in warm+boots:
			var room:=_room(40+warm*10+i,3 if i<warm else 0,Match.ROUND_BALANCE_VERSION)
			rooms.append(room)
			if i<warm:
				live.engine(room)
				live._round_cost_us[room.id]=100+i
		var c:={"live_faceit":{"active":rooms},"_calendar_checkpoint_inflight":true}
		var before:=var_to_bytes(rooms)
		live.begin_segment_round(c,9,3)
		var early:=live._early_round
		_check(not early.is_empty(),"mixed submission")
		if early.is_empty(): return
		await Live.Scheduler.finish_cooperative(early.handle,self)
		var accepted:=live._validate_early_round(early,c.live_faceit,9,3,true)
		live._early_round={}
		_check(accepted.size()==early.rooms.size() and var_to_bytes(rooms)==before,"every mixed slot joined without publication")
		for room in rooms:
			if not accepted.has(room.id): continue
			var reference:=Live.new().engine(room)
			reference.play_round()
			_check(var_to_bytes(_state(reference))==var_to_bytes(_state(live.engine(room))),"mixed board and RNG")
			live._release_view(room.id)

func _check_band() -> void:
	var rows: Array=[]
	var entries:={}
	for i in 49:
		var id:="npc_%04d"%(100-i)
		rows.append({"id":id,"elo":1500+(i%9-4)*50})
		entries[id]={"since":1100+(i%5)*5,"until":1150 if i%7 else 1130}
	var band:=Live.LiveBand.prepare(rows,entries,1140,Live.Accounts.owner_id)
	_check(band!=null,"canonical queue uses index")
	if band==null: return
	for row in rows:
		for radius in [100,200,400,999999]:
			var expected:=Live.World.ranked_candidate_pool({},rows,[],[row],row.elo,radius,1140,[],[],entries)
			_check(band.pool(row,radius,0)==expected,"two-sided radius and tied Elo order")
	var survivors:=rows
	for pass_index in 3:
		var selected:=survivors.slice(0,10)
		var left:=survivors.slice(10)
		for p in selected: entries.erase(p.id)
		_check(band.consume(selected,left,entries),"accepted room updates the index")
		_check(not band.covers(survivors,entries,1140,selected[0]),"old list invalidated")
		_check(not band.covers(left,entries,1140,selected[0]),"consumed anchor invalidated")
		for row in left:
			_check(band.covers(left,entries,1140,row),"surviving anchor is still indexed")
			for radius in [100,200,400,999999]:
				var expected:=Live.World.ranked_candidate_pool({},left,[],[row],row.elo,radius,1140,[],[],entries)
				_check(band.pool(row,radius,0)==expected,"stable order after accepted invitation")
				var narrow:=band.pool(row,radius,9)
				_check(narrow==expected or (narrow.is_empty() and expected.size()<9),"prefix cannot reject a viable pool")
		survivors=left
	_check(not band.consume([],survivors,entries.duplicate()),"queue replacement invalidates the index")
	_check(not band.consume([],survivors.slice(1),entries),"unexplained removal invalidates the index")
	rows[1].elo=1400.5
	_check(Live.LiveBand.prepare(rows,entries,1140,Live.Accounts.owner_id)==null,"fractional Elo falls back")

func _check_members() -> void:
	var active: Array=[_room(1,0,Match.ROUND_BALANCE_VERSION),_room(2,0,Match.ROUND_BALANCE_VERSION)]
	var c:={"live_faceit":{"active":active}}
	var native:=ClassDB.class_exists(&"NRNativeCoreV1")
	if native and not ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_live_members_v1"):
		_check(false,"native membership method is registered")
		return
	for id in ["npc_0000","npc_alt_0011_1","npc_alt_0028_4","npc_alt_ёж_2","npc_alt__1","npc_alt_1_2_3","you","a".repeat(300),null,42]:
		active[0].lobby.ours[0].id=id
		var expected_owners:={"other":true}
		var expected:=Live.World._scan_live_members(c,null,expected_owners)
		var owners:={"other":true}
		var current:=Live.World.live_busy_ids(c,owners)
		_check(var_to_bytes([current,owners])==var_to_bytes([expected,expected_owners]),"owner and account order %s"%str(id))
		if native:
			var sets: Dictionary=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_live_members_v1",active)
			_check(sets.is_empty()==(not id is String or len(str(id))>255),"native membership guard")
	active[0].lobby.ours.pop_front()
	var owners: Dictionary={}
	var expected_owners: Dictionary={}
	var expected:=Live.World._scan_live_members(c,null,expected_owners)
	_check(Live.World.live_busy_ids(c,owners)==expected and owners==expected_owners,"partial restored room falls back")
	if native:
		_check(ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_live_members_v1",active).is_empty(),"partial native result discarded")

func _check_growth() -> void:
	var room:=_room(22,0,Match.ROUND_BALANCE_VERSION)
	var scalar: Array=room.lobby.ours+room.lobby.theirs
	var grouped:=scalar.duplicate(true)
	var board: Array=[]
	for i in 10:
		board.append({"role":scalar[i].preferred_role,"rating":0.32+i*0.17})
	# Include exhausted daily budgets, overflow, the following day and an
	# earlier settlement. No invented outcomes are submitted to a career.
	for day in [DAY,DAY,DAY,DAY,DAY,DAY,DAY,DAY,DAY,DAY,DAY,DAY+1,DAY]:
		for i in 10:
			Attributes.practice(scalar[i],"MIRAGE",board[i].role,board[i].rating,true,"FACEIT",31,day)
		Attributes.practice_live_batch(grouped,board,"MIRAGE",31,day)
		_check(var_to_bytes(scalar)==var_to_bytes(grouped),"ordered growth, caps, diary and budget on day %d"%day)
