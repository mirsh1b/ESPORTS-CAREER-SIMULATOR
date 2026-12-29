extends RefCounted

# FACEIT acquaintances are tied to the immutable account, not the operator.
# This is a bounded NPC-only graph; personal LINK bonds and professional
# relationships continue to live in their existing ledgers.
const Links=preload("res://scripts/save_manager/world_links.gd")
const FIELD := Links.CONTACTS
const LIMIT := 48

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func uid(p: Dictionary) -> String:
	var id := str(p.get("id",""))
	if id=="you": return str(p.get("account_uid",""))
	if not id.begins_with("npc_") or p.has("retired_day") or bool(p.get("retired",false)): return ""
	if id.begins_with("npc_alt_"):
		return str(p.get("account_uid",id))
	if bool(p.get("faceit_no_account",false)): return ""
	return str(p.get("faceit_account_uid","faceit_primary_"+id))

static func original(p: Dictionary) -> bool:
	var id := str(p.get("id",""))
	return id.begins_with("npc_") and not id.begins_with("npc_alt_") and uid(p)=="faceit_primary_"+id

static func social(p: Dictionary) -> Dictionary:
	return _dict(_dict(p.get("faceit_account_payload")).get("faceit_social",p.get("faceit_social",{})))

static func _neutral() -> Dictionary:
	return {"trust":40,"tension":0,"games":0,"wins":0,"last_day":0,"cooldown":0,"status":"CONTACT"}

static func _unlink(graph: Dictionary,a: String,b: String) -> void:
	var first := _dict(graph.get(a))
	var second := _dict(graph.get(b))
	first.erase(b)
	second.erase(a)
	if first.is_empty(): graph.erase(a)
	if second.is_empty(): graph.erase(b)

# Only an inactive friendship can lose protection against eviction. Keep the
# exact same trust decay for the read-only capacity check and mutable rows.
static func _inactive_trust(record: Dictionary,days: int) -> int:
	return maxi(0,int(record.get("trust",40))-floori(float(days-90)/30.0)*2)

# Do not mutate the stored record merely because a profile was opened.
static func _aged(record: Dictionary,day: int) -> Dictionary:
	if record.is_empty(): return _neutral()
	var out := record.duplicate()
	var days := day-int(record.get("last_day",day))
	if days>90:
		out["trust"]=_inactive_trust(record,days)
		if int(out["trust"])<38: out["status"]="FORMER"
	return out

static func _room(graph: Dictionary,id: String,peer: String,day: int) -> Dictionary:
	var links := _dict(graph.get(id))
	if links.has(peer) or links.size()<LIMIT: return {"ok":true,"evict":""}
	var oldest := ""
	var last := 2147483647
	for key in links:
		var record := _dict(links[key])
		# A full list may be checked four times per player and map. Do not
		# duplicate all 48 contacts just to discard non-friends.
		if record.get("status")=="FRIEND":
			var days := day-int(record.get("last_day",day))
			if days<=90 or _inactive_trust(record,days)>=38: continue
		var at := int(record.get("last_day",0))
		if at<last or (at==last and (oldest.is_empty() or str(key)<oldest)):
			last=at
			oldest=str(key)
	return {"ok":not oldest.is_empty(),"evict":oldest}

static func _store(graph: Dictionary,a: String,b: String,row: Dictionary,day: int) -> void:
	if a.is_empty() or b.is_empty() or a==b: return
	# Preflight both ends before removing either old acquaintance.
	var first := _room(graph,a,b,day)
	var second := _room(graph,b,a,day)
	if not first["ok"] or not second["ok"]: return
	if not str(first["evict"]).is_empty(): _unlink(graph,a,str(first["evict"]))
	if not str(second["evict"]).is_empty(): _unlink(graph,b,str(second["evict"]))
	if not graph.get(a) is Dictionary: graph[a]={}
	if not graph.get(b) is Dictionary: graph[b]={}
	# _aged() always produces a new record before changing counters.
	# Keep the caller and any unrecognized nested extension independent.
	var saved:=row.duplicate(true)
	if Links.contact(saved): saved.make_read_only()
	graph[a][b]=saved
	graph[b][a]=saved if saved.is_read_only() else row.duplicate(true)

static func ensure(c: Dictionary) -> Dictionary:
	if c.get(FIELD) is Dictionary: return c[FIELD]
	var graph := {}
	# One-time compatibility import: only mutual established historical gaming
	# bonds on original primary accounts. Never read the personal graph again.
	var people := {}
	for raw in c.get("faceit_players",[]):
		if raw is Dictionary and original(raw) and not bool(social(raw).get("friendship_v2",false)):
			people[str(raw["id"])]=raw
	for id in people:
		var person: Dictionary=people[id]
		var bonds := _dict(_dict(person.get("career_life")).get("social_bonds"))
		for peer in bonds:
			if str(id)>=str(peer) or not people.has(peer): continue
			var other: Dictionary=people[peer]
			var first := _dict(bonds[peer])
			var second := _dict(_dict(_dict(other.get("career_life")).get("social_bonds")).get(id))
			var games := mini(int(first.get("games",0)),int(second.get("games",0)))
			if games<3 or first.get("status")!="FRIEND" or second.get("status")!="FRIEND": continue
			_store(graph,uid(person),uid(other),{"trust":60,"tension":0,"games":games,"wins":clampi(int(first.get("wins",0)),0,games),"last_day":maxi(int(first.get("last_day",0)),int(second.get("last_day",0))),"cooldown":0,"status":"FRIEND"},int(c.get("day",1)))
	if not c.is_empty() and not c.is_read_only(): c[FIELD]=graph
	return graph

# A permanent transfer ends the operator's competitive relationships.
# Return the exact old records for archival; never delete personal LINK bonds.
static func archive_sale(c: Dictionary,account_uid: String) -> Dictionary:
	if account_uid.is_empty(): return {}
	var graph := ensure(c)
	var previous := _dict(graph.get(account_uid)).duplicate(true)
	for peer in previous:
		_unlink(graph,account_uid,str(peer))
	return previous

static func row(c: Dictionary,a: Dictionary,b: Dictionary,day: int) -> Dictionary:
	var au := uid(a)
	var bu := uid(b)
	if au.is_empty() or bu.is_empty() or au==bu: return _neutral()
	var record := _dict(_dict(ensure(c).get(au)).get(bu))
	var out := _aged(record,day)
	# Existing explicit account-owned friendship and blocks stay authoritative.
	var sa := social(a)
	var sb := social(b)
	var aid := str(a.get("id",""))
	var bid := str(b.get("id",""))
	if bid in sa.get("blocked",[]) or aid in sb.get("blocked",[]):
		out["status"]="FORMER"
		out["tension"]=100
		return out
	if record.is_empty() and (bid in sa.get("friends",[]) or aid in sb.get("friends",[])):
		out["status"]="FRIEND"
		out["trust"]=60
	return out

static func slots(c: Dictionary,p: Dictionary,by_uid: Dictionary,day: int,only_friends: bool=false) -> Array:
	var result: Array=[]
	var links := _dict(ensure(c).get(uid(p)))
	for peer in links:
		if not by_uid.has(peer): continue
		var target: Dictionary=by_uid[peer]
		if only_friends and row(c,p,target,day).get("status")!="FRIEND": continue
		var id := str(target.get("id",""))
		if not id.is_empty() and not id in result: result.append(id)
	return result

static func _stamp_uid(lobby: Dictionary,id: String) -> String:
	var stamp := _dict(_dict(lobby.get("_identity_at_start")).get(id))
	var operator := str(stamp.get("operator_id",""))
	# Rented and boost accounts are not the operator's personal social graph.
	if not operator.begins_with("npc_") or stamp.get("owner_id")!=operator or stamp.get("slot")!=id: return ""
	return str(stamp.get("account_uid",""))

static func record(c: Dictionary,result: Dictionary,day: int) -> void:
	if bool(result.get("ranked_contacts_recorded_v1",false)) or not result.get("won") is bool: return
	var lobby := _dict(result.get("lobby"))
	if _dict(lobby.get("_identity_at_start")).size()!=10: return
	var ours: Variant=lobby.get("ours")
	var theirs: Variant=lobby.get("theirs")
	if not ours is Array or not theirs is Array or ours.size()!=5 or theirs.size()!=5: return
	var graph := ensure(c)
	var conflicts := {}
	for event in result.get("incidents",[]):
		if not event is Dictionary: continue
		var i := int(event.get("speaker_index",-1))
		var j := int(event.get("target_index",-1))
		if i<0 or j<0 or i>=10 or j>=10 or i==j or (i<5)!=(j<5): continue
		var key := "%d:%d"%[mini(i,j),maxi(i,j)]
		var effects := _dict(event.get("effects"))
		var prior := _dict(conflicts.get(key))
		conflicts[key]={"trust":clampi(int(prior.get("trust",0))+int(effects.get("trust",0)),-30,10),"tension":clampi(int(prior.get("tension",0))+int(effects.get("tension",0)),0,40)}
	var stamps := _dict(lobby.get("_identity_at_start"))
	for side in range(2):
		var team: Array=ours if side==0 else theirs
		var won := bool(result["won"])==(side==0)
		# The start stamps are immutable. Resolve once per slot, but still read
		# and update the live graph in exactly the original pair order.
		var operators: Array=[]
		var team_uids: Array[String]=[]
		for player in team:
			var slot_id := str(_dict(player).get("id",""))
			operators.append(_dict(stamps.get(slot_id)).get("operator_id"))
			team_uids.append(_stamp_uid(lobby,slot_id))
		for i in range(5):
			for j in range(i+1,5):
				if operators[i]==operators[j]: continue
				var a := team_uids[i]
				var b := team_uids[j]
				if a.is_empty() or b.is_empty() or a==b: continue
				var old := _dict(_dict(graph.get(a)).get(b))
				var r := _aged(old,day)
				r["games"]=int(r.get("games",0))+1
				r["wins"]=int(r.get("wins",0))+int(won)
				r["last_day"]=day
				# Results build familiarity slowly; a defeat alone is not hostility.
				var incident := _dict(conflicts.get("%d:%d"%[side*5+i,side*5+j]))
				r["trust"]=clampi(int(r.get("trust",40))+(4 if won else 2)+int(incident.get("trust",0)),0,100)
				r["tension"]=clampi(int(r.get("tension",0))-2+int(incident.get("tension",0)),0,100)
				if r["status"]=="FRIEND" and (int(r["trust"])<=20 or int(r["tension"])>=80):
					r["status"]="FORMER"
					r["cooldown"]=day+14
				elif day>=int(r["cooldown"]) and int(r["games"])>=5 and int(r["trust"])>=60 and int(r["tension"])<=25:
					r["status"]="FRIEND"
					r["cooldown"]=0
				_store(graph,a,b,r,day)
				# Rare invitation to exchange LINK contacts after real ranked games.
				# The inbox validates current consent, account UIDs and both identities.
				if day>0 and not bool(c.get("_world_generation_active",false)) and r["status"]=="FRIEND" and int(r["games"])>=6 and int(r["trust"])>=65 and int(r["tension"])<20 and posmod((a+":"+b+":"+str(day)+"/link-intro").hash(),100)<6 and _dict(graph.get(a)).get(b)==r:
					var first_id := str(_dict(team[i]).get("id",""))
					var second_id := str(_dict(team[j]).get("id",""))
					if not first_id.begins_with("npc_alt_") and not second_id.begins_with("npc_alt_"):
						var inbox=load("res://scripts/link_private_inbox.gd")
						if inbox!=null: inbox.queue_ranked_intro(c,first_id,a,second_id,b,day)
	result["ranked_contacts_recorded_v1"]=true

static func index(c: Dictionary) -> Dictionary:
	var by_uid := {}
	var ambiguous := {}
	var inventory := _dict(c.get("faceit_accounts"))
	var aliases := _dict(inventory.get("npc"))
	var active := str(inventory.get("active",""))
	var account := _dict(_dict(inventory.get("own")).get(active))
	var candidates: Array=c.get("faceit_players",[]).duplicate()
	candidates.append_array(aliases.values())
	if not account.is_empty():
		candidates.append({"id":"you","account_uid":str(account.get("account_uid","faceit_you_"+active)),"faceit_social":c.get("faceit_social",{}),"locked":account.get("locked",false),"darknet_contract":account.get("darknet_contract",false)})
	for raw in candidates:
		if not raw is Dictionary or bool(raw.get("darknet_contract",false)) or bool(raw.get("locked",false)): continue
		var key := uid(raw)
		if key.is_empty() or ambiguous.has(key): continue
		if by_uid.has(key):
			by_uid.erase(key)
			ambiguous[key]=true
		else:
			by_uid[key]=raw
	return by_uid

static func friend_slots(c: Dictionary,id: String) -> Array:
	var live := index(c)
	for p in live.values():
		if p.get("id")==id: return slots(c,p,live,int(c.get("day",1)),true)
	return []
