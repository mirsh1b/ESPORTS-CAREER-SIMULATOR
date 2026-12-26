extends SceneTree
const Market = preload("res://scripts/skin_market.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const Respect = preload("res://scripts/player_respect.gd")
const SkinUI = preload("res://scripts/skin_market_ui.gd")

func _initialize() -> void:
	assert(Catalog.ITEMS.size()==133)
	var models := preload("res://scripts/cybershoke/common.gd").WEAPONS
	var count := {"knife":0,"gloves":0,"gun":0}
	for item in Catalog.MARKET_ITEMS:
		assert(item.usd_cents>0 and item.price==maxi(1,roundi(float(item.usd_cents)/100.0)))
		if item.kind in ["knife","gloves"]: count[item.kind]+=1
		else:
			assert(item.weapon in models)
			count.gun+=1
	assert(count=={"knife":32,"gloves":16,"gun":85})
	var first := str(Catalog.ITEMS[0].id)
	var legacy := {"own":[first],"player_listings":{first:{"price":9400}},"prices":{first:9400},"stock":{first:1},"player_history":[{"amount":9400}]}
	Market.upgrade_prices(legacy)
	assert(legacy.own==[first] and legacy.player_listings.is_empty() and legacy.prices.is_empty())
	assert(legacy.stock[first]==1 and legacy.player_history[0].amount==9400)
	legacy.prices[first]=101
	Market.upgrade_prices(legacy)
	assert(legacy.prices[first]==101 and Catalog.resale(1)==1)
	assert(Catalog.SOURCE_ITEMS.size()==300)
	for source in Catalog.SOURCE_ITEMS:
		assert(not Catalog.item(source.id).is_empty())
		if not source.id in Catalog.Quotes.USD: assert(not Catalog.is_marketable(source.id) and Market.Cases.item_case(source.id)==-1)
	var keys := {}
	for row in Catalog.ITEMS:
		assert(not keys.has(row["id"]) and int(row["price"])>0)
		keys[row["id"]] = true
	var all_ids: Array = []
	for row in Catalog.ITEMS: all_ids.append(str(row["id"]))
	assert(SkinUI.filter_items(all_ids,"").size()==Catalog.ITEMS.size())
	assert(SkinUI.filter_items(all_ids,"  ").size()==Catalog.ITEMS.size())
	assert(SkinUI.filter_items(all_ids,"dragon lore").size()>=1)
	assert(SkinUI.filter_items(all_ids,"___unknown___").is_empty())
	var id := str(Catalog.ITEMS[0]["id"])
	var price := int(Market.item(id)["price"])
	var c := {"day":1,"elo":650,"matches":0,"faceit_players":[],"pro_career":{"balance":price-1}}
	assert(Market.stock(c,id)==0)
	Market.state(c)["stock"][id]=1
	assert(not Market.buy(c,id))
	c["pro_career"]["balance"] = price
	assert(Market.buy(c,id) and Market.wallet(c)==0)
	assert(not Market.buy(c,id))
	assert(Respect.breakdown(c)["skins"]>0.0 and Respect.breakdown(c)["skins"]<=2.5)
	var copy: Dictionary = c.duplicate(true)
	assert(Market.inventory(copy,{"id":"you"})==[id])
	assert(Market.sell(copy,id) and Market.wallet(copy)==Market.sell_price(id))
	assert(not Market.sell(copy,id) and Respect.breakdown(copy)["skins"]==0.0)
	var rookie := {"id":"npc_test_a","elo":650}
	var pro := {"id":"npc_test_a","elo":2800,"career_life":{"club":"TEST"},"career_chronicle":{"wages":100000,"prizes":20000}}
	c["club_market"] = {"clubs":{"TEST":{"tier":2,"cash":700000,"roster":[{"id":"npc_test_a","daily":300}]}}}
	assert(Market.budget(c,pro)>Market.budget(c,rookie))
	c["faceit_players"]=[pro]
	Market.bootstrap(c,1)
	var initial_items := Market.inventory(c,pro)
	assert(Market.value(initial_items,c)<=int(Market.finance(c,pro)["opening"]))
	assert(Market.inventory(c.duplicate(true),pro)==initial_items)
	c["day"]=32
	pro["career_life"]["club"]=""
	for key in initial_items: assert(Market.inventory(c,pro).has(key))
	var untouched: Dictionary = c.duplicate(true)
	Market.inventory(c,pro)
	Market.bonus(c,pro)
	assert(c==untouched)
	assert(Market.inventory(c,{"id":"npc_alt_1_1","is_alias":true}).is_empty())
	c["faceit_accounts"]={"active":"alt"}
	assert(Market.inventory(c,{"id":"you"}).is_empty())
	assert(Market.respect_value(10000000)<=2.5)
	var history := preload("res://scripts/skin_market_history.gd")
	var ledger := Market.state(c)
	for day in range(1,36): history.capture(ledger,id,day,1000+day)
	assert(history.quotes(c,id).size()==30 and int(history.quotes(c,id)[0][0])==6)
	var snapshot := JSON.stringify(ledger["price_history"])
	history.capture(ledger,id,35,999999)
	assert(JSON.stringify(ledger["price_history"])==snapshot)
	assert(history.toggle(ledger,id) and history.favorite(c,id))
	assert(history.toggle(ledger,id) and not history.favorite(c,id))
	print("PASS: skin market unique catalogue, balance, ownership, respect, NPC wealth and persistence")
	quit()
