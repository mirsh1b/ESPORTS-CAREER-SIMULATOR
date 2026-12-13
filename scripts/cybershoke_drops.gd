extends RefCounted
# Optional, very rare in-game promotional gifts. No purchases of rolls,
# no guaranteed reward, no retroactive credit, no real-world money.
const Market = preload("res://scripts/skin_market.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const Mail = preload("res://scripts/player_mail.gd")
const MINUTES_PER_ATTEMPT := 60
const DAILY_MINUTES := 60
const ODDS := 240
const COOLDOWN_MINUTES := 30*1440
const COMMON_MAX := 300
const MEDIUM_MIN := 500
const MEDIUM_MAX := 1500
const RARE_MIN := 3000
const RARE_MAX := 8000

static func _state(s: Dictionary,storage_key: String,seed_value: String) -> Dictionary:
	var d: Dictionary = s.get(storage_key,{}) if s.get(storage_key,{}) is Dictionary else {}
	if not d.get("seed") is String or str(d.get("seed","")).is_empty():
		d["seed"] = seed_value
	for key in ["attempts","awards","day","today","carry","last_until","cooldown_until"]:
		var value = d.get(key,0)
		d[key] = maxi(0,int(value)) if value is int or value is float else 0
	d["carry"] = clampi(int(d["carry"]),0,MINUTES_PER_ATTEMPT-1)
	d["today"] = clampi(int(d["today"]),0,DAILY_MINUTES)
	s[storage_key] = d
	return d

static func state(c: Dictionary,s: Dictionary) -> Dictionary:
	return _state(s,"elite_drops","elite-gift-v1/"+str(c.get("player_name",""))+"/"+str(c.get("career_id","")))

static func npc_state(c: Dictionary,p: Dictionary,f: Dictionary) -> Dictionary:
	var d := _state(f,"dm_elite_drops","elite-gift-npc-v1/"+str(p.get("id",""))+"/"+str(c.get("career_id","")))
	d["owner"]=str(p.get("id",""))
	return d

# Stable attempt identity, independent of UI, wall-clock time, reloads or
# disconnecting. Every failed attempt is consumed just like a successful one.
static func roll(seed_value: String,attempt: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/attempt/%d"%[seed_value,attempt]).hash()
	if rng.randi_range(1,ODDS)!=1:
		return ""
	var quality := rng.randi_range(0,999)
	# Only common gifts become four times rarer. Rejected common rolls
	# remain empty; medium and rare outcomes retain their original odds.
	if quality<950:
		return "COMMON" if rng.randi_range(1,4)==1 else ""
	return "MEDIUM" if quality<990 else "RARE"

static func eligible_price(quality: String,amount: int) -> bool:
	match quality:
		"COMMON": return amount>0 and amount<=COMMON_MAX
		"MEDIUM": return amount>=MEDIUM_MIN and amount<=MEDIUM_MAX
		"RARE": return amount>=RARE_MIN and amount<=RARE_MAX
	return false

static func _candidate(s: Dictionary,own: Array,d: Dictionary,quality: String) -> String:
	if own.size()>=Market.MAX_ITEMS:
		return ""
	var candidates: Array = []
	for item in Catalog.ITEMS:
		var id := str(item["id"])
		# Minted rewards do not depend on exchange inventory.
		# Both catalogue and live price must fit the reward's economic ceiling.
		if not own.has(id) and eligible_price(quality,int(item["price"])) and eligible_price(quality,Market.price_in(s,id)):
			candidates.append(id)
	if candidates.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/item/%d"%[d["seed"],int(d["attempts"])]).hash()
	return str(candidates[rng.randi_range(0,candidates.size()-1)])

static func award(c: Dictionary,d: Dictionary,quality: String,at: int,map_name: String) -> bool:
	var s := Market.state(c)
	var id := _candidate(s,Market.clean(s["own"]),d,quality)
	if id.is_empty(): return false
	var item := Market.item(id)
	var value := Market.price_in(s,id)
	if not Market.grant_drop(c,id):
		return false
	d["awards"] = int(d["awards"])+1
	d["cooldown_until"] = at+COOLDOWN_MINUTES
	var day := floori(float(at)/1440.0)+1
	Mail.send(c,"dm-elite-drop:%d"%int(d["attempts"]),"INFO","CYBERSHOKE","DM_ELITE_DROP",str(item["name"]),id,0,day,{"skin":id,"account_uid":Market.Cases.account_uid(c),"name":str(item["name"]),"wear":str(item.get("wear","")),"value":value,"quality":quality,"map":map_name},posmod(at,1440))
	return true

# Caller supplies only an already simulated combat interval, never queue,
# browsing, offline time or uncharged practice. Count actual paid minutes,
# even if the subscription expires during the interval.
static func credit(c: Dictionary,s: Dictionary,start: int,end: int,map_name: String) -> void:
	if str(s.get("subscription","FREE"))!="ELITE" or int(s.get("expires",0))<=start or end<=start:
		return
	var d := state(c,s)
	_credit_interval(d,start,mini(end,int(s["expires"])),func(quality: String,at: int): award(c,d,quality,at,map_name))

static func award_npc(c: Dictionary,f: Dictionary,d: Dictionary,quality: String,at: int) -> bool:
	var s := Market.state(c)
	var id := _candidate(s,Market.clean(f.get("ids",[])),d,quality)
	if id.is_empty() or not Market.grant_npc_dm_drop(s,f,id,str(d.get("owner",""))): return false
	d["awards"]=int(d["awards"])+1
	d["cooldown_until"]=at+COOLDOWN_MINUTES
	return true

static func credit_npc(c: Dictionary,p: Dictionary,start: int,end: int) -> void:
	var f := Market.finance(c,p)
	if str(f.get("dm_plan","FREE"))!="ELITE" or int(f.get("dm_expires",0))<=start or end<=start: return
	var d := npc_state(c,p,f)
	_credit_interval(d,start,mini(end,int(f["dm_expires"])),func(quality: String,at: int): award_npc(c,f,d,quality,at))

# Identical caps, odds, cooldown, paid-time clipping and idempotence.
static func _credit_interval(d: Dictionary,start: int,until: int,deliver: Callable) -> void:
	var from := maxi(start,int(d["last_until"]))
	if until<=from:
		return
	d["last_until"] = until
	for minute in range(from,until):
		var day := floori(float(minute)/1440.0)+1
		if day!=int(d["day"]):
			d["day"] = day
			d["today"] = 0
		if minute<int(d["cooldown_until"]) or int(d["today"])>=DAILY_MINUTES:
			continue
		d["today"] = int(d["today"])+1
		d["carry"] = int(d["carry"])+1
		if int(d["carry"])<MINUTES_PER_ATTEMPT:
			continue
		d["carry"] = 0
		d["attempts"] = int(d["attempts"])+1
		var quality := roll(str(d["seed"]),int(d["attempts"]))
		if not quality.is_empty():
			deliver.call(quality,minute+1)
