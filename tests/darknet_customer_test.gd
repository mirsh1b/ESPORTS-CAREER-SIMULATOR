extends SceneTree
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Fans=preload("res://scripts/faceit_followers.gd")
func _persist(_c: Dictionary)->bool: return true
func _reject(_c: Dictionary)->bool: return false
func fixture()->Dictionary:
	var c: Dictionary={"day":1,"player_name":"QA_customer","elo":650,"matches":0,"skill":35.0,"pro_career":{"balance":2500,"contract":{}},"faceit_players":[],"skin_market":{"npc":{}}}
	for i in range(1300,1400):
		var id:="npc_%04d"%i
		c["faceit_players"].append({"id":id,"name":"fictional_%d"%i,"elo":700 if i==1300 else 3000,"skill":85.0,"matches":0,"history":[],"career_life":{"club":""}})
		c["skin_market"]["npc"][id]={"balance":1000,"reserve":0,"style":"GRINDER"}
	Accounts.state(c)
	Service.state(c)
	Trade.state(c)
	return c
func _initialize()->void:
	# Pending orders from old saves keep the legacy tariff for all bidders.
	var previous_order := {"start":650,"target":750,"reserved":true,"price":3,"escrow":3,"base_price":3}
	assert(Service.order_base(previous_order)==3)
	var new_order := previous_order.duplicate(true)
	new_order["tariff_version"]=2
	new_order["price"]=4
	new_order["escrow"]=4
	new_order["base_price"]=4
	assert(Service.order_base(new_order)==4)
	assert(Service.order_base({"start":650,"target":750})==8)
	var c:=fixture()
	var uid:=Trade.slot_uid(c,"you","main")
	c["faceit_social"]={"friends":["npc_1300"],"friendship_v2":true,"blocked":["npc_1399"]}
	assert(Fans.set_follow(c,"you:main","npc_1300",true,1))
	assert(Fans.set_follow(c,"npc_1300","you:main",true,1))
	var initial:=JSON.stringify(c)
	assert(not Service.customer_action(c,"post",uid,750,_reject))
	assert(JSON.stringify(c)==initial)
	assert(not Service.customer_action(c,"post",uid,657,_persist))
	assert(not Service.customer_action(c,"post",uid,699,_persist))
	assert(JSON.stringify(c)==initial)
	assert(Service.customer_action(c,"post",uid,750,_persist))
	assert(c["pro_career"]["balance"]==2492)
	assert(not Service.customer_action(c,"post",uid,750,_persist))
	assert(not Trade.publish(c,"you",uid,500,1,true))
	var offer:=Service.customer_order(c)
	assert(int(offer["term"])==24 and int(offer["search_deadline"])==15)
	var executor:=""
	for p in c["faceit_players"]:
		if int(p["elo"])>=2500 and Service.worker_allowed(c,p,1):
			executor=str(p["id"])
			break
	assert(not executor.is_empty())
	assert(not Service.accept_npc(c,offer,executor,1,"missing_partner"))
	assert(c["pro_career"]["balance"]==2492)
	assert(Service.assign_npc(c,offer,executor,1,"missing_partner"))
	assert(Service.customer_order(c).get("helper","").is_empty())
	assert(not Accounts.has_account(c))
	var active:=Service.customer_order(c)
	assert(Accounts.picker_slots(c)[0]==Accounts.RESERVED)
	var filled: Dictionary=JSON.parse_string(JSON.stringify(c))
	filled.pro_career.balance=2900
	assert(not Accounts.create(filled,"Reserved",1))
	for position in [5,3,2,4]:
		assert(Accounts.create(filled,"Spare%d"%position,position))
	assert(Accounts.free_slots(filled)==0 and not Accounts.create(filled,"Overflow"))
	assert(filled.pro_career.balance==2500)
	assert(Service.close_npc(filled,executor,1,true))
	assert(Accounts.picker_slots(filled)==["main","alt_3","alt_2","alt_4","alt_1"])
	assert(Trade.slot_uid(filled,"you","main")==uid)
	assert(c["pro_career"]["balance"]==2500-int(active["escrow"]))
	assert(int(active["escrow"])<=int(offer["escrow"]))
	var record:=Accounts.alias_record(c,str(active["slot"]))
	assert(record["locked"] and record["account_uid"]==uid)
	assert(record["faceit_account_payload"]["faceit_social"]["friends"]==["npc_1300"])
	assert(Fans.count(c,str(active["slot"]))==1 and Fans.count(c,"you:main")==0)
	var profile:=Accounts.npc_profile(c,str(active["slot"]))
	assert(profile["faceit_social"]["friends"]==["npc_1300"] and profile["skill"]==85.0)
	# Recreate a pre-migration save and validate one-time recovery.
	active.erase("account_profile_v2")
	Fans.move_account(c,str(active["slot"]),"you:main")
	assert(Service.has_legacy_loan_profiles(c))
	Service.repair_legacy_loan_profiles(c)
	Service.repair_legacy_loan_profiles(c)
	assert(not Service.has_legacy_loan_profiles(c) and Fans.count(c,str(active["slot"]))==1)
	for i in range(4):
		record["elo"]+=25
		record["matches"]+=1
		Service.record_npc_match(c,record,"fixture_"+str(i),25,1)
		Service.record_npc_match(c,record,"fixture_"+str(i),25,1)
	active["risk_seen"]=4
	assert(active["completed_maps"]==4 and Service.npc_progress(c,active,1)=="READY")
	c=JSON.parse_string(JSON.stringify(c))
	assert(Service.close_npc(c,executor,1))
	assert(Trade.slot_uid(c,"you","main")==uid and c["elo"]==750 and c["matches"]==4)
	assert(c["skill"]==35.0 and Trade.person(c,executor)["elo"]==3000)
	assert(c["faceit_social"]["friends"]==["npc_1300"] and c["faceit_social"]["blocked"]==["npc_1399"])
	assert(Fans.count(c,"you:main")==1 and Fans.follows(c,"npc_1300","you:main"))
	assert(c["skin_market"]["npc"][executor]["balance"]==1000+int(active["escrow"])-Service.Terms.fee(int(active["escrow"]),int(active.get("tariff_version",1))))
	assert(c["pro_career"]["balance"]==2500-int(active["escrow"]) and Service.state(c)["npc_fees"]==Service.Terms.fee(int(active["escrow"]),int(active.get("tariff_version",1))))
	assert(not Service.close_npc(c,executor,1))
	assert(Service.customer_order(c).is_empty())
	# Manual customer choice uses real available quotes and revalidates the bid.
	c=fixture()
	uid=Trade.slot_uid(c,"you","main")
	assert(Service.customer_action(c,"post",uid,750,_persist,130,true))
	var bids:=Service.customer_bids(c)
	assert(not bids.is_empty())
	var distinct: Dictionary={}
	for bid in bids:
		distinct[str(bid["id"])]=true
		assert(bid.has("verified_done") and bid.has("verified_failed"))
	assert(distinct.size()<=6 and bids.size()<=12)
	var chosen: String=str(bids[0]["id"])
	var chosen_mode:=int(bool(bids[0]["flexible"]))
	assert(not Service.customer_action(c,"choose","missing",0,_persist))
	assert(not Service.customer_action(c,"choose",chosen,chosen_mode,_reject))
	var before_terms:=JSON.stringify(c)
	assert(not Service.customer_action(c,"choose",chosen,chosen_mode,_persist,100,true,{"quote":int(bids[0]["quote"])+1,"due":int(bids[0]["due"])}))
	assert(JSON.stringify(c)==before_terms)
	assert(not Service.customer_action(c,"auto","",0,_reject))
	assert(JSON.stringify(c)==before_terms)
	assert(Service.customer_action(c,"auto","",0,_persist))
	assert(not bool(Service.customer_order(c)["manual_choice"]))
	assert(not Service.customer_action(c,"choose",chosen,chosen_mode,_persist))
	assert(Service.customer_action(c,"manual","",0,_persist))
	assert(bool(Service.customer_order(c)["manual_choice"]))
	assert(Service.customer_action(c,"choose",chosen,chosen_mode,_persist,100,true,{"quote":int(bids[0]["quote"]),"due":int(bids[0]["due"])}))
	assert(Service.customer_order(c)["executor"]==chosen)
	assert(int(Service.customer_order(c)["escrow"])==int(bids[0]["quote"]))
	assert(int(Service.customer_order(c)["deadline"])==int(bids[0]["due"]))
	assert(Service.close_npc(c,chosen,1,true))
	assert(c["pro_career"]["balance"]==2500)
	# Waiting for an executor cannot consume the agreed working term.
	c=fixture()
	uid=Trade.slot_uid(c,"you","main")
	assert(Service.post_customer(c,uid,750,1,130,true))
	c["day"]=10
	var later:=Service.customer_bids(c)
	assert(not later.is_empty())
	var late: Dictionary=later[0]
	var late_id:=str(late["id"])
	assert(Service.customer_action(c,"choose",late_id,int(bool(late["flexible"])),_persist))
	assert(int(Service.customer_order(c)["deadline"])==10+int(Service.customer_order(c)["term"])+int(late["extra_days"]))
	assert(Service.close_npc(c,late_id,10,true))
	assert(c["pro_career"]["balance"]==2500)
	assert(Service.state(c)["outcome_diagnostics"]["npc"]["reasons"]["CANCELLED"]==1)
	c=fixture()
	uid=Trade.slot_uid(c,"you","main")
	assert(Service.post_customer(c,uid,750,1))
	assert(Service.customer_action(c,"cancel","",0,_persist))
	assert(Service.state(c)["outcome_diagnostics"]["unassigned"]["reasons"]["CUSTOMER_CANCELLED"]==1)
	assert(c["pro_career"]["balance"]==2500)
	# A funded NPC order is not charged twice when the hero accepts it.
	c=fixture()
	var client:="npc_1300"
	var npc_uid:=Trade.slot_uid(c,client,client)
	assert(Service.post(c,{"id":"npc_test","client":client,"uid":npc_uid,"start":700,"target":800,"price":Service.price(700,800),"term":21,"kind":"BOOST"},1))
	assert(c["skin_market"]["npc"][client]["balance"]==992)
	assert(Service.offers(c).size()==1)
	assert(Service.action(c,"accept","npc_test",_persist))
	assert(c["skin_market"]["npc"][client]["balance"]==992)
	assert(Service.state(c)["posted"].is_empty())
	assert(Service.action(c,"cancel","",_persist))
	assert(c["skin_market"]["npc"][client]["balance"]==1000)
	assert(Trade.slot_uid(c,client,client)==npc_uid)
	c=fixture()
	uid=Trade.slot_uid(c,"you","main")
	assert(Service.customer_action(c,"post",uid,750,_persist))
	assert(Service.customer_action(c,"cancel","",0,_persist))
	assert(c["pro_career"]["balance"]==2500)
	assert(Service.customer_order(c).is_empty())
	# Premium worker is excluded by a standard budget, accepted by a higher
	# explicit ceiling; the surplus is immediately released and cannot be billed twice.
	c=fixture()
	uid=Trade.slot_uid(c,"you","main")
	var premium:=""
	for p in c["faceit_players"]:
		var id:=str(p["id"])
		if int(p["elo"])<2500 or not Service.worker_allowed(c,p,1): continue
		Service.state(c)["reputation"][id]={"done":10,"failed":1,"earned":40}
		if int(Service.public_worker(c,p,int(p["elo"]))["tariff"])>=120:
			premium=id
			break
	assert(not premium.is_empty())
	var base:=Service.price(650,1650)
	assert(Service.post_customer(c,uid,1650,1))
	assert(not Service.accept_npc(c,Service.customer_order(c),premium,1))
	assert(Service.customer_action(c,"cancel","",0,_persist))
	assert(c["pro_career"]["balance"]==2500)
	assert(Service.post_customer(c,uid,1650,1,130))
	assert(int(Service.customer_order(c)["term"])==70 and int(Service.customer_order(c)["search_deadline"])==29)
	var reserve:=int(Service.customer_order(c)["escrow"])
	assert(reserve>=base and c["pro_career"]["balance"]==2500-reserve)
	assert(Service.accept_npc(c,Service.customer_order(c),premium,1))
	var charged:=int(Service.customer_order(c)["escrow"])
	assert(charged>base and charged<=reserve and c["pro_career"]["balance"]==2500-charged)
	assert(Service.close_npc(c,premium,1,true))
	assert(c["pro_career"]["balance"]==2500)
	# Rare fictional low-Elo advertiser: matching uses its public claim,
	# while the actual account and skill remain unchanged.
	c=fixture()
	uid=Trade.slot_uid(c,"you","main")
	var weak:=""
	var weak_day:=0
	var claim:=0
	for p in c["faceit_players"]:
		p["elo"]=1000
		p["skill"]=40.0
		# Low-rated workers only seek work below $250 of available funds.
		c.skin_market.npc[p.id].reserve=751
	for day in range(1,731,7):
		for p in c["faceit_players"]:
			if not Service.worker_allowed(c,p,day): continue
			var worker_profile:=Service.public_worker(c,p,1000)
			if int(worker_profile["claimed"])<2500: continue
			weak=str(p["id"])
			weak_day=day
			claim=int(worker_profile["claimed"])
			break
		if not weak.is_empty(): break
	assert(not weak.is_empty())
	c.skin_market.npc[weak].reserve=750
	assert(not Service.worker_allowed(c,Trade.person(c,weak),weak_day))
	c.skin_market.npc[weak].reserve=751
	assert(Service.worker_allowed(c,Trade.person(c,weak),weak_day))
	c["day"]=weak_day
	assert(Service.post_customer(c,uid,1650,weak_day))
	var weak_offer:=Service.customer_order(c)
	var public_worker:=Service.public_worker(c,Trade.person(c,weak),1000)
	assert(Service._bid({"id":weak,"claimed":claim,"ability":1000,"rating":50,"tariff":public_worker["tariff"],"tier":""},weak_offer)>=0)
	assert(Service.accept_npc(c,weak_offer,weak,weak_day))
	assert(int(Service.customer_order(c)["advertised_elo"])==claim)
	assert(int(Service.customer_order(c)["escrow"])<int(weak_offer["escrow"]))
	assert(int(Trade.person(c,weak)["elo"])==1000 and float(Trade.person(c,weak)["skill"])==40.0)
	assert(Service.close_npc(c,weak,weak_day,true))
	assert(c["pro_career"]["balance"]==2500)
	# An unfunded loan must never enter settlement as a reserved posting,
	# even in a legacy career before the first daily market update.
	c=fixture()
	client="npc_1300"
	npc_uid=Trade.slot_uid(c,client,client)
	executor=""
	for p in c["faceit_players"]:
		if int(p["elo"])>=2500 and Service.worker_allowed(c,p,1):
			executor=str(p["id"])
			break
	assert(not executor.is_empty())
	var forged: Dictionary={"id":"unfunded","client":client,"uid":npc_uid,"start":700,"target":800,"price":Service.price(700,800),"term":21,"kind":"BOOST","reserved":true,"escrow":Service.price(700,800)}
	var total_before:=int(c["skin_market"]["npc"][client]["balance"])+int(c["skin_market"]["npc"][executor]["balance"])
	assert(not Service.accept_npc(c,forged,executor,1))
	assert(not Service.assign_npc(c,forged,executor,1,"missing_partner"))
	assert(Service.state(c)["npc_active"].is_empty())
	assert(Trade.slot_uid(c,client,client)==npc_uid)
	assert(int(c["skin_market"]["npc"][client]["balance"])+int(c["skin_market"]["npc"][executor]["balance"])==total_before)
	# Retired pending and active services cannot be accepted and refund once.
	c=fixture()
	uid=Trade.slot_uid(c,"you","main")
	var old: Dictionary={"id":"old_down","client":"you","uid":uid,"start":650,"target":600,"price":Service.price(650,600),"kind":"DEBOOST","term":14}
	assert(not Service.post(c,old,1))
	assert(not Service.accept_npc(c,old,"npc_1301",1))
	assert(Service.ranked_bids([],old,1).is_empty())
	assert(Service.post_customer(c,uid,750,1))
	var pending: Dictionary=Service.state(c)["posted"].values()[0]
	pending["kind"]="DEBOOST"
	pending["target"]=600
	assert(Service.offers(c,20,1).is_empty())
	assert(Service.retire_removed_services(c,1))
	assert(c["pro_career"]["balance"]==2500)
	assert(Service.post_customer(c,uid,750,1))
	for p in c["faceit_players"]:
		if int(p["elo"])>=2500 and Service.worker_allowed(c,p,1):
			executor=str(p["id"])
			break
	assert(Service.assign_npc(c,Service.customer_order(c),executor,1))
	var legacy:=Service.customer_order(c)
	legacy["kind"]="DEBOOST"
	legacy["target"]=600
	var slot:=str(legacy["slot"])
	assert(Accounts.npc_profile(c,slot).is_empty())
	assert(Service.npc_progress(c,legacy,1)=="SERVICE_REMOVED")
	assert(Service.retire_removed_services(c,1))
	assert(Service.retire_removed_services(c,1))
	assert(c["pro_career"]["balance"]==2500 and Trade.slot_uid(c,"you","main")==uid)
	assert(Service.state(c)["npc_history"][0]["status"]=="SERVICE_REMOVED")
	_check_extension()
	print("PASS: hero orders, escrow rollback, NPC acceptance, account return, real settlement, budget ceiling and refund, rare claimed-Elo mismatch, solo fallback and unfunded escrow rejected")
	quit()

func _check_extension()->void:
	var c:=fixture()
	var uid:=Trade.slot_uid(c,"you","main")
	assert(Service.post_customer(c,uid,750,1))
	var executor:=""
	for person in c["faceit_players"]:
		if int(person["elo"])>=2500 and Service.worker_allowed(c,person,1):
			executor=str(person["id"])
			break
	assert(not executor.is_empty())
	assert(Service.assign_npc(c,Service.customer_order(c),executor,1))
	var job:=Service.customer_order(c)
	var record:=Accounts.alias_record(c,str(job["slot"]))
	for i in range(3):
		var delta: int=[25,25,0][i]
		record["elo"]+=delta
		record["matches"]+=1
		Service.record_npc_match(c,record,"extension_fixture_"+str(i),delta,1)
	var old_due:=int(job["deadline"])
	var cost:=int(job["escrow"])
	c["day"]=old_due-4
	assert(not Service.customer_action(c,"extend","",0,_persist))
	assert(Service.request_extension(c,job,executor,int(c["day"])))
	assert(not Service.request_extension(c,job,executor,int(c["day"])))
	var before:=JSON.stringify(c)
	assert(not Service.customer_action(c,"extend","",0,_reject))
	assert(JSON.stringify(c)==before)
	var declined: Dictionary=c.duplicate(true)
	assert(Service.customer_action(declined,"decline_extension","",0,_persist))
	assert(int(Service.customer_order(declined)["deadline"])==old_due)
	assert(Service.customer_order(declined)["extension_request"]["status"]=="DECLINED")
	assert(not Service.customer_action(declined,"extend","",0,_persist))
	assert(Service.customer_action(c,"extend","",0,_persist))
	job=Service.customer_order(c)
	assert(int(job["deadline"])==old_due+Service.Business.extension_days(job))
	assert(int(job["escrow"])==cost and int(job["target"])==750)
	assert(job["extension_request"]["status"]=="ACCEPTED")
	assert(not Service.customer_action(c,"extend","",0,_persist))
	print("PASS: negotiated extension, decline, rollback, one-time approval, unchanged escrow")
