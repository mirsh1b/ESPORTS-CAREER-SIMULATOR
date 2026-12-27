extends SceneTree
const U = preload("res://updater.gd")
const Driver = preload("res://tests/test_driver.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	assert(OS.has_environment("NR_LAUNCHER_TEST"))
	var fixture := OS.get_environment("NR_TEST_FIXTURE")
	var pointer := fixture.path_join("latest/download/manifest.json")
	root.size=Vector2i(1648,928)
	assert(U.write("user://settings.json",{"auto_check":false,"auto_self":false}))
	var app := Driver.new()
	root.add_child(app)
	if not is_instance_valid(app.play): await app.dashboard_ready
	await process_frame
	if OS.get_name()!="Windows": app.native_http.executable="/usr/bin/curl"
	assert(app.native_http.available())
	# Production defaults reject plaintext; only the test uses local HTTP.
	var rejected: Dictionary = await app.native_http.fetch(app._release_base()+"a.json","user://rejected.part",1048576)
	assert(not rejected["ok"])
	app.native_http.protocols="=http"
	app.simulate_tls=true
	var ok := await app.check_self(true)
	assert(ok and app.prefer_native and app.self_available(),"Self manifest failed to recover from TLS result 5")
	ok=await app.install_self()
	assert(ok and app.self_handoffs==1,"Native launcher update failed")
	app.prefer_native=false
	assert(DirAccess.copy_absolute(fixture.path_join("d.json"),pointer)==OK)
	ok=await app.check_remote()
	assert(ok and app.prefer_native and app.remote["commit"]=="d".repeat(40),"Game manifest failed to recover from TLS result 5")
	ok=await app.install(app.remote)
	assert(ok and U.verify(app.local),"Native full install failed")
	assert(DirAccess.copy_absolute(fixture.path_join("f.json"),pointer)==OK)
	ok=await app.check_remote()
	assert(ok)
	ok=await app.install(app.remote)
	assert(ok and U.verify(app.local) and app.local["commit"]=="f".repeat(40),"Native incremental update failed")
	assert(app.download_total>0 and app.download_total<int(app.local["files"]["NextRound.exe"]["size"]))
	var log_text := FileAccess.get_file_as_string(app.DOWNLOAD_LOG)
	assert(log_text.contains("result 5") and log_text.contains("Windows curl manifest: HTTP 200") and log_text.contains("Windows curl range"))
	var bad := await app.curl_fallback(app._asset_url(app.local,"NextRound.exe"),"user://bad-hash.part",int(app.local["files"]["NextRound.exe"]["size"]),"0".repeat(64))
	assert(not bad and U.verify(app.local),"Corrupt asset accepted")
	DirAccess.remove_absolute("user://bad-hash.part")
	assert(DirAccess.remove_absolute(pointer)==OK)
	ok=await app.check_remote()
	assert(not ok and app.last_download_error=="HTTP 404" and U.verify(app.local))
	assert(U.write(pointer,{"unexpected":true}))
	ok=await app.check_remote()
	assert(not ok and app.remote.is_empty() and U.verify(app.local))
	assert(DirAccess.copy_absolute(fixture.path_join("a.json"),pointer)==OK)
	print("PASS: TLS result 5 recovery for both manifests, native self/full/delta downloads, hash rejection, 404 and malformed manifest")
	quit()
