extends RefCounted

# Read-only inventory of historical UID evidence, never ownership proof.
# Only explicit private match stamps count. Never derive UIDs from old names,
# public scoreboard IDs or compacted prehistory without a stamp.
const KEY := "_identity_at_start"
const BACKUP_PROBE_STAMPS := 8
const BACKUP_PROBE_MEMBERS := 16

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _id(value: Variant) -> String:
	return value if value is String and not value.is_empty() and value==value.strip_edges() else ""

static func _issue(out: Dictionary, source: String) -> void:
	# Bound diagnostic cardinality by source, not historical match count.
	if not out["reserve_only"]: out["issues"]["INVALID_MATCH_EVIDENCE:"+source]=true

static func _stamp(value: Variant, source: String, out: Dictionary) -> void:
	if not value is Dictionary:
		_issue(out,source)
		return
	if out["reserve_only"]:
		var reserved: Dictionary=out["refs"]
		for member in value:
			var uid := _id(_dict(value[member]).get("account_uid"))
			if not uid.is_empty(): reserved[uid]=true
		return
	var seen := {}
	var controllers := {}
	var wanted: Variant=out.get("audit_candidates")
	var merging: bool=wanted is Dictionary
	var refs: Dictionary=out["refs"]
	for member in value:
		var row := _dict(value[member])
		var uid := _id(row.get("account_uid"))
		var controller := _id(row.get("operator_id"))
		# Even partially damaged evidence must reserve its surviving UID.
		if not uid.is_empty():
			if merging:
				if wanted.has(uid):
					if not refs.has(uid): refs[uid]=[source]
					elif not source in refs[uid]: refs[uid].append(source)
			else:
				if not refs.has(uid): refs[uid]={}
				refs[uid][source]=true
		if _id(member).is_empty() or uid.is_empty() or controller.is_empty() or _id(row.get("slot")).is_empty() or _id(row.get("nick")).is_empty() or not row.get("owner_id") is String or seen.has(uid) or controllers.has(controller):
			_issue(out,source)
		seen[uid]=true
		controllers[controller]=true

static func _result(value: Variant, source: String, out: Dictionary) -> void:
	# Unstamped legacy results are legitimate and not identity evidence.
	var lobby := _dict(_dict(value).get("lobby"))
	if lobby.has(KEY): _stamp(lobby[KEY],source,out)

static func _results(value: Variant, source: String, out: Dictionary) -> void:
	if not value is Array:
		_issue(out,source)
		return
	for row in value:
		if not row is Dictionary:
			_issue(out,source)
			continue
		_result(row,source,out)
		if source=="recovery_background_results":
			# A corrupt worker result may have lost its stamp; the original
			# queued job is independent surviving evidence.
			if row.has("recovery_job"):
				if row["recovery_job"] is Dictionary: _result(row["recovery_job"],source+"/job",out)
				else: _issue(out,source+"/job")
			if row.has("unparsed_recovery"): _issue(out,source)

static func _last_matches(value: Variant, source: String, out: Dictionary) -> void:
	var row := _dict(value)
	for key in ["last_match","legacy_last_match"]:
		_result(row.get(key),source,out)

static func _account_payloads(value: Variant, source: String, out: Dictionary) -> void:
	var rows: Array=value.values() if value is Dictionary else (value if value is Array else [])
	for raw in rows:
		var row := _dict(raw)
		_last_matches(row,source,out)
		_last_matches(row.get("faceit_account_payload"),source,out)
		_last_matches(row.get("data"),source,out)

static func scan(c: Dictionary, accounts: Dictionary = {}) -> Dictionary:
	return _scan(c,accounts,false)

# Allocation needs only the complete set of explicitly reserved UIDs. Keep
# the same traversal, including damaged rows and original recovery jobs, but
# avoid per-match validation dictionaries and per-UID source dictionaries.
static func reserved_uids(c: Dictionary, accounts: Dictionary = {}) -> Dictionary:
	return _scan(c,accounts,true)["refs"]

# A surviving UID in a private archived stamp is already conclusive evidence
# against safely materializing that fallback. This probe can only say "keep
# the backup"; no hit always goes through the full audit, including damage.
static func has_early_archive_ref(c: Dictionary, wanted: Dictionary) -> bool:
	if wanted.is_empty(): return false
	var rows: Variant=_dict(c.get("profile_match_archive")).get("identity_by_match")
	if not rows is Dictionary: return false
	var examined:=0
	for match_id in rows:
		if examined>=BACKUP_PROBE_STAMPS: break
		examined+=1
		var stamp: Variant=rows[match_id]
		if not stamp is Dictionary: continue
		var members:=0
		for member in stamp:
			if members>=BACKUP_PROBE_MEMBERS: break
			members+=1
			var uid:=_id(_dict(stamp[member]).get("account_uid"))
			if not uid.is_empty() and wanted.has(uid): return true
	return false

# The save/audit reader needs all issues, but only the sources of specific
# fallback candidates. Append those directly in first-observed source order.
# Damaged rows still reserve every surviving relevant UID and report issues.
static func audit_issues(c: Dictionary, wanted: Dictionary, existing: Dictionary) -> Array:
	return _scan(c,{},false,wanted,existing)["issues"]

static func _scan(c: Dictionary, accounts: Dictionary, reserve_only: bool, wanted: Variant=null, existing: Dictionary={}) -> Dictionary:
	var out := {"refs":{},"issues":{},"reserve_only":reserve_only}
	if wanted is Dictionary:
		out["refs"]=existing
		out["audit_candidates"]=wanted
	var archive := _dict(c.get("profile_match_archive"))
	if archive.has("identity_by_match"):
		var evidence: Variant=archive["identity_by_match"]
		if evidence is Dictionary:
			for match_id in evidence:
				_stamp(evidence[match_id],"profile_match_archive/identity_by_match",out)
		else: _issue(out,"profile_match_archive/identity_by_match")
	var live := _dict(c.get("live_faceit"))
	for key in ["active","recent","recovery_rooms"]:
		if live.has(key): _results(live[key],"live_faceit/"+key,out)
	for key in ["recovery_faceit_results","recovery_background_results"]:
		if c.has(key): _results(c[key],key,out)
	_last_matches(c,"active_account/last_match",out)
	var inventory := accounts if not accounts.is_empty() else _dict(c.get("faceit_accounts"))
	for key in ["own","npc"]:
		_account_payloads(inventory.get(key),"faceit_accounts/"+key+"/last_match",out)
	_account_payloads(c.get("faceit_players"),"faceit_players/last_match",out)
	var generations := _dict(c.get("npc_generations"))
	for key in ["retired","retired_aliases"]:
		_account_payloads(generations.get(key),"npc_generations/"+key+"/last_match",out)
	return {"refs":out["refs"],"issues":out["issues"].keys()}
