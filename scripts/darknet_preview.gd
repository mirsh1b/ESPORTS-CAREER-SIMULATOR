extends RefCounted

# Read-only projection of real career records. A weekly intention is not a
# published listing, and neither a draft nor an estimate authorizes a payment.
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Market = preload("res://scripts/faceit_account_market.gd")
const Trade = preload("res://scripts/darknet_trade.gd")
const Terms = preload("res://scripts/darknet_service_terms.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const AntiCheat = preload("res://scripts/faceit_anticheat.gd")
const SECTIONS := ["market","sell","boost","boosters","deals","messages","risks"]

const Handles = preload("res://scripts/darknet_handles.gd")

static func alias(owner: String,c: Dictionary={}) -> String:
	return Handles.player(c) if owner=="you" else Handles.npc(owner)

static func private_alias(owner: String) -> String:
	return "anon_" + ("darknet-fiction-v1/"+owner).sha256_text().substr(0,8)

static func metrics(history: Array) -> Dictionary:
	var kills := 0
	var deaths := 0
	var rounds := 0
	var damage := 0
	var wins := 0
	var played := 0
	var damage_rows := 0
	for raw in history:
		if not raw is Dictionary: continue
		var row: Dictionary = raw
		kills += maxi(0,int(row.get("kills",0)))
		deaths += maxi(0,int(row.get("deaths",0)))
		if row.has("damage") and int(row.get("rounds",0))>0:
			damage += maxi(0,int(row["damage"]))
			rounds += int(row["rounds"])
			damage_rows += 1
		if row.has("won"):
			played += 1
			if bool(row["won"]): wins += 1
	return {"kd":"%.2f"%(float(kills)/deaths) if deaths>0 else "—","adr":"%.1f"%(float(damage)/rounds) if damage_rows>0 and rounds>0 else "—","wr":"%.0f%%"%(100.0*wins/played) if played>0 else "—"}

static func own_accounts(c: Dictionary) -> Array:
	var result: Array = []
	var state := Accounts.state(c)
	for key in state["own"]:
		var id := str(key)
		var row: Dictionary = state["own"][key]
		var history: Array = Accounts.value(c,id,"faceit_history",[])
		var data := {"id":id,"name":str(row.get("name",id)),"elo":int(Accounts.value(c,id,"elo",650)),"matches":int(Accounts.value(c,id,"matches",0)),"darknet_boosted_elo":int(Accounts.value(c,id,"darknet_boosted_elo",0)),"darknet_boost_base_elo":int(Accounts.value(c,id,"darknet_boost_base_elo",0)),"darknet_boost_match_start":int(Accounts.value(c,id,"darknet_boost_match_start",0)),"created":int(row.get("created",c.get("day",1))),"faceit_history":history,"faceit_social":Accounts.value(c,id,"faceit_social",{}),"locked":bool(row.get("locked",false)),"active":id==state["active"]}
		data["quote"] = Market.quote(data,int(c.get("day",1))) if not Moderation.banned(c,"you") and not data["locked"] else 0
		result.append(data)
	return result

# Do not expose raw match rows: they include names, account IDs and news snapshots.
static func public_history(history: Array) -> Array:
	var result: Array = []
	for raw in history.slice(maxi(0,history.size()-20)):
		if not raw is Dictionary: continue
		var row := {}
		for key in ["kills","deaths","rounds","damage","rating","headshots","won","map","score"]:
			if raw.has(key): row[key]=raw[key]
		result.append(row)
	return result

static func offers(c: Dictionary) -> Array:
	var result: Array=[]
	var day:=int(c.get("day",1))
	for row in Trade.state(c)["listings"].values():
		var owner:=str(row["seller"])
		if not Trade.eligible(c,owner,day) or day-int(row["day"])>=Trade.EXPIRY: continue
		var a:=Trade.find(c,owner,str(row["uid"]))
		if a.is_empty() or a["locked"] or not Market.sale_elo_allowed(int(a["data"].get("elo",650))): continue
		var data: Dictionary=a["data"]
		if int(row["price"])>Market.max_listing_price(Market.market_elo(data)): continue
		var nickname:=str(a["name"])
		# Legacy NPC identity and main account share a name; mask this until transfer.
		if owner!="you" and nickname==str(Trade.person(c,owner).get("name","")):
			nickname=nickname.left(2)+"•••"
		result.append({"lot":Trade.public_lot(row),"seller":private_alias(owner),"name":nickname,"elo":int(data.get("elo",650)),"matches":int(data.get("matches",0)),"wins":int(data.get("wins",0)),"losses":int(data.get("losses",0)),"created":int(a["created"]),"history":public_history(data.get("faceit_history",[])),"price":int(row["price"]),"own":owner=="you","available":not Trade.busy(c,owner),"listed":int(row["day"])})
	result.sort_custom(func(a: Dictionary,b: Dictionary):return int(a["price"])>int(b["price"]) if int(a["price"])!=int(b["price"]) else str(a["lot"])<str(b["lot"]))
	return result

static func boost_interest(c: Dictionary) -> Array:
	var result: Array = []
	var people := {}
	for p in c.get("faceit_players",[]): people[str(p.get("id",""))]=p
	var intents: Dictionary = c.get("faceit_account_economy",{}).get("intentions",{})
	for owner in intents:
		var row: Dictionary = intents[owner]
		if row.get("kind","")!="BOOST" or not people.has(owner): continue
		var p: Dictionary = people[owner]
		if p.has("retired_day") or AntiCheat.protected_identity(p) or Moderation.banned(c,str(owner)): continue
		var budget := mini(int(row.get("budget",0)),int(Market.funds(c,str(owner))["available"]))
		if budget<=0: continue
		result.append({"buyer":private_alias(str(owner)),"budget":budget})
	return result

static func boost_quote(from_elo: int, target: int) -> int:
	return Terms.quote(from_elo,target) if Terms.valid_new_order(from_elo,target) else 0

static func drafts(c: Dictionary) -> Dictionary:
	var data: Variant = c.get("darknet_drafts",{})
	return data if data is Dictionary else {}

static func change_draft(c: Dictionary, kind: String, account: String, amount: int, persist: Callable, remove: bool = false) -> bool:
	if not kind in ["sale","boost"] or Accounts.session_busy(c) or not persist.is_valid(): return false
	var next := drafts(c).duplicate(true)
	var rows: Dictionary = next.get(kind,{}) if next.get(kind,{}) is Dictionary else {}
	if remove:
		if not rows.has(account): return false
		rows.erase(account)
	else:
		var selected := {}
		for row in own_accounts(c):
			if row["id"]==account: selected=row; break
		if selected.is_empty() or int(selected["quote"])<=0: return false
		if kind=="sale" and (not Market.sale_elo_allowed(int(selected["elo"])) or amount<1 or amount>10000000): return false
		if kind=="boost" and (amount-int(selected["elo"])>1000 or boost_quote(int(selected["elo"]),amount)<=0): return false
		rows[account]={"amount":amount,"day":int(c.get("day",1)),"elo":int(selected["elo"])}
	next[kind]=rows
	var staged := c.duplicate()
	staged["darknet_drafts"]=next
	if not bool(persist.call(staged)): return false
	c["darknet_drafts"]=next
	return true
