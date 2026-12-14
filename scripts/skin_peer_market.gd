extends RefCounted
const Supply = preload("res://scripts/skin_supply.gd")
# Peer trading shares the career's actual inventories and cash. No stock or
# treasury is touched by a private transfer. Only the day loop posts listings.
const Catalog = preload("res://scripts/skin_catalog.gd")
const History = preload("res://scripts/skin_market_history.gd")
const Cases = preload("res://scripts/skin_cases.gd")
const MAX_ITEMS := 100
const MAX_RECENT := 40
const MAX_PLAYER_LISTINGS := 10
const LISTING_DAYS := 14

static func init(s: Dictionary,day: int) -> void:
	if not s.get("listings") is Dictionary: s["listings"]={}
	if not s.get("player_listings") is Dictionary: s["player_listings"]={}
	if not s.get("friend_offer") is Dictionary: s["friend_offer"]={}
	if not s.has("offer_next"): s["offer_next"]=day+14
	if not s.has("direct_count"): s["direct_count"]=0
	if not s.has("direct_volume"): s["direct_volume"]=0
	if not s.has("liquidity_sales"): s["liquidity_sales"]=0

static func _market():
	return load("res://scripts/skin_market.gd")

static func quote(s: Dictionary,id: String) -> int:
	var prices: Dictionary = s.get("prices",{})
	if prices.has(id): return int(prices[id])
	return int(Catalog.item(id).get("price",0))

static func _main(c: Dictionary) -> bool:
	return Cases.account_uid(c)=="faceit_you_main"

static func _social(c: Dictionary) -> Dictionary:
	return c.get("faceit_social",{})

static func friend(c: Dictionary,id: String) -> bool:
	var social := _social(c)
	return id in social.get("friends",[]) and not id in social.get("blocked",[]) and not id in social.get("muted",[]) and int(social.get("bonds",{}).get(id,{}).get("trust",40))>=45

static func _blocked(c: Dictionary,id: String) -> bool:
	var social := _social(c)
	return id in social.get("blocked",[]) or id in social.get("muted",[])

static func _active(c: Dictionary,id: String) -> bool:
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_"): return false
	for p in c.get("faceit_players",[]):
		if str(p.get("id",""))==id: return not p.has("retired_day") and not bool(p.get("is_alias",false))
	return false

static func _valid_account(c: Dictionary,s: Dictionary,id: String) -> bool:
	return _main(c) if id=="you" else (not id.begins_with("npc_alt_") and s["npc"].has(id) and not c.get("npc_generations",{}).get("retired",{}).has(id))

static func _ids(s: Dictionary,id: String) -> Array:
	return s["own"] if id=="you" else s["npc"][id]["ids"]

static func cash(c: Dictionary,s: Dictionary,id: String) -> int:
	return maxi(0,int(c.get("pro_career",{}).get("balance",0))) if id=="you" else int(s["npc"][id]["balance"])

static func free_cash(c: Dictionary,s: Dictionary,id: String) -> int:
	return cash(c,s,id) if id=="you" else maxi(0,cash(c,s,id)-int(s["npc"][id].get("reserve",0)))

static func _credit(c: Dictionary,s: Dictionary,id: String,delta: int) -> void:
	if id=="you":
		if not c.get("pro_career") is Dictionary: c["pro_career"]={}
		c["pro_career"]["balance"]=cash(c,s,id)+delta
	else:
		var f: Dictionary = s["npc"][id]
		f["balance"]=int(f["balance"])+delta

static func _remove(s: Dictionary,owner: String,id: String,received: int) -> void:
	_ids(s,owner).erase(id)
	Supply.remove(s,owner,id)
	if owner=="you":
		s["player_listings"].erase(id)
		return
	var f: Dictionary = s["npc"][owner]
	f["sold_skin"]=int(f["sold_skin"])+received
	f["value"]=maxi(0,int(f["value"])-quote(s,id))
	f.get("costs",{}).erase(id)
	if str(s["listings"].get(owner,{}).get("id",""))==id: s["listings"].erase(owner)

static func _add(s: Dictionary,owner: String,id: String,paid: int) -> void:
	_ids(s,owner).append(id)
	Supply.mark(s,owner,id)
	if owner=="you": return
	var f: Dictionary = s["npc"][owner]
	f["spent_skin"]=int(f["spent_skin"])+paid
	f["value"]=int(f["value"])+quote(s,id)
	if not f.get("costs") is Dictionary: f["costs"]={}
	f["costs"][id]=paid

static func _record(s: Dictionary,day: int,seller: String,buyer: String,id: String,amount: int,other: String = "") -> void:
	s["direct_count"]=int(s["direct_count"])+1
	s["direct_volume"]=int(s["direct_volume"])+amount
	s["transactions"]=int(s["transactions"])+1
	s["volume"]=int(s["volume"])+amount
	s["recent"].push_front({"day":day,"owner":buyer,"seller":seller,"id":id,"amount":amount,"buy":true,"direct":true,"swap":other})
	History.record(s,s["recent"][0])
	if s["recent"].size()>MAX_RECENT: s["recent"].pop_back()

static func _move(c: Dictionary,s: Dictionary,seller: String,buyer: String,id: String,amount: int,day: int) -> bool:
	if not Catalog.is_marketable(id) or seller==buyer or amount<=0 or quote(s,id)<=0 or not _valid_account(c,s,seller) or not _valid_account(c,s,buyer): return false
	var from_ids := _ids(s,seller)
	var to_ids := _ids(s,buyer)
	if not Supply.has(s,seller,id) or not from_ids.has(id) or to_ids.has(id) or to_ids.size()>=MAX_ITEMS or free_cash(c,s,buyer)<amount: return false
	_credit(c,s,buyer,-amount)
	_credit(c,s,seller,amount)
	_remove(s,seller,id,amount)
	_add(s,buyer,id,amount)
	_record(s,day,seller,buyer,id,amount)
	return true

static func listing_valid(s: Dictionary,owner: String,l: Dictionary,day: int) -> bool:
	if not Catalog.is_marketable(str(l.get("id",""))): return false
	var f: Dictionary = s.get("npc",{}).get(owner,{})
	return not f.is_empty() and Supply.has(s,owner,str(l.get("id",""))) and day<int(l.get("expires",0)) and str(l.get("id","")) in f.get("ids",[])

static func publish(s: Dictionary,p: Dictionary,f: Dictionary,day: int,rng: RandomNumberGenerator,force: bool = false) -> void:
	var owner := str(p["id"])
	var tradable: Array=f["ids"].filter(func(id): return Catalog.is_marketable(str(id)) and Supply.has(s,owner,str(id)))
	if tradable.is_empty() or s["listings"].has(owner): return
	var urgent := int(f["balance"])<int(f.get("reserve",0))
	var style := str(f["style"])
	var chance := 0.48 if style=="TRADER" else (0.25 if style=="SPENDER" else (0.10 if style=="COLLECTOR" else 0.15))
	if not force and not urgent and rng.randf()>=chance: return
	var key := str(tradable[rng.randi_range(0,tradable.size()-1)])
	if style=="TRADER":
		var gain := -1.0
		for raw in tradable:
			var id := str(raw)
			var current := quote(s,id)
			var ratio := float(current)/maxf(1.0,float(f.get("costs",{}).get(id,current)))
			if ratio>gain:
				gain=ratio
				key=id
		if not urgent and not force and gain<1.035 and rng.randf()<0.8: return
	# Prefer rotating non-favourite items, rather than liquidating the loadout.
	if style!="TRADER" and not urgent and force:
		for i in range(mini(4,tradable.size())):
			var candidate := str(tradable[rng.randi_range(0,tradable.size()-1)])
			if str(Catalog.item(candidate).get("kind",""))!=str(f["favorite"]):
				key=candidate
				break
	var markup := rng.randi_range(103,114) if style=="TRADER" else rng.randi_range(100,109)
	if urgent: markup=98
	s["listings"][owner]={"owner":owner,"name":str(p.get("name",owner)),"id":key,"markup":markup,"created":day,"expires":day+rng.randi_range(10,21)}

static func index(s: Dictionary,active: Dictionary,day: int,liquidate: Callable = Callable()) -> Dictionary:
	var out := {}
	prune_player_listings(s,day)
	var rows: Dictionary = s["listings"]
	for raw in rows.keys():
		var owner := str(raw)
		var l: Dictionary = rows[owner] if rows[owner] is Dictionary else {}
		if not active.has(owner) or not Catalog.is_marketable(str(l.get("id",""))):
			rows.erase(owner)
			continue
		if not listing_valid(s,owner,l,day):
			# An expired voluntary sale can settle on the exchange at its usual
			# 5% fee, particularly when that item is scarce. No items are minted.
			var f: Dictionary = s["npc"].get(owner,{})
			var key := str(l.get("id",""))
			if not f.is_empty() and key in f.get("ids",[]) and day>=int(l.get("expires",0)):
				var scarce := int(s["stock"].get(key,0))<=2
				var surplus: bool = f["ids"].size()>=int(f.get("collection_goal",10))
				var urgent := int(f["balance"])<int(f.get("reserve",0))
				var profitable := int(f.get("costs",{}).get(key,0))<=floori(float(quote(s,key))*0.95)
				if (scarce or surplus or urgent) and (profitable or surplus or urgent or f["style"]!="TRADER"):
					if liquidate.is_valid() and bool(liquidate.call(s,f,key,day,owner)): s["liquidity_sales"]=int(s["liquidity_sales"])+1
			rows.erase(owner)
			continue
		var key := str(l["id"])
		if not out.has(key): out[key]=[]
		out[key].append(owner)
	return out

static func _ask(s: Dictionary,l: Dictionary) -> int:
	return maxi(1,roundi(float(quote(s,str(l.get("id",""))))*float(l.get("markup",100))/100.0))

static func _floor(s: Dictionary,l: Dictionary,is_friend: bool) -> int:
	var pct := maxi(95 if is_friend else 96,int(l.get("markup",100))-(9 if is_friend else 5))
	return mini(_ask(s,l),maxi(1,ceili(float(quote(s,str(l.get("id",""))))*float(pct)/100.0)))

static func listing(c: Dictionary,owner: String) -> Dictionary:
	if not _active(c,owner) or _blocked(c,owner) or c.get("npc_generations",{}).get("retired",{}).has(owner): return {}
	var s: Dictionary = c.get("skin_market",{})
	var l: Dictionary = s.get("listings",{}).get(owner,{})
	if not listing_valid(s,owner,l,int(c.get("day",1))): return {}
	var out := l.duplicate()
	out["ask"]=_ask(s,l)
	out["minimum"]=_floor(s,l,friend(c,owner))
	return out

static func listings(c: Dictionary,owner: String = "") -> Array:
	var result: Array=[]
	if not owner.is_empty():
		var q := listing(c,owner)
		if not q.is_empty(): result.append(q)
		return result
	for key in c.get("skin_market",{}).get("listings",{}):
		var q := listing(c,str(key))
		if not q.is_empty(): result.append(q)
	return result

# A separate bounded map supports several player listings without changing
# the NPC one-listing-per-owner index. Posting never transfers ownership.
static func player_listing_valid(s: Dictionary,id: String,day: int) -> bool:
	if not Catalog.is_marketable(id): return false
	var raw: Variant = s.get("player_listings",{}).get(id,{})
	if not raw is Dictionary: return false
	var l: Dictionary = raw
	return Supply.has(s,"you",id) and int(l.get("price",0))>0 and day<int(l.get("expires",0)) and id in s.get("own",[])

static func player_listing(c: Dictionary,id: String) -> Dictionary:
	if not _main(c): return {}
	var s: Dictionary = c.get("skin_market",{})
	if not player_listing_valid(s,id,int(c.get("day",1))): return {}
	return s["player_listings"][id].duplicate()

static func player_listings(c: Dictionary) -> Array:
	var out: Array=[]
	if not _main(c): return out
	for raw in c.get("skin_market",{}).get("player_listings",{}):
		var q := player_listing(c,str(raw))
		if not q.is_empty(): out.append(q)
	out.sort_custom(func(a,b): return int(a["expires"])<int(b["expires"]) if int(a["expires"])!=int(b["expires"]) else str(a["id"])<str(b["id"]))
	return out

static func prune_player_listings(s: Dictionary,day: int) -> void:
	var listings: Dictionary = s["player_listings"]
	for raw in listings.keys():
		if not player_listing_valid(s,str(raw),day): listings.erase(raw)

# A snapshot, not an order queue: actual current wishlist and spare cash.
# It deliberately excludes full collections, alternate identities and retirees.
static func demand(c: Dictionary,id: String,amount: int) -> Dictionary:
	var wanted := 0
	var affordable := 0
	var result := {"wanted":0,"affordable":0}
	if not Catalog.is_marketable(id) or not _main(c) or quote(c.get("skin_market",{}),id)<=0 or amount<=0: return result
	var s: Dictionary = c.get("skin_market",{})
	var records: Dictionary = s.get("npc",{})
	var day := int(c.get("day",1))
	for raw in c.get("faceit_players",[]):
		if not raw is Dictionary: continue
		var owner := str(raw.get("id",""))
		if owner.is_empty() or owner.begins_with("npc_alt_") or raw.has("retired_day") or bool(raw.get("is_alias",false)): continue
		var f: Dictionary = records.get(owner,{})
		if str(f.get("wish",""))!=id or day>=int(f.get("wish_until",0)) or _blocked(c,owner): continue
		var ids: Array = f.get("ids",[])
		if id in ids or ids.size()>=mini(MAX_ITEMS,int(f.get("collection_goal",10))): continue
		wanted+=1
		if int(f.get("balance",0))-int(f.get("reserve",0))>=amount: affordable+=1
	return {"wanted":wanted,"affordable":affordable}

static func post_player_listing(c: Dictionary,id: String,amount: int) -> bool:
	if not Catalog.is_marketable(id) or not _main(c): return false
	var s: Dictionary = c.get("skin_market",{})
	var market_price := quote(s,id)
	if not Supply.has(s,"you",id) or market_price<=0 or not id in s.get("own",[]) or amount<maxi(1,ceili(float(market_price)*0.95)) or amount>floori(float(market_price)*1.5): return false
	var day := int(c.get("day",1))
	var current := player_listing(c,id)
	if not current.is_empty(): return false
	if player_listings(c).size()>=MAX_PLAYER_LISTINGS: return false
	s=_market().state(c)
	prune_player_listings(s,day)
	s["player_listings"][id]={"id":id,"price":amount,"created":day,"expires":day+LISTING_DAYS}
	return true

static func cancel_player_listing(c: Dictionary,id: String) -> bool:
	if player_listing(c,id).is_empty(): return false
	var s: Dictionary = c["skin_market"]
	s["player_listings"].erase(id)
	return true

static func match_listing(c: Dictionary,s: Dictionary,f: Dictionary,buyer: String,id: String,day: int,by_item: Dictionary) -> bool:
	var candidates: Array = by_item.get(id,[])
	var personal: Dictionary = s.get("player_listings",{})
	if candidates.is_empty() and not personal.has(id): return false
	var best := ""
	var best_price := 2147483647
	if personal.has(id) and _main(c) and not _blocked(c,buyer) and player_listing_valid(s,id,day):
		best="you"
		best_price=int(s["player_listings"][id]["price"])
	var offset := posmod(hash(buyer+str(day)),maxi(1,candidates.size()))
	# Bounded selection, not all-pairs NPC matching.
	for i in range(mini(6,candidates.size())):
		var owner := str(candidates[(offset+i)%candidates.size()])
		if owner==buyer: continue
		var l: Dictionary = s["listings"].get(owner,{})
		if not listing_valid(s,owner,l,day): continue
		var amount := _floor(s,l,false)
		if amount<best_price:
			best_price=amount
			best=owner
	if best.is_empty() or best_price>roundi(float(quote(s,id))*(1.025 if int(s["stock"].get(id,0))>0 else 1.14)) or best_price>int(f["balance"])-int(f.get("reserve",0)): return false
	return _move(c,s,best,buyer,id,best_price,day)

static func buy_listing(c: Dictionary,owner: String,id: String,amount: int) -> bool:
	if not _main(c) or not _active(c,owner): return false
	var q := listing(c,owner)
	if q.is_empty() or str(q["id"])!=id or amount<int(q["minimum"]) or amount>int(q["ask"]): return false
	return _move(c,_market().state(c),owner,"you",id,amount,int(c.get("day",1)))

static func swap_quote(c: Dictionary,owner: String,id: String) -> Dictionary:
	if not _main(c) or not _active(c,owner): return {}
	var s: Dictionary = c.get("skin_market",{})
	var q := listing(c,owner)
	if q.is_empty() or str(q["id"])!=id: return {}
	var f: Dictionary = s["npc"][owner]
	var want := str(f.get("wish",""))
	if not Catalog.is_marketable(want) or want==id or not Supply.has(s,"you",want) or not want in s.get("own",[]) or want in f["ids"] or id in s.get("own",[]): return {}
	var a := quote(s,id)
	var b := quote(s,want)
	if a<=0 or b<=0 or a>2*b or b>2*a: return {}
	var net := a-b
	if net>free_cash(c,s,"you") or -net>free_cash(c,s,owner): return {}
	return {"owner":owner,"id":id,"want":want,"net":net}

static func accept_swap(c: Dictionary,owner: String,id: String,want: String,expected_net: int) -> bool:
	var q := swap_quote(c,owner,id)
	if q.is_empty() or str(q["want"])!=want or int(q["net"])!=expected_net: return false
	var s: Dictionary = _market().state(c)
	var fresh:=swap_quote(c,owner,id)
	if fresh.is_empty() or str(fresh["want"])!=want or int(fresh["net"])!=expected_net: return false
	var a := quote(s,id)
	var b := quote(s,want)
	_credit(c,s,"you",-expected_net)
	_credit(c,s,owner,expected_net)
	_remove(s,owner,id,a)
	_remove(s,"you",want,b)
	_add(s,owner,want,b)
	_add(s,"you",id,a)
	_record(s,int(c.get("day",1)),owner,"you",id,a+b,want)
	return true

# No popup spam: one pending offer at a time, minimum 28-day cooldown,
# only trusted main-account friends, expiry and full revalidation.
static func daily_offer(c: Dictionary,s: Dictionary,active: Dictionary,day: int) -> void:
	var pending: Dictionary = s["friend_offer"]
	if not pending.is_empty():
		if not _offer_marketable(pending) or day>=int(pending.get("expires",0)) or not active.has(str(pending.get("owner",""))) or not friend(c,str(pending.get("owner",""))): s["friend_offer"]={}
		else: return
	if day<int(s["offer_next"]) or not _main(c): return
	var rng := RandomNumberGenerator.new()
	rng.seed=hash("skin-friend-offer:"+str(day))
	if rng.randf()>0.16: return
	s["offer_next"]=day+rng.randi_range(28,55)
	var friends: Array = _social(c).get("friends",[])
	if friends.is_empty(): return
	var start := rng.randi_range(0,friends.size()-1)
	for i in range(mini(12,friends.size())):
		var owner := str(friends[(start+i)%friends.size()])
		if not active.has(owner) or not friend(c,owner): continue
		var f: Dictionary = s["npc"][owner]
		var l: Dictionary = s["listings"].get(owner,{})
		var want := str(f.get("wish",""))
		var offer := {"owner":owner,"name":str(active[owner].get("name",owner)),"expires":day+7,"created":day}
		if Catalog.is_marketable(want) and Supply.has(s,"you",want) and want in s["own"] and not want in f["ids"]:
			if listing_valid(s,owner,l,day):
				var q := swap_quote(c,owner,str(l["id"]))
				if not q.is_empty():
					offer.merge({"kind":"SWAP","id":q["id"],"want":want})
					s["friend_offer"]=offer
					return
			if free_cash(c,s,owner)>=quote(s,want) and f["ids"].size()<MAX_ITEMS:
				offer.merge({"kind":"BUY","id":want})
				s["friend_offer"]=offer
				return
		if listing_valid(s,owner,l,day) and not str(l["id"]) in s["own"]:
			offer.merge({"kind":"SELL","id":l["id"]})
			s["friend_offer"]=offer
			return

static func _offer_marketable(offer: Dictionary) -> bool:
	if not Catalog.is_marketable(str(offer.get("id",""))): return false
	return offer.get("kind","")!="SWAP" or Catalog.is_marketable(str(offer.get("want","")))

static func friend_offer(c: Dictionary) -> Dictionary:
	if not _main(c): return {}
	var s: Dictionary = c.get("skin_market",{})
	var offer: Dictionary = s.get("friend_offer",{})
	if not _offer_marketable(offer) or int(c.get("day",1))>=int(offer.get("expires",0)): return {}
	var owner := str(offer.get("owner",""))
	var id := str(offer.get("id",""))
	if not friend(c,owner) or not _active(c,owner): return {}
	var f: Dictionary = s.get("npc",{}).get(owner,{})
	if f.is_empty(): return {}
	var out := offer.duplicate()
	match str(out.get("kind","")):
		"SELL":
			var q := listing(c,owner)
			if q.is_empty() or str(q["id"])!=id or id in s["own"]: return {}
			out["amount"]=int(q["minimum"])
		"BUY":
			if not Supply.has(s,"you",id) or not id in s["own"] or id in f["ids"] or str(f.get("wish",""))!=id or f["ids"].size()>=MAX_ITEMS or free_cash(c,s,owner)<quote(s,id): return {}
			out["amount"]=quote(s,id)
		"SWAP":
			var q := swap_quote(c,owner,id)
			if q.is_empty() or str(q["want"])!=str(out.get("want","")): return {}
			out["amount"]=int(q["net"])
		_: return {}
	return out

static func accept_friend(c: Dictionary,expected: Dictionary) -> bool:
	var q := friend_offer(c)
	if q.is_empty() or q!=expected: return false
	var s: Dictionary = _market().state(c)
	var owner := str(q["owner"])
	var id := str(q["id"])
	var ok := false
	match str(q["kind"]):
		"SELL": ok=buy_listing(c,owner,id,int(q["amount"]))
		"BUY": ok=_move(c,s,"you",owner,id,int(q["amount"]),int(c.get("day",1)))
		"SWAP": ok=accept_swap(c,owner,id,str(q["want"]),int(q["amount"]))
	if ok: s["friend_offer"]={}
	return ok

static func decline_friend(c: Dictionary) -> bool:
	if not _main(c) or c.get("skin_market",{}).get("friend_offer",{}).is_empty(): return false
	var s: Dictionary = _market().state(c)
	s["friend_offer"]={}
	return true
