extends SceneTree
# Bounded production-model fixture. No matches, live simulation, real saves
# or repeated daily advancement. The funded scenario uses synthetic wallets.
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Service = preload("res://scripts/darknet_service.gd")
const Finance = preload("res://scripts/skin_market.gd")
const Policy = preload("res://scripts/darknet_worker_policy.gd")
const Rank = preload("res://scripts/darknet_booster_ranking.gd")
const Ledger = preload("res://scripts/darknet_order_ledger.gd")
const Terms = preload("res://scripts/darknet_service_terms.gd")
const Wallet = preload("res://scripts/faceit_registration.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Trade = preload("res://scripts/darknet_trade.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Godot may return from a failed assertion without terminating SceneTree.
	# Require each phase to finish explicitly before printing the final PASS.
	if not _policy() or not _exchange() or not _month() or not _prize_scale() or not _settlement():
		push_error("AnyELO fixture did not finish every phase.")
		quit(1)
		return
	if "validate-ui" in OS.get_cmdline_user_args():
		var desk := load("res://scripts/darknet/desk.gd") as Script
		if desk==null or not desk.can_instantiate():
			push_error("Native AnyELO UI and ranking must compile.")
			quit(1)
			return
	print("PASS: AnyELO market capacity, verified receipts and monthly awards.")
	quit()

func _policy() -> bool:
	assert(Policy.auto_post_budget(20,19,0,0,12)==2)
	assert(Policy.auto_post_budget(20,19,0,2,12)==0)
	assert(Policy.auto_post_budget(20,18,0,2,12)==1)
	assert(Policy.auto_post_budget(20,17,12,0,12)==1)
	assert(Policy.auto_post_budget(20,17,12,2,12)==0)
	for active in range(13):
		for pending in range(9):
			var amount := Policy.auto_post_budget(20,15,active,pending,12)
			assert(amount>=0 and amount<=2)
			if amount>0: assert(pending+amount<=6 and active+pending+amount<=16)
	for kind in [0,1,2]:
		var days := 0
		for day in range(1,8):
			days+=int(Policy.market_shift("npc_1453",day,250 if kind==0 else 0,kind==2))
		assert(days==kind+2)
	return true

func _exchange() -> bool:
	var c := Data.fresh_career()
	World.ensure_world(c,Callable(),false)
	Finance.bootstrap(c,1)
	var baseline: Array = c.get("faceit_players",[])
	var s := Service.state(c)
	assert(Service.proposals(c,20,1).is_empty(),"No autonomous demand can spend unearned or reserved cash")
	Service.daily(c,1)
	var first := _measure(c,s,1)
	assert(first["pending"]==0 and first["active"]==0)
	print("ANYELO_CHECKPOINT ",JSON.stringify({"phase":"authored_fresh_market","game_day":1,"population":baseline.size(),
		"enrolled":first["enrolled"],"ready":first["ready"],"pending":first["pending"],"active":first["active"]}))

	# Synthetic established economy at two representative market ticks.
	# Everyone still uses the real production account, rules and reserve.
	for p in baseline:
		var w := Wallet.wallet(c,str(p["id"]))
		if w.is_empty(): continue
		w["balance"]=int(w.get("reserve",0))+320 if not Service.worker_tier(c,p).is_empty() or posmod(str(p["id"]).hash(),3)!=0 else int(w.get("reserve",0))
	c["day"]=30
	var old_proposals := Service.proposals(c,20,30).size()
	var warm_proposals := Service.proposals(c,20,30,150).size()
	var old_quota := int(s.get("last_auto_post",-1000))<30
	Service.daily(c,30)
	assert(int(s["market_activity_v2"]["posted_today"])==2 and s["posted"].size()==2)
	var warm := _measure(c,s,30)
	assert(warm["active"]==0,"Same-day offers remain available to the player")
	var snapshot: Dictionary = s["posted"].duplicate(true)
	for row in snapshot.values():
		var wallet := Wallet.wallet(c,str(row["client"]))
		assert(int(row["player_priority_until"])==30 and int(row["escrow"])==int(row["price"]))
		assert(int(wallet["balance"])>=int(wallet["reserve"]))
		assert(int(wallet["darknet_service_spent"])==int(row["escrow"]))
	var known: Dictionary = s["worker_lifecycle"]
	s["worker_lifecycle"]={}
	var prior_ready := _ready(c,known,30)
	s["worker_lifecycle"]=known
	assert(int(warm["ready"])>=prior_ready,"The established roster does not lose its prior eligible workers")
	Service.daily(c,30)
	assert(s["posted"]==snapshot and int(s["market_activity_v2"]["posted_today"])==2,"A retry cannot escrow twice")
	print("ANYELO_CHECKPOINT ",JSON.stringify({"phase":"synthetic_funded_market","game_day":30,"population":baseline.size(),
		"enrolled":warm["enrolled"],"old_weekly_ready_same_active_roster":prior_ready,"ready":warm["ready"],
		"old_proposals_max20":old_proposals,"boosted_proposals_max20":warm_proposals,"old_quota":int(old_quota),
		"pending":warm["pending"],"active":warm["active"]}))
	c["day"]=31
	Service.daily(c,31)
	var following := _measure(c,s,31)
	assert(following["pending"]<=2 and following["active"]<=2 and s["market_activity_v2"]["posted_today"]==0)
	assert(following["pending"]+following["active"]==2)
	print("ANYELO_CHECKPOINT ",JSON.stringify({"phase":"autopick_next_tick","game_day":31,"enrolled":following["enrolled"],
		"ready":following["ready"],"pending":following["pending"],"active":following["active"],
		"bidders":s["market_activity_v2"]["competing_today"],"assigned":s["market_activity_v2"]["assigned_today"]}))
	return true

func _ready(c: Dictionary,known: Dictionary,day: int) -> int:
	var aliases := Accounts.aliases_by_owner(c)
	var count := 0
	for p in c.get("faceit_players",[]):
		var id := str(p["id"])
		if known.get(id,{}).get("phase")!="ACTIVE": continue
		if Service.worker_allowed(c,p,day) and Service.worker_market_open(c,p,aliases.get(id,[]).size()): count+=1
	return count

func _measure(c: Dictionary,s: Dictionary,day: int) -> Dictionary:
	return {"enrolled":s["worker_lifecycle"].size(),"ready":_ready(c,s["worker_lifecycle"],day),
		"pending":s["posted"].size(),"active":s["npc_active"].size()}

func _row(serial: int,client: String,closed: int,gap: int,status: String="COMPLETED") -> Dictionary:
	return {"id":"fixture_"+str(serial),"uid":"account_"+client,"client":client,"accepted":maxi(1,closed-1),
		"settlement_serial":serial,"closed":closed,"status":status,"kind":"BOOST","start":650,
		"target":650+gap,"final_elo":650+gap,"net_match_delta":gap,"maps":2,"paid":9}

func _entry(c: Dictionary,s: Dictionary,row: Dictionary,executor: String) -> bool:
	Ledger.mark_settled(s,row,executor)
	return Rank.record(c,s,row,executor)

func _month() -> bool:
	var c := {"day":30,"pro_career":{"balance":100},"skin_market":{"npc":{
		"npc_1200":{"balance":100},"npc_1201":{"balance":100},"npc_1202":{"balance":100}}},
		"darknet_service":{"history":[_row(90,"old",6,50)],"player_profile":{"nickname":"TestShift"}}}
	var s: Dictionary = c["darknet_service"]
	Rank.advance(c,s,30)
	assert(not _entry(c,s,_row(1,"old",5,100),"you"),"No old contract backfill")
	assert(not _entry(c,s,_row(2,"active",30,100,"ACTIVE"),"you"))
	assert(not _entry(c,s,_row(3,"cancelled",30,100,"CANCELLED"),"you"))
	assert(not _entry(c,s,_row(4,"you",30,100),"you"),"A worker cannot rank a self order")
	assert(not Rank.record(c,s,_row(5,"no_receipt",30,100),"you"),"Requires the canonical settlement receipt")
	var net_missing := _row(6,"no_matches",30,100)
	net_missing["net_match_delta"]=25
	assert(not _entry(c,s,net_missing,"you"))
	var one := _row(7,"c1",30,75)
	assert(_entry(c,s,one,"you"))
	assert(not Rank.record(c,s,one,"you"),"One receipt cannot count twice")
	assert(_entry(c,s,_row(8,"c1",30,100),"you"))
	assert(not _entry(c,s,_row(9,"c1",30,50),"you"))
	assert(_entry(c,s,_row(10,"c2",30,100),"you"))
	assert(_entry(c,s,_row(11,"c1",30,100),"npc_1200"))
	assert(_entry(c,s,_row(12,"c2",30,150),"npc_1200"))
	assert(_entry(c,s,_row(13,"c1",30,100),"npc_1201"))
	assert(_entry(c,s,_row(14,"c2",30,100),"npc_1201"))
	assert(_entry(c,s,_row(15,"c3",30,300),"npc_1202"))
	var before := s.duplicate(true)
	var current := Rank.snapshot(c,s,30,1)
	var rows: Array = current["rows"]
	assert(not current["closed"] and rows.size()==4 and s==before)
	assert(current["prizes"]==[90,60,30] and rows[0]["prize"]==90 and rows[1]["prize"]==60 and rows[2]["prize"]==30)
	assert(rows[0]["elo"]==250 and rows[1]["alias"]=="TestShift" and rows[1]["clients"]==2 and rows[2]["elo"]==200)
	assert(not rows[0].has("id") and Wallet.wallet(c,"you")["balance"]==100)
	assert(Rank.snapshot(c,s,32,32)["rows"].is_empty(),"Midnight must not show last month's rows as live")
	c=JSON.parse_string(JSON.stringify(c))
	s=c["darknet_service"]
	c["day"]=32
	Rank.advance(c,s,32)
	assert(Wallet.wallet(c,"npc_1200")["balance"]==190 and Wallet.wallet(c,"you")["balance"]==160)
	assert(Wallet.wallet(c,"npc_1201")["balance"]==130 and Wallet.wallet(c,"npc_1202")["balance"]==100)
	assert(int(Wallet.wallet(c,"npc_1200")["darknet_ranking_earned"])+int(Wallet.wallet(c,"you")["darknet_ranking_earned"])+int(Wallet.wallet(c,"npc_1201")["darknet_ranking_earned"])==180)
	var receipts := Rank.paid_receipts(s)
	assert(receipts==[{"day":32,"start":1,"place":2,"paid":60}])
	assert(s["history"].size()==1,"Original history is unchanged")
	c=JSON.parse_string(JSON.stringify(c))
	s=c["darknet_service"]
	s["player_profile"]["nickname"]="LaterAlias"
	Rank.advance(c,s,32)
	assert(not Rank.record(c,s,one,"you"),"Old period cannot reopen after restore")
	assert(Rank.snapshot(c,s,32,1)["rows"][1]["alias"]=="TestShift" and Wallet.wallet(c,"you")["balance"]==160)
	assert(Rank.periods(s,32)==[32,1])
	Rank.advance(c,s,63)
	assert(Rank.snapshot(c,s,63,32)["rows"].is_empty() and Rank.paid_receipts(s).size()==1,"An empty podium pays nobody")
	return true

func _prize_scale() -> bool:
	# A legacy pilot save has a finished calendar month awaiting its first
	# economy tick. It still owes the old amount, not the current scale.
	var c := {"day":32,"pro_career":{"balance":100},"darknet_service":{
		Rank.KEY:{"since":1,"start":1,"sequence":1,"seen":{},"archive":{},
			"scores":{"you":{"clients":{"legacy":100},"elo":100,"sequence":1}}}}}
	var s: Dictionary = c["darknet_service"]
	Rank.advance(c,s,32)
	assert(Wallet.wallet(c,"you")["balance"]==118)
	var past := Rank.snapshot(c,s,32,1)
	assert(past["closed"] and past["prizes"]==[18,12,6] and past["rows"][0]["paid"]==18)
	assert(Rank.snapshot(c,s,32,32)["prizes"]==[90,60,30])
	# Also emulate a legacy save that already settled December before the
	# upgrade. The live January leaderboard uses the new amounts at closing.
	s[Rank.KEY].erase("prize_scale_from")
	assert(_entry(c,s,_row(101,"current",32,50),"you"))
	assert(Rank.snapshot(c,s,32,32)["rows"][0]["prize"]==90)
	c=JSON.parse_string(JSON.stringify(c))
	s=c["darknet_service"]
	var saved_old: Dictionary = s[Rank.KEY]["archive"]["1"].duplicate(true)
	c["day"]=63
	Rank.advance(c,s,63)
	Rank.advance(c,s,63)
	assert(s[Rank.KEY]["archive"]["1"]==saved_old)
	assert(int(Rank.snapshot(c,s,63,1)["rows"][0]["paid"])==18 and int(Rank.snapshot(c,s,63,32)["rows"][0]["paid"])==90)
	assert(Wallet.wallet(c,"you")["balance"]==208 and Rank.paid_receipts(s).size()==2)
	return true

func _settlement() -> bool:
	var c := {"day":1,"player_name":"QA","elo":650,"matches":0,"skill":34.0,"pro_career":{"balance":0,"contract":{}},
		"faceit_players":[],"skin_market":{"npc":{}}}
	for i in range(1200,1260):
		var id := "npc_%04d"%i
		c["faceit_players"].append({"id":id,"name":"fictional_%d"%i,"elo":3700 if i<1250 else 3100,
			"matches":10,"history":[],"skill":50.0,"career_life":{"club":""}})
		c["skin_market"]["npc"][id]={"balance":500,"reserve":100}
	Accounts.state(c)
	var client := "npc_1258"
	var uid := Trade.slot_uid(c,client,client)
	var old_price := Terms.quote(3100,3200,5)
	assert(old_price==150 and Service.price(3100,3200)==100)
	var job := {"id":"rank_real_loan","client":client,"uid":uid,"start":3100,"target":3200,"price":old_price,"kind":"BOOST",
		"tariff_version":5,"escrow":old_price,"created":1,"search_deadline":15,"deadline":15,"term":24,"budget_percent":100}
	var s := Service.state(c)
	# Assemble the old funded fixture through the real escrow ledger.
	assert(Ledger.reserve(s,Wallet.wallet(c,client),job))
	s["posted_initialized"]=true
	var executor := ""
	for p in c["faceit_players"].slice(0,50):
		if Service.worker_allowed(c,p,1) and Service.public_worker(c,p,3700)["tariff"]==100:
			executor=str(p["id"])
			break
	assert(not executor.is_empty())
	var funded: Dictionary = s["posted"]["rank_real_loan"]
	assert(Service.accept_npc(c,funded,executor,1))
	assert(Rank.snapshot(c,s,1,1)["rows"].is_empty())
	var active: Dictionary = s["npc_active"][executor]
	var slot := str(active["slot"])
	var account := Accounts.alias_record(c,slot)
	var escrow := int(active["escrow"])
	assert(escrow==old_price and int(active["tariff_version"])==5)
	account["elo"]=3200
	account["matches"]=int(active["start_matches"])+2
	Service.record_npc_match(c,account,"settlement_fixture_a",50,1)
	Service.record_npc_match(c,account,"settlement_fixture_b",50,1)
	active["risk_seen"]=2
	assert(Service.npc_progress(c,active,1)=="READY" and Service.close_npc(c,executor,1))
	var rows: Array = Rank.snapshot(c,s,1,1)["rows"]
	assert(rows.size()==1 and int(rows[0]["elo"])==100)
	var wallet := Wallet.wallet(c,executor)
	assert(wallet["balance"]==500+escrow-Terms.fee(escrow,int(active["tariff_version"])))
	assert(not Service.close_npc(c,executor,1) and wallet["balance"]==638)
	return true
