extends RefCounted

# Offline migration gate. No gameplay consumer and no second ownership ledger.
const Identity = preload("res://scripts/identity_foundation.gd")
const MatchEvidence = preload("res://scripts/identity_match_evidence.gd")

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _uid(value: Variant) -> String:
	return value if value is String and not value.is_empty() and value==value.strip_edges() else ""

static func _entry(entries: Array, raw: Variant, field: String, fallback: String, path: String) -> void:
	var row := _dict(raw)
	var missing := raw is Dictionary and not row.has(field)
	entries.append({"row":row,"field":field,"path":path,"missing":missing,"uid":_uid(fallback if missing else row.get(field))})

static func _entries(c: Dictionary) -> Array:
	var entries: Array=[]
	var players: Variant=c.get("faceit_players",[])
	if players is Array:
		for i in range(players.size()):
			var p := _dict(players[i])
			if bool(p.get("faceit_no_account",false)) or p.has("retired_day"): continue
			var id := _uid(p.get("id"))
			_entry(entries,players[i],"faceit_account_uid","faceit_primary_"+id if not id.is_empty() else "","faceit_players/%d"%i)
	var accounts := _dict(c.get("faceit_accounts"))
	for key in ["own","npc"]:
		var rows := _dict(accounts.get(key))
		for slot in rows:
			var fallback := _uid(slot)
			if key=="own" and not fallback.is_empty(): fallback="faceit_you_"+fallback
			_entry(entries,rows[slot],"account_uid",fallback,"faceit_accounts/%s/%s"%[key,str(slot)])
	return entries

static func _reference(refs: Dictionary, value: Variant, source: String,wanted: Dictionary) -> void:
	var uid := _uid(value)
	if uid.is_empty() or not wanted.has(uid): return
	if not refs.has(uid): refs[uid]=[]
	if not source in refs[uid]: refs[uid].append(source)

static func _history(refs: Dictionary, value: Variant, source: String,wanted: Dictionary) -> void:
	var rows: Array=value.values() if value is Dictionary else (value if value is Array else [])
	for raw in rows:
		var row := _dict(raw)
		_reference(refs,row.get("uid"),source,wanted)
		_reference(refs,row.get("account_uid"),source,wanted)

static func _references(c: Dictionary,wanted: Dictionary) -> Dictionary:
	var refs := {}
	if wanted.is_empty(): return refs
	var generations := _dict(c.get("npc_generations"))
	var retired := _dict(generations.get("retired"))
	for id in retired:
		var p := _dict(retired[id])
		if retired[id] is Dictionary and not bool(p.get("faceit_no_account",false)):
			_reference(refs,p.get("faceit_account_uid","faceit_primary_"+str(id)),"retired",wanted)
	var aliases := _dict(generations.get("retired_aliases"))
	for slot in aliases:
		if aliases[slot] is Dictionary: _reference(refs,aliases[slot].get("account_uid",slot),"retired_aliases",wanted)
	var trade := _dict(c.get("darknet_market"))
	for key in ["listings","cost_basis"]:
		for uid in _dict(trade.get(key)): _reference(refs,uid,"darknet_market/"+key,wanted)
	_history(refs,trade.get("history"),"darknet_market/history",wanted)
	var service := _dict(c.get("darknet_service"))
	_history(refs,[service.get("active")],"darknet_service/active",wanted)
	for key in ["npc_active","history","npc_history","posted"]:
		_history(refs,service.get(key),"darknet_service/"+key,wanted)
	for uid in _dict(service.get("posted_uids")): _reference(refs,uid,"darknet_service/posted_uids",wanted)
	var moderation := _dict(c.get("faceit_moderation"))
	for key in ["cases","log","personal_log"]:
		_history(refs,moderation.get(key),"faceit_moderation/"+key,wanted)
	return refs

# Missing optional ledgers are normal; malformed present ledgers are not
# evidence that their references are absent. Do not repair through corruption.
static func _check_rows(value: Variant, source: String, issues: Array, require_uid: bool=false) -> void:
	var rows: Array=value.values() if value is Dictionary else (value if value is Array else [])
	for raw in rows:
		if not raw is Dictionary:
			issues.append("INVALID_LEDGER_ROW:"+source)
			continue
		if require_uid and _uid(raw.get("uid")).is_empty():
			issues.append("INVALID_LEDGER_UID:"+source)
		for key in ["uid","account_uid"]:
			if raw.has(key) and _uid(raw[key]).is_empty(): issues.append("INVALID_LEDGER_UID:"+source)

static func _shape_issues(c: Dictionary) -> Array:
	var issues: Array=[]
	if not c.get("faceit_players") is Array: issues.append("ROSTER_REQUIRED")
	var accounts := _dict(c.get("faceit_accounts"))
	var own := _dict(accounts.get("own"))
	var active: Variant=accounts.get("active","")
	if not active is String or (own.is_empty() and active!="") or (not own.is_empty() and not own.has(active)):
		issues.append("INVALID_ACTIVE_SLOT")
	for key in ["npc_generations","darknet_market","darknet_service"]:
		if c.has(key) and not c[key] is Dictionary: issues.append("INVALID_LEDGER:"+key)
	for key in ["retired","retired_aliases"]:
		var generations := _dict(c.get("npc_generations"))
		if generations.has(key) and not generations[key] is Dictionary: issues.append("INVALID_ARCHIVE:"+key)
	var trade := _dict(c.get("darknet_market"))
	for key in ["listings","cost_basis","history"]:
		if trade.has(key) and not trade[key] is Dictionary: issues.append("INVALID_TRADE_LEDGER:"+key)
	var service := _dict(c.get("darknet_service"))
	for key in ["active","npc_active","posted","posted_uids"]:
		if service.has(key) and not service[key] is Dictionary: issues.append("INVALID_SERVICE_LEDGER:"+key)
	for key in ["history","npc_history"]:
		if service.has(key) and not service[key] is Array: issues.append("INVALID_SERVICE_HISTORY:"+key)
	# Inspect row contents as well as container types. A damaged history row
	# may hide exactly the evidence needed to reject a legacy fallback.
	var generations := _dict(c.get("npc_generations"))
	for key in ["retired","retired_aliases"]:
		_check_rows(generations.get(key),"npc_generations/"+key,issues)
	for raw in _dict(generations.get("retired")).values():
		if raw is Dictionary and raw.has("faceit_account_uid") and _uid(raw["faceit_account_uid"]).is_empty():
			issues.append("INVALID_ARCHIVE_UID:retired")
	for key in ["listings","cost_basis","history"]:
		_check_rows(trade.get(key),"darknet_market/"+key,issues,key=="history")
	for key in ["listings","cost_basis"]:
		for uid in _dict(trade.get(key)):
			if _uid(uid).is_empty(): issues.append("INVALID_LEDGER_KEY:darknet_market/"+key)
	var human := _dict(service.get("active"))
	if not human.is_empty(): _check_rows([human],"darknet_service/active",issues,true)
	for key in ["npc_active","posted","history","npc_history"]:
		_check_rows(service.get(key),"darknet_service/"+key,issues,true)
	for uid in _dict(service.get("posted_uids")):
		if _uid(uid).is_empty(): issues.append("INVALID_LEDGER_KEY:darknet_service/posted_uids")
	# Reverse index is present on actual normalized service state. Validate it
	# when present, without synthesizing absent legacy relationships.
	if service.has("npc_clients"):
		if not service["npc_clients"] is Dictionary:
			issues.append("INVALID_SERVICE_LEDGER:npc_clients")
		else:
			var clients: Dictionary=service["npc_clients"]
			var workers := _dict(service.get("npc_active"))
			for client in clients:
				var executor: Variant=clients[client]
				if _dict(workers.get(executor)).get("client")!=client: issues.append("INVALID_LOAN_CLIENT_INDEX")
			for executor in workers:
				var client: Variant=_dict(workers[executor]).get("client")
				if clients.get(client)!=executor: issues.append("INVALID_LOAN_CLIENT_INDEX")
	var moderation := _dict(c.get("faceit_moderation"))
	if c.has("faceit_moderation") and not c["faceit_moderation"] is Dictionary: issues.append("INVALID_LEDGER:faceit_moderation")
	for key in ["cases","log","personal_log"]:
		if moderation.has(key) and not (moderation[key] is Dictionary if key=="cases" else moderation[key] is Array):
			issues.append("INVALID_MODERATION_LEDGER:"+key)
		_check_rows(moderation.get(key),"faceit_moderation/"+key,issues)
	return issues

static func _fallback_candidates(entries: Array) -> Dictionary:
	var wanted := {}
	for entry in entries:
		var candidate: String=entry["uid"]
		if entry["missing"] and not candidate.is_empty(): wanted[candidate]=true
	return wanted

# A missing field and an explicitly damaged field are different. Only the
# established legacy fallback is ever proposed, and only for missing fields.
static func _report(c: Dictionary, entries: Array,wanted: Dictionary) -> Dictionary:
	# The save guard needs ownership issues/conflicts, not a second roster of
	# generated LINK/DARKNET person descriptors. Both views use the same rules.
	var snapshot := Identity.ownership_snapshot(c)
	# Only missing UID rows can receive a review source. Keep all evidence
	# validation but merge those sources once instead of rebuilding each list.
	var refs := _references(c,wanted)
	var historical_issues := MatchEvidence.audit_issues(c,wanted,refs)
	var locations := {}
	var report := {"missing":[],"invalid":[],"duplicates":{},"review":[],"issues":snapshot["issues"]+_shape_issues(c)+historical_issues,"conflicts":snapshot["conflicts"],"ready":false}
	for entry in entries:
		var uid: String=entry["uid"]
		var path: String=entry["path"]
		if uid.is_empty():
			report["invalid"].append(path)
			continue
		if not locations.has(uid): locations[uid]=[]
		locations[uid].append(path)
		if entry["missing"]:
			report["missing"].append({"path":path,"field":entry["field"],"uid":uid})
			if refs.has(uid): report["review"].append({"path":path,"uid":uid,"sources":refs[uid]})
			if entry["row"].is_read_only(): report["review"].append({"path":path,"uid":uid,"sources":["READ_ONLY"]})
	for uid in locations:
		if locations[uid].size()>1: report["duplicates"][uid]=locations[uid]
	report["ready"]=report["invalid"].is_empty() and report["duplicates"].is_empty() and report["review"].is_empty() and report["issues"].is_empty() and report["conflicts"].is_empty()
	return report

static func inspect(c: Dictionary) -> Dictionary:
	var entries:=_entries(c)
	return _report(c,entries,_fallback_candidates(entries))

# Only the old-checkpoint protection gate uses the boolean shortcut. The
# full diagnostic and opt-in repair still inspect/order every source.
static func ready_for_normalization(c: Dictionary) -> bool:
	var entries:=_entries(c)
	var wanted:=_fallback_candidates(entries)
	if MatchEvidence.has_early_archive_ref(c,wanted): return false
	return bool(_report(c,entries,wanted)["ready"])

# Opt-in only. Recompute the entire gate immediately; never apply stale plans.
# If any candidate is ambiguous, write nothing, including otherwise safe rows.
static func materialize(c: Dictionary) -> Dictionary:
	var entries := _entries(c)
	var report := _report(c,entries,_fallback_candidates(entries))
	var written := 0
	if report["ready"]:
		for entry in entries:
			if entry["missing"]:
				entry["row"][entry["field"]]=entry["uid"]
				written+=1
	return {"applied":report["ready"],"written":written,"report":report}
