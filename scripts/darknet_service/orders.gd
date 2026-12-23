extends "res://scripts/darknet_service/common.gd"

static func proposals(c: Dictionary, limit: int = MAX_OFFERS, at_day: int = -1, demand_scale: int = 100, direct_tariff: int = 0) -> Array:
	var result: Array = []
	var scale := clampi(demand_scale,100,150)
	var ceiling := roundi(150.0*float(scale)/100.0)
	var dialogue = load("res://scripts/social_dialogue.gd")
	var day := int(c.get("day", 1)) if at_day<0 else at_day
	var week := floori(float(day-1)/7.0)
	var s := state(c)
	var direct := direct_tariff>0
	var current := player_claimed_elo(c)
	var history: Array = s["history"] + s["npc_history"]
	var recent := {}
	for h in history:
		if day-int(h.get("closed", 0)) < 28: recent[str(h.get("client", ""))] = true
	for p in c.get("faceit_players", []):
		var id := str(p.get("id", ""))
		var roll := posmod(hash([day,id,"direct"]),1000) if direct else posmod(hash(id+"/service/"+str(week)), 1000)
		var memory:=Work.customer(s,id)
		var retry_blocked:=day<int(memory.get("next_day",0)) if not memory.is_empty() else recent.has(id)
		if roll>=ceiling or retry_blocked or s["posted_clients"].has(id) or s["npc_clients"].has(id) or s["npc_active"].has(id) or s["npc_helpers"].has(id) or bool(p.get("faceit_no_account", false)): continue
		var available:=int(Market.funds(c,id)["available"])
		var spending_limit:=floori(float(available)*0.65)
		# Even the cheapest legal order needs real cash beyond the reserve.
		if spending_limit<Terms.quote(400,400+Terms.MIN_ORDER_ELO): continue
		var history_rows: Array=p.get("history",[])
		var losses:=0
		var gain:=0
		for h in history_rows.slice(maxi(0,history_rows.size()-8)):
			if not bool(h.get("won",true)): losses+=1
			gain+=int(h.get("elo_delta",0))
		var traits: Dictionary=dialogue.traits(id)
		var ambition:=float(traits.get("ambition",50))
		var repeat:=Business.repeat_priority(memory,day)
		if direct and repeat>0: continue
		var threshold:=Policy.customer_interest(ambition,losses,maxi(Work.repeat_interest(memory),repeat))
		if roll>=mini(ceiling,roundi(float(threshold)*Work.demand(day)*float(scale)/10000.0)): continue
		if not Trade.eligible(c,id,day) or Trade.busy(c,id) or not Accounts.aliases_for(c,id).is_empty(): continue
		var uid := Trade.slot_uid(c,id,id)
		if uid.is_empty() or Trade.state(c)["listings"].has(uid): continue
		var a := Trade.find(c,id,uid)
		if a.is_empty() or a["locked"]: continue
		var start := int(a["data"].get("elo",650))
		if start<400 or start>=4900: continue
		var sizes: Array=[50,50,75,75,75,125,125,200]
		var size := int(sizes[posmod(hash(id+"/size/"+str(week)),sizes.size())])
		if repeat>0: size=Business.repeat_size(memory,size)
		var target := mini(5000,start+size)
		var reason:="REPEAT" if repeat>0 else "LOSSES" if losses>=5 else ("STALLED" if history_rows.size()>=6 and gain<=0 else ("AMBITION" if ambition>=65 else ("HIGH_ELO" if roll%2==0 else "IMPRESS")))
		for boundary in [500,750,900,1050,1200,1350,1530,1750,2000]:
			if boundary>start and boundary-start<=100:
				target=maxi(start+Terms.MIN_ORDER_ELO,boundary+5)
				if reason!="REPEAT": reason="LEVEL"
				break
		# Real disposable cash determines how many points the NPC can buy.
		# Keep a meaningful reserve, but let NPCs participate in the market.
		# Expensive high-rating steps still require genuinely wealthy customers.
		if direct:
			target=mini(target,current-100)
			if target-start<Terms.MIN_ORDER_ELO: continue
		var cost := price(start,target)
		while target-start>Terms.MIN_ORDER_ELO and Policy.quote(cost,maxi(100,direct_tariff))>spending_limit:
			target=maxi(start+Terms.MIN_ORDER_ELO,target-25)
			cost=price(start,target)
		if cost<=0 or Policy.quote(cost,maxi(100,direct_tariff))>spending_limit: continue
		var term := Policy.standard_days(target-start)
		var token := ("service/%s/%s/%d/%d/%d/%d" % [id,uid,week,start,target,cost]).sha256_text().substr(0,20)
		result.append({"id":token,"client":id,"uid":uid,"start":start,"target":target,"price":cost,"term":term,"reason":reason,"kind":"BOOST","preferred_worker":str(memory.get("preferred","")),"repeat_priority":repeat})
	# Prefer jobs close to the player's current competitive ability, not just roster order.
	if at_day<0:
		result.sort_custom(func(a,b): return absi(int(a["start"])-current)<absi(int(b["start"])-current) if absi(int(a["start"])-current)!=absi(int(b["start"])-current) else str(a["id"])<str(b["id"]))
	else:
		var prefer_repeat:=posmod(day,3)!=0
		result.sort_custom(func(a,b):return int(a.get("repeat_priority",0))>int(b.get("repeat_priority",0)) if prefer_repeat and int(a.get("repeat_priority",0))!=int(b.get("repeat_priority",0)) else hash(str(a["id"])+str(day))<hash(str(b["id"])+str(day)))
	return result.slice(0,limit)

# A posted order owns a single escrow; the two executor paths consume it.
# All identifiers refer to actual career accounts and wallets.
static func post(c: Dictionary,offer: Dictionary,day: int,direct: bool=false) -> bool:
	var s:=state(c)
	var client:=str(offer.get("client",""))
	var uid:=str(offer.get("uid",""))
	var id:=str(offer.get("id",""))
	if id.is_empty() or uid.is_empty() or s["posted"].size()>=MAX_OFFERS or s["posted"].has(id) or s["posted_clients"].has(client) or s["posted_uids"].has(uid): return false
	if not Trade.eligible(c,client,day) or Trade.busy(c,client) or (client=="you" and not s["active"].is_empty()): return false
	var a:=Trade.find(c,client,uid)
	var wallet:=Wallet.wallet(c,client)
	var start:=int(offer.get("start",0))
	var target:=int(offer.get("target",0))
	var kind:=str(offer.get("kind",""))
	var base:=price(start,target)
	var percent:=int(offer.get("budget_percent",100))
	if percent<60 or percent>130: return false
	var cost:=Policy.quote(base,percent)
	if a.is_empty() or a["locked"] or not Trade.can_transfer(c,client,a) or Trade.state(c)["listings"].has(uid) or wallet.is_empty(): return false
	if int(a["data"]["elo"])!=start or cost<=0 or int(offer.get("price",0))!=base or int(Market.funds(c,client)["available"])<cost: return false
	if kind!="BOOST" or not Terms.valid_new_order(start,target): return false
	var row:=offer.duplicate(true)
	var search_until:=day+Policy.search_days(target-start)
	row.merge({"price":cost,"base_price":base,"tariff_version":Terms.TARIFF_VERSION,"budget_percent":percent,"escrow":cost,"reserved":true,"created":day,"term":Policy.work_term(offer),"search_deadline":search_until,"deadline":search_until,"player_priority_until":day if client!="you" else 0},true)
	# Derive priority only from current private customer memory.
	row.erase("preferred_worker")
	row.erase("preferred_until")
	row.erase("circle_workers")
	var memory:=Work.customer(s,client)
	var preferred:=str(memory.get("preferred",""))
	if direct:
		row["preferred_worker"]="you"
		row["preferred_until"]=day+2
		row["player_priority_until"]=day+1
		row.erase("circle_workers")
	elif str(row.get("reason",""))=="REPEAT" and Business.repeat_priority(memory,day)>0 and not preferred.is_empty() and preferred!=client:
		row["preferred_worker"]=preferred
		row["preferred_until"]=day+1
		row["circle_workers"]=Work.customer_network(s,client)["circle"]
	if not Ledger.reserve(s,wallet,row): return false
	s["posted_initialized"]=true
	if client!="you":
		var activity := _market_activity(s,day)
		activity["npc_posted"]=int(activity.get("npc_posted",0))+1
		if int(activity.get("day",0))==day: activity["posted_today"]=int(activity.get("posted_today",0))+1
	return true

# Counters begin at the market update, not by guessing from retained history.
static func _market_activity(s: Dictionary,day: int) -> Dictionary:
	var a: Dictionary = s.get("market_activity_v2",{}) if s.get("market_activity_v2") is Dictionary else {}
	if day>int(a.get("day",0)):
		a["day"]=day
		a["posted_today"]=0
		a["competing_today"]=0
		a["assigned_today"]=0
	s["market_activity_v2"]=a
	return a

static func _consume(c: Dictionary,offer: Dictionary) -> void:
	var s:=state(c)
	Ledger.consume(s,str(offer["id"]))

static func _invalid_post_reason(c: Dictionary,row: Dictionary,day: int) -> String:
	if not Ledger.posted_valid(state(c),str(row.get("id",""))): return "ESCROW_DISPUTED"
	if not Policy.is_boost(row): return "SERVICE_REMOVED"
	var client:=str(row["client"])
	if day>int(row.get("search_deadline",row["deadline"])): return "SEARCH_EXPIRED"
	if not Trade.eligible(c,client,day): return "CUSTOMER_UNAVAILABLE"
	var a:=Trade.find(c,client,str(row["uid"]))
	if a.is_empty() or bool(a["locked"]) or Trade.state(c)["listings"].has(row["uid"]) or not Trade.can_transfer(c,client,a): return "ACCOUNT_UNAVAILABLE"
	if int(a["data"]["elo"])!=int(row["start"]): return "ACCOUNT_CHANGED"
	return ""

# A customer may continue playing while looking for an executor. Keep the
# original target and search deadline; never silently increase a human budget.
static func reprice_post(c: Dictionary,id: String,day: int) -> bool:
	var s:=state(c)
	var row: Dictionary=s["posted"].get(id,{})
	if row.is_empty() or _invalid_post_reason(c,row,day)!="ACCOUNT_CHANGED": return false
	var client:=str(row["client"])
	var a:=Trade.find(c,client,str(row["uid"]))
	var start:=int(a["data"]["elo"])
	var target:=int(row["target"])
	if not Policy.is_boost(row) or start>=target or target-start>Terms.MAX_ORDER_ELO: return false
	if order_tariff_version(row)>=Terms.WHOLE_DOLLAR_TARIFF_VERSION and not Terms.valid_new_order(start,target): return false
	var base:=Terms.quote(start,target,order_tariff_version(row))
	var cost:=Policy.quote(base,int(row.get("budget_percent",100)))
	if client=="you" and cost>int(row["escrow"]): return false
	if not Ledger.resize(s,Wallet.wallet(c,client),id,start,base,cost,int(Market.funds(c,client)["available"])): return false
	# The quoted work period may grow with the revised distance, never shrink.
	var revised: Dictionary=s["posted"][id]
	revised["term"]=Policy.work_term(revised)
	return true

static func _valid_post(c: Dictionary,row: Dictionary,day: int) -> bool:
	return _invalid_post_reason(c,row,day).is_empty()

# Lifetime counters survive bounded history and save/load, with no retroactive guesses.
static func track_outcome(s: Dictionary,row: Dictionary,worker: String) -> void:
	Business.record(s,row,worker)
	var all: Dictionary=s.get("outcome_diagnostics",{})
	var bucket:= "unassigned" if worker.is_empty() else ("player" if worker=="you" else "npc")
	var data: Dictionary=all.get(bucket,{"closed":0,"maps":0,"completed":0,"reasons":{},"forecast_orders":0,"forecast_maps":0})
	var reason:=Terms.failure_reason(row)
	row["failure_reason"]=reason
	data["closed"]=int(data["closed"])+1
	data["maps"]=int(data["maps"])+int(row.get("maps",0))
	if reason.is_empty():
		data["completed"]=int(data["completed"])+1
	else:
		var reasons: Dictionary=data["reasons"]
		reasons[reason]=int(reasons.get(reason,0))+1
	if row.has("estimated_maps"):
		data["forecast_orders"]=int(data["forecast_orders"])+1
		data["forecast_maps"]=int(data["forecast_maps"])+int(row["estimated_maps"])
	var samples: Dictionary=data.get("queue_samples",{})
	for reason_key in row.get("queue_samples",{}):
		samples[reason_key]=int(samples.get(reason_key,0))+int(row["queue_samples"][reason_key])
	data["queue_samples"]=samples
	var planner: Dictionary=data.get("planner_samples",{})
	for reason_key in row.get("planner_samples",{}):
		planner[reason_key]=int(planner.get(reason_key,0))+int(row["planner_samples"][reason_key])
	data["planner_samples"]=planner
	var duo_samples: Dictionary=data.get("duo_samples",{})
	for reason_key in row.get("duo_samples",{}):
		duo_samples[reason_key]=int(duo_samples.get(reason_key,0))+int(row["duo_samples"][reason_key])
	data["duo_samples"]=duo_samples
	var bands: Dictionary=data.get("distance_bands",{})
	var band:=Policy.distance_band(Terms.distance(row))
	var totals: Dictionary=bands.get(band,{"closed":0,"completed":0,"failed":0,"maps":0,"elapsed_days":0})
	totals["closed"]=int(totals["closed"])+1
	totals["completed"]=int(totals["completed"])+int(reason.is_empty())
	totals["failed"]=int(totals["failed"])+int(not reason.is_empty())
	totals["maps"]=int(totals["maps"])+int(row.get("maps",0))
	totals["elapsed_days"]=int(totals["elapsed_days"])+maxi(0,int(row.get("closed",0))-int(row.get("accepted",row.get("created",0))))
	bands[band]=totals
	data["distance_bands"]=bands
	all[bucket]=data
	s["outcome_diagnostics"]=all

static func refund_post(c: Dictionary,id: String,day: int,reason: String="CUSTOMER_CANCELLED") -> bool:
	var s:=state(c)
	if not Ledger.posted_valid(s,id): return false
	var row: Dictionary=s["posted"].get(id,{})
	if row.is_empty(): return false
	var wallet:=Wallet.wallet(c,str(row["client"]))
	if wallet.is_empty(): return false
	var cost:=int(row["escrow"])
	if Ledger.refund(s,wallet,id).is_empty(): return false
	var history:=row.duplicate(true)
	history.merge({"closed":day,"status":"UNASSIGNED","unassigned_reason":reason,"paid":0,"fee":0,"refund":cost,"final_elo":row["start"],"maps":0},true)
	track_outcome(s,history,"")
	if reason!="SERVICE_REMOVED": Work.note_customer(s,str(row["client"]),"",day,"UNASSIGNED")
	s["npc_history"].push_front(history)
	if s["npc_history"].size()>200: s["npc_history"].pop_back()
	return true

static func offers(c: Dictionary,limit: int=MAX_OFFERS,at_day: int=-1) -> Array:
	var s:=state(c)
	# Old careers/isolated callers retain the previous real-account proposals
	# until the first daily market update, then only funded postings are used.
	if not bool(s.get("posted_initialized",false)):
		return proposals(c,limit,at_day)
	var day:=int(c.get("day",1)) if at_day<0 else at_day
	var result: Array=[]
	for row in s["posted"].values():
		if not row is Dictionary or not Ledger.posted_valid(s,str(row.get("id",""))): continue
		if at_day<0 and row["client"]=="you": continue
		if _valid_post(c,row,day) and not Trade.busy(c,str(row["client"])): result.append(row.duplicate(true))
	var current:=player_claimed_elo(c)
	if at_day<0:
		result.sort_custom(func(a,b):
			var ad:=absi(int(a["start"])-current)
			var bd:=absi(int(b["start"])-current)
			return ad<bd if ad!=bd else str(a["id"])<str(b["id"]))
	else:
		result.sort_custom(func(a,b):return int(a["created"])<int(b["created"]) if int(a["created"])!=int(b["created"]) else str(a["id"])<str(b["id"]))
	return result.slice(0,limit)

static func post_customer(c: Dictionary,uid: String,target: int,day: int,budget_percent: int=100,manual: bool=false) -> bool:
	var a:=Trade.find(c,"you",uid)
	if a.is_empty() or not customer_order(c).is_empty(): return false
	var start:=int(a["data"]["elo"])
	var serial:=int(state(c).get("order_serial",0))+1
	var id:="customer_"+str(serial)
	var offer:={"id":id,"client":"you","uid":uid,"start":start,"target":target,"price":price(start,target),"term":Policy.standard_days(target-start),"kind":"BOOST","reason":"PLAYER","budget_percent":budget_percent,"manual_choice":manual}
	if not post(c,offer,day): return false
	state(c)["order_serial"]=serial
	return true

# Forecast actual free work windows; not a match entitlement or a quota.
# Future fatigue, fixture changes, queue delays and opponents can reduce it.
# The current day uses only the remaining clock time.
static func npc_capacity_curves(c: Dictionary,person: Dictionary,day: int,days: int=28) -> Dictionary:
	var p:=person.duplicate()
	for key in ["npc_activity","condition"]:
		if p.get(key) is Dictionary: p[key]=p[key].duplicate(true)
	var budgets: Array=[240,360,450,540]
	var result: Dictionary={}
	var budget_caps: Dictionary={}
	for budget in budgets:
		result[budget]=[0]
		budget_caps[budget]=Policy.planned_map_capacity(budget,budget)
	for offset in range(days+1):
		var at:=day+offset
		var minute:=int(c.get("calendar",{}).get("minute",0)) if offset==0 and at==int(c.get("day",0)) else 0
		var possible:=Work.solo_capacity(p,at,c,minute)
		for budget in budgets:
			var count:=mini(possible,int(budget_caps[budget]))
			result[budget].append(int(result[budget][-1])+count)
	return result

static func npc_capacity(c: Dictionary,person: Dictionary,day: int,days: int=28,distance: int=1000) -> Array:
	return npc_capacity_curves(c,person,day,days)[Policy.daily_work_minutes(distance)]

static func player_capacity(c: Dictionary,day: int,days: int=28) -> Array:
	var planner=load("res://scripts/career_planner.gd")
	var result: Array=[0]
	for offset in range(days+1):
		var plan: Dictionary=planner.plan(c,day+offset)
		var count:=int(plan.get("matches",0))
		if offset==0: count=maxi(0,count-int(c.get("calendar",{}).get("matches",0)))
		result.append(int(result[-1])+count)
	return result
