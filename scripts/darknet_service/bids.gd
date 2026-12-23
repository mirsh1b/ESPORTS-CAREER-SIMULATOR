extends "res://scripts/darknet_service/common.gd"

const Orders = preload("res://scripts/darknet_service/orders.gd")
const Workers = preload("res://scripts/darknet_service/workers.gd")

static func bid_capacity(curve: Array,day: int,due: int,distance: int=1000,npc: bool=false) -> int:
	var days:=maxi(0,due-day+1)
	var capacity:=Policy.projected_capacity(curve,days)
	if npc and capacity>=0:
		return mini(capacity,days*Policy.planned_map_capacity(1440,Policy.daily_work_minutes(distance)))
	return capacity

# A catalog entry is not the same as an executor able to accept a loan.
# Both views and matching use these same non-quote availability gates.
static func worker_market_open(c: Dictionary,p: Dictionary,alias_count: int) -> bool:
	var id := str(p.get("id",""))
	var s: Dictionary = c.get("darknet_service",{})
	var human: Dictionary = s.get("active",{})
	if id.is_empty() or bool(p.get("faceit_no_account",false)) or float(p.get("condition",{}).get("fatigue",0.0))>=55.0: return false
	if s.get("npc_active",{}).has(id) or s.get("npc_clients",{}).has(id) or s.get("npc_helpers",{}).has(id) or s.get("posted_clients",{}).has(id): return false
	if id in [str(human.get("client","")),str(human.get("helper",""))]: return false
	return alias_count+1<Accounts.LIMIT and not Wallet.wallet(c,id).is_empty() and not Trade.busy(c,id)

static func _could_quote(worker: Dictionary,job: Dictionary,day: int) -> bool:
	if str(worker["id"])==str(job["client"]) or int(worker["claimed"])<int(job["target"])+100: return false
	var base := order_base(job)
	for flexible in [false,true]:
		var quote := Policy.contract_terms(base,int(worker["tariff"]),job,day,bool(flexible))
		if not quote.is_empty() and int(quote["quote"])<=int(job["price"]): return true
	return false

# The NPC market and the player use exactly the same available worker pool.
static func _market_pool(c: Dictionary,day: int,occupied: Dictionary,only_job: Dictionary={},market_jobs: Array=[]) -> Dictionary:
	var s:=state(c)
	var network: Dictionary=Work.customer_network(s,str(only_job["client"])) if not only_job.is_empty() else {}
	var human: Dictionary=s["active"]
	var workers: Array=[]
	var helpers: Array=[]
	var referrals: Dictionary={}
	var aliases := Accounts.aliases_by_owner(c)
	for job in s["posted"].values():
		for preferred in Business.priority_workers(job,day):
			if preferred=="you": continue
			var tokens: Array=referrals.get(preferred,[])
			tokens.append(str(job["id"]))
			referrals[preferred]=tokens
	for p in c.get("faceit_players",[]):
		var id := str(p.get("id",""))
		if occupied.has(id) or s["npc_active"].has(id) or s["npc_clients"].has(id) or s["npc_helpers"].has(id) or s["posted_clients"].has(id): continue
		if id in [str(human.get("client","")),str(human.get("helper",""))] or float(p.get("condition",{}).get("fatigue",0.0))>=55.0: continue
		# Cheap candidate list; helper_allowed performs full validation only
		# on known teammates. A helper does not need a free rental slot.
		var willing:=Workers.worker_allowed(c,p,day)
		if not bool(p.get("faceit_no_account",false)): helpers.append({"id":id,"elo":int(p.get("elo",650)),"worker":willing})
		var referral_only:=not willing and referrals.has(id) and Workers.worker_allowed(c,p,day,true)
		if (not willing and not referral_only) or not worker_market_open(c,p,aliases.get(id,[]).size()): continue
		var profile := Workers.public_worker(c,p,int(p.get("elo",650)))
		var verified: Dictionary=s["reputation"].get(id,{})
		var worker:={"id":id,"referral_only":referrals.get(id,[]) if referral_only else [],"claimed":profile["claimed"],"tariff":profile["tariff"],"rating":rating(s,id),"verified_done":int(verified.get("done",0)),"verified_failed":int(verified.get("failed",0)),"tier":worker_tier(c,p),"fatigue":float(p.get("condition",{}).get("fatigue",0.0)),"available":int(Market.funds(c,id)["available"]),"customers":Work.profile(s,id).get("customers",{}),"evidence":Business.evidence(s,id)}
		# For one interactive order, skip the 29-day schedule of a worker
		# whose quotes are both invalid even with unconstrained capacity.
		if not only_job.is_empty() and _bid_rows([worker],only_job,day,network).is_empty(): continue
		# Do not forecast a month of schedules for a price/ELO mismatch.
		# This is only a conservative prefilter; normal bid selection is unchanged.
		if not market_jobs.is_empty() and not market_jobs.any(func(job): return _could_quote(worker,job,day)): continue
		worker["capacity_by_budget"]=Orders.npc_capacity_curves(c,p,day)
		workers.append(worker)
	return {"workers":workers,"helpers":helpers}

static func ranked_bids(workers: Array,job: Dictionary,day: int=-1,market: Dictionary={}) -> Array:
	if not Policy.is_boost(job): return []
	var today:=int(job.get("created",1)) if day<0 else day
	var network:=Work.customer_network(market,str(job["client"])) if not market.is_empty() else {}
	var result:=_bid_rows(workers,job,today,network)
	_sort_bids(result)
	return result

# Only detached worker/offer/network data may enter the shared pool.
# Financial and identity writes remain with the ordered market coordinator.
static func ranked_bids_cooperative(workers: Array,job: Dictionary,day: int,market: Dictionary,tree: SceneTree) -> Array:
	if tree==null or workers.size()<12 or Scheduler.capacity()<2 or OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return ranked_bids(workers,job,day,market)
	if not Policy.is_boost(job): return []
	var today:=int(job.get("created",1)) if day<0 else day
	var network: Dictionary=Work.customer_network(market,str(job["client"])).duplicate(true) if not market.is_empty() else {}
	var offer:=job.duplicate(true)
	var snapshots:=workers.duplicate(true)
	var chunks:=mini(Scheduler.capacity(),ceili(float(snapshots.size())/6.0))
	var stride:=ceili(float(snapshots.size())/float(chunks))
	var results: Array=[]
	results.resize(chunks)
	var lock:=Mutex.new()
	var calculate:=func(index: int):
		var first:=index*stride
		var rows:=_bid_rows(snapshots.slice(first,mini(first+stride,snapshots.size())),offer,today,network)
		lock.lock()
		results[index]=rows
		lock.unlock()
	await Scheduler.run_cooperative(calculate,chunks,chunks,tree,Scheduler.WORLD,"Independent economy bid forecasts")
	var result: Array=[]
	for index in range(chunks):
		if results[index] is Array:
			result.append_array(results[index])
		else:
			var first:=index*stride
			result.append_array(_bid_rows(snapshots.slice(first,mini(first+stride,snapshots.size())),offer,today,network))
	_sort_bids(result)
	return result

static func _bid_rows(workers: Array,job: Dictionary,today: int,network: Dictionary) -> Array:
	var result: Array=[]
	var base:=order_base(job)
	var distance:=Terms.distance(job)
	var daily_budget:=Policy.daily_work_minutes(distance)
	for worker in workers:
		var id:=str(worker["id"])
		if id==str(job["client"]) or not Business.priority_allows(job,id,today): continue
		var referral: Variant=worker.get("referral_only",[])
		if referral is Array and not referral.is_empty() and not str(job["id"]) in referral: continue
		if referral is String and not referral.is_empty() and referral!=str(job["id"]): continue
		var personal:=Work.network_signal(network,id)
		var needed:=0
		var curve: Array=[]
		var forecast_inputs_ready:=false
		var modes: Array=[bool(worker["chosen_mode"])] if worker.has("chosen_mode") else [false,true]
		for flexible in modes:
			var terms:=Policy.contract_terms(base,int(worker["tariff"]),job,today,bool(flexible))
			if terms.is_empty(): continue
			var row: Dictionary=worker.duplicate()
			row.merge(terms,true)
			var score:=_bid(row,job,personal)
			if score<0: continue
			# Rejected quotes never need capacity work; both accepted variants
			# share the same distance and worker-specific forecast inputs.
			if not forecast_inputs_ready:
				needed=Policy.estimated_maps(job,int(worker.get("claimed",650)))
				curve=worker.get("capacity_by_budget",{}).get(daily_budget,worker.get("capacity_curve",[]))
				forecast_inputs_ready=true
			var capacity:=bid_capacity(curve,today,int(row["due"]),distance,id!="you")
			if str(worker["id"])!="you" and capacity>=0 and capacity==0: continue
			var estimate:=Business.forecast(job,int(worker.get("claimed",650)),capacity,int(row["due"])-today+1,worker.get("evidence",{}))
			row["completion_forecast"]=estimate
			row["estimated_maps"]=needed
			row["scheduled_maps"]=capacity
			row["score"]=score-0.8*float(row["extra_days"])-Policy.schedule_penalty(ceili(float(needed)*1.25),capacity)+float(maxi(0,int(estimate["percent"])))*1.2
			var link: Dictionary=worker.get("customers",{}).get(str(job["client"]),{})
			row["previous_successes"]=int(personal.get("done",link.get("done",0)))
			row["previous_failures"]=int(personal.get("failed",link.get("failed",0)))
			row["relationship"]=str(personal.get("kind","UNKNOWN"))
			# Source identity stays internal; the customer UI shows only the
			# existence of a recommendation, not another worker's private links.
			result.append(row)
	return result

static func _sort_bids(result: Array) -> void:
	result.sort_custom(func(a,b):
		if a["score"]!=b["score"]: return float(a["score"])>float(b["score"])
		if a["id"]!=b["id"]: return str(a["id"])<str(b["id"])
		return not bool(a["flexible"]) and bool(b["flexible"]))

static func customer_bids(c: Dictionary,pool: Dictionary={}) -> Array:
	var job:=customer_order(c)
	var day:=int(c.get("day",1))
	if job.is_empty() or not str(job.get("executor","")).is_empty() or not Orders._valid_post(c,job,day) or state(c)["npc_active"].size()>=NPC_CAP or Trade.busy(c,"you"): return []
	var available:=_market_pool(c,day,{}) if pool.is_empty() else pool
	# Limit distinct executors, not quote variants. Show both terms for each
	# selected candidate instead of filling the shortlist with duplicate names.
	var ordered:=ranked_bids(available["workers"],job,day,state(c))
	var selected: Dictionary={}
	for bid in ordered:
		var id:=str(bid["id"])
		if not selected.has(id) and selected.size()<6: selected[id]=true
	return ordered.filter(func(bid):return selected.has(str(bid["id"])))

static func _bid(worker: Dictionary,job: Dictionary,personal: Dictionary={}) -> float:
	var score:=Policy.bid(int(worker.get("claimed",0)),int(worker["rating"]),int(worker.get("tariff",100)),str(worker["tier"]),float(worker.get("fatigue",0)),int(job["price"]),order_base(job),int(job["target"]),str(job["kind"]),str(job["id"]),str(worker["id"]))
	var loyal:=55.0 if str(job.get("preferred_worker",""))==str(worker.get("id","")) and not str(worker.get("id","")).is_empty() else 0.0
	var kind:=str(personal.get("kind","UNKNOWN"))
	var affinity:=Work.affinity(worker.get("customers",{}),str(job.get("client",""))) if kind=="UNKNOWN" else float(personal.get("score",0))
	if kind=="DISTRUST": loyal=0.0
	return maxf(0.0,score+loyal+affinity) if score>=0 else score
