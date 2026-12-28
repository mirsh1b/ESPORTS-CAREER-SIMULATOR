extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# Only run after authentication. The active account is fixed for the lifetime
# of this launcher process. No node is accessed from the worker.
static func read_account() -> Dictionary:
	if State.U.active_account in State.U.STABLE_ACCOUNTS:
		if DirAccess.make_dir_recursive_absolute(State.U.root())!=OK or DirAccess.make_dir_recursive_absolute(State.U.account_path(""))!=OK:
			return {}
	var installed:=State.U.installed()
	var pending:=State.U.read(State.U.state_path("pending-update.json"))
	if not State.U.valid(pending) or not pending.has("patch_chunks") or pending.get("commit")==installed.get("commit"):
		pending={}
	return {
		"installed":installed,
		"pending":pending,
		"news":State.News.snapshot(State.U.read(State.U.account_path("release-news.json"))),
		"settings":State.U.read(State.U.account_path("settings.json")),
		"migrate":State.U.migration_needed()
	}

func _init_network() -> void:
	scene.http=HTTPRequest.new()
	scene.http.use_threads=true
	scene.http.download_chunk_size=262144
	scene.http.timeout=20.0
	scene.add_child(scene.http)
	scene.native_http=State.NativeHTTP.new()
	scene.add_child(scene.native_http)

# Before login only the launcher pointer and its own immutable EXE can be
# fetched here. No game settings, manifest, migration or installer are touched.
func _manual_preauth_update() -> void:
	if is_instance_valid(scene.preauth_login_screen):
		await _preauth_check(scene.preauth_login_screen,true)

func _capture_self_view(account: String="") -> Dictionary:
	if DisplayServer.get_name()=="headless": return {}
	var window:=scene.get_window()
	return {"x":window.position.x,"y":window.position.y,"w":window.size.x,"h":window.size.y,"maximized":window.mode==Window.MODE_MAXIMIZED,"login":account if account in State.Auth.ACCOUNTS else ""}

func _restore_self_view(token: String, screen: State.Login) -> void:
	if not State.U.hex(token,32) or DisplayServer.get_name()=="headless": return
	var job:=State.U.read(State.SelfUpdate.job_path(token))
	var view: Variant=job.get("view",{})
	if not view is Dictionary or view.is_empty(): return
	var window:=scene.get_window()
	var saved:=Vector2i(int(view.get("x",window.position.x)),int(view.get("y",window.position.y)))
	var requested:=Vector2i(int(view.get("w",window.size.x)),int(view.get("h",window.size.y)))
	# Restore on a currently connected monitor; clamp if display setup changed.
	var monitor:=window.current_screen
	for i in range(DisplayServer.get_screen_count()):
		if DisplayServer.screen_get_usable_rect(i).has_point(saved):
			monitor=i
			break
	var area:=DisplayServer.screen_get_usable_rect(monitor)
	if area.size.x>0 and area.size.y>0:
		var width:=clampi(requested.x,mini(960,area.size.x),area.size.x)
		var height:=clampi(requested.y,mini(540,area.size.y),area.size.y)
		window.size=Vector2i(width,height)
		window.position=Vector2i(clampi(saved.x,area.position.x,area.end.x-width),clampi(saved.y,area.position.y,area.end.y-height))
		if bool(view.get("maximized",false)): window.mode=Window.MODE_MAXIMIZED
	screen.restore_login(str(view.get("login","")))

func _preauth_check(screen: State.Login, manual: bool=false) -> void:
	if not scene.preauth_open or scene.preauth_busy or not is_instance_valid(screen) or not _self_supported(): return
	scene.preauth_busy=true
	screen.set_manual_update_enabled(false)
	scene.last_self_check_ms=Time.get_ticks_msec()
	screen.set_launcher_status("Проверка обновлений лаунчера…")
	if not scene.self_cleanup_done:
		scene.self_cleanup_done=true
		await scene.run_disk(Callable(State.SelfCleanup,"prune").bind(_self_target(),_self_number()))
		if not scene.preauth_open:
			scene.preauth_busy=false
			scene.last_self_check_ms=-State.SELF_CHECK_INTERVAL_MS
			return
	var response: Array=await scene.request_manifest(scene._release_base()+State.SelfUpdate.POINTER+"?ftl_check=%d"%int(Time.get_unix_time_from_system()*1000.0),"Проверка лаунчера до входа")
	var candidate: Variant={}
	if int(response[0])==HTTPRequest.RESULT_SUCCESS and int(response[1])==200:
		candidate=JSON.parse_string(response[3].get_string_from_utf8())
	if not scene.preauth_open:
		scene.preauth_busy=false
		# Recheck a newer build under the authenticated install guards.
		# An up-to-date response already satisfies this polling interval.
		if not State.SelfUpdate.valid(candidate) or int(candidate["number"])>_self_number():
			scene.last_self_check_ms=-State.SELF_CHECK_INTERVAL_MS
		return
	if not State.SelfUpdate.valid(candidate):
		screen.set_launcher_status("Нет связи · повторная проверка автоматически")
	elif int(candidate["number"])<=_self_number():
		screen.set_launcher_status("Лаунчер актуален · проверка каждые 5 сек.",Color("55d578"))
	elif int(candidate["number"])==State.SelfUpdate.failed_number() and not manual:
		screen.set_launcher_status("Сбой запуска · ждём новую сборку или ручную проверку",Color("ffb07e"))
	elif Time.get_ticks_msec()<scene.self_retry_at_ms and not manual:
		screen.set_launcher_status("Сбой обновления · повтор после паузы",Color("ffb07e"))
	elif screen.lock_for_launcher_update():
		var manifest: Dictionary=candidate
		var success:=await _preauth_install(screen,manifest)
		if success: return
		scene.self_retry_at_ms=Time.get_ticks_msec()+State.AUTO_INSTALL_RETRY_MS
		screen.unlock_launcher_update()
		screen.set_launcher_status("Не удалось обновить · повтор автоматически",Color("ffb07e"))
	else:
		# Password verification owns the form briefly; do not interrupt it.
		scene.last_self_check_ms=-State.SELF_CHECK_INTERVAL_MS
		screen.set_launcher_status("Новая сборка найдена · обновление после проверки входа")
	scene.preauth_busy=false
	screen.set_manual_update_enabled(true)

func _preauth_install(screen: State.Login, manifest: Dictionary) -> bool:
	var target:=_self_target()
	var token:=State.SelfUpdate.make_token()
	var part:=State.SelfUpdate.staged(target,token)
	var size:=int(manifest["size"])
	var digest:=str(manifest["sha256"])
	var url:=State.SelfUpdate.asset(scene._release_base(),manifest)
	screen.set_launcher_status("Загрузка лаунчера · сборка №%d"%int(manifest["number"]),State.ACCENT)
	# Use the raw immutable EXE and verify the full manifest checksum. The
	# pre-login path deliberately avoids the game progress and patch machinery.
	scene.http.download_file=part
	scene.http.timeout=1800.0
	scene.http.body_size_limit=size
	var state: Dictionary={"done":false,"result":0,"code":0}
	var completed:=func(r: int,c: int,_h: PackedStringArray,_b: PackedByteArray):
		state["done"]=true
		state["result"]=r
		state["code"]=c
	scene.http.request_completed.connect(completed,CONNECT_ONE_SHOT)
	var requested:=scene.http.request(url,PackedStringArray(["Accept-Encoding: identity"]))
	var good:=false
	if requested==OK:
		while not state["done"]:
			var received:=scene.http.get_downloaded_bytes()
			screen.set_launcher_status("Загрузка лаунчера · %d%%"%clampi(int(float(received)*100.0/maxi(1,size)),0,99),State.ACCENT)
			await scene.get_tree().create_timer(0.25).timeout
		good=int(state["result"])==HTTPRequest.RESULT_SUCCESS and int(state["code"])==200
	elif scene.http.request_completed.is_connected(completed):
		scene.http.request_completed.disconnect(completed)
	scene.http.download_file=""
	scene.http.timeout=20.0
	scene.http.body_size_limit=1048576
	if good:
		screen.set_launcher_status("Проверка SHA-256…",State.ACCENT)
		good=(await scene.run_disk(Callable(State.SelfUpdate,"verified").bind(part,manifest)))==true
	if not good and scene.native_http.available():
		DirAccess.remove_absolute(part)
		screen.set_launcher_status("Резервная загрузка лаунчера…",State.ACCENT)
		var fallback: Dictionary=await scene.native_http.fetch(url,part,size,"",1800,30000)
		if fallback.get("ok",false) and int(fallback.get("code",0))==200:
			good=(await scene.run_disk(Callable(State.SelfUpdate,"verified").bind(part,manifest)))==true
	if good:
		screen.set_launcher_status("Обновление проверено · переключаем версию…",Color("55d578"))
		scene.self_handoff_view=_capture_self_view(screen.selected_login())
		await scene.get_tree().process_frame
		if _handoff_self(target,token,manifest): return true
		scene.self_handoff_view={}
	DirAccess.remove_absolute(part)
	scene.log_download("Самообновление до входа не завершено · сборка "+str(manifest["number"])+" · SHA "+digest.left(12))
	return false

func migrate_installation() -> void:
	scene.busy=true
	scene.status.text="Перенос установленной игры…"
	scene.details.text="Рядом с лаунчером · без скачивания"
	scene.refresh()
	scene.migration_worker=Thread.new()
	var result := {"ok":false,"error":"Не удалось запустить перенос"}
	if scene.migration_worker.start(Callable(State.U,"migrate_legacy"))==OK:
		while scene.migration_worker.is_alive(): await scene.get_tree().process_frame
		result=scene.migration_worker.wait_to_finish()
	scene.migration_worker=null
	scene.local=State.U.installed()
	var saved_patch := State.U.read(State.U.state_path("pending-update.json"))
	if State.U.valid(saved_patch) and saved_patch.has("patch_chunks") and saved_patch.get("commit")!=scene.local.get("commit"):
		scene.pending_patch=saved_patch
	scene.busy=false
	if result.get("ok",false):
		scene.status.text="Игра перенесена · можно играть" if State.U.launch_present(scene.local) else "Папка патча перенесена"
		scene.details.text="Файлы рядом с лаунчером"
	else:
		scene.status.text="Не удалось перенести игру"
		scene.details.text=str(result.get("error",""))
	scene.log_download("Перенос: "+JSON.stringify(result))
	scene.refresh()

func _self_supported() -> bool:
	return OS.get_name()=="Windows" and not OS.has_feature("editor")

func _self_number() -> int:
	return State.Build.NUMBER

func _self_version_number() -> String:
	var version:=str(ProjectSettings.get_setting("application/config/version","1.0"))
	return "v"+version.trim_suffix(".0") if str(ProjectSettings.get_setting("launcher/product_edition","Final Beta")) in ["ACCS Edition","Final Beta"] else "v"+version

func _self_product_version() -> String:
	# Product identity is independent of CI's monotonic build sequence.
	var edition := str(ProjectSettings.get_setting("launcher/product_edition","Final Beta"))
	return _self_version_number()+(" - "+edition if edition in ["ACCS Edition","Final Beta"] else (" ("+edition+")" if not edition.is_empty() else ""))

func _self_target() -> String:
	return OS.get_executable_path()

func _handoff_self(target: String, token: String, manifest: Dictionary) -> bool:
	var view:=scene.self_handoff_view if not scene.self_handoff_view.is_empty() else _capture_self_view(State.U.active_account)
	if State.SelfUpdate.launch_helper(target,token,manifest,view)<=0: return false
	scene.get_tree().quit()
	return true
