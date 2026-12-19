extends SceneTree
## Pinned bc36e227 audit receiver and private match evidence scanner, for
## exact report/repair equivalence, not a calendar runtime or gameplay test.
const Audit = preload("res://scripts/identity_uid_audit.gd")
const BeforeAudit = preload("res://tests/fixtures/persistence_uid_audit_bc36e227.gd")
const Evidence = preload("res://scripts/identity_match_evidence.gd")
const BeforeEvidence = preload("res://tests/fixtures/persistence_match_evidence_bc36e227.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const Guard = preload("res://scripts/identity_save_guard.gd")
const ME: String="faceit_you_main"
const PRIMARY: String="faceit_primary_npc_01"
const ALIAS: String="npc_alt_01_1"
var checks: int=0
var failures: Array[String]=[]

func _initialize() -> void: _run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and failures.size()<24: failures.append(label)

func _new() -> Dictionary:
	return {
		"player_name":"Архив не меняется 🎮",
		"faceit_players":[{"id":"npc_01","history":[{"day":1,"score":1.12345678901234567}]},{"id":"npc_02","faceit_no_account":true},{"id":"npc_03","faceit_account_uid":"explicit_3"}],
		"faceit_accounts":{"account_schema_v5":true,"active":"main","own":{"main":{"name":"A"},"alt_2":{"account_uid":"explicit_2"}},"npc":{ALIAS:{"owner":"npc_01","data":{"elo":1600}}}},
	}

func _member(uid: String, operator: String) -> Dictionary:
	return {"account_uid":uid,"operator_id":operator,"owner_id":operator,"slot":operator,"nick":"Игрок"}

func _stamp(uid: String, other: String="") -> Dictionary:
	var result: Dictionary={"you":_member(uid,"you")}
	if not other.is_empty(): result["foe"]=_member(other,"npc_01")
	return result

func _result(uid: String, other: String="") -> Dictionary:
	return {"score":16,"lobby":{Evidence.KEY:_stamp(uid,other)}}

func _complete(c: Dictionary) -> void:
	c.faceit_accounts.own.main["account_uid"]=ME
	c.faceit_players[0]["faceit_account_uid"]=PRIMARY
	c.faceit_accounts.npc[ALIAS]["account_uid"]=ALIAS

func _with_evidence(c: Dictionary) -> void:
	c["profile_match_archive"]={"identity_by_match":{"9":_stamp("other",ME),"7":_stamp(PRIMARY,ME),"2":_stamp(ME,ALIAS),"1":_stamp(ALIAS)}}
	c["live_faceit"]={"active":[_result(ME,PRIMARY),_result(ME)],"recent":[_result(PRIMARY,ALIAS)],"recovery_rooms":[_result(ME,"known_room")]}
	c["recovery_faceit_results"]=[_result(ME,ALIAS)]
	c["recovery_background_results"]=[_result(ME,PRIMARY),{"recovery_job":_result(ALIAS)},{"recovery_job":_result(PRIMARY)}]
	c["last_match"]=_result(ME)
	c["legacy_last_match"]=_result(ME,ALIAS)
	c.faceit_accounts.own.alt_2["data"]={"last_match":_result(ME)}
	c.faceit_accounts.npc[ALIAS]["faceit_account_payload"]={"legacy_last_match":_result(PRIMARY,ALIAS)}
	c.faceit_players[1]["faceit_account_payload"]={"last_match":_result(PRIMARY)}
	c["npc_generations"]={"retired":{"npc_04":{"faceit_account_uid":PRIMARY,"faceit_account_payload":{"last_match":_result(ME)}}},"retired_aliases":{"retired_slot":{"account_uid":ALIAS,"last_match":_result(PRIMARY)}}}
	c["darknet_market"]={"history":{"a":{"uid":PRIMARY,"account_uid":ME},"b":{"uid":PRIMARY}},"cost_basis":{ALIAS:{}}}
	c["darknet_service"]={"history":[{"uid":ALIAS,"account_uid":ME}],"posted_uids":{PRIMARY:{}}}
	c["faceit_moderation"]={"cases":{"1":{"account_uid":ME}},"log":[{"account_uid":PRIMARY}],"personal_log":[{"account_uid":ME}]}

func _with_damage(c: Dictionary) -> void:
	c["profile_match_archive"]={"identity_by_match":{"3":{4:{"account_uid":ME}},"5":null,"7":_stamp(ALIAS,ALIAS)}}
	c["live_faceit"]={"active":[null,_result(PRIMARY)],"recent":{"wrong":"ledger"},"recovery_rooms":[{"lobby":{Evidence.KEY:{"a":_member(ALIAS,"same"),"b":_member(ME,"same")}}}]}
	c["recovery_faceit_results"]=[_result(ME),[],{"lobby":{Evidence.KEY:[]}}]
	c["recovery_background_results"]=[{"lobby":{},"recovery_job":_result(PRIMARY)},{"recovery_job":null},{"unparsed_recovery":"record remains unchanged"}]
	c["darknet_market"]={"listings":{3:[]},"history":{"d":{"uid":" padded ", "account_uid":17},"n":null}}
	c["darknet_service"]={"active":null,"npc_clients":{"npc_01":"npc_03"},"npc_active":{"npc_01":{"uid":ALIAS,"client":"npc_02"}}}
	c["faceit_moderation"]={"log":[null,{"uid":"", "account_uid":ME}],"personal_log":{"wrong":[]}}

func _compare(c: Dictionary, label: String, freeze_slot: bool=false) -> void:
	var lhs: Dictionary=c.duplicate(true)
	var rhs: Dictionary=c.duplicate(true)
	if freeze_slot:
		lhs.faceit_accounts.own.main.make_read_only()
		rhs.faceit_accounts.own.main.make_read_only()
	var before: PackedByteArray=var_to_bytes(c)
	var expected: Dictionary=BeforeAudit.inspect(lhs)
	var actual: Dictionary=Audit.inspect(rhs)
	_check(var_to_bytes(expected)==var_to_bytes(actual),label+": complete ordered report, exact types")
	var accounts: Variant=c.get("faceit_accounts")
	var expected_backup: bool=accounts is Dictionary and bool(accounts.get("account_schema_v5",false)) and not bool(expected.ready)
	_check(Audit.ready_for_normalization(rhs)==bool(expected.ready),label+": guarded boolean matches the complete original authority")
	_check(Guard.requires_backup(rhs)==expected_backup,label+": production preserves the exact backup condition")
	_check(var_to_bytes(lhs)==before and var_to_bytes(rhs)==before,label+": inspection changes no input")
	var old_scan: Dictionary=BeforeEvidence.scan(lhs)
	_check(var_to_bytes(old_scan)==var_to_bytes(Evidence.scan(rhs)),label+": public evidence keeps all references and ordered diagnostics")
	_check(var_to_bytes(BeforeEvidence.reserved_uids(lhs))==var_to_bytes(Evidence.reserved_uids(rhs)),label+": reservation keeps every surviving UID")
	var replacement: Dictionary={"own":{"extra":{"data":{"legacy_last_match":_result("replacement")}}},"npc":{}}
	_check(var_to_bytes(BeforeEvidence.scan(lhs,replacement))==var_to_bytes(Evidence.scan(rhs,replacement)),label+": explicitly supplied normalized inventory unchanged")
	var expected_writes: Dictionary=BeforeAudit.materialize(lhs)
	var actual_writes: Dictionary=Audit.materialize(rhs)
	_check(var_to_bytes(expected_writes)==var_to_bytes(actual_writes),label+": exact approval and write decisions")
	_check(var_to_bytes(lhs)==var_to_bytes(rhs),label+": complete career after approved or denied repair")
	_check(actual_writes.applied or var_to_bytes(rhs)==before,label+": denied repairs leave even valid rows untouched")
	var prior: PackedByteArray=var_to_bytes(rhs)
	var repeat: Dictionary=Audit.materialize(rhs)
	_check(repeat.written==0 and var_to_bytes(rhs)==prior,label+": repair retry is idempotent")

func _fixed() -> void:
	_compare(_new(),"safe missing UIDs")
	_compare(_new(),"safe but frozen main row",true)
	var c: Dictionary=_new()
	_with_evidence(c)
	_compare(c,"all source types, repeated stamps and missing fallbacks",true)
	var report: Dictionary=Audit.inspect(c)
	var first_sources: Array=report.review[0].sources
	_check(first_sources==["retired","darknet_market/history","darknet_service/posted_uids","faceit_moderation/log","profile_match_archive/identity_by_match","live_faceit/active","live_faceit/recent","recovery_background_results","recovery_background_results/job","faceit_accounts/npc/last_match","faceit_players/last_match","npc_generations/retired_aliases/last_match"],"primary UID's deduplicated historical and prior-ledger source order")
	_complete(c)
	_compare(c,"same historical evidence when every current identity is explicit")
	_check(Audit.inspect(c).review.is_empty(),"known UIDs do not require fallback review, even with archived references")
	c=_new()
	_with_damage(c)
	_compare(c,"malformed stamps, duplicate operators, surviving UIDs in failed worker jobs")
	_complete(c)
	_compare(c,"malformed sources still deny even when no fallback needs references")
	_check(not Audit.inspect(c).ready and "INVALID_MATCH_EVIDENCE:recovery_background_results/job" in Audit.inspect(c).issues,"no missing UID must never shortcut historical validation")
	c=_new()
	c.faceit_accounts.own.alt_2["account_uid"]=ME
	c.faceit_accounts.npc["bad"]={"owner":"never_existed","account_uid":ME}
	c["darknet_service"]={"active":{"kind":"BOOST","client":"npc_01","uid":ME,"slot":"main"},"npc_active":{"npc_01":{"kind":"BOOST","client":"you","uid":ME,"slot":"main"}}}
	_compare(c,"duplicate UID, conflicting ownership and loans")
	_compare({},"empty/unnormalized root")
	_compare({"faceit_players":null,"faceit_accounts":{"active":false,"own":null,"npc":false}},"invalid roster, accounts and active slot")

func _bounded_probe() -> void:
	var c: Dictionary=_new()
	var stamps: Dictionary={}
	for i: int in Evidence.BACKUP_PROBE_STAMPS:
		stamps["before_%d"%i]=_stamp("other_%d"%i)
	stamps["late"]=_stamp(ME)
	c["profile_match_archive"]={"identity_by_match":stamps}
	_check(not Evidence.has_early_archive_ref(c,{ME:true}),"limit cheap probe before a late archive hit")
	_compare(c,"full reader still denies even after a late archived witness")
	_check(Guard.requires_backup(c),"production protects late archival evidence")
	var many: Dictionary={}
	for i: int in Evidence.BACKUP_PROBE_MEMBERS:
		many["usr_%d"%i]=_member("other_%d"%i,"usr_%d"%i)
	many["late"]=_member(ME,"late")
	c.profile_match_archive["identity_by_match"]={"only":many}
	_check(not Evidence.has_early_archive_ref(c,{ME:true}),"limit cheap probe within unusually large stamp")
	_compare(c,"full reader still denies after a late member in one stamp")
	_check(Guard.requires_backup(c),"production protects a late surviving member")
	c.profile_match_archive.identity_by_match["only"]={"partial":{"account_uid":ME}}
	_check(Evidence.has_early_archive_ref(c,{ME:true}),"surviving evidence in damaged stamp still blocks fallback")
	_compare(c,"same exact damage report and no inferred repair")
	_complete(c)
	_compare(c,"when all UIDs are explicit, damaged histories are still fully validated")

func _generated() -> void:
	for seed: int in range(96):
		var c: Dictionary=_new()
		if seed&1: c.faceit_accounts.own.main["account_uid"]=ME
		if seed&2: c.faceit_players[0]["faceit_account_uid"]=PRIMARY
		if seed&4: c.faceit_accounts.npc[ALIAS]["account_uid"]=ALIAS
		if seed&8: _with_evidence(c)
		if seed&16: _with_damage(c)
		if seed&32:
			c.faceit_players.append({"id":"npc_01","faceit_account_uid":ME,"legacy_last_match":_result(ALIAS)})
			c.faceit_accounts.own["bad"]={"account_uid":" padded "}
		if seed&64:
			c.faceit_accounts["active"]="not_a_slot"
			c["npc_generations"]={"retired":{1:null,"npc_02":{"faceit_account_uid":""}},"retired_aliases":[]}
		_compare(c,"deterministic fixture %d"%seed,seed%5==1)

func _optional_save() -> void:
	var args: PackedStringArray=OS.get_cmdline_user_args()
	if args.is_empty(): return
	_check(args.size()==2,"optional disposable save requires path and exact SHA-256")
	if args.size()!=2: return
	var digest: String=FileAccess.get_sha256(args[0])
	_check(not digest.is_empty() and digest==args[1],"disposable checkpoint has expected bytes before reading")
	if digest.is_empty() or digest!=args[1]: return
	var c: Dictionary=Codec.read_dictionary(args[0])
	_check(c.get("faceit_players",[]).size()>1000,"disposable real checkpoint loads substantial history")
	if not c.is_empty():
		_compare(c,"real persisted full roster, archive and historical stamps")
		_probe(c,digest)
	_check(FileAccess.get_sha256(args[0])==digest,"real checkpoint stays byte-identical")

func _sample(c: Dictionary, full: bool) -> Array:
	var started: int=Time.get_ticks_usec()
	var ready: bool=bool(Audit.inspect(c).ready) if full else Audit.ready_for_normalization(c)
	return [ready,Time.get_ticks_usec()-started]

func _probe(c: Dictionary,digest: String) -> void:
	var reports: Array[int]=[]
	var decisions: Array[int]=[]
	for i: int in range(8):
		var lhs: Array
		var rhs: Array
		if i%2==0:
			lhs=_sample(c,true)
			rhs=_sample(c,false)
		else:
			rhs=_sample(c,false)
			lhs=_sample(c,true)
		_check(lhs[0]==rhs[0],"actual read-only normalization decision %d"%i)
		reports.append(lhs[1])
		decisions.append(rhs[1])
	print("UID PROTECTION AB "+JSON.stringify({"save":digest,"full_report_usec":reports,"boolean_decision_usec":decisions,"scope":"read-only identity protection decision; not file I/O, full restore or game-day"}))

func _run() -> void:
	_fixed()
	_bounded_probe()
	_generated()
	_optional_save()
	for problem: String in failures: push_error(problem)
	if failures.is_empty(): print("UID PROJECTION PASS: %d exact diagnostics, conflict, reservation, archive and repair comparisons."%checks)
	quit(int(not failures.is_empty()))
