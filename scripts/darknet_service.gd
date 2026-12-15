extends RefCounted
# Offline fictional account service. A contract loans a real account and escrows
# existing NPC cash; ordinary ranked matches are the only source of progress.
const Trade = preload("res://scripts/darknet_trade.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const LinkConsent = preload("res://scripts/link_faceit_connections.gd")
const Terms = preload("res://scripts/darknet_service_terms.gd")
const Policy = preload("res://scripts/darknet_worker_policy.gd")
const Work = preload("res://scripts/darknet_work_history.gd")
const Shift = preload("res://scripts/darknet_shift_plan.gd")
const Business = preload("res://scripts/darknet_business.gd")
const Ledger = preload("res://scripts/darknet_order_ledger.gd")
const Duo = preload("res://scripts/darknet_duo.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const Market = preload("res://scripts/faceit_account_market.gd")
const Wallet = preload("res://scripts/faceit_registration.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Anti = preload("res://scripts/faceit_anticheat.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Memories = preload("res://scripts/career_memories.gd")
const BoosterRanking = preload("res://scripts/darknet_booster_ranking.gd")
const TERM := 21
const NPC_CAP := 12
const MAX_OFFERS := 20

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("darknet_service", {}) if c.get("darknet_service", {}) is Dictionary else {}
	if not s.get("active") is Dictionary: s["active"] = {}
	if not s.get("history") is Array: s["history"] = []
	for key in ["npc_active", "npc_clients", "reputation", "posted", "posted_clients", "posted_uids", "npc_helpers", "worker_lifecycle"]:
		if not s.get(key) is Dictionary: s[key] = {}
	if not s.get("npc_history") is Array: s["npc_history"] = []
	if not s.get("player_profile") is Dictionary: s["player_profile"] = {}
	for row in s["posted"].values():
		if row is Dictionary and str(row.get("client", "")) != "you" and not row.has("player_priority_until"):
			row["player_priority_until"] = int(row.get("created", c.get("day", 1)))
	for key in ["npc_paid", "npc_fees", "npc_completed", "npc_failed", "npc_accepted"]:
		if not s.has(key): s[key] = 0
	for key in ["earned", "fees", "completed", "cancelled", "work_maps", "work_rounds", "work_minutes"]:
		if not s.has(key): s[key] = 0
	Business.ensure(s,int(c.get("day",1)))
	c["darknet_service"] = s
	return s

# Public booster rating is self-reported; real contract progress still uses
# the borrowed account's live match history and ELO.
static func player_registered(c: Dictionary) -> bool:
	var s: Dictionary = c.get("darknet_service", {}) if c.get("darknet_service", {}) is Dictionary else {}
	var profile: Dictionary = s.get("player_profile", {}) if s.get("player_profile", {}) is Dictionary else {}
	return bool(profile.get("registered", false))

static func player_claimed_elo(c: Dictionary) -> int:
	var s: Dictionary = c.get("darknet_service", {}) if c.get("darknet_service", {}) is Dictionary else {}
	var profile: Dictionary = s.get("player_profile", {}) if s.get("player_profile", {}) is Dictionary else {}
	var actual := int(Accounts.primary(c, "elo", 650))
	return clampi(int(profile.get("claimed_elo", actual)) if bool(profile.get("registered", false)) else actual, 400, 5000)

# The form and the submit handler use the same eligibility checks.
static func registration_block(c: Dictionary) -> String:
	var s:=state(c)
	if not Accounts.has_account(c): return "Создай или купи аккаунт FACEIT."
	if not Accounts.signed_in(c): return "Войди в аккаунт FACEIT."
	if Accounts.session_busy(c): return "Сначала выйди из очереди или заверши матч FACEIT."
	if Moderation.banned(c,"you"): return "Дождись окончания блокировки FACEIT."
	if player_tier(c)=="T1": return "Контракт TIER 1 не позволяет работать бустером."
	if not s["active"].is_empty(): return "Сначала закрой действующий договор."
	if s["npc_helpers"].has("you"): return "Сначала заверши работу напарником."
	if Accounts.free_slots(c)==0: return "Освободи слот для временного аккаунта заказчика."
	return ""

static func player_can_register(c: Dictionary) -> bool:
	return registration_block(c).is_empty()

static func player_work_block(c: Dictionary) -> String:
	if not player_registered(c): return "Сначала создай профиль бустера."
	var reason:=registration_block(c)
	if not reason.is_empty(): return reason
	if not customer_order(c).is_empty(): return "Сначала заверши свой заказ на буст."
	return ""

static func player_can_work(c: Dictionary) -> bool:
	return player_work_block(c).is_empty()

const Handles = preload("res://scripts/darknet_handles.gd")

static func set_player_profile(c: Dictionary, claimed_elo: int, nickname: Variant=null) -> bool:
	if nickname!=null and (not nickname is String or not Handles.error(nickname).is_empty()): return false
	if claimed_elo < 400 or claimed_elo > 5000 or not player_can_register(c): return false
	var s := state(c)
	var profile: Dictionary = s.get("player_profile", {})
	var day := int(c.get("day", 1))
	if not profile.has("registered_day"): profile["registered_day"] = day
	profile["nickname"] = Handles.player(c) if nickname==null else str(nickname).strip_edges()
	profile["registered"] = true
	profile["claimed_elo"] = claimed_elo
	profile["updated_day"] = day
	s["player_profile"] = profile
	return true

static func price(start: int, target: int) -> int:
	return Terms.quote(start,target) if Terms.valid_new_order(start,target) else 0

static func order_tariff_version(job: Dictionary) -> int:
	# A funded pre-update posting has no version field and must keep v1.
	return int(job.get("tariff_version",Terms.LEGACY_TARIFF_VERSION)) if bool(job.get("reserved",false)) else Terms.TARIFF_VERSION

static func order_base(job: Dictionary) -> int:
	return Terms.quote(int(job["start"]),int(job["target"]),order_tariff_version(job))

static func proposals(c: Dictionary, limit: int = MAX_OFFERS, at_day: int = -1, demand_scale: int = 100) -> Array:
	var result: Array = []
	var scale := clampi(demand_scale,100,150)
	var ceiling := roundi(150.0*float(scale)/100.0)
	var dialogue = load("res://scripts/social_dialogue.gd")
	var day := int(c.get("day", 1)) if at_day<0 else at_day
	var week := floori(float(day-1)/7.0)
	var s := state(c)
	var history: Array = s["history"] + s["npc_history"]
	var recent := {}
	for h in history:
		if day-int(h.get("closed", 0)) < 28: recent[str(h.get("client", ""))] = true
	for p in c.get("faceit_players", []):
		var id := str(p.get("id", ""))
		var roll := posmod(hash(id+"/service/"+str(week)), 1000)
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
		var cost := price(start,target)
		while target-start>Terms.MIN_ORDER_ELO and cost>spending_limit:
			target=maxi(start+Terms.MIN_ORDER_ELO,target-25)
			cost=price(start,target)
		if cost<=0 or cost>spending_limit: continue
		var term := Policy.standard_days(target-start)
		var token := ("service/%s/%s/%d/%d/%d/%d" % [id,uid,week,start,target,cost]).sha256_text().substr(0,20)
		result.append({"id":token,"client":id,"uid":uid,"start":start,"target":target,"price":cost,"term":term,"reason":reason,"kind":"BOOST","preferred_worker":str(memory.get("preferred","")),"repeat_priority":repeat})
	# Prefer jobs close to the player's current competitive ability, not just roster order.
	var current := player_claimed_elo(c)
	if at_day<0:
		result.sort_custom(func(a,b): return absi(int(a["start"])-current)<absi(int(b["start"])-current) if absi(int(a["start"])-current)!=absi(int(b["start"])-current) else str(a["id"])<str(b["id"]))
	else:
		var prefer_repeat:=posmod(day,3)!=0
		result.sort_custom(func(a,b):return int(a.get("repeat_priority",0))>int(b.get("repeat_priority",0)) if prefer_repeat and int(a.get("repeat_priority",0))!=int(b.get("repeat_priority",0)) else hash(str(a["id"])+str(day))<hash(str(b["id"])+str(day)))
	return result.slice(0,limit)

# A posted order owns a single escrow; the two executor paths consume it.
# All identifiers refer to actual career accounts and wallets.
static func post(c: Dictionary,offer: Dictionary,day: int) -> bool:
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
	if str(row.get("reason",""))=="REPEAT" and Business.repeat_priority(memory,day)>0 and not preferred.is_empty() and preferred!=client:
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

static func customer_order(c: Dictionary) -> Dictionary:
	var s:=state(c)
	var executor:=str(s["npc_clients"].get("you",""))
	if not executor.is_empty(): return s["npc_active"].get(executor,{})
	return s["posted"].get(str(s["posted_clients"].get("you","")),{})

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

static func customer_action(c: Dictionary,kind: String,uid: String,target: int,persist: Callable,budget_percent: int=100,manual: bool=false,expected: Dictionary={}) -> bool:
	if not persist.is_valid() or Accounts.session_busy(c): return false
	# Never share a writable branch with an order, even a failed one. Only
	# the actual read-only career validator can reuse certified archives.
	var saver:=persist.get_object() as Node
	var staged: Dictionary=saver.call("transaction_snapshot",c) if _can_preview(c,persist) and saver.has_method("transaction_snapshot") else c.duplicate(true)
	var day:=int(c.get("day",1))
	var ok:=false
	if kind=="post":
		ok=post_customer(staged,uid,target,day,budget_percent,manual)
	elif kind=="choose":
		var job:=customer_order(staged)
		if not job.is_empty() and bool(job.get("manual_choice",false)) and str(job.get("executor","")).is_empty():
			var pool:=_market_pool(staged,day,{})
			for candidate in customer_bids(staged,pool):
				if str(candidate["id"])!=uid or bool(candidate["flexible"])!=(target==1): continue
				if not expected.is_empty() and (int(expected.get("quote",-1))!=int(candidate["quote"]) or int(expected.get("due",-1))!=int(candidate["due"])): continue
				ok=assign_npc(staged,job,uid,day,choose_helper(staged,job,uid,day,pool["helpers"],int(candidate["quote"])),bool(candidate["flexible"]))
				break
	elif kind in ["auto","manual"]:
		var job:=customer_order(staged)
		if not job.is_empty() and str(job.get("executor","")).is_empty() and _valid_post(staged,job,day):
			job["manual_choice"]=kind=="manual"
			ok=true
	elif kind in ["extend","decline_extension"]:
		var contract:=customer_order(staged)
		var executor:=str(contract.get("executor",""))
		if not executor.is_empty(): ok=extend_order(staged,contract,executor,day,kind=="extend")
	elif kind=="cancel":
		var s:=state(staged)
		var executor:=str(s["npc_clients"].get("you",""))
		ok=close_npc(staged,executor,day,true) if not executor.is_empty() else refund_post(staged,str(s["posted_clients"].get("you","")),day)
	if not ok or not bool(persist.call(staged)): return false
	c.clear()
	c.merge(staged)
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
		var slots:=Work._slots(p,at,c,minute)
		var possible:=Shift.map_capacity(slots,[],false,540)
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
		var willing:=worker_allowed(c,p,day)
		if not bool(p.get("faceit_no_account",false)): helpers.append({"id":id,"elo":int(p.get("elo",650)),"worker":willing})
		var referral_only:=not willing and referrals.has(id) and worker_allowed(c,p,day,true)
		if (not willing and not referral_only) or not worker_market_open(c,p,aliases.get(id,[]).size()): continue
		var profile := public_worker(c,p,int(p.get("elo",650)))
		var verified: Dictionary=s["reputation"].get(id,{})
		var worker:={"id":id,"referral_only":referrals.get(id,[]) if referral_only else [],"claimed":profile["claimed"],"tariff":profile["tariff"],"rating":rating(s,id),"verified_done":int(verified.get("done",0)),"verified_failed":int(verified.get("failed",0)),"tier":worker_tier(c,p),"fatigue":float(p.get("condition",{}).get("fatigue",0.0)),"available":int(Market.funds(c,id)["available"]),"customers":Work.profile(s,id).get("customers",{}),"evidence":Business.evidence(s,id)}
		# For one interactive order, skip the 29-day schedule of a worker
		# whose quotes are both invalid even with unconstrained capacity.
		if not only_job.is_empty() and _bid_rows([worker],only_job,day,network).is_empty(): continue
		# Do not forecast a month of schedules for a price/ELO mismatch.
		# This is only a conservative prefilter; normal bid selection is unchanged.
		if not market_jobs.is_empty() and not market_jobs.any(func(job): return _could_quote(worker,job,day)): continue
		worker["capacity_by_budget"]=npc_capacity_curves(c,p,day)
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
	if job.is_empty() or not str(job.get("executor","")).is_empty() or not _valid_post(c,job,day) or state(c)["npc_active"].size()>=NPC_CAP or Trade.busy(c,"you"): return []
	var available:=_market_pool(c,day,{}) if pool.is_empty() else pool
	# Limit distinct executors, not quote variants. Show both terms for each
	# selected candidate instead of filling the shortlist with duplicate names.
	var ordered:=ranked_bids(available["workers"],job,day,state(c))
	var selected: Dictionary={}
	for bid in ordered:
		var id:=str(bid["id"])
		if not selected.has(id) and selected.size()<6: selected[id]=true
	return ordered.filter(func(bid):return selected.has(str(bid["id"])))

static func extension_available(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	if contract.is_empty(): return false
	var a:=loan_account(c,contract,executor)
	if a.is_empty(): return false
	var status:=str(progress(c).get("status","")) if executor=="you" else npc_progress(c,contract,day)
	return status=="ACTIVE" and Terms.can_extend(contract,int(a["data"]["elo"]),day)

static func request_extension(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	if not extension_available(c,contract,executor,day) or contract.has("extension_request"): return false
	var helper:=str(contract.get("helper",""))
	if actual_busy(c,executor) or actual_busy(c,str(contract["client"])) or (not helper.is_empty() and actual_busy(c,helper)): return false
	contract["extension_request"]={"day":day,"days":Business.extension_days(contract),"old_due":int(contract["deadline"]),"status":"PENDING"}
	return true

static func extend_order(c: Dictionary,contract: Dictionary,executor: String,day: int,approve: bool=true) -> bool:
	var request: Dictionary=contract.get("extension_request",{})
	if request.get("status","")!="PENDING" or int(request.get("old_due",-1))!=int(contract.get("deadline",0)): return false
	if not extension_available(c,contract,executor,day): return false
	var helper:=str(contract.get("helper",""))
	if actual_busy(c,executor) or actual_busy(c,str(contract["client"])) or (not helper.is_empty() and actual_busy(c,helper)): return false
	if not approve:
		request["status"]="DECLINED"
		request["resolved"]=day
		return true
	var a:=loan_account(c,contract,executor)
	if a.is_empty(): return false
	if not Terms.extend(contract,int(a["data"]["elo"]),day): return false
	contract["deadline"]=int(request["old_due"])+int(request["days"])
	request["status"]="ACCEPTED"
	request["resolved"]=day
	return true

static func npc_extension_decision(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	var a:=loan_account(c,contract,executor)
	if a.is_empty(): return false
	var maps:=int(contract.get("completed_maps",0))
	var progress:=Terms.achieved(contract,int(a["data"]["elo"]),maps)
	var remaining:=Terms.distance(contract)-progress
	var elapsed:=maxi(1,day-int(contract.get("accepted",day))+1)
	var extra:=int(contract.get("extension_request",{}).get("days",7))
	var expected:=float(progress)*float(extra)/elapsed
	var loyal:=Business.repeat_priority(Work.customer(state(c),str(contract.get("client",""))),day)>0
	return expected>=float(remaining)*(0.55 if loyal else 0.75) or progress*5>=Terms.distance(contract)*4

static func actual_busy(c: Dictionary,owner: String) -> bool:
	if owner=="you": return Accounts.session_busy(c)
	var q: Dictionary=c.get("shared_faceit_queue",{}).get("human",{})
	for id in q.get("ids",[])+q.get("party",[]):
		if Accounts.owner_id(str(id))==owner: return true
	for game in c.get("live_faceit",{}).get("active",[]):
		var lobby: Dictionary=game.get("lobby",{})
		for p in lobby.get("ours",[])+lobby.get("theirs",[]):
			if Accounts.owner_id(str(p.get("id","")))==owner: return true
	return false

static func _restore_customer(c: Dictionary,a: Dictionary,active: Dictionary,day: int) -> void:
	var ac:=Accounts.state(c)
	var slot:=str(active.get("return_slot",""))
	if slot.is_empty() or ac["own"].has(slot):
		Trade._give(c,"you",a)
		return
	var meta: Dictionary=active.get("return_meta",{}).duplicate(true)
	meta.merge({"name":a["name"],"owner":"you","account_uid":a["uid"],"created":a["created"],"data":a["data"].duplicate(true)},true)
	meta.erase("locked")
	meta.erase("darknet_contract")
	# Return snapshots can predate the selective-disclosure implementation.
	LinkConsent.strip_account_consent(meta)
	meta["avatar_seed"]=str(a.get("avatar_seed",meta.get("avatar_seed",a["uid"])))
	meta["avatar_choice"]=int(a.get("avatar_choice",meta.get("avatar_choice",-1)))
	meta["avatar_portrait"]=int(a.get("avatar_portrait",meta.get("avatar_portrait",-1)))
	Trade.move_account_graph(c,a,"you:"+slot)
	var empty: bool=ac["own"].is_empty()
	ac["own"][slot]=meta
	if empty:
		var fresh:=Accounts._fresh()
		fresh.merge(a["data"],true)
		for key in Accounts.ACCOUNT_KEYS: c[key]=fresh[key]
		ac["own"][slot]["data"]={}
		ac["active"]=slot
		ac["signed_in"]=false

# Paid cooperation is not a friendship request. Both paths use the same
# consent and real account checks; no new friendship or account is created.
static func _helper_base_allowed(c: Dictionary,offer: Dictionary,owner: String,day: int) -> bool:
	if owner.is_empty() or owner in ["you",str(offer.get("client",""))]: return false
	var s:=state(c)
	var person:=Trade.person(c,owner)
	if person.is_empty() or not Trade.eligible(c,owner,day) or worker_tier(c,person)!="" or not profession_open(s,owner) or Work.paused(s,owner,day) or s["posted_clients"].has(owner) or Wallet.wallet(c,owner).is_empty() or actual_busy(c,owner): return false
	# Do not recruit someone who has already promised a public LFG party.
	for group in c.get("underground_lfg",{}).get("groups",{}).values():
		if group is Dictionary and str(group.get("phase","")) in ["OPEN","QUEUED","BREAK"] and owner in group.get("members",[]): return false
	return not bool(person.get("faceit_no_account",false)) and float(person.get("condition",{}).get("fatigue",0.0))<55.0 and Balance.skill_elo(float(person.get("skill",34.0)))>=int(offer.get("target",5001))

static func helper_account(c: Dictionary,owner: String,slot: String) -> Dictionary:
	if owner.is_empty() or slot.is_empty() or Accounts.owner_id(slot)!=owner: return {}
	var p:=Trade.person(c,owner)
	if p.is_empty() or bool(p.get("faceit_no_account",false)): return {}
	var a: Dictionary=p if slot==owner else c.get("faceit_accounts",{}).get("npc",{}).get(slot,{})
	if a.is_empty() or bool(a.get("locked",false)) or bool(a.get("darknet_contract",false)) or a.has("retired_day"): return {}
	if slot!=owner and str(a.get("owner",""))!=owner: return {}
	var uid:=str(a.get("faceit_account_uid","faceit_primary_"+owner)) if slot==owner else str(a.get("account_uid",slot))
	if uid.is_empty() or c.get("darknet_market",{}).get("listings",{}).has(uid) or Ledger.posted_uid_claimed(c.get("darknet_service",{}),uid): return {}
	return {"slot":slot,"uid":uid,"elo":int(a.get("elo",650))}

# Track ELO paid for by a Darknet contract. Its resale value is discounted
# until the account completes 50 additional ranked matches.
static func _record_market_boost(a: Dictionary,contract: Dictionary,earned_elo: int,gross: int) -> void:
	if not Policy.is_boost(contract) or gross<=0 or earned_elo<=0: return
	if not a.get("data",{}) is Dictionary: return
	var data: Dictionary=a["data"]
	var matches:=maxi(0,int(data.get("matches",0)))
	var previous:=maxi(0,int(data.get("darknet_boosted_elo",0)))
	var previous_start:=int(data.get("darknet_boost_match_start",matches))
	var base:=int(data.get("darknet_boost_base_elo",0))
	if previous<=0 or matches-previous_start>=Market.BOOST_VALIDATION_MATCHES:
		previous=0
		base=int(contract.get("start",data.get("elo",650)))
	elif base<=0:
		base=maxi(400,int(data.get("elo",650))-previous)
	data["darknet_boosted_elo"]=previous+earned_elo
	data["darknet_boost_base_elo"]=maxi(400,base)
	data["darknet_boost_match_start"]=matches

static func _partner_valid(c: Dictionary,active: Dictionary) -> bool:
	var owner:=str(active.get("helper",""))
	if owner.is_empty(): return true
	var slot:=str(active.get("helper_account",owner))
	var a:=helper_account(c,owner,slot)
	return not a.is_empty() and str(a["uid"])==str(active.get("helper_uid",a["uid"]))

static func helper_share(offer: Dictionary,price: int=-1) -> int:
	var gross:=int(offer.get("escrow",offer.get("price",0))) if price<0 else price
	var version:=int(offer.get("tariff_version",Terms.LEGACY_TARIFF_VERSION)) if offer.has("accepted") else order_tariff_version(offer)
	return Ledger.share(gross-Terms.fee(gross,version),true)

# A preview never changes the contract or credits a wallet. Keep the same
# rounding, fee and refund calculations as the real settlement.
static func duo_payment(contract: Dictionary,achieved: int,completed: bool,banned: bool=false,paired: bool=true) -> Dictionary:
	var settlement:=Terms.settlement(contract,achieved,completed,banned)
	var net:=int(settlement["paid"])
	var share:=Ledger.share(net,paired)
	return {"lead":net-share,"helper":share,"fee":int(settlement["fee"]),"refund":int(settlement["refund"]),"escrow":maxi(0,int(contract.get("escrow",0)))}

static func helper_has_started(c: Dictionary,active: Dictionary) -> bool:
	if int(active.get("completed_maps",0))>0 or int(active.get("ready_day",0))>0: return true
	var loan:=loan_account(c,active,"you")
	return loan.is_empty() or int(loan["data"].get("matches",0))!=int(active.get("start_matches",0))

static func _can_offer_helper(c: Dictionary,id: String) -> bool:
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or not Policy.is_boost(active) or Accounts.session_busy(c) or Accounts.active_id(c)!=str(active["slot"]) or int(active.get("completed_maps",0))>0 or not str(active.get("helper","")).is_empty(): return false
	if helper_has_started(c,active) or progress(c).get("status")!="ACTIVE" or helper_share(active)<=0 or not Accounts.signed_in(c): return false
	var owner:=Accounts.owner_id(id)
	var day:=int(c.get("day",1))
	if Duo.decision(active,owner,day)!="" or not _helper_base_allowed(c,active,owner,day): return false
	if Work.partner_signal(Work.profile(state(c),"you").get("partners",{}),owner,day)["kind"]=="COOLDOWN": return false
	return _helper_available_now(c,id,owner,day)

static func _helper_available_now(c: Dictionary,id: String,owner: String,day: int) -> bool:
	var account:=helper_account(c,owner,id)
	if account.is_empty() or Moderation.banned(c,id,day) or absi(int(account["elo"])-int(c.get("elo",650)))>Duo.MAX_GAP: return false
	var rules=load("res://scripts/faceit_rules.gd")
	var minute:=int(c.get("calendar",{}).get("minute",1140))
	return bool(rules.party_rating_compatible(c,account)) and bool(rules.can_message(c,id)) and bool(rules.available(c,id,day,minute))

# Public cards expose only actual account rating, claimed rating and prior
# contract results, not private skill, wallet, hidden consent roll or identity.
static func helper_candidates(c: Dictionary,limit: int=8) -> Array:
	var result: Array=[]
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or not Policy.is_boost(active) or int(active.get("completed_maps",0))>0 or not str(active.get("helper","")).is_empty() or Accounts.active_id(c)!=str(active["slot"]) or helper_share(active)<=0 or not Accounts.signed_in(c) or Accounts.session_busy(c) or helper_has_started(c,active) or progress(c).get("status")!="ACTIVE": return result
	var day:=int(c.get("day",1))
	var elo:=int(c.get("elo",650))
	var s:=state(c)
	var links: Dictionary=Work.profile(s,"you").get("partners",{})
	var shortlist: Array=[]
	var wanted:=clampi(limit,0,16)
	if wanted==0: return result
	for p in c.get("faceit_players",[]):
		var owner:=str(p.get("id",""))
		if Duo.decision(active,owner,day)!="" or Balance.skill_elo(float(p.get("skill",34.0)))<int(active["target"]) or not _helper_base_allowed(c,active,owner,day): continue
		var partner_status:=Work.partner_signal(links,owner,day)
		if partner_status["kind"]=="COOLDOWN": continue
		var score:=float(rating(s,owner))+float(partner_status["score"])+float(posmod(hash(str(active["id"])+"/"+str(day)+"/"+owner),21))
		shortlist.append({"id":owner,"score":score})
	shortlist.sort_custom(func(a,b):return float(a["score"])>float(b["score"]) if a["score"]!=b["score"] else str(a["id"])<str(b["id"]))
	for entry in shortlist:
		var owner:=str(entry["id"])
		var id:=helper_slot(c,owner,elo,int(active["target"]))
		if id.is_empty() or not _helper_available_now(c,id,owner,day): continue
		result.append(id)
		if result.size()>=wanted: break
	return result

static func invite_helper(c: Dictionary,id: String) -> bool:
	return add_helper(c,id)

static func add_helper(c: Dictionary,id: String) -> bool:
	if not _can_offer_helper(c,id): return false
	var s:=state(c)
	var active: Dictionary=s["active"]
	var owner:=Accounts.owner_id(id)
	var day:=int(c.get("day",1))
	var p:=Trade.person(c,owner)
	var rules=load("res://scripts/faceit_rules.gd")
	var dialogue=load("res://scripts/social_dialogue.gd")
	var bond: Dictionary=dialogue.bond(rules.social(c),id)
	var partner_status:=Work.partner_signal(Work.profile(s,"you").get("partners",{}),owner,day)
	var affinity:=float(partner_status["score"])
	var familiar: bool =bool(rules.is_friend(c,id)) or partner_status["kind"] in ["TRUSTED","KNOWN"]
	if int(bond.get("tension",0))>=30 or int(bond.get("trust",40))<=20 or partner_status["kind"]=="COOLDOWN":
		Duo.remember_decision(active,owner,day,"DECLINED")
		return false
	var needed:=Policy.estimated_maps(active,player_claimed_elo(c))
	var chance:=Duo.consent_chance(helper_share(active),needed,int(Market.funds(c,owner)["available"]),familiar,int(bond.get("trust",40)),affinity,worker_allowed(c,p,day),Work.observed_hourly(s,owner))
	if not Duo.accepts(str(active["id"]),owner,day,chance):
		Duo.remember_decision(active,owner,day,"DECLINED")
		return false
	var account:=helper_account(c,owner,id)
	if account.is_empty(): return false
	active["helper"]=owner
	active["helper_account"]=id
	active["helper_uid"]=account["uid"]
	active["helper_since"]=day
	Duo.remember_decision(active,owner,day,"ACCEPTED")
	_enroll_profession(s,owner,day)
	return true

# No earnings exist before the first credited map. Releasing a partner at
# that point is safe; after work starts keep the original escrow split.
static func release_helper(c: Dictionary) -> bool:
	var active: Dictionary=state(c)["active"]
	var owner:=str(active.get("helper",""))
	if owner.is_empty() or int(active.get("completed_maps",0))!=0 or int(active.get("ready_day",0))>0 or Accounts.session_busy(c) or actual_busy(c,owner): return false
	var loan:=loan_account(c,active,"you")
	if loan.is_empty() or int(loan["data"].get("matches",0))!=int(active.get("start_matches",0)): return false
	Duo.remember_decision(active,owner,int(c.get("day",1)),"RELEASED")
	for field in ["helper","helper_account","helper_uid","helper_since"]: active.erase(field)
	return true

# Feedback belongs to one UI call only, never to the career or the order.
static func _reject(feedback: Dictionary, reason: String) -> bool:
	feedback["reason"]=reason
	return false

static func _no_bid(feedback: Dictionary, reason: String) -> Dictionary:
	_reject(feedback,reason)
	return {}

static func _unlisted_reason(c: Dictionary,token: String) -> String:
	var s:=state(c)
	var job: Variant=s["posted"].get(token)
	if not job is Dictionary:
		for active in s["npc_active"].values():
			if active is Dictionary and active.get("id")==token: return "По этому заказу уже заключён договор."
		return "Заказ больше не опубликован. Выбери другой на бирже."
	if job.get("client")=="you": return "Нельзя откликнуться на собственный заказ."
	if not Ledger.posted_valid(s,token): return "Резерв заказа не прошёл проверку."
	match _invalid_post_reason(c,job,int(c.get("day",1))):
		"ESCROW_DISPUTED": return "Резерв заказа не прошёл проверку."
		"SERVICE_REMOVED": return "Этот тип заказа больше недоступен."
		"SEARCH_EXPIRED": return "Срок поиска исполнителя истёк."
		"CUSTOMER_UNAVAILABLE": return "Заказчик сейчас не может передать аккаунт."
		"ACCOUNT_UNAVAILABLE": return "Аккаунт из заказа больше недоступен для передачи."
		"ACCOUNT_CHANGED": return "ELO аккаунта заказчика изменился. Дождись пересчёта заказа."
	if Trade.busy(c,str(job["client"])): return "Заказчик сейчас занят в FACEIT. Попробуй позже."
	return "Заказ больше не в списке доступных. Обнови биржу."

static func accept(c: Dictionary, token: String, agreed_price: int=-1, agreed_due: int=-1, flexible: bool=false, feedback: Dictionary={}) -> bool:
	var s := state(c)
	var ac := Accounts.state(c)
	if player_tier(c)=="T1": return _reject(feedback,"Контракт TIER 1 не позволяет работать бустером.")
	if not customer_order(c).is_empty(): return _reject(feedback,"Сначала заверши свой заказ на буст.")
	if not s["active"].is_empty(): return _reject(feedback,"Сначала закрой действующий договор.")
	if Accounts.session_busy(c): return _reject(feedback,"Сначала выйди из очереди или заверши матч FACEIT.")
	if Moderation.banned(c,"you"): return _reject(feedback,"Дождись окончания блокировки FACEIT.")
	if ac["own"].is_empty(): return _reject(feedback,"Сначала создай аккаунт FACEIT.")
	if Accounts.free_slots(c)==0: return _reject(feedback,"Освободи слот для временного аккаунта заказчика.")
	var offer := {}
	for row in offers(c):
		if row["id"]==token: offer=row; break
	if offer.is_empty(): return _reject(feedback,_unlisted_reason(c,token))
	if not Policy.is_boost(offer): return _reject(feedback,"Этот тип заказа больше недоступен.")
	if not Business.priority_allows(offer,"you",int(c.get("day",1))): return _reject(feedback,"Заказ пока только для доверенных исполнителей.")
	var client := str(offer["client"])
	var a := Trade.find(c,client,str(offer["uid"]))
	var debit := Wallet.wallet(c,client)
	if a.is_empty(): return _reject(feedback,"У заказчика больше нет указанного аккаунта.")
	if debit.is_empty(): return _reject(feedback,"Не найден кошелёк заказчика.")
	if Wallet.wallet(c,"you").is_empty(): return _reject(feedback,"Не найден твой кошелёк для выплат.")
	if not Ledger.unique_live_uid(c,str(a["uid"]),client,str(a["slot"])): return _reject(feedback,"Не удалось подтвердить единственного владельца аккаунта.")
	var ceiling:=int(offer["price"])
	if agreed_price!=-1:
		if not bool(offer.get("reserved",false)): return _reject(feedback,"Бюджет заказа не зарезервирован.")
		if agreed_price>ceiling: return _reject(feedback,"Твоя цена выше бюджета заказчика.")
		if agreed_price<=0 or (order_tariff_version(offer)>=Terms.PROGRESSIVE_TARIFF_VERSION and agreed_price<Policy.quote(order_base(offer),60)):
			return _reject(feedback,"Цена ниже допустимого минимума.")
	if not bool(offer.get("reserved",false)) and int(Market.funds(c,client)["available"])<ceiling: return _reject(feedback,"У заказчика недостаточно свободных средств.")
	var previous := Accounts.active_id(c)
	var signed := Accounts.signed_in(c)
	var day := int(c.get("day",1))
	var work_days:=Policy.work_term(offer)
	# Capture original profile and schedule before logging into the loan.
	var worker_elo:=player_claimed_elo(c)
	var capacity_curve:=player_capacity(c,day)
	if agreed_due!=-1:
		var expected_due:=day+work_days+(Policy.counter_days(work_days) if flexible else 0)
		if agreed_due!=expected_due or agreed_due>day+Policy.MAX_WORK_DAYS: return _reject(feedback,"Срок договора изменился. Проверь новые условия.")
	if not Trade.can_transfer(c,client,a): return _reject(feedback,"Передача аккаунта заказчика запрещена.")
	Trade._take(c,client,a,day)
	Trade._give(c,"you",a)
	# Locate the new loan by UID without copying histories for every slot.
	# Never consume escrow or confirm a contract if activation failed.
	var slot:=""
	for key in ac["own"]:
		if ac["own"][key].get("account_uid")==offer["uid"]:
			slot=str(key)
			break
	if slot.is_empty() or slot==previous or int(ac["own"][slot].get("picker_slot",0))<1: return _reject(feedback,"Не удалось выделить временный слот FACEIT.")
	ac["own"][slot]["locked"] = true
	if not Accounts.sign_in(c,slot) or Accounts.active_id(c)!=slot:
		return _reject(feedback,"Не удалось войти во временный аккаунт FACEIT.")
	if bool(offer.get("reserved",false)):
		if Ledger.consume(s,token).is_empty(): return _reject(feedback,"Резерв заказа не прошёл проверку.")
		if agreed_price!=-1:
			var surplus:=ceiling-agreed_price
			debit["balance"]=int(debit["balance"])+surplus
			debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))-surplus
	else:
		debit["balance"] = int(debit["balance"])-int(offer["price"])
		debit["darknet_service_spent"] = int(debit.get("darknet_service_spent",0))+int(offer["price"])
	var active := offer.duplicate(true)
	active["tariff_version"]=order_tariff_version(offer)
	if agreed_price!=-1: active["price"]=agreed_price
	active.merge({"slot":slot,"previous":previous,"previous_signed":signed,"accepted":day,"term":work_days,"deadline":day+work_days,"start_matches":int(a["data"].get("matches",0)),"start_known":int(a["data"].get("wins",0))+int(a["data"].get("losses",0)),"escrow":int(active["price"]),"net_match_delta":0,"completed_maps":0,"ready_day":0,"settled_matches":[]},true)
	if agreed_due!=-1: active["deadline"]=agreed_due
	active["flexible"]=flexible
	active["estimated_maps"]=Policy.estimated_maps(offer,worker_elo)
	active["scheduled_maps"]=bid_capacity(capacity_curve,day,int(active["deadline"]))
	active["completion_forecast"]=Business.forecast(offer,worker_elo,int(active["scheduled_maps"]),int(active["deadline"])-day+1,Business.evidence(s,"you"))
	active["account_profile_v2"]=true
	Ledger.begin_contract(s,active)
	s["active"]=active
	return true

# Human worker chooses to compete, just as NPC workers do. No hidden skill
# enters the customer's ranking. Legacy unfunded proposals stay on accept().
static func player_tariff(c: Dictionary) -> int:
	var elo:=player_claimed_elo(c)
	var s:=state(c)
	return Work.tariff(Policy.tariff("you",elo,int(s["completed"]),int(s["cancelled"])),"you",Work.profile(s,"you"))

static func player_offer(c: Dictionary,job: Dictionary,flexible: bool=false,curve: Array=[]) -> Dictionary:
	var day:=int(c.get("day",1))
	var claimed:=player_claimed_elo(c)
	var result:=Policy.contract_terms(order_base(job),player_tariff(c),job,day,flexible)
	if result.is_empty(): return result
	result["estimated_maps"]=Policy.estimated_maps(job,claimed)
	result["scheduled_maps"]=bid_capacity(player_capacity(c,day) if curve.is_empty() else curve,day,int(result["due"]))
	result["completion_forecast"]=Business.forecast(job,claimed,int(result["scheduled_maps"]),int(result["due"])-day+1,Business.evidence(state(c),"you"))
	return result

# Only bind contractual fields from the dialog. Forecasts are not promises.
static func bid_confirmation(job: Dictionary,terms: Dictionary) -> Dictionary:
	return {"uid":str(job["uid"]),"client":str(job["client"]),"start":int(job["start"]),"target":int(job["target"]),
		"budget":int(job["price"]),"version":order_tariff_version(job),"quote":int(terms.get("quote",0)),"due":int(terms.get("due",0))}

static func bid_block(c: Dictionary,job: Dictionary) -> String:
	if float(c.get("condition",{}).get("fatigue",0.0))>=55.0: return "Слишком высокая усталость. Отдохни до значения ниже 55."
	if not Business.priority_allows(job,"you",int(c.get("day",1))): return "Заказ пока только для доверенных исполнителей."
	var minimum:=int(job["target"])+100
	if player_claimed_elo(c)<minimum: return "Не хватает заявленного рейтинга. Нужно от %d ELO."%minimum
	return ""

static func compete(c: Dictionary,token: String,flexible: bool=false,feedback: Dictionary={}) -> bool:
	var terms:=_winning_bid(c,token,flexible,feedback)
	if terms.is_empty(): return false
	return accept(c,token,int(terms["quote"]),int(terms["due"]),flexible,feedback)

# Selection must not touch the loan, the customer's wallet or the active account.
static func _winning_bid(c: Dictionary,token: String,flexible: bool,feedback: Dictionary={}) -> Dictionary:
	var blocked:=player_work_block(c)
	if not blocked.is_empty(): return _no_bid(feedback,blocked)
	for job in offers(c):
		if str(job["id"])!=token: continue
		if not bool(job.get("reserved",false)):
			if flexible: return _no_bid(feedback,"Для этого заказа нет встречных предложений.")
			if not feedback.get("expected",{}).is_empty(): return _no_bid(feedback,"Условия заказа изменились. Проверь их заново.")
			return {"quote":-1,"due":-1}
		blocked=bid_block(c,job)
		if not blocked.is_empty(): return _no_bid(feedback,blocked)
		var day:=int(c.get("day",1))
		var elo:=player_claimed_elo(c)
		var s:=state(c)
		var tariff:=player_tariff(c)
		var terms:=Policy.contract_terms(order_base(job),tariff,job,day,flexible)
		if terms.is_empty(): return _no_bid(feedback,"Встречные условия больше недоступны." if flexible else "Для заказа нет действующих условий.")
		if int(terms["quote"])>int(job["price"]): return _no_bid(feedback,"Твоя цена $%d выше бюджета заказчика $%d."%[terms["quote"],job["price"]])
		var expected: Dictionary=feedback.get("expected",{})
		if not expected.is_empty() and expected!=bid_confirmation(job,terms):
			return _no_bid(feedback,"Условия изменились. Проверь новую цену, цель и срок.")
		var me: Dictionary={"id":"you","claimed":elo,"tariff":tariff,"rating":rating(s,"you"),"tier":player_tier(c),"fatigue":float(c.get("condition",{}).get("fatigue",0.0)),"customers":Work.profile(s,"you").get("customers",{}),"chosen_mode":flexible,"capacity_curve":player_capacity(c,day),"evidence":Business.evidence(s,"you")}
		# Do not forecast the whole market for an ineligible offer.
		if ranked_bids([me],job,day,s).is_empty(): return _no_bid(feedback,"Твой отклик не прошёл проверку условий заказа.")
		var workers: Array=_market_pool(c,day,{},job)["workers"]
		workers.append(me)
		var bids:=ranked_bids(workers,job,day,s)
		if bids.is_empty(): return _no_bid(feedback,"Нет подходящих откликов по этому заказу.")
		if str(bids[0]["id"])!="you": return _no_bid(feedback,"Другой отклик занял первое место. Заказ тебе не назначен.")
		return {"quote":bids[0]["quote"],"due":bids[0]["due"]}
	return _no_bid(feedback,_unlisted_reason(c,token))

# Customer and worker dashboards use the same real settlement inputs.
static func customer_progress(c: Dictionary,row: Dictionary) -> Dictionary:
	var executor:=str(row.get("executor",""))
	if executor.is_empty(): return {"status":"MISSING"}
	var a:=loan_account(c,row,executor)
	if a.is_empty(): return {"status":"MISSING"}
	var elo:=int(a["data"].get("elo",row["start"]))
	var maps:=mini(maxi(0,int(a["data"].get("matches",0))-int(row.get("start_matches",0))),int(row.get("completed_maps",0)))
	var done:=Terms.achieved(row,elo,maps)
	var status:=npc_progress(c,row,int(c.get("day",1)))
	var settlement:=Terms.settlement(row,done,status=="READY",status in ["BANNED","SERVICE_REMOVED"])
	return {"status":status,"elo":elo,"maps":maps,"achieved":done,"refund":settlement["refund"],"payable":settlement["paid"]}

static func progress(c: Dictionary) -> Dictionary:
	var active: Dictionary = state(c)["active"]
	if active.is_empty(): return {}
	var a := loan_account(c,active,"you")
	if a.is_empty(): return {"status":"MISSING"}
	var elo := int(a["data"].get("elo",650))
	var observed_maps := maxi(0,int(a["data"].get("matches",0))-int(active["start_matches"]))
	var maps := mini(observed_maps,int(active.get("completed_maps",observed_maps)))
	var done := Terms.achieved(active,elo,maps)
	var reached := Terms.distance(active)>0 and done>=Terms.distance(active)
	var status := "ACTIVE"
	if not Policy.is_boost(active): status="SERVICE_REMOVED"
	elif Moderation.banned(c,"you") or Moderation.banned(c,str(active["client"])) or (not str(active.get("helper","")).is_empty() and (Moderation.banned(c,str(active["helper"])) or Moderation.banned(c,str(active.get("helper_account",active["helper"]))))): status="BANNED"
	elif int(active.get("ready_day",0))>0: status="READY"
	elif not _partner_valid(c,active) or player_tier(c)=="T1" or (not str(active.get("helper","")).is_empty() and (worker_tier(c,Trade.person(c,str(active["helper"])))=="T1" or bool(Trade.person(c,str(active["helper"])).get("faceit_no_account",false)))): status="INELIGIBLE"
	elif int(c.get("day",1))>int(active["deadline"]): status="EXPIRED"
	elif reached: status="READY"
	var settlement := Terms.settlement(active,done,status=="READY",status in ["BANNED","SERVICE_REMOVED"])
	var payable:=int(settlement["paid"])
	var share:=Ledger.share(payable,not str(active.get("helper","")).is_empty())
	return {"status":status,"elo":elo,"maps":maps,"achieved":done,"payable":payable-share,"helper_payable":share,"fee":settlement["fee"],"refund":settlement["refund"]}

# Called only by normal ranked settlement, after the account's match delta
# and statistics are committed. Account switching never calls this hook.
static func record_match(c: Dictionary,result: Dictionary) -> void:
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or not Policy.is_boost(active) or not Accounts.has_account(c): return
	var slot:=Accounts.active_id(c)
	if slot!=str(active.get("slot","")) or loan_account(c,active,"you").is_empty(): return
	if not Ledger.unique_loan(state(c),active,"you") or Ledger.already_settled(state(c),active,"you") or not Ledger.match_belongs_to_loan(result,active,"you"): return
	if Moderation.banned(c,"you"): return
	var helper:=str(active.get("helper_account",""))
	if not helper.is_empty() and (not _partner_valid(c,active) or Moderation.banned(c,helper) or not Ledger.duo_match(result,helper)): return
	# Preserve existing loans, their original escrow and already played maps.
	if not active.has("completed_maps"):
		active["completed_maps"]=maxi(0,int(c.get("matches",0))-int(active.get("start_matches",0))-1)
		active["net_match_delta"]=int(c.get("elo",650))-int(active["start"])-int(result.get("elo_delta",0))
	if Terms.record(active,str(result.get("profile_match_id","")),int(result.get("elo_delta",0)),int(c.get("elo",650)),int(c.get("day",1))):
		var totals:=state(c)
		totals["work_maps"]=int(totals["work_maps"])+1
		var rounds: Array=result.get("rounds",[])
		totals["work_rounds"]=int(totals["work_rounds"])+rounds.size()

# Never transfer a disputed loan or distribute escrow before proving live
# ownership. Historical evidence is not removed and no recovery is inferred.
static func _return_safe(c: Dictionary,s: Dictionary,contract: Dictionary,executor: String) -> bool:
	if Ledger.settlement_key(contract,executor).is_empty(): return false
	if not Ledger.unique_loan(s,contract,executor) or Ledger.already_settled(s,contract,executor): return false
	if not bool(contract.get("account_profile_v2",false)): return false
	var a := loan_account(c,contract,executor)
	if a.is_empty(): return false
	if not Ledger.unique_live_uid(c,str(a["uid"]),executor,str(a["slot"])): return false
	var client := str(contract.get("client",""))
	if client!="you":
		var recipient := Trade.person(c,client)
		if recipient.is_empty() or recipient.has("retired_day") or bool(recipient.get("retired",false)): return false
	# Existing original slots can be occupied by another legitimate UID.
	# The normal return path allocates a different slot, never overwrites it.
	return Trade.inventory(c,client).size()<Accounts.LIMIT

static func close(c: Dictionary, claim: bool) -> bool:
	var s := state(c)
	var active: Dictionary = s["active"]
	if active.is_empty() or Accounts.session_busy(c): return false
	if not _return_safe(c,s,active,"you"): return false
	var removed:=not Policy.is_boost(active)
	if removed or risk(c,active,"you",int(c.get("day",1))) or Moderation.banned(c,"you") or Moderation.banned(c,str(active["client"])): claim=false
	var p := progress(c)
	if p.get("status")=="MISSING" or (claim and p.get("status")!="READY"): return false
	var client := str(active["client"])
	if actual_busy(c,client) or (not str(active.get("helper","")).is_empty() and actual_busy(c,str(active["helper"]))): return false
	var a := loan_account(c,active,"you")
	var customer := Trade.person(c,client)
	var refund := Wallet.wallet(c,client)
	var player := Wallet.wallet(c,"you")
	if a.is_empty() or customer.is_empty() or refund.is_empty() or player.is_empty(): return false
	if not Trade.can_transfer(c,"you",a): return false
	var helper:=str(active.get("helper",""))
	var helper_wallet:=Wallet.wallet(c,helper) if not helper.is_empty() else {}
	if not helper.is_empty() and helper_wallet.is_empty(): return false
	var completed: bool=p["status"]=="READY"
	var settlement:=Terms.settlement(active,int(p.get("achieved",0)),completed,p["status"] in ["BANNED","SERVICE_REMOVED"])
	_record_market_boost(a,active,int(p.get("achieved",0)),int(settlement["gross"]))
	var was_active := Accounts.active_id(c)==str(a["slot"])
	Trade._take(c,"you",a,int(c.get("day",1)))
	Trade._give(c,client,a)
	if was_active and Accounts.state(c)["own"].has(str(active["previous"])):
		Accounts._activate(c,str(active["previous"]))
		Accounts.state(c)["signed_in"]=bool(active["previous_signed"])
	var before_income := Memories.income(c)
	var fee:=int(settlement["fee"])
	var earned:=int(settlement["paid"])
	var returned:=int(settlement["refund"])
	var share:=Ledger.share(earned,not helper.is_empty())
	if not helper.is_empty():
		helper_wallet["balance"]=int(helper_wallet["balance"])+share
		helper_wallet["darknet_service_earned"]=int(helper_wallet.get("darknet_service_earned",0))+share
		if not removed: _reputation(s,helper,completed,share,client)
	earned-=share
	player["balance"]=int(player["balance"])+earned
	player["darknet_service_earned"]=int(player.get("darknet_service_earned",0))+earned
	refund["balance"]=int(refund["balance"])+returned
	refund["darknet_service_spent"]=int(refund.get("darknet_service_spent",0))-returned
	s["earned"]=int(s["earned"])+earned
	Memories.income_changed(c,before_income)
	s["fees"]=int(s["fees"])+fee
	var counter:="completed" if completed else "cancelled"
	s[counter]=int(s[counter])+1
	var record := active.duplicate(true)
	record.merge({"closed":int(c.get("day",1)),"final_elo":p["elo"],"maps":p["maps"],"paid":earned,"helper_paid":share,"fee":fee,"refund":returned,"status":"COMPLETED" if completed else (str(p.get("status")) if p.get("status") in ["BANNED","EXPIRED","INELIGIBLE","SERVICE_REMOVED"] else "CANCELLED")})
	track_outcome(s,record,"you")
	s["history"].push_front(record)
	if s["history"].size()>100: s["history"].pop_back()
	if not removed:
		_reputation(s,"you",completed,earned,client)
		Work.record(s,"you",client,helper,int(record["closed"]),completed,earned,int(record["maps"]),str(record["status"]),record,"LEAD")
		Work.note_customer(s,client,"you",int(record["closed"]),str(record["status"]))
		if not helper.is_empty(): Work.record(s,helper,client,"you",int(record["closed"]),completed,share,int(record["maps"]),str(record["status"]),record,"DUO")
	Ledger.mark_settled(s,active,"you")
	BoosterRanking.record(c,s,record,"you")
	s["active"]={}
	return true

# Only the game's read-only validator can use a narrow snapshot. Keep full
# isolation for external callbacks and for legacy account migrations.
static func _can_preview(c: Dictionary, persist: Callable) -> bool:
	if persist.get_method() != &"stage_career": return false
	var saver:=persist.get_object() as Node
	if not is_instance_valid(saver) or not saver.is_inside_tree() or saver.get_node_or_null("/root/SaveManager")!=saver: return false
	var ac: Variant=c.get("faceit_accounts")
	return ac is Dictionary and bool(ac.get("account_schema_v5",false)) and bool(ac.get("account_schema_v4",false)) and ac.get("npc") is Dictionary and ac.get("own") is Dictionary and ac["own"].has(str(ac.get("active","")))

static func _preview(c: Dictionary, bid: bool) -> Dictionary:
	var view:=c.duplicate()
	# These accessors may fill defaults even during a read. No loan, account
	# transfer or money mutation is allowed until after selection succeeds.
	var domains:=["darknet_service"]
	if bid: domains.append_array(["darknet_market","career_planner"])
	for key in domains:
		if view.get(key) is Dictionary: view[key]=view[key].duplicate(true)
	return view

static func action(c: Dictionary, kind: String, token: String, persist: Callable, nickname: Variant=null, feedback: Dictionary={}) -> bool:
	feedback.erase("reason")
	if not persist.is_valid(): return _reject(feedback,"Сервис сохранения недоступен. Изменения не применены.")
	var bid:=kind in ["bid","bid_flexible"]
	# Never replace an owned career while a cooperative writer still holds
	# its live branches. Autonomous assignment does not use this UI entry point.
	if bid or kind=="accept":
		if c.has(Checkpoint.CALENDAR_KEY): return _reject(feedback,"Дождись конца текущего шага игрового времени и повтори отклик.")
		if c.has(Checkpoint.KEY): return _reject(feedback,"Дождись завершения текущей операции и повтори отклик.")
	if Accounts.session_busy(c): return _reject(feedback,"Сначала выйди из очереди или заверши матч FACEIT.")
	# The fast retry guard is read-only. Availability and social migration
	# must run on the staged career, never on a failed live transaction.
	if kind in ["duo","invite_duo"] and Duo.decision(c.get("darknet_service",{}).get("active",{}),Accounts.owner_id(token),int(c.get("day",1)))!="": return false
	var profile:=kind in ["register","update_claim"]
	var narrow:=(profile or bid) and _can_preview(c,persist)
	var staged:=_preview(c,bid) if narrow else c.duplicate(true)
	var ok := false
	if profile:
		var registered := player_registered(staged)
		var action_allowed := (kind == "register" and not registered) or (kind == "update_claim" and registered)
		ok = action_allowed and token.is_valid_int() and set_player_profile(staged, token.to_int(), nickname)
	elif bid and narrow:
		var flexible:=kind=="bid_flexible"
		var terms:=_winning_bid(staged,token,flexible,feedback)
		if terms.is_empty(): return false
		# Detach every write target before the first transfer. These two large
		# archives are never used or modified by a loan. Do not edit live c.
		staged.erase("world_prehistory")
		staged.erase("profile_match_archive")
		staged=staged.duplicate(true)
		for key in ["world_prehistory","profile_match_archive"]:
			if c.has(key): staged[key]=c[key]
		ok=accept(staged,token,int(terms["quote"]),int(terms["due"]),flexible,feedback)
	elif bid:
		ok=compete(staged,token,kind=="bid_flexible",feedback)
	elif kind=="accept":
		ok=accept(staged,token,-1,-1,false,feedback)
	else:
		ok = add_helper(staged,token) if kind=="duo" else invite_helper(staged,token) if kind=="invite_duo" else release_helper(staged) if kind=="release_duo" else rebind_player_helper(staged,token) if kind=="rebind_duo" else request_extension(staged,state(staged)["active"],"you",int(staged.get("day",1))) if kind=="extend" else close(staged,kind=="claim") if kind in ["claim","cancel"] else false
	if ok and kind=="extend":
		var row: Dictionary=state(staged)["active"]
		var day:=int(staged.get("day",1))
		extend_order(staged,row,"you",day,npc_extension_decision(staged,row,"you",day))
	# Persist a real refusal, but do not commit a failed validation.
	var declined:=not ok and kind in ["duo","invite_duo"] and Duo.decision(state(staged)["active"],Accounts.owner_id(token),int(staged.get("day",1)))=="DECLINED"
	if not ok and not declined: return false
	if not bool(persist.call(staged)): return _reject(feedback,"Проверка карьеры не пройдена. Изменения не применены.")
	if profile and narrow:
		c["darknet_service"]=staged["darknet_service"]
		return true
	c.clear()
	c.merge(staged)
	return ok

# Tiers come from actual current contracts, not Elo or nickname.
static func player_tier(c: Dictionary) -> String:
	return str(c.get("pro_career",{}).get("contract",{}).get("tier",""))

static func worker_tier(c: Dictionary,p: Dictionary) -> String:
	var tag := str(p.get("career_life",{}).get("club",""))
	if tag.is_empty(): return ""
	var value: Variant = c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("tier",-1)
	if value is int or value is float:
		if int(value)>=0 and int(value)<=2: return str(["T3","T2","T1"][int(value)])
	var tier := str(c.get("living_world",{}).get("clubs",{}).get(tag,{}).get("tier",""))
	# Unknown club classification is conservative: no job until resolved.
	return tier if tier in ["T3","T2","T1"] else "T1"

static func _worker_interest(c: Dictionary,p: Dictionary,day: int,referral: bool=false,professional: bool=false) -> bool:
	var id := str(p.get("id",""))
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int() or Anti.protected_identity(p) or p.has("retired_day") or bool(p.get("retired",false)) or bool(p.get("faceit_no_account",false)) or Moderation.banned(c,id,day): return false
	var tier := worker_tier(c,p)
	if tier=="T1": return false
	var roll := posmod(hash(id+"/darknet-work/"+str(floori(float(day-1)/7.0))),1000)
	# Fictional contracted players are exceptional; well-paid ones never bother.
	var available := int(Market.funds(c,id)["available"])
	if Work.paused(c.get("darknet_service",{}),id,day): return false
	var limit := Policy.threshold(int(p.get("elo",650)),available)
	if tier=="T2": return available<100 and roll<mini(2,limit)
	if tier=="T3": return available<200 and roll<mini(12,limit)
	var reputation: Dictionary=c.get("darknet_service",{}).get("reputation",{}).get(id,{})
	if int(p.get("elo",650))>=2000 and int(reputation.get("done",0))>=2 and int(reputation.get("done",0))>int(reputation.get("failed",0)):
		limit=mini(450,roundi(float(limit)*1.5))
	# Established free agents may rely on this work, but the same real
	# rating, sanctions, finances, time budget and match results still apply.
	if professional and int(p.get("elo",650))>=2000:
		limit=mini(450,roundi(float(limit)*1.25))
	if referral and int(p.get("elo",650))>=1500:
		# A genuine repeat request can motivate an otherwise idle worker.
		# Existing affordability, reputation, fatigue and tier checks remain.
		limit=mini(450,limit+120)
	var life := profession(c.get("darknet_service",{}),id)
	# Known independent executors rotate availability. No new biographies
	# or work history are needed to keep the catalog from being all closed.
	var shift := str(life.get("phase",""))=="ACTIVE" and int(p.get("elo",650))>=1850 and Policy.market_shift(id,day,available,professional)
	return roll<limit or shift

# Saved profession state is independent of the per-week willingness roll.
# Never add fictional reputation, credit, results or historical contracts.
static func profession(s: Dictionary,id: String) -> Dictionary:
	var rows: Variant=s.get("worker_lifecycle",{})
	if not rows is Dictionary: return {}
	var row: Variant=rows.get(id,{})
	return row if row is Dictionary else {}

static func profession_open(s: Dictionary,id: String) -> bool:
	return str(profession(s,id).get("phase","ACTIVE"))=="ACTIVE"

static func _enroll_profession(s: Dictionary,id: String,day: int) -> Dictionary:
	var existing:=profession(s,id)
	if not existing.is_empty(): return existing
	var work:=Work.profile(s,id)
	var joined:=clampi(int(work.get("first",day)),1,maxi(1,day))
	var row: Dictionary={"phase":"ACTIVE","since":day,"joined":joined,"until":0,"professional":false,"strain":0,"returns":0}
	s["worker_lifecycle"][id]=row
	return row

static func _profession_phase(row: Dictionary,phase: String,day: int,until: int=0) -> void:
	if str(row.get("phase",""))==phase: return
	row["phase"]=phase
	row["since"]=day
	row["until"]=until
	if phase=="ACTIVE": row["returns"]=int(row.get("returns",0))+1
	if phase!="ACTIVE": row["professional"]=false

static func worker_allowed(c: Dictionary,p: Dictionary,day: int,referral: bool=false) -> bool:
	var id:=str(p.get("id",""))
	var s: Dictionary=c.get("darknet_service",{})
	if not profession_open(s,id): return false
	return _worker_interest(c,p,day,referral,bool(profession(s,id).get("professional",false)))

# One bounded population pass per game week, never from a UI render.
# Existing orders and escrow are owned by the contract system; voluntary
# retirement/burnout only affects future work after all commitments end.
static func refresh_professions(c: Dictionary,day: int) -> void:
	var s:=state(c)
	var week:=floori(float(day-1)/7.0)
	if int(s.get("worker_lifecycle_week",-1))==week: return
	s["worker_lifecycle_week"]=week
	var rows: Dictionary=s["worker_lifecycle"]
	var seen: Dictionary={}
	for p in c.get("faceit_players",[]):
		if not p is Dictionary: continue
		var id:=str(p.get("id",""))
		if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int(): continue
		seen[id]=true
		var row:=profession(s,id)
		var busy: bool=s["npc_active"].has(id) or s["npc_helpers"].has(id) or str(s["active"].get("helper",""))==id
		var known: bool=s["reputation"].has(id) or not Work.profile(s,id).is_empty() or busy
		var tier:=worker_tier(c,p)
		var retired: bool=p.has("retired_day") or bool(p.get("retired",false))
		var fatigue:=float(p.get("condition",{}).get("fatigue",0.0))
		if row.is_empty():
			if not known:
				if retired or busy or fatigue>=55.0 or Wallet.wallet(c,id).is_empty() or s["npc_clients"].has(id) or s["posted_clients"].has(id): continue
				if not _worker_interest(c,p,day): continue
			row=_enroll_profession(s,id,day)
		if str(row.get("phase",""))=="ARCHIVED": continue
		if retired:
			if not busy: _profession_phase(row,"ARCHIVED",day)
			continue
		var work:=Work.profile(s,id)
		var last_work:=int(work.get("last",row.get("joined",day)))
		var rep: Dictionary=s["reputation"].get(id,{})
		var done:=int(rep.get("done",0))
		var failed:=int(rep.get("failed",0))
		var available:=int(Market.funds(c,id)["available"])
		var recent: bool=busy or (not work.is_empty() and day-last_work<=28)
		var strain:=clampi(int(row.get("strain",0))+(1 if recent and fatigue>=50.0 else -1),0,4)
		row["strain"]=strain
		if busy: continue
		var phase:=str(row.get("phase","ACTIVE"))
		if tier=="T1" or bool(p.get("faceit_no_account",false)) or Anti.protected_identity(p):
			# Preserve an existing voluntary break and its minimum duration.
			if phase=="ACTIVE": _profession_phase(row,"CAREER_BREAK",day)
			continue
		if phase=="CAREER_BREAK":
			_profession_phase(row,"ACTIVE",day)
			continue
		if phase=="BURNOUT":
			if day>=int(row.get("until",0)) and fatigue<35.0:
				row["strain"]=0
				_profession_phase(row,"ACTIVE",day)
			continue
		if phase=="LEFT":
			if day<int(row.get("until",0)): continue
			# Financial pressure or prior repeat business may bring back a
			# former worker; no automatic return just to fill the board.
			var loyal:=repeat_clients(s,id)>0
			if fatigue<45.0 and (available<250 or (loyal and available<500)) and _worker_interest(c,p,day,loyal):
				_profession_phase(row,"ACTIVE",day)
			continue
		if Moderation.banned(c,id,day) or Work.paused(s,id,day): continue
		if strain>=2 and fatigue>=50.0:
			var recovery:=14+7*posmod(hash(id+"/darknet-recovery/"+str(week)),5)
			_profession_phase(row,"BURNOUT",day,day+recovery)
			continue
		var professional:=tier=="" and done>=3 and done>failed and not work.is_empty() and day-int(row.get("joined",day))>=56 and day-last_work<=84
		row["professional"]=professional
		var idle_days:=day-maxi(last_work,int(row.get("since",day)))
		if idle_days<42: continue
		# Comfortable finances and prolonged inactivity make a voluntary
		# exit more likely. Successful regulars have lower turnover.
		var leave_chance:=12 if available>=500 else (6 if available>=250 else 2)
		if idle_days>=112: leave_chance+=8
		if professional: leave_chance=maxi(1,floori(float(leave_chance)/3.0))
		if posmod(hash(id+"/darknet-exit/"+str(week)),100)<leave_chance:
			var hiatus:=28+7*posmod(hash(id+"/darknet-hiatus/"+str(week)),9)
			_profession_phase(row,"LEFT",day,day+hiatus)
	# Missing historical identities remain searchable in the archive.
	for id in rows:
		if seen.has(id) or s["npc_active"].has(id) or s["npc_helpers"].has(id) or str(s["active"].get("helper",""))==str(id): continue
		if rows[id] is Dictionary: _profession_phase(rows[id],"ARCHIVED",day)

static func public_worker(c: Dictionary,p: Dictionary,elo: int) -> Dictionary:
	var id := str(p.get("id",""))
	var r: Dictionary=c.get("darknet_service",{}).get("reputation",{}).get(id,{})
	return {"claimed":Policy.advertised(id,elo),"tariff":Work.tariff(Policy.tariff(id,elo,int(r.get("done",0)),int(r.get("failed",0))),id,Work.profile(c.get("darknet_service",{}),id))}

static func _reputation(s: Dictionary,id: String,success: bool,paid: int,client: String="") -> void:
	var row: Dictionary=s["reputation"].get(id,{"done":0,"failed":0,"earned":0})
	var key := "done" if success else "failed"
	row[key]=int(row[key])+1
	row["earned"]=int(row["earned"])+paid
	if success and not client.is_empty():
		var clients: Dictionary=row.get("completed_clients",{})
		clients[client]=int(clients.get(client,0))+1
		row["completed_clients"]=clients
	s["reputation"][id]=row

static func repeat_clients(s: Dictionary,id: String) -> int:
	var clients: Dictionary=s.get("reputation",{}).get(id,{}).get("completed_clients",{})
	var count:=0
	for n in clients.values():
		if int(n)>1: count+=1
	return count

static func rating(s: Dictionary,id: String) -> int:
	var r: Dictionary=s["reputation"].get(id,{})
	return roundi(100.0*(2.0+float(r.get("done",0)))/(4.0+float(r.get("done",0))+float(r.get("failed",0))))

# Fictional platform sanction: only actual maps played under a contract count.
# Deterministic per contract/map, so save reload cannot reroll the outcome.
# A UID alone is not proof that this inventory row is still the loan.
# Fail closed on inconsistent legacy contracts rather than transfer or sanction
# a different account. No automatic repair of ambiguous ownership.
static func loan_account(c: Dictionary,contract: Dictionary,executor: String) -> Dictionary:
	var uid: String=str(contract.get("uid",""))
	var slot: String=str(contract.get("slot",""))
	var client: String=str(contract.get("client",""))
	if uid.is_empty() or slot.is_empty() or client.is_empty() or client==executor: return {}
	if executor!="you" and contract.get("executor")!=executor: return {}
	var a := Trade.find(c,executor,uid)
	if a.is_empty() or a.get("slot")!=slot or not bool(a.get("locked",false)): return {}
	return a

static func risk(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	if not Policy.is_boost(contract) or not bool(contract.get("account_profile_v2",false)): return false
	var s:=state(c)
	if not Ledger.unique_loan(s,contract,executor) or Ledger.already_settled(s,contract,executor): return false
	var a := loan_account(c,contract,executor)
	if a.is_empty(): return false
	var observed := maxi(0,int(a["data"].get("matches",0))-int(contract["start_matches"]))
	var maps := mini(observed,int(contract.get("completed_maps",observed)))
	var seen := int(contract.get("risk_seen",0))
	if maps>seen and not Ledger.unique_live_uid(c,str(a["uid"]),executor,str(a["slot"])): return false
	contract["risk_seen"]=maxi(seen,maps)
	for n in range(seen+1,maps+1):
		if posmod(hash(str(contract["id"])+"/moderation/"+str(n)),10000) >= 30: continue
		var m := Moderation.state(c)
		var targets: Array=[executor,str(contract["client"])]
		var helper:=str(contract.get("helper",""))
		if not helper.is_empty(): targets.append(helper)
		for id in targets:
			if not Moderation.banned(c,id,day): m["total_bans"]=int(m["total_bans"])+1
			m["bans"][id]=maxi(int(m["bans"].get(id,0)),day+7)
		m["serial"]=int(m["serial"])+1
		var entry := {"number":m["serial"],"target":Moderation.account_key(c,executor),"reason":"DARKNET CONTRACT","status":"BANNED","opened":day,"due":day,"closed":day,"reports":[],"ban_days":7,"account_uid":contract["uid"],"automatic":true}
		m["log"].push_front(entry)
		if executor=="you": m["personal_log"].push_front(entry.duplicate(true))
		while m["log"].size()>Moderation.MAX_LOG: m["log"].pop_back()
		while m["personal_log"].size()>256: m["personal_log"].pop_back()
		return true
	return false

# A high-skilled worker may already own a lower-rated alternative account.
# Choose one real, unlocked account at assignment; no account is generated.
static func helper_slot(c: Dictionary,owner: String,elo: int,target: int=-1) -> String:
	var p:=Trade.person(c,owner)
	if p.is_empty() or bool(p.get("faceit_no_account",false)): return ""
	var parties=load("res://scripts/npc_parties.gd")
	var best:=""
	var best_score:=2147483647
	var slots: Array=[owner]
	for alias in Accounts.aliases_for(c,owner): slots.append(str(alias["id"]))
	for slot in slots:
		var a:=helper_account(c,owner,str(slot))
		if a.is_empty() or Moderation.banned(c,str(slot),int(c.get("day",1))): continue
		var rating_elo:=int(a["elo"])
		var score:=Duo.slot_score(elo,target,rating_elo)
		if score>=0 and score<best_score and bool(parties.rating_compatible(elo,rating_elo)):
			best=str(slot)
			best_score=score
	return best

# Rebinding preserves the operator and the agreed split. Never replace
# a disputed account, switch mid-match, create accounts or move escrow.
static func helper_rebind_options(c: Dictionary,active: Dictionary,elo: int) -> Array:
	var result: Array=[]
	var owner:=str(active.get("helper",""))
	if owner.is_empty() or not _partner_valid(c,active): return result
	var day:=int(c.get("day",1))
	if Moderation.banned(c,owner,day) or actual_busy(c,owner) or worker_tier(c,Trade.person(c,owner))=="T1": return result
	var current:=str(active.get("helper_account",owner))
	if Moderation.banned(c,current,day): return result
	var slots: Array=[owner]
	for alias in Accounts.aliases_for(c,owner): slots.append(str(alias["id"]))
	for slot in slots:
		if slot==current or Moderation.banned(c,str(slot),day): continue
		var account:=helper_account(c,owner,str(slot))
		if account.is_empty(): continue
		var score:=Duo.slot_score(elo,int(active["target"]),int(account["elo"]))
		if score<0: continue
		account["score"]=score
		result.append(account)
	result.sort_custom(func(a,b):return int(a["score"])<int(b["score"]) if a["score"]!=b["score"] else str(a["slot"])<str(b["slot"]))
	return result

static func _rebind_helper(c: Dictionary,active: Dictionary,executor: String,slot: String) -> bool:
	if not Policy.is_boost(active) or int(active.get("ready_day",0))>0 or int(c.get("day",1))>int(active.get("deadline",0)) or actual_busy(c,executor) or actual_busy(c,str(active.get("client",""))): return false
	var loan:=loan_account(c,active,executor)
	if loan.is_empty(): return false
	for option in helper_rebind_options(c,active,int(loan["data"]["elo"])):
		if str(option["slot"])!=slot: continue
		active["helper_account"]=slot
		active["helper_uid"]=option["uid"]
		active["helper_account_changed_day"]=int(c.get("day",1))
		active["helper_account_changes"]=int(active.get("helper_account_changes",0))+1
		return true
	return false

static func rebind_player_helper(c: Dictionary,slot: String) -> bool:
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or progress(c).get("status")!="ACTIVE" or Accounts.active_id(c)!=str(active["slot"]) or not Accounts.signed_in(c): return false
	var owner:=str(active.get("helper",""))
	var current:=helper_account(c,owner,str(active.get("helper_account",owner)))
	if current.is_empty() or absi(int(current["elo"])-int(c.get("elo",650)))<=Duo.MAX_GAP: return false
	var rules=load("res://scripts/faceit_rules.gd")
	if not bool(rules.can_message(c,slot)): return false
	return _rebind_helper(c,active,"you",slot)

static func _repair_duo_gap(c: Dictionary,active: Dictionary,executor: String) -> void:
	var owner:=str(active.get("helper",""))
	if owner.is_empty() or not _partner_valid(c,active) or Trade.busy(c,owner) or Trade.busy(c,executor): return
	var loan:=loan_account(c,active,executor)
	if loan.is_empty(): return
	var elo:=int(loan["data"]["elo"])
	var current:=helper_account(c,owner,str(active.get("helper_account",owner)))
	if current.is_empty() or absi(int(current["elo"])-elo)<=Duo.MAX_GAP: return
	var options:=helper_rebind_options(c,active,elo)
	if not options.is_empty(): _rebind_helper(c,active,executor,str(options[0]["slot"]))

static func helper_allowed(c: Dictionary,offer: Dictionary,executor: String,helper: String,day: int,agreed_price: int=-1) -> bool:
	if not Policy.is_boost(offer) or helper==executor or not _helper_base_allowed(c,offer,helper,day): return false
	var s:=state(c)
	var p:=Trade.person(c,helper)
	var lead:=Trade.person(c,executor)
	if lead.is_empty() or Trade.busy(c,helper) or helper_slot(c,helper,int(offer["start"]),int(offer["target"])).is_empty(): return false
	var share:=helper_share(offer,agreed_price)
	if share<=0: return false
	var parties=load("res://scripts/npc_parties.gd")
	var bond: Dictionary=parties.bond(lead,p)
	var reverse: Dictionary=parties.bond(p,lead)
	if not parties.compatible(lead,p,bond) or not parties.compatible(p,lead,reverse): return false
	if maxi(int(bond["tension"]),int(reverse["tension"]))>=30 or maxi(int(bond["cooldown"]),int(reverse["cooldown"]))>day: return false
	var lead_signal:=Work.partner_signal(Work.profile(s,executor).get("partners",{}),helper,day)
	var helper_signal:=Work.partner_signal(Work.profile(s,helper).get("partners",{}),executor,day)
	if lead_signal["kind"]=="COOLDOWN" or helper_signal["kind"]=="COOLDOWN": return false
	var affinity:=minf(float(lead_signal["score"]),float(helper_signal["score"]))
	var friends: bool=parties.friends(lead,p,bond) and parties.friends(p,lead,reverse)
	var trust:=mini(int(bond["trust"]),int(reverse["trust"]))
	var familiar: bool =friends or affinity>0.0 or (mini(int(bond["games"]),int(reverse["games"]))>=3 and trust>=55)
	var needed:=Policy.estimated_maps(offer,int(lead.get("elo",650)))
	var chance:=Duo.consent_chance(share,needed,int(Market.funds(c,helper)["available"]),familiar,trust,affinity,worker_allowed(c,p,day),Work.observed_hourly(s,helper))
	return Duo.accepts(str(offer["id"]),helper,day,chance)

static func choose_helper(c: Dictionary,offer: Dictionary,executor: String,day: int,workers: Array,agreed_price: int=-1) -> String:
	if not Policy.is_boost(offer) or helper_share(offer,agreed_price)<=0: return ""
	var person:=Trade.person(c,executor)
	if person.is_empty() or worker_tier(c,person)!="": return ""
	var s:=state(c)
	var life: Dictionary=person.get("career_life",{})
	var known: Dictionary={}
	for id in life.get("relations",{}): known[id]=true
	for id in life.get("social_bonds",{}): known[id]=true
	var partners: Dictionary=Work.profile(s,executor).get("partners",{})
	var established:=false
	for id in partners:
		if Work.partner_signal(partners,str(id),day)["kind"]=="TRUSTED": established=true; break
	# A lead is more likely to share a valuable or demanding contract;
	# do not pair every cheap job or manufacture social relationships.
	var share:=helper_share(offer,agreed_price)
	var chance:=clampi(18+mini(35,share*3)+mini(15,Terms.distance(offer)/25)+(30 if established else 0),15,85)
	if posmod(hash(str(offer["id"])+"/duo/"+executor),100)>=chance: return ""
	var shortlist: Array=[]
	for w in workers:
		var id:=str(w.get("id",""))
		if id==executor or id==str(offer.get("client","")) or id.is_empty(): continue
		var candidate:=Trade.person(c,id)
		if candidate.is_empty() or Balance.skill_elo(float(candidate.get("skill",34.0)))<int(offer["target"]): continue
		if not _helper_base_allowed(c,offer,id,day): continue
		var partner_status:=Work.partner_signal(partners,id,day)
		if partner_status["kind"]=="COOLDOWN": continue
		var familiar: bool=bool(known.has(id)) or partner_status["kind"] in ["KNOWN","TRUSTED"]
		# A first paid introduction does not require the helper to register
		# as a solo worker. Prefer actual acquaintances and proven partners.
		var score:=float(rating(s,id))+float(partner_status["score"])+(50.0 if familiar else 0.0)+(10.0 if bool(w.get("worker",false)) else 0.0)
		score+=float(posmod(hash(str(offer["id"])+"/rank/"+id),21))
		shortlist.append({"id":id,"score":score})
	shortlist.sort_custom(func(a,b):return float(a["score"])>float(b["score"]) if a["score"]!=b["score"] else str(a["id"])<str(b["id"]))
	var checked:=0
	var best:=""
	var best_score:=-INF
	for entry in shortlist:
		var helper:=str(entry["id"])
		if not helper_allowed(c,offer,executor,helper,day,agreed_price): continue
		checked+=1
		var capacity:=Work.duo_capacity(person,Trade.person(c,helper),day,c,Terms.distance(offer))
		if Work.duo_capacity_allowed(capacity,Terms.distance(offer)):
			# More shared sessions and days reduce schedule risk without
			# promising wins or imposing a minimum number of played maps.
			var score:=float(entry["score"])+mini(30,int(capacity["shared"])*3)+int(capacity["days"])*3
			if score>best_score: best=helper; best_score=score
		if checked>=8: break
	return best

static func accept_npc(c: Dictionary,offer: Dictionary,executor: String,day: int,helper: String="",flexible: bool=false) -> bool:
	if not Policy.is_boost(offer): return false
	if not bool(offer.get("reserved",false)) and not Terms.valid_new_order(int(offer["start"]),int(offer["target"])): return false
	var priority:=Business.priority_workers(offer,day)
	if not Business.priority_allows(offer,executor,day): return false
	var s := state(c)
	var client := str(offer["client"])
	var person := Trade.person(c,executor)
	if bool(s.get("posted_initialized",false)) or bool(offer.get("reserved",false)):
		var posted: Dictionary=s["posted"].get(str(offer.get("id","")),{})
		if posted.is_empty() or posted!=offer or not bool(posted.get("reserved",false)) or int(posted.get("escrow",0))!=int(posted.get("price",0)) or not _valid_post(c,posted,day): return false
	if executor==str(s["active"].get("helper","")) or s["posted_clients"].has(executor) or s["npc_helpers"].has(executor): return false
	if not helper.is_empty() and worker_tier(c,person)!="": return false
	if float(person.get("condition",{}).get("fatigue",0.0))>=55.0: return false
	if executor==client or s["npc_active"].size()>=NPC_CAP or s["npc_active"].has(executor) or s["npc_clients"].has(executor) or not worker_allowed(c,person,day,priority.has(executor)): return false
	if s["npc_clients"].has(client) or s["npc_active"].has(client) or not Trade.eligible(c,client,day) or Trade.busy(c,client) or Trade.busy(c,executor): return false
	if Trade.inventory(c,executor).size()>=Accounts.LIMIT or (client!="you" and not Accounts.aliases_for(c,client).is_empty()): return false
	var uid := str(offer["uid"])
	var a := Trade.find(c,client,uid)
	var debit := Wallet.wallet(c,client)
	var credit := Wallet.wallet(c,executor)
	var cost := int(offer["price"])
	if a.is_empty() or a["locked"] or not Trade.can_transfer(c,client,a) or Trade.state(c)["listings"].has(uid) or debit.is_empty() or credit.is_empty() or cost<=0 or (not bool(offer.get("reserved",false)) and int(Market.funds(c,client)["available"])<cost): return false
	if not Ledger.unique_live_uid(c,uid,client,str(a["slot"])): return false
	var base:=order_base(offer)
	if int(a["data"]["elo"])!=int(offer["start"]) or base<=0 or cost!=Policy.quote(base,int(offer.get("budget_percent",100))): return false
	var advertised:=public_worker(c,person,int(person.get("elo",650)))
	var terms:=Policy.contract_terms(base,int(advertised["tariff"]),offer,day,flexible)
	if terms.is_empty(): return false
	var negotiated:=int(terms["quote"])
	if negotiated>cost: return false
	var partner_slot:=helper_slot(c,helper,int(offer["start"]),int(offer["target"])) if not helper.is_empty() else ""
	if not helper.is_empty() and (not helper_allowed(c,offer,executor,helper,day,negotiated) or partner_slot.is_empty() or not Work.duo_schedule(person,Trade.person(c,helper),day,c,Terms.distance(offer))): return false
	var refund:=cost-negotiated
	var capacity_curve:=npc_capacity(c,person,day,28,Terms.distance(offer)) if helper.is_empty() else Work.duo_capacity_curve(person,Trade.person(c,helper),day,c,Terms.distance(offer),28)
	var return_meta: Dictionary={}
	if client=="you":
		Accounts.picker_slots(c,true)
		return_meta=Accounts.state(c)["own"][a["slot"]].duplicate(true)
		return_meta.erase("data")
		LinkConsent.strip_account_consent(return_meta)
		return_meta.erase("darknet_contract")
		return_meta.erase("locked")
	Trade._take(c,client,a,day)
	Trade._give(c,executor,a)
	var loan := Trade.find(c,executor,uid)
	var slot := str(loan["slot"])
	var record := Accounts.alias_record(c,slot)
	record["locked"]=true
	record["darknet_contract"]=true
	if bool(offer.get("reserved",false)):
		_consume(c,offer)
		debit["balance"]=int(debit["balance"])+refund
		debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))-refund
	else:
		debit["balance"]=int(debit["balance"])-negotiated
		debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))+negotiated
	cost=negotiated
	var active := offer.duplicate(true)
	active["tariff_version"]=order_tariff_version(offer)
	active["price"]=cost
	active["advertised_elo"]=advertised["claimed"]
	active["tariff_percent"]=terms["tariff"]
	active["flexible"]=flexible
	active.merge({"executor":executor,"tier":worker_tier(c,person),"slot":slot,"accepted":day,"term":Policy.work_term(offer),"deadline":terms["due"],"start_matches":int(a["data"].get("matches",0)),"escrow":cost,"net_match_delta":0,"completed_maps":0,"ready_day":0,"settled_matches":[],"return_slot":a["slot"] if client=="you" else "","return_meta":return_meta},true)
	active["deadline"]=terms["due"]
	active["estimated_maps"]=Policy.estimated_maps(offer,int(advertised["claimed"]))
	active["scheduled_maps"]=bid_capacity(capacity_curve,day,int(terms["due"]),Terms.distance(offer),true)
	active["completion_forecast"]=Business.forecast(offer,int(advertised["claimed"]),int(active["scheduled_maps"]),int(active["deadline"])-day+1,Business.evidence(s,executor))
	active["helper"]=helper
	active["helper_account"]=partner_slot
	if not helper.is_empty():
		active["helper_uid"]=helper_account(c,helper,partner_slot).get("uid","")
		active["helper_since"]=day
	Work.plan(active,day,person,Trade.person(c,helper) if not helper.is_empty() else {},int(c.get("calendar",{}).get("minute",0)),c)
	active["account_profile_v2"]=true
	Ledger.begin_contract(s,active)
	s["npc_active"][executor]=active
	s["npc_clients"][client]=executor
	_enroll_profession(s,executor,day)
	if not helper.is_empty():
		s["npc_helpers"][helper]=executor
		_enroll_profession(s,helper,day)
	s["npc_accepted"]=int(s["npc_accepted"])+1
	return true

static func npc_progress(c: Dictionary,active: Dictionary,day: int) -> String:
	var executor := str(active["executor"])
	var a := loan_account(c,active,executor)
	if a.is_empty(): return "MISSING"
	if not Policy.is_boost(active): return "SERVICE_REMOVED"
	var helper:=str(active.get("helper",""))
	if Moderation.banned(c,executor,day) or Moderation.banned(c,str(active["client"]),day) or (not helper.is_empty() and (Moderation.banned(c,helper,day) or Moderation.banned(c,str(active.get("helper_account",helper)),day))): return "BANNED"
	if int(active.get("ready_day",0))>0: return "READY"
	if not _partner_valid(c,active) or (not helper.is_empty() and (worker_tier(c,Trade.person(c,helper))=="T1" or bool(Trade.person(c,helper).get("faceit_no_account",false)))): return "INELIGIBLE"
	if worker_tier(c,Trade.person(c,executor))=="T1": return "INELIGIBLE"
	if day>int(active["deadline"]): return "EXPIRED"
	var elo := int(a["data"]["elo"])
	var maps := mini(maxi(0,int(a["data"]["matches"])-int(active["start_matches"])),int(active.get("completed_maps",0)))
	return "READY" if Terms.distance(active)>0 and Terms.achieved(active,elo,maps)>=Terms.distance(active) else "ACTIVE"

# Called after actual match settlement for human lobbies, background and LIVE.
static func record_npc_match(c: Dictionary,record: Dictionary,match_id: String,delta: int,day: int,result: Dictionary={}) -> void:
	if not bool(record.get("darknet_contract",false)) or not bool(record.get("locked",false)): return
	var executor := str(record.get("owner",""))
	var active: Dictionary=state(c)["npc_active"].get(executor,{})
	if active.is_empty() or not Policy.is_boost(active) or active["slot"]!=record["id"] or active["uid"]!=record.get("account_uid"): return
	if not Ledger.unique_loan(state(c),active,executor) or Ledger.already_settled(state(c),active,executor) or not Ledger.match_belongs_to_loan(result,active,executor): return
	if Moderation.banned(c,executor,day) or worker_tier(c,Trade.person(c,executor))=="T1": return
	var helper:=str(active.get("helper",""))
	if not helper.is_empty() and (not _partner_valid(c,active) or Moderation.banned(c,str(active.get("helper_account",helper)),day) or not Duo.played(result,str(record["id"]),str(active.get("helper_account",helper)))): return
	# Account statistics are recorded once by the common match settlement.
	Terms.record(active,match_id,delta,int(record["elo"]),day)

static func close_npc(c: Dictionary,executor: String,day: int,cancel: bool=false) -> bool:
	var s := state(c)
	var active: Dictionary=s["npc_active"].get(executor,{})
	if active.is_empty(): return false
	if not _return_safe(c,s,active,executor): return false
	var client := str(active["client"])
	var partner:=str(active.get("helper",""))
	if actual_busy(c,executor) or actual_busy(c,client) or (not partner.is_empty() and actual_busy(c,partner)): return false
	risk(c,active,executor,day)
	var status := npc_progress(c,active,day)
	if status=="MISSING" or (status=="ACTIVE" and not cancel): return false
	if status=="ACTIVE": status="CANCELLED"
	var a := loan_account(c,active,executor)
	var debit := Wallet.wallet(c,client)
	var credit := Wallet.wallet(c,executor)
	var helper:=str(active.get("helper",""))
	var helper_wallet:=Wallet.wallet(c,helper) if not helper.is_empty() else {}
	if a.is_empty() or (client!="you" and Trade.person(c,client).is_empty()) or debit.is_empty() or credit.is_empty() or (not helper.is_empty() and helper_wallet.is_empty()): return false
	var queue=load("res://scripts/shared_faceit_queue.gd")
	var at: int=queue.stamp(day,int(c.get("calendar",{}).get("minute",0)))
	queue.leave(c,executor,at)
	if client!="you": queue.leave(c,client,at)
	var success: bool = status=="READY"
	var maps := mini(maxi(0,int(a["data"]["matches"])-int(active["start_matches"])),int(active.get("completed_maps",0)))
	var achieved:=Terms.achieved(active,int(a["data"]["elo"]),maps)
	var settlement := Terms.settlement(active,achieved,success,status in ["BANNED","SERVICE_REMOVED"])
	_record_market_boost(a,active,achieved,int(settlement["gross"]))
	Trade._take(c,executor,a,day)
	if client=="you": _restore_customer(c,a,active,day)
	else: Trade._give(c,client,a)
	var fee := int(settlement["fee"])
	var paid := int(settlement["paid"])
	var returned := int(settlement["refund"])
	var share:=Ledger.share(paid,not helper.is_empty())
	credit["balance"]=int(credit["balance"])+paid-share
	credit["darknet_service_earned"]=int(credit.get("darknet_service_earned",0))+paid-share
	if not helper.is_empty():
		helper_wallet["balance"]=int(helper_wallet["balance"])+share
		helper_wallet["darknet_service_earned"]=int(helper_wallet.get("darknet_service_earned",0))+share
		if status!="SERVICE_REMOVED": _reputation(s,helper,success,share,client)
		s["npc_helpers"].erase(helper)
	debit["balance"]=int(debit["balance"])+returned
	debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))-returned
	var counter := "npc_completed" if success else "npc_failed"
	s[counter]=int(s[counter])+1
	s["npc_paid"]=int(s["npc_paid"])+paid
	s["npc_fees"]=int(s["npc_fees"])+fee
	var row := active.duplicate(true)
	row.erase("return_meta")
	row.merge({"closed":day,"status":"COMPLETED" if success else status,"paid":paid,"executor_paid":paid-share,"helper_paid":share,"fee":fee,"refund":returned,"final_elo":a["data"]["elo"],"maps":maps})
	track_outcome(s,row,executor)
	s["npc_history"].push_front(row)
	if s["npc_history"].size()>200: s["npc_history"].pop_back()
	if status!="SERVICE_REMOVED":
		_reputation(s,executor,success,paid-share,client)
		Work.record(s,executor,client,helper,day,success,paid-share,maps,str(row["status"]),row,"LEAD")
		Work.note_customer(s,client,executor,day,str(row["status"]))
		if not helper.is_empty(): Work.record(s,helper,client,executor,day,success,share,maps,str(row["status"]),row,"DUO")
	Ledger.mark_settled(s,active,executor)
	BoosterRanking.record(c,s,row,executor)
	s["npc_active"].erase(executor)
	s["npc_clients"].erase(client)
	return true

# An optional duo cannot invalidate an otherwise legal solo contract.
# accept_npc performs all validation before transferring money or accounts.
static func assign_npc(c: Dictionary,offer: Dictionary,executor: String,day: int,helper: String="",flexible: bool=false) -> bool:
	if not helper.is_empty() and accept_npc(c,offer,executor,day,helper,flexible): return true
	return accept_npc(c,offer,executor,day,"",flexible)

# Daily market clearing, bounded independently of frame speed and UI visits.
# Matches are not generated here: the existing NPC ranked queue uses the loan.
# Refund retired services without rewriting accounts or match history.
# Old loans used owner/slot follower keys. Migrate only when the old
# account slot is demonstrably vacant; never steal another account's data.
static func has_legacy_loan_profiles(c: Dictionary) -> bool:
	var s: Dictionary=c.get("darknet_service",{})
	var human: Dictionary=s.get("active",{})
	if not human.is_empty() and not bool(human.get("account_profile_v2",false)): return true
	for row in s.get("npc_active",{}).values():
		if not bool(row.get("account_profile_v2",false)): return true
	return false

static func repair_legacy_loan_profiles(c: Dictionary) -> void:
	var s:=state(c)
	var ac:=Accounts.state(c)
	var followers=load("res://scripts/faceit_followers.gd")
	var human: Dictionary=s["active"]
	if not human.is_empty() and not bool(human.get("account_profile_v2",false)):
		var slot:=str(human.get("slot",""))
		var client:=str(human.get("client",""))
		var original:=Trade.person(c,client)
		var account: Dictionary=ac["own"].get(slot,{})
		if Ledger.unique_loan(s,human,"you") and Ledger.unique_live_uid(c,str(human.get("uid","")),"you",slot) and bool(account.get("locked",false)) and not original.is_empty() and bool(original.get("faceit_no_account",false)):
			followers.move_account(c,client,"you:"+slot)
			if not account.has("avatar_seed"):
				account["avatar_seed"]=str(original.get("faceit_avatar_seed",client))
				account["avatar_choice"]=int(original.get("faceit_avatar_choice",-1))
			var data: Dictionary=c if slot==str(ac["active"]) else account["data"]
			var social: Dictionary=data.get("faceit_social",{})
			if social.is_empty() or (social.size()==1 and social.get("friends",[]).is_empty()):
				var payload: Dictionary={"slot":client,"data":{"faceit_social":social}}
				if original.get("faceit_social") is Dictionary:
					payload["data"]["faceit_social"]=original["faceit_social"].duplicate(true)
				else: Trade._ensure_social(c,client,payload)
				data["faceit_social"]=payload["data"]["faceit_social"]
			human["account_profile_v2"]=true
	for executor in s["npc_active"]:
		var row: Dictionary=s["npc_active"][executor]
		if bool(row.get("account_profile_v2",false)): continue
		var slot:=str(row.get("slot",""))
		var client:=str(row.get("client",""))
		var account: Dictionary=ac["npc"].get(slot,{})
		if Ledger.unique_loan(s,row,str(executor)) and Ledger.unique_live_uid(c,str(row.get("uid","")),str(executor),slot) and bool(account.get("locked",false)):
			if client=="you":
				var previous:=str(row.get("return_slot",""))
				if not previous.is_empty() and not ac["own"].has(previous):
					followers.move_account(c,"you:"+previous,slot)
					var meta: Dictionary=row.get("return_meta",{})
					if not account.has("avatar_seed"):
						account["avatar_seed"]=str(meta.get("avatar_seed","you:"+str(c.get("player_name","ROOKIE"))+":"+previous))
						account["avatar_choice"]=int(meta.get("avatar_choice",-1))
						var portraits=load("res://scripts/player_portraits.gd")
						account["avatar_portrait"]=int(meta.get("avatar_portrait",portraits.choice(c) if int(account["avatar_choice"])<0 else -1))
					row["account_profile_v2"]=true
			else:
				var original:=Trade.person(c,client)
				if not original.is_empty() and bool(original.get("faceit_no_account",false)):
					followers.move_account(c,client,slot)
					if not account.has("avatar_seed"):
						account["avatar_seed"]=str(original.get("faceit_avatar_seed",client))
						account["avatar_choice"]=int(original.get("faceit_avatar_choice",-1))
					row["account_profile_v2"]=true

static func has_removed_services(c: Dictionary) -> bool:
	var s: Dictionary=c.get("darknet_service",{})
	var human: Dictionary=s.get("active",{})
	if not human.is_empty() and not Policy.is_boost(human): return true
	for key in ["posted","npc_active"]:
		for row in s.get(key,{}).values():
			if not Policy.is_boost(row): return true
	return false

static func retire_removed_services(c: Dictionary,day: int,excluded: Array=[]) -> bool:
	var s:=state(c)
	var blocked: Dictionary={}
	for id in excluded: blocked[Accounts.owner_id(str(id))]=true
	for id in s["posted"].keys():
		if not Policy.is_boost(s["posted"][id]): refund_post(c,str(id),day,"SERVICE_REMOVED")
	var human: Dictionary=s["active"]
	if not human.is_empty() and not Policy.is_boost(human) and not blocked.has("you") and not blocked.has(str(human.get("client",""))) and not blocked.has(str(human.get("helper",""))):
		close(c,false)
	for id in s["npc_active"].keys():
		var row: Dictionary=s["npc_active"][id]
		if not Policy.is_boost(row) and not blocked.has(id) and not blocked.has(str(row.get("client",""))) and not blocked.has(str(row.get("helper",""))):
			close_npc(c,str(id),day,true)
	return not has_removed_services(c)

static func daily(c: Dictionary,day: int,excluded: Array=[],tree: SceneTree=null) -> void:
	var s := state(c)
	if has_removed_services(c): retire_removed_services(c,day,excluded)
	if day<=int(s.get("last_day",0)): return
	s["last_day"]=day
	BoosterRanking.advance(c,s,day)
	var market_stats := _market_activity(s,day)
	var occupied := {}
	for id in excluded: occupied[Accounts.owner_id(str(id))]=true
	for executor in s["npc_active"].keys():
		var a: Dictionary=s["npc_active"][executor]
		if not Policy.is_boost(a): continue
		if occupied.has(executor) or occupied.has(a["client"]) or occupied.has(str(a.get("helper",""))):
			var partner:=str(a.get("helper",""))
			Work.plan(a,day,Trade.person(c,str(executor)),Trade.person(c,partner) if not partner.is_empty() else {},int(c.get("calendar",{}).get("minute",0)) if day==int(c.get("day",0)) else 0,c)
			continue
		if not a.has("extension_request"): request_extension(c,a,str(executor),day)
		if str(a["client"])!="you" and a.get("extension_request",{}).get("status","")=="PENDING":
			extend_order(c,a,str(executor),day,npc_extension_decision(c,a,str(executor),day))
		if not close_npc(c,str(executor),day):
			if npc_progress(c,a,day)=="ACTIVE": _repair_duo_gap(c,a,str(executor))
			var helper:=str(a.get("helper",""))
			Work.plan(a,day,Trade.person(c,str(executor)),Trade.person(c,helper) if not helper.is_empty() else {},int(c.get("calendar",{}).get("minute",0)) if day==int(c.get("day",0)) else 0,c)
	var human: Dictionary=s["active"]
	if not human.is_empty():
		risk(c,human,"you",day)
		if human.get("extension_request",{}).get("status","")=="PENDING":
			extend_order(c,human,"you",day,npc_extension_decision(c,human,"you",day))
		# Human settlement is performed through the saved UI transaction, except
		# terminal expiry/ban handled by the planner. No automatic payout.
	# Release stale or expired orders even if the worker market is saturated.
	for id in s["posted"].keys():
		var reason:=_invalid_post_reason(c,s["posted"][id],day)
		if reason=="ACCOUNT_CHANGED" and reprice_post(c,str(id),day): continue
		if not reason.is_empty(): refund_post(c,str(id),day,reason)
	refresh_professions(c,day)
	s["posted_initialized"]=true
	var pending_npc: int=int(s["posted"].size())-int(s["posted_clients"].has("you"))
	var post_budget := Policy.auto_post_budget(day,int(s.get("last_auto_post",-1000)),s["npc_active"].size(),pending_npc,NPC_CAP)
	var pressure := 150 if pending_npc<2 else 115
	var new_proposals:=proposals(c,MAX_OFFERS,day,pressure) if post_budget>0 else []
	for proposal in new_proposals:
		if post_budget<=0: break
		if occupied.has(proposal["client"]): continue
		var client_id:=str(proposal["client"])
		var available:=int(Market.funds(c,client_id)["available"])
		var choice:=posmod(hash(str(proposal["id"])+"/budget"),100)
		var percent:=80 if choice<20 else 130 if choice>=65 and available>=int(proposal["price"])*3 else 100
		proposal["budget_percent"]=percent if Policy.quote(int(proposal["price"]),percent)<=floori(float(available)*0.65) else 100
		if post(c,proposal,day):
			s["last_auto_post"]=day
			post_budget-=1
	if s["npc_active"].size()>=NPC_CAP: return
	var jobs: Array = []
	for job in offers(c,MAX_OFFERS,day):
		var preferred_workers := Business.priority_workers(job,day)
		var player_first := int(job.get("player_priority_until",0))>=day and (preferred_workers.is_empty() or preferred_workers.has("you"))
		if player_first or occupied.has(job["client"]) or (job["client"]=="you" and bool(job.get("manual_choice",false))): continue
		jobs.append(job)
	if jobs.is_empty(): return
	var pool:=_market_pool(c,day,occupied,{},jobs)
	var workers: Array=pool["workers"]
	var helpers: Array=pool["helpers"]
	# At most two assignments per day. Player priority and the hard cap
	# are applied before any forecast; counts describe actual evaluated bids.
	var competitors := {}
	var assigned := 0
	for job in jobs:
		if assigned>=2 or workers.is_empty() or s["npc_active"].size()>=NPC_CAP: break
		var bids: Array=[]
		if tree!=null and c.has("_identity_checkpoint_inflight"):
			bids=await ranked_bids_cooperative(workers,job,day,s,tree)
		else: bids=ranked_bids(workers,job,day,s)
		for quote in bids: competitors[str(quote["id"])]=true
		for worker in bids:
			var person:=Trade.person(c,str(worker["id"]))
			var client:=str(job["client"])
			if client!="you":
				var parties=load("res://scripts/npc_parties.gd")
				var bond: Dictionary=parties.bond(person,Trade.person(c,client))
				if int(bond.get("tension",0))>=45: continue
			var helper:=choose_helper(c,job,str(worker["id"]),day,helpers,int(worker["quote"]))
			if assign_npc(c,job,str(worker["id"]),day,helper,bool(worker["flexible"])):
				helper=str(s["npc_active"][str(worker["id"])].get("helper",""))
				workers=workers.filter(func(w):return str(w["id"])!=str(worker["id"]))
				helpers=helpers.filter(func(w):return str(w["id"])!=str(worker["id"]) and str(w["id"])!=helper)
				if not helper.is_empty(): workers=workers.filter(func(w):return str(w["id"])!=helper)
				assigned+=1
				break
	if int(market_stats["day"])==day:
		market_stats["competing_today"]=competitors.size()
		market_stats["assigned_today"]=assigned

static func _bid(worker: Dictionary,job: Dictionary,personal: Dictionary={}) -> float:
	var score:=Policy.bid(int(worker.get("claimed",0)),int(worker["rating"]),int(worker.get("tariff",100)),str(worker["tier"]),float(worker.get("fatigue",0)),int(job["price"]),order_base(job),int(job["target"]),str(job["kind"]),str(job["id"]),str(worker["id"]))
	var loyal:=55.0 if str(job.get("preferred_worker",""))==str(worker.get("id","")) and not str(worker.get("id","")).is_empty() else 0.0
	var kind:=str(personal.get("kind","UNKNOWN"))
	var affinity:=Work.affinity(worker.get("customers",{}),str(job.get("client",""))) if kind=="UNKNOWN" else float(personal.get("score",0))
	if kind=="DISTRUST": loyal=0.0
	return maxf(0.0,score+loyal+affinity) if score>=0 else score
