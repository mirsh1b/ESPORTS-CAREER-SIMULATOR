extends Node
const U = preload("res://updater.gd")
const NativeHTTP = preload("res://native_http.gd")
const LIVE_SECONDS := 5.0
const MIN_REFRESH_MS := 4000
# The shared Stable lookup is also used before login. No account-specific
# pointer or stored grant revision can delay a published release.
const API_FAILURE_MS := 300000
const MAIN_API := "https://api.github.com/repos/mirsh1b/From-FACEIT-to-Legend/releases/latest"
const MAIN_API_INTERVAL_MS := 180000
const MAIN_API_MANUAL_MIN_MS := 20000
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
var live_enabled := false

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
	if not main_polling and Time.get_ticks_msec()>=main_next_poll_ms:
		refresh_main()

func _nonce() -> String:
	return "ftl_live=%d-%d"%[int(Time.get_unix_time_from_system()*1000.0),Time.get_ticks_usec()]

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

# Both automatic accounts consume the same verified Windows Stable release.
static func stable_release(manifest: Dictionary) -> Dictionary:
	return manifest if U.windows_stable(manifest) else {}

func fetch(account: String) -> Dictionary:
	if account in U.STABLE_ACCOUNTS:
		var latest: Dictionary=await refresh_main()
		return stable_release(latest)
	if account=="demon2":
		return await refresh_main()
	return {}
