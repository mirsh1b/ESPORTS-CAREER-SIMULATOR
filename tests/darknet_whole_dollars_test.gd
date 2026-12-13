extends SceneTree
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Terms=preload("res://scripts/darknet_service_terms.gd")
const Work=preload("res://scripts/darknet_work_history.gd")
func _initialize()->void:
	for price in range(1,10001):
		var settlement:=Terms.settlement({"start":650,"target":750,"escrow":price},100,true)
		assert(settlement["fee"]==Trade.fee(price) and settlement["paid"]+settlement["fee"]==price)
		assert(int(settlement["fee"])*20<=price)
		var current:=Terms.settlement({"start":650,"target":750,"escrow":price,"tariff_version":Terms.TARIFF_VERSION},100,true)
		assert(current["fee"]==Terms.fee(price) and current["paid"]+current["fee"]==price)
		assert(current["fee"]==mini(price,maxi(1,floori(float(price)*0.08))))
		var v4:=Terms.settlement({"start":650,"target":750,"escrow":price,"tariff_version":4},100,true)
		assert(v4["fee"]==mini(price,maxi(1,floori(float(price)*0.20))))
	var c: Dictionary={"day":1,"player_name":"QA","elo":650,"matches":0,"skill":35.0,"pro_career":{"balance":1000,"contract":{}},"faceit_players":[{"id":"npc_1300","name":"QA_NPC","elo":1000,"matches":0,"history":[],"skill":35.0}],"skin_market":{"npc":{"npc_1300":{"balance":1000,"reserve":0}}}}
	Accounts.state(c)
	var uid:=Trade.slot_uid(c,"npc_1300","npc_1300")
	var job: Dictionary={"id":"reprice","client":"npc_1300","uid":uid,"start":1000,"target":1200,"price":Service.price(1000,1200),"term":21,"kind":"BOOST"}
	assert(Service.post(c,job,1))
	var s:=Service.state(c)
	var original:=int(s["posted"]["reprice"]["escrow"])
	var p:=Trade.person(c,"npc_1300")
	p["elo"]=1100
	assert(Service.reprice_post(c,"reprice",2))
	var row: Dictionary=s["posted"]["reprice"]
	assert(row["start"]==1100 and row["target"]==1200 and row["search_deadline"]==22)
	assert(int(row["escrow"])<original and int(c["skin_market"]["npc"]["npc_1300"]["balance"])+int(row["escrow"])==1000)
	p["elo"]=950
	assert(Service.reprice_post(c,"reprice",3))
	assert(int(row["escrow"])>original and int(c["skin_market"]["npc"]["npc_1300"]["balance"])+int(row["escrow"])==1000)
	assert(Service.refund_post(c,"reprice",3))
	assert(c["skin_market"]["npc"]["npc_1300"]["balance"]==1000)
	assert(Service.post_customer(c,Trade.slot_uid(c,"you","main"),850,1))
	var hero:=Service.customer_order(c)
	c["elo"]=600
	assert(not Service.reprice_post(c,str(hero["id"]),2))
	assert(c["pro_career"]["balance"]==1000-int(hero["escrow"]))
	var memory: Dictionary={}
	Work.note_customer(memory,"client","worker",1,"COMPLETED")
	Work.note_customer(memory,"client","",25,"UNASSIGNED")
	assert(Work.repeat_interest(Work.customer(memory,"client"))==60)
	print("PASS: 10000 whole-dollar commissions; funded repricing, refund, human budget and loyalty")
	quit()
