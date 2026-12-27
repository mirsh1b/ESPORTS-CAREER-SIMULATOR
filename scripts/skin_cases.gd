extends RefCounted
const Supply = preload("res://scripts/skin_supply.gd")
# Fictional career-only cases. A draw is settled once, before cosmetic animation.
const Catalog = preload("res://scripts/skin_catalog.gd")
const History = preload("res://scripts/skin_market_history.gd")
const Series = preload("res://scripts/skins/case_series.gd")
const CLASSIC_COUNT := 3
static var LABELS := ["STREET","PRO","ELITE"]
static var ODDS := [[9000,850,120,25,5],[8500,1200,240,50,10],[7900,1660,340,80,20]]
static var MARGIN := [1.65,1.70,1.75]
static var COLORS := ["#69bfff","#a879ef","#edc16e"]
const MAX_DAILY := 3
const MAX_ITEMS := 100
static var _pools: Array = []
static var _meta: Dictionary = {}
static var _case_for: Dictionary = {}

static func _static_init() -> void:
	for row in Series.ROWS:
		LABELS.append(row.name)
		COLORS.append(row.color)
		ODDS.append(row.odds)
		MARGIN.append(1.65)

static func _tier(row: Dictionary) -> int:
	# Presentation labels do not determine odds or case eligibility.
	return int(row.get("case_tier", -1))

static func _prepare() -> void:
	if not _pools.is_empty(): return
	var groups: Array = [[],[],[],[],[]]
	for row in Catalog.ITEMS:
		var id := str(row["id"])
		_meta[id]=row
		var tier := _tier(row)
		if tier>=0: groups[tier].append(row)
	_pools=[[[],[],[],[],[]],[[],[],[],[],[]],[[],[],[],[],[]]]
	for tier in range(5):
		var rows: Array=groups[tier]
		rows.sort_custom(func(a,b): return int(a["price"])<int(b["price"]) if int(a["price"])!=int(b["price"]) else str(a["id"])<str(b["id"]))
		for i in range(rows.size()):
			var idx := mini(2,floori(float(i)*3.0/float(rows.size())))
			var id := str(rows[i]["id"])
			_pools[idx][tier].append(id)
			_case_for[id]=idx
	for series in Series.ROWS:
		var grouped := [[],[],[],[],[]]
		for id in series.items:
			var tier := _tier(_meta.get(id,{}))
			if tier>=0: grouped[tier].append(id)
		_pools.append(grouped)

static func ensure(s: Dictionary) -> void:
	if not s.get("case_feed") is Array: s["case_feed"]=[]
	if not s.get("case_minted") is Dictionary: s["case_minted"]={}
	if not s.get("case_last") is Dictionary: s["case_last"]={}
	if not s.get("case_last_batch") is Array:
		s["case_last_batch"]=[s["case_last"].duplicate(true)] if not s["case_last"].is_empty() else []
	for key in ["case_total","case_npc","case_spent","case_player_day","case_player_count","case_player_total","case_player_spent"]:
		if not s.has(key): s[key]=0

static func quote(s: Dictionary,id: String) -> int:
	_prepare()
	var prices: Dictionary=s.get("prices",{})
	if prices.has(id): return maxi(1,int(prices[id]))
	return maxi(1,int(_meta.get(id,{}).get("price",1)))

static func pool(index: int,tier: int) -> Array:
	_prepare()
	if index<0 or index>=LABELS.size() or tier<0 or tier>=5: return []
	return _pools[index][tier].duplicate()

# Read-only probability of this exact catalogue ID in a single opening.
# Mirrors _roll: choose a tier, then uniformly choose one item in that tier.
static func item_probability(index: int,id: String) -> float:
	_prepare()
	if index<0 or index>=LABELS.size() or not _meta.has(id): return 0.0
	var tier := _tier(_meta[id])
	if tier<0: return 0.0
	var ids: Array=_pools[index][tier]
	if not ids.has(id): return 0.0
	return float(ODDS[index][tier])/10000.0/float(ids.size())

static func item_case(id: String) -> int:
	_prepare()
	return int(_case_for.get(id,-1))

static func expected_value(s: Dictionary,index: int) -> float:
	_prepare()
	if index<0 or index>=LABELS.size(): return 0
	var expected := 0.0
	for tier in range(5):
		var ids: Array=_pools[index][tier]
		if ODDS[index][tier]==0: continue
		if ids.is_empty(): return 0
		var sum := 0
		for id in ids: sum+=quote(s,str(id))
		expected+=float(sum)/float(ids.size())*float(ODDS[index][tier])/10000.0
	return expected

static func price(s: Dictionary,index: int) -> int:
	var expected := expected_value(s,index)
	if expected<=0.0: return 0
	return ceili(expected*float(MARGIN[index]))

static func loss_probability(s: Dictionary,index: int) -> float:
	var cost := price(s,index)
	if cost<=0: return 0.0
	var loss := 0.0
	for tier in range(5):
		var ids: Array=_pools[index][tier]
		if ids.is_empty(): continue
		var below := 0
		for id in ids:
			if quote(s,str(id))<cost: below+=1
		loss+=float(ODDS[index][tier])*float(below)/float(ids.size())/10000.0
	return loss

static func remaining(c: Dictionary) -> int:
	var s: Dictionary=c.get("skin_market",{})
	return MAX_DAILY if int(s.get("case_player_day",0))!=int(c.get("day",1)) else maxi(0,MAX_DAILY-int(s.get("case_player_count",0)))

static func account_uid(c: Dictionary) -> String:
	var raw: Variant=c.get("faceit_accounts",{})
	if not raw is Dictionary: return ""
	var accounts: Dictionary=raw
	if accounts.is_empty(): return "faceit_you_main"
	var active := str(accounts.get("active",""))
	var owned: Variant=accounts.get("own",{})
	if not owned is Dictionary or active.is_empty() or not bool(accounts.get("signed_in",true)): return ""
	var row: Variant=owned.get(active,{})
	if not row is Dictionary or row.is_empty() or str(row.get("owner","you"))!="you": return ""
	return str(row.get("account_uid","faceit_you_"+active))

static func account_inventory(c: Dictionary) -> Array:
	var raw: Variant=c.get("skin_market",{})
	if not raw is Dictionary: return []
	var s: Dictionary=raw
	var uid := account_uid(c)
	if uid.is_empty(): return []
	if uid=="faceit_you_main":
		if not s.get("own") is Array: s["own"]=[]
		return s["own"]
	if not s.get("account_items") is Dictionary: s["account_items"]={}
	var items: Dictionary=s["account_items"]
	items.erase("faceit_you_main")
	if not items.get(uid) is Array: items[uid]=[]
	return items[uid]

static func account_results(c: Dictionary) -> Array:
	var s: Dictionary=c.get("skin_market",{})
	var uid := account_uid(c)
	return s.get("account_case_results",{}).get(uid,s.get("case_last_batch",[]) if uid=="faceit_you_main" else [])

static func _roll(index: int,rng: RandomNumberGenerator) -> Dictionary:
	_prepare()
	if index<0 or index>=LABELS.size(): return {}
	var ticket := rng.randi_range(1,10000)
	var tier := 0
	while tier<4 and ticket>int(ODDS[index][tier]):
		ticket-=int(ODDS[index][tier])
		tier+=1
	var ids: Array=_pools[index][tier]
	if ids.is_empty(): return {}
	return {"id":str(ids[rng.randi_range(0,ids.size()-1)]),"tier":tier}

static func _settle(s: Dictionary,ids: Array,index: int,cost: int,rng: RandomNumberGenerator,day: int,owner: String) -> Dictionary:
	if ids.size()>=MAX_ITEMS or cost<=0 or index<0 or index>=LABELS.size(): return {}
	Supply.ensure(s)
	# Check every possible duplicate payout before drawing. Never reject a
	# rare result selectively after rolling when the exchange is low on cash.
	_prepare()
	var available := int(s.get("treasury",0))+cost
	if available<1000000:
		for raw in ids:
			var key := str(raw)
			if item_probability(index,key)>0.0 and Catalog.resale(quote(s,key))>available: return {}
	var out := _roll(index,rng)
	if out.is_empty(): return {}
	var id := str(out["id"])
	var duplicate := ids.has(id)
	var payout := Catalog.resale(quote(s,id)) if duplicate else 0
	s["treasury"]=int(s["treasury"])+cost-payout
	s["case_minted"][id]=int(s["case_minted"].get(id,0))+1
	s["case_total"]=int(s["case_total"])+1
	s["case_feed"].push_front({"id":id,"case":index})
	s["case_feed"].resize(mini(12,s["case_feed"].size()))
	s["case_spent"]=int(s["case_spent"])+cost
	if duplicate:
		# Current inventory format is one copy per skin ID. A duplicate is
		# sold to the exchange at the usual fee, never deleted or rerolled.
		s["stock"][id]=int(s["stock"].get(id,0))+1
		s["flow"][id]=int(s["flow"].get(id,0))-1
	else:
		ids.append(id)
		Supply.mark(s,owner,id)
	out.merge({"case":index,"cost":cost,"payout":payout,"duplicate":duplicate,"day":day,"owner":owner,"value":quote(s,id)})
	return out

static func open_player(c: Dictionary,index: int,expected: int) -> Dictionary:
	var results := open_batch(c,index,1,expected)
	return results[0] if not results.is_empty() else {}

# One purchase, one settlement, all-or-nothing. The limit and full price
# are checked before any draw; worst-case duplicate liability is reserved.
static func open_batch(c: Dictionary,index: int,count: int,expected: int) -> Array:
	if count not in [1,3] or account_uid(c).is_empty() or remaining(c)<count or not c.get("skin_market") is Dictionary: return []
	var s: Dictionary=c["skin_market"]
	var cost := price(s,index)
	var cash := int(c.get("pro_career",{}).get("balance",0))
	if cost<=0 or cost*count!=expected or cash<expected: return []
	var ids := account_inventory(c)
	var uid := account_uid(c)
	if ids.size()+count>MAX_ITEMS: return []
	if count==3:
		var max_payout := 0
		for tier in range(5):
			for raw in _pools[index][tier]:
				max_payout=maxi(max_payout,Catalog.resale(quote(s,str(raw))))
		if int(s.get("treasury",0))+cost<max_payout*count: return []
	# No possible outcome can fail after these checks except the single-case
	# preflight, which rejects before consuming randomness or changing state.
	ensure(s)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var day := int(c.get("day",1))
	var results: Array=[]
	var payout := 0
	for i in range(count):
		var result := _settle(s,ids,index,cost,rng,day,uid)
		if result.is_empty(): return []
		results.append(result)
		payout+=int(result["payout"])
		History.record(s,{"day":day,"owner":"you","account_uid":uid,"id":result["id"],"amount":cost,"buy":true,"case":index,"payout":result["payout"]})
	c["pro_career"]["balance"]=cash-expected+payout
	if int(s["case_player_day"])!=day:
		s["case_player_day"]=day
		s["case_player_count"]=0
	s["case_player_count"]=int(s["case_player_count"])+count
	s["case_player_total"]=int(s["case_player_total"])+count
	s["case_player_spent"]=int(s["case_player_spent"])+expected
	if uid=="faceit_you_main":
		s["case_last"]=results[-1].duplicate(true)
		s["case_last_batch"]=results.duplicate(true)
	if not s.get("account_case_results") is Dictionary: s["account_case_results"]={}
	s["account_case_results"][uid]=results.duplicate(true)
	return results

static func open_npc(s: Dictionary,f: Dictionary,index: int,rng: RandomNumberGenerator,day: int,owner: String) -> Dictionary:
	var cost := price(s,index)
	return _open_npc_at_price(s,f,index,cost,rng,day,owner)

static func _open_npc_at_price(s: Dictionary,f: Dictionary,index: int,cost: int,rng: RandomNumberGenerator,day: int,owner: String) -> Dictionary:
	if cost<=0 or int(f["balance"])-int(f.get("reserve",0))<cost: return {}
	var result := _settle(s,f["ids"],index,cost,rng,day,owner)
	if result.is_empty(): return {}
	var payout := int(result["payout"])
	f["balance"]=int(f["balance"])-cost+payout
	f["spent_skin"]=int(f["spent_skin"])+cost
	f["sold_skin"]=int(f["sold_skin"])+payout
	f["case_count"]=int(f.get("case_count",0))+1
	f["case_spent"]=int(f.get("case_spent",0))+cost
	if not bool(result["duplicate"]):
		var id := str(result["id"])
		f["costs"][id]=cost
		f["value"]=int(f["value"])+int(result["value"])
	s["case_npc"]=int(s["case_npc"])+1
	return result

static func maybe_open(s: Dictionary,f: Dictionary,p: Dictionary,day: int,rng: RandomNumberGenerator) -> Dictionary:
	if day<int(f.get("case_next",0)) or f["ids"].size()>=mini(MAX_ITEMS,int(f.get("collection_goal",10))): return {}
	var spare := int(f["balance"])-int(f.get("reserve",0))
	if spare<=0: return {}
	var style := str(f.get("style",""))
	var chance := 0.075 if style=="SPENDER" else (0.045 if style=="COLLECTOR" else (0.025 if style=="TRADER" else 0.008))
	if rng.randf()>=chance: return {}
	var fraction := 0.16 if style=="SPENDER" else (0.12 if style=="COLLECTOR" else 0.08)
	var budget := floori(float(spare)*fraction)
	var affordable: Array[int] = []
	for n in LABELS.size():
		var ticket := price(s,n)
		if ticket>0 and ticket<=budget: affordable.append(n)
	if affordable.is_empty(): return {}
	var index := affordable[rng.randi_range(0,affordable.size()-1)]
	var cost := price(s,index)
	var result := _open_npc_at_price(s,f,index,cost,rng,day,str(p["id"]))
	if not result.is_empty(): f["case_next"]=day+rng.randi_range(35,90)
	return result
