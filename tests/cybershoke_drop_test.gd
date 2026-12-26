extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Drop = preload("res://scripts/cybershoke_drops.gd")
const Market = preload("res://scripts/skin_market.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Attr = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")

func _initialize() -> void:
	call_deferred("_run")

func _winning(seed_value: String,quality: String) -> int:
	for i in range(1,300000):
		if Drop.roll(seed_value,i)==quality:
			return i
	return -1

func _run() -> void:
	# Distribution uses the actual production roll, not a mock RNG.
	var outcomes := {"COMMON":0,"MEDIUM":0,"RARE":0}
	var baseline := {"COMMON":0,"MEDIUM":0,"RARE":0}
	var rng := RandomNumberGenerator.new()
	for i in range(1,240001):
		rng.seed = ("long-run-balance/attempt/%d"%i).hash()
		var old := ""
		if rng.randi_range(1,240)==1:
			var quality := rng.randi_range(0,999)
			old = "COMMON" if quality<950 else ("MEDIUM" if quality<990 else "RARE")
			baseline[old] += 1
		var result := Drop.roll("long-run-balance",i)
		if old=="COMMON":
			assert(result=="" or result=="COMMON")
		else:
			assert(result==old,"Medium/rare/empty outcomes must remain unchanged")
		if not result.is_empty():
			outcomes[result] += 1
	var ratio := float(outcomes["COMMON"])/maxi(1,int(baseline["COMMON"]))
	assert(ratio>0.20 and ratio<0.30)
	assert(outcomes["MEDIUM"]==baseline["MEDIUM"] and outcomes["RARE"]==baseline["RARE"])
	print("DROP_DISTRIBUTION ",JSON.stringify({"before":baseline,"after":outcomes,"common_ratio":ratio}))
	var c := Data.fresh_career()
	c["day"] = 20
	Calendar.state(c)["minute"] = 600
	var now := DM.stamp(c)
	var s := DM.state(c)
	var roster := []
	var rows := []
	for i in range(6):
		var p := {"id":"gift_probe_%d"%i,"name":"Probe %d"%i,"elo":1500,"skill":65.0,"population_slot":i}
		Attr.ensure(p)
		Form.ensure(p)
		roster.append(p)
		rows.append(DM.row(p,"AK-47"))
	c["faceit_players"] = roster
	s["servers"][0]["rows"] = rows
	s["servers"][0]["last"] = now
	var d := Drop.state(c,s)
	d["seed"] = "integration-reward"
	var winning := _winning(str(d["seed"]),"COMMON")
	assert(winning>0)
	d["attempts"] = winning-1
	d["carry"] = 59
	s["subscription"] = "PREMIUM"
	s["expires"] = now+1000
	Drop.credit(c,s,now,now+3,"MIRAGE")
	assert(int(d["carry"])==59 and int(d["awards"])==0)
	s["subscription"] = "ELITE"
	var ms := Market.state(c)
	var before_stock: Dictionary = ms["stock"].duplicate()
	var wallet := Market.wallet(c)
	var transactions := int(ms["transactions"])
	var treasury := int(ms["treasury"])
	assert(DM.join(c,0,"AK-47","SPRAY"))
	assert(DM.train_step(c))
	DM._simulate(c,0,3,now+3)
	Calendar.state(c)["minute"] += 3
	assert(int(d["awards"])==1 and Market.state(c)["own"].size()==1)
	var id := str(ms["own"][0])
	assert(ms["stock"]==before_stock and Market.Supply.has(ms,"you",id))
	assert(Market.wallet(c)==wallet and int(ms["transactions"])==transactions and int(ms["treasury"])==treasury)
	assert(Drop.eligible_price("COMMON",Market.price(c,id)))
	var m: Dictionary = Mail.state(c)["messages"][0]
	assert(m["subject"]=="DM_ELITE_DROP" and m["terms"]["skin"]==id and not m["read"])
	Mail.read_all(c)
	assert(Mail.requires_open(m))
	for i in range(Mail.LIMIT+10):
		Mail.send(c,"routine:%d"%i,"INFO","TEST","CAREER_UPDATE")
	assert(not Mail.find(c,int(m["id"])).is_empty())
	var loaded := Schema.normalize(JSON.parse_string(JSON.stringify(c)))
	DM.recover(loaded)
	Drop.credit(loaded,DM.state(loaded),now,now+3,"MIRAGE")
	assert(Market.state(loaded)["own"].size()==1 and int(Drop.state(loaded,DM.state(loaded))["awards"])==1)
	assert(Mail.requires_open(Mail.find(loaded,int(m["id"]))))
	DM.finish(c)
	var next := now+1440
	s["expires"] = next+60
	Drop.credit(c,s,next,next+60,"MIRAGE")
	assert(int(d["awards"])==1 and int(d["carry"])==0)
	# Expiry, daily cap and interval idempotence; use a guaranteed losing roll.
	var probe := Data.fresh_career()
	var ps := DM.state(probe)
	var pd := Drop.state(probe,ps)
	pd["seed"] = "cap-and-expiry"
	while not Drop.roll(str(pd["seed"]),int(pd["attempts"])+1).is_empty():
		pd["attempts"] = int(pd["attempts"])+1
	ps["subscription"] = "ELITE"
	ps["expires"] = 630
	Drop.credit(probe,ps,600,660,"INFERNO")
	assert(int(pd["today"])==30 and int(pd["carry"])==30)
	Drop.credit(probe,ps,600,660,"INFERNO")
	assert(int(pd["today"])==30)
	ps["expires"] = 1400
	Drop.credit(probe,ps,630,750,"INFERNO")
	assert(int(pd["today"])==60 and int(pd["carry"])==0)
	var attempts := int(pd["attempts"])
	Drop.credit(probe,ps,750,900,"INFERNO")
	assert(int(pd["attempts"])==attempts)
	# Award pools include rare skins and are independent of exchange inventory.
	for quality in ["MEDIUM","RARE"]:
		var gift := Data.fresh_career()
		var gd := Drop.state(gift,DM.state(gift))
		gd["attempts"] = _winning(str(gd["seed"]),quality)
		assert(int(gd["attempts"])>0 and Drop.award(gift,gd,quality,600,"ANCIENT"))
		var received := str(Market.state(gift)["own"][0])
		assert(Drop.eligible_price(quality,Market.price(gift,received)))
		print("DROP_ITEM ",quality," ",Market.item(received)["name"]," $",Market.price(gift,received))
		var stock: Dictionary = Market.state(gift)["stock"]
		for key in stock:
			stock[key] = 0
		assert(Drop.award(gift,gd,quality,600,"ANCIENT"))
		var owned: Array=Market.state(gift)["own"]
		assert(owned.size()==2 and owned[0]!=owned[1] and stock.is_empty())
		for row in Market.Catalog.MARKET_ITEMS:
			if Drop.eligible_price(quality,int(row.price)) and not row.id in owned: owned.append(row.id)
		assert(not Drop.award(gift,gd,quality,600,"ANCIENT"))
	# The paid NPC tier earns the same actual gift rolls, not just a badge.
	var npc_world := Data.fresh_career()
	var npc := {"id":"gift_npc","name":"Gift NPC","elo":1500}
	npc_world["faceit_players"]=[npc]
	Market.bootstrap(npc_world,1)
	var funds := Market.finance(npc_world,npc)
	funds["balance"]=100
	var membership := preload("res://scripts/dm_membership.gd")
	assert(membership.purchase(funds,"ELITE",600))
	var nd := Drop.npc_state(npc_world,npc,funds)
	nd["attempts"]=_winning(str(nd["seed"]),"COMMON")-1
	assert(int(nd["attempts"])>=0)
	nd["carry"]=59
	var market := Market.state(npc_world)
	var stock_before: Dictionary=market["stock"].duplicate()
	var cash_before := int(funds["balance"])
	var trades_before := int(market["transactions"])
	Drop.credit_npc(npc_world,npc,600,603)
	assert(int(nd["awards"])==1 and funds["ids"].size()==1)
	var reward := str(funds["ids"][0])
	assert(market["stock"]==stock_before and Market.Supply.has(market,npc.id,reward))
	assert(int(funds["balance"])==cash_before and int(market["transactions"])==trades_before)
	Drop.credit_npc(npc_world,npc,600,603)
	assert(int(nd["awards"])==1)
	funds["dm_expires"]=603
	Drop.credit_npc(npc_world,npc,603,663)
	assert(int(nd["today"])==1 and int(nd["awards"])==1)
	print("PASS: rare ELITE gifts, real combat integration, supply conservation, required mail, cooldown, expiry and reload")
	quit()
