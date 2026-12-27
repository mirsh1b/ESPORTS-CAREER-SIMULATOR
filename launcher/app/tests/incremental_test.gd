extends SceneTree
const U = preload("res://updater.gd")
const Driver = preload("res://tests/test_driver.gd")
var app: Control
var fixture: String

func _initialize() -> void:
	call_deferred("run")

func choose(ch: String) -> void:
	assert(DirAccess.copy_absolute(fixture.path_join(ch+".json"),fixture.path_join("latest/download/manifest.json"))==OK)

func create_app() -> void:
	app=Driver.new()
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	if not is_instance_valid(app.play): await app.dashboard_ready
	await process_frame

func click(id: String) -> void:
	# A failed launch opens a real modal. Dismiss it before clicking another control.
	var dialog := app.get_node_or_null("LaunchDiagnostics") as AcceptDialog
	if is_instance_valid(dialog):
		assert(dialog.visible)
		dialog.hide()
		dialog.confirmed.emit()
		await process_frame
		await process_frame
		assert(not is_instance_valid(dialog),"Launch diagnostics must release modal input")
	await process_frame
	await process_frame
	var b := app.find_child(id,true,false) as BaseButton
	assert(b!=null and b.is_visible_in_tree() and not b.disabled,"Button unavailable: "+id)
	var fired := [false]
	var observe := func(): fired[0]=true
	b.pressed.connect(observe,CONNECT_ONE_SHOT)
	var pos := b.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position=pos
	root.push_input(motion,true)
	var ev := InputEventMouseButton.new()
	ev.position=pos
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=true
	root.push_input(ev,true)
	ev=ev.duplicate()
	ev.pressed=false
	root.push_input(ev,true)
	await process_frame
	assert(fired[0],"Pointer click did not activate "+id+" · status="+app.status.text)
	if id=="Play":
		for i in range(600):
			if not app.launching: break
			await create_timer(0.02).timeout
		assert(not app.launching,"Launch verification did not finish")

func idle() -> void:
	for i in range(1500):
		if not app.busy: return
		await create_timer(0.02).timeout
	assert(false,"Patch did not finish")

func run() -> void:
	assert(OS.has_environment("NR_LAUNCHER_TEST"))
	fixture=OS.get_environment("NR_TEST_FIXTURE")
	root.size=Vector2i(1648,928)
	assert(U.write("user://settings.json",{"auto_check":false,"auto_self":false}))
	await create_app()
	choose("d")
	await click("CheckUpdates")
	await idle()
	await click("UpdateGame")
	await idle()
	assert(U.verify(app.local) and app.local["commit"]=="d".repeat(40))
	assert(app.launched.is_empty())
	choose("e")
	await click("CheckUpdates")
	await idle()
	await click("Play")
	assert(app.launched.size()==1 and app.local["commit"]=="d".repeat(40))
	await click("UpdateGame")
	await idle()
	assert(U.verify(app.local) and app.local["commit"]=="d".repeat(40),"Damaged patch activated")
	assert(U.valid(app.pending_patch) and app.pending_patch["commit"]=="e".repeat(40))
	var first: int=app.download_total
	var good_bytes: int=app.download_done
	assert(first>0 and first<int(app.pending_patch["files"]["NextRound.exe"]["size"]))
	assert(good_bytes>0 and good_bytes<first,"Successful ranges were not retained")
	assert(FileAccess.file_exists("user://pending-update.json"))
	var staged := U.directory(app.pending_patch).path_join("NextRound.exe.part")
	assert(FileAccess.file_exists(staged))
	await click("Play")
	assert(app.launched.size()==2)
	# Recreate launcher, then a later release appears. Resume e, not f.
	app.queue_free()
	await process_frame
	await create_app()
	assert(app.pending_patch["commit"]=="e".repeat(40))
	choose("f")
	await click("CheckUpdates")
	await idle()
	var server_folder:=fixture.path_join("download/nr-game-"+"e".repeat(40))
	assert(DirAccess.copy_absolute(server_folder.path_join("good.exe"),server_folder.path_join("NextRound.exe"))==OK)
	await click("UpdateGame")
	await idle()
	assert(U.verify(app.local) and app.local["commit"]=="e".repeat(40))
	assert(app.download_total==first-good_bytes,"Resume downloaded already verified bytes")
	assert(app.pending_patch.is_empty() and not FileAccess.file_exists("user://pending-update.json"))
	assert(app.launched.is_empty(),"Update started game")
	print("PATCH BYTES full=",app.local["files"]["NextRound.exe"]["size"]," initial=",first," reused staged=",good_bytes," resumed=",app.download_total)
	await click("UpdateGame")
	await idle()
	assert(U.verify(app.local) and app.local["commit"]=="f".repeat(40) and app.download_total==0,"Identical release should download zero bytes")
	assert(U.read("user://current.bak")["commit"]=="e".repeat(40))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://incremental-preview.png")
	print("PASS: resource-aligned patch, corrupt range, offline Play, restart resume, later release isolation and zero-byte update")
	quit()
