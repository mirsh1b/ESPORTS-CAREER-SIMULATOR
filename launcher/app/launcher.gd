extends "res://controllers/state.gd"

const Startup = preload("res://controllers/startup.gd")
var startup_controller := Startup.new(self)
var _account_worker: Thread
var releases_controller := preload("res://controllers/releases.gd").new(self)
var widgets_controller := preload("res://controllers/widgets.gd").new(self)
var home_controller := preload("res://controllers/home.gd").new(self)
var storage_controller := preload("res://controllers/storage.gd").new(self)
var dashboard_controller := preload("res://controllers/dashboard.gd").new(self)
var updates_controller := preload("res://controllers/updates.gd").new(self)
var downloads_controller := preload("res://controllers/downloads.gd").new(self)
var transfers_controller := preload("res://controllers/transfers.gd").new(self)
var launch_controller := preload("res://controllers/launch.gd").new(self)
var install_controller := preload("res://controllers/install.gd").new(self)
var incremental_controller := preload("res://controllers/incremental.gd").new(self)

func _init() -> void:
	add_child(startup_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(releases_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(storage_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(updates_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(downloads_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(transfers_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(launch_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(install_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(incremental_controller, false, Node.INTERNAL_MODE_BACK)

const Boot=preload("res://launcher_boot.gd")
var _early_play := false

signal dashboard_ready

func _prepare_home() -> void:
	launcher_home=HomeScene.instantiate() as LauncherHome
	launcher_home.staged=true
	# A disabled, opaque login screen can cover the first paint of each
	# section as it is built. Remembered login has no cover, so keep it hidden.
	var covered:=is_instance_valid(preauth_login_screen) and preauth_login_screen.modulate.a==1.0
	if covered:
		launcher_home.process_mode=Node.PROCESS_MODE_DISABLED
	else:
		launcher_home.hide()
	add_child(launcher_home)
	if covered: move_child(launcher_home,preauth_login_screen.get_index())
	await launcher_home.constructed
	# Finish the dashboard layout in its own frame before binding the account.
	await get_tree().process_frame

# Only paint the static home page during a remembered Windows login.
# Failure discards the entire view, including any queued Play request.
func _restore_home(boot: Boot, expected: String) -> String:
	await _prepare_home()
	launcher_home.show()
	launcher_home.show_sign_in(expected)
	var account:=await boot.finish()
	if account in Auth.ACCOUNTS and account==expected:
		return account
	boot.retire()
	remove_child(launcher_home)
	launcher_home.queue_free()
	launcher_home=null
	return ""

func _ready() -> void:
	OS.set_environment("NR_CUDA_MODE", "off")
	# Older installed builds still read this flag when launched directly.
	OS.set_environment("ECS_APARTMENTS", "1")
	var args := OS.get_cmdline_user_args()
	var helper_index := args.find("--apply-launcher-update")
	if helper_index>=0:
		var result := SelfUpdate.apply(args[helper_index+1]) if args.size()>helper_index+1 else 1
		get_tree().quit(result)
		return
	theme=Style.make_theme()
	get_window().min_size = Vector2i(960,540)
	get_window().title=U.PRODUCT_NAME+" — Вход в лаунчер · "+_self_product_version()
	account_release_info=ReleaseInfo.new()
	add_child(account_release_info)
	account_release_info.main_checked.connect(_refresh_stable_available)
	var boot:=get_node_or_null("/root/LauncherBoot") as Boot
	var expected:="" if boot==null else boot.expected
	var account:="" if expected.is_empty() else await _restore_home(boot,expected)
	var login_screen: Login
	if account.is_empty():
		login_screen=Login.new()
		preauth_login_screen=login_screen
		login_screen.release_info=account_release_info
		login_screen.staged=true
		login_screen.process_mode=Node.PROCESS_MODE_DISABLED
		add_child(login_screen)
		await login_screen.constructed
		login_screen.process_mode=Node.PROCESS_MODE_INHERIT
		login_screen.manual_update_requested.connect(_manual_preauth_update)
		if not expected.is_empty():
			login_screen.restore_attempted=true
			login_screen._restore_failed()
	if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in args and DisplayServer.get_name()!="headless":
		account_release_info.start_live()
	# A replacement launcher acknowledges its own boot independently of account
	# entry. This never grants a session or starts game traffic.
	var boot_token_index := args.find("--confirm-launcher-update")
	if boot_token_index>=0 and args.size()>boot_token_index+1:
		var token:=args[boot_token_index+1]
		_restore_self_view(token,login_screen)
		await get_tree().process_frame
		if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
		SelfUpdate.confirm(token)
		if FileAccess.file_exists(SelfUpdate.confirmation(token)):
			SelfUpdate.clear_failed()
			login_screen.set_launcher_status("Лаунчер успешно обновлён",Color("55d578"))
			if DisplayServer.get_name()!="headless":
				login_screen.modulate.a=0.72
				login_screen.create_tween().tween_property(login_screen,"modulate:a",1.0,0.22)
	_init_network()
	# Editor-only existing fixture/preview paths cannot bypass an exported build.
	var editor_fixture := OS.has_feature("editor") and OS.has_environment("NR_LAUNCHER_TEST")
	var editor_preview := OS.has_feature("editor") and "--preview" in args
	if editor_preview:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://login-preview.png")
	if editor_fixture or editor_preview:
		account="demon2"
	elif DisplayServer.get_name()=="headless" and OS.has_environment("NR_LAUNCHER_TEST") and "--play-installed" in args and OS.has_environment("NR_LAUNCHER_LOGIN_PASSWORD"):
		# Exported integration fixture must authenticate against its own local
		# verifier, not a bypass flag. Never log the supplied password.
		var fixture_password := OS.get_environment("NR_LAUNCHER_LOGIN_PASSWORD")
		OS.unset_environment("NR_LAUNCHER_LOGIN_PASSWORD")
		if Auth.verify("demon2",fixture_password): account="demon2"
	if account.is_empty():
		preauth_open=true
		# Do not auto-restore in the isolated CI/headless and preview paths.
		if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in args and DisplayServer.get_name()!="headless":
			login_screen.restore_session.call_deferred()
		if _self_supported() and not OS.has_environment("NR_LAUNCHER_TEST") and DisplayServer.get_name()!="headless":
			login_screen.set_manual_update_enabled(true)
			preauth_timer=Timer.new()
			preauth_timer.wait_time=float(SELF_CHECK_INTERVAL_MS)/1000.0
			preauth_timer.timeout.connect(_preauth_check.bind(login_screen))
			add_child(preauth_timer)
			preauth_timer.start()
			_preauth_check.call_deferred(login_screen)
		else:
			login_screen.set_launcher_status("Автообновление доступно в Windows EXE")
		account=await login_screen.authenticated
		preauth_open=false
		if is_instance_valid(preauth_timer): preauth_timer.stop()
	if not account in Auth.ACCOUNTS: return
	_practice_login = account=="demon2" and not OS.has_feature("editor") and not OS.has_environment("NR_LAUNCHER_TEST") and DisplayServer.get_name()!="headless" and "--preview" not in args
	var remember_failed:=false
	if is_instance_valid(preauth_timer): preauth_timer.queue_free()
	# Read and validate potentially large local patch indices in parallel
	# with the static dashboard. The remembered Play queue stays live until
	# the real controller can take over, even on a slow disk.
	U.active_account=account
	_account_worker=Thread.new()
	if _account_worker.start(Startup.read_account)!=OK: _account_worker=null
	if is_instance_valid(login_screen):
		# Keep the last complete screen visible during the handover. No login
		# actions or account-specific dashboard events may run in this gap.
		login_screen.process_mode=Node.PROCESS_MODE_DISABLED
		await get_tree().process_frame
		await _prepare_home()
		remember_failed=login_screen.remember_failed
		preauth_login_screen=null
	while _account_worker!=null and _account_worker.is_alive(): await get_tree().process_frame
	var data: Dictionary=_account_worker.wait_to_finish() if _account_worker!=null else Startup.read_account()
	_account_worker=null
	if data.is_empty():
		OS.alert("Не удалось создать каталог аккаунта.","Ошибка доступа")
		get_tree().quit(1)
		return
	if not is_instance_valid(login_screen): _early_play=launcher_home.finish_sign_in()
	get_window().title=U.PRODUCT_NAME+" — "+account+" · "+_self_product_version()
	if OS.has_environment("NR_LAUNCHER_TEST"): print("LAUNCHER DIAGNOSTICS data=",OS.get_user_data_dir()," root=",U.root()," args=",args)
	# U.installed() already checked this exact index in read_account().
	_local=data.installed
	local_display_ok=not _local.is_empty()
	news_cache=data.news
	pending_patch=data.pending
	settings=data.settings
	var legacy_mode := settings.erase("compute_mode")
	var legacy_apartments := settings.erase("apartments")
	auto_update = account in U.STABLE_ACCOUNTS or bool(settings.get("auto_check",true))
	auto_self = true # Launcher security/compatibility updates are mandatory.
	pinned_commit = str(settings.get("pinned_commit",""))
	# Ignore old local pins without touching another account’s settings.
	if U.active_account in ["artem666","soul"]: pinned_commit=""
	build()
	if legacy_mode or legacy_apartments: _save_settings()
	refresh()
	if is_instance_valid(login_screen):
		launcher_home.show()
		launcher_home.process_mode=Node.PROCESS_MODE_INHERIT
		remove_child(login_screen)
		login_screen.queue_free()
	dashboard_ready.emit()
	if remember_failed:
		status.text="Вход выполнен · не удалось сохранить данные входа"
	if data.migrate:
		await migrate_installation()
	if not _early_play and "--play-installed" not in args and "--preview" not in args:
		launch_controller.prepare_installed()
	var confirm_index := args.find("--confirm-launcher-update")
	if confirm_index>=0 and args.size()>confirm_index+1:
		if FileAccess.file_exists(SelfUpdate.confirmation(args[confirm_index+1])):
			settings.erase("self_failed_number")
			_save_settings()
			status.text = "Лаунчер обновлён"
	# Upgrading the launcher alone must also retire accumulated game copies.
	_prune_game_versions.call_deferred()
	# The login probe still owns the shared HTTP/curl clients. Keep exclusive
	# operations locked, but let the player open tabs and launch verified
	# local files immediately, even when the network is down.
	var finishing_probe := preauth_busy
	if finishing_probe:
		busy=true
		checking_remote=true
		refresh()
	if "--play-installed" in args:
		await get_tree().process_frame
		play.pressed.emit()
	elif _early_play:
		_early_play=false
		if not play.disabled: play.pressed.emit()
	if finishing_probe:
		while preauth_busy: await get_tree().process_frame
		checking_remote=false
		busy=false
		refresh()
	if "--play-installed" in args: return
	if "--preview" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://launcher-preview.png")
		get_tree().quit()
	else:
		var timer := Timer.new()
		timer.wait_time = GAME_CHECK_SECONDS
		timer.timeout.connect(periodic_check)
		add_child(timer)
		if not OS.has_environment("NR_LAUNCHER_TEST"):
			timer.start()
			periodic_check.call_deferred()

func _release_base() -> String:
	return U.BASE

func _asset_url(m: Dictionary, name: String) -> String:
	return _release_base() + "download/nr-game-" + str(m["commit"]) + "/" + U.asset_name(m,name)

func _open_external(path: String) -> int:
	return OS.shell_open(path)

# With a supervisor we track its PID. Without one Godot owns the game process.
func _launch_task(manifest: Dictionary, direct: bool) -> Callable:
	launch_session=""
	if not direct and OS.get_name()=="Windows":
		launch_session=ProjectSettings.globalize_path("user://launch_sessions/"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec()))
	native_game_pid=-1
	# Capture all scene/display inputs on the main thread. Native process
	# creation may block on Windows security scanning or a slow drive.
	var practice_pid: int = OS.get_process_id() if _practice_login and U.active_account=="demon2" else 0
	var compatibility := _use_opengl()
	log_download("Графика игры: "+("OpenGL" if compatibility else "по умолчанию"))
	var boot:=get_node_or_null("/root/LauncherBoot") as Boot
	var standby:={} if boot==null or launch_session.is_empty() else boot.claim()
	return Callable(WindowsGameProcess,"prepare_launch").bind(manifest,ProjectSettings.globalize_path(GAME_LOG),DisplayServer.get_name()=="headless",launch_session,practice_pid,compatibility,standby)

func _start_game(prepared: Dictionary) -> int:
	if prepared.get("verdict")!="ok": return -1
	if not prepared.process.is_empty():
		var supervisor_pid:=WindowsGameProcess.start(prepared.process,prepared.get("resume",false))
		if supervisor_pid>0: return supervisor_pid
		# Never retry an ambiguous approval: a child could already exist.
		WindowsGameProcess.cleanup(launch_session)
		launch_session=""
		log_download("Запуск: не удалось передать подтверждение посреднику")
		return -1
	WindowsGameProcess.cleanup(launch_session)
	launch_session=""
	if OS.get_name()!="Windows" or not prepared.has("fallback_args"): return -1
	if OS.get_environment("NR_CUDA_MODE")!="off":
		log_download("Запуск: не удалось подтвердить режим CPU")
		return -1
	var args: PackedStringArray=prepared.fallback_args.duplicate()
	if prepared.get("resume",false): args.append_array(["--","--ecs-continue-last"])
	log_download("Запуск: посредник Windows недоступен · прямой запуск проверенной игры в режиме CPU")
	# Windows may hold the game log open until exit. Match the private
	# startup report to the exact PID returned by Godot, as the worker does.
	direct_health=ProjectSettings.globalize_path("user://direct-%d-%d.health"%[OS.get_process_id(),Time.get_ticks_usec()])
	launch_worker=Thread.new()
	var err:=launch_worker.start(Callable(WindowsGameProcess,"create_tracked").bind(prepared.path,args,direct_health))
	if err!=OK:
		launch_worker=null
		direct_health=""
		log_download("Запуск: ошибка создания потока запуска %d"%err)
		return -1
	while launch_worker.is_alive(): await get_tree().process_frame
	var pid:=int(launch_worker.wait_to_finish())
	launch_worker=null
	if pid<=0:
		direct_health=""
		log_download("Запуск: OS.create_process вернул %d · %s"%[pid,prepared.path])
	return pid

func _read_native_start() -> void:
	if launch_session.is_empty(): return
	if native_game_pid<=0:
		var record := WindowsGameProcess.read(launch_session+".started")
		if int(record.get("pid",-1))>0:
			native_game_pid=int(record["pid"])
			log_download("Запуск: Windows создала игру PID %d (посредник %d)"%[native_game_pid,game_pid])
			if not game_ready and not launch_cancelled and not _slow_launch():
				details.text="Ожидание меню · PID %d"%native_game_pid
	if launch_cancelled:
		var reply := WindowsGameProcess.read(launch_session+".reply")
		if not reply.is_empty():
			launch_cancelled=false
			if bool(reply.get("ready",false)):
				# The supervisor has independently confirmed the exact child.
				_mark_game_ready("supervisor-cancel-reply")
			else:
				status.text="Не удалось остановить запуск"
				details.text=str(reply.get("error","Неизвестная ошибка"))
			log_download("Запуск: ответ посредника на отмену "+JSON.stringify(reply))
			refresh()

func _game_running() -> bool:
	return launching or direct_game_open or game_pid>0

func _use_opengl() -> bool:
	return settings.get("game_renderer")=="gl_compatibility"

func _save_settings() -> bool:
	settings["auto_check"] = auto_update
	settings["auto_self"] = auto_self
	settings["pinned_commit"] = pinned_commit
	settings.erase("compute_mode")
	if not U.atomic_write(U.account_path("settings.json"),settings):
		status.text = "Настройки не сохранены на диск"
		return false
	return true

func switch_account() -> void:
	if busy or _game_running() or manual_self_pending or patch_self_probe_running: return
	if not Remember.clear():
		status.text="Не удалось удалить сохранённый вход · повторите попытку"
		return
	var args := PackedStringArray()
	if OS.has_feature("editor"): args=PackedStringArray(["--path",ProjectSettings.globalize_path("res://")])
	if OS.create_process(OS.get_executable_path(),args)<=0:
		status.text="Не удалось открыть вход в аккаунт"
		return
	get_tree().quit()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and selected_tab!=0:
		show_tab(0)
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if _account_worker!=null: _account_worker.wait_to_finish()
	launch_controller.discard_preparation()
	if launch_worker!=null and launch_worker.is_started():
		var pending: Variant=launch_worker.wait_to_finish()
		if pending is Dictionary: WindowsGameProcess.discard(pending.get("process",{}))
	if migration_worker!=null and migration_worker.is_started(): migration_worker.wait_to_finish()
	if disk_worker!=null and disk_worker.is_started(): disk_worker.wait_to_finish()
	if storage_worker!=null and storage_worker.is_started(): storage_worker.wait_to_finish()
	if playtime_worker!=null and playtime_worker.is_started(): playtime_worker.wait_to_finish()

func resume_updates() -> void:
	if busy or _game_running():
		status.text = "Сначала заверши загрузку или закрой игру"
		return
	pinned_commit = ""
	_save_settings()
	refresh()
	check_remote()

# Read only tiny, committed career summaries; never load the world archive.
func poll_career_rank() -> void:
	if not is_instance_valid(career_elo_label): return
	var now := Time.get_ticks_msec()
	if now<career_refresh_at_ms: return
	career_refresh_at_ms=now+2000
	var latest: Dictionary={}
	var folder:=game_data_path().path_join("careers")
	var has_slot:=false
	for slot in range(1,4):
		var primary:=folder.path_join("career_%d.json"%slot)
		var summary:=primary+".launcher-profile.json"
		if not FileAccess.file_exists(primary): continue
		has_slot=true
		if not FileAccess.file_exists(summary): continue
		var f:=FileAccess.open(summary,FileAccess.READ)
		if f==null: continue
		if f.get_length()>8192:
			f.close()
			continue
		var parsed: Variant=JSON.parse_string(f.get_as_text())
		f.close()
		if not parsed is Dictionary or int(parsed.get("version",0))!=1: continue
		if not (parsed.get("elo") is int or parsed.get("elo") is float): continue
		var elo:=int(parsed["elo"])
		if elo<0: continue
		if int(parsed.get("modified",-1))!=FileAccess.get_modified_time(primary): continue
		# Query metadata only. Opening a large save just to verify its size can
		# stall the dashboard while the OS scans or syncs the file.
		var length:=FileAccess.get_size(primary)
		if length<0 or length!=int(parsed.get("bytes",-1)): continue
		if latest.is_empty() or int(parsed.get("saved_ms",0))>int(latest.get("saved_ms",0)):
			latest=parsed
	launcher_home.refs.ContinueCareer.visible=has_slot
	if latest.is_empty():
		career_rank_icon.hide()
		career_rank_level=-1
		launcher_home.set_career_layout(false)
		career_elo_label.text="Нет рейтинга"
		career_rank_label.text="После сохранения игры"
		career_rank_label.tooltip_text="Рейтинг появится после сохранения игры"
		return
	var elo:=int(latest["elo"])
	var rank:=career_level(elo)
	if rank!=career_rank_level:
		career_rank_icon.texture=load("res://faceit_levels/%d.svg"%rank) as Texture2D
		career_rank_level=rank
	career_rank_icon.visible=career_rank_icon.texture!=null
	launcher_home.set_career_layout(career_rank_icon.visible)
	career_elo_label.text="%d ELO"%elo
	career_rank_label.text="%s  ·  Ур. %d"%[str(latest.get("name","")),rank]
	career_rank_label.tooltip_text=career_rank_label.text

func poll_playtime() -> void:
	if not is_instance_valid(playtime_label): return
	if playtime_worker!=null:
		if playtime_worker.is_alive(): return
		var total: int=playtime_worker.wait_to_finish()
		playtime_worker=null
		playtime_label.text=Playtime.caption(total)
	var now := Time.get_ticks_msec()
	if now<playtime_next_ms: return
	playtime_next_ms=now+5000
	playtime_worker=Thread.new()
	if playtime_worker.start(Callable(Playtime,"total_across").bind(Playtime.directories(game_data_path())))!=OK:
		playtime_worker=null

func smooth_progress(target: float, delta: float) -> void:
	# The percentage is measured, not animated. Regressions/retries reset the
	# fill immediately; a successful transfer never displays a fake 100%.
	if target<=progress.value or target>=100.0:
		progress.value=target
	else:
		progress.value=lerpf(progress.value,target,1.0-exp(-maxf(delta,0.0)*14.0))
		if target-progress.value<0.05: progress.value=target

func _process(_delta: float) -> void:
	poll_playtime()
	poll_career_rank()
	if not is_instance_valid(transfer_hint): return
	var show_eta := selected_tab==0 and downloading
	if transfer_hint.visible!=show_eta: transfer_hint.visible=show_eta
	if status.tooltip_text!=status.text: status.tooltip_text=status.text
	if not downloading and details.tooltip_text!=details.text: details.tooltip_text=details.text
	if downloading:
		var received := 0
		if not curl_download_path.is_empty():
			received = disk_bytes(curl_download_path)
		elif range_jobs.is_empty():
			received = http.get_downloaded_bytes()
		if not range_jobs.is_empty():
			for job in range_jobs:
				var request: HTTPRequest = job["request"]
				if job["ok"]: received += int(job["size"])
				elif is_instance_valid(request): received += request.get_downloaded_bytes()
		var amount := mini(download_total,download_done + received)
		var ratio := float(amount)*100.0/maxi(1,download_total)
		smooth_progress(ratio,_delta)
		percent.text = "%d%%" % ratio
		var now := Time.get_ticks_msec()
		if speed_sample_ms==0 or amount<speed_sample_bytes:
			speed_sample_ms = now
			speed_sample_bytes = amount
			speed_mbps = 0.0
		elif now-speed_sample_ms>=1000:
			var instant := float(amount-speed_sample_bytes)*1000.0/float(now-speed_sample_ms)/1048576.0
			speed_mbps = instant if speed_mbps==0.0 else lerpf(speed_mbps,instant,0.65)
			speed_sample_ms = now
			speed_sample_bytes = amount
		var rate := "%.1f МБ/с" % speed_mbps
		if not range_jobs.is_empty() and speed_mbps<0.1:
			var bps := roundi(speed_mbps*1048576.0)
			if bps>=1024: rate="%.1f КБ/с" % (float(bps)/1024.0)
			elif bps>0: rate="%d Б/с" % bps
			else: rate="—"
		details.text = "%.1f / %.1f МБ  ·  %s" % [float(amount)/1048576.0,float(download_total)/1048576.0,rate]
		var seconds_left := ceili(float(maxi(0,download_total-amount))/1048576.0/speed_mbps) if speed_mbps>0.01 else -1
		var eta := "Осталось ~%d:%02d"%[floori(float(seconds_left)/60.0),seconds_left%60] if seconds_left>=0 else ("Ожидание данных…" if not range_jobs.is_empty() else "Подключение…")
		if seconds_left<0 and not range_jobs.is_empty() and speed_mbps>=0.5/1048576.0:
			eta="Загрузка фрагментов…"
		if transfer_hint.text!=eta: transfer_hint.text=eta
		details.tooltip_text=details.text+" · "+eta
	if game_pid>0:
		var now := Time.get_ticks_msec()
		var poll_interval := 500 if _slow_launch() else (20 if now-launch_started_ms<2000 else 60)
		if now-launch_poll_ms>=poll_interval and (not game_ready or launch_cancelled):
			launch_poll_ms=now
			_read_native_start()
			if not game_ready and _launch_ready():
				var ready_source := str(WindowsGameProcess.read(launch_session+".ready").get("source","game-log")) if not launch_session.is_empty() else "game-log"
				if not direct_health.is_empty() and FileAccess.file_exists(direct_health): ready_source="direct-health"
				_mark_game_ready(ready_source)
			elif _slow_launch():
				status.text="Игра ещё загружается…"
				details.text="Если окна нет — отмени запуск"
				details.tooltip_text="Проверь, появилось ли окно игры. Можно остановить зависший запуск и попробовать снова."
				_refresh_launch_recovery()
		# OS.kill() reaps a directly launched Unix child synchronously. Do not
		# poll that PID again after an acknowledged cancellation. Windows uses
		# the native supervisor and must still wait for its exit record.
		var direct_cancelled := launch_cancelled and launch_session.is_empty()
		if direct_cancelled or not OS.is_process_running(game_pid):
			# Poll native acknowledgement even if a short-lived supervisor
			# exited between two normal polling ticks.
			_read_native_start()
			var was_ready := game_ready
			var was_cancelled := launch_cancelled
			var supervised := not launch_session.is_empty()
			if not direct_health.is_empty():
				DirAccess.remove_absolute(direct_health)
				direct_health=""
			var end_record := WindowsGameProcess.read(launch_session+".ended") if supervised else {}
			if supervised:
				was_cancelled=bool(end_record.get("cancelled",false))
				log_download("Запуск: Windows завершила игру "+JSON.stringify(end_record))
				WindowsGameProcess.cleanup(launch_session)
				launch_session=""
			# Do not query an already reaped Unix child after explicit cancellation.
			var failure := str(end_record.get("error",""))
			var exit_value: Variant=end_record.get("code")
			var code := int(exit_value) if exit_value is int or exit_value is float else (-1 if supervised else 0)
			if supervised:
				if end_record.is_empty(): failure="Посредник завершился без отчёта о процессе игры"
				if not failure.is_empty() or not end_record.has("code"): code=-1
			elif not was_cancelled:
				code=OS.get_process_exit_code(game_pid)
			log_download("Запуск: процесс %d завершился · код=%d · MENU READY=%s · отменён=%s"%[game_pid,code,str(was_ready),str(was_cancelled)])
			game_pid=-1
			native_game_pid=-1
			game_ready=false
			launch_cancelled=false
			direct_launch_offered=not was_cancelled and not was_ready and not _has_cuda_payload()
			status.text="Запуск отменён · можно повторить" if was_cancelled else ("Игра закрыта · готов к запуску" if was_ready and code==0 else "Игра завершилась с ошибкой" if was_ready else "Игра закрылась до главного меню")
			details.text="Можно играть без обновления" if was_cancelled or (was_ready and code==0) else (failure if not failure.is_empty() else "Код %d · нажми «Логи»"%code)
			if not was_cancelled and not was_ready and not _use_opengl():
				details.text="Если игра не открывается, включи «Совместимость (OpenGL)» в настройках"
			details.tooltip_text=details.text
			refresh()
			if not was_cancelled and (not was_ready or code!=0):
				show_download_log()
			elif was_ready and not was_cancelled:
				_prune_game_versions.call_deferred()

func _init_network() -> void:
	startup_controller._init_network()

func _manual_preauth_update() -> void:
	await startup_controller._manual_preauth_update()

func _restore_self_view(token: String, screen: Login) -> void:
	startup_controller._restore_self_view(token, screen)

func _preauth_check(screen: Login, manual: bool=false) -> void:
	await startup_controller._preauth_check(screen, manual)

func migrate_installation() -> void:
	await startup_controller.migrate_installation()

func _self_supported() -> bool:
	return startup_controller._self_supported()

func _self_number() -> int:
	return startup_controller._self_number()

func _self_product_version() -> String:
	return startup_controller._self_product_version()

func _self_target() -> String:
	return startup_controller._self_target()

func _handoff_self(target: String, token: String, manifest: Dictionary) -> bool:
	return startup_controller._handoff_self(target, token, manifest)

func _refresh_stable_available() -> void:
	releases_controller._refresh_stable_available()

func periodic_check() -> void:
	await releases_controller.periodic_check()

func probe_self_during_patch() -> void:
	await releases_controller.probe_self_during_patch()

func style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	return widgets_controller.style(bg, border, radius)

func panel(r: Rect2, bg: String = "111b2b", border: String = "283a51", parent: Node = self) -> Panel:
	return widgets_controller.panel(r, bg, border, parent)

func label(text: String, r: Rect2, size_px: int = 18, color: Color = WHITE, bold: bool = false, parent: Node = self) -> Label:
	return widgets_controller.label(text, r, size_px, color, bold, parent)

func button(text: String, r: Rect2, action: Callable, accent: bool = false, parent: Node = self) -> Button:
	return widgets_controller.button(text, r, action, accent, parent)

func save_shortcut(r: Rect2, node_name: String, parent: Node = self) -> Button:
	return widgets_controller.save_shortcut(r, node_name, parent)

func save_secondary(text: String, r: Rect2, node_name: String, glyph: Texture2D, action: Callable, parent: Node) -> Button:
	return widgets_controller.save_secondary(text, r, node_name, glyph, action, parent)

func copy_save_path() -> void:
	widgets_controller.copy_save_path()

func refresh_save_controls() -> void:
	widgets_controller.refresh_save_controls()

func animate_button(b: Button, tint: Color) -> void:
	widgets_controller.animate_button(b, tint)

func animate_page(page: Control) -> void:
	widgets_controller.animate_page(page)

func set_button_icon(b: Button, glyph: Texture2D, width_px: int=20) -> void:
	widgets_controller.set_button_icon(b, glyph, width_px)

func build() -> void:
	home_controller.build()

func _release_row(caption: Label, date: Label, data: Dictionary, present: bool, missing: String) -> void:
	home_controller._release_row(caption, date, data, present, missing)

func show_tab(tab: int) -> void:
	home_controller.show_tab(tab)

func _refresh_service_state() -> void:
	home_controller._refresh_service_state()

func news_source() -> Dictionary:
	return home_controller.news_source()

func render_news() -> void:
	home_controller.render_news()

func change_news_page(delta: int) -> void:
	home_controller.change_news_page(delta)

func animate_news_cards() -> void:
	home_controller.animate_news_cards()

func game_data_path() -> String:
	return storage_controller.game_data_path()

func _other_game_data_path() -> String:
	return storage_controller._other_game_data_path()

func backup_path() -> String:
	return storage_controller.backup_path()

func run_disk(task: Callable) -> Variant:
	return await storage_controller.run_disk(task)

func backup_career(reason: String) -> bool:
	return await storage_controller.backup_career(reason)

func manual_backup() -> void:
	await storage_controller.manual_backup()

func show_storage(target: Label) -> void:
	await storage_controller.show_storage(target)

func open_link(path: String) -> void:
	storage_controller.open_link(path)

func open_folder(path: String) -> void:
	storage_controller.open_folder(path)

func open_save_folder() -> void:
	storage_controller.open_save_folder()

func open_screenshots() -> void:
	storage_controller.open_screenshots()

func capture_launcher() -> void:
	await storage_controller.capture_launcher()

func _has_cuda_payload() -> bool:
	return dashboard_controller._has_cuda_payload()

func update_available() -> bool:
	return dashboard_controller.update_available()

func refresh_settings_summary() -> void:
	dashboard_controller.refresh_settings_summary()

func refresh_hero_state(installed_ok: bool, remote_ok: bool, same_build: bool) -> void:
	dashboard_controller.refresh_hero_state(installed_ok, remote_ok, same_build)

func refresh() -> void:
	dashboard_controller.refresh()

func self_available() -> bool:
	return updates_controller.self_available()

func _fresh_self_pointer() -> String:
	return updates_controller._fresh_self_pointer()

func check_self(manual: bool = false) -> bool:
	return await updates_controller.check_self(manual)

func self_action() -> void:
	await updates_controller.self_action()

func install_self(automatic: bool = false) -> bool:
	return await updates_controller.install_self(automatic)

func _same_stable_release(m: Dictionary, approved: Dictionary) -> bool:
	return updates_controller._same_stable_release(m, approved)

func check_remote(force_channel: bool=false) -> bool:
	return await updates_controller.check_remote(force_channel)

func request_patch_pause() -> void:
	updates_controller.request_patch_pause()

func pause_patch() -> bool:
	return updates_controller.pause_patch()

func update_game() -> void:
	await updates_controller.update_game()

func discard_pending() -> void:
	await updates_controller.discard_pending()

func cleanup_abandoned_patch(manifest: Dictionary) -> void:
	updates_controller.cleanup_abandoned_patch(manifest)

func log_download(message: String) -> void:
	downloads_controller.log_download(message)

func dialog_theme() -> Theme:
	return downloads_controller.dialog_theme()

func show_download_log() -> void:
	downloads_controller.show_download_log()

func transfer_error(result: int, code: int) -> String:
	return downloads_controller.transfer_error(result, code)

func disk_bytes(path: String) -> int:
	return downloads_controller.disk_bytes(path)

func report_download_error(message: String) -> void:
	downloads_controller.report_download_error(message)

func manifest_godot(url: String) -> Array:
	return await downloads_controller.manifest_godot(url)

func manifest_native(url: String) -> Array:
	return await downloads_controller.manifest_native(url)

func request_manifest(url: String, label_text: String) -> Array:
	return await downloads_controller.request_manifest(url, label_text)

func curl_fallback(url: String, path: String, size: int, digest: String) -> bool:
	return await downloads_controller.curl_fallback(url, path, size, digest)

func native_patch_range(job: Dictionary, url: String, total: int) -> bool:
	return await downloads_controller.native_patch_range(job, url, total)

func file_matches(path: String, size: int, digest: String) -> bool:
	return transfers_controller.file_matches(path, size, digest)

func range_header_ok(headers: PackedStringArray, first: int, last: int, size: int) -> bool:
	return transfers_controller.range_header_ok(headers, first, last, size)

func stall_limit_ms() -> int:
	return transfers_controller.stall_limit_ms()

func start_range(job: Dictionary, url: String, size: int) -> void:
	transfers_controller.start_range(job, url, size)

func download_ranges(url: String, path: String, size: int) -> bool:
	return await transfers_controller.download_ranges(url, path, size)

func await_transfer(url: String) -> Array:
	return await transfers_controller.await_transfer(url)

func download_self_asset(url: String, path: String, size: int, digest: String) -> bool:
	return await transfers_controller.download_self_asset(url, path, size, digest)

func _slow_launch() -> bool:
	return launch_controller._slow_launch()

func _refresh_launch_recovery() -> void:
	launch_controller._refresh_launch_recovery()

func launch_recovery() -> void:
	launch_controller.launch_recovery()

func _mark_game_ready(ready_source: String) -> void:
	launch_controller._mark_game_ready(ready_source)

func _launch_ready() -> bool:
	return launch_controller._launch_ready()

func launch_installed(force_direct: bool=false,resume: bool=false) -> void:
	await launch_controller.launch_installed(force_direct,resume)

func repair_files() -> void:
	await install_controller.repair_files()

func _prune_game_versions(activated: bool=false) -> void:
	install_controller._prune_game_versions(activated)

func install(m: Dictionary, restoring: bool=false) -> bool:
	return await install_controller.install(m, restoring)

func finish_install(m: Dictionary) -> bool:
	return await install_controller.finish_install(m)

func patch_failed(message: String) -> bool:
	return install_controller.patch_failed(message)

func rollback() -> void:
	await install_controller.rollback()

func install_incremental(m: Dictionary, folder: String) -> bool:
	return await incremental_controller.install_incremental(m, folder)
