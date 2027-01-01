extends RefCounted
# Offline fictional economy. Listing IDs identify accounts, not their current
# owner or local slot. No external credentials, accounts or payment services.
const Accounts = preload("res://scripts/faceit_accounts.gd")
const LinkConsent = preload("res://scripts/link_faceit_connections.gd")
const LoanLedger = preload("res://scripts/darknet_order_ledger.gd")
const Pricing = preload("res://scripts/faceit_account_market.gd")
const Registration = preload("res://scripts/faceit_registration.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Anti = preload("res://scripts/faceit_anticheat.gd")
const Lookup = preload("res://scripts/roster_lookup.gd")
const Special = preload("res://scripts/special_npc.gd")
const FEE_PERCENT := 5
const MAX_PRICE := 10000000
const MAX_LISTINGS := 200
const EXPIRY := 28

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary=c.get("darknet_market",{}) if c.get("darknet_market",{}) is Dictionary else {}
	for key in ["listings","history"]:
		if not s.get(key) is Dictionary: s[key]={}
	if not s.has("fees"): s["fees"]=0
	if not s.has("serial"): s["serial"]=0
	if not s.get("cost_basis") is Dictionary: s["cost_basis"]={}
	if not s.get("resale_profit") is Dictionary: s["resale_profit"]={}
	c["darknet_market"]=s
	var previous_schema:=int(s.get("price_schema",0))
	if previous_schema<Pricing.PRICE_SCHEMA:
		# Set before resolving account payloads, so normalization is idempotent.
		s["price_schema"]=Pricing.PRICE_SCHEMA
		_reprice_legacy_listings(c,s,previous_schema)
	return s

# Migrate live offers once, not completed sales, cost basis or balances.
# Rotate serials on price changes so a stale confirmation cannot buy at
# another price. Existing low-ELO asks retain their relative discount.
static func _reprice_legacy_listings(c: Dictionary,s: Dictionary,previous_schema: int) -> void:
	var rows: Dictionary=s["listings"]
	for uid in rows.keys():
		if not rows[uid] is Dictionary:
			rows.erase(uid)
			continue
		var listing: Dictionary=rows[uid]
		var account:=find(c,str(listing.get("seller","")),str(uid))
		if account.is_empty():
			rows.erase(uid)
			continue
		var elo:=int(account["data"].get("elo",650))
		var market_elo:=Pricing.market_elo(account["data"])
		var old_price:=int(listing.get("price",0))
		if old_price<=0 or not Pricing.sale_elo_allowed(elo):
			rows.erase(uid)
			continue
		var price:=old_price
		if previous_schema<2 and elo<=Pricing.LOW_ELO_CEILING:
			price=maxi(1,roundi(float(old_price)/Pricing.LOW_ELO_PRICE_DIVISOR))
		if previous_schema<5 and market_elo>=2000:
			price=maxi(1,roundi(float(price)*1.70))
		price=mini(price,Pricing.max_listing_price(market_elo))
		if price!=old_price:
			s["serial"]=int(s["serial"])+1
			listing["serial"]=s["serial"]
			listing["price"]=price

static func person(c: Dictionary, owner: String) -> Dictionary:
	return Lookup.active(c.get("faceit_players",[]),owner)

static func eligible(c: Dictionary, owner: String, day: int) -> bool:
	if Moderation.banned(c,owner,day): return false
	var services: Dictionary=c.get("darknet_service",{})
	if owner in [str(services.get("active",{}).get("client","")),str(services.get("active",{}).get("helper",""))] or services.get("npc_clients",{}).has(owner) or services.get("npc_active",{}).has(owner) or services.get("npc_helpers",{}).has(owner): return false
	if owner=="you": return true
	if not owner.begins_with("npc_") or owner.trim_prefix("npc_").contains("_") or Special.is_identity(owner): return false
	var p := person(c,owner)
	return not p.is_empty() and not p.has("retired_day") and not Anti.protected_identity(p) and str(p.get("career_life",{}).get("club","")).is_empty()

static func busy(c: Dictionary, owner: String) -> bool:
	var q: Dictionary=c.get("shared_faceit_queue",{})
	if owner=="you": return Accounts.session_busy(c)
	if q.get("entries",{}).has(owner): return true
	# Human invitations can reference an alternate slot rather than a person.
	# Resolve both lists to the physical operator before allowing a transfer.
	for id in q.get("human",{}).get("ids",[])+q.get("human",{}).get("party",[]):
		if Accounts.owner_id(str(id))==owner: return true
	for game in c.get("live_faceit",{}).get("active",[]):
		var lobby: Dictionary=game.get("lobby",{})
		for p in lobby.get("ours",[])+lobby.get("theirs",[]):
			if Accounts.owner_id(str(p.get("id","")))==owner: return true
	return false

# Legacy person bonds are not proof of account-level friendship.
# Preserve explicit account graphs, but never export private person trust.
static func _ensure_social(c: Dictionary,owner: String,a: Dictionary) -> void:
	if owner=="you" or str(a["slot"])!=owner: return
	var p:=person(c,owner)
	var stored: Dictionary=p.get("faceit_account_payload",{})
	if stored.has("faceit_social") or p.has("faceit_social"): return
	a["data"]["faceit_social"]={"friends":[],"friend_links":{},"bonds":{},"shared_matches":{},"friendship_v2":true}

static func _graph_key(owner: String,slot: String) -> String:
	return "you:"+slot if owner=="you" else slot

static func move_account_graph(c: Dictionary,a: Dictionary,destination: String) -> void:
	var followers=load("res://scripts/faceit_followers.gd")
	followers.move_account(c,"account-transfer:"+str(a["uid"]),destination)

static func _payload(record: Dictionary) -> Dictionary:
	var data := Accounts._fresh()
	var stored: Dictionary=record.get("faceit_account_payload",{})
	data.merge(stored.duplicate(true),true)
	for key in Accounts.ACCOUNT_KEYS:
		if key=="history" or key=="faceit_history": continue
		if record.has(key) and not stored.has(key):
			var value: Variant=record[key]
			data[key]=value.duplicate(true) if value is Dictionary or value is Array else value
	for key in ["elo","matches","peak_elo"]:
		if record.has(key): data[key]=record[key]
	var recent: Array=record.get("history",[])
	if not recent.is_empty() or not stored.has("faceit_history"): data["faceit_history"]=recent.duplicate(true)
	var totals:=Accounts.result_totals(record)
	data["wins"]=totals["wins"]
	data["losses"]=totals["losses"]
	data.merge(Accounts.DetailStats.snapshot(record).duplicate(true),true)
	return data

static func _own_uid(key: Variant,row: Dictionary) -> String:
	return str(row.get("account_uid","faceit_you_"+str(key)))

static func _own_entry(c: Dictionary,s: Dictionary,key: Variant,row: Dictionary) -> Dictionary:
	var data: Dictionary=Accounts._capture(c) if key==s["active"] else row.get("data",{}).duplicate(true)
	return {"slot":str(key),"uid":_own_uid(key,row),"name":str(row["name"]),"created":int(row.get("created",1)),"data":data,"locked":bool(row.get("locked",false)),"darknet_contract":bool(row.get("darknet_contract",false))}

static func inventory(c: Dictionary, owner: String) -> Array:
	var result: Array=[]
	var s:=Accounts.state(c)
	if owner=="you":
		for key in s["own"]:
			result.append(_own_entry(c,s,key,s["own"][key]))
		return result
	var p:=person(c,owner)
	if p.is_empty() or p.has("retired_day"): return result
	if not bool(p.get("faceit_no_account",false)):
		result.append({"slot":owner,"uid":str(p.get("faceit_account_uid","faceit_primary_"+owner)),"name":str(p.get("faceit_name",p.get("name",owner))),"created":int(p.get("faceit_account_created",p.get("debut_day",1))),"data":_payload(p),"locked":bool(p.get("locked",false)),"darknet_contract":bool(p.get("darknet_contract",false))})
	for row in Accounts.aliases_for(c,owner):
		result.append({"slot":str(row["id"]),"uid":str(row.get("account_uid",row["id"])),"name":str(row["name"]),"created":int(row.get("created",1)),"data":_payload(row),"locked":bool(row.get("locked",false)),"darknet_contract":bool(row.get("darknet_contract",false))})
	return result

static func find(c: Dictionary, owner: String, uid: String) -> Dictionary:
	if owner=="you":
		# Normalize the real inventory first, preserving legacy UID repair.
		# Only detach the matching payload; other accounts' archives stay put.
		var s:=Accounts.state(c)
		for key in s["own"]:
			var row: Dictionary=s["own"][key]
			if _own_uid(key,row)==uid: return _own_entry(c,s,key,row)
		return {}
	for a in inventory(c,owner):
		if a["uid"]==uid: return a
	return {}

static func slot_uid(c: Dictionary, owner: String, slot: String) -> String:
	if owner=="you":
		var s:=Accounts.state(c)
		for key in s["own"]:
			if str(key)==slot: return _own_uid(key,s["own"][key])
		return ""
	for a in inventory(c,owner):
		if a["slot"]==slot: return str(a["uid"])
	return ""

static func public_lot(row: Dictionary) -> String:
	return ("darknet-lot/"+str(row["uid"])+"/"+str(row["serial"])).sha256_text().substr(0,16)

static func resolve_lot(c: Dictionary, lot: String) -> String:
	for row in state(c)["listings"].values():
		if public_lot(row)==lot: return str(row["uid"])
	return ""

static func fee(price: int) -> int:
	return floori(float(maxi(0,price))*FEE_PERCENT/100.0)

# A linked FACEIT identity is part of a professional roster, not a transferable asset.
# Locked service loans are exempt so an already-running contract can be returned.
# NPC pros may sell aliases, but not the primary account that identifies their roster slot.
static func can_transfer(c: Dictionary,owner: String,a: Dictionary) -> bool:
	# A locked loan may be returned by its settlement path, but an unlocked
	# record still marked as a contract must never enter a new trade.
	if bool(a.get("locked",false)): return true
	if bool(a.get("darknet_contract",false)): return false
	if owner=="you":
		return LinkConsent.can_transfer_own_account(c,str(a.get("slot","")))
	if LinkConsent.pro_member(c,owner) and str(a.get("slot",""))==owner:
		return false
	return true

static func publish(c: Dictionary, owner: String, uid: String, price: int, day: int, confirmed: bool=false) -> bool:
	if LoanLedger.posted_uid_claimed(c.get("darknet_service",{}),uid): return false
	if owner=="you" and not c.get("darknet_service",{}).get("active",{}).is_empty(): return false
	if uid.is_empty() or price<1 or price>MAX_PRICE or not eligible(c,owner,day) or busy(c,owner): return false
	var a:=find(c,owner,uid)
	if a.is_empty() or a["locked"] or not Pricing.sale_elo_allowed(int(a["data"].get("elo",650))) or not can_transfer(c,owner,a): return false
	if price>Pricing.max_listing_price(Pricing.market_elo(a["data"])): return false
	if owner=="you" and Accounts.state(c)["own"].size()==1 and not confirmed: return false
	var s:=state(c)
	var rows: Dictionary=s["listings"]
	if rows.has(uid):
		if rows[uid]["seller"]!=owner: return false
		if int(rows[uid]["price"])!=price:
			s["serial"]=int(s["serial"])+1
			rows[uid]["serial"]=s["serial"]
		rows[uid]["price"]=price
		rows[uid]["last_confirmed"]=bool(rows[uid].get("last_confirmed",false)) or confirmed
		return true
	if rows.size()>=MAX_LISTINGS: return false
	s["serial"]=int(s["serial"])+1
	rows[uid]={"seller":owner,"uid":uid,"price":price,"day":day,"serial":s["serial"],"last_confirmed":confirmed}
	return true

static func cancel(c: Dictionary, owner: String, uid: String) -> bool:
	var rows: Dictionary=state(c)["listings"]
	if not rows.has(uid) or rows[uid]["seller"]!=owner: return false
	rows.erase(uid)
	return true

static func _install_primary(p: Dictionary, a: Dictionary) -> void:
	for key in ["link_reconnect_since","link_reconnect_acquired_uid","link_reconnect_auto_uid"]: p.erase(key)
	# Replacing a primary account must never carry an old public identity link.
	p["link_faceit_public_uid"]=""
	p.erase("link_faceit_team_auto_uid")
	p.erase("link_faceit_team_auto_private_uid")
	p.erase("link_faceit_private_uid")
	p.erase("link_disclosure")
	p.erase("link_primary_disclosure_decisions")
	p.erase("link_primary_auto_disabled_uid")
	var data: Dictionary=a["data"]
	p["faceit_account_uid"]=a["uid"]
	p["faceit_name"]=a["name"]
	p["faceit_account_created"]=a["created"]
	p["faceit_avatar_seed"]=str(a.get("avatar_seed",a["uid"]))
	p["faceit_avatar_choice"]=int(a.get("avatar_choice",-1))
	p["faceit_avatar_portrait"]=int(a.get("avatar_portrait",-1))
	p.erase("faceit_social")
	p.erase("faceit_result_totals")
	p.erase("faceit_detailed_stats")
	p["faceit_account_payload"]=data.duplicate(true)
	p["elo"]=int(data.get("elo",650))
	p["matches"]=int(data.get("matches",0))
	p["history"]=data.get("faceit_history",[]).duplicate(true)
	p["peak_elo"]=int(data.get("peak_elo",p["elo"]))
	p["faceit_no_account"]=false
	p.erase("faceit_reentry")

static func _take(c: Dictionary, owner: String, a: Dictionary, day: int) -> void:
	var s:=Accounts.state(c)
	var slot:=str(a["slot"])
	_ensure_social(c,owner,a)
	LinkConsent.cancel_pending(c,owner,slot,str(a["uid"]))
	# A transfer never carries the previous holder's LINK verification.
	# Keep physical-person identity and private relationships on that person.
	if owner=="you":
		var source: Dictionary=s["own"][slot]
		source.erase("link_private_uid")
		source.erase("link_public_uid")
		source.erase("link_disclosure")
	else:
		var holder := person(c,owner)
		if holder.get("link_faceit_public_uid","")==a["uid"] or holder.get("link_faceit_private_uid","")==a["uid"]:
			holder["link_faceit_public_uid"]=""
			holder.erase("link_faceit_private_uid")
			holder.erase("link_disclosure")
	var followers=load("res://scripts/faceit_followers.gd")
	followers.move_account(c,_graph_key(owner,slot),"account-transfer:"+str(a["uid"]))
	if owner=="you":
		var account: Dictionary=s["own"][slot]
		a["avatar_seed"]=str(account.get("avatar_seed","you:"+str(c.get("player_name","ROOKIE"))+":"+slot))
		a["avatar_choice"]=int(account.get("avatar_choice",-1))
		var portraits=load("res://scripts/player_portraits.gd")
		a["avatar_portrait"]=int(account.get("avatar_portrait",portraits.choice(c) if not account.has("avatar_seed") and int(a["avatar_choice"])<0 else -1))
		Accounts.picker_slots(c,true)
		s["own"].erase(slot)
		if s["active"]==slot:
			s["active"]=""
			s["signed_in"]=false
			if s["own"].is_empty():
				var fresh:=Accounts._fresh()
				for key in Accounts.ACCOUNT_KEYS: c[key]=fresh[key]
			else:
				var next:=str(s["own"].keys()[0])
				var data: Dictionary=s["own"][next]["data"]
				var fresh:=Accounts._fresh()
				fresh.merge(data,true)
				for key in Accounts.ACCOUNT_KEYS: c[key]=fresh[key]
				s["own"][next]["data"]={}
				s["active"]=next
		return
	if slot!=owner:
		var account: Dictionary=s["npc"][slot]
		a["avatar_seed"]=str(account.get("avatar_seed",slot))
		a["avatar_choice"]=int(account.get("avatar_choice",-1))
		a["avatar_portrait"]=int(account.get("avatar_portrait",-1))
		s["npc"].erase(slot)
		return
	var p:=person(c,owner)
	a["avatar_seed"]=str(p.get("faceit_avatar_seed",owner))
	a["avatar_choice"]=int(p.get("faceit_avatar_choice",-1))
	a["avatar_portrait"]=int(p.get("faceit_avatar_portrait",-1))
	var others:=Accounts.aliases_for(c,owner).filter(func(row): return not bool(row.get("locked",false)) and not bool(row.get("darknet_contract",false)))
	if not others.is_empty():
		var other: Dictionary=others[0]
		var promoted:=find(c,owner,str(other.get("account_uid",other["id"])))
		promoted["avatar_seed"]=str(other.get("avatar_seed",other["id"]))
		promoted["avatar_choice"]=int(other.get("avatar_choice",-1))
		promoted["avatar_portrait"]=int(other.get("avatar_portrait",-1))
		followers.move_account(c,str(other["id"]),owner)
		# Promotion changes the slot; do not deliver an obsolete slot notice.
		LinkConsent.cancel_pending(c,owner,str(other["id"]),str(promoted["uid"]))
		_install_primary(p,promoted)
		s["npc"].erase(other["id"])
	else:
		p["faceit_no_account"]=true
		for key in ["link_reconnect_since","link_reconnect_acquired_uid","link_reconnect_auto_uid"]: p.erase(key)
		p["link_faceit_public_uid"]=""
		p.erase("link_faceit_team_auto_uid")
		p.erase("link_faceit_team_auto_private_uid")
		p.erase("link_faceit_private_uid")
		p.erase("link_disclosure")
		p.erase("link_primary_disclosure_decisions")
		p.erase("link_primary_auto_disabled_uid")
		p.erase("faceit_account_uid")
		p.erase("faceit_account_payload")
		p.erase("faceit_result_totals")
		p.erase("faceit_detailed_stats")
		p.erase("faceit_name")
		p.erase("faceit_social")
		p.erase("faceit_avatar_seed")
		p.erase("faceit_avatar_choice")
		p.erase("faceit_avatar_portrait")
		p["elo"]=650 # compatibility placeholder, never enters ranked play
		p["matches"]=0
		p["history"]=[]
		p["peak_elo"]=650
		p["faceit_reentry"]={"since":day,"next_day":day+7,"decision":"TRAIN"}

static func _give(c: Dictionary, owner: String, a: Dictionary) -> void:
	var s:=Accounts.state(c)
	if owner=="you":
		var serial:=maxi(1,int(s.get("next_alt_serial",1)))
		var slot:="alt_%d"%serial
		while s["own"].has(slot):
			serial+=1
			slot="alt_%d"%serial
		s["next_alt_serial"]=serial+1
		var empty: bool=s["own"].is_empty()
		var position := Accounts.picker_slots(c,true).find("")+1
		s["own"][slot]={"picker_slot":position,"owner":"you","account_uid":a["uid"],"name":a["name"],"created":a["created"],"avatar_seed":str(a.get("avatar_seed",a["uid"])),"avatar_choice":int(a.get("avatar_choice",-1)),"avatar_portrait":int(a.get("avatar_portrait",-1)),"data":a["data"].duplicate(true)}
		move_account_graph(c,a,"you:"+slot)
		if empty:
			var data:=Accounts._fresh()
			data.merge(a["data"],true)
			for key in Accounts.ACCOUNT_KEYS: c[key]=data[key]
			s["own"][slot]["data"]={}
			s["active"]=slot
			s["signed_in"]=false
		return
	# A legacy contract can keep the account on loan through initial load.
	# Repair it only on return to an NPC, never in the player's inventory.
	if bool(a.get("locked",false)): Accounts.repair_registered_nickname(c,a,str(a["uid"]))
	var p:=person(c,owner)
	if bool(p.get("faceit_no_account",false)):
		_install_primary(p,a)
		move_account_graph(c,a,owner)
		return
	var serials: Dictionary=s["next_npc_serial"]
	var serial:=maxi(1,int(serials.get(owner,1)))
	var prefix:="npc_alt_%s_"%owner.trim_prefix("npc_")
	var id:=prefix+str(serial)
	while s["npc"].has(id) or c.get("npc_generations",{}).get("retired_aliases",{}).has(id):
		serial+=1
		id=prefix+str(serial)
	serials[owner]=serial+1
	var data: Dictionary=a["data"]
	s["npc"][id]={"id":id,"owner":owner,"account_uid":a["uid"],"name":a["name"],"created":a["created"],"elo":int(data.get("elo",650)),"matches":int(data.get("matches",0)),"history":data.get("faceit_history",[]).duplicate(true),"peak_elo":int(data.get("peak_elo",650)),"faceit_account_payload":data.duplicate(true),"avatar_seed":str(a.get("avatar_seed",a["uid"])),"avatar_choice":int(a.get("avatar_choice",-1)),"avatar_portrait":int(a.get("avatar_portrait",-1))}
	move_account_graph(c,a,id)

static func can_purchase(c: Dictionary,buyer: String,uid: String,day: int,expected_price: int=-1) -> bool:
	if LoanLedger.posted_uid_claimed(c.get("darknet_service",{}),uid): return false
	var row: Dictionary=state(c)["listings"].get(uid,{})
	if row.is_empty(): return false
	var seller:=str(row["seller"])
	if seller=="you" and not c.get("darknet_service",{}).get("active",{}).is_empty(): return false
	var price:=int(row["price"])
	if price<1 or price>MAX_PRICE or (expected_price>=0 and price!=expected_price) or day-int(row["day"])>=EXPIRY: return false
	if seller=="you" and Accounts.state(c)["own"].size()==1 and not bool(row.get("last_confirmed",false)): return false
	if seller==buyer or not eligible(c,buyer,day) or not eligible(c,seller,day) or busy(c,buyer) or busy(c,seller): return false
	var a:=find(c,seller,uid)
	if a.is_empty() or a["locked"] or not Pricing.sale_elo_allowed(int(a["data"].get("elo",650))) or not can_transfer(c,seller,a): return false
	if price>Pricing.max_listing_price(Pricing.market_elo(a["data"])): return false
	if Registration.wallet(c,seller).is_empty() or Registration.wallet(c,buyer).is_empty(): return false
	var reserved := Accounts.reserved_slots(c) if buyer=="you" else 0
	var owned: int=Accounts.state(c)["own"].size() if buyer=="you" else inventory(c,buyer).size()
	return Pricing.can_buy(c,buyer,price,owned+reserved)

# A reused NPC primary slot must not resolve an old account's inbox or
# friendship to the new account. Preserve old records as historical data.
static func _archive_peer_social(s: Dictionary,slot: String,uid: String,day: int) -> void:
	var archived := {}
	for field in ["friends","team_friends","invites","muted","blocked","legacy_contacts"]:
		var values: Variant=s.get(field)
		if values is Array and slot in values:
			archived[field]=true
			while slot in values: values.erase(slot)
	for field in ["friend_links","friend_requests","dm_threads","bonds","shared_matches","relationships","impressions","friend_cooldown","invite_expiry","invite_cooldown","party_cooldown","party_reciprocity","reciprocal_offers","requeue_offers","requeue_until","duel_offers","opponent_party_offers","opponent_contact_until","dm_encounters","rivals","commendations","delayed_dm","dm_pending_offer"]:
		var values: Variant=s.get(field)
		if values is Dictionary and values.has(slot):
			archived[field]=values[slot]
			values.erase(slot)
	var feed: Variant=s.get("dialogue_feed")
	if feed is Array:
		var retained: Array=[]
		var removed: Array=[]
		for message in feed:
			if message is Dictionary and str(message.get("id",""))==slot: removed.append(message)
			else: retained.append(message)
		if not removed.is_empty():
			archived["dialogue_feed"]=removed
			s["dialogue_feed"]=retained
	if archived.is_empty(): return
	if not s.get("archived_account_contacts") is Dictionary: s["archived_account_contacts"]={}
	var history: Array=s["archived_account_contacts"].get(uid,[])
	history.append({"slot":slot,"day":day,"data":archived})
	s["archived_account_contacts"][uid]=history

static func _archive_player_peer(c: Dictionary,slot: String,uid: String,day: int) -> void:
	var accounts := Accounts.state(c)
	for key in accounts["own"]:
		var data: Dictionary=c if key==accounts["active"] else accounts["own"][key].get("data",{})
		var social: Variant=data.get("faceit_social")
		if social is Dictionary: _archive_peer_social(social,slot,uid,day)

# Only the account-scoped payloads are touched. Personal contacts are not
# stored here. A promoted alias's old slot is retired in the same transaction.
static func _archive_npc_peer(c: Dictionary,slot: String,uid: String,day: int) -> void:
	var accounts := Accounts.state(c)
	for source in [c.get("faceit_players",[]),accounts["npc"].values()]:
		for record in source:
			if not record is Dictionary: continue
			var payload: Variant=record.get("faceit_account_payload")
			var direct: Variant=record.get("faceit_social")
			if direct is Dictionary: _archive_peer_social(direct,slot,uid,day)
			if payload is Dictionary and payload.get("faceit_social") is Dictionary and not is_same(direct,payload["faceit_social"]):
				_archive_peer_social(payload["faceit_social"],slot,uid,day)

# Preserve the old owner's account-social history outside the transferable
# payload. The buyer receives competitive statistics, not someone else's
# correspondence, accumulated trust, or friendship privileges.
static func _reset_sold_social(c: Dictionary,a: Dictionary,seller: String,buyer: String,day: int,serial: int,ranked: Dictionary) -> Dictionary:
	var previous: Variant=a["data"].get("faceit_social",{})
	var old: Dictionary=previous if previous is Dictionary else {}
	var count := {}
	for field in ["friends","team_friends"]:
		var peers: Variant=old.get(field,[])
		if peers is Array:
			for peer in peers:
				if peer is String and not peer.is_empty() and peer!="you": count[peer]=true
	var ranked_count := 0
	for peer in ranked:
		var record: Variant=ranked[peer]
		if record is Dictionary and record.get("status")=="FRIEND": ranked_count+=1
	var fresh := {"friends":[],"friend_links":{},"team_friends":[],"friendship_v2":true}
	# Keep account competition and moderation state, not personal privileges.
	for field in ["country","queue_hour","community","qualification","qualification_titles","community_stats","season_titles","blocked","muted"]:
		if old.has(field):
			var value: Variant=old[field]
			fresh[field]=value.duplicate(true) if value is Array or value is Dictionary else value
	var archives: Variant=c.get("faceit_transfer_social_archive")
	if not archives is Dictionary:
		archives={}
		c["faceit_transfer_social_archive"]=archives
	var key := str(serial)
	# Transaction serials are unique in normal saves. A legacy collision
	# cannot overwrite the previous evidence.
	while archives.has(key): key+=":"
	archives[key]={"account_uid":str(a["uid"]),"seller":seller,"buyer":buyer,"day":day,"social":old,"ranked":ranked}
	a["data"]["faceit_social"]=fresh
	return {"explicit":count.size(),"ranked":ranked_count}

static func _ranked_epoch(c: Dictionary,slot: String,uid: String,day: int) -> void:
	if not c.get("faceit_ranked_chemistry_epochs") is Dictionary: c["faceit_ranked_chemistry_epochs"]={}
	var epochs: Dictionary=c["faceit_ranked_chemistry_epochs"]
	var old: Dictionary=epochs.get(slot,{})
	epochs[slot]={"uid":uid,"day":day,"serial":int(old.get("serial",0))+1}

static func purchase(c: Dictionary,buyer: String,uid: String,day: int,expected_price: int=-1) -> bool:
	if not can_purchase(c,buyer,uid,day,expected_price): return false
	var s:=state(c)
	var row: Dictionary=s["listings"][uid]
	var seller:=str(row["seller"])
	var a:=find(c,seller,uid)
	if a.is_empty() or not LoanLedger.unique_live_uid(c,uid,seller,str(a["slot"])): return false
	var price:=int(row["price"])
	var commission:=fee(price)
	var paid:=price-commission
	var debit:=Registration.wallet(c,buyer)
	var credit:=Registration.wallet(c,seller)
	# Everything above is preflight; synchronous settlement cannot interleave.
	var ranked_contacts=load("res://scripts/faceit_npc_contacts.gd")
	var ranked_archive: Dictionary=ranked_contacts.archive_sale(c,uid)
	if seller=="you" and uid=="faceit_you_main":
		_archive_npc_peer(c,"you",uid,day)
	if seller!="you":
		_archive_player_peer(c,str(a["slot"]),uid,day)
		_archive_npc_peer(c,str(a["slot"]),uid,day)
		if a["slot"]==seller:
			var alternatives:=Accounts.aliases_for(c,seller).filter(func(other): return not bool(other.get("locked",false)) and not bool(other.get("darknet_contract",false)))
			if not alternatives.is_empty():
				var promoted: Dictionary=alternatives[0]
				var promoted_uid := str(promoted.get("account_uid",promoted["id"]))
				_archive_player_peer(c,str(promoted["id"]),promoted_uid,day)
				_archive_npc_peer(c,str(promoted["id"]),promoted_uid,day)
	_take(c,seller,a,day)
	# Previous-owner data is archived in the same synchronous transaction.
	var archived_contacts := _reset_sold_social(c,a,seller,buyer,day,int(s["serial"])+1,ranked_archive)
	if seller!="you" and a["slot"]==seller:
		var replacement := person(c,seller)
		_ranked_epoch(c,seller,str(replacement.get("faceit_account_uid","")),day)
	_give(c,buyer,a)
	if buyer!="you":
		var recipient := person(c,buyer)
		if not recipient.is_empty() and recipient.get("faceit_account_uid")==uid:
			_ranked_epoch(c,buyer,uid,day)
			# The purchase date is not the account's original creation date.
			recipient["link_reconnect_since"]=day
			recipient["link_reconnect_acquired_uid"]=uid
	debit["balance"]=int(debit["balance"])-price
	debit["faceit_accounts_bought"]=int(debit.get("faceit_accounts_bought",0))+price
	credit["balance"]=int(credit["balance"])+paid
	credit["faceit_accounts_sold"]=int(credit.get("faceit_accounts_sold",0))+paid
	s["fees"]=int(s["fees"])+commission
	s["serial"]=int(s["serial"])+1
	var history_row := {"uid":uid,"name":a["name"],"buyer":buyer,"seller":seller,"price":price,"fee":commission,"day":day,"elo":a["data"].get("elo",650),"archived_social_contacts":archived_contacts}
	var basis: Dictionary=s["cost_basis"].get(uid,{})
	if str(basis.get("owner",""))==seller:
		var profit := paid-int(basis["price"])
		history_row["resale_profit"]=profit
		s["resale_profit"][seller]=int(s["resale_profit"].get(seller,0))+profit
	s["cost_basis"][uid]={"owner":buyer,"price":price}
	s["history"][str(s["serial"])]=history_row
	s["listings"].erase(uid)
	return true

# A purchase can retire two slots (sale and promotion). Isolate their
# peer records without cloning every player's match history.
static func _peer_copy(record: Dictionary) -> Dictionary:
	var copy:=record.duplicate()
	if record.get("faceit_social") is Dictionary: copy["faceit_social"]=record["faceit_social"].duplicate(true)
	var payload: Variant=record.get("faceit_account_payload")
	if payload is Dictionary and payload.get("faceit_social") is Dictionary:
		copy["faceit_account_payload"]=payload.duplicate()
		copy["faceit_account_payload"]["faceit_social"]=payload["faceit_social"].duplicate(true)
	return copy

static func _stage_trade(c: Dictionary,buy: bool) -> Dictionary:
	var view:=c.duplicate()
	if c.get("darknet_market") is Dictionary:
		var market: Dictionary=c["darknet_market"].duplicate()
		view["darknet_market"]=market
		for key in ["listings","cost_basis","resale_profit","history"] if buy else ["listings"]:
			if market.get(key) is Dictionary: market[key]=market[key].duplicate(key=="listings")
	if not buy: return view
	for key in ["faceit_followers","faceit_social","link_private_inbox"]:
		if c.get(key) is Dictionary: view[key]=c[key].duplicate(true)
	for key in ["pro_career","faceit_transfer_social_archive","faceit_ranked_chemistry_epochs","skin_market"]:
		if c.get(key) is Dictionary: view[key]=c[key].duplicate()
	# Contacts are unlinked from the two adjacency dictionaries only.
	var contacts: String=load("res://scripts/faceit_npc_contacts.gd").FIELD
	if c.get(contacts) is Dictionary:
		view[contacts]=c[contacts].duplicate()
		for uid in view[contacts]:
			if view[contacts][uid] is Dictionary: view[contacts][uid]=view[contacts][uid].duplicate()
	if view.get("skin_market",{}).get("npc") is Dictionary:
		var wallets: Dictionary=view.skin_market.npc.duplicate()
		view.skin_market.npc=wallets
		for id in wallets: wallets[id]=wallets[id].duplicate()
	var ac: Dictionary=c.faceit_accounts.duplicate()
	view["faceit_accounts"]=ac
	ac.own=Accounts.copy_slots(ac.own)
	for slot in ac.own:
		var data: Dictionary=ac.own[slot].get("data",{})
		if data.get("faceit_social") is Dictionary: data.faceit_social=data.faceit_social.duplicate(true)
	ac.npc=ac.npc.duplicate()
	for id in ac.npc: ac.npc[id]=_peer_copy(ac.npc[id])
	var players: Array=c.get("faceit_players",[]).duplicate()
	view["faceit_players"]=players
	for i in players.size(): players[i]=_peer_copy(players[i])
	return view

# Commit after validation, preserving the root dictionary identity.
static func action(c: Dictionary,kind: String,uid: String,price: int,persist: Callable,confirmed: bool=false) -> bool:
	if not persist.is_valid() or Accounts.session_busy(c) or preload("res://scripts/identity_checkpoint.gd").blocked(c): return false
	var staged:=_stage_trade(c,kind=="buy") if Accounts.can_stage(c,persist) else c.duplicate(true)
	var day:=int(c.get("day",1))
	var ok:=false
	match kind:
		"publish": ok=publish(staged,"you",uid,price,day,confirmed)
		"cancel": ok=cancel(staged,"you",uid)
		"buy": ok=purchase(staged,"you",resolve_lot(staged,uid),day,price)
	if not ok or not bool(persist.call(staged)): return false
	# Keep root Dictionary identity (controller, page and save references).
	c.clear()
	c.merge(staged)
	return true

# A legacy contracted NPC who genuinely lost a primary account can pay the
# normal registration fee to return. This is not permission to trade a pro UID.
static func _pro_registration_eligible(c: Dictionary,p: Dictionary,day: int) -> bool:
	var owner := str(p.get("id",""))
	if not LinkConsent.pro_member(c,owner) or p.has("retired_day") or bool(p.get("retired",false)) or bool(p.get("locked",false)) or bool(p.get("darknet_contract",false)) or Moderation.banned(c,owner,day): return false
	var services: Dictionary=c.get("darknet_service",{})
	return not owner in [str(services.get("active",{}).get("client","")),str(services.get("active",{}).get("helper",""))] and not services.get("npc_clients",{}).has(owner) and not services.get("npc_active",{}).has(owner) and not services.get("npc_helpers",{}).has(owner)

static func register_npc(c: Dictionary,p: Dictionary,day: int,pro_recovery: bool=false) -> bool:
	var owner:=str(p["id"])
	if Accounts.aliases_for(c,owner).size()>=Accounts.LIMIT: return false
	var allowed := _pro_registration_eligible(c,p,day) if pro_recovery else eligible(c,owner,day)
	if not bool(p.get("faceit_no_account",false)) or not allowed or busy(c,owner) or int(Pricing.funds(c,owner)["available"])<Registration.FEE: return false
	var s:=Accounts.state(c)
	var serials: Dictionary=s["next_npc_serial"]
	var serial:=maxi(1,int(serials.get(owner,1)))
	# Allocation uses the UID high-water mark, including transferred accounts.
	var uid:="faceit_registered_"+owner+"_"+str(serial)
	var name:=Accounts.npc_nickname(c,uid)
	if not Registration.charge(c,s,owner): return false
	serials[owner]=serial+1
	_install_primary(p,{"uid":uid,"name":name,"created":day,"data":Accounts._fresh()})
	p["link_reconnect_since"]=day
	p["link_reconnect_acquired_uid"]=str(p.get("faceit_account_uid",""))
	_ranked_epoch(c,owner,str(p.get("faceit_account_uid","")),day)
	s["minted_elo"]=int(s.get("minted_elo",0))+Accounts.START_ELO
	if pro_recovery: LinkConsent.sync_pro_connections(c)
	return true

static func daily(c: Dictionary,day: int,excluded: Array=[]) -> void:
	var s:=state(c)
	if day<=int(s.get("last_day",0)): return
	s["last_day"]=day
	var rows: Dictionary=s["listings"]
	for uid in rows.keys():
		var row: Dictionary=rows[uid]
		var owner:=str(row["seller"])
		var account:=find(c,owner,str(uid))
		# Listings created before a seller became a pro must not remain buyable.
		# Revalidate identity protection every day, not only at publication time.
		if day-int(row["day"])>=EXPIRY or not eligible(c,owner,day) or account.is_empty() or bool(account.get("locked",false)) or not Pricing.sale_elo_allowed(int(account["data"].get("elo",650))) or not can_transfer(c,owner,account):
			rows.erase(uid)
			continue
		# Revalidate the ceiling when rating changes; only NPC asks decay with age.
		var age := day-int(row["day"])
		var revised:=mini(int(row["price"]),Pricing.max_listing_price(int(account["data"].get("elo",650))))
		if owner!="you" and age>0 and age%7==0:
			revised=maxi(1,roundi(float(revised)*0.92))
		if revised!=int(row["price"]):
			row["price"]=revised
			s["serial"]=int(s["serial"])+1
			row["serial"]=s["serial"]
	var intentions: Dictionary=c.get("faceit_account_economy",{}).get("intentions",{})
	if day%7==0:
		for owner in intentions:
			if owner in excluded: continue
			var intent: Dictionary=intentions[owner]
			if intent.get("kind")=="SELL":
				var uid := slot_uid(c,str(owner),str(intent.get("account_id","")))
				if not rows.has(uid):
					var account:=find(c,str(owner),uid)
					if not account.is_empty():
						var data: Dictionary=account["data"].duplicate()
						data["created"]=account["created"]
						var current_quote:=Pricing.quote(data,day)
						if current_quote>0: publish(c,str(owner),uid,mini(int(intent.get("ask",0)),current_quote),day)
	# Contracted people with a legacy missing primary account must not be
	# permanently barred from the ordinary paid registration route.
	var pro_members := LinkConsent.roster_ids(c)
	# Owners who sold their only account reconsider periodically, not immediately.
	for p in c.get("faceit_players",[]):
		if not bool(p.get("faceit_no_account",false)) or str(p["id"]) in excluded: continue
		var owner:=str(p["id"])
		if pro_members.has(owner):
			register_npc(c,p,day,true)
			continue
		if not eligible(c,owner,day): continue
		var r: Dictionary=p.get("faceit_reentry",{})
		if day<int(r.get("next_day",day)) or r.get("decision")=="QUIT": continue
		var roll:=posmod(hash(owner+"/reentry/"+str(day)),100)
		var age:=int(p.get("development",{}).get("age",p.get("age",22)))
		var traits=load("res://scripts/social_dialogue.gd")
		var ambition:=float(traits.traits(owner).get("ambition",50))
		var funds:=Pricing.funds(c,owner)
		var available:=int(funds["available"])
		var style:=str(funds["style"])
		var driven:=ambition>=65 or style=="GRINDER"
		r["next_day"]=day+7+roll%22
		r["decision"]="SAVE" if available<100 else ("TRAIN" if driven else "BREAK")
		if age>=32 and roll<12 and not driven:
			r["decision"]="QUIT"
		elif roll<35 and available>0:
			r["decision"]="BUY_CHEAP"
			var best:=""
			var price:=mini(available,350)+1
			for uid in rows:
				var lot: Dictionary=rows[uid]
				if lot["seller"] in excluded or int(lot["price"])>=price: continue
				if can_purchase(c,owner,str(uid),day):
					best=str(uid)
					price=int(lot["price"])
			if not best.is_empty() and purchase(c,owner,best,day,price): continue
		elif available>=100 and roll<(85 if driven else 65):
			if register_npc(c,p,day): continue
		p["faceit_reentry"]=r
	var completed:=0
	for owner in intentions:
		if completed>=6: break
		if owner in excluded or intentions[owner].get("kind")!="BUY" or bool(intentions[owner].get("fulfilled",false)): continue
		var intent: Dictionary=intentions[owner]
		var best:=""
		var gap:=100000
		for uid in rows:
			var lot: Dictionary=rows[uid]
			if lot["seller"] in excluded or int(lot["price"])>int(intent.get("budget",0)): continue
			if not can_purchase(c,str(owner),str(uid),day): continue
			var a:=find(c,str(lot["seller"]),str(uid))
			var diff:=absi(int(a["data"]["elo"])-int(intent.get("target_elo",650)))
			if diff<=int(intent.get("max_gap",100000)) and diff<gap:
				gap=diff
				best=str(uid)
		if not best.is_empty() and purchase(c,str(owner),best,day):
			completed+=1
			intent["fulfilled"]=true
