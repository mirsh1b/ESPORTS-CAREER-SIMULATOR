extends SceneTree
const Market=preload("res://scripts/skin_market.gd")
const Cases=preload("res://scripts/skin_cases.gd")
const Catalog=preload("res://scripts/skin_catalog.gd")

func _initialize() -> void:
	var p := {"id":"npc_case_test","elo":2300}
	var c := {"day":1,"pro_career":{"balance":1000000},"faceit_players":[p]}
	Market.bootstrap(c,1)
	var s := Market.state(c)
	var stock: Dictionary=s["stock"].duplicate()
	var all := {}
	for index in range(3):
		assert(Cases.price(s,index)>0)
		for tier in range(5):
			var pool := Cases.pool(index,tier)
			assert(not pool.is_empty())
			for key in pool:
				assert(not all.has(key))
				all[key]=true
	assert(all.size()==Catalog.ITEMS.size()-1)
	_test_series(all)
	var price := Cases.price(s,0)
	var cash := Market.wallet(c)
	var snapshot := JSON.stringify(c)
	assert(Cases.open_player(c,0,price+1).is_empty())
	assert(JSON.stringify(c)==snapshot)
	c["faceit_accounts"]={"active":"alt"}
	assert(Cases.open_player(c,0,price).is_empty())
	c["faceit_accounts"]={"active":"main","own":{"main":{"account_uid":"faceit_you_main"}}}
	for i in range(Cases.MAX_DAILY):
		var result := Cases.open_player(c,0,price)
		assert(not result.is_empty())
		cash-=price-int(result["payout"])
		assert(Market.wallet(c)==cash)
	assert(Cases.remaining(c)==0 and Cases.open_player(c,0,price).is_empty())
	assert(int(s["case_total"])==3 and int(s["case_player_total"])==3)
	var saved: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(Cases.remaining(saved)==0)
	assert(saved["skin_market"]["case_last"]["id"]==s["case_last"]["id"])
	c["day"]=2
	assert(Cases.remaining(c)==Cases.MAX_DAILY)
	var f := Market.finance(c,p)
	f["balance"]=1000000
	f["opening"]=1000000
	var rng := RandomNumberGenerator.new()
	rng.seed=1234
	for i in range(50):
		var result := Cases.open_npc(s,f,0,rng,2,p["id"])
		assert(not result.is_empty())
	assert(int(s["case_npc"])==50)
	assert(int(f["balance"])==int(f["opening"])+int(f["sold_skin"])-int(f["spent_skin"]))
	var counts := {}
	for key in s["own"]: counts[key]=int(counts.get(key,0))+1
	for key in f["ids"]: counts[key]=int(counts.get(key,0))+1
	for key in stock:
		assert(int(s["stock"][key])+int(counts.get(key,0))==int(stock[key])+int(s["case_minted"].get(key,0)))
	var total := 0
	for n in s["case_minted"].values(): total+=int(n)
	assert(total==int(s["case_total"]))
	assert(s["player_history"].size()==3)
	var draws: Array=[]
	for index in range(3):
		var counts_by_tier := [0,0,0,0,0]
		for i in range(100000):
			var roll := Cases._roll(index,rng)
			counts_by_tier[int(roll["tier"])]+=1
		var cost := Cases.price(s,index)
		var ev := Cases.expected_value(s,index)
		var loss := Cases.loss_probability(s,index)
		assert(ev<float(cost)*0.62 and loss>0.70)
		for i in range(5):
			var expected := int(Cases.ODDS[index][i])*10
			assert(absf(float(counts_by_tier[i]-expected))<maxf(15.0,6.0*sqrt(float(expected))))
		draws.append(counts_by_tier)
		print("CASE BALANCE %s price=%d ev=%.2f loss=%.3f draws=%s"%[Cases.LABELS[index],cost,ev,loss,counts_by_tier])
	_test_account_isolation()
	_test_batch()
	_test_insolvent_exchange()
	print("PASS: skin cases pools, daily limits, settlement, duplicate handling, cash, new item accounting, reload and odds; draws=",draws)
	quit()

func _test_insolvent_exchange() -> void:
	var c := {"day":1,"pro_career":{"balance":1000000},"faceit_players":[]}
	Market.bootstrap(c,1)
	var s := Market.state(c)
	var rare := str(Cases.pool(2,4)[0])
	s["stock"][rare]=1
	assert(Market.buy(c,rare))
	var cost := Cases.price(s,2)
	assert(Market.sell_price(rare,c)>cost)
	s["treasury"]=0
	var snapshot := JSON.stringify(c)
	var rng := RandomNumberGenerator.new()
	rng.seed=1234
	var before := rng.state
	assert(Cases._settle(s,s["own"],2,cost,rng,1,"you").is_empty())
	assert(rng.state==before and JSON.stringify(c)==snapshot)
	assert(Cases.open_player(c,2,cost).is_empty())
	assert(JSON.stringify(c)==snapshot)
	s["treasury"]=100000000
	c["pro_career"]["balance"]=cost-1
	snapshot=JSON.stringify(c)
	assert(Cases.open_player(c,2,cost).is_empty())
	assert(JSON.stringify(c)==snapshot)

func _test_batch() -> void:
	var c := {"day":1,"pro_career":{"balance":1000000},"faceit_players":[]}
	Market.bootstrap(c,1)
	var s := Market.state(c)
	var cost := Cases.price(s,2)
	var starting := Market.wallet(c)
	var stock: Dictionary=s["stock"].duplicate()
	var snapshot := JSON.stringify(c)
	assert(Cases.open_batch(c,2,2,cost*2).is_empty())
	assert(Cases.open_batch(c,2,3,cost*3-1).is_empty())
	assert(JSON.stringify(c)==snapshot)
	c["pro_career"]["balance"]=cost*3-1
	snapshot=JSON.stringify(c)
	assert(Cases.open_batch(c,2,3,cost*3).is_empty() and JSON.stringify(c)==snapshot)
	c["pro_career"]["balance"]=starting
	s["treasury"]=0
	snapshot=JSON.stringify(c)
	assert(Cases.open_batch(c,2,3,cost*3).is_empty() and JSON.stringify(c)==snapshot)
	s["treasury"]=100000000
	var results := Cases.open_batch(c,2,3,cost*3)
	assert(results.size()==3 and s["case_last_batch"].size()==3)
	var payout := 0
	for result in results: payout+=int(result["payout"])
	assert(Market.wallet(c)==starting-cost*3+payout)
	assert(int(s["treasury"])==100000000+cost*3-payout)
	assert(int(s["case_total"])==3 and int(s["case_player_total"])==3 and int(s["case_player_spent"])==cost*3)
	assert(s["player_history"].size()==3)
	for key in stock:
		assert(int(s["stock"][key])+(1 if key in s["own"] else 0)==int(stock[key])+int(s["case_minted"].get(key,0)))
	assert(Cases.remaining(c)==0 and Cases.open_batch(c,2,3,cost*3).is_empty())
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(restored["skin_market"]["case_last_batch"].size()==3 and Cases.remaining(restored)==0)
	c["day"]=2
	assert(not Cases.open_player(c,2,cost).is_empty())
	snapshot=JSON.stringify(c)
	assert(Cases.open_batch(c,2,3,cost*3).is_empty() and JSON.stringify(c)==snapshot)

func _test_account_isolation() -> void:
	var c := {"day":1,"pro_career":{"balance":1000000},"faceit_players":[],"faceit_accounts":{"active":"main","own":{"main":{"account_uid":"faceit_you_main"},"alt_1":{"account_uid":"test_alt_uid"}}}}
	var s := Market.state(c)
	var id := str(Catalog.ITEMS[0]["id"])
	s["stock"][id]=2
	assert(Market.buy(c,id))
	c["faceit_accounts"]["active"]="alt_1"
	assert(Market.inventory(c,{"id":"you"}).is_empty())
	assert(not Market.sell(c,id))
	assert(Market.buy(c,id))
	var result := Cases.open_player(c,0,Cases.price(s,0))
	assert(not result.is_empty() and result["owner"]=="test_alt_uid")
	assert(Cases.remaining(c)==2)
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(Market.inventory(restored,{"id":"you"}).has(id))
	assert(Cases.account_results(restored).size()==1)
	restored["faceit_accounts"]["active"]="main"
	assert(Market.inventory(restored,{"id":"you"})==[id])
	assert(Cases.account_results(restored).is_empty())
	assert(Cases.remaining(restored)==2)
	assert(Market.sell(restored,id))
	restored["faceit_accounts"]["active"]="alt_1"
	assert(Market.inventory(restored,{"id":"you"}).has(id))
	restored["faceit_accounts"]["signed_in"]=false
	assert(not Market.sell(restored,id))
	assert(Cases.open_player(restored,0,Cases.price(s,0)).is_empty())

func _test_series(playable: Dictionary) -> void:
	var c := {"day":1,"pro_career":{"balance":1000000}}
	var s := Market.state(c)
	assert(Cases.LABELS.size()==30)
	var seen := {}
	for index in range(Cases.CLASSIC_COUNT,Cases.LABELS.size()):
		var metadata: Dictionary=Cases.Series.ROWS[index-Cases.CLASSIC_COUNT]
		assert(not seen.has(metadata.name))
		seen[metadata.name]=true
		var ids := {}
		var probability := 0.0
		for tier in 5:
			var group := Cases.pool(index,tier)
			assert(group.is_empty()==(Cases.ODDS[index][tier]==0))
			for id in group:
				assert(playable.has(id) and not ids.has(id))
				assert(Cases.item_probability(index,id)>0)
				if metadata.section==1: assert(Market.item(id).weapon==metadata.name)
				probability+=Cases.item_probability(index,id)
				ids[id]=true
		assert(ids.size()==metadata.items.size() and is_equal_approx(probability,1.0))
		var price := Cases.price(s,index)
		assert(price>Cases.expected_value(s,index) and Cases.loss_probability(s,index)<1)
		c.day+=1
		var results := Cases.open_batch(c,index,3,price*3)
		assert(results.size()==3 and Cases.remaining(c)==0)
		for result in results: assert(ids.has(result.id) and result.case==index)
		assert(s.case_feed[0].id==results.back().id and s.case_feed.size()<=12)
	assert(Cases.price(s,Cases.LABELS.size())==0 and Cases.pool(-1,0).is_empty())
