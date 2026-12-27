extends RefCounted
const Supply = preload("res://scripts/skin_supply.gd")
# In-game money only. All NPC trading occurs in the daily simulation, never in UI.
const Catalog = preload("res://scripts/skin_catalog.gd")
const Data = preload("res://scripts/game_data.gd")
const Peer = preload("res://scripts/skin_peer_market.gd")
const Traits = preload("res://scripts/skin_personality.gd")
const History = preload("res://scripts/skin_market_history.gd")
const NpcCases = preload("res://scripts/skins/npc_cases.gd")
const Cases = preload("res://scripts/skin_cases.gd")
const DMMembership = preload("res://scripts/dm_membership.gd")
const DMCoach = preload("res://scripts/dm_career.gd")
const CAP := 2.5
const MAX_ITEMS := 100
const MAX_RECENT := 40
const FINANCE_VERSION := 2
static var _tiers: Dictionary = {}

static func item(id: String) -> Dictionary:
	# Inventory/history must still resolve every pre-rebalance ID.
	return Catalog.item(id)

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("skin_market",{}) if c.get("skin_market",{}) is Dictionary else {}
	if not s.get("own") is Array: s["own"] = []
	if not s.get("npc") is Dictionary: s["npc"] = {}
	if not s.get("stock") is Dictionary: s["stock"] = {}
	if int(s.get("catalog_size",-1))!=Catalog.MARKET_ITEMS.size():
		s["catalog_size"] = Catalog.MARKET_ITEMS.size()
	if not s.get("treasury") is float and not s.get("treasury") is int: s["treasury"] = 100000000
	if not s.get("recent") is Array: s["recent"] = []
	if not s.get("volume") is float and not s.get("volume") is int: s["volume"] = 0
	if not s.get("transactions") is float and not s.get("transactions") is int: s["transactions"] = 0
	if not s.get("prices") is Dictionary: s["prices"] = {}
	if not s.get("flow") is Dictionary: s["flow"] = {}
	Peer.init(s,int(c.get("day",1)))
	History.ensure(s)
	Cases.ensure(s)
	Supply.ensure(s)
	upgrade_prices(s)
	c["skin_market"] = s
	return s

# Only quotes, not purchase records or wallets, change denomination.
# Cancel stale fixed asks instead of selling a player's skin at a new price.
static func upgrade_prices(s: Dictionary) -> void:
	if int(s.get("quote_version",0))>=1: return
	s["quote_version"]=1
	s["prices"]={}
	s["flow"]={}
	s["price_history"]={}
	s["player_listings"]={}
	s["friend_offer"]={}
	var lots: Dictionary=s.get("listings",{}) if s.get("listings") is Dictionary else {}
	for owner in lots.keys():
		if not lots[owner] is Dictionary or not Catalog.is_marketable(str(lots[owner].get("id",""))):
			lots.erase(owner)
	var finances: Dictionary=s.get("npc",{}) if s.get("npc") is Dictionary else {}
	for f in finances.values():
		if not f is Dictionary: continue
		f["value"]=value(clean(f.get("ids",[])))
		if f.get("favorite","") in ["smg","heavy"]: f["favorite"]="rifle"

static func clean(raw: Variant) -> Array:
	var result: Array = []
	if raw is Array:
		for id in raw:
			if id is String and not item(id).is_empty() and not result.has(id):
				result.append(id)
				if result.size() >= MAX_ITEMS: break
	return result

static func price_in(s: Dictionary,id: String) -> int:
	var prices: Dictionary = s.get("prices",{})
	if prices.has(id): return int(prices[id])
	return int(item(id).get("price",0))

static func price(c: Dictionary,id: String) -> int:
	return price_in(c.get("skin_market",{}),id)

static func value(ids: Array, c: Dictionary = {}) -> int:
	var total := 0
	var market: Dictionary = c.get("skin_market",{})
	for id in ids:
		total += price_in(market,str(id))
	return total

static func respect_value(total: int) -> float:
	return clampf(log(1.0+float(maxi(total,0))/3000.0)*0.68,0.0,CAP)

static func wallet(c: Dictionary) -> int:
	var pro: Variant = c.get("pro_career",{})
	return maxi(0,int(pro.get("balance",0))) if pro is Dictionary else 0

static func stock(c: Dictionary,id: String) -> int:
	if not Catalog.is_marketable(id): return 0
	return maxi(0,int(c.get("skin_market",{}).get("stock",{}).get(id,0)))

static func sell_price(id: String, c: Dictionary = {}) -> int:
	return Catalog.resale(price(c,id))

static func _record(s: Dictionary,day: int,owner: String,id: String,amount: int,bought: bool) -> void:
	s["flow"][id] = int(s["flow"].get(id,0))+(1 if bought else -1)
	s["volume"] = int(s["volume"])+amount
	s["transactions"] = int(s["transactions"])+1
	s["recent"].push_front({"day":day,"owner":owner,"id":id,"amount":amount,"buy":bought})
	History.record(s,s["recent"][0])
	if s["recent"].size()>MAX_RECENT: s["recent"].pop_back()

static func _take(s: Dictionary,id: String,amount: int) -> bool:
	if amount<=0 or not Catalog.is_marketable(id) or int(s["stock"].get(id,0))<=0: return false
	s["stock"][id] = int(s["stock"][id])-1
	s["treasury"] = int(s["treasury"])+amount
	return true

static func _return(s: Dictionary,id: String,amount: int) -> bool:
	if not Catalog.is_marketable(id) or amount<=0 or int(s["treasury"])<amount: return false
	s["stock"][id] = int(s["stock"].get(id,0))+1
	s["treasury"] = int(s["treasury"])-amount
	return true

static func buy(c: Dictionary, id: String) -> bool:
	var s := state(c)
	var ids := Cases.account_inventory(c)
	if Cases.account_uid(c).is_empty(): return false
	var price := price_in(s,id)
	if price<=0 or ids.has(id) or ids.size()>=MAX_ITEMS or wallet(c)<price: return false
	if not _take(s,id,price): return false
	var pro: Dictionary = c["pro_career"]
	pro["balance"] = wallet(c)-price
	ids.append(id)
	Supply.mark(s,Cases.account_uid(c),id)
	_record(s,int(c.get("day",1)),"you",id,price,true)
	return true

# An actual CYBERSHOKE reward mints one item into the recipient's inventory.
# It is not a market sale and must never manufacture trading volume.
static func grant_drop(c: Dictionary,id: String) -> bool:
	var s := state(c)
	var ids := Cases.account_inventory(c)
	if Cases.account_uid(c).is_empty(): return false
	if not Catalog.is_marketable(id) or ids.has(id) or ids.size()>=MAX_ITEMS:
		return false
	ids.append(id)
	Supply.mark(s,Cases.account_uid(c),id)
	return true

# The same reward mints one NPC-owned item, with identical provenance rules.
static func grant_npc_dm_drop(s: Dictionary,f: Dictionary,id: String,owner: String) -> bool:
	var ids: Variant = f.get("ids",[])
	if owner.is_empty() or not ids is Array or not Catalog.is_marketable(id) or ids.has(id) or ids.size()>=MAX_ITEMS:
		return false
	ids.append(id)
	Supply.mark(s,owner,id)
	f["ids"]=ids
	if not f.get("costs") is Dictionary: f["costs"]={}
	f["costs"][id]=0
	f["value"]=int(f.get("value",0))+price_in(s,id)
	return true

static func sell(c: Dictionary, id: String) -> bool:
	var s := state(c)
	var ids := Cases.account_inventory(c)
	if Cases.account_uid(c).is_empty(): return false
	var price := Catalog.resale(price_in(s,id))
	if not ids.has(id) or not Supply.has(s,Cases.account_uid(c),id) or not _return(s,id,price): return false
	Supply.remove(s,Cases.account_uid(c),id)
	if not c.get("pro_career") is Dictionary: c["pro_career"] = {}
	var pro: Dictionary = c["pro_career"]
	pro["balance"] = wallet(c)+price
	ids.erase(id)
	if Cases.account_uid(c)=="faceit_you_main": s["player_listings"].erase(id)
	_record(s,int(c.get("day",1)),"you",id,price,false)
	return true

static func _club_tier(c: Dictionary, tag: String) -> int:
	if tag.is_empty(): return -1
	var club: Dictionary = c.get("club_market",{}).get("clubs",{}).get(tag,{})
	if club.has("tier"): return clampi(int(club["tier"]),0,2)
	if _tiers.is_empty():
		for div in Data.scene_rosters():
			for row in div["teams"]:
				_tiers[str(row["tag"])] = ["T3","T2","T1"].find(str(div["tier"]))
	return int(_tiers.get(tag,-1))

static func budget(c: Dictionary, p: Dictionary) -> int:
	var id := str(p.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("skin-wealth-v1:"+id)
	var life: Dictionary = p.get("career_life",{})
	var tag := str(life.get("club",""))
	var tier := _club_tier(c,tag)
	var ledger: Dictionary = p.get("career_chronicle",{})
	var earned := maxi(0,int(ledger.get("wages",0)))+maxi(0,int(ledger.get("prizes",0)))
	var daily := 0
	var club: Dictionary = c.get("club_market",{}).get("clubs",{}).get(tag,{})
	for deal in club.get("roster",[]):
		if str(deal.get("id",""))==id:
			daily = maxi(0,int(deal.get("daily",0)))
			break
	var base := 0.0
	if tier>=0:
		base = float([3500,18000,65000][tier])
		if daily>0: base *= clampf(float(daily)/float([20,100,300][tier]),0.55,1.5)
		if club.has("cash"):
			base *= clampf(float(club["cash"])/float([40000,200000,700000][tier]),0.55,1.35)
	else:
		base = clampf((float(p.get("elo",650))-400.0)*0.85,0.0,2700.0)
	# Many pros are not collectors; a small minority spend heavily.
	var taste := rng.randf_range(0.12,1.15)
	if rng.randf()<0.08: taste *= 2.6
	if rng.randf()<0.16: taste *= 0.08
	return clampi(roundi((base+float(earned)*0.10)*taste),0,350000)


# All historical income is read from Chronicle counters; credit only their deltas.
# Records use small scalar ledgers plus owned IDs, never a full daily history.
static func _earned(p: Dictionary,key: String) -> int:
	var history: Dictionary = p.get("career_chronicle",{})
	return maxi(0,int(history.get(key,0)))

static func _rng(id: String,day: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("npc-finance-v2:"+id+":"+str(day))
	return rng

static func _npc_buy(s: Dictionary,f: Dictionary,id: String,day: int,owner: String) -> bool:
	var price := price_in(s,id)
	var ids: Array = f["ids"]
	if price<=0 or ids.has(id) or ids.size()>=MAX_ITEMS or int(f["balance"])<price: return false
	if not _take(s,id,price): return false
	f["balance"] = int(f["balance"])-price
	f["spent_skin"] = int(f["spent_skin"])+price
	f["value"] = int(f["value"])+price
	ids.append(id)
	Supply.mark(s,owner,id)
	f["costs"][id] = price
	_record(s,day,owner,id,price,true)
	return true

static func _npc_sell(s: Dictionary,f: Dictionary,id: String,day: int,owner: String) -> bool:
	var ids: Array = f["ids"]
	var price := Catalog.resale(price_in(s,id))
	if not ids.has(id) or not Supply.has(s,owner,id) or not _return(s,id,price): return false
	Supply.remove(s,owner,id)
	ids.erase(id)
	f["costs"].erase(id)
	if str(s["listings"].get(owner,{}).get("id",""))==id: s["listings"].erase(owner)
	f["balance"] = int(f["balance"])+price
	f["sold_skin"] = int(f["sold_skin"])+price
	f["value"] = maxi(0,int(f["value"])-price_in(s,id))
	_record(s,day,owner,id,price,false)
	return true

# Fixed sample size, no per-NPC catalogue sort. Aspirations can exceed current
# cash and persist across days; an unaffordable goal is not a free purchase.
static func _choose(s: Dictionary,p: Dictionary,f: Dictionary,rng: RandomNumberGenerator,cap: int,available_only: bool) -> String:
	var ids: Array = f["ids"]
	var best := ""
	var best_score := -1.0
	for i in range(14):
		var row: Dictionary = Catalog.MARKET_ITEMS[rng.randi_range(0,Catalog.MARKET_ITEMS.size()-1)]
		var id := str(row["id"])
		var price := price_in(s,id)
		if ids.has(id) or price>cap or (available_only and int(s["stock"].get(id,0))<=0): continue
		var score := rng.randf_range(0.35,1.0)
		if str(row["kind"])==str(f["favorite"]): score *= 2.2
		if str(p.get("preferred_role",""))=="AWP" and str(row["weapon"])=="AWP": score *= 1.5
		if score>best_score:
			best_score = score
			best = id
	return best

static func _wish(s: Dictionary,p: Dictionary,f: Dictionary,rng: RandomNumberGenerator,day: int) -> void:
	var funds := int(f["balance"])+int(f["value"])
	var salary := int(f.get("recent_salary",0))
	var ceiling := clampi(roundi(float(funds)*rng.randf_range(0.4,1.3))+salary*16+1200,1200,180000)
	f["wish"] = _choose(s,p,f,rng,ceiling,false)
	f["wish_until"] = day+90+rng.randi_range(0,90)

static func _seed(c: Dictionary,s: Dictionary,p: Dictionary,day: int) -> Dictionary:
	var owner := str(p["id"])
	var records: Dictionary = s["npc"]
	var old: Dictionary = records.get(owner,{}) if records.get(owner,{}) is Dictionary else {}
	if int(old.get("finance_version",0))==FINANCE_VERSION:
		Traits.ensure(s,p,old,day)
		return old
	var rng := _rng(owner)
	var ids := clean(old.get("ids",[]))
	var prior_value := value(ids,c)
	var opening := maxi(0, int(old.get("balance", 0)))
	var personality := rng.randf()
	var style := "SAVER" if personality<0.36 else ("COLLECTOR" if personality<0.59 else "BALANCED")
	var favorite := "awp" if str(p.get("preferred_role",""))=="AWP" and rng.randf()<0.65 else str(["rifle","pistol","awp","knife","gloves"][rng.randi_range(0,4)])
	var other_goal := str(["PC","HOME","TRAVEL","RESERVE"][rng.randi_range(0,3)])
	var f := {"finance_version":FINANCE_VERSION,"ids":ids,"value":prior_value,"balance":opening,"opening":opening,"salary":0,"prizes":0,"other_income":0,"living":0,"goals_spent":0,"spent_skin":0,"sold_skin":0,"unmet":0,"seen_wages":_earned(p,"wages"),"seen_prizes":_earned(p,"prizes"),"recent_salary":0,"last_day":day,"next_day":day+1+rng.randi_range(0,6),"style":style,"favorite":favorite,"wish":"","wish_until":day,"life_goal":other_goal,"goal_cost":rng.randi_range(500,3500),"goal_day":day+30+rng.randi_range(0,60)}
	records[owner] = f
	Traits.ensure(s,p,f,day)
	# New careers start without cash or skins. Existing collections remain intact.
	_wish(s,p,f,rng,day)
	return f

static func bootstrap(c: Dictionary,day: int = -1) -> void:
	var s := state(c)
	var today := int(c.get("day",1)) if day<0 else day
	for p in c.get("faceit_players",[]):
		if p is Dictionary and not str(p.get("id","")).is_empty() and not p.has("retired_day"):
			_seed(c,s,p,today)

static func _visit_cases(s: Dictionary,p: Dictionary,f: Dictionary,day: int,prices: Array[int]) -> bool:
	var owner := str(p["id"])
	var rng := _rng("cases:"+owner,day)
	var drops := NpcCases.visit(s,f,p,day,prices,rng)
	if drops.is_empty():
		# A sale must clear before an NPC at their collection goal can add more.
		if f.ids.size()>=int(f.collection_goal) and not s.listings.has(owner):
			Peer.publish(s,p,f,day,rng,true)
		return false
	for drop in drops:
		var id := str(drop.id)
		if bool(drop["duplicate"]) or not NpcCases.unwanted(id,f,p,rng): continue
		if not s.listings.has(owner):
			s.listings[owner]={"owner":owner,"name":str(p.get("name",owner)),"id":id,"source":"case","markup":rng.randi_range(100,108),"created":day,"expires":day+rng.randi_range(5,10)}
		else:
			_npc_sell(s,f,id,day,owner)
	if f.ids.has(f.wish): _wish(s,p,f,rng,day)
	return true

static func _tick(c: Dictionary,s: Dictionary,p: Dictionary,f: Dictionary,day: int,listing_index: Dictionary,case_prices: Array[int]) -> void:
	var elapsed := day-int(f["last_day"])
	if elapsed<=0: return
	var owner := str(p["id"])
	var ledger: Dictionary = p.get("career_chronicle",{})
	var wages := maxi(0,int(ledger.get("wages",0)))
	var prizes := maxi(0,int(ledger.get("prizes",0)))
	var wage_delta := maxi(0,wages-int(f["seen_wages"]))
	var prize_delta := maxi(0,prizes-int(f["seen_prizes"]))
	f["seen_wages"] = maxi(wages,int(f["seen_wages"]))
	f["seen_prizes"] = maxi(prizes,int(f["seen_prizes"]))
	f["salary"] = int(f["salary"])+wage_delta
	f["prizes"] = int(f["prizes"])+prize_delta
	f["recent_salary"] = roundi(0.85*float(f["recent_salary"])+0.15*float(wage_delta)*7.0/float(elapsed))
	# Free agents have an outside job/streaming allowance; pros are paid through
	# the real contract ledger. These are explicit economy sources, not trades.
	var elo := int(p.get("elo",650))
	var external := (clampi(18+floori(float(elo)/180.0),18,40)*elapsed) if wage_delta==0 and str(p.get("career_life",{}).get("club","")).is_empty() else 0
	f["other_income"] = int(f["other_income"])+external
	f["balance"] = int(f["balance"])+wage_delta+prize_delta+external
	var daily_cost := 8+floori(float(elo)/400.0)+floori(float(f["recent_salary"])*0.045)
	var lifestyle := float(Traits.LIVING.get(f["style"],1.0))
	var due := roundi(float(daily_cost*elapsed)*lifestyle)
	var paid := mini(int(f["balance"]),due)
	f["balance"] = int(f["balance"])-paid
	f["living"] = int(f["living"])+paid
	f["unmet"] = int(f["unmet"])+due-paid
	f["last_day"] = day
	var reserve := daily_cost*int(Traits.RESERVE.get(f["style"],28))
	f["reserve"] = reserve
	# Subscription decisions use the same wallet as FACEIT and skin trades.
	# Do not call DM.sync or spend money while rendering a page.
	DMMembership.consider(p,f,day,reserve,_club_tier(c,str(p.get("career_life",{}).get("club","")))==2)
	DMCoach.consider(c,p,f,day,reserve)
	# Case visits have their own schedule and random stream. On a shopping day,
	# emergency sales and planned living expenses still take priority.
	var visit := NpcCases.due(f,owner,day,wage_delta,prize_delta)
	if day<int(f["next_day"]):
		if visit: _visit_cases(s,p,f,day,case_prices)
		return
	var rng := _rng(owner,day)
	f["next_day"] = day+5+rng.randi_range(0,4)
	Traits.evolve(p,f,rng,day)
	reserve = daily_cost*int(Traits.RESERVE.get(f["style"],28))
	f["reserve"] = reserve
	if int(f["balance"])<daily_cost*5:
		var lowest := ""
		var lowest_price := 0
		for raw in f["ids"]:
			var key := str(raw)
			if not Supply.has(s,owner,key): continue
			var quote := sell_price(key,c)
			if lowest.is_empty() or quote<lowest_price:
				lowest=key
				lowest_price=quote
		if not lowest.is_empty() and _npc_sell(s,f,lowest,day,owner): return
	if day>=int(f["goal_day"]):
		var cost := int(f["goal_cost"])
		if f["life_goal"]!="RESERVE" and int(f["balance"])>=reserve+cost and rng.randf()<0.60:
			f["balance"] = int(f["balance"])-cost
			f["goals_spent"] = int(f["goals_spent"])+cost
			Traits.new_goal(f,rng)
		elif f["life_goal"]=="RESERVE" and int(f["balance"])>=reserve+cost:
			Traits.new_goal(f,rng)
		f["goal_day"] = day+30+rng.randi_range(0,60)
	var wish := str(f["wish"])
	if not Catalog.is_marketable(wish) or day>=int(f["wish_until"]) or f["ids"].has(wish):
		_wish(s,p,f,rng,day)
		wish = str(f["wish"])
	if visit and _visit_cases(s,p,f,day,case_prices): return
	# A player wants a loadout, not every skin in existence. A full collection
	# rotates through a listing before adding another item; legacy holdings stay.
	var goal := int(f.get("collection_goal",10))
	if f["ids"].size()>=goal:
		if not s["listings"].has(owner) and (f["ids"].size()>goal or rng.randf()<0.22):
			Peer.publish(s,p,f,day,rng,true)
		return
	var probability := float(Traits.SPEND.get(f["style"],0.38))
	var free_cash := maxi(0,int(f["balance"])-reserve)
	if not wish.is_empty() and free_cash>=floori(float(price_in(s,wish))*0.95) and rng.randf()<probability:
		if Peer.match_listing(c,s,f,owner,wish,day,listing_index) or (free_cash>=price_in(s,wish) and _npc_buy(s,f,wish,day,owner)):
			_wish(s,p,f,rng,day)
	elif f["ids"].size()>1 and rng.randf()<0.035:
		# Rotate through peer listings; the exchange still provides emergency liquidity.
		if not s["listings"].has(owner): Peer.publish(s,p,f,day,rng,true)

# Daily clearing: actual net trades and available stock drive bounded prices.
static func _reprice(s: Dictionary,day: int) -> void:
	if day<=int(s.get("price_day",0)): return
	for row in Catalog.ITEMS:
		var id := str(row["id"])
		var base := int(row["price"])
		var current := price_in(s,id)
		# No phantom scarcity premium for an item that has never been traded.
		var flow := float(s["flow"].get(id,0))
		var change := clampf(flow*0.008,-0.02,0.02)
		s["prices"][id] = clampi(roundi(float(current)*(1.0+change)),maxi(1,roundi(base*0.5)),base*3)
		History.capture(s,id,day,int(s["prices"][id]))
	s["flow"].clear()
	s["price_day"] = day

static func advance(c: Dictionary,day: int,tree: SceneTree = null) -> void:
	var s := state(c)
	if day<=int(s.get("finance_day",s.get("price_day",0))): return
	var active := {}
	for p in c.get("faceit_players",[]):
		if p is Dictionary and not str(p.get("id","")).is_empty() and not p.has("retired_day"):
			active[str(p["id"])] = p
	var listing_index := Peer.index(s,active,day,func(market,finance,key,today,owner): return _npc_sell(market,finance,key,today,owner))
	var finances: Array = []
	var case_prices: Array[int]=[]
	var slice_started := Time.get_ticks_usec()
	for owner in active:
		if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
			await tree.process_frame
			slice_started = Time.get_ticks_usec()
		var p: Dictionary = active[owner]
		var f := _seed(c,s,p,day-1)
		finances.append(f)
		_tick(c,s,p,f,day,listing_index,case_prices)
		if day>=int(f["listing_day"]):
			# No random object or catalogue lookup for empty/already-listed sellers.
			if f["ids"].is_empty() or s["listings"].has(owner):
				f["listing_day"]=day+7+posmod(hash(str(owner)+str(day)),8)
			else:
				var rng := _rng(str(owner),day+100000)
				f["listing_day"] = day+7+rng.randi_range(0,7)
				Peer.publish(s,p,f,day,rng)
	if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
		await tree.process_frame
		slice_started = Time.get_ticks_usec()
	_reprice(s,day)
	# All quotes exist after clearing. One lookup per active holding; retired
	# inventories are repriced only when read, not on every future day.
	var quotes: Dictionary = s["prices"]
	for f in finances:
		if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
			await tree.process_frame
			slice_started = Time.get_ticks_usec()
		var total := 0
		for key in f["ids"]: total += int(quotes.get(key,0))
		f["value"] = total
	Peer.daily_offer(c,s,active,day)
	s["finance_day"] = day

# Public views never generate items, change balances or reveal alt identities.
static func finance(c: Dictionary,p: Dictionary) -> Dictionary:
	var id := str(p.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return {}
	var record: Variant = c.get("skin_market",{}).get("npc",{}).get(id,{})
	return record if record is Dictionary else {}

static func inventory(c: Dictionary,p: Dictionary, public_view: bool = true) -> Array:
	if str(p.get("id","you"))=="you":
		return clean(Cases.account_inventory(c))
	var record := finance(c,p)
	var ids: Variant = record.get("ids",[])
	return ids.duplicate() if ids is Array else []

static func bonus(c: Dictionary,p: Dictionary,public_view: bool = true) -> float:
	if str(p.get("id","you"))=="you": return respect_value(value(inventory(c,p,public_view),c))
	var record := finance(c,p)
	if record.has("value") and not p.has("retired_day"): return respect_value(int(record["value"]))
	var ids: Variant = record.get("ids",[])
	return respect_value(value(ids,c)) if ids is Array else 0.0
