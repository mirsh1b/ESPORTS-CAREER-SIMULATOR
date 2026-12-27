extends SceneTree
const U = preload("res://updater.gd")
const SelfUpdater = preload("res://self_update.gd")
const Driver = preload("res://tests/test_driver.gd")
const GameProcess = preload("res://windows_game_process.gd")
var app: Control
var fixture: String
func _initialize() -> void:
	call_deferred("run")
func choose_release(name: String) -> void:
	var src := fixture.path_join(name+".json")
	var target := fixture.path_join("latest/download/manifest.json")
	assert(DirAccess.copy_absolute(src,target)==OK)
func dismiss_diagnostics() -> void:
	var dialog := app.get_node_or_null("LaunchDiagnostics") as AcceptDialog
	if is_instance_valid(dialog):
		assert(dialog.visible)
		dialog.hide()
		dialog.confirmed.emit()
		await process_frame

# The two-column presentation must preserve the entire former caption (including
# seconds and timezone) and technical EXE provenance in both hover targets.
func assert_release(caption: Label, date: Label, stable: int, exe: int) -> void:
	var expected := "Stable №%d"%stable
	assert(caption.text==expected and date.text=="10.12 · 08:20")
	assert(caption.tooltip_text.begins_with(expected+"\n10.12.2026 08:20:02 UTC+3\n"))
	assert(caption.tooltip_text.contains("Техническая сборка EXE: №%d"%exe))
	assert(date.tooltip_text==caption.tooltip_text)

func click(id: String) -> void:
	# Diagnostic dialogs are intentionally modal; close the preceding failure
	# before testing the next control, as a real player would.
	await dismiss_diagnostics()
	var b := app.find_child(id,true,false) as BaseButton
	assert(is_instance_valid(b),"Missing button: "+id)
	assert(b.is_visible_in_tree() and not b.disabled,"Unavailable button: "+id)
	# Let the embedded modal's input capture and layout settle before
	# sending the next real pointer event. Verify the signal, not just
	# the coordinates of an attempted click.
	await process_frame
	await process_frame
	var fired := [false]
	var observe := func(): fired[0] = true
	b.pressed.connect(observe,CONNECT_ONE_SHOT)
	var pos := b.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion,true)
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	root.push_input(ev,true)
	ev = ev.duplicate()
	ev.pressed = false
	root.push_input(ev,true)
	await process_frame
	assert(fired[0],"Pointer click did not activate "+id+" · status="+app.status.text)
	if id in ["Play","ContinueCareer"]:
		for i in range(600):
			if not app.launching: break
			await create_timer(0.02).timeout
		assert(not app.launching,"Launch verification did not finish")
	print("CLICK: ",id)
func idle() -> void:
	for i in range(600):
		if not app.busy: return
		await create_timer(0.02).timeout
	assert(false,"Network action did not finish")
func run() -> void:
	assert(OS.has_environment("NR_LAUNCHER_TEST"))
	fixture = OS.get_environment("NR_TEST_FIXTURE")
	assert(not fixture.is_empty() and not OS.get_environment("NR_TEST_BASE").is_empty())
	root.size = Vector2i(1648,928)
	assert(U.write("user://settings.json",{"auto_check":false,"auto_self":false}))
	app = Driver.new()
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	if not is_instance_valid(app.play): await app.dashboard_ready
	await process_frame
	# The ledger is independent of the launcher process and ignores partial writes.
	var time_dir: String=app.game_data_path().path_join("playtime")
	assert(DirAccess.make_dir_recursive_absolute(time_dir)==OK)
	for pair in [["session-1-2-3.time","3600000"],["session-1-2-4.time","125000"],["session-1-2-5.time.tmp","999999999"],["session-1-2-6.time","invalid"]]:
		var f := FileAccess.open(time_dir.path_join(pair[0]),FileAccess.WRITE)
		assert(f!=null)
		f.store_string(pair[1])
		f.close()
	# Old and branded game directories may both contain records. A copied
	# session contributes only its greatest committed value.
	var old_dir: String=app._other_game_data_path().path_join("playtime")
	assert(DirAccess.make_dir_recursive_absolute(old_dir)==OK)
	for pair in [["session-1-2-3.time","3540000"],["session-1-2-7.time","60000"]]:
		var f := FileAccess.open(old_dir.path_join(pair[0]),FileAccess.WRITE)
		assert(f!=null)
		f.store_string(pair[1])
		f.close()
	app.playtime_next_ms=0
	for frame in range(120):
		if app.playtime_label.text=="1 ч 03 мин": break
		await process_frame
	assert(app.playtime_label.text=="1 ч 03 мин")
	app.progress.value=0.0
	app.smooth_progress(60.0,0.016)
	assert(app.progress.value>0.0 and app.progress.value<60.0)
	for i in range(60): app.smooth_progress(60.0,0.016)
	assert(is_equal_approx(app.progress.value,60.0))
	app.smooth_progress(10.0,0.016)
	assert(app.progress.value==10.0)
	app.smooth_progress(100.0,0.016)
	assert(app.progress.value==100.0)
	app.progress.value=0.0
	await click("Nav1")
	await create_timer(0.20).timeout
	assert(is_equal_approx(app.overlay.modulate.a,1.0))
	assert(not app.play.is_visible_in_tree(),"Home actions must not be focusable under another page")
	assert(not app.find_child("OpenSavesHome",true,false).is_visible_in_tree())
	await click("Nav0")
	assert(app.play.is_visible_in_tree())
	assert(app.find_child("OpenSavesHome",true,false).is_visible_in_tree())
	print("PASS: persistent total playtime, partial record rejection, smooth progress and tab animation")
	await click("UpdateLauncher")
	await idle()
	assert(app.self_handoffs==1,"Launcher update button did not download and verify")
	assert(app.download_total==int(U.read(fixture.path_join("download/nr-launcher-v1/launcher-manifest.json"))["compressed_size"]),"Compressed transport not used")
	var compressed := fixture.path_join("download/nr-launcher-build-2-1/NextRoundLauncher.exe.gz")
	assert(DirAccess.remove_absolute(compressed)==OK)
	await click("UpdateLauncher")
	await idle()
	assert(app.self_handoffs==2,"Missing compressed transport did not fall back to EXE")
	var self_manifest := fixture.path_join("download/nr-launcher-v1/launcher-manifest.json")
	var self_data := U.read(self_manifest)
	assert(SelfUpdater.product_label(self_data)=="v3.1 (CUDA Edition)")
	assert(U.valid({})==false)
	assert(not SelfUpdater.valid({"tag":"../bad"}))
	self_data["sha256"]="f".repeat(64)
	assert(U.write(self_manifest,self_data))
	await click("UpdateLauncher")
	await idle()
	assert(app.self_handoffs==2,"Corrupt launcher download reached handoff")
	assert(is_instance_valid(app.get_node_or_null("LaunchDiagnostics")),"Missing self-update failure diagnosis")
	await click("Nav1")
	assert(app.selected_tab==1)
	await click("OpenReleases")
	assert(app.opened.back()==U.BASE)
	await click("CloseTab")
	assert(app.selected_tab==0)
	await click("PatchHistory")
	assert(app.selected_tab==1)
	await click("Nav0")
	assert(app.selected_tab==0)
	await click("AllNews")
	assert(app.selected_tab==1)
	await click("Nav2")
	assert(app.selected_tab==2)
	choose_release("a")
	await click("ServicesCheck")
	await idle()
	assert(app.selected_tab==0 and app.online and app.remote["commit"]=="a".repeat(40))
	assert_release(app.available_label,app.available_date_label,520,259)
	assert(app.installed_label.text=="Не установлена" and app.installed_date_label.text=="")
	assert(app.installed_date_label.tooltip_text.is_empty())
	assert(app.find_child("VersionLabel1",true,false).text=="Общий канал")
	assert(app.find_child("VersionLabel2",true,false).text=="Доступна Артёму")
	assert(app.artem_available_label.tooltip_text.contains("Не подтверждает установку"))
	assert(app.news_title.text=="Версия №520")
	assert(app.find_child("Play",true,false).disabled)
	assert(U.active_account=="demon2","Fixture must select the automatic release account")
	assert(app.self_version.text=="demon2" and app._self_number()==1)
	assert(app.self_version.tooltip_text.contains("Версия лаунчера: v1 - Final Beta"))
	assert(app.self_version.tooltip_text.contains("Автоматический канал main"))
	assert(app.find_child("LauncherEdition",true,false).text=="FINAL BETA")
	assert(app.find_child("LauncherFooterVersion",true,false).text=="Лаунчер v1  ·  Final Beta  ·  сборка №1")
	assert(app.find_child("LauncherFooterVersion",true,false).tooltip_text=="Техническая сборка лаунчера №1")
	assert(SelfUpdater.product_label({"product_major":2})=="v2")
	assert(SelfUpdater.product_label({"product_major":3})=="v3")
	assert(SelfUpdater.product_label({"product_major":3,"product_minor":1})=="v3.1")
	assert(SelfUpdater.product_label({"product_major":1,"product_minor":0,"product_edition":"Final Beta"})=="v1 - Final Beta")
	assert(SelfUpdater.product_label({"product_major":1,"product_minor":0,"product_edition":"ACCS Edition"})=="v1 - ACCS Edition")
	assert(SelfUpdater.product_label({"product_major":3,"product_minor":2,"product_edition":"CUDA Edition"})=="v3.2 (CUDA Edition)")
	assert(SelfUpdater.product_label({"product_major":3,"product_minor":1,"product_edition":"CUDA Edition"})=="v3.1 (CUDA Edition)")
	assert(SelfUpdater.product_label({"product_major":3,"product_minor":"1"})=="v3")
	assert(SelfUpdater.product_label({})=="")
	assert(SelfUpdater.product_label({"product_major":"2"})=="")
	assert(SelfUpdater.POINTER=="download/nr-launcher-v1/launcher-manifest.json")
	assert(app.news_body.text=="Важное обновление 7")
	assert(U.read("user://release-news.json")["news"].size()==7)
	await click("Nav1")
	assert(app.find_child("NewsPageCounter",true,false).text=="1 / 2")
	assert(app.find_children("NewsHeadline","Label",true,false).size()==4)
	var scroll := app.find_child("NewsScroll",true,false) as ScrollContainer
	await process_frame
	await process_frame
	assert(scroll.get_v_scroll_bar().max_value>scroll.get_v_scroll_bar().page)
	var wheel := InputEventMouseButton.new()
	wheel.position=scroll.get_global_rect().get_center()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	root.push_input(wheel,true)
	wheel=wheel.duplicate()
	wheel.pressed=false
	root.push_input(wheel,true)
	await process_frame
	assert(scroll.scroll_vertical>0,"News must scroll with mouse wheel")
	await click("NewsNext")
	assert(app.find_child("NewsPageCounter",true,false).text=="2 / 2")
	assert(app.find_children("NewsHeadline","Label",true,false).size()==3)
	assert(app.find_child("NewsNext",true,false).disabled)
	await click("NewsPrevious")
	assert(app.find_child("NewsPageCounter",true,false).text=="1 / 2")
	assert(app.find_child("NewsPrevious",true,false).disabled)
	# Offline cache has no raw English commit text and keeps all seven notes.
	var saved_remote: Dictionary=app.remote
	app.remote={}
	app.online=false
	app.refresh()
	assert(app.find_child("NewsBuild",true,false).text.begins_with("Последняя известная"))
	assert(app.find_child("NewsBuild",true,false).text.contains("Версия №520"))
	assert(app.find_child("NewsPageCounter",true,false).text=="1 / 2")
	app.remote=saved_remote
	app.online=true
	app.refresh()
	await click("CloseTab")
	print("PASS: Russian release news, scroll, page navigation, invalid entry filter and offline cache; v1 Final Beta branding and legacy update pointer")
	await click("UpdateGame")
	await idle()
	assert(U.verify(app.local) and app.launched.is_empty(),"Installation must not launch automatically")
	await click("Play")
	assert(app.launched.size()==1)
	assert(app.status.text.contains("Не удалось запустить"))
	assert(is_instance_valid(app.get_node_or_null("LaunchDiagnostics")),"Missing launch failure diagnosis")
	await click("LaunchRecovery")
	assert(app.opened.back()==ProjectSettings.globalize_path(U.directory(app.local)))
	# Exercise recovery using a real disposable Linux child (not a fake PID).
	if OS.get_name()=="Linux":
		var child := OS.create_process("/bin/sleep",PackedStringArray(["60"]))
		assert(child>0 and OS.is_process_running(child))
		app.game_pid=child
		app.game_ready=false
		app.launch_cancelled=false
		app.launch_started_ms=Time.get_ticks_msec()-app.LAUNCH_SLOW_MS-1000
		app.refresh()
		assert(app.play.disabled and app.recovery_button.text=="Отменить запуск")
		await click("LaunchRecovery")
		var confirm := app.find_child("ConfirmCancelLaunch",true,false) as ConfirmationDialog
		assert(confirm!=null)
		# Cancel dialog must never terminate anything.
		confirm.canceled.emit()
		await process_frame
		await process_frame
		assert(not is_instance_valid(confirm),"Cancel confirmation must release modal input")
		assert(OS.is_process_running(child))
		await click("LaunchRecovery")
		confirm=app.find_child("ConfirmCancelLaunch",true,false) as ConfirmationDialog
		assert(confirm!=null)
		confirm.confirmed.emit()
		for i in range(150):
			if app.game_pid<0: break
			await create_timer(0.02).timeout
		assert(app.game_pid<0)
		assert(not FileAccess.file_exists("/proc/%d/stat"%child),"Cancelled child still exists")
		await process_frame
		await process_frame
		assert(not is_instance_valid(confirm),"Stop confirmation must release modal input")
		assert(not app.play.disabled and app.status.text.contains("Запуск отменён"))
		assert(U.verify(app.local),"Cancelling must not touch the installed files")
		print("PASS: stalled launch explicit cancellation, retry and direct folder recovery")
	assert_release(app.installed_label,app.installed_date_label,520,259)
	assert_release(app.available_label,app.available_date_label,520,259)
	var full_local: Dictionary=app.local
	app.local=full_local.duplicate(true)
	app.local.erase("stable_number")
	app.refresh()
	assert(app.installed_label.text==app.available_label.text)
	assert_release(app.installed_label,app.installed_date_label,520,259)
	assert(not app.local.has("stable_number"),"Display-only metadata recovery mutated install")
	app.local=full_local
	app.refresh()
	assert(app.installed_label.tooltip_text.contains("Коммит: "+"a".repeat(40)) and app.installed_label.tooltip_text.begins_with(app.installed_label.text))
	assert(app.available_label.get_theme_color("font_color")==Color("6bdf9f"))
	assert(not app.update_available())
	await click("CheckUpdates")
	await idle()
	assert(app.status.text=="Установлена актуальная версия","Check after cancellation: "+app.status.text)
	await click("Repair")
	await idle()
	assert(app.status.text.contains("SHA-256"))
	await click("Play")
	assert(app.launched.size()==2)
	await click("Nav3")
	assert(app.selected_tab==3)
	await click("OpenScreenshots")
	assert(app.opened.back().ends_with("NEXT ROUND/screenshots"))
	await click("CaptureLauncher")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		await process_frame
		assert(app.status.text.contains("сохранён"))
	assert(app.selected_tab==0)
	await click("OpenSavesHome")
	assert(app.opened.back()==app.game_data_path().path_join("careers"))
	assert(DirAccess.dir_exists_absolute(app.opened.back()))
	await click("Nav4")
	assert(app.selected_tab==4)
	await click("AutoCheck")
	assert(app.auto_update and U.read("user://settings.json")["auto_check"])
	await click("AutoCheck")
	assert(not app.auto_update and not U.read("user://settings.json")["auto_check"])
	var mandatory_update := app.find_child("AutoLauncherUpdate",true,false) as CheckButton
	assert(mandatory_update.disabled and mandatory_update.button_pressed and app.auto_self)
	assert(not app._use_opengl())
	await click("GameCompatibility")
	assert(app._use_opengl() and U.read("user://settings.json")["game_renderer"]=="gl_compatibility")
	var gl := GameProcess.command("game.exe","game.log",true,false,"session",0,app._use_opengl())
	assert(gl.arguments.contains("--rendering-method gl_compatibility --rendering-driver opengl3"))
	assert(GameProcess.supervisor_script().contains("$env:NR_CUDA_MODE='off'"))
	assert(not GameProcess.command("game.exe","game.log",true,true,"session",0,true).arguments.contains("--rendering-method"))
	await click("GameCompatibility")
	assert(not app._use_opengl() and U.read("user://settings.json")["game_renderer"]=="default")
	assert(not GameProcess.command("game.exe","game.log",true,false,"session").arguments.contains("--rendering-method"))
	await click("OpenGameFolder")
	assert(app.opened.back().ends_with("a".repeat(40)))
	await click("OpenSaves")
	assert(app.opened.back()==app.game_data_path().path_join("careers"))
	assert(app.find_child("SaveFolderPath",true,false).text==app.opened.back())
	if DisplayServer.get_name()!="headless":
		await click("CopySavePath")
		assert(DisplayServer.clipboard_get()==app.opened.back())
	var backup_button := app.find_child("BackupCareer",true,false) as Button
	app.busy=true
	app.refresh()
	assert(backup_button.disabled)
	app.busy=false
	app.refresh()
	assert(not backup_button.disabled)
	assert(DirAccess.make_dir_recursive_absolute(app.game_data_path().path_join("careers"))==OK)
	var save_file: String = app.game_data_path().path_join("careers/career_1.json")
	var save := FileAccess.open(save_file,FileAccess.WRITE)
	assert(save!=null)
	save.store_string("QA career bytes")
	save.close()
	await click("BackupCareer")
	await idle()
	assert(app.status.text.contains("Резервная копия проверена"))
	var backup := U.read(app.backup_path().path_join("latest.json"))
	assert(FileAccess.get_file_as_string(app.backup_path().path_join(backup["name"]).path_join("careers/career_1.json"))=="QA career bytes")
	await click("OpenBackups")
	assert(app.opened.back().ends_with("career-backups"))
	assert(app.find_child("StorageInfo",true,false).text.contains("Версий:"))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("user://maintenance-settings.png")==OK)
	# Change the source so automatic backup must create a new verified snapshot.
	save=FileAccess.open(save_file,FileAccess.WRITE)
	save.store_string("QA career before update")
	save.close()
	await click("CloseTab")
	choose_release("b")
	await click("CheckUpdates")
	await idle()
	assert(app.update_available())
	assert_release(app.installed_label,app.installed_date_label,520,259)
	assert_release(app.available_label,app.available_date_label,521,260)
	assert(app.available_label.tooltip_text.contains("Коммит: "+"b".repeat(40)))
	assert(app.available_label.get_theme_color("font_color")==Color("56f5c5"))
	# Check is in the header now. Check all three rows and both date columns.
	for resolution in [Vector2i(1648,928),Vector2i(1280,721),Vector2i(960,540)]:
		root.size=resolution
		for frame in range(4): await process_frame
		var installed_rect: Rect2=app.installed_label.get_global_rect()
		var available_rect: Rect2=app.available_label.get_global_rect()
		assert(app.installed_label.size.y>=app.installed_label.get_minimum_size().y)
		assert(app.available_label.size.y>=app.available_label.get_minimum_size().y)
		assert(available_rect.position.y-installed_rect.end.y>=6.0,"Build captions overlap")
		for pair in [[app.installed_label,app.installed_date_label],[app.available_label,app.available_date_label]]:
			assert(pair[1].size.y>=pair[1].get_minimum_size().y)
			assert(pair[0].get_global_rect().end.x<=pair[1].get_global_rect().position.x,"Release date overlaps Stable caption")
			assert(pair[1].get_global_rect().position.y-app.check_button.get_global_rect().end.y>=6.0)
		assert(installed_rect.position.y-app.check_button.get_global_rect().end.y>=6.0,"Update button overlaps build caption")
		assert(app.artem_available_label.get_global_rect().position.y-available_rect.end.y>=6.0,"Artem entitlement overlaps public release")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png("user://build-spacing-%d.png"%resolution.x)==OK)
	root.size=Vector2i(1648,928)
	for frame in range(4): await process_frame
	print("PASS: release captions, dates, entitlement and update button at 1648, 1280 and 960 widths")
	var before_launches: int = app.launched.size()
	await click("Play")
	assert(app.local["commit"]=="a".repeat(40) and app.launched.size()==before_launches+1,"Play must not install a pending patch")
	# If backup storage is unavailable, the update must not activate or touch the save.
	var backup_root: String=app.backup_path()
	assert(DirAccess.rename_absolute(backup_root,backup_root+".hold")==OK)
	var blocked := FileAccess.open(backup_root,FileAccess.WRITE)
	assert(blocked!=null)
	blocked.store_string("blocked")
	blocked.close()
	await click("UpdateGame")
	await idle()
	assert(app.status.text.contains("Карьера не скопирована") and app.local["commit"]=="a".repeat(40) and U.verify(app.local))
	assert(FileAccess.get_file_as_string(save_file)=="QA career before update")
	assert(DirAccess.remove_absolute(backup_root)==OK and DirAccess.rename_absolute(backup_root+".hold",backup_root)==OK)
	await click("UpdateGame")
	await idle()
	assert(app.local["commit"]=="b".repeat(40) and U.verify(app.local) and app.launched.size()==before_launches+1)
	var automatic := U.read(app.backup_path().path_join("latest.json"))
	assert(automatic["reason"]=="update" and automatic["name"]!=backup["name"])
	assert(FileAccess.get_file_as_string(app.backup_path().path_join(automatic["name"]).path_join("careers/career_1.json"))=="QA career before update")
	assert(FileAccess.get_file_as_string(save_file)=="QA career before update")
	assert_release(app.installed_label,app.installed_date_label,521,260)
	assert(app.download_total==int(app.local["files"]["NextRound.pck"]["size"]),"Identical EXE was downloaded again")
	if OS.has_environment("NR_TEST_RANGES"):
		assert(app.range_successes==1,"Parallel range transfer was not used")
		assert(FileAccess.get_file_as_string(app.DOWNLOAD_LOG).contains("Range завис без прогресса"),"Stalled range did not time out")
		assert(FileAccess.get_file_as_string(app.DOWNLOAD_LOG).contains("Повтор только незагруженных частей"))
	choose_release("c")
	await click("CheckUpdates")
	await idle()
	await click("UpdateGame")
	await idle()
	assert(app.local["commit"]=="b".repeat(40) and U.verify(app.local),"Corrupt update replaced active game")
	assert(app.status.text.contains("NextRound.pck") and not app.last_download_error.is_empty())
	assert(FileAccess.file_exists(app.DOWNLOAD_LOG))
	var diagnostic := FileAccess.get_file_as_string(app.DOWNLOAD_LOG)
	assert(diagnostic.contains("HTTP 200") and diagnostic.contains("Размер файла неверный"))
	assert(app.find_child("DownloadLogs",true,false)!=null)
	# Recreate the single-version cache state. The previous pointer survives
	# but its files must be fetched by exact SHA, not the current bad release c.
	var archived:=U.read(U.state_path("current.bak"))
	assert(archived["commit"]=="a".repeat(40))
	for name in U.FILES:
		assert(DirAccess.remove_absolute(U.directory(archived).path_join(name))==OK)
	assert(DirAccess.remove_absolute(U.directory(archived))==OK)
	await click("Nav4")
	await click("Rollback")
	await idle()
	assert(app.local["commit"]=="a".repeat(40) and app.pinned_commit==app.local["commit"] and U.verify(app.local))
	assert(U.read(U.state_path("current.bak"))["commit"]=="b".repeat(40))
	print("PASS: restore exact evicted release without following latest")
	choose_release("b")
	await click("CheckUpdates")
	await idle()
	assert(not app.update_available() and U.read("user://settings.json")["pinned_commit"]==app.local["commit"])
	await click("Play")
	assert(app.local["commit"]=="a".repeat(40))
	# Missing executable must not discard the active manifest; repair exact version.
	assert(DirAccess.remove_absolute(U.directory(app.local).path_join("NextRound.exe"))==OK)
	assert(U.installed()["commit"]==app.local["commit"])
	await click("Repair")
	await idle()
	assert(U.verify(app.local) and app.local["commit"]=="a".repeat(40))
	await click("Nav4")
	await click("ResumeUpdates")
	await idle()
	assert(app.pinned_commit.is_empty() and app.update_available())
	# A stale remote must be cleared on 404 and the installed game must remain playable.
	assert(DirAccess.remove_absolute(fixture.path_join("latest/download/manifest.json"))==OK)
	await click("CheckUpdates")
	await idle()
	assert(not app.online and app.remote.is_empty() and not app.update_available())
	assert(app.available_label.text=="—" and app.available_label.get_theme_color("font_color")==Color("abbed5"))
	assert(app.last_download_error=="HTTP 404")
	assert(FileAccess.get_file_as_string(app.DOWNLOAD_LOG).contains("manifest.json: HTTP 404"))
	var launches: int = app.launched.size()
	var career_path: String=app.game_data_path().path_join("careers/career_3.json")
	assert(DirAccess.make_dir_recursive_absolute(career_path.get_base_dir())==OK)
	assert(not FileAccess.file_exists(career_path))
	var career:=FileAccess.open(career_path,FileAccess.WRITE)
	career.store_string("{}")
	career.close()
	app.career_refresh_at_ms=0
	app.poll_career_rank()
	await click("ContinueCareer")
	assert(app.last_resume and app.launched.size()==launches+1)
	assert(DirAccess.remove_absolute(career_path)==OK)
	launches+=1
	await click("Play")
	assert(not app.last_resume)
	assert(app.launched.size()==launches+1)
	# New releases must be discovered ahead of launcher self-update metadata.
	choose_release("b")
	app.auto_update=true
	app.auto_self=false
	app.last_self_check_ms=-app.SELF_CHECK_INTERVAL_MS
	app.manifest_requests.clear()
	await app.periodic_check()
	assert(app.remote["commit"]=="b".repeat(40) and not app.update_available())
	assert(app.local["commit"]=="b".repeat(40) and U.verify(app.local),"Automatic install failed")
	assert(app.launched.size()==launches+1,"Automatic install must never launch a game")
	assert(app.manifest_requests==["manifest.json","Проверка лаунчера"])
	await app.periodic_check()
	assert(app.manifest_requests==["manifest.json","Проверка лаунчера","manifest.json"])
	# A pinned rollback must survive automatic polling.
	choose_release("a")
	app.pinned_commit=str(app.local["commit"])
	await app.periodic_check()
	assert(app.local["commit"]=="b".repeat(40) and not app.update_available())
	app.pinned_commit=""
	# No polling or installation while a game is open.
	app.direct_game_open=true
	var requests: int=app.manifest_requests.size()
	await app.periodic_check()
	assert(app.manifest_requests.size()==requests and app.local["commit"]=="b".repeat(40))
	app.direct_game_open=false
	app.auto_update=false
	await app.periodic_check()
	assert(app.manifest_requests.size()==requests,"Disabled auto-check must not poll game metadata")
	assert(app.local["commit"]=="b".repeat(40))
	# A damaged automatic release must preserve the working installation and back off.
	choose_release("c")
	app.auto_update=true
	await app.periodic_check()
	assert(app.local["commit"]=="b".repeat(40) and U.verify(app.local))
	assert(app.auto_retry_at_ms>Time.get_ticks_msec())
	var retry_at: int=app.auto_retry_at_ms
	await app.periodic_check()
	assert(app.auto_retry_at_ms==retry_at and app.local["commit"]=="b".repeat(40))
	print("PASS: automatic game installation, rollback pin, running-game guard, opt-out and failed-update backoff")
	print("PASS: all launcher buttons via pointer events, HTTP install, repair, rollback pin, corrupt release, offline play and settings")
	quit()
