extends RefCounted

# Private completion evidence, not a replay queue. Missing/pruned history
# never authorizes replay. No receipt is created for generated prehistory.
const Guard = preload("res://scripts/identity_background_settlement.gd")
const Session = preload("res://scripts/identity_match_session.gd")
const Snapshot = preload("res://scripts/news_event_snapshot.gd")
const ColdArchive = preload("res://scripts/cold_match_archive.gd")
const FIELD := "background_settlement_receipts"

static func _digest(value: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(value))).sha256_text()

# Public card settlement adds actual Elo fields and multi; those are not
# combat evidence. All other projected card fields must still match.
static func _card_hash(card: Dictionary, stamp: Dictionary) -> String:
	if card.is_empty() or stamp.size()!=10: return ""
	var projection := Snapshot.match_card(card)
	if projection.is_empty(): return ""
	for row in projection["scoreboard"]:
		for key in ["elo_before","elo_after","elo_delta_actual","elo_at_start","elo_external_delta"]: row.erase(key)
	var order := Snapshot.round_order(card)
	return _digest([projection,order,stamp])

static func prepare(job: Dictionary, result: Dictionary, day: int) -> Dictionary:
	if day<=0: return {}
	var lobby := Guard._dict(job.get("lobby"))
	var stamp := Guard._dict(lobby.get(Session.KEY))
	var result_stamp: Variant=Guard._dict(result.get("lobby")).get(Session.KEY)
	if stamp.size()!=10 or not result_stamp is Dictionary or result_stamp!=stamp: return {}
	if not Guard._integer(job.get("seed")) or not Guard._integer(result.get("seed")) or job["seed"]!=result["seed"]: return {}
	if not job.get("map") is String or job["map"].is_empty() or not result.get("map") is String or result["map"]!=job["map"]: return {}
	var card := Snapshot.match_card(result)
	if card.is_empty(): return {}
	card["round_order"]=Snapshot.round_order(result)
	var teams := [[],[]]
	var uids := {}
	var operators := {}
	var sides := {}
	for row in card["scoreboard"]: sides[row["id"]]=row["team"]
	for side in range(2):
		var members: Variant=lobby.get("ours" if side==0 else "theirs")
		if not members is Array or members.size()!=5: return {}
		for member in members:
			var id := Session._id(Guard._dict(member).get("id"))
			var row := Guard._dict(stamp.get(id))
			var uid := Session._id(row.get("account_uid"))
			var operator := Session._id(row.get("operator_id"))
			if id.is_empty() or id=="you" or uid.is_empty() or operator.is_empty() or uids.has(uid) or operators.has(operator) or sides.get(id,-1)!=side: return {}
			if Session._id(row.get("slot"))!=id or Session._id(row.get("nick")).is_empty() or Session._id(row.get("owner_id")).is_empty(): return {}
			uids[uid]=true
			operators[operator]=true
			teams[side].append(JSON.stringify([uid,operator]))
		teams[side].sort()
	# Presentation changes cannot create a new logical job. Full evidence
	# still differentiates conflicting outcomes for the same logical job.
	var job_id := _digest([day,int(job["seed"]),job["map"],teams])
	var proof := _card_hash(card,stamp)
	if proof.is_empty(): return {}
	return {"job_id":job_id,"result_id":Guard._recovery_key(job,result,day),"day":day,"card_hash":proof}

static func _hex(value: Variant) -> bool:
	return value is String and value.length()==64 and value.is_valid_hex_number(false)

static func _valid(row: Variant) -> bool:
	return row is Dictionary and _hex(row.get("result_id")) and _hex(row.get("card_hash")) and row.get("match_id") is String and not row["match_id"].is_empty() and Guard._integer(row.get("day")) and row["day"]>0

static func _card(archive: Dictionary, prehistory: Variant, id: String) -> Dictionary:
	var card := Guard._dict(Guard._dict(archive.get("maps")).get(id))
	if not card.is_empty(): return card
	card=ColdArchive.card(archive,id)
	if not card.is_empty(): return card
	if not prehistory is Dictionary or not Guard._integer(prehistory.get("version")) or prehistory["version"]!=2 or not prehistory.get("maps") is Array or not id.is_valid_int(): return {}
	var serial := int(id)
	if serial<1 or serial>prehistory["maps"].size() or str(serial)!=id: return {}
	return Guard._dict(prehistory["maps"][serial-1])

static func _linked(c: Dictionary, archive: Dictionary, row: Dictionary) -> bool:
	var id: String=row["match_id"]
	var card := _card(archive,c.get("world_prehistory"),id)
	var stamp := Guard._dict(Guard._dict(archive.get("identity_by_match")).get(id))
	if stamp.is_empty() and not Guard._dict(archive.get("maps")).has(id) and ColdArchive.has_id(archive,id):
		var archived := ColdArchive.record_for(archive,id)
		if archived.get("card",{})==card: stamp=Guard._dict(archived.get("identity"))
	return Guard._integer(card.get("day")) and card["day"]==row["day"] and _card_hash(card,stamp)==row["card_hash"]

static func conflict(c: Dictionary, receipt: Dictionary) -> String:
	if receipt.is_empty(): return ""
	if not _hex(receipt.get("job_id")) or not _hex(receipt.get("result_id")) or not _hex(receipt.get("card_hash")) or not Guard._integer(receipt.get("day")) or receipt["day"]<=0: return "INVALID_RECEIPT_INPUT"
	var archive: Variant=c.get("profile_match_archive",{})
	if not archive is Dictionary: return "INVALID_RECEIPT_LEDGER"
	var rows: Variant=archive.get(FIELD,{})
	if not rows is Dictionary: return "INVALID_RECEIPT_LEDGER"
	var key: String=receipt["job_id"]
	if not rows.has(key): return ""
	var old: Variant=rows[key]
	if not _valid(old) or old["day"]!=receipt["day"] or not _linked(c,archive,old): return "INVALID_SETTLEMENT_RECEIPT"
	return "ALREADY_SETTLED" if old["result_id"]==receipt["result_id"] and old["card_hash"]==receipt["card_hash"] else "SETTLEMENT_CONFLICT"

# Only after all synchronous per-match effects, before yielding.
static func record(c: Dictionary, receipt: Dictionary, match_id: String) -> bool:
	if receipt.is_empty(): return true
	if match_id.is_empty() or not conflict(c,receipt).is_empty(): return false
	var archive := Guard._dict(c.get("profile_match_archive"))
	var row := {"result_id":receipt["result_id"],"match_id":match_id,"day":receipt["day"],"card_hash":receipt["card_hash"]}
	if not _linked(c,archive,row): return false
	if not archive.has(FIELD): archive[FIELD]={}
	archive[FIELD][receipt["job_id"]]=row
	return true

static func _inspect_details(c: Dictionary, entry: Variant) -> Dictionary:
	var info := {"status":"INVALID_RECOVERY","job_id":"","result_id":""}
	if not entry is Dictionary or not entry.get("recovery_job") is Dictionary or not Guard._integer(entry.get("recovery_day")): return info
	if entry.has("recovery_id") and not _hex(entry["recovery_id"]): return info
	var result: Dictionary=entry.duplicate()
	for field in ["recovery_job","recovery_day","recovery_reason","recovery_id"]: result.erase(field)
	var day := int(entry["recovery_day"])
	var receipt := prepare(entry["recovery_job"],result,day)
	var result_id: String=receipt.get("result_id","")
	if result_id.is_empty(): result_id=Guard._recovery_key(entry["recovery_job"],result,day)
	if entry.has("recovery_id") and entry["recovery_id"]!=result_id: return info
	info["result_id"]=result_id
	info["status"]="UNPROVEN"
	if receipt.is_empty(): return info
	info["job_id"]=receipt["job_id"]
	var reason := conflict(c,receipt)
	if not reason.is_empty(): info["status"]=reason
	return info

static func inspect(c: Dictionary, entry: Dictionary) -> String:
	return _inspect_details(c,entry)["status"]

# Private on-demand audit. No mutation, replay, inferred ownership or archive
# scan. Exact duplicate evidence and multiple fingerprints are annotations,
# not proof that any result should be paid. Invalid rows are never merged.
static func audit_recovery(c: Dictionary) -> Dictionary:
	var source: Variant=c.get(Guard.RECOVERY,[])
	var report := {"ledger_valid":source is Array,"rows":[],"counts":{},"duplicate_rows":0,"multiple_evidence_jobs":0}
	if not source is Array: return report
	var seen := {}
	var by_job := {}
	for i in range(source.size()):
		var info := _inspect_details(c,source[i])
		var result_id: String=info["result_id"]
		var job_id: String=info["job_id"]
		var status: String=info["status"]
		info["index"]=i
		info["duplicate_of"]=-1
		info["multiple_evidence"]=false
		if not result_id.is_empty():
			if seen.has(result_id):
				info["duplicate_of"]=seen[result_id]
				report["duplicate_rows"]+=1
			else: seen[result_id]=i
			if not job_id.is_empty():
				if not by_job.has(job_id): by_job[job_id]={}
				by_job[job_id][result_id]=true
		report["counts"][status]=int(report["counts"].get(status,0))+1
		report["rows"].append(info)
	for job_id in by_job:
		if by_job[job_id].size()>1: report["multiple_evidence_jobs"]+=1
	for info in report["rows"]:
		if by_job.get(info["job_id"],{}).size()>1: info["multiple_evidence"]=true
	return report

static func prune(archive: Dictionary, prehistory: Variant) -> void:
	var rows: Variant=archive.get(FIELD)
	if not rows is Dictionary: return
	# A retained match can never trigger deletion. Avoid revalidating two
	# digests for every historical receipt on each archive sweep. Only
	# orphan candidates go through the full validity and prehistory checks.
	var cold := Guard._dict(ColdArchive._state(archive).get("index"))
	var hot := Guard._dict(archive.get("maps"))
	var stale := []
	for key in rows:
		var row: Variant=rows[key]
		if not row is Dictionary or not row.get("match_id") is String: continue
		var id: String = row["match_id"]
		if cold.has(id): continue
		var card: Variant = hot.get(id)
		if card is Dictionary and not card.is_empty(): continue
		if _valid(row) and _card(archive,prehistory,id).is_empty(): stale.append(key)
	for key in stale: rows.erase(key)
