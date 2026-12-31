extends RefCounted
const EvidenceRules=preload("res://scripts/ranked_match_rules.gd")
const Cold=preload("res://scripts/cold_match_archive.gd")

# Resolve only claims implicated by a verdict. A missing historical card
# is not proof of a rollback and must not erase a legitimate old claim.
static func _rolled_back(c: Dictionary,claim: Dictionary) -> bool:
	var key:=str(claim.get("match_id",""))
	if key.is_empty(): return false
	var archive: Dictionary=c.get("profile_match_archive",{})
	var card: Variant=archive.get("maps",{}).get(key)
	if not card is Dictionary and Cold.has_id(archive,key): card=Cold.card(archive,key)
	return EvidenceRules.invalid_legacy(card)

# Verified ranked-loss claims belong to the played account, not its holder.
# No world scan on match settlement; the inventory is resolved on verdict.
static func record_uid(record: Dictionary, slot: String) -> String:
	if record.is_empty() or slot.is_empty() or bool(record.get("faceit_no_account",false)): return ""
	if slot.begins_with("npc_alt_"):
		return str(record.get("account_uid",slot))
	return str(record.get("faceit_account_uid","faceit_primary_"+slot))

static func slot_uid(c: Dictionary, reporter: String) -> String:
	var accounts: Dictionary=c.get("faceit_accounts",{})
	if reporter.begins_with("you:"):
		var slot := reporter.trim_prefix("you:")
		var record: Dictionary=accounts.get("own",{}).get(slot,{})
		return "" if record.is_empty() else str(record.get("account_uid","faceit_you_"+slot))
	if reporter.begins_with("npc_alt_"):
		return record_uid(accounts.get("npc",{}).get(reporter,{}),reporter)
	for p in c.get("faceit_players",[]):
		if str(p.get("id",""))==reporter: return record_uid(p,reporter)
	return ""

static func _add_account(out: Dictionary, conflicts: Dictionary, uid: String, data: Dictionary, slot: String, human: bool, retired: bool) -> void:
	if uid.is_empty() or not data.has("elo") or conflicts.has(uid): return
	if out.has(uid):
		out.erase(uid)
		conflicts[uid]=true
		return
	out[uid]={"data":data,"slot":slot,"human":human,"retired":retired}

static func accounts_by_uid(c: Dictionary) -> Dictionary:
	var out := {}
	var conflicts := {}
	var accounts: Dictionary=c.get("faceit_accounts",{})
	for slot in accounts.get("own",{}):
		var record: Dictionary=accounts["own"][slot]
		var data: Dictionary=c if slot==accounts.get("active","") else record.get("data",{})
		_add_account(out,conflicts,str(record.get("account_uid","faceit_you_"+str(slot))),data,str(slot),true,false)
	for p in c.get("faceit_players",[]):
		var id := str(p.get("id",""))
		_add_account(out,conflicts,record_uid(p,id),p,id,false,false)
	for id in accounts.get("npc",{}):
		var p: Dictionary=accounts["npc"][id]
		_add_account(out,conflicts,record_uid(p,str(id)),p,str(id),false,false)
	var generations: Dictionary=c.get("npc_generations",{})
	for kind in ["retired","retired_aliases"]:
		for id in generations.get(kind,{}):
			var p: Dictionary=generations[kind][id]
			_add_account(out,conflicts,record_uid(p,str(id)),p,str(id),false,true)
	return out

static func _bucket(loss: Dictionary) -> String:
	var uid := str(loss.get("uid",""))
	return "legacy:"+str(loss.get("account","")) if uid.is_empty() else "uid:"+uid

static func rebuild(s: Dictionary) -> Dictionary:
	var index := {}
	for key in s.get("loss_ledger",{}):
		var loss: Dictionary=s["loss_ledger"][key]
		var bucket := _bucket(loss)
		if not index.has(bucket): index[bucket]=[]
		index[bucket].append(key)
	s["loss_by_uid"]=index
	return index

static func _index(s: Dictionary) -> Dictionary:
	return s["loss_by_uid"] if s.get("loss_by_uid") is Dictionary else rebuild(s)

static func store(s: Dictionary, loss: Dictionary) -> bool:
	var uid := str(loss.get("uid",""))
	var serial := str(loss.get("match_id",""))
	if uid.is_empty() or int(loss.get("lost",0))<=0: return false
	var key := str(loss["account"])+":"+str(loss["match"]) if serial.is_empty() else "uid:"+uid+":"+serial
	var ledger: Dictionary=s["loss_ledger"]
	if ledger.has(key): return false
	# The old player ledger may already contain this exact account/match.
	var legacy := str(loss["account"])+":"+str(loss["match"])
	if bool(loss.get("human",false)) and ledger.has(legacy): return false
	var index := _index(s)
	ledger[key]=loss
	var bucket := _bucket(loss)
	if not index.has(bucket): index[bucket]=[]
	index[bucket].append(key)
	return true

static func eligible(c: Dictionary,s: Dictionary,reporter: String,target: String,reason: String,day: int,window: int) -> Array:
	var side := "opponents" if reason in ["SMURFING","CHEATING"] else ("teammates" if reason in ["ACCOUNT BUYING","GRIEFING"] else "")
	var uid := slot_uid(c,reporter)
	if uid.is_empty() or side.is_empty(): return []
	var index := _index(s)
	var keys: Array=index.get("uid:"+uid,[]).duplicate()
	# Only the original default account can safely inherit a legacy slot claim.
	if reporter.begins_with("you:") and uid=="faceit_you_"+reporter.trim_prefix("you:"):
		keys.append_array(index.get("legacy:"+reporter.trim_prefix("you:"),[]))
	var out := []
	for key in keys:
		var loss: Dictionary=s["loss_ledger"].get(key,{})
		var age := day-int(loss.get("day",0))
		if age>=0 and age<=window and not bool(loss.get("refunded",false)) and target in loss.get(side,[]): out.append(key)
	return out

static func _legacy_uid(c: Dictionary,loss: Dictionary) -> String:
	var slot := str(loss.get("account",""))
	var uid := slot_uid(c,"you:"+slot)
	return uid if uid=="faceit_you_"+slot else ""

static func _mark_history(data: Dictionary,loss: Dictionary,points: int,revoked: bool=false) -> void:
	var serial := str(loss.get("match_id",""))
	var field := "elo_revoked" if revoked else "elo_refunded"
	for kind in ["history","faceit_history","match_archive"]:
		var rows: Variant=data.get(kind)
		if not rows is Array: continue
		for i in rows.size():
			var row: Variant=rows[i]
			if not row is Dictionary: continue
			if (revoked or not serial.is_empty()) and str(row.get("profile_match_id",""))!=serial: continue
			if not revoked and serial.is_empty() and (kind!="match_archive" or int(row.get("number",-1))!=int(loss["match"])): continue
			if row.is_read_only():
				var updated: Dictionary=row.duplicate()
				updated[field]=points
				updated.make_read_only()
				rows[i]=updated
			else:
				row[field]=points
			# A refund marks the first match per journal. A revocation has
			# always marked every row carrying that match ID.
			if not revoked: break

static func settle(c: Dictionary,s: Dictionary,item: Dictionary) -> Array:
	var ledger: Dictionary=s["loss_ledger"]
	var claims := {}
	var target := str(item["target"])
	var reason := str(item["reason"])
	if reason=="CHEATING":
		for key in ledger:
			if ledger[key].get("cheating_opponents",[]).any(func(id): return str(id) in item.get("cheating_accounts",[target])): claims[key]=""
	else:
		var side := "opponents" if reason=="SMURFING" else ("teammates" if reason in ["ACCOUNT BUYING","GRIEFING"] else "")
		if side.is_empty(): return []
		for report in item.get("reports",[]):
			var reporter := str(report.get("reporter",""))
			var uid := str(report.get("account_uid",""))
			for key in report.get("loss_keys",[]):
				var loss: Dictionary=ledger.get(key,{})
				if not target in loss.get(side,[]): continue
				if not uid.is_empty() and uid==str(loss.get("uid","")): claims[key]=uid
				elif str(loss.get("uid",""))=="" and reporter=="you:"+str(loss.get("account","")): claims[key]=""
	if claims.is_empty(): return []
	var accounts := accounts_by_uid(c)
	var credits := []
	for key in claims:
		var loss: Dictionary=ledger[key]
		if bool(loss.get("refunded",false)) or _rolled_back(c,loss): continue
		var points := maxi(0,int(loss.get("lost",0)))
		if points==0: continue
		var uid := str(loss.get("uid",""))
		if uid.is_empty(): uid=_legacy_uid(c,loss)
		var holder: Dictionary=accounts.get(uid,{})
		if holder.is_empty():
			# Retain a confirmed but ambiguous claim; never credit another account.
			loss["pending_case"]=int(item["number"])
			continue
		var data: Dictionary=holder["data"]
		data["elo"]=int(data["elo"])+points
		data["peak_elo"]=maxi(int(data.get("peak_elo",0)),int(data["elo"]))
		if data.get("career_life") is Dictionary:
			data["career_life"]["peak_elo"]=maxi(int(data["career_life"].get("peak_elo",0)),int(data["elo"]))
		_mark_history(data,loss,points)
		if data.get("faceit_account_payload") is Dictionary:
			var payload: Dictionary=data["faceit_account_payload"]
			payload["elo"]=data["elo"]
			payload["peak_elo"]=data["peak_elo"]
			_mark_history(payload,loss,points)
		var card: Dictionary=c.get("profile_match_archive",{}).get("maps",{}).get(str(loss.get("match_id","")),{})
		for row in card.get("scoreboard",[]):
			if str(row.get("id",""))==str(loss.get("participant","")): row["elo_refunded"]=points
		if bool(holder["retired"]):
			var generations: Dictionary=c["npc_generations"]
			generations["elo_removed"]=int(generations.get("elo_removed",0))+points
		loss["refunded"]=true
		loss["case"]=int(item["number"])
		loss.erase("pending_case")
		credits.append({"uid":uid,"slot":holder["slot"],"human":holder["human"],"points":points})
	return credits

static func prune(s: Dictionary,day: int) -> void:
	var ledger: Dictionary=s["loss_ledger"]
	for key in ledger.keys():
		var loss: Dictionary=ledger[key]
		if loss.has("pending_case"): continue
		if day-int(loss.get("day",day))>(90 if not loss.get("cheating_opponents",[]).is_empty() else 21): ledger.erase(key)
	var gains: Dictionary=s.get("gain_ledger",{})
	for key in gains.keys():
		if day-int(gains[key].get("day",day))>90: gains.erase(key)
	rebuild(s)

# Record only positive actual Elo from matches with direct teammate evidence.
static func store_gain(s: Dictionary, gain: Dictionary) -> void:
	var uid := str(gain.get("uid",""))
	var serial := str(gain.get("match_id",""))
	if uid.is_empty() or serial.is_empty() or int(gain.get("gained",0))<=0 or gain.get("cheaters",[]).is_empty(): return
	if not s.get("gain_ledger") is Dictionary: s["gain_ledger"]={}
	var key := uid+":"+serial
	if not s["gain_ledger"].has(key): s["gain_ledger"][key]=gain

static func settle_gains(c: Dictionary,s: Dictionary,item: Dictionary) -> Array:
	var ledger: Dictionary=s.get("gain_ledger",{})
	var target := str(item["target"])
	var charges := []
	var holders := {}
	for key in ledger:
		var gain: Dictionary=ledger[key]
		if bool(gain.get("settled",false)) or not gain.get("cheaters",[]).any(func(id): return str(id) in item.get("cheating_accounts",[target])): continue
		if _rolled_back(c,gain): continue
		if holders.is_empty(): holders=accounts_by_uid(c)
		var uid := str(gain["uid"])
		var holder: Dictionary=holders.get(uid,{})
		if holder.is_empty(): continue
		var data: Dictionary=holder["data"]
		var points := mini(int(gain["gained"]),maxi(0,int(data["elo"])-400))
		data["elo"]=int(data["elo"])-points
		gain["settled"]=true
		gain["case"]=int(item["number"])
		gain["removed"]=points
		_mark_history(data,gain,points,true)
		if data.get("faceit_account_payload") is Dictionary:
			var payload: Dictionary=data["faceit_account_payload"]
			payload["elo"]=data["elo"]
			_mark_history(payload,gain,points,true)
		var card: Dictionary=c.get("profile_match_archive",{}).get("maps",{}).get(str(gain["match_id"]),{})
		for row in card.get("scoreboard",[]):
			if str(row.get("id",""))==str(gain["participant"]): row["elo_revoked"]=points
		if bool(holder["retired"]):
			var generations: Dictionary=c["npc_generations"]
			generations["elo_removed"]=int(generations.get("elo_removed",0))-points
		charges.append({"uid":uid,"slot":holder["slot"],"human":holder["human"],"points":points})
	return charges
