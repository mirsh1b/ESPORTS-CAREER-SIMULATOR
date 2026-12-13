extends SceneTree
const Market = preload("res://scripts/faceit_account_market.gd")

func _initialize() -> void:
	var last := 0
	for elo in range(400,4501):
		var price := Market.quote({"elo":elo,"matches":100,"created":1},365)
		assert(price>=last)
		last=price
	assert(Market.base_price(1000)==50)
	assert(Market.base_price(1200)==86)
	assert(Market.base_price(1500)==140)
	assert(Market.base_price(2000)==442)
	assert(Market.base_price(2500)==765)
	assert(Market.max_listing_price(1200)==116)
	assert(Market.max_listing_price(2000)==597)
	var boosted_account: Dictionary={"elo":3000,"matches":20,"darknet_boosted_elo":500,"darknet_boost_base_elo":2500,"darknet_boost_match_start":20}
	assert(Market.market_elo(boosted_account)==2500)
	boosted_account["matches"]=70
	assert(Market.market_elo(boosted_account)==3000)
	assert(Market.base_price(2750)==1105)
	assert(Market.base_price(3000)==1530)
	assert(Market.base_price(3500)==2720)
	assert(Market.base_price(4000)==4760)
	assert(Market.base_price(4500)==8160)
	assert(Market.base_price(5000)==14960)
	assert(Market.quote({"elo":650,"matches":0},1)<100)
	assert(Market.quote({"elo":3000,"permanent_ban":true},1)==0)
	var sample := {"elo":2500,"matches":100,"created":1}
	assert(Market.quote(sample,365,100,0)>Market.quote(sample,365,0,100))
	var c := {"pro_career":{"balance":99},"skin_market":{"npc":{"npc_1":{"balance":500,"reserve":200,"style":"GRINDER"}}},"faceit_players":[],"faceit_accounts":{"npc":{}}}
	assert(not Market.can_buy(c,"you",100,0))
	assert(Market.can_buy(c,"npc_1",300,2))
	assert(not Market.can_buy(c,"npc_1",301,2))
	assert(Market.can_buy(c,"npc_1",1,3))
	assert(Market.can_buy(c,"npc_1",1,4))
	assert(not Market.can_buy(c,"npc_1",1,5))
	assert(Market.intent({},Market.funds(c,"you"),[],7)["kind"]=="SAVE")
	assert(Market.intent({},Market.funds(c,"npc_1"),[],7)["kind"]=="REENTER")
	var reserved_wallet := Market.funds({"skin_market":{"npc":{"npc_2":{"balance":500,"reserve":450,"style":"BALANCED"}}}},"npc_2")
	var reserve_intent := Market.intent({},reserved_wallet,[],7)
	assert(reserve_intent["kind"]=="SAVE" and int(reserve_intent["budget"])==50,"Reserved funds must not be offered for registration")
	var exact_wallet := Market.funds({"skin_market":{"npc":{"npc_3":{"balance":500,"reserve":400,"style":"BALANCED"}}}},"npc_3")
	var exact_intent := Market.intent({},exact_wallet,[],7)
	assert(exact_intent["kind"]=="REENTER" and int(exact_intent["budget"])==100,"Exactly $100 of free cash should permit re-entry")
	for i in range(1030):
		var id := "npc_%d"%i
		c["faceit_players"].append({"id":id,"elo":650+i%3000,"matches":100,"skill":55.0,"protected":i%10==0})
		c["skin_market"]["npc"][id]={"balance":500+i,"reserve":400,"style":"GRINDER"}
	var original := JSON.stringify(c["skin_market"])
	var counts := {}
	var start := Time.get_ticks_usec()
	for day in range(7,3651,7):
		Market.refresh(c,day,func(p):return p.get("protected",false))
		var intents: Dictionary=c["faceit_account_economy"]["intentions"]
		for id in intents:
			assert(int(str(id).trim_prefix("npc_"))%10!=0)
			var row: Dictionary=intents[id]
			counts[row["kind"]]=int(counts.get(row["kind"],0))+1
			if row["kind"]=="BUY": assert(int(row["budget"])<=int(Market.funds(c,id)["available"]))
		var before := JSON.stringify(c["faceit_account_economy"])
		Market.refresh(c,day,func(p):return false)
		assert(JSON.stringify(c["faceit_account_economy"])==before)
	assert(JSON.stringify(c["skin_market"])==original)
	assert(int(counts.get("BUY",0))>0 and int(counts.get("SELL",0))>0 and int(counts.get("BOOST",0))>0)
	print("PASS: monotonic prices, no fresh-account arbitrage, reserves, eligibility, no cash mutation; intents=",counts,"; 1030 NPCs / 520 weeks; elapsed_ms=",(Time.get_ticks_usec()-start)/1000.0)
	quit()
