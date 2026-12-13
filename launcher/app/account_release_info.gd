extends Node
const U = preload("res://updater.gd")
const NativeHTTP = preload("res://native_http.gd")
const LIVE_SECONDS := 5.0
const MIN_REFRESH_MS := 4000
const GRANT_API := "https://api.github.com/repos/mirsh1b/From-FACEIT-to-Legend/contents/launcher/channels/artem666.json"
const GRANT_RAW_ALT := "https://raw.githubusercontent.com/mirsh1b/From-FACEIT-to-Legend/refs/heads/main/launcher/channels/artem666.json"
const GRANT_STATE := "user://approved-grant-revision.json"
# Unauthenticated GitHub API requests have a shared per-IP quota. The regular
# five-second watcher uses raw URLs; API verification is bounded independently.
const API_INTERVAL_MS := 120000
const API_MANUAL_MIN_MS := 20000
const API_FAILURE_MS := 300000
const API_FRESH_MS := 150000
const MAIN_API := "https://api.github.com/repos/mirsh1b/From-FACEIT-to-Legend/releases/latest"
const MAIN_API_INTERVAL_MS := 180000
const MAIN_API_MANUAL_MIN_MS := 20000
signal approved_changed(manifest: Dictionary)
signal approved_checked
signal main_changed(manifest: Dictionary)
signal main_checked
var main_manifest: Dictionary = {}
var main_polling := false
var main_last_poll_ms := -100000
var main_next_poll_ms := 0
var main_failures := 0
var main_api_last_ms := -1000000
var main_api_retry_ms := 0
var main_confirmed_number := 0
var main_confirmed_commit := ""
var main_cache: Dictionary = {}
var manual_refreshing := false
signal manual_refresh_done
var live_enabled := false
var approved_commit := ""
var approved_manifest: Dictionary = {}
var cached_approved: Dictionary = {}
var polling := false
var last_poll_ms := -100000
var next_poll_ms := 0
var failures := 0
var grant_api_last_ms := -1000000
var grant_api_retry_ms := 0
var grant_api_checked_ms := -1000000
var grant_api_pointer: Dictionary = {}
var grant_revision := -1
var grant_revision_commit := ""
var grant_state_loaded := false
var raw_alternate := false

func start_live() -> void:
	if live_enabled: return
	live_enabled=true
	var timer:=Timer.new()
	timer.wait_time=LIVE_SECONDS
	timer.timeout.connect(_poll_live)
	add_child(timer)
	timer.start()
	_poll_live.call_deferred()

func _poll_live() -> void:
	if not live_enabled or not is_inside_tree(): return
	# Both channels have independent in-flight guards and retry deadlines.
	# Do not let a slow response for one delay the other.
	var now:=Time.get_ticks_msec()
	if not main_polling and now>=main_next_poll_ms:
		refresh_main()
	if not polling and now>=next_poll_ms:
		refresh_approved()

func _nonce() -> String:
	return "ftl_live=%d-%d"%[int(Time.get_unix_time_from_system()*1000.0),Time.get_ticks_usec()]

func refresh_both() -> void:
	if manual_refreshing:
		await manual_refresh_done
		return
	manual_refreshing=true
	# Both independent requests start in the same frame. Their change signals
	# update each row as soon as its result arrives, not after the other row.
	refresh_main(true)
	refresh_approved(true)
	while main_polling or polling:
		await get_tree().process_frame
	manual_refreshing=false
	manual_refresh_done.emit()

func main_snapshot() -> Dictionary:
	return main_manifest.duplicate(true)

func refresh_main(force: bool=false) -> Dictionary:
	if main_polling:
		await main_checked
		return main_snapshot()
	var now:=Time.get_ticks_msec()
	if not force and (now-main_last_poll_ms<MIN_REFRESH_MS or now<main_next_poll_ms): return main_snapshot()
	main_polling=true
	main_last_poll_ms=now
	var candidate: Dictionary=await _resolve_main(force)
	if U.valid(candidate):
		var n:=int(candidate.get("stable_number",0))
		var commit:=str(candidate["commit"])
		# Never let a cached latest redirect silently move MAIN backwards.
		# The stable publisher itself guarantees monotonically advancing releases.
		if n<main_confirmed_number or (n>0 and n==main_confirmed_number and not main_confirmed_commit.is_empty() and commit!=main_confirmed_commit):
			candidate={}
		else:
			main_confirmed_number=n
			main_confirmed_commit=commit
			main_cache=candidate.duplicate(true)
	if not U.valid(candidate):
		candidate={}
		main_failures+=1
		main_next_poll_ms=Time.get_ticks_msec()+mini(60000,5000*int(pow(2,mini(main_failures,4))))
	else:
		main_failures=0
		main_next_poll_ms=0
	if main_manifest!=candidate:
		main_manifest=candidate.duplicate(true)
		main_changed.emit(main_snapshot())
	main_polling=false
	main_checked.emit()
	return main_snapshot()

func _resolve_main(force: bool) -> Dictionary:
	var now:=Time.get_ticks_msec()
	var nonce:=_nonce()
	var elapsed:=now-main_api_last_ms
	var api_due:=elapsed>=MAIN_API_INTERVAL_MS or (force and elapsed>=MAIN_API_MANUAL_MIN_MS)
	if api_due and now>=main_api_retry_ms:
		main_api_last_ms=now
		var latest: Dictionary=await _json(MAIN_API+"?"+nonce,262144,"application/vnd.github+json")
		var tag:=str(latest.get("tag_name",""))
		var sha:=tag.trim_prefix("nr-game-")
		if tag.begins_with("nr-game-") and U.hex(sha,40) and latest.get("draft",true)==false and latest.get("prerelease",true)==false:
			main_api_retry_ms=0
			if U.valid(main_cache) and main_cache.get("commit")==sha:
				return main_cache.duplicate(true)
			var exact: Dictionary=await _json(U.BASE+"download/"+tag+"/manifest.json?"+nonce,1048576)
			if U.valid(exact) and exact.get("commit")==sha: return exact
			# The API has named a newer release; do not silently substitute
			# an older CDN redirect for this exact release.
			return {}
		main_api_retry_ms=Time.get_ticks_msec()+API_FAILURE_MS
	# Cache-bust the mutable redirect, not the game payload. The immutable
	# manifest still undergoes the same validation before use.
	return await _json(U.BASE+"latest/download/manifest.json?"+nonce,1048576)

func snapshot() -> Dictionary:
	return approved_manifest.duplicate(true)

func _publish(manifest: Dictionary) -> void:
	if approved_manifest==manifest: return
	approved_manifest=manifest.duplicate(true)
	approved_changed.emit(snapshot())

func _grant_sequence(pointer: Dictionary) -> int:
	# Legacy files without a revision are accepted only before a versioned grant
	# has been observed. Every future grant, even a downgrade, increments this.
	var value: Variant=pointer.get("revision",0)
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0.0 or float(value)>9007199254740991.0 or floor(float(value))!=float(value): return -1
	if not U.hex(str(pointer.get("commit","")),40): return -1
	return int(value)

func _load_grant_state() -> void:
	if grant_state_loaded: return
	grant_state_loaded=true
	var saved:=U.read(GRANT_STATE)
	grant_revision=_grant_sequence(saved)
	if grant_revision>=0: grant_revision_commit=str(saved.get("commit",""))

func _accept_grant(pointer: Dictionary) -> bool:
	var revision:=_grant_sequence(pointer)
	if revision<0 or revision<grant_revision: return false
	var commit:=str(pointer["commit"])
	if revision==grant_revision and not grant_revision_commit.is_empty() and commit!=grant_revision_commit:
		# A legacy unversioned grant is supported until the first revisioned
		# grant arrives. Versioned revisions must never be reused.
		if revision>0: return false
	if revision!=grant_revision or commit!=grant_revision_commit:
		grant_revision=revision
		grant_revision_commit=commit
		if revision>0: U.atomic_write(GRANT_STATE,{"revision":revision,"commit":commit})
	return true

func _decode_api_grant(payload: Dictionary) -> Dictionary:
	# GitHub's normal Contents response contains base64 file bytes; raw
	# representations may instead return the grant directly.
	if _grant_sequence(payload)>=0: return payload
	if payload.get("encoding","")!="base64": return {}
	var encoded:=str(payload.get("content","")).replace("\n","").replace("\r","")
	if encoded.is_empty() or encoded.length()>16384: return {}
	var parsed: Variant=JSON.parse_string(Marshalls.base64_to_utf8(encoded))
	return parsed if parsed is Dictionary and _grant_sequence(parsed)>=0 else {}

func _resolve_grant(force: bool) -> Dictionary:
	_load_grant_state()
	var now:=Time.get_ticks_msec()
	var nonce:=_nonce()
	var elapsed:=now-grant_api_last_ms
	var api_due:=elapsed>=API_INTERVAL_MS or (force and elapsed>=API_MANUAL_MIN_MS)
	# On startup/manual checks, try the independent API before waiting on a
	# potentially stale raw/CDN request. Keep rate limits for normal polling.
	if now>=grant_api_retry_ms and api_due:
		grant_api_last_ms=now
		var api_payload: Dictionary=await _json(GRANT_API+"?ref=main&"+nonce,32768,"application/vnd.github+json")
		var fresh:=_decode_api_grant(api_payload)
		if _grant_sequence(fresh)>=0:
			grant_api_pointer=fresh
			grant_api_checked_ms=Time.get_ticks_msec()
			grant_api_retry_ms=0
			if _accept_grant(fresh): return fresh
		else:
			grant_api_retry_ms=Time.get_ticks_msec()+API_FAILURE_MS
	raw_alternate=not raw_alternate
	var raw_url:=GRANT_RAW_ALT if raw_alternate else U.ARTEM_POINTER
	var pointer: Dictionary=await _json(raw_url+"?"+nonce,8192)
	if _grant_sequence(pointer)<grant_revision or _grant_sequence(pointer)<0:
		var alternate: Dictionary=await _json((U.ARTEM_POINTER if raw_alternate else GRANT_RAW_ALT)+"?"+nonce,8192)
		if _grant_sequence(alternate)>_grant_sequence(pointer): pointer=alternate
	if Time.get_ticks_msec()-grant_api_checked_ms<=API_FRESH_MS and _grant_sequence(grant_api_pointer)>=0:
		if _grant_sequence(grant_api_pointer)>_grant_sequence(pointer) or (_grant_sequence(grant_api_pointer)==_grant_sequence(pointer) and _grant_sequence(pointer)==0):
			pointer=grant_api_pointer.duplicate(true)
	if not _accept_grant(pointer): return {}
	return pointer

func refresh_approved(force: bool=false) -> Dictionary:
	if polling:
		await approved_checked
		return snapshot()
	var now:=Time.get_ticks_msec()
	if not force and (now-last_poll_ms<MIN_REFRESH_MS or now<next_poll_ms): return snapshot()
	polling=true
	last_poll_ms=now
	var pointer: Dictionary=await _resolve_grant(force)
	var expected:=str(pointer.get("commit",""))
	var result: Dictionary={}
	if U.hex(expected,40):
		if expected!=approved_commit:
			approved_commit=expected
			# Notify immediately even if the new immutable manifest is not
			# available yet. No fallback to a previous or MAIN release.
			if approved_manifest.is_empty(): approved_changed.emit({})
			else: _publish({})
		if U.valid(cached_approved) and cached_approved.get("commit")==expected:
			result=cached_approved
		elif U.valid(main_cache) and main_cache.get("commit")==expected:
			# Same full authorized SHA, same validated immutable manifest.
			cached_approved=main_cache.duplicate(true)
			result=cached_approved
		else:
			var candidate: Dictionary=await _json(U.BASE+"download/nr-game-"+expected+"/manifest.json?"+_nonce(),1048576)
			if U.valid(candidate) and candidate.get("commit")==expected:
				cached_approved=candidate.duplicate(true)
				result=cached_approved
	if result.is_empty():
		failures+=1
		next_poll_ms=Time.get_ticks_msec()+mini(60000,5000*int(pow(2,mini(failures,4))))
	else:
		failures=0
		next_poll_ms=0
	_publish(result)
	polling=false
	approved_checked.emit()
	return snapshot()

# Read-only channel metadata. This service owns its HTTP requests and never
# touches the game's updater, authentication or active account.
func _json(url: String, limit: int, accept: String="application/json") -> Dictionary:
	var request := HTTPRequest.new()
	request.use_threads=true
	request.timeout=12.0
	request.body_size_limit=limit
	add_child(request)
	var body:=PackedByteArray()
	var code:=0
	if request.request(url,PackedStringArray(["Accept: "+accept,"User-Agent: FTL-Launcher/1.0","Cache-Control: no-cache, no-store, max-age=0","Pragma: no-cache"]))==OK:
		var response: Array=await request.request_completed
		code=int(response[1])
		if int(response[0])==HTTPRequest.RESULT_SUCCESS and code==200:
			body=response[3]
	request.queue_free()
	if body.is_empty() and code==0 and OS.get_name()=="Windows":
		# Independent TLS fallback; never share the game's downloader.
		var transport:=NativeHTTP.new()
		add_child(transport)
		var path:="user://channel-meta-%d-%d.part"%[OS.get_process_id(),Time.get_ticks_usec()]
		if transport.available():
			var fallback: Dictionary=await transport.fetch(url,path,limit,"",12,12000)
			if fallback.get("ok",false) and int(fallback.get("code",0))==200:
				body=FileAccess.get_file_as_bytes(path)
		DirAccess.remove_absolute(path)
		transport.queue_free()
	if body.is_empty(): return {}
	var parsed: Variant=JSON.parse_string(body.get_string_from_utf8())
	return parsed if parsed is Dictionary else {}

# soul follows the existing shared lookup, never Artem's pointer and
# never a separate network request just to display a second account.
static func soul_release(manifest: Dictionary) -> Dictionary:
	return manifest if U.windows_stable(manifest) else {}

func fetch(account: String) -> Dictionary:
	if account=="soul":
		var latest: Dictionary=await refresh_main()
		return soul_release(latest)
	if account=="demon2":
		return await refresh_main()
	if account=="artem666":
		return await refresh_approved()
	return {}
