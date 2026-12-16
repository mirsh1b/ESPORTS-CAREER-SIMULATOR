extends SceneTree
# Production-model preflight. Synthetic career, no gameplay or real saves.
# Optional "capacity-ab" loads an original Service/Work pair staged separately
# by the benchmark runner; the ordinary regression fixture needs no shadows.
const Service = preload("res://scripts/darknet_service.gd")
const Work = preload("res://scripts/darknet_work_history.gd")
const Shift = preload("res://scripts/darknet_shift_plan.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const LifeTime = preload("res://scripts/life_activity_time.gd")
const Data = preload("res://scripts/game_data.gd")
const Trade = preload("res://scripts/darknet_trade.gd")
const Policy = preload("res://scripts/darknet_worker_policy.gd")

const DAY := 30
const BUDGETS := [240,360,450,540]
const SHADOW := "res://tests/_capacity_ab_original_service.gd"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not _quantization() or not _production_curves():
		push_error("AnyELO capacity fixture did not finish its regression checks.")
		quit(1)
		return
	if "capacity-ab" in OS.get_cmdline_user_args() and not _compare():
		push_error("AnyELO capacity fixture did not finish its matched A/B checks.")
		quit(1)
		return
	print("PASS: AnyELO capacity grid and production quotes.")
	quit()

func _quantization() -> bool:
	assert(Shift.map_capacity_in_windows([Vector2i(599,690)])==1)
	assert(Shift.map_capacity_in_windows([Vector2i(601,690)])==0)
	assert(Shift.map_capacity_in_windows([Vector2i(600,645),Vector2i(645,690)])==1)
	assert(Shift.map_capacity_in_windows([Vector2i(600,645),Vector2i(646,691)])==0)
	for slice in range(96):
		var midnight := slice%2==0
		var today := Vector2i(1080+slice,300) if midnight else Vector2i(375+slice,1365-slice)
		var prev := Vector2i(1080,225+slice) if slice%3==0 else Vector2i(390,1050)
		var blocked := [Vector2i(130+slice,231+slice),Vector2i(543,590+slice),Vector2i(1030+slice,1075+slice),Vector2i(1320,1365)]
		var spans := Shift.windows(today,prev,1 if slice%3==1 else DAY,slice*13-30,blocked)
		var slots := Shift.slots_in_windows(spans)
		for budget in [-10,0,89,90,179,180,240,359,450,540,2000]:
			assert(Shift.map_capacity_in_windows(spans,int(budget))==Shift.map_capacity(slots,[],false,int(budget)),
				"Quantized slot mismatch at slice %d, budget %d" % [slice,budget])
	return true

func _career() -> Dictionary:
	var c := Data.fresh_career()
	c["day"]=DAY
	c["calendar"]={"minute":601}
	c["pro_career"]={"balance":3000}
	c["skin_market"]={"npc":{}}
	var workers: Dictionary=Service.state(c)["worker_lifecycle"]
	for i in range(36):
		var id := "npc_%04d" % (9420+i)
		var start := LifeTime.stamp(DAY,644+i%28)
		var p := {"id":id,"name":"Fixture %d"%i,"elo":2410+i*5,"skill":65.0,
			"npc_category":"GRINDER" if i%3==0 else "",
			"development":{"age":19+i%17},"condition":{"fatigue":0.0},
			"life_intervals":[{"start":start,"end":start+45+i%55,"kind":"TRAINING"}]}
		c["faceit_players"].append(p)
		c["skin_market"]["npc"][id]={"balance":220,"reserve":70}
		workers[id]={"phase":"ACTIVE","professional":true,"since":1}
	# A legacy team plan has an observable lazy member-index write. Both
	# production versions must visit the same forecast days and preserve it.
	c["team_life"]={"plan":{"day":DAY+4,"settled":false,"sessions":[{"teams":[{"ids":["npc_9420","npc_9425"]}],
		"kind":"SCRIM","start":950,"duration":100}]}}
	var uid := Trade.slot_uid(c,"you","main")
	if uid.is_empty() or not Service.post_customer(c,uid,int(c["elo"])+75,DAY,115,true): return {}
	return c

func _reference_curves(c: Dictionary,person: Dictionary) -> Dictionary:
	var p:=person.duplicate()
	for key in ["npc_activity","condition"]:
		if p.get(key) is Dictionary: p[key]=p[key].duplicate(true)
	var result: Dictionary={}
	for budget in BUDGETS: result[budget]=[0]
	for offset in range(29):
		var slots:=Work._slots(p,DAY+offset,c,601 if offset==0 else 0)
		var possible:=Shift.map_capacity(slots,[],false,540)
		for budget in BUDGETS:
			result[budget].append(int(result[budget][-1])+mini(possible,Policy.planned_map_capacity(budget,budget)))
	return result

func _production_curves() -> bool:
	var c := _career()
	assert(not c.is_empty(),"Fixture must post a valid customer order")
	var old_save := c.duplicate(true)
	for i in range(6):
		var p: Dictionary=c["faceit_players"][i]
		assert(Service.npc_capacity_curves(c,p,DAY)==_reference_curves(old_save,p))
	assert(var_to_bytes(c)==var_to_bytes(old_save),"Forecast must have the same legacy-only side effects byte-for-byte")
	var view := Service.customer_bids(c)
	assert(not view.is_empty(),"The ordinary customer entry point must produce bids")
	assert(c["team_life"]["plan"].has("by_person"),"Legacy practice index should still be built")
	print("ANYELO_CAPACITY_CHECKPOINT ",JSON.stringify({"customer_quotes":view.size(),"forecasts_per_worker":29}))
	return true

func _catalog(c: Dictionary,model: Variant) -> Dictionary:
	var jobs: Array=[]
	for gap in [50,75,125,200,500]:
		var start:=1200
		var target:=start+int(gap)
		jobs.append({"id":"fixture_%s"%gap,"kind":"BOOST","client":"you","start":start,"target":target,
			"price":Service.price(start,target),"created":DAY,"search_deadline":DAY+1})
	jobs.append({"id":"fixture_unaffordable","kind":"BOOST","client":"you","start":1200,"target":1250,
		"price":0,"created":DAY,"search_deadline":DAY+1})
	var pool: Dictionary=model._market_pool(c,DAY,{}, {},jobs)
	var bids: Dictionary={}
	for job in jobs:
		bids[job["id"]]=model.ranked_bids(pool["workers"],job,DAY,model.state(c))
	return {"workers":pool["workers"],"helpers":pool["helpers"],"bids":bids}

func _view(model: Variant,seed: Dictionary) -> Dictionary:
	var c := seed.duplicate(true)
	var start := Time.get_ticks_usec()
	var result: Array=model.customer_bids(c)
	return {"time_us":Time.get_ticks_usec()-start,"rows":result,"save":c}

func _compare() -> bool:
	var original: Script=load(SHADOW)
	assert(original!=null and original.can_instantiate(),"Missing exact original Service/Work pair")
	var seed:=_career()
	assert(not seed.is_empty())
	var a_save:=seed.duplicate(true)
	var b_save:=seed.duplicate(true)
	var a:=_catalog(a_save,original)
	var b:=_catalog(b_save,Service)
	assert(a==b and var_to_bytes(a_save)==var_to_bytes(b_save),"Complete applicant order, rows, quotes, and save bytes must not change")
	for worker in a["workers"]:
		for budget in BUDGETS: assert(worker["capacity_by_budget"][budget].size()==30)
	assert(not a["workers"].is_empty() and not a["bids"]["fixture_50"].is_empty())
	assert(not a["bids"]["fixture_500"].is_empty() and a["bids"]["fixture_unaffordable"].is_empty())
	# Prime both real endpoints; alternate their timed order. Copying saves
	# and checking parity are deliberately outside each measurement.
	Activity.clear_runtime_memos()
	var cold_a:=_view(original,seed)
	Activity.clear_runtime_memos()
	var cold_b:=_view(Service,seed)
	assert(cold_a["rows"]==cold_b["rows"] and var_to_bytes(cold_a["save"])==var_to_bytes(cold_b["save"]))
	assert(not cold_b["rows"].is_empty())
	var old_us: Array=[]
	var new_us: Array=[]
	for i in range(20):
		var x: Dictionary
		var y: Dictionary
		if i%2==0:
			x=_view(original,seed)
			y=_view(Service,seed)
		else:
			y=_view(Service,seed)
			x=_view(original,seed)
		assert(x["rows"]==y["rows"] and var_to_bytes(x["save"])==var_to_bytes(y["save"]))
		old_us.append(x["time_us"])
		new_us.append(y["time_us"])
	print("ANYELO_CAPACITY_AB ",JSON.stringify({"cold_old_us":cold_a["time_us"],"cold_new_us":cold_b["time_us"],
		"old_us":old_us,"new_us":new_us,"workers":a["workers"].size(),"quotes":cold_b["rows"].size()}))
	return true
