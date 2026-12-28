extends SceneTree

const U = preload("res://updater.gd")
const Driver = preload("res://tests/test_driver.gd")

class Fixture:
	extends "res://account_release_info.gd"
	var body := PackedByteArray()
	var requests := 0

	func _request_body(_url: String, _limit: int, _accept: String="application/json") -> PackedByteArray:
		requests+=1
		return body

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var service:=Fixture.new()
	root.add_child(service)
	service.main_api_retry_ms=Time.get_ticks_msec()+60000
	var digest:="a".repeat(64)
	var release:={"channel":"windows-smoke-tested","commit":"b".repeat(40),
		"stable_number":10,"files":{},"patch_chunks":[[1,digest]]}
	for name in U.FILES:
		release.files[name]={"size":1,"sha256":digest}
	var body:=JSON.stringify(release).to_utf8_buffer()
	service.body=body
	var snapshot:=await service.refresh_main(true)
	assert(U.windows_stable(snapshot))
	snapshot.patch_chunks[0][1]=""
	var summary:=await service.refresh_display(true)
	assert(service.requests==2 and U.windows_stable(summary) and not summary.has("patch_chunks"))
	summary.files["NextRound.exe"].size=0
	assert(U.windows_stable(await service.refresh_main(true)))
	service.body=PackedByteArray()
	assert((await service.refresh_display(true)).is_empty())
	service.body=body
	assert(U.windows_stable(await service.refresh_main(true)))
	release.patch_chunks[0][1]="X".repeat(64)
	service.body=JSON.stringify(release).to_utf8_buffer()
	assert((await service.refresh_main(true)).is_empty())
	release.patch_chunks[0][1]=digest
	release.stable_number=9
	service.body=JSON.stringify(release).to_utf8_buffer()
	assert((await service.refresh_main(true)).is_empty())
	print("PASS: live release freshness, isolated snapshots, index validation and downgrade rejection")
	if OS.has_environment("NR_LAUNCHER_TEST") and OS.has_feature("editor"):
		await check_dashboard(service,body)
	quit()

func check_dashboard(service: Fixture, body: PackedByteArray) -> void:
	var app:=Driver.new()
	root.add_child(app)
	if not is_instance_valid(app.play): await app.dashboard_ready
	app.account_release_info=service
	service.live_enabled=true
	service.body=body
	service.main_api_retry_ms=Time.get_ticks_msec()+60000
	var requests:=service.requests
	assert(await app.check_remote(true))
	var first:=app.remote
	assert(not is_same(first,service.main_manifest) and first==service.main_manifest)
	assert(await app.check_remote(true))
	assert(service.requests==requests+2 and is_same(first,app.remote))
	# Replacing the install must invalidate the previous approval even if
	# the new response is byte-identical.
	app.local=first.duplicate(true)
	assert(await app.check_remote(true))
	assert(not is_same(first,app.remote))
	service.body=PackedByteArray()
	assert(not await app.check_remote(true))
	assert(not app.online and app.remote.is_empty() and not app.remote_display_ok)
	service.body=body
	assert(await app.check_remote(true))
	assert(app.online and app.remote_display_ok)
	print("PASS: fresh dashboard polls, validated snapshot reuse, replacement and offline recovery")
