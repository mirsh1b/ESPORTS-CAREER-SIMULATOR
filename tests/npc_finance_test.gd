extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
const Market = preload("res://scripts/skin_market.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")

func _initialize() -> void:
	var c := {"day":1,"pro_career":{"balance":200000},"faceit_players":[],"club_market":{"clubs":{"TEST":{"tier":2,"cash":700000,"roster":[]}}}}
	var players: Array = c["faceit_players"]
	for i in range(1030):
		players.append({"id":"npc_finance_%d"%i,"elo":650+i%2500,"preferred_role":"AWP" if i%4==0 else "ENTRY","career_life":{"club":"TEST" if i<150 else ""},"career_chronicle":{"wages":0,"prizes":0}})
	var start := Time.get_ticks_usec()
	Market.bootstrap(c,1)
	var init_ms := float(Time.get_ticks_usec()-start)/1000.0
	var s := Market.state(c)
	assert(s["npc"].size()==1030)
	var wish_ids := {}
	var styles := {}
	for f in s["npc"].values():
		wish_ids[str(f["wish"])]=true
		styles[str(f["style"])]=true
	assert(wish_ids.size()>15 and styles.size()==6)
	# Test a public sale and buyback against a known supply. A new career
	# has no warehouse stock until the first seller returns an item.
	var selected := str(Catalog.ITEMS[0]["id"])
	assert(Market.stock(c,selected)==0)
	s["stock"][selected]=1
	var before_stock: Dictionary = s["stock"].duplicate()
	var initial_owned := {}
	for f in s["npc"].values():
		for key in f["ids"]: initial_owned[key]=int(initial_owned.get(key,0))+1
	var before_treasury := int(s["treasury"])
	assert(Market.buy(c,selected))
	assert(Market.stock(c,selected)==int(before_stock[selected])-1)
	assert(int(s["treasury"])==before_treasury+int(Market.item(selected)["price"]))
	assert(Market.sell(c,selected))
	assert(Market.stock(c,selected)==int(before_stock[selected]))
	assert(int(s["treasury"])==before_treasury+int(Market.item(selected)["price"])-Market.sell_price(selected))
	# Read-only profiles and duplicate day cannot mutate money, goods or orders.
	var initial := int(s["transactions"])
	start = Time.get_ticks_usec()
	var last_month := 0
	var last_count := 0
	var active_days := 0
	for day in range(2,732):
		c["day"]=day
		for i in range(150):
			players[i]["career_chronicle"]["wages"] = (day-1)*300
			players[i]["career_chronicle"]["prizes"] = floori(float(day)/60.0)*2000
		Market.advance(c,day)
		var today := int(s.case_npc)-last_count
		last_count=int(s.case_npc)
		if today>0: active_days+=1
		if day>=702: last_month+=today
		Report.day(day-1,730,{"npc":players.size(),"cases_today":today,"cases_total":last_count,"case_spent_usd":s.case_spent,"listings":s.listings.size(),"transactions":s.transactions})
	var ms := float(Time.get_ticks_usec()-start)/1000.0
	var total_cash := 0
	var total_value := 0
	var case_openers := 0
	var tastes := {}
	var openings := 0
	for p in players:
		var f := Market.finance(c,p)
		var taste := str(f["case_taste"])
		tastes[taste]=int(tastes.get(taste,0))+1
		if int(f.get("case_count",0))>0: case_openers+=1
		openings+=int(f.get("case_count",0))
		var expected := int(f["opening"])+int(f["salary"])+int(f["prizes"])+int(f["other_income"])+int(f["sold_skin"])-int(f["living"])-int(f["goals_spent"])-int(f["spent_skin"])-int(f.get("faceit_registration_spent",0))+int(f.get("faceit_accounts_sold",0))-int(f.get("faceit_accounts_bought",0))-int(f.get("darknet_service_spent",0))+int(f.get("darknet_service_earned",0))-int(f.get("dm_spent_whole",0))-int(f.get("dm_coach_spent",0))
		assert(int(f["balance"])==expected and expected>=0)
		assert(int(f["value"])==Market.value(f["ids"],c))
		assert(f["ids"].size()<=100)
		total_cash += int(f["balance"])
		total_value += int(f["value"])
	assert(int(s["transactions"])>initial)
	assert(openings==int(s.case_npc) and case_openers>0)
	assert(tastes.size()==5 and case_openers>players.size()/2)
	assert(openings>=20*730 and openings<=40*730)
	assert(last_month>=15*30 and last_month<=50*30)
	print("CASE TASTES: ",tastes)
	print("CASE ACTIVITY: days=%d last_30=%d listings=%d"%[active_days,last_month,s.listings.size()])
	print("NPC CASES: players=%d unique_openers=%d opened=%d days=730"%[players.size(),case_openers,openings])
	assert(int(s["direct_count"])>0)
	assert(s["listings"].size()<=1030)
	for row in Catalog.ITEMS:
		var key := str(row["id"])
		assert(Market.price(c,key)>=maxi(1,roundi(float(row["price"])*0.5)))
		assert(Market.price(c,key)<=int(row["price"])*3)
	var owned_counts := {}
	for f in s["npc"].values():
		for key in f["ids"]: owned_counts[key]=int(owned_counts.get(key,0))+1
	for row in Catalog.ITEMS:
		var key := str(row.id)
		assert(int(s["stock"].get(key,0))+int(owned_counts.get(key,0))==int(before_stock.get(key,0))+int(initial_owned.get(key,0))+int(s["case_minted"].get(key,0)))
	assert(s["recent"].size()<=40)
	assert(int(s["treasury"])>=0)
	for n in s["stock"].values(): assert(int(n)>=0)
	var copy: Dictionary = JSON.parse_string(JSON.stringify(c))
	var roundtrip_before := JSON.stringify(copy)
	Market.advance(copy,731)
	assert(JSON.stringify(copy)==roundtrip_before)
	Market.advance(copy,730)
	assert(JSON.stringify(copy)==roundtrip_before)
	var saved: Dictionary = c.duplicate(true)
	Market.inventory(c,players[0])
	Market.bonus(c,players[0])
	Market.advance(c,731)
	assert(saved==c)
	assert(int(Market.finance(c,players[0])["salary"])==730*300)
	copy["day"]=732
	copy["faceit_players"][0]["career_chronicle"]["wages"]=731*300
	Market.advance(copy,732)
	assert(int(Market.finance(copy,copy["faceit_players"][0])["salary"])==731*300)
	var next_snapshot := JSON.stringify(copy)
	Market.advance(copy,732)
	assert(JSON.stringify(copy)==next_snapshot)
	assert(Market.finance(c,{"id":"npc_alt_1","is_alias":true}).is_empty())
	var legacy := {"day":15,"faceit_players":[{"id":"npc_old","elo":2000}],"skin_market":{"npc":{"npc_old":{"ids":[selected]}}}}
	Market.bootstrap(legacy,15)
	assert(Market.inventory(legacy,legacy["faceit_players"][0])==[selected])
	print("FINANCE BENCH: population=1030 days=730 init_ms=%.2f total_ms=%.2f per_day_ms=%.3f trades=%d cash=%d assets=%d bytes=%d" % [init_ms,ms,ms/730.0,int(s["transactions"]),total_cash,total_value,JSON.stringify(s).length()])
	print("PASS: NPC finance accounting, shared inventory, desires, migration, privacy, save and 730-day simulation")
	quit()
