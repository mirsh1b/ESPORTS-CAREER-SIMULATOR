extends Control
const Login = preload("res://account_login.gd")
const AccountsPage = preload("res://accounts_page.gd")
const ReleaseInfo = preload("res://account_release_info.gd")
const Auth = preload("res://account_auth.gd")
const Remember = preload("res://remembered_account.gd")
const BuildInfo = preload("res://build_info.gd")
const News = preload("res://release_news.gd")
const Playtime = preload("res://playtime.gd")
const Maintenance = preload("res://maintenance.gd")
const U = preload("res://updater.gd")
const SelfUpdate = preload("res://self_update.gd")
const SelfCleanup = preload("res://self_update_cleanup.gd")
const GameCache = preload("res://game_cache.gd")
var game_cache := GameCache.new()
const Build = preload("res://build_version.gd")
const PatchData = preload("res://patch_data.gd")
const WindowsGameProcess = preload("res://windows_game_process.gd")
const NativeHTTP = preload("res://native_http.gd")
const GPUProbe = preload("res://gpu_probe.gd")
const ComputeBenchmarkResult = preload("res://compute_benchmark_result.gd")
const LauncherHome = preload("res://ui/launcher_home/launcher_home.gd")
const Glyph = preload("res://ui/launcher_home/glyphs.gd")
const HomeScene = preload("res://ui/launcher_home/launcher_home.tscn")
const Style = preload("res://ui/launcher_style.gd")
const ACCENT := Style.ACCENT
const WHITE := Style.WHITE
const MUTED := Style.MUTED
const GREEN := Style.GREEN
var local: Dictionary = {}
var remote: Dictionary = {}
var account_release_info: ReleaseInfo
var busy := false
var online := false
var auto_update := true
var auto_retry_at_ms := 0
const AUTO_INSTALL_RETRY_MS := 300000
var game_pid := -1
# ShellExecute fallback has no Godot-owned process handle. Lock patching until
# the player explicitly confirms that the game is closed.
var direct_game_open := false
var direct_launch_offered := false
var launching := false
var launch_serial := 0
var launch_started_ms := 0
var launch_poll_ms := 0
var game_ready := false
var launch_cancelled := false
var recovery_button: Button
const LAUNCH_SLOW_MS := 15000
var launch_worker: Thread
var launch_session := ""
var _practice_login := false
var native_game_pid := -1
var migration_worker: Thread
var disk_worker: Thread
var storage_worker: Thread
var playtime_worker: Thread
var playtime_label: Label
var career_rank_icon: TextureRect
var career_elo_label: Label
var career_rank_label: Label
var career_refresh_at_ms := 0
var career_rank_level := -1
var playtime_next_ms := 0
const GAME_LOG := "user://game-startup.log"
var http: HTTPRequest
var play: Button
var repair: Button
var status: Label
var progress: ProgressBar
var percent: Label
var details: Label
var installed_label: Label
var available_label: Label
var installed_date_label: Label
var available_date_label: Label
var artem_available_label: Label
var soul_available_label: Label
var launcher_home: LauncherHome
var news_title: Label
var news_body: Label
var news_meta: Label
var news_excerpt: Label
var transfer_hint: Label
var news_cache: Dictionary = {}
var news_page := 0
var news_signature := ""
var news_content: Control
var overlay: Panel
var nav: Array[Button] = []
var start_ms := 0
var speed_sample_ms := 0
var speed_sample_bytes := 0
var speed_mbps := 0.0
var download_done := 0
var download_total := 0
var downloading := false
var patch_active := false
var patch_pause_requested := false
var manual_self_pending := false
var patch_self_probe_running := false
var self_retry_at_ms := 0
var range_jobs: Array[Dictionary] = []
var range_successes := 0
var settings: Dictionary = {}
var pinned_commit := ""
var selected_tab := 0
var check_button: Button
var update_button: Button
var checking_remote := false
var pending_patch: Dictionary = {}
var discard_patch: Button
var tab_status: Label
var switch_button: Button
var self_button: Button
var self_version: Label
var self_remote: Dictionary = {}
var auto_self := true
const GAME_CHECK_SECONDS := ReleaseInfo.LIVE_SECONDS
const SELF_CHECK_INTERVAL_MS := 5000
var last_self_check_ms := -SELF_CHECK_INTERVAL_MS
var self_toggle: CheckButton
var self_status := ""
var preauth_open := false
var preauth_busy := false
var preauth_timer: Timer
var self_handoff_view: Dictionary={}
var preauth_login_screen: Login
var self_cleanup_done := false
const DOWNLOAD_LOG := "user://downloads.log"
var last_download_error := ""
var curl_download_path := ""
var native_http: NativeHTTP
var prefer_native := false
var compute_mode := "cpu"
var launch_cuda := false
var compute_mode_button: Button
var last_compute_result := ""
var last_compute_commit := ""
var gpu_probe_pid := -1
var gpu_probe_path := ""
var gpu_probe_started := 0
var gpu_probe_finished := -1
var gpu_probe_raw: Dictionary={}
var bench_active := false
var bench_cancel := false
var bench_pid := -1
var bench_stage := ""
var bench_phase := ""
var bench_started_ms := 0
var bench_report: Dictionary = {}
var bench_cpu: Dictionary = {}
var bench_cuda: Dictionary = {}
var bench_message := ""
var bench_progress := 0.0
var bench_base := ""
var bench_commit := ""
var bench_gpu := ""
const GPU_RED := Color("ff737d")
const GPU_AMBER := Color("f3ab7d")


func _ready() -> void:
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
	var login_screen := Login.new()
	preauth_login_screen=login_screen
	login_screen.release_info=account_release_info
	add_child(login_screen)
	login_screen.manual_update_requested.connect(_manual_preauth_update)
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
	var account := ""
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
		# Only the real credential check or a DPAPI restore with re-verification
		# reaches this signal; editor previews and headless shortcuts do not.
		_practice_login = account=="demon2" and not OS.has_feature("editor") and not OS.has_environment("NR_LAUNCHER_TEST") and DisplayServer.get_name()!="headless" and "--preview" not in args
		preauth_open=false
		if is_instance_valid(preauth_timer): preauth_timer.stop()
		if preauth_busy:
			login_screen.set_launcher_status("Вход выполнен · завершаем проверку лаунчера…")
			while preauth_busy: await get_tree().process_frame
	if not account in Auth.ACCOUNTS: return
	var remember_failed:=login_screen.remember_failed
	if is_instance_valid(preauth_timer): preauth_timer.queue_free()
	preauth_login_screen=null
	remove_child(login_screen)
	login_screen.queue_free()
	U.active_account=account
	get_window().title=U.PRODUCT_NAME+" — "+account+" · "+_self_product_version()
	if account in ["artem666","soul"]:
		if DirAccess.make_dir_recursive_absolute(U.root())!=OK or DirAccess.make_dir_recursive_absolute(U.account_path(""))!=OK:
			OS.alert("Не удалось создать каталог аккаунта.","Ошибка доступа")
			get_tree().quit(1)
			return
	if OS.has_environment("NR_LAUNCHER_TEST"): print("LAUNCHER DIAGNOSTICS data=",OS.get_user_data_dir()," root=",U.root()," args=",args)
	local = U.installed()
	news_cache = News.snapshot(U.read(U.account_path("release-news.json")))
	var saved_patch := U.read(U.state_path("pending-update.json"))
	if U.valid(saved_patch) and saved_patch.has("patch_chunks") and saved_patch.get("commit")!=local.get("commit"): pending_patch=saved_patch
	settings = U.read(U.account_path("settings.json"))
	compute_mode = "cuda" if settings.get("compute_mode")=="cuda" else "cpu"
	auto_update = account in U.STABLE_ACCOUNTS or bool(settings.get("auto_check",true))
	auto_self = true # Launcher security/compatibility updates are mandatory.
	pinned_commit = str(settings.get("pinned_commit",""))
	# Ignore old local pins without touching another account’s settings.
	if U.active_account in ["artem666","soul"]: pinned_commit=""
	build()
	refresh()
	if remember_failed:
		status.text="Вход выполнен · не удалось сохранить данные входа"
	if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in args: _start_gpu_probe()
	if U.migration_needed():
		await migrate_installation()
	var confirm_index := args.find("--confirm-launcher-update")
	if confirm_index>=0 and args.size()>confirm_index+1:
		if FileAccess.file_exists(SelfUpdate.confirmation(args[confirm_index+1])):
			settings.erase("self_failed_number")
			_save_settings()
			status.text = "Лаунчер обновлён"
	# Upgrading the launcher alone must also retire accumulated game copies.
	_prune_game_versions.call_deferred()
	if "--play-installed" in args:
		await get_tree().process_frame
		play.pressed.emit()
		return
	if "--preview" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://launcher-preview.png")
		# A second real rendered preview of the chooser, without starting a
		# benchmark or fabricating a compatible adapter/result.
		show_cuda_mode()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var lab := get_node_or_null("CudaComputeMode") as AcceptDialog
		if is_instance_valid(lab):
			lab.get_texture().get_image().save_png("user://performance-lab-preview.png")
		get_tree().quit()
	else:
		var timer := Timer.new()
		timer.wait_time = GAME_CHECK_SECONDS
		timer.timeout.connect(periodic_check)
		add_child(timer)
		if not OS.has_environment("NR_LAUNCHER_TEST"):
			timer.start()
			periodic_check.call_deferred()

func _init_network() -> void:
	http=HTTPRequest.new()
	http.use_threads=true
	http.download_chunk_size=262144
	http.timeout=20.0
	add_child(http)
	native_http=NativeHTTP.new()
	add_child(native_http)

# Before login only the launcher pointer and its own immutable EXE can be
# fetched here. No game settings, manifest, migration or installer are touched.
func _manual_preauth_update() -> void:
	if is_instance_valid(preauth_login_screen):
		await _preauth_check(preauth_login_screen,true)

func _capture_self_view(account: String="") -> Dictionary:
	if DisplayServer.get_name()=="headless": return {}
	var window:=get_window()
	return {"x":window.position.x,"y":window.position.y,"w":window.size.x,"h":window.size.y,"maximized":window.mode==Window.MODE_MAXIMIZED,"login":account if account in Auth.ACCOUNTS else ""}

func _restore_self_view(token: String, screen: Login) -> void:
	if not U.hex(token,32) or DisplayServer.get_name()=="headless": return
	var job:=U.read(SelfUpdate.job_path(token))
	var view: Variant=job.get("view",{})
	if not view is Dictionary or view.is_empty(): return
	var window:=get_window()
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

func _preauth_check(screen: Login, manual: bool=false) -> void:
	if not preauth_open or preauth_busy or not is_instance_valid(screen) or not _self_supported(): return
	preauth_busy=true
	screen.set_manual_update_enabled(false)
	last_self_check_ms=Time.get_ticks_msec()
	screen.set_launcher_status("Проверка обновлений лаунчера…")
	if not self_cleanup_done:
		self_cleanup_done=true
		await run_disk(Callable(SelfCleanup,"prune").bind(_self_target(),_self_number()))
	var response: Array=await request_manifest(_release_base()+SelfUpdate.POINTER+"?ftl_check=%d"%int(Time.get_unix_time_from_system()*1000.0),"Проверка лаунчера до входа")
	var candidate: Variant={}
	if int(response[0])==HTTPRequest.RESULT_SUCCESS and int(response[1])==200:
		candidate=JSON.parse_string(response[3].get_string_from_utf8())
	if not preauth_open:
		preauth_busy=false
		# Authenticated polling should recheck rather than lose this result.
		last_self_check_ms=-SELF_CHECK_INTERVAL_MS
		return
	if not SelfUpdate.valid(candidate):
		screen.set_launcher_status("Нет связи · повторная проверка автоматически")
	elif int(candidate["number"])<=_self_number():
		screen.set_launcher_status("Лаунчер актуален · проверка каждые 5 сек.",Color("55d578"))
	elif int(candidate["number"])==SelfUpdate.failed_number() and not manual:
		screen.set_launcher_status("Сбой запуска · ждём новую сборку или ручную проверку",Color("ffb07e"))
	elif Time.get_ticks_msec()<self_retry_at_ms and not manual:
		screen.set_launcher_status("Сбой обновления · повтор после паузы",Color("ffb07e"))
	elif screen.lock_for_launcher_update():
		var manifest: Dictionary=candidate
		var success:=await _preauth_install(screen,manifest)
		if success: return
		self_retry_at_ms=Time.get_ticks_msec()+AUTO_INSTALL_RETRY_MS
		screen.unlock_launcher_update()
		screen.set_launcher_status("Не удалось обновить · повтор автоматически",Color("ffb07e"))
	else:
		# Password verification owns the form briefly; do not interrupt it.
		last_self_check_ms=-SELF_CHECK_INTERVAL_MS
		screen.set_launcher_status("Новая сборка найдена · обновление после проверки входа")
	preauth_busy=false
	screen.set_manual_update_enabled(true)

func _preauth_install(screen: Login, manifest: Dictionary) -> bool:
	var target:=_self_target()
	var token:=SelfUpdate.make_token()
	var part:=SelfUpdate.staged(target,token)
	var size:=int(manifest["size"])
	var digest:=str(manifest["sha256"])
	var url:=SelfUpdate.asset(_release_base(),manifest)
	screen.set_launcher_status("Загрузка лаунчера · сборка №%d"%int(manifest["number"]),ACCENT)
	# Use the raw immutable EXE and verify the full manifest checksum. The
	# pre-login path deliberately avoids the game progress and patch machinery.
	http.download_file=part
	http.timeout=1800.0
	http.body_size_limit=size
	var state: Dictionary={"done":false,"result":0,"code":0}
	var completed:=func(r: int,c: int,_h: PackedStringArray,_b: PackedByteArray):
		state["done"]=true
		state["result"]=r
		state["code"]=c
	http.request_completed.connect(completed,CONNECT_ONE_SHOT)
	var requested:=http.request(url,PackedStringArray(["Accept-Encoding: identity"]))
	var good:=false
	if requested==OK:
		while not state["done"]:
			var received:=http.get_downloaded_bytes()
			screen.set_launcher_status("Загрузка лаунчера · %d%%"%clampi(int(float(received)*100.0/maxi(1,size)),0,99),ACCENT)
			await get_tree().create_timer(0.25).timeout
		good=int(state["result"])==HTTPRequest.RESULT_SUCCESS and int(state["code"])==200
	elif http.request_completed.is_connected(completed):
		http.request_completed.disconnect(completed)
	http.download_file=""
	http.timeout=20.0
	http.body_size_limit=1048576
	if good:
		screen.set_launcher_status("Проверка SHA-256…",ACCENT)
		good=(await run_disk(Callable(SelfUpdate,"verified").bind(part,manifest)))==true
	if not good and native_http.available():
		DirAccess.remove_absolute(part)
		screen.set_launcher_status("Резервная загрузка лаунчера…",ACCENT)
		var fallback: Dictionary=await native_http.fetch(url,part,size,"",1800,30000)
		if fallback.get("ok",false) and int(fallback.get("code",0))==200:
			good=(await run_disk(Callable(SelfUpdate,"verified").bind(part,manifest)))==true
	if good:
		screen.set_launcher_status("Обновление проверено · переключаем версию…",Color("55d578"))
		self_handoff_view=_capture_self_view(screen.selected_login())
		await get_tree().process_frame
		if _handoff_self(target,token,manifest): return true
		self_handoff_view={}
	DirAccess.remove_absolute(part)
	log_download("Самообновление до входа не завершено · сборка "+str(manifest["number"])+" · SHA "+digest.left(12))
	return false

func migrate_installation() -> void:
	busy=true
	status.text="Перенос установленной игры…"
	details.text="Рядом с лаунчером · без скачивания"
	refresh()
	migration_worker=Thread.new()
	var result := {"ok":false,"error":"Не удалось запустить перенос"}
	if migration_worker.start(Callable(U,"migrate_legacy"))==OK:
		while migration_worker.is_alive(): await get_tree().process_frame
		result=migration_worker.wait_to_finish()
	migration_worker=null
	local=U.installed()
	var saved_patch := U.read(U.state_path("pending-update.json"))
	if U.valid(saved_patch) and saved_patch.has("patch_chunks") and saved_patch.get("commit")!=local.get("commit"):
		pending_patch=saved_patch
	busy=false
	if result.get("ok",false):
		status.text="Игра перенесена · можно играть" if U.launch_present(local) else "Папка патча перенесена"
		details.text="Файлы рядом с лаунчером"
	else:
		status.text="Не удалось перенести игру"
		details.text=str(result.get("error",""))
	log_download("Перенос: "+JSON.stringify(result))
	refresh()

func _self_supported() -> bool:
	return OS.get_name()=="Windows" and not OS.has_feature("editor")

func _self_number() -> int:
	return Build.NUMBER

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
	var view:=self_handoff_view if not self_handoff_view.is_empty() else _capture_self_view(U.active_account)
	if SelfUpdate.launch_helper(target,token,manifest,view)<=0: return false
	get_tree().quit()
	return true

func _refresh_artem_available(manifest: Dictionary) -> void:
	if not is_instance_valid(artem_available_label): return
	var explanation := "Последний опубликованный Stable для artem666. Не подтверждает установку на другом ПК."
	if U.valid(manifest):
		var stable:=int(BuildInfo.metadata(manifest)["stable_number"])
		artem_available_label.text="Stable №%d"%stable if stable>0 else BuildInfo.title(manifest)
		artem_available_label.add_theme_color_override("font_color",LauncherHome.BLUE)
		artem_available_label.tooltip_text=explanation+"\n"+BuildInfo.tooltip(manifest)
	else:
		var waiting:=account_release_info.main_polling or account_release_info.main_last_poll_ms<0
		artem_available_label.text="Проверка…" if waiting else "Не подтверждена"
		artem_available_label.add_theme_color_override("font_color",LauncherHome.MUTED)
		artem_available_label.tooltip_text=explanation+"\nНет подтверждённого манифеста."
	launcher_home.refs.VersionLabel2.tooltip_text=artem_available_label.tooltip_text

# Availability only: shared metadata lookup, no local install or account
# mutation. Triggered on build and after every completed MAIN check.
func _refresh_stable_available() -> void:
	if not is_instance_valid(soul_available_label) or not is_instance_valid(account_release_info): return
	var manifest:=ReleaseInfo.stable_release(account_release_info.main_manifest)
	_refresh_artem_available(manifest)
	if not manifest.is_empty():
		soul_available_label.text="Stable №%d"%int(manifest["stable_number"])
		soul_available_label.add_theme_color_override("font_color",Style.VIOLET)
		soul_available_label.tooltip_text="Последний опубликованный Stable для soul. Не подтверждает установку.\n"+BuildInfo.tooltip(manifest)
	else:
		var waiting:=account_release_info.main_polling or account_release_info.main_last_poll_ms<0
		soul_available_label.text="Проверка…" if waiting else "Не подтверждена"
		soul_available_label.add_theme_color_override("font_color",LauncherHome.MUTED)
		soul_available_label.tooltip_text="Для soul нет подтверждённого релиза Windows."
	launcher_home.refs.VersionLabel3.tooltip_text=soul_available_label.tooltip_text

func periodic_check() -> void:
	if U.active_account.is_empty() or manual_self_pending: return
	if _game_running():
		if not OS.has_environment("NR_LAUNCHER_TEST"): await probe_self_during_patch()
		return
	if busy:
		# A game transfer owns the ordinary HTTP clients. Only the small
		# independent launcher-manifest probe may run alongside it.
		if patch_active: await probe_self_during_patch()
		return
	if patch_self_probe_running: return
	# Discover the game pointer first, but never start an automatic game
	# transfer before giving launcher updates their opportunity.
	var found := false
	if auto_update:
		found = await check_remote()
	if busy or manual_self_pending or _game_running(): return
	if _self_supported() and Time.get_ticks_msec()-last_self_check_ms>=SELF_CHECK_INTERVAL_MS:
		if not self_cleanup_done:
			self_cleanup_done=true
			busy=true
			var cleaned: Variant=await run_disk(Callable(SelfCleanup,"prune").bind(_self_target(),_self_number()))
			busy=false
			if cleaned is int and cleaned>0: log_download("Самообновление: удалено временных файлов %d"%cleaned)
		await check_self()
		if busy or _game_running(): return
		if auto_self and self_available() and int(self_remote["number"])!=SelfUpdate.failed_number() and Time.get_ticks_msec()>=self_retry_at_ms:
			if await install_self(true): return
			self_retry_at_ms=Time.get_ticks_msec()+AUTO_INSTALL_RETRY_MS
	if found and auto_update and not busy and not manual_self_pending and not _game_running() and update_available() and Time.get_ticks_msec()>=auto_retry_at_ms:
		var target := str(pending_patch.get("commit",remote.get("commit","")))
		await update_game()
		auto_retry_at_ms=0 if str(local.get("commit",""))==target else Time.get_ticks_msec()+AUTO_INSTALL_RETRY_MS

# This probe never touches the main HTTPRequest, native download process,
# progress counters or staged game files. A verified newer build alone
# justifies interrupting an otherwise healthy game patch.
func probe_self_during_patch() -> void:
	if not auto_self or not _self_supported() or patch_self_probe_running or manual_self_pending or patch_pause_requested or (not patch_active and not _game_running()): return
	var now := Time.get_ticks_msec()
	if now-last_self_check_ms<SELF_CHECK_INTERVAL_MS: return
	patch_self_probe_running=true
	last_self_check_ms=now
	var url := _fresh_self_pointer()
	var probe := HTTPRequest.new()
	probe.use_threads=true
	probe.timeout=12.0
	probe.body_size_limit=1048576
	add_child(probe)
	var body := PackedByteArray()
	var code := 0
	var result := int(HTTPRequest.RESULT_CANT_CONNECT)
	if probe.request(url,PackedStringArray(["Accept: application/json","Cache-Control: no-cache"]))==OK:
		var response: Array=await probe.request_completed
		result=int(response[0])
		code=int(response[1])
		if result==HTTPRequest.RESULT_SUCCESS and code==200: body=response[3]
	probe.queue_free()
	if body.is_empty() and code==0 and native_http.available() and not manual_self_pending and not _game_running():
		var transport := NativeHTTP.new()
		add_child(transport)
		transport.executable=native_http.executable
		transport.protocols=native_http.protocols
		var path := "user://self-probe-%d.part"%OS.get_process_id()
		var fallback: Dictionary=await transport.fetch(url,path,1048576,"",20,12000)
		if fallback.get("ok",false) and int(fallback.get("code",0))==200: body=FileAccess.get_file_as_bytes(path)
		DirAccess.remove_absolute(path)
		transport.queue_free()
		log_download("Фоновая проверка лаунчера curl: HTTP %d"%int(fallback.get("code",0)))
	patch_self_probe_running=false
	log_download("Фоновая проверка лаунчера: HTTP %d, result %d"%[code,result])
	if body.is_empty() or not auto_self or manual_self_pending: return
	var candidate: Variant=JSON.parse_string(body.get_string_from_utf8())
	if not SelfUpdate.valid(candidate): return
	if int(candidate["number"])<=_self_number() or int(candidate["number"])==SelfUpdate.failed_number(): return
	if _game_running():
		self_remote=candidate
		self_status="Обновление лаунчера · установится после выхода из игры"
		refresh()
		return
	if Time.get_ticks_msec()<self_retry_at_ms or (busy and not patch_active): return
	# Claim the self-update before releasing the game transfer, so a timer or
	# a second click cannot start another install during the handoff.
	manual_self_pending=true
	if patch_active:
		request_patch_pause()
		while busy: await get_tree().process_frame
	manual_self_pending=false
	if not auto_self or _game_running():
		refresh()
		return
	self_remote=candidate
	self_status="Доступно автоматическое обновление лаунчера"
	if not await install_self(true):
		self_retry_at_ms=Time.get_ticks_msec()+AUTO_INSTALL_RETRY_MS

func _release_base() -> String:
	return U.BASE

func _asset_url(m: Dictionary, name: String) -> String:
	return _release_base() + "download/nr-game-" + str(m["commit"]) + "/" + U.asset_name(m,name)

func _open_external(path: String) -> int:
	return OS.shell_open(path)

# PowerShell Start-Process uses the same native launch route as our successful
# direct Windows export test. In particular it sets the game's working directory
# and explicitly shows the GUI instead of inheriting the launcher's hidden state.
# The tracked PID belongs to the supervisor; the game PID is diagnostic only.
func _start_game(path: String) -> int:
	if OS.get_name()!="Windows": return -1
	launch_session=ProjectSettings.globalize_path("user://launch_sessions/"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec()))
	native_game_pid=-1
	# Capture all scene/display inputs on the main thread. Native process
	# creation may block on Windows security scanning or a slow drive.
	var practice_pid: int = OS.get_process_id() if _practice_login and U.active_account=="demon2" else 0
	var compatibility := _use_opengl()
	log_download("Графика игры: "+("OpenGL" if compatibility else "по умолчанию"))
	var task := Callable(WindowsGameProcess,"start").bind(path,ProjectSettings.globalize_path(GAME_LOG),U.standalone(local),DisplayServer.get_name()=="headless",launch_session,"hybrid-experimental" if launch_cuda else "off",practice_pid,compatibility)
	launch_worker=Thread.new()
	var pid := -1
	if launch_worker.start(task)==OK:
		while launch_worker.is_alive(): await get_tree().process_frame
		pid=int(launch_worker.wait_to_finish())
	launch_worker=null
	if pid<=0:
		WindowsGameProcess.cleanup(launch_session)
		launch_session=""
		log_download("Запуск: не удалось создать Windows-посредник")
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
				# The same readiness handler must also resolve CPU/CUDA mode.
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
	settings["compute_mode"] = compute_mode
	if not U.atomic_write(U.account_path("settings.json"),settings):
		status.text = "Настройки не сохранены на диск"
		return false
	return true

func style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func panel(r: Rect2, bg: String = "111b2b", border: String = "283a51", parent: Node = self) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel",style(Color(bg),Color(border)))
	parent.add_child(p)
	return p

func label(text: String, r: Rect2, size_px: int = 18, color: Color = WHITE, bold: bool = false, parent: Node = self) -> Label:
	var l := Label.new()
	l.clip_text = true
	l.text = text
	l.position = r.position
	l.size = r.size
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",color)
	if bold:
		l.add_theme_font_override("font",Style.BOLD)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(text: String, r: Rect2, action: Callable, accent: bool = false, parent: Node = self) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.position = r.position
	b.size = r.size
	b.add_theme_font_size_override("font_size",25 if accent else 17)
	b.add_theme_stylebox_override("normal",style(ACCENT if accent else Color("19273b"),Color("85ffe1") if accent else Color("354c66")))
	b.add_theme_stylebox_override("hover",style(Color("8cffe1") if accent else Color("253d58"),Color("74a8ff")))
	b.add_theme_stylebox_override("pressed",style(Color("3fc49e") if accent else Color("113832"),ACCENT))
	b.add_theme_stylebox_override("disabled",style(Color("101a29"),Color("283a51")))
	var focus := style(Color.TRANSPARENT,Color("92baff"))
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,Style.INK if accent else WHITE)
	b.add_theme_color_override("font_disabled_color",Color("859bb6"))
	b.pressed.connect(action)
	parent.add_child(b)
	# Animate tint only: the hitbox and keyboard focus never move.
	b.mouse_entered.connect(func(): animate_button(b,Color(1.09,1.09,1.09)) if not b.disabled else animate_button(b,Color.WHITE))
	b.mouse_exited.connect(func(): animate_button(b,Color.WHITE))
	return b

# Shared visual treatment for the two real career-folder shortcuts.
func save_shortcut(r: Rect2, node_name: String, parent: Node = self) -> Button:
	var b := button("Открыть папку сохранений",r,open_save_folder,false,parent)
	b.name = node_name
	b.icon = Glyph.get_icon("folder")
	b.add_theme_color_override("icon_normal_color",ACCENT)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width",20)
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",Color("c2ffed"))
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_color_override("font_pressed_color",WHITE)
	var states := {"normal":["10332e","266358"],"hover":["175143","56f5c5"],"pressed":["246253","56f5c5"]}
	for state in states:
		var colors: Array = states[state]
		var skin := style(Color(colors[0]),Color(colors[1]),7)
		skin.content_margin_left = 12
		skin.content_margin_right = 12
		skin.content_margin_top = 4
		skin.content_margin_bottom = 4
		b.add_theme_stylebox_override(state,skin)
	var focus := style(Color.TRANSPARENT,Color("92baff"),7)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.tooltip_text = game_data_path().path_join("careers")
	return b

func save_secondary(text: String, r: Rect2, node_name: String, glyph: Texture2D, action: Callable, parent: Node) -> Button:
	var b := button(text,r,action,false,parent)
	b.name=node_name
	b.icon=glyph
	b.add_theme_color_override("icon_normal_color",ACCENT)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width",20)
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed","disabled"]:
		var bg := Color("19273b") if state=="normal" else (Color("253d58") if state=="hover" else (Color("113832") if state=="pressed" else Color("101a29")))
		var edge := Color("354c66") if state=="normal" else (Color("56f5c5") if state!="disabled" else Color("283a51"))
		var skin := style(bg,edge,7)
		skin.content_margin_left=12
		skin.content_margin_right=12
		skin.content_margin_top=4
		skin.content_margin_bottom=4
		b.add_theme_stylebox_override(state,skin)
	var focus := style(Color.TRANSPARENT,Color("92baff"),7)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	return b

func copy_save_path() -> void:
	var path := game_data_path().path_join("careers")
	DisplayServer.clipboard_set(path)
	if is_instance_valid(tab_status):
		tab_status.text="Путь к сохранениям скопирован" if DisplayServer.clipboard_get()==path else "Не удалось скопировать путь"

func refresh_save_controls() -> void:
	if selected_tab!=4 or not is_instance_valid(overlay): return
	var backup := overlay.find_child("BackupCareer",true,false) as Button
	if not is_instance_valid(backup): return
	backup.disabled=busy or _game_running()
	backup.tooltip_text="Закрой игру и дождись завершения обновления" if backup.disabled else "Создать проверенную копию всех локальных карьер"

func animate_button(b: Button, tint: Color) -> void:
	if b.has_meta("hover_tween"):
		var old: Tween=b.get_meta("hover_tween")
		if old!=null and old.is_valid(): old.kill()
	var tween := b.create_tween()
	b.set_meta("hover_tween",tween)
	tween.tween_property(b,"modulate",tint,0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func animate_page(page: Control) -> void:
	page.modulate.a=0.0
	page.create_tween().tween_property(page,"modulate:a",1.0,0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func set_button_icon(b: Button, glyph: Texture2D, width_px: int=20) -> void:
	b.icon=glyph
	b.add_theme_color_override("icon_normal_color",ACCENT)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_constant_override("icon_max_width",width_px)
	b.add_theme_constant_override("h_separation",8)
	for state in ["normal","hover","pressed","disabled"]:
		var skin := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		skin.content_margin_left=10
		skin.content_margin_right=10
		b.add_theme_stylebox_override(state,skin)

func switch_account() -> void:
	if busy or _game_running() or manual_self_pending or patch_self_probe_running or bench_active: return
	if not Remember.clear():
		status.text="Не удалось удалить сохранённый вход · повторите попытку"
		return
	var args := PackedStringArray()
	if OS.has_feature("editor"): args=PackedStringArray(["--path",ProjectSettings.globalize_path("res://")])
	if OS.create_process(OS.get_executable_path(),args)<=0:
		status.text="Не удалось открыть вход в аккаунт"
		return
	get_tree().quit()

func build() -> void:
	# Presentation is shared with the approved scene. Keep work, permissions
	# and all update / account decisions in the existing launcher controller.
	launcher_home = HomeScene.instantiate() as LauncherHome
	add_child(launcher_home)
	var ui := launcher_home.refs
	nav = launcher_home.nav
	for i in range(nav.size()):
		nav[i].pressed.connect(show_tab.bind(i))
	switch_button = ui.SwitchAccount
	switch_button.pressed.connect(switch_account)
	switch_button.tooltip_text = "Выйти из "+U.active_account+", удалить сохранённый вход и выбрать другой аккаунт"
	self_version = ui.ActiveAccount
	self_version.text = U.active_account
	var channel := "Последний Stable · автообновления" if U.active_account in U.STABLE_ACCOUNTS else "Автоматический канал main"
	self_version.tooltip_text = U.active_account+" · "+channel+" · Версия лаунчера: "+_self_product_version()+" · Техническая сборка №%d"%_self_number()
	ui.Avatar.text = U.active_account.left(1).to_upper()
	ui.LauncherEdition.text = str(ProjectSettings.get_setting("launcher/product_edition","Final Beta")).to_upper()
	var build_text := "№%d"%_self_number() if _self_number()>0 else "DEV"
	ui.LauncherFooterVersion.text = "Лаунчер "+_self_product_version().replace(" - ","  ·  ")+"  ·  сборка "+build_text
	ui.LauncherFooterVersion.tooltip_text = "Техническая сборка лаунчера №%d"%_self_number()
	self_button = ui.UpdateLauncher
	self_button.pressed.connect(self_action)

	play = ui.Play
	play.pressed.connect(launch_installed)
	update_button = ui.UpdateGame
	update_button.pressed.connect(update_game)
	repair = ui.Repair
	repair.pressed.connect(repair_files)
	check_button = ui.CheckUpdates
	check_button.pressed.connect(check_remote.bind(true))
	check_button.tooltip_text = "Проверить обновления игры"
	discard_patch = ui.DiscardPatch
	discard_patch.pressed.connect(discard_pending)
	recovery_button = ui.LaunchRecovery
	recovery_button.pressed.connect(launch_recovery)
	ui.DownloadLogs.pressed.connect(show_download_log)
	ui.OpenSavesHome.pressed.connect(open_save_folder)
	ui.OpenSavesHome.tooltip_text = game_data_path().path_join("careers")
	compute_mode_button = ui.ComputeMode
	compute_mode_button.pressed.connect(show_cuda_mode)
	ui.PatchHistory.pressed.connect(show_tab.bind(1))
	ui.AllNews.pressed.connect(show_tab.bind(1))

	status = ui.Status
	status.text = "Игра готова к запуску" if U.valid(local) else "Игра не установлена"
	details = ui.Details
	details.text = "Готов к проверке обновлений"
	progress = ui.Progress
	percent = ui.Percent
	percent.text = "0%"
	transfer_hint = ui.TransferEta
	installed_label = ui.InstalledGameBuild
	available_label = ui.AvailableGameBuild
	installed_date_label = ui.InstalledReleaseDate
	available_date_label = ui.AvailableReleaseDate
	ui.VersionLabel1.text = "Общий канал"
	artem_available_label = ui.ArtemAvailableBuild
	soul_available_label = ui.SoulAvailableBuild
	_refresh_stable_available()
	news_meta = ui.LauncherNewsMeta
	news_title = ui.NewsTitle
	news_body = ui.NewsBody
	news_excerpt = ui.LauncherNewsExcerpt
	playtime_label = ui.TotalPlaytime
	playtime_label.text = "—"
	playtime_label.tooltip_text = "Общее время открытой игры на этом ПК: меню, загрузки, паузы и все карьеры. Старые записанные сессии учтены без дублей. Часы до появления счётчика неизвестны."
	career_rank_icon = ui.CareerFaceitLevelBadge
	career_elo_label = ui.CareerElo
	career_elo_label.text = "Нет рейтинга"
	career_elo_label.tooltip_text = "Последний сохранённый рейтинг этой карьеры."
	career_rank_label = ui.CareerRankDetails
	career_rank_label.text = "После сохранения игры"

# Display a compact date beside the build. Retain the full caption, timezone,
# complete commit and technical EXE number in both native tooltips.
func _release_row(caption: Label, date: Label, data: Dictionary, present: bool, missing: String) -> void:
	var full := BuildInfo.stable_caption(data) if present else missing
	caption.text = full.get_slice("\n",0)
	var stamp := full.get_slice("\n",1)
	date.text = stamp.left(5)+" · "+stamp.substr(11,5) if stamp.ends_with("UTC+3") else ""
	date.tooltip_text = BuildInfo.tooltip(data) if present else ""
	caption.tooltip_text = date.tooltip_text if present else missing

func show_tab(tab: int) -> void:
	if tab<0 or tab>=nav.size(): return
	selected_tab = tab
	launcher_home.set_active_tab(tab)
	if is_instance_valid(overlay):
		remove_child(overlay)
		overlay.queue_free()
		overlay = null
	tab_status = null
	# The home group becomes completely non-interactive beneath secondary pages.
	if tab==0:
		discard_patch.visible=not pending_patch.is_empty()
		transfer_hint.visible=downloading
		nav[0].grab_focus()
		return
	overlay = panel(Rect2(40,118,1568,750),"0c1422","283a51")
	animate_page(overlay)
	panel(Rect2(15,10,1538,65),"111b2b","283a51",overlay)
	button("×  Закрыть",Rect2(1400,20,145,45),show_tab.bind(0),false,overlay).name = "CloseTab"
	Style.slashes(overlay,Vector2(35,36),22)
	var titles := ["","Новости и обновления","Сервисы","Скриншоты","Настройки","Аккаунты"]
	label(titles[tab],Rect2(92,18,990,56),30,WHITE,true,overlay)
	tab_status = label("",Rect2(35,700,1450,35),17,MUTED,false,overlay)
	match tab:
		1:
			news_page=0
			news_signature=""
			news_content=null
			render_news()
			button("Открыть все релизы",Rect2(35,640,290,50),func(): open_link(U.BASE),false,overlay).name = "OpenReleases"
		2:
			var service_card := panel(Rect2(35,108,739,491),"111b2b","283a51",overlay)
			Style.icon(service_card,"cloud",Rect2(33,38,78,78),ACCENT)
			label("Сервис обновлений",Rect2(34,146,666,46),32,WHITE,true,service_card)
			var release_state := label("",Rect2(34,212,666,38),22,MUTED,true,service_card)
			release_state.name="ReleaseState"
			_refresh_service_state()
			label("Лаунчер проверяет новые версии на GitHub Releases.\nПосле загрузки он сверяет контрольные суммы файлов.",Rect2(34,279,666,76),20,MUTED,false,service_card)
			button("Проверить обновления",Rect2(34,393,438,60),func(): show_tab(0); check_remote(true),true,service_card).name = "ServicesCheck"
			var offline_card := panel(Rect2(794,108,739,491),"111b2b","283a51",overlay)
			Style.icon(offline_card,"save",Rect2(33,38,78,78),Style.BLUE)
			label("Карьера",Rect2(34,146,666,46),32,WHITE,true,offline_card)
			label("Сохранения на этом ПК",Rect2(34,212,666,38),22,Style.BLUE,true,offline_card)
			label("Карьера работает без интернета. Матчи FACEIT проходят\nв игре без подключения к реальным серверам.",Rect2(34,279,666,76),20,MUTED,false,offline_card)
			button("Открыть настройки сохранений",Rect2(34,393,438,60),show_tab.bind(4),false,offline_card).name="ServicesSaves"
		3:
			var shots := panel(Rect2(35,108,1498,390),"111b2b","283a51",overlay)
			Style.arena(shots,Rect2(0,0,1498,390))
			Style.slashes(shots,Vector2(42,64),18)
			label("МЕДИАТЕКА",Rect2(86,54,580,36),17,ACCENT,true,shots)
			label(U.PRODUCT_NAME,Rect2(42,108,720,54),35,WHITE,true,shots)
			label("Сохрани снимок главного экрана лаунчера\nили открой папку с изображениями.",Rect2(42,175,640,72),21,MUTED,false,shots)
			var open_shots := button("Открыть папку",Rect2(42,281,254,60),open_screenshots,false,shots)
			open_shots.name="OpenScreenshots"
			set_button_icon(open_shots,Glyph.get_icon("folder"))
			var capture := button("Снимок лаунчера",Rect2(314,281,270,60),capture_launcher,false,shots)
			capture.name="CaptureLauncher"
			set_button_icon(capture,Glyph.get_icon("screens"))
			var location := panel(Rect2(35,516,1498,102),"111b2b","283a51",overlay)
			label("ПАПКА СКРИНШОТОВ",Rect2(26,12,1440,32),15,Style.BLUE,true,location)
			var shot_path := label(game_data_path().path_join("screenshots"),Rect2(26,44,1440,40),19,WHITE,false,location)
			shot_path.tooltip_text=shot_path.text
			shot_path.mouse_filter=Control.MOUSE_FILTER_PASS
			shot_path.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		4:
			panel(Rect2(35,91,1498,229),"111b2b","283a51",overlay)
			label("ОБНОВЛЕНИЯ И УСТАНОВКА",Rect2(53,99,780,23),13,ACCENT,true,overlay)
			var update_info := panel(Rect2(845,109,669,193),"0c1422","283a51",overlay)
			label("ПОЛИТИКА ОБНОВЛЕНИЙ",Rect2(16,10,635,28),14,Style.BLUE,true,update_info)
			var auto_game_state := label("",Rect2(16,48,635,29),18,WHITE,true,update_info)
			auto_game_state.name="SettingsAutoGameState"
			var auto_launcher_state := label("",Rect2(16,80,635,29),18,WHITE,true,update_info)
			auto_launcher_state.name="SettingsAutoLauncherState"
			label("Обновления не запускаются во время игры.",Rect2(16,119,635,26),16,MUTED,false,update_info)
			label("Сохранения хранятся отдельно от файлов игры.",Rect2(16,149,635,26),16,MUTED,false,update_info)
			var toggle := CheckButton.new()
			toggle.name = "AutoCheck"
			toggle.text = "Автоматически проверять и устанавливать обновления игры"
			toggle.position = Vector2(53,132)
			toggle.add_theme_font_size_override("font_size",18)
			toggle.button_pressed = auto_update
			if U.active_account in U.STABLE_ACCOUNTS:
				toggle.disabled=true
				toggle.tooltip_text="Для %s автоматически устанавливается последний Stable."%U.active_account
			toggle.toggled.connect(func(value):
				auto_update=value
				_save_settings()
				tab_status.text="Настройки сохранены" if U.read(U.account_path("settings.json")).get("auto_check")==value else "Ошибка записи настроек"
				refresh_settings_summary())
			overlay.add_child(toggle)
			self_toggle = CheckButton.new()
			self_toggle.name = "AutoLauncherUpdate"
			self_toggle.text = "Автообновление лаунчера · каждые 5 секунд"
			self_toggle.position = Vector2(53,168)
			self_toggle.add_theme_font_size_override("font_size",18)
			self_toggle.button_pressed = true
			self_toggle.disabled=true
			self_toggle.tooltip_text="Обязательная проверка даже до авторизации"
			overlay.add_child(self_toggle)
			save_secondary("Открыть папку игры",Rect2(53,215,345,40),"OpenGameFolder",Glyph.get_icon("folder"),func(): open_folder(U.directory(local) if U.valid(local) else U.root()),overlay)
			var graphics := CheckButton.new()
			graphics.name = "GameCompatibility"
			graphics.text = "Совместимость (OpenGL)"
			graphics.position = Vector2(430,215)
			graphics.size = Vector2(360,40)
			graphics.add_theme_font_size_override("font_size",18)
			graphics.tooltip_text = "По умолчанию игра использует Forward+. Включи OpenGL, если игра не запускается или тормозит. Изменение вступит в силу при следующем запуске."
			graphics.button_pressed = _use_opengl()
			graphics.toggled.connect(func(enabled: bool):
				var previous: Variant = settings.get("game_renderer")
				settings["game_renderer"] = "gl_compatibility" if enabled else "default"
				if not _save_settings():
					settings["game_renderer"] = previous
					graphics.set_pressed_no_signal(_use_opengl())
					tab_status.text = "Не удалось сохранить режим графики"
					return
				tab_status.text = "При следующем запуске игры — "+("OpenGL" if enabled else "Forward+"))
			overlay.add_child(graphics)
			var rollback_button := button("Вернуть предыдущую версию",Rect2(53,265,365,40),func(): show_tab(0); rollback(),false,overlay)
			rollback_button.name = "Rollback"
			rollback_button.tooltip_text="После очистки кэша предыдущая сборка загружается заново. Нужен интернет."
			rollback_button.disabled=U.active_account in ["artem666","soul"]
			var resume_button:=button("Снять фиксацию версии",Rect2(430,265,360,40),func(): show_tab(0); resume_updates(),false,overlay)
			resume_button.name="ResumeUpdates"
			resume_button.disabled=U.active_account in U.STABLE_ACCOUNTS
			refresh_settings_summary()
			var save_card := panel(Rect2(35,330,1498,196),"10212e","265361",overlay)
			save_card.name = "SaveManagementCard"
			label("СОХРАНЕНИЯ И РЕЗЕРВНЫЕ КОПИИ",Rect2(18,10,800,29),20,WHITE,true,save_card)
			var local_badge := panel(Rect2(1230,12,250,26),"113832","33635d",save_card)
			label("●  ДАННЫЕ НА ЭТОМ ПК",Rect2(12,1,226,24),13,GREEN,true,local_badge)
			label("Карьеры хранятся отдельно от установки игры.",Rect2(18,42,1440,25),16,MUTED,false,save_card)
			save_shortcut(Rect2(18,76,365,48),"OpenSaves",save_card)
			save_secondary("Создать резервную копию",Rect2(397,76,350,48),"BackupCareer",Glyph.get_icon("shield"),manual_backup,save_card)
			save_secondary("Резервные копии",Rect2(761,76,300,48),"OpenBackups",Glyph.get_icon("box"),func(): open_folder(backup_path()),save_card)
			label("Копии проверяются по SHA-256",Rect2(1080,76,395,48),15,MUTED,false,save_card)
			var path_panel := panel(Rect2(18,139,1462,40),"090e19","283a51",save_card)
			label("ПУТЬ",Rect2(12,5,55,30),12,ACCENT,true,path_panel)
			var save_path_label := label(game_data_path().path_join("careers"),Rect2(78,5,1130,30),15,WHITE,false,path_panel)
			save_path_label.name="SaveFolderPath"
			save_path_label.mouse_filter=Control.MOUSE_FILTER_PASS
			save_path_label.tooltip_text=save_path_label.text
			save_path_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var copy := save_secondary("Копировать путь",Rect2(1220,4,236,32),"CopySavePath",Glyph.get_icon("copy"),copy_save_path,path_panel)
			copy.tooltip_text="Скопировать полный путь к папке сохранений"
			refresh_save_controls()
			var location := label("Игра: "+ProjectSettings.globalize_path(U.root()),Rect2(35,534,790,35),16,WHITE,false,overlay)
			location.tooltip_text=ProjectSettings.globalize_path(U.root())
			location.mouse_filter=Control.MOUSE_FILTER_PASS
			location.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			label("Фиксация: " + (pinned_commit.left(12) if not pinned_commit.is_empty() else "отключена"),Rect2(35,572,790,35),18,ACCENT,false,overlay)
			var storage_label := label("Проверка диска…",Rect2(35,610,790,35),16,WHITE,false,overlay)
			storage_label.name="StorageInfo"
			show_storage.call_deferred(storage_label)
			label("Перед сменой версии лаунчер создаёт копии и сохраняет оригиналы.",Rect2(35,650,790,35),14,MUTED,false,overlay)
			var compute_card := panel(Rect2(845,534,688,153),"111b2b","283a51",overlay)
			label("ПРОИЗВОДИТЕЛЬНОСТЬ  /  ВЫЧИСЛЕНИЯ",Rect2(16,8,650,24),13,Color("74a8ff"),true,compute_card)
			var mode_summary := label("",Rect2(16,34,650,30),20,WHITE,true,compute_card)
			mode_summary.name="SettingsComputeState"
			var mode_detail := label("",Rect2(16,65,650,24),14,MUTED,false,compute_card)
			mode_detail.name="SettingsComputeDetail"
			var mode_action := button("Выбрать режим · требования",Rect2(16,99,656,40),show_cuda_mode,false,compute_card)
			mode_action.name="SettingsComputeMode"
			mode_action.add_theme_font_size_override("font_size",16)
			refresh_compute_mode()
		5:
			var accounts_page := AccountsPage.new()
			accounts_page.release_info=account_release_info
			accounts_page.position=Vector2(35,100)
			overlay.add_child(accounts_page)

func _refresh_service_state() -> void:
	if selected_tab!=2 or not is_instance_valid(overlay): return
	var release_state := overlay.find_child("ReleaseState",true,false) as Label
	if not is_instance_valid(release_state): return
	release_state.text="Сервис доступен" if online else "Нет подтверждения связи"
	release_state.add_theme_color_override("font_color",GREEN if online else MUTED)

func news_source() -> Dictionary:
	if U.valid(remote): return News.snapshot(remote)
	if not news_cache.is_empty(): return news_cache
	return News.snapshot(local) if U.valid(local) else {}

func render_news() -> void:
	if selected_tab!=1 or not is_instance_valid(overlay): return
	var data := news_source()
	news_page=clampi(news_page,0,News.page_count(data.get("news",[]))-1)
	var signature := JSON.stringify([data,news_page,online])
	if signature==news_signature and is_instance_valid(news_content): return
	news_signature=signature
	if is_instance_valid(news_content):
		overlay.remove_child(news_content)
		news_content.queue_free()
	news_content=Control.new()
	news_content.name="NewsContent"
	news_content.size=overlay.size
	news_content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(news_content)
	News.render(self,news_content,data,news_page,not online)

func change_news_page(delta: int) -> void:
	news_page+=delta
	render_news.call_deferred()
	# The new card list fades without moving navigation or changing hitboxes.
	animate_news_cards.call_deferred()

func animate_news_cards() -> void:
	if is_instance_valid(news_content) and selected_tab==1:
		var cards := news_content.find_child("NewsCards",true,false) as Control
		if is_instance_valid(cards): animate_page(cards)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and selected_tab!=0:
		show_tab(0)
		get_viewport().set_input_as_handled()

# Old installed revisions still use NEXT ROUND. The new release carries
# an explicit fixed directory identifier, never an arbitrary path.
func game_data_path() -> String:
	var parent := OS.get_user_data_dir().get_base_dir()
	# Reinstalling just the launcher must not hide an existing ftl-v1 career.
	if local.get("save_data_dir")=="ftl-v1" or (local.is_empty() and DirAccess.dir_exists_absolute(parent.path_join(U.PREVIOUS_NAME))):
		return parent.path_join(U.PREVIOUS_NAME)
	return parent.path_join("NEXT ROUND")

func _other_game_data_path() -> String:
	var name := "NEXT ROUND" if game_data_path().get_file()==U.PREVIOUS_NAME else U.PREVIOUS_NAME
	return OS.get_user_data_dir().get_base_dir().path_join(name)

func backup_path() -> String:
	return ProjectSettings.globalize_path(U.account_path("career-backups"))

func run_disk(task: Callable) -> Variant:
	if disk_worker!=null: return null
	disk_worker=Thread.new()
	if disk_worker.start(task)!=OK:
		disk_worker=null
		return null
	while disk_worker.is_alive(): await get_tree().process_frame
	var result: Variant=disk_worker.wait_to_finish()
	disk_worker=null
	return result

func backup_career(reason: String) -> bool:
	status.text="Резервное копирование карьеры…"
	var result: Variant=await run_disk(Callable(Maintenance,"snapshot").bind(game_data_path(),backup_path(),str(local.get("commit","")),reason))
	if not result is Dictionary or not result.get("ok",false):
		var error := str(result.get("error","Не удалось начать резервное копирование")) if result is Dictionary else "Не удалось начать резервное копирование"
		report_download_error(error)
		status.text="Карьера не скопирована · операция отменена"
		return false
	log_download("Резервная копия: "+JSON.stringify(result))
	var total := int(result.get("count",0))
	# Back up both generations before rollback/update, in separate catalogs.
	# This avoids losing progress made with either directory layout.
	var other := _other_game_data_path()
	if DirAccess.dir_exists_absolute(other):
		var other_result: Variant=await run_disk(Callable(Maintenance,"snapshot").bind(other,backup_path().path_join("other-"+other.get_file()),str(local.get("commit","")),reason))
		if not other_result is Dictionary or not other_result.get("ok",false):
			status.text="Не удалось защитить вторую папку карьер · операция отменена"
			return false
		total+=int(other_result.get("count",0))
		log_download("Резервная копия второй папки: "+JSON.stringify(other_result))
	status.text="Сохранения не найдены" if total==0 else "Резервная копия проверена · файлов: %d"%total
	return true

func manual_backup() -> void:
	if busy or _game_running():
		if is_instance_valid(tab_status): tab_status.text="Сначала закрой игру и заверши обновление"
		return
	busy=true
	refresh()
	await backup_career("manual")
	busy=false
	if is_instance_valid(tab_status): tab_status.text=status.text
	refresh()

func show_storage(target: Label) -> void:
	if not is_instance_valid(target): return
	if busy or _game_running() or storage_worker!=null:
		target.text="Диск: завершите текущую операцию для проверки"
		return
	storage_worker=Thread.new()
	if storage_worker.start(Callable(Maintenance,"storage").bind(U.root()))!=OK:
		storage_worker=null
		target.text="Не удалось проверить диск"
		return
	while storage_worker.is_alive(): await get_tree().process_frame
	var data: Dictionary=storage_worker.wait_to_finish()
	storage_worker=null
	if is_instance_valid(target):
		target.text="Версий: %d · Занято %.1f МБ · Свободно %.1f ГБ"%[data["versions"],float(data["bytes"])/1048576.0,float(data["free"])/1073741824.0]

func open_link(path: String) -> void:
	var result := _open_external(path)
	var message := "Открыто" if result == OK else "Не удалось открыть: " + path
	if is_instance_valid(tab_status): tab_status.text = message
	else: status.text = message

func open_folder(path: String) -> void:
	if DirAccess.make_dir_recursive_absolute(path)!=OK:
		if is_instance_valid(tab_status): tab_status.text = "Не удалось создать папку"
		else: status.text = "Не удалось создать папку"
		return
	open_link(ProjectSettings.globalize_path(path))

func open_save_folder() -> void:
	# Career slots live in the game data directory, not the launcher or install folder.
	open_folder(game_data_path().path_join("careers"))

func open_screenshots() -> void:
	open_folder(game_data_path().path_join("screenshots"))

func capture_launcher() -> void:
	show_tab(0)
	if DisplayServer.get_name()=="headless":
		status.text = "Снимок требует графического режима"
		return
	await RenderingServer.frame_post_draw
	var folder := game_data_path().path_join("screenshots")
	var result := DirAccess.make_dir_recursive_absolute(folder)
	if result==OK:
		result = get_viewport().get_texture().get_image().save_png(folder.path_join("launcher-%d.png" % Time.get_ticks_msec()))
	status.text = "Скриншот сохранён" if result==OK else "Не удалось сохранить скриншот"


# Stable metadata describes the exact installed EXE. An older local manifest
# may borrow metadata only when the remote commit AND both hashes match.
func _compute_manifest() -> Dictionary:
	if local.get("native_cuda")==true and local.get("compute_benchmark_v1")==true: return local
	if not U.valid(local) or not U.valid(remote) or local.get("commit")!=remote.get("commit"): return local
	for name in U.FILES:
		if local["files"][name].get("sha256")!=remote["files"][name].get("sha256") or int(local["files"][name].get("size",0))!=int(remote["files"][name].get("size",0)): return local
	# Only merge metadata from byte-identical releases, never replace known flags
	# with absent fields from an older remote schema.
	var merged := local.duplicate(true)
	for key in ["native_cuda","native_cuda_arch","native_cuda_min_driver","compute_benchmark_v1"]:
		if remote.has(key): merged[key]=remote[key]
	return merged

func _has_cuda_payload() -> bool:
	return _compute_manifest().get("native_cuda")==true

# Show preference separately from availability. A CUDA-containing package
# does not establish that the current hardware can run its kernels.
func _start_gpu_probe(force: bool=false) -> void:
	if OS.get_name()!="Windows" or gpu_probe_pid>0: return
	if not force and gpu_probe_finished>=0 and Time.get_ticks_msec()-gpu_probe_finished<60000: return
	# Never trust an old successful probe if the new query cannot start.
	gpu_probe_raw={}
	gpu_probe_finished=-1
	gpu_probe_path=ProjectSettings.globalize_path("user://gpu-probe-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()])
	gpu_probe_started=Time.get_ticks_msec()
	gpu_probe_pid=GPUProbe.start(gpu_probe_path)
	if gpu_probe_pid<=0: gpu_probe_finished=Time.get_ticks_msec()
	refresh_compute_mode()

func _poll_gpu_probe() -> void:
	if gpu_probe_pid<=0: return
	if OS.is_process_running(gpu_probe_pid):
		if Time.get_ticks_msec()-gpu_probe_started<15000: return
		OS.kill(gpu_probe_pid)
		gpu_probe_pid=-1
		gpu_probe_finished=Time.get_ticks_msec()
		gpu_probe_raw={"state":"timeout"}
		DirAccess.remove_absolute(gpu_probe_path)
		refresh_compute_mode()
		return
	gpu_probe_pid=-1
	gpu_probe_finished=Time.get_ticks_msec()
	gpu_probe_raw={}
	if FileAccess.file_exists(gpu_probe_path):
		var file:=FileAccess.open(gpu_probe_path,FileAccess.READ)
		if file!=null:
			if file.get_length()<=65536:
				var parsed: Variant=JSON.parse_string(file.get_as_text())
				if parsed is Dictionary: gpu_probe_raw=parsed
			file.close()
		DirAccess.remove_absolute(gpu_probe_path)
	refresh_compute_mode()

func _gpu_state() -> Dictionary:
	if OS.get_name()!="Windows": return {"state":"unsupported","name":_compute_adapter(),"reason":"CUDA доступна только на Windows x64"}
	if gpu_probe_pid>0: return {"state":"pending","name":_compute_adapter(),"reason":"Проверяем видеокарты и драйвер…"}
	var info:=GPUProbe.evaluate(gpu_probe_raw,_compute_manifest())
	if str(info.get("name","")).is_empty(): info["name"]=_compute_adapter()
	return info

func _cuda_selectable() -> bool:
	return U.valid(local) and _has_cuda_payload() and _gpu_state().get("state")=="supported"

func _await_gpu_probe(force: bool=false) -> void:
	_start_gpu_probe(force)
	while gpu_probe_pid>0:
		await get_tree().process_frame
		_poll_gpu_probe()

func _compute_availability() -> String:
	var info:=_gpu_state()
	if not U.valid(local): return "Игра ещё не установлена"
	if not _has_cuda_payload(): return "В установленной версии нет CUDA-модуля · "+str(info["reason"])
	return str(info["reason"])

func _gpu_color() -> Color:
	var state:=str(_gpu_state().get("state","unknown"))
	if state=="unsupported": return GPU_RED
	if state=="supported" and _has_cuda_payload(): return GREEN
	return GPU_AMBER

func _compute_result_text() -> String:
	if last_compute_commit!=str(local.get("commit","")) or last_compute_result.is_empty(): return "Проверка совместимости при запуске"
	return last_compute_result

func _compute_requirements() -> String:
	var info := _compute_manifest()
	var arch := str(info.get("native_cuda_arch",""))
	var targets: Array[String]=[]
	for raw in arch.split(";",false):
		var sm := raw.get_slice("-",0)
		if not sm.is_valid_int() or sm.length()<2 or sm.length()>3: continue
		var text := sm.left(-1)+"."+sm.right(1)
		if text not in targets: targets.append(text)
	var architectures := "SM "+", ".join(targets) if not targets.is_empty() else "SM 7.5 / 8.0 / 8.6 / 8.9 / 9.0"
	var minimum: Variant=info.get("native_cuda_min_driver",0)
	var driver := "Актуальный драйвер NVIDIA"
	if (minimum is int or minimum is float) and is_finite(float(minimum)) and minimum>=1000 and minimum<=99999:
		var api := int(minimum)
		driver="Драйвер с CUDA API %d.%d+"%[floori(float(api)/1000.0),floori(float(api%1000)/10.0)]
	return architectures+" · "+driver

func _compute_adapter() -> String:
	if DisplayServer.get_name()=="headless": return "Адаптер отрисовки не определён"
	var adapter := RenderingServer.get_video_adapter_name().strip_edges()
	return adapter if not adapter.is_empty() else "Адаптер отрисовки не определён"

func refresh_compute_mode() -> void:
	if not is_instance_valid(compute_mode_button): return
	var locked := busy or _game_running()
	var cuda_available := _cuda_selectable()
	var cuda_chosen := compute_mode=="cuda" and cuda_available
	var checking := compute_mode=="cuda" and gpu_probe_pid>0
	compute_mode_button.disabled=locked
	var mode_text := "Проверка GPU…" if checking else ("CUDA Beta" if cuda_chosen else "CPU Stable")
	launcher_home.set_compute_caption(mode_text)
	_refresh_gpu_dialog()
	compute_mode_button.tooltip_text="Текущий режим: "+mode_text+" · Нажми, чтобы выбрать режим\n"+_compute_availability()
	if selected_tab==4 and is_instance_valid(overlay):
		var summary := overlay.find_child("SettingsComputeState",true,false) as Label
		var detail := overlay.find_child("SettingsComputeDetail",true,false) as Label
		var action := overlay.find_child("SettingsComputeMode",true,false) as Button
		if is_instance_valid(summary): summary.text="CUDA Beta · выбрана" if cuda_chosen else "CPU Stable · выбран"
		if is_instance_valid(detail):
			detail.text=_compute_result_text() if cuda_available and not last_compute_result.is_empty() else _compute_availability()
			detail.add_theme_color_override("font_color",_gpu_color())
			detail.tooltip_text=detail.text
			detail.mouse_filter=Control.MOUSE_FILTER_PASS
		if is_instance_valid(action): action.disabled=locked

# Failed settings writes leave the previous preference intact. A hardware
# fallback remains CPU-safe in memory even if its own disk write fails.
func _commit_compute_mode(value: String) -> bool:
	var previous := compute_mode
	compute_mode=value
	if not _save_settings():
		compute_mode=previous
		settings["compute_mode"]=previous
		details.text="Режим не изменён · проверь доступ к настройкам"
		refresh()
		return false
	last_compute_result=""
	last_compute_commit=""
	return true

func select_cpu_mode() -> void:
	if busy or _game_running(): return
	if not _commit_compute_mode("cpu"): return
	status.text="Выбран CPU · Stable"
	details.text="Вычисления симуляции на процессоре; CUDA отключена"
	refresh()

func _lab_button(b: Button, fill: String, edge: String) -> void:
	var bg := Color(fill)
	var border := Color(edge)
	for key in ["normal","hover","pressed"]:
		var color := bg if key=="normal" else (bg.lightened(0.13) if key=="hover" else bg.darkened(0.13))
		b.add_theme_stylebox_override(key,style(color,border,7))
	b.add_theme_stylebox_override("disabled",style(bg.darkened(0.22),border.darkened(0.4),7))
	b.add_theme_color_override("font_disabled_color",Color("a3b1c8"))
	b.add_theme_font_size_override("font_size",15)

# Container-owned sizes: theme minimums and DPI can never move a control over
# its neighbour. Only the scroll viewport is explicitly sized.
func _lab_surface(parent: Control, fill: String, edge: String, spacing: int = 8) -> VBoxContainer:
	var surface := PanelContainer.new()
	surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := style(Color(fill),Color(edge),10)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		skin.set_content_margin(side,12.0)
	surface.add_theme_stylebox_override("panel",skin)
	parent.add_child(surface)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",spacing)
	surface.add_child(body)
	return body

func _lab_text(parent: Control, value: String, px: int, tint: Color, bold: bool=false) -> Label:
	var item := label(value,Rect2(),px,tint,bold,parent)
	item.clip_text=false
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return item

func _lab_action(parent: Control, value: String, action: Callable, fill: String, edge: String, minimum: int=36) -> Button:
	var item := button(value,Rect2(),action,false,parent)
	_lab_button(item,fill,edge)
	item.custom_minimum_size.y=minimum
	item.clip_text=true
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return item

func _lab_meter(parent: Control, node_name: String, tint: String, minimum: int) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.name=node_name
	meter.show_percentage=false
	meter.custom_minimum_size.y=minimum
	meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for key in ["background","fill"]:
		var color := Color("1d3049") if key=="background" else Color(tint)
		var skin := style(color,color,4)
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: skin.set_content_margin(side,0.0)
		meter.add_theme_stylebox_override(key,skin)
	parent.add_child(meter)
	return meter

func show_cuda_mode() -> void:
	if busy or _game_running(): return
	_start_gpu_probe()
	_bench_restore()
	var existing := get_node_or_null("CudaComputeMode") as AcceptDialog
	if is_instance_valid(existing):
		existing.popup_centered()
		return
	var dialog := AcceptDialog.new()
	dialog.name="CudaComputeMode"
	dialog.title="Производительность"
	dialog.borderless=true
	dialog.unresizable=true
	dialog.theme=dialog_theme()
	var shell := style(Color("0b1321"),Color("56f5c5"),14)
	shell.set_border_width_all(2)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: shell.set_content_margin(side,14.0)
	dialog.add_theme_stylebox_override("panel",shell)
	dialog.get_ok_button().hide()
	var view_size := get_viewport_rect().size
	var screen_size := Vector2(DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size)
	var width := clampf(minf(view_size.x,screen_size.x)-72.0,320.0,820.0)
	var height := clampf(minf(view_size.y,screen_size.y)-100.0,260.0,680.0)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(width,height)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",10)
	scroll.add_child(content)

	var head := _lab_surface(content,"14233b","355071",4)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	head.add_child(header)
	_lab_text(header,"ECS  /  ПРОИЗВОДИТЕЛЬНОСТЬ",14,Color("56f5c5"),true)
	var close := _lab_action(header,"×",func(): bench_cancel=true; dialog.queue_free(),"20344b","49647f",32)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.custom_minimum_size.x=38
	close.tooltip_text="Закрыть · активный тест будет отменён"
	_lab_text(head,"Выбери вычислительный режим",24,WHITE,true)
	var hardware := _lab_text(head,"Видеокарта: "+str(_gpu_state()["name"]),14,WHITE,true)
	hardware.name="DetectedGPU"
	hardware.mouse_filter=Control.MOUSE_FILTER_PASS
	var cards: BoxContainer = HBoxContainer.new() if width>=690.0 else VBoxContainer.new()
	cards.add_theme_constant_override("separation",10)
	content.add_child(cards)
	var cpu_chosen := compute_mode=="cpu"
	var cuda_available := _cuda_selectable()
	var cpu_card := _lab_surface(cards,"10263b","62b5f6" if cpu_chosen else "294e70",6)
	var gpu_card := _lab_surface(cards,"10302e","56f5c5" if not cpu_chosen else "266358",6)
	_lab_text(cpu_card,"01 / СТАБИЛЬНАЯ ВЕРСИЯ",12,Color("79c9ff"),true)
	_lab_text(cpu_card,"CPU · Стабильный",21,WHITE,true)
	_lab_text(cpu_card,"Расчёты на процессоре · AMD / Intel",14,Color("b8d7f0"))
	_lab_text(cpu_card,"Рекомендуемый режим по умолчанию",13,Color("83b4df"))
	var cpu_action := _lab_action(cpu_card,"●  Выбран" if cpu_chosen else "Выбрать CPU",func(): dialog.queue_free(); select_cpu_mode(),"1c4568","4f9bd9")
	cpu_action.name="ChooseComputeCPU"
	cpu_action.disabled=cpu_chosen
	_lab_text(gpu_card,"02 / БЕТА-ВЕРСИЯ",12,Color("56f5c5"),true)
	_lab_text(gpu_card,"CUDA · CPU/GPU",21,WHITE,true)
	_lab_text(gpu_card,"Подходящие пакеты FACEIT / DM — на GPU",14,Color("c2ffed"))
	var gpu_badge := _lab_text(gpu_card,"",13,GREEN,true)
	gpu_badge.name="GPUCompatibility"
	var gpu_action := _lab_action(gpu_card,"●  Выбран" if not cpu_chosen else ("Выбрать CUDA" if cuda_available else "CUDA недоступна"),func(): dialog.queue_free(); enable_cuda_mode(),"175143","47bda5")
	gpu_action.name="ChooseComputeCUDA"
	gpu_action.disabled=not cpu_chosen or not cuda_available

	var lab := _lab_surface(content,"111e32","39577a",8)
	_lab_text(lab,"03 / ПРОВЕРКА",12,Color("56f5c5"),true)
	_lab_text(lab,"Сравнение вычислений",23,WHITE,true)
	var run := _lab_action(lab,"▶  ЗАПУСТИТЬ БЕНЧМАРК",_start_benchmark,"175143","56f5c5",40)
	run.name="RunComputeBenchmark"
	_lab_meter(lab,"BenchmarkProgress","56f5c5",9)
	var stage := _lab_text(lab,"",14,Color("bbd5ed"),true)
	stage.name="BenchmarkStage"
	var cpu_line := _lab_text(lab,"",14,Color("87caff"),true)
	cpu_line.name="BenchmarkCPU"
	_lab_meter(lab,"BenchmarkCPUBar","65b9f4",6)
	var gpu_line := _lab_text(lab,"",14,Color("56f5c5"),true)
	gpu_line.name="BenchmarkCUDA"
	_lab_meter(lab,"BenchmarkCUDABar","56f5c5",6)
	var advice := _lab_text(lab,"",14,Color("92baff"),true)
	advice.name="BenchmarkAdvice"
	_lab_text(lab,"Одинаковые входные данные · реальные ядра · задержка p95 · без загрузки карьеры",12,Color("8da9c9"))
	var logs := _lab_action(lab,"Открыть папку отчётов",func(): open_folder(ProjectSettings.globalize_path("user://benchmarks")),"1c3046","426383",32)
	logs.name="BenchmarkLogs"

	var footer := _lab_surface(content,"101a2a","29415a",5)
	var available := _lab_text(footer,_compute_availability(),14,_gpu_color(),true)
	available.name="ComputePackageStatus"
	var requirements := _lab_text(footer,_compute_requirements(),12,Color("a3b8d0"))
	requirements.tooltip_text=requirements.text
	var retry:=_lab_action(footer,"↻ Проверить GPU",func(): gpu_probe_finished=-1; _start_gpu_probe(),"1c3046","426383",32)
	retry.name="RetryGPUProbe"
	_lab_text(footer,"Можно без CUDA Toolkit · есть резервный режим CPU · карьера копируется до перехода на CUDA",12,Color("a3b8d0"))
	dialog.confirmed.connect(func(): bench_cancel=true; dialog.queue_free())
	dialog.canceled.connect(func(): bench_cancel=true; dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered(Vector2i(int(width+32),int(height+38)))
	_refresh_gpu_dialog()
	_bench_render()

func _bench_capable() -> bool:
	return OS.get_name()=="Windows" and U.valid(local) and U.standalone(local) and _compute_manifest().get("compute_benchmark_v1")==true

func _bench_report_valid(report: Variant) -> bool:
	if not report is Dictionary or report.get("state")!="done" or not report.get("results") is Dictionary: return false
	var results: Dictionary=report["results"]
	for key in ["faceit","dm"]:
		var row: Variant=results.get(key)
		if not row is Dictionary or not U.hex(str(row.get("reference_sha256","")),64): return false
		for field in ["per_second","events_per_second","p95_ms","gpu_jobs","jobs","mismatch"]:
			var v: Variant=row.get(field)
			if not (v is int or v is float) or not is_finite(float(v)) or float(v)<0.0: return false
		if float(row["per_second"])<=0.0 or float(row["jobs"])<=0.0 or float(row["gpu_jobs"])>float(row["jobs"]): return false
	return true

func _bench_adapter_key() -> String:
	var info := _gpu_state()
	return str(info.get("name",""))+" | "+str(info.get("reason",""))+" | "+OS.get_processor_name()+" | "+str(OS.get_processor_count())

func _bench_restore() -> void:
	if bench_active: return
	var commit := str(local.get("commit",""))
	var adapter := _bench_adapter_key()
	if bench_commit==commit and bench_gpu==adapter: return
	bench_cpu={}
	bench_cuda={}
	bench_progress=0.0
	bench_message=""
	bench_commit=commit
	bench_gpu=adapter
	var cached := U.read("user://benchmarks/last-result.json")
	if cached.get("commit")==commit and cached.get("gpu")==adapter and _bench_report_valid(cached.get("cpu")):
		bench_cpu=cached["cpu"]
		if _bench_report_valid(cached.get("cuda")): bench_cuda=cached["cuda"]
		else: bench_message="Сохранённый CPU-результат · CUDA не измерена"
		bench_progress=1.0

func _bench_line(report: Dictionary) -> String:
	if not _bench_report_valid(report): return "—"
	var r: Dictionary=report.get("results",{})
	var f: Dictionary=r.get("faceit",{})
	var d: Dictionary=r.get("dm",{})
	return "FACEIT %.0f раунд/с  ·  DM %.0f событий/с  ·  p95 %.1f / %.1f мс" % [float(f.get("per_second",0)),float(d.get("events_per_second",0)),float(f.get("p95_ms",0)),float(d.get("p95_ms",0))]

func _bench_comparison() -> Dictionary:
	if not _bench_report_valid(bench_cpu) or not _bench_report_valid(bench_cuda): return {}
	return ComputeBenchmarkResult.compare(bench_cpu,bench_cuda)

func _bench_advice(comparison: Variant = null) -> String:
	if not bench_message.is_empty(): return bench_message
	var result: Dictionary = _bench_comparison() if comparison==null else comparison
	return str(result.get("advice",""))

func _bench_render() -> void:
	var dialog:=get_node_or_null("CudaComputeMode") as AcceptDialog
	if not is_instance_valid(dialog): return
	var run:=dialog.find_child("RunComputeBenchmark",true,false) as Button
	var bar:=dialog.find_child("BenchmarkProgress",true,false) as ProgressBar
	var stage:=dialog.find_child("BenchmarkStage",true,false) as Label
	var cpu_line:=dialog.find_child("BenchmarkCPU",true,false) as Label
	var gpu_line:=dialog.find_child("BenchmarkCUDA",true,false) as Label
	var advice:=dialog.find_child("BenchmarkAdvice",true,false) as Label
	if not is_instance_valid(run): return
	run.disabled=not bench_active and (not _bench_capable() or busy or _game_running() or checking_remote)
	run.text=("ОТМЕНА…" if bench_cancel else "■ ОСТАНОВИТЬ ТЕСТ") if bench_active else "▶  ЗАПУСТИТЬ БЕНЧМАРК"
	if bench_active and bench_cancel: run.disabled=true
	run.tooltip_text="CPU + CUDA: по 28 с нагрузки + запуск и проверка файлов" if _bench_capable() else "Обнови игру до версии с проверкой производительности"
	bar.value=bench_progress*100.0
	if bench_active:
		var elapsed := maxi(0,(Time.get_ticks_msec()-bench_started_ms)/1000)
		var mode_text := "CPU" if bench_stage=="cpu" else "CUDA"
		var phase_text: String = {"faceit":"FACEIT","dm":"DM"}.get(str(bench_report.get("phase","")),"")
		var activity_text: String = {"startup":"запуск ядра","reference":"подготовка эталона","warmup":"прогрев","sample":"измерение"}.get(str(bench_report.get("step","")),bench_phase)
		stage.text=("%s · %s %s · %d с · %d задач" % [mode_text,phase_text,activity_text,elapsed,int(bench_report.get("jobs",0))]).strip_edges()
		if bench_report.has("progress"): stage.text+=" · %d%%"%int(float(bench_report["progress"])*100.0)
	else:
		stage.text=bench_message if not bench_message.is_empty() else ("Тест готов · 28 с нагрузки на режим" if _bench_capable() else "Для бенчмарка нужна новая установленная сборка")
	if not bench_active and bench_progress>=1.0: stage.text="Результат · %d CPU-потоков · производительность ядер, не FPS"%int(bench_cpu.get("workers",0))
	if _bench_report_valid(bench_cpu): stage.tooltip_text=str(bench_cpu.get("cpu",""))+" · SHA "+bench_commit.left(12)
	stage.mouse_filter=Control.MOUSE_FILTER_PASS
	cpu_line.text="CPU    "+_bench_line(bench_cpu)
	var comparison := _bench_comparison()
	var detail := str(comparison.get("detail",""))
	gpu_line.text=detail if not detail.is_empty() else "CPU + CUDA  "+_bench_line(bench_cuda)
	var cpu_bar:=dialog.find_child("BenchmarkCPUBar",true,false) as ProgressBar
	var cuda_bar:=dialog.find_child("BenchmarkCUDABar",true,false) as ProgressBar
	var cpu_score:=1.0 if _bench_report_valid(bench_cpu) else 0.0
	var cuda_score:=float(comparison.get("score",0.0))
	var max_score:=maxf(1.0,cuda_score)
	if is_instance_valid(cpu_bar): cpu_bar.value=100.0*cpu_score/max_score
	if is_instance_valid(cuda_bar): cuda_bar.value=100.0*cuda_score/max_score
	advice.text=_bench_advice(comparison)
	advice.visible=not advice.text.is_empty() and (bench_active or advice.text!=stage.text)
	advice.tooltip_text=advice.text
	advice.mouse_filter=Control.MOUSE_FILTER_PASS
	var cpu_action:=dialog.find_child("ChooseComputeCPU",true,false) as Button
	var gpu_action:=dialog.find_child("ChooseComputeCUDA",true,false) as Button
	if is_instance_valid(cpu_action): cpu_action.disabled=bench_active or compute_mode=="cpu"
	if is_instance_valid(gpu_action) and bench_active: gpu_action.disabled=true

func _bench_latest_report(path: String,mode: String) -> Dictionary:
	var latest := {}
	for candidate in [path,path+".next.json"]:
		var data := U.read(candidate)
		if int(data.get("protocol",0))!=1 or data.get("mode")!=mode: continue
		if latest.is_empty() or int(data.get("sequence",0))>int(latest.get("sequence",0)):
			latest=data
	return latest

func _bench_error(message: String, log_path: String) -> Dictionary:
	var detail := ""
	var file := FileAccess.open(log_path,FileAccess.READ)
	if file!=null:
		file.seek(maxi(0,file.get_length()-8192))
		var tail := file.get_as_text()
		file.close()
		for line in tail.split("\n"):
			var clean := line.strip_edges()
			if clean.begins_with("SCRIPT ERROR") or clean.begins_with("ERROR:") or clean.contains("Parse Error"):
				detail=clean.left(220)
	if not detail.is_empty(): message+=" · "+detail
	return {"state":"error","error":message,"log":log_path}

func _bench_run_mode(mode: String,path: String,base: float,span: float) -> Dictionary:
	bench_stage=mode
	bench_phase="запуск игрового процесса"
	bench_report={}
	bench_started_ms=Time.get_ticks_msec()
	_bench_render()
	var report:=bench_base+"-"+mode+".json"
	var log_path:=bench_base+"-"+mode+".log"
	# Release templates reject --scene before any GDScript runs. Use the
	# packaged main scene's early headless benchmark dispatch instead.
	var args:=PackedStringArray(["--headless","--max-fps","60","--log-file",log_path,"--","--ftl-benchmark",mode,report])
	bench_pid=OS.create_process(path,args)
	if bench_pid<=0: return _bench_error("Не удалось создать процесс",log_path)
	var started:=Time.get_ticks_msec()
	var last_seen:=started
	var signature := ""
	var terminal_since := -1
	while true:
		var now:=Time.get_ticks_msec()
		var data:=_bench_latest_report(report,mode)
		if not data.is_empty():
			var next_signature := JSON.stringify(data)
			if next_signature!=signature:
				last_seen=now
				signature=next_signature
			bench_report=data
			bench_progress=base+span*clampf(float(data.get("progress",0)),0.0,1.0)
			if data.get("state") in ["done","error","unavailable"] and terminal_since<0: terminal_since=now
		_bench_render()
		var running:=OS.is_process_running(bench_pid)
		if bench_cancel:
			if running: OS.kill(bench_pid)
			bench_pid=-1
			return {"state":"cancelled","error":"Отмена"}
		if not running:
			bench_pid=-1
			if data.is_empty(): return _bench_error("Игра завершилась без отчёта",log_path)
			if data.get("state")=="done" and not _bench_report_valid(data): return _bench_error("Некорректный отчёт измерения",log_path)
			if data.get("state") not in ["done","error","unavailable"]: return _bench_error("Процесс завершился до конца измерения",log_path)
			return data
		var stalled := now-last_seen>(30000 if data.is_empty() else 18000)
		if now-started>90000 or (terminal_since>=0 and now-terminal_since>8000) or (terminal_since<0 and stalled):
			OS.kill(bench_pid)
			bench_pid=-1
			return _bench_error("Нет ответа при запуске" if data.is_empty() else "Процесс перестал обновлять отчёт ("+str(data.get("step","измерение"))+")",log_path)
		await get_tree().create_timer(0.25).timeout
	return {}

func _start_benchmark() -> void:
	if bench_active:
		bench_cancel=true
		return
	if not _bench_capable() or busy or _game_running() or checking_remote or manual_self_pending: return
	busy=true
	bench_active=true
	bench_cancel=false
	bench_progress=0.0
	bench_message=""
	bench_stage="cpu"
	bench_phase="проверка целостности установленной игры"
	bench_started_ms=Time.get_ticks_msec()
	bench_report={}
	bench_cpu={}
	bench_cuda={}
	refresh()
	_bench_render()
	var manifest:=local.duplicate(true)
	var verified: Variant=await run_disk(Callable(U,"verify_launch").bind(manifest))
	if verified!=true or bench_cancel:
		bench_message="Тест отменён" if bench_cancel else "Файлы игры повреждены · проверь установку"
	else:
		bench_phase="проверка совместимости CUDA"
		_bench_render()
		if _has_cuda_payload(): await _await_gpu_probe()
		var use_cuda:=_cuda_selectable()
		bench_commit=str(manifest["commit"])
		bench_gpu=_bench_adapter_key()
		var root:=ProjectSettings.globalize_path("user://benchmarks")
		if DirAccess.make_dir_recursive_absolute(root)!=OK:
			bench_message="Нет доступа к папке результатов"
		elif not bench_cancel:
			bench_base=root.path_join("run-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
			var path:=ProjectSettings.globalize_path(U.file_path(U.directory(manifest),manifest,"NextRound.exe"))
			bench_cpu=await _bench_run_mode("cpu",path,0.0,0.5 if use_cuda else 1.0)
			if bench_cpu.get("state")=="done" and not bench_cancel and use_cuda:
				bench_cuda=await _bench_run_mode("cuda",path,0.5,0.5)
			if bench_cancel: bench_message="Тест отменён · режим не изменён"
			elif bench_cpu.get("state")!="done": bench_message="CPU: "+str(bench_cpu.get("error","тест не завершён"))
			elif not use_cuda: bench_message="CPU измерен · CUDA недоступна на этой системе"
			elif bench_cuda.get("state")!="done": bench_message="CUDA: "+str(bench_cuda.get("error","тест не завершён"))
			else: bench_progress=1.0
			if _bench_report_valid(bench_cpu) and not bench_cancel:
				U.atomic_write(root.path_join("last-result.json"),{"commit":manifest["commit"],"gpu":bench_gpu,"timestamp":Time.get_datetime_string_from_system(),"cpu":bench_cpu,"cuda":bench_cuda,"summary":_bench_advice()})
		else: bench_message="Тест отменён"
	bench_active=false
	busy=false
	bench_cancel=false
	bench_phase=""
	refresh()
	_bench_render()
	log_download("Performance Lab: "+_bench_advice())

func _refresh_gpu_dialog() -> void:
	var dialog:=get_node_or_null("CudaComputeMode") as AcceptDialog
	if not is_instance_valid(dialog): return
	var info:=_gpu_state()
	var state:=str(info["state"])
	var color:=_gpu_color()
	var hardware:=dialog.find_child("DetectedGPU",true,false) as Label
	var badge_label:=dialog.find_child("GPUCompatibility",true,false) as Label
	var available:=dialog.find_child("ComputePackageStatus",true,false) as Label
	var action:=dialog.find_child("ChooseComputeCUDA",true,false) as Button
	var retry:=dialog.find_child("RetryGPUProbe",true,false) as Button
	if is_instance_valid(hardware):
		hardware.text="Видеокарта: "+str(info["name"])
		hardware.tooltip_text=hardware.text+" · "+str(info["reason"])
		hardware.add_theme_color_override("font_color",color)
	if is_instance_valid(badge_label):
		badge_label.text="● Поддерживается" if state=="supported" else ("● Не поддерживается" if state=="unsupported" else ("● Проверяем…" if state=="pending" else "● Не подтверждено"))
		badge_label.add_theme_color_override("font_color",color)
	if is_instance_valid(available):
		available.text=_compute_availability()
		available.add_theme_color_override("font_color",color)
		available.tooltip_text=available.text
		available.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		available.mouse_filter=Control.MOUSE_FILTER_PASS
	if is_instance_valid(action):
		var selectable := _cuda_selectable()
		action.disabled=compute_mode=="cuda" or not selectable or busy or _game_running()
		action.text="● Выбран" if compute_mode=="cuda" and selectable else ("Выбрать CUDA" if selectable else ("Проверяем…" if state=="pending" else "CUDA недоступна"))
	if is_instance_valid(retry): retry.disabled=bench_active or gpu_probe_pid>0 or OS.get_name()!="Windows"
	if not bench_active: _bench_restore()
	_bench_render()

func enable_cuda_mode() -> void:
	if busy or _game_running() or compute_mode=="cuda": return
	busy=true
	await _await_gpu_probe()
	busy=false
	if not _cuda_selectable():
		status.text="CUDA недоступна · режим не изменён"
		details.text=_compute_availability()
		refresh()
		return
	# Keep the existing verified snapshot before opting into experimental
	# gameplay. Merely opening the chooser never copies careers.
	busy=true
	refresh()
	if not await backup_career("cuda-mode"):
		busy=false
		refresh()
		return
	busy=false
	if not _commit_compute_mode("cuda"): return
	status.text="Выбран CUDA · Beta"
	details.text="GPU и драйвер совместимы · повторная проверка перед запуском"
	refresh()

func update_available() -> bool:
	return online and U.valid(remote) and remote.get("commit")!=local.get("commit") and pinned_commit.is_empty()

func refresh_settings_summary() -> void:
	if selected_tab!=4 or not is_instance_valid(overlay): return
	var game_auto := overlay.find_child("SettingsAutoGameState",true,false) as Label
	var launcher_auto := overlay.find_child("SettingsAutoLauncherState",true,false) as Label
	if is_instance_valid(game_auto):
		game_auto.text="Игра  /  "+("Автоматически" if auto_update else "Вручную")
		game_auto.add_theme_color_override("font_color",GREEN if auto_update else MUTED)
	if is_instance_valid(launcher_auto):
		launcher_auto.text="Лаунчер  /  "+("Автоматически" if auto_self else "Вручную")
		launcher_auto.add_theme_color_override("font_color",GREEN if auto_self else MUTED)

func refresh_hero_state(installed_ok: bool, remote_ok: bool, same_build: bool) -> void:
	var caption := "Установлена"
	var tint := LauncherHome.MUTED
	var glyph := "check"
	if launching or (game_pid>0 and not game_ready):
		caption="Запуск игры"
		tint=LauncherHome.BLUE
		glyph="clock"
	elif _game_running():
		caption="Игра запущена"
		tint=LauncherHome.GREEN
	elif busy:
		caption="Идёт операция"
		tint=LauncherHome.BLUE
		glyph="download" if patch_active else "clock"
	elif not pinned_commit.is_empty() and installed_ok:
		caption="Версия зафиксирована"
		tint=LauncherHome.BLUE
		glyph="shield"
	elif not pending_patch.is_empty():
		caption="Незавершённый патч"
		tint=LauncherHome.BLUE
		glyph="pause"
	elif not installed_ok:
		caption="Не установлена"
		tint=LauncherHome.BLUE
		glyph="download"
	elif same_build:
		caption="Актуальная версия"
		tint=LauncherHome.GREEN
	elif remote_ok and update_available():
		caption="Доступно обновление"
		tint=LauncherHome.BLUE
		glyph="download"
	launcher_home.set_indicator(caption,tint,glyph)

func refresh() -> void:
	# Build numbers are presentation only; equality still uses the complete SHA.
	var installed_ok := U.valid(local)
	var remote_ok := online and U.valid(remote)
	var same_build: bool = installed_ok and remote_ok and local["commit"] == remote["commit"]
	var installed_display := BuildInfo.installed_display(local,remote) if same_build else local
	_release_row(installed_label,installed_date_label,installed_display,installed_ok,"Не установлена")
	_release_row(available_label,available_date_label,remote,remote_ok,"—")
	if not remote_ok: available_label.tooltip_text = "Проверка релиза недоступна"
	available_label.add_theme_color_override("font_color",LauncherHome.GREEN if same_build else (LauncherHome.ACCENT if update_available() else LauncherHome.MUTED))
	launcher_home.refs.VersionLabel0.tooltip_text = installed_label.tooltip_text
	launcher_home.refs.OpenSavesHome.tooltip_text = game_data_path().path_join("careers")
	launcher_home.refs.VersionLabel1.tooltip_text = available_label.tooltip_text
	refresh_hero_state(installed_ok,remote_ok,same_build)
	var locked := busy or _game_running()
	if is_instance_valid(switch_button): switch_button.disabled=locked or manual_self_pending or patch_self_probe_running or bench_active
	self_button.disabled = (locked and not patch_active) or patch_pause_requested or manual_self_pending or not _self_supported()
	var target_version := SelfUpdate.product_label(self_remote)
	self_button.text = ("Обновить до "+target_version if not target_version.is_empty() and target_version!=_self_product_version() else "Обновить лаунчер") if self_available() else "Проверить лаунчер"
	self_button.tooltip_text = self_status if not self_status.is_empty() else ("Обновить лаунчер до "+target_version if self_available() else "Проверить обновление самого лаунчера")
	# A missing/corrupt install has an actionable Play response, never a silent button.
	play.disabled = (busy and not checking_remote) or _game_running() or not U.valid(local)
	repair.disabled = locked
	check_button.disabled = locked
	var starting := launching or (game_pid>0 and not game_ready)
	play.text = "ЗАПУСК…" if starting else ("Игра запущена" if _game_running() else "ИГРАТЬ")
	play.tooltip_text = "Запустить установленную версию без скачивания обновлений"
	if not installed_ok: play.tooltip_text="Сначала установи игру"
	elif _game_running(): play.tooltip_text="Игра запускается" if starting else "Игра уже запущена"
	elif play.disabled: play.tooltip_text="Дождись завершения текущей операции"
	_refresh_launch_recovery()
	var pending_number := int(BuildInfo.metadata(pending_patch).get("stable_number",0)) if not pending_patch.is_empty() else 0
	var remote_number := int(BuildInfo.metadata(remote).get("stable_number",0)) if remote_ok else 0
	var newer_patch_available: bool = not pending_patch.is_empty() and remote_ok and remote.get("commit")!=pending_patch.get("commit") and remote.get("commit")!=local.get("commit") and pinned_commit.is_empty()
	var update_glyph := "download" if not installed_ok or not pending_patch.is_empty() else "refresh"
	update_button.text = ("Продолжить №%d"%pending_number if pending_number>0 else "Продолжить") if not pending_patch.is_empty() else ("Установить" if not installed_ok else "Обновить")
	update_button.disabled = (locked or (installed_ok and (not pinned_commit.is_empty() or (pending_patch.is_empty() and remote_ok and same_build)))) and not patch_active
	if patch_active:
		update_glyph = "pause"
		update_button.text = "Пауза…" if patch_pause_requested else "Пауза"
		update_button.disabled = patch_pause_requested
	discard_patch.visible = selected_tab==0 and not pending_patch.is_empty()
	discard_patch.disabled = locked
	if newer_patch_available:
		discard_patch.text = "Скачать №%d"%remote_number if remote_number>0 else "Скачать новую"
		discard_patch.tooltip_text = "Заменить незавершённый патч №%d на проверенную версию №%d и сразу начать загрузку."%[pending_number,remote_number]
	else:
		discard_patch.text = "Сбросить патч"
		discard_patch.tooltip_text = "Отменить незавершённый патч. Чтобы продолжить его, нажми «ПРОДОЛЖИТЬ»."
	var update_primary := not installed_ok or update_available() or not pending_patch.is_empty()
	launcher_home.layout_actions(_game_running() and not starting,update_primary,update_glyph,self_available())
	if not pending_patch.is_empty():
		var pending_caption := "№%d"%pending_number if pending_number>0 else "выбранную версию"
		var newer_caption := " Для перехода на новую версию нажми нижнюю кнопку." if newer_patch_available else ""
		update_button.tooltip_text = "Продолжить загрузку "+pending_caption+" без повторного скачивания проверенных частей."+newer_caption
	else:
		update_button.tooltip_text = "Скачать проверенное обновление без автоматического запуска игры"
	if patch_active:
		update_button.tooltip_text = "Приостановить загрузку. Проверенные части останутся на диске."
		self_button.tooltip_text = "Приостановить игровой патч и проверить обновление лаунчера."
	launcher_home.set_online(online)
	_refresh_service_state()
	var feed := news_source()
	var items: Array=feed.get("news",[])
	news_title.text=BuildInfo.title(feed) if not feed.is_empty() else "Последняя версия игры"
	news_body.text=str(items[0]["title"]) if not items.is_empty() else "Важные изменения появятся в новостях."
	news_meta.text="ПОСЛЕДНЕЕ ОБНОВЛЕНИЕ" if items.is_empty() else str(items[0]["category"]).to_upper()+"    /    "+News.date_caption(str(items[0]["date"]))
	news_body.tooltip_text=str(items[0]["title"]) if not items.is_empty() else ""
	news_body.mouse_filter=Control.MOUSE_FILTER_PASS
	news_excerpt.text=str(items[0]["body"]) if not items.is_empty() else "Открой ленту новостей, чтобы узнать подробности."
	news_excerpt.tooltip_text=news_excerpt.text
	launcher_home.layout_news()
	if selected_tab==1: render_news()
	refresh_save_controls()
	refresh_settings_summary()
	refresh_compute_mode()

func self_available() -> bool:
	return SelfUpdate.valid(self_remote) and int(self_remote["number"])>_self_number()

func _fresh_self_pointer() -> String:
	var url:=_release_base()+SelfUpdate.POINTER
	# Keep the existing local integration fixtures' exact URL contract.
	if OS.has_environment("NR_LAUNCHER_TEST"): return url
	return url+"?ftl_check=%d-%d"%[int(Time.get_unix_time_from_system()*1000.0),Time.get_ticks_usec()]

func check_self(manual: bool = false) -> bool:
	if busy or _game_running() or not _self_supported(): return false
	last_self_check_ms=Time.get_ticks_msec()
	busy = true
	checking_remote = true
	var before_launch := launch_serial
	if manual: status.text = "Проверка версии лаунчера…"
	refresh()
	self_remote = {}
	var response: Array = await request_manifest(_fresh_self_pointer(),"Проверка лаунчера")
	if response[0]==HTTPRequest.RESULT_SUCCESS and response[1]==200:
		var parsed = JSON.parse_string(response[3].get_string_from_utf8())
		if SelfUpdate.valid(parsed): self_remote = parsed
		else: log_download("Проверка лаунчера: некорректный манифест")
	var target_version := SelfUpdate.product_label(self_remote)
	self_status = ("Доступно обновление лаунчера"+(" · "+target_version if not target_version.is_empty() else "")) if self_available() else ("Лаунчер актуален" if not self_remote.is_empty() else "Не удалось проверить версию лаунчера")
	if self_available() and int(self_remote["number"])==SelfUpdate.failed_number():
		self_status = "Предыдущая попытка не удалась · можно повторить вручную"
	if manual and before_launch==launch_serial and not _game_running(): status.text = self_status
	checking_remote = false
	busy = false
	refresh()
	return not self_remote.is_empty()

func self_action() -> void:
	if manual_self_pending or _game_running() or not _self_supported(): return
	if busy:
		if not patch_active: return
		manual_self_pending=true
		request_patch_pause()
		while busy: await get_tree().process_frame
		manual_self_pending=false
	# Always recheck the published pointer before a manual installation.
	if not await check_self(true): return
	if self_available(): await install_self()

func install_self(automatic: bool = false) -> bool:
	if busy or _game_running() or not _self_supported() or not self_available(): return false
	var m := self_remote.duplicate(true)
	var target := _self_target()
	var token := SelfUpdate.make_token()
	var part := SelfUpdate.staged(target,token)
	busy = true
	refresh()
	progress.value = 0
	percent.text = "0%"
	download_total = int(m["size"])
	download_done = 0
	start_ms = Time.get_ticks_msec()
	status.text = "Загрузка новой версии лаунчера…"
	var good := false
	if SelfUpdate.has_compressed(m):
		var packed := part + ".gz"
		download_total = int(m["compressed_size"])
		good = await download_self_asset(SelfUpdate.asset(_release_base(),m)+".gz",packed,download_total,str(m["compressed_sha256"]))
		if good:
			downloading = false
			status.text = "Распаковка и проверка лаунчера…"
			await get_tree().process_frame
			good = (await run_disk(Callable(SelfUpdate,"unpack").bind(packed,part,m)))==true
		DirAccess.remove_absolute(packed)
	if not good:
		download_total = int(m["size"])
		start_ms = Time.get_ticks_msec()
		status.text = "Загрузка новой версии лаунчера…"
		good = await download_self_asset(SelfUpdate.asset(_release_base(),m),part,download_total,str(m["sha256"]))
		good = good and SelfUpdate.verified(part,m)
	downloading = false
	if not good:
		DirAccess.remove_absolute(part)
		busy = false
		status.text = "Обновление лаунчера не прошло проверку"
		log_download("Самообновление: проверка файла не пройдена · версия %s"%str(m.get("number","?")))
		if not automatic: show_download_log()
		if not last_download_error.is_empty(): details.text = last_download_error
		refresh()
		return false
	progress.value = 100
	percent.text = "100%"
	status.text = "Обновление проверено · перезапуск…"
	details.text = "Сохранения и установленная игра не изменяются"
	if not _handoff_self(target,token,m):
		DirAccess.remove_absolute(part)
		busy = false
		status.text = "Не удалось заменить лаунчер · проверь папку"
		log_download("Самообновление: не удалось запустить замену EXE")
		if not automatic: show_download_log()
		refresh()
		return false
	return true

func log_download(message: String) -> void:
	if OS.has_environment("NR_LAUNCHER_TEST"): print("LAUNCHER: ",message)
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(DOWNLOAD_LOG) else FileAccess.WRITE
	var f := FileAccess.open(DOWNLOAD_LOG,mode)
	if f==null: return
	if f.get_length()>131072:
		f.close()
		f = FileAccess.open(DOWNLOAD_LOG,FileAccess.WRITE)
		if f==null: return
	f.seek_end()
	f.store_line(Time.get_datetime_string_from_system() + " | " + message)
	f.close()

func dialog_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font=Style.REG
	skin.default_font_size=17
	var surface := style(Color("111b2b"),Color("354c66"),12)
	surface.content_margin_left=16
	surface.content_margin_right=16
	surface.content_margin_top=14
	surface.content_margin_bottom=14
	skin.set_stylebox("panel","AcceptDialog",surface)
	skin.set_color("font_color","Label",WHITE)
	skin.set_color("font_color","Button",WHITE)
	skin.set_constant("buttons_separation","AcceptDialog",10)
	for state in ["normal","hover","pressed","disabled"]:
		var button_skin := style(Color("19273b") if state=="normal" else Color("113832"),Color("354c66") if state=="normal" else Color("47bda5"),8)
		button_skin.content_margin_left=14
		button_skin.content_margin_right=14
		button_skin.content_margin_top=8
		button_skin.content_margin_bottom=8
		skin.set_stylebox(state,"Button",button_skin)
	var focus := style(Color.TRANSPARENT,Color("92baff"),8)
	focus.set_border_width_all(2)
	skin.set_stylebox("focus","Button",focus)
	return skin

func show_download_log() -> void:
	var all := FileAccess.get_file_as_string(DOWNLOAD_LOG) if FileAccess.file_exists(DOWNLOAD_LOG) else "Загрузок пока не было"
	if FileAccess.file_exists(GAME_LOG):
		all+="\n--- Лог запуска игры ---\n"+FileAccess.get_file_as_string(GAME_LOG).right(65536)
	var existing := get_node_or_null("LaunchDiagnostics") as AcceptDialog
	if is_instance_valid(existing):
		var current := existing.get_node_or_null("DiagnosticLogText") as TextEdit
		if is_instance_valid(current):
			current.text=all
			current.set_caret_line(maxi(0,current.get_line_count()-1))
		existing.popup_centered()
		return
	var dialog := AcceptDialog.new()
	dialog.name = "LaunchDiagnostics"
	dialog.title = U.PRODUCT_NAME+" · Диагностика загрузки и запуска"
	dialog.theme=dialog_theme()
	dialog.ok_button_text="Закрыть"
	var viewer := TextEdit.new()
	viewer.name="DiagnosticLogText"
	viewer.editable = false
	viewer.custom_minimum_size = Vector2(780,350)
	viewer.add_theme_font_size_override("font_size",14)
	viewer.add_theme_color_override("font_color",Color("e8f2ff"))
	viewer.add_theme_color_override("font_readonly_color",Color("e8f2ff"))
	var log_skin := style(Color("090e19"),Color("283a51"),8)
	log_skin.content_margin_left=12
	log_skin.content_margin_right=12
	log_skin.content_margin_top=10
	log_skin.content_margin_bottom=10
	viewer.add_theme_stylebox_override("read_only",log_skin)
	viewer.text = all
	dialog.add_child(viewer)
	dialog.add_button("Копировать все",true,"copy")
	dialog.add_button("Открыть папку логов",true,"folder")
	if direct_launch_offered and not _use_opengl() and not _has_cuda_payload() and OS.get_name()=="Windows" and U.standalone(local) and U.launch_present(local) and not _game_running():
		dialog.add_button("Запустить EXE напрямую",true,"direct")
	dialog.custom_action.connect(func(action: StringName):
		if action==&"copy": DisplayServer.clipboard_set(viewer.text)
		elif action==&"folder": OS.shell_open(ProjectSettings.globalize_path("user://"))
		elif action==&"direct":
			dialog.hide()
			dialog.queue_free()
			launch_installed(true))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(850,460))
	viewer.set_caret_line(maxi(0,viewer.get_line_count()-1))

func transfer_error(result: int, code: int) -> String:
	if code>=400: return "HTTP %d" % code
	match result:
		HTTPRequest.RESULT_CANT_CONNECT: return "Нет соединения"
		HTTPRequest.RESULT_CANT_RESOLVE: return "Ошибка DNS"
		HTTPRequest.RESULT_CONNECTION_ERROR: return "Обрыв соединения"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "Ошибка TLS"
		HTTPRequest.RESULT_TIMEOUT: return "Тайм-аут"
		HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN: return "Не открыть файл"
		HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR: return "Ошибка записи на диск"
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: return "Неверный размер ответа"
		_: return "Сбой HTTPRequest %d / HTTP %d" % [result,code]

func disk_bytes(path: String) -> int:
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null: return 0
	var n := f.get_length()
	f.close()
	return n

func report_download_error(message: String) -> void:
	last_download_error = message
	details.text = message
	details.tooltip_text = message + " · Подробности: Логи"
	log_download(message)

# Both release pointers must use the same safe fallback as assets.
func manifest_godot(url: String) -> Array:
	http.download_file = ""
	http.timeout = 20.0
	http.body_size_limit = 1048576
	var err := http.request(url,PackedStringArray(["Accept: application/json","Cache-Control: no-cache"]))
	if err!=OK: return [HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray()]
	return await http.request_completed

func manifest_native(url: String) -> Array:
	var path := "user://manifest-native-%d.part" % OS.get_process_id()
	var response: Dictionary = await native_http.fetch(url,path,1048576,"",30)
	var code := int(response["code"])
	var body := PackedByteArray()
	if response["ok"] and code==200: body=FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	log_download("Windows curl manifest: HTTP %d, exit %d" % [code,int(response["exit"])])
	return [HTTPRequest.RESULT_SUCCESS if response["ok"] else HTTPRequest.RESULT_CANT_CONNECT,code,response["headers"],body]

func request_manifest(url: String, label_text: String) -> Array:
	var tried_native := false
	if prefer_native and native_http.available():
		tried_native = true
		var native_response: Array = await manifest_native(url)
		if native_response[0]==HTTPRequest.RESULT_SUCCESS or int(native_response[1])>=400: return native_response
	var response: Array = await manifest_godot(url)
	log_download("%s: HTTP %d, result %d" % [label_text,response[1],response[0]])
	if not tried_native and native_http.available() and int(response[1])==0 and response[0]!=HTTPRequest.RESULT_SUCCESS:
		log_download("Резервная проверка манифеста через Windows curl · TLS включён")
		var fallback: Array = await manifest_native(url)
		if fallback[0]==HTTPRequest.RESULT_SUCCESS and fallback[1]==200:
			prefer_native=true
			return fallback
		if int(fallback[1])>=400: return fallback
	return response

func curl_fallback(url: String, path: String, size: int, digest: String) -> bool:
	if not native_http.available(): return false
	curl_download_path=path
	log_download("Резервная загрузка Windows curl: "+path.get_file())
	var response: Dictionary = await native_http.fetch(url,path,size)
	curl_download_path=""
	var good := bool(response["ok"]) and int(response["code"])==200 and file_matches(path,size,digest)
	log_download("curl: HTTP %d, exit %d, %d/%d байт; SHA-256 %s" % [response["code"],response["exit"],disk_bytes(path),size,"OK" if good else "FAIL"])
	if good: prefer_native=true
	return good

func native_patch_range(job: Dictionary, url: String, total: int) -> bool:
	var path := str(job["path"])
	var first := int(job["first"])
	var last := int(job["last"])
	curl_download_path=path
	log_download("Резервный Range %d-%d · %d байт" % [first,last,job["size"]])
	var response: Dictionary = await native_http.fetch(url,path,int(job["size"]),"%d-%d" % [first,last],45,12000,func(): return patch_pause_requested)
	curl_download_path=""
	var code := int(response["code"])
	var exact_range := code==206 and range_header_ok(response["headers"],first,last,total)
	var good := bool(response["ok"]) and exact_range and disk_bytes(path)==int(job["size"])
	log_download("Windows curl range %d-%d: HTTP %d, exit %d, %d/%d байт, %s" % [first,last,response["code"],response["exit"],disk_bytes(path),job["size"],str(response.get("error",""))])
	# Both curl exit 28 and our idle watchdog can fire after valid headers.
	# A stalled partial body is retryable; an unverified range never is.
	job["range_timeout"]=not patch_pause_requested and not bool(response["ok"]) and (code==0 or exact_range) and (int(response["exit"])==28 or bool(response.get("idle_timeout",false)))
	if not good: job["error"]="curl: HTTP %d / код %d · %s" % [response["code"],response["exit"],str(response.get("error","неполный или неверный ответ"))]
	return good

func _exit_tree() -> void:
	if bench_pid>0:
		if OS.is_process_running(bench_pid): OS.kill(bench_pid)
		bench_pid=-1
	if gpu_probe_pid>0 and OS.is_process_running(gpu_probe_pid): OS.kill(gpu_probe_pid)
	if not gpu_probe_path.is_empty(): DirAccess.remove_absolute(gpu_probe_path)
	if launch_worker!=null and launch_worker.is_started(): launch_worker.wait_to_finish()
	if migration_worker!=null and migration_worker.is_started(): migration_worker.wait_to_finish()
	if disk_worker!=null and disk_worker.is_started(): disk_worker.wait_to_finish()
	if storage_worker!=null and storage_worker.is_started(): storage_worker.wait_to_finish()
	if playtime_worker!=null and playtime_worker.is_started(): playtime_worker.wait_to_finish()

func file_matches(path: String, size: int, digest: String) -> bool:
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null or f.get_length()!=size: return false
	f.close()
	return FileAccess.get_sha256(path)==digest

func range_header_ok(headers: PackedStringArray, first: int, last: int, size: int) -> bool:
	var expected := "bytes %d-%d/%d" % [first,last,size]
	for header in headers:
		if header.to_lower().begins_with("content-range:"):
			return header.get_slice(":",1).strip_edges().to_lower()==expected
	return false

# Inactivity timeout, distinct from the total HTTP request timeout.
func stall_limit_ms() -> int:
	return 25000

func start_range(job: Dictionary, url: String, size: int) -> void:
	var first := int(job["first"])
	var last := int(job["last"])
	var request := HTTPRequest.new()
	request.use_threads = true
	request.download_chunk_size = 65536
	request.accept_gzip = false
	request.timeout = 600.0
	request.body_size_limit = int(job["size"])
	request.download_file = str(job["path"])
	add_child(request)
	job["request"] = request
	job["done"] = false
	job["ok"] = false
	job["last_bytes"] = 0
	job["last_progress"] = Time.get_ticks_msec()
	job["error"] = ""
	DirAccess.remove_absolute(str(job["path"]))
	request.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, _body: PackedByteArray):
		job["ok"] = result==HTTPRequest.RESULT_SUCCESS and code==206 and range_header_ok(headers,first,last,size) and disk_bytes(str(job["path"]))==int(job["size"])
		job["done"] = true
		if not job["ok"]:
			job["error"] = "HTTP %d / result %d" % [code,result]
			log_download("Range %d-%d: %s" % [first,last,job["error"]]),CONNECT_ONE_SHOT)
	var error := request.request(url,PackedStringArray(["Range: bytes=%d-%d" % [first,last],"Accept-Encoding: identity","Cache-Control: no-cache"]))
	if error!=OK:
		job["error"] = "Не удалось начать запрос: %d" % error
		log_download("Range %d-%d: %s" % [first,last,job["error"]])
		job["done"] = true

func download_ranges(url: String, path: String, size: int) -> bool:
	# Probe before opening multiple connections. A normal GET is the fallback.
	http.download_file = ""
	http.timeout = 10.0
	http.body_size_limit = 1
	if http.request(url,PackedStringArray(["Range: bytes=0-0","Accept-Encoding: identity"]))!=OK: return false
	var probe: Array = await http.request_completed
	if probe[0]!=HTTPRequest.RESULT_SUCCESS or probe[1]!=206 or not range_header_ok(probe[2],0,0,size):
		log_download("Range недоступен: HTTP %d, result %d; обычная загрузка" % [probe[1],probe[0]])
		return false
	var count := clampi(int(ceil(float(size)/8388608.0)),4,8)
	log_download("Параллельная загрузка: %d потоков" % count)
	for i in range(count):
		var first := int(float(size)*i/count)
		var last := int(float(size)*(i+1)/count)-1
		var job := {"first":first,"last":last,"size":last-first+1,"path":path+".range%d" % i,"request":null,"done":false,"ok":false}
		range_jobs.append(job)
		start_range(job,url,size)
	# Retry only failed chunks, keeping the successful parts on disk.
	for attempt in range(2):
		while true:
			var pending := false
			for job in range_jobs:
				if job["done"]: continue
				var request: HTTPRequest = job["request"]
				var received := request.get_downloaded_bytes()
				if received>int(job["last_bytes"]):
					job["last_bytes"] = received
					job["last_progress"] = Time.get_ticks_msec()
				elif Time.get_ticks_msec()-int(job["last_progress"])>=stall_limit_ms():
					request.cancel_request()
					job["done"] = true
					job["ok"] = false
					log_download("Range завис без прогресса: %d-%d; повтор части" % [job["first"],job["last"]])
					continue
				pending = true
			if not pending: break
			await get_tree().process_frame
		var failed := false
		for job in range_jobs:
			var request: HTTPRequest = job["request"]
			if is_instance_valid(request): request.queue_free()
			job["request"] = null
			if not job["ok"]: failed = true
		if not failed or attempt==1: break
		log_download("Повтор только незагруженных частей")
		await get_tree().create_timer(0.5).timeout
		for job in range_jobs:
			if not job["ok"]: start_range(job,url,size)
	var good := true
	for job in range_jobs:
		if not job["ok"]: good = false
	downloading = false
	if good:
		status.text = "Сборка загруженных частей…"
		details.text = "Проверка и запись на диск"
		await get_tree().process_frame
		var output := FileAccess.open(path,FileAccess.WRITE)
		good = output!=null
		if good:
			for job in range_jobs:
				var input := FileAccess.open(str(job["path"]),FileAccess.READ)
				if input==null or input.get_length()!=int(job["size"]):
					good = false
					break
				while input.get_position()<input.get_length():
					var data := input.get_buffer(mini(4194304,input.get_length()-input.get_position()))
					if data.is_empty():
						good = false
						break
					output.store_buffer(data)
					if output.get_error()!=OK:
						good = false
						break
					await get_tree().process_frame
				input.close()
				if not good: break
			output.close()
	for job in range_jobs: DirAccess.remove_absolute(str(job["path"]))
	range_jobs.clear()
	return good

func await_transfer(url: String) -> Array:
	var state := {"response":[]}
	var finished := func(result: int, code: int, headers: PackedStringArray, body: PackedByteArray):
		state["response"] = [result,code,headers,body]
	http.request_completed.connect(finished,CONNECT_ONE_SHOT)
	var err := http.request(url,PackedStringArray(["Accept-Encoding: identity"]))
	if err!=OK:
		http.request_completed.disconnect(finished)
		return [HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray()]
	var last_bytes := 0
	var last_progress := Time.get_ticks_msec()
	while state["response"].is_empty():
		var received := http.get_downloaded_bytes()
		if received>last_bytes:
			last_bytes = received
			last_progress = Time.get_ticks_msec()
		elif Time.get_ticks_msec()-last_progress>=stall_limit_ms():
			http.cancel_request()
			if http.request_completed.is_connected(finished): http.request_completed.disconnect(finished)
			log_download("HTTP завис без прогресса: %d байт; отмена запроса" % last_bytes)
			return [HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray()]
		await get_tree().process_frame
	return state["response"]

func download_self_asset(url: String, path: String, size: int, digest: String) -> bool:
	last_download_error = ""
	details.tooltip_text = ""
	log_download("Начало: %s (%d байт)" % [path.get_file(),size])
	var folder := DirAccess.open(path.get_base_dir())
	var free := folder.get_space_left() if folder!=null else 0
	if free>0 and free<size:
		report_download_error("Недостаточно места на диске")
		return false
	downloading = true
	var tried_native := prefer_native and native_http.available()
	if tried_native:
		if await curl_fallback(url,path,size,digest): return true
		DirAccess.remove_absolute(path)
	if size>=8388608 and not tried_native and (free==0 or free>=size*2):
		if await download_ranges(url,path,size):
			if file_matches(path,size,digest):
				range_successes += 1
				log_download("Range: SHA-256 OK")
				return true
		log_download("Range не завершён или не прошёл проверку; обычная загрузка")
		DirAccess.remove_absolute(path)
		downloading = true
	# Retry temporary failures. Missing assets and bad checksums remain failures.
	var allow_fallback := true
	for attempt in range(2):
		DirAccess.remove_absolute(path)
		http.download_file = path
		http.timeout = 1800.0
		http.body_size_limit = size
		var response: Array = await await_transfer(url)
		var result := int(response[0])
		var code := int(response[1])
		var received := disk_bytes(path)
		log_download("Попытка %d: HTTP %d, result %d, %d/%d байт" % [attempt+1,code,result,received,size])
		if result==HTTPRequest.RESULT_SUCCESS and code==200:
			if file_matches(path,size,digest):
				log_download("SHA-256 OK: "+path.get_file())
				return true
			report_download_error("Размер файла неверный" if received!=size else "Ошибка SHA-256")
		else:
			report_download_error(transfer_error(result,code))
		if code==404 or result==HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN or result==HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
			allow_fallback = false
			break
		var transient := code==0 or code==408 or code==429 or (code>=500 and code<=599) or code==200
		if not transient or attempt==1: break
		downloading = false
		details.text = "Сбой загрузки · повторная попытка"
		await get_tree().create_timer(1.0).timeout
		downloading = true
	if allow_fallback and not tried_native and await curl_fallback(url,path,size,digest):
		last_download_error = ""
		details.tooltip_text = ""
		return true
	return false

func _stable_release_allowed(m: Dictionary) -> bool:
	if not U.windows_stable(m): return false
	if not U.windows_stable(local): return true
	# A stale CDN redirect after restarting must not downgrade an install.
	var incoming:=int(m["stable_number"])
	var installed:=int(local["stable_number"])
	return incoming>installed or (incoming==installed and m["commit"]==local["commit"])

func _same_stable_release(m: Dictionary, approved: Dictionary) -> bool:
	return _stable_release_allowed(m) and U.windows_stable(approved) and m["commit"]==approved["commit"] and m["files"]==approved["files"] and int(m["stable_number"])==int(approved["stable_number"])

func check_remote(force_channel: bool=false) -> bool:
	if U.active_account.is_empty() or busy or _game_running(): return false
	checking_remote = true
	busy = true
	var before_launch := launch_serial
	status.text = "Проверка обновлений…"
	refresh()
	var result: Array
	if is_instance_valid(account_release_info) and account_release_info.live_enabled:
		# The main page and account list consume the same MAIN lookup.
		var latest: Dictionary=await account_release_info.refresh_main(force_channel)
		result=[HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify(latest).to_utf8_buffer()] if U.valid(latest) else [HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray()]
	else:
		result=await request_manifest(_release_base()+"latest/download/manifest.json","manifest.json")
	var ok := false
	var missing := int(result[1])==404
	var reason := transfer_error(int(result[0]),int(result[1]))
	if result[0]==HTTPRequest.RESULT_SUCCESS and result[1]==200:
		var parsed = JSON.parse_string(result[3].get_string_from_utf8())
		if U.valid(parsed) and (U.active_account not in U.STABLE_ACCOUNTS or _stable_release_allowed(parsed)):
			remote=parsed
			if U.active_account in ["artem666","soul"] and not pending_patch.is_empty() and pending_patch.get("commit")!=remote.get("commit"):
				# Keep staged bytes; only drop the obsolete selection pointer.
				pending_patch={}
				DirAccess.remove_absolute(U.state_path("pending-update.json"))
			var feed := News.snapshot(remote)
			if feed!=news_cache:
				news_cache=feed
				U.atomic_write(U.account_path("release-news.json"),news_cache)
			ok=true
		else: reason="Некорректный manifest.json"
	if not ok and result[0]==HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
		reason="Ошибка TLS · проверь дату, время и сертификаты Windows; подробности в логах"
	if not ok: report_download_error(reason)
	else:
		# A completed metadata check is not download progress. Never leave a
		# stale percentage from a previous interrupted transfer on screen.
		if not downloading:
			progress.value = 0.0
			percent.text = "0%"
		details.text = "Проверка релиза выполнена"
		details.tooltip_text = ""
	online = ok
	var pending_patch_superseded: bool = pending_patch.size()>0 and remote.get("commit","") != pending_patch.get("commit","") and remote.get("commit","") != local.get("commit","")
	if ok and pending_patch_superseded:
		var pending_number := int(BuildInfo.metadata(pending_patch).get("stable_number",0))
		var remote_number := int(BuildInfo.metadata(remote).get("stable_number",0))
		if pending_number>0 and remote_number>0:
			details.text = "Незавершён патч №%d · доступна новая версия №%d" % [pending_number,remote_number]
		else:
			details.text = "Есть незавершённый патч · доступна более новая версия"
		details.tooltip_text = "Нажми нижнюю кнопку, чтобы заменить старый патч и сразу начать загрузку новой версии."
	if not ok: remote = {}
	checking_remote = false
	busy = false
	if before_launch==launch_serial and not _game_running():
		if ok:
			status.text = "Версия зафиксирована · обновление по выбору" if not pinned_commit.is_empty() else ("Установлена актуальная версия" if remote.get("commit") == local.get("commit") else "Доступна проверенная сборка")
		elif missing and local.is_empty(): status.text = "Стабильная сборка ещё не опубликована"
		else: status.text = "Релиз недоступен" if local.is_empty() else "Офлайн · можно запустить установленную версию"
	refresh()
	return ok

func request_patch_pause() -> void:
	if not patch_active or patch_pause_requested: return
	patch_pause_requested=true
	auto_retry_at_ms=Time.get_ticks_msec()+AUTO_INSTALL_RETRY_MS
	status.text="Приостанавливаю патч…"
	log_download("Запрошена пауза игрового патча")
	refresh()

func pause_patch() -> bool:
	patch_active=false
	patch_pause_requested=false
	downloading=false
	busy=false
	auto_retry_at_ms=Time.get_ticks_msec()+AUTO_INSTALL_RETRY_MS
	status.text="Патч на паузе"
	details.text="Проверенные части сохранены · нажми «Продолжить»"
	log_download("Игровой патч приостановлен по запросу")
	refresh()
	return false

func update_game() -> void:
	if U.active_account.is_empty(): return
	if patch_active:
		request_patch_pause()
		return
	if busy or manual_self_pending or _game_running(): return
	# Freeze the chosen manifest until completion; checking never starts a download.
	if not pinned_commit.is_empty():
		status.text = "Сначала сними фиксацию версии в настройках"
		return
	if U.active_account in U.STABLE_ACCOUNTS:
		# The normal timer already checked this release. A manual resume
		# must also follow the current shared lookup, never an old pointer.
		if not online or not _same_stable_release(remote,account_release_info.main_manifest):
			if not await check_remote(): return
	if busy or _game_running(): return
	if not pending_patch.is_empty():
		await install(pending_patch.duplicate(true))
		return
	if not online and not await check_remote(): return
	if _game_running(): return
	if not U.valid(remote): return
	if U.valid(local) and remote["commit"]==local["commit"]:
		status.text = "Установлена актуальная версия"
		return
	await install(remote.duplicate(true))

func discard_pending() -> void:
	if busy or _game_running() or pending_patch.is_empty(): return
	var previous := pending_patch.duplicate(true)
	# When a newer verified release is already known, this button now selects
	# it and starts the download in one action. It no longer silently just
	# deletes the resume pointer and leaves the user wondering what to click.
	if pinned_commit.is_empty() and online and U.valid(remote) and remote.get("commit")!=previous.get("commit") and remote.get("commit")!=local.get("commit"):
		var selected := remote.duplicate(true)
		if not U.atomic_write(U.state_path("pending-update.json"),selected):
			status.text = "Не удалось сохранить выбранную сборку"
			return
		pending_patch=selected.duplicate(true)
		status.text = "Выбрана новая сборка · начинаю загрузку"
		var completed := await install(selected)
		if completed:
			cleanup_abandoned_patch(previous)
		return
	if FileAccess.file_exists(U.state_path("pending-update.json")) and DirAccess.remove_absolute(U.state_path("pending-update.json"))!=OK:
		status.text = "Не удалось изменить выбранную сборку"
		return
	pending_patch={}
	progress.value=0.0
	percent.text="0%"
	download_total=0
	download_done=0
	status.text = "Незавершённый патч сброшен"
	details.text = "Нажми «Обновить», чтобы начать загрузку доступной версии."
	refresh()

func cleanup_abandoned_patch(manifest: Dictionary) -> void:
	if not U.valid(manifest) or manifest.get("commit")==local.get("commit"): return
	var folder := U.directory(manifest)
	for name in DirAccess.get_files_at(folder):
		for stem in ["NextRound","From-FACEIT-to-Legend","ESPORTS-CAREER-SIMULATOR"]:
			if name in [stem+".exe.part",stem+".pck.part"] or name.begins_with(stem+".exe.part.delta-"):
				DirAccess.remove_absolute(folder.path_join(name))
				break

# Never terminate a game automatically because its log is slow or missing.
# The explicit recovery action targets only a child PID created by this launcher.
func _slow_launch() -> bool:
	return game_pid>0 and not game_ready and not launch_cancelled and Time.get_ticks_msec()-launch_started_ms>=LAUNCH_SLOW_MS

func _refresh_launch_recovery() -> void:
	if not is_instance_valid(recovery_button): return
	if direct_game_open:
		recovery_button.text="Игра закрыта"
		recovery_button.tooltip_text="Нажми только после закрытия игры, чтобы разрешить обновления."
		recovery_button.disabled=false
		launcher_home.set_recovery_glyph("check")
		return
	var stalled := _slow_launch()
	recovery_button.text = "Отменить запуск" if stalled else "Папка игры"
	recovery_button.tooltip_text = "Только если окно игры не появилось. Требуется подтверждение." if stalled else "Открыть папку установленной игры для прямого запуска EXE"
	recovery_button.disabled = not stalled and (launching or _game_running() or not U.valid(local) or (busy and not checking_remote))
	launcher_home.set_recovery_glyph("stop" if stalled else "folder")

func launch_recovery() -> void:
	if direct_game_open:
		var dialog := ConfirmationDialog.new()
		dialog.theme=dialog_theme()
		dialog.title="Игра уже закрыта?"
		dialog.ok_button_text="Игра закрыта"
		dialog.cancel_button_text="Отмена"
		dialog.dialog_text="Подтверди, что закрыл игру. Это снова разрешит обновление и запуск."
		dialog.confirmed.connect(func():
			direct_game_open=false
			status.text="Готов к запуску"
			details.text="Можно играть или обновить"
			refresh())
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		add_child(dialog)
		dialog.popup_centered(Vector2i(530,200))
		return
	if _slow_launch():
		var target := game_pid
		var dialog := ConfirmationDialog.new()
		dialog.name = "ConfirmCancelLaunch"
		dialog.theme=dialog_theme()
		dialog.cancel_button_text="Отмена"
		dialog.title = "Остановить зависший запуск?"
		dialog.dialog_text = "Останови процесс только если окно игры не появилось. Если игра уже открылась, нажми «Отмена». Сохранения и файлы установки не удаляются."
		dialog.ok_button_text = "Остановить запуск"
		# Close the modal immediately before updating the main controls.
		# This also releases modal input capture when cancellation is fast.
		dialog.confirmed.connect(func():
			dialog.hide()
			_cancel_launch(target)
			dialog.queue_free())
		dialog.canceled.connect(func():
			dialog.hide()
			dialog.queue_free())
		add_child(dialog)
		dialog.popup_centered(Vector2i(640,220))
		return
	if U.valid(local) and not launching and not _game_running() and (not busy or checking_remote):
		open_folder(U.directory(local))

func _mark_game_ready(ready_source: String) -> void:
	if game_ready: return
	game_ready=true
	status.text="Игра запущена · главное меню готово"
	details.text="Установленная версия · CPU"
	if last_compute_result.is_empty(): last_compute_result="Последний запуск · CPU Stable"
	if launch_cuda:
		# CUDA startup messages precede the menu. Read a bounded prefix,
		# not the whole game log (which can grow during long sessions).
		var launch_log := ""
		var log_file := FileAccess.open(GAME_LOG,FileAccess.READ)
		if log_file!=null:
			launch_log=log_file.get_buffer(mini(log_file.get_length(),131072)).get_string_from_utf8()
			log_file.close()
		if launch_log.contains("CUDA AUTO: CPU fallback") or launch_log.contains("CUDA AUTO: runtime unavailable"):
			details.text="CUDA недоступна · игра работает на CPU"
			compute_mode="cpu"
			launch_cuda=false
			_save_settings()
		elif launch_log.contains("CUDA AUTO: device"):
			details.text="CUDA инициализирована · задачи выбирает планировщик"
		else:
			details.text="CUDA запрошена · фактический режим не подтверждён"
		last_compute_result=details.text
	log_download("Запуск: MENU READY · "+ready_source)
	refresh()

func _launch_ready() -> bool:
	if not launch_session.is_empty():
		var marker := WindowsGameProcess.read(launch_session+".ready")
		return native_game_pid>0 and int(marker.get("pid",-1))==native_game_pid and not str(marker.get("source","")).is_empty()
	return FileAccess.file_exists(GAME_LOG) and FileAccess.get_file_as_string(GAME_LOG).contains("MENU READY:")

func _cancel_launch(target: int) -> void:
	# A delayed confirmation cannot kill a different launch or a ready game.
	if target<=0 or target!=game_pid or not _slow_launch(): return
	if _launch_ready():
		_mark_game_ready("cancel-readiness-check")
		return
	if not OS.is_process_running(target): return
	# Native supervisor owns the actual process handle and performs the stop.
	var err := OS.kill(target) if launch_session.is_empty() else WindowsGameProcess.cancel(launch_session)
	log_download("Запуск: запрос ручной остановки PID %d · код %d"%[target,err])
	if err==OK:
		launch_cancelled=true
		status.text="Остановка запуска…"
		details.text="После остановки можно повторить"
	else:
		status.text="Не удалось остановить запуск"
		details.text="Код %d · открой Логи"%err
	refresh()

func _direct_start_verified(path: String) -> bool:
	# ShellExecute is the same open operation as double-clicking the verified
	# standalone EXE. Never use it to start a separate-PCK build.
	# shell_open cannot forward the selected rendering arguments.
	if OS.get_name()!="Windows" or _use_opengl() or launch_cuda or _has_cuda_payload() or not U.standalone(local):
		return false
	launch_worker=Thread.new()
	var err := launch_worker.start(Callable(OS,"shell_open").bind(path))
	if err==OK:
		while launch_worker.is_alive(): await get_tree().process_frame
		err=int(launch_worker.wait_to_finish())
	launch_worker=null
	log_download("Прямой запуск EXE: код %d · %s"%[err,path])
	if err!=OK:
		return false
	direct_game_open=true
	direct_launch_offered=false
	status.text="Игра открыта через Windows"
	details.text="После выхода нажми «Игра закрыта»"
	details.tooltip_text="Windows приняла запрос запуска. Лаунчер не отслеживает процесс в этом режиме."
	refresh()
	return true

func launch_installed(force_direct: bool=false) -> void:
	if U.active_account.is_empty() or (busy and not checking_remote) or _game_running(): return
	launch_serial+=1
	launch_cancelled=false
	direct_launch_offered=false
	launching=true
	game_ready=false
	status.text="Проверка и запуск игры…"
	details.text="Проверка целостности · без скачивания обновлений"
	refresh()
	# Give the pressed/disabled button a rendered frame before disk work.
	await get_tree().process_frame
	var manifest := local.duplicate(true)
	last_compute_result=""
	last_compute_commit=str(manifest.get("commit",""))
	# Recheck even a saved CUDA preference: driver/GPU may have changed.
	if compute_mode=="cuda" and _has_cuda_payload() and not force_direct:
		details.text="Проверка видеокарты и драйвера NVIDIA…"
		await _await_gpu_probe(true)
	launch_cuda=compute_mode=="cuda" and _cuda_selectable() and not force_direct
	if compute_mode=="cuda" and not launch_cuda:
		var reason := "Прямой запуск без CUDA" if force_direct else _compute_availability()
		compute_mode="cpu"
		_save_settings()
		last_compute_result=reason+" · запуск CPU"
		log_download(last_compute_result)
	log_download("Запуск установленной сборки "+str(manifest.get("commit",""))+" · "+("CUDA experimental" if launch_cuda else "CPU"))
	launch_worker=Thread.new()
	var err := launch_worker.start(Callable(U,"launch_verdict").bind(manifest))
	if err!=OK:
		launch_worker=null
		launching=false
		status.text="Не удалось начать проверку игры"
		log_download("Запуск: ошибка создания потока проверки %d"%err)
		show_download_log()
		refresh()
		return
	while launch_worker.is_alive(): await get_tree().process_frame
	var verdict: String=launch_worker.wait_to_finish()
	launch_worker=null
	if verdict!="ok":
		launching=false
		if verdict=="missing":
			status.text="Файлы игры отсутствуют · нажми «Проверить файлы»"
			details.text="Обновление не запускается автоматически"
			log_download("Запуск: отсутствует или неверный размер EXE")
		else:
			status.text="Файлы повреждены · нажми «Проверить файлы»"
			details.text="SHA-256 установленной игры не совпадает"
			log_download("Запуск: проверка SHA-256 не пройдена")
		refresh()
		return
	status.text="Запуск игры…"
	details.text="Файлы проверены · создание процесса"
	DirAccess.remove_absolute(GAME_LOG)
	var path := ProjectSettings.globalize_path(U.file_path(U.directory(manifest),manifest,"NextRound.exe"))
	if force_direct:
		var opened := await _direct_start_verified(path)
		launching=false
		if not opened:
			status.text="Не удалось запустить EXE напрямую"
			details.text="Открой папку игры или нажми «Логи»"
		refresh()
		return
	game_pid=await _start_game(path)
	if game_pid<=0 and launch_cuda:
		launch_cuda=false
		compute_mode="cpu"
		_save_settings()
		launching=false
		last_compute_result="CUDA не запустилась · следующий запуск CPU"
		status.text="CUDA не запустилась · выбран CPU Stable"
		details.text="Нажми «Играть» для безопасного запуска"
		refresh()
		return
	if game_pid<=0:
		var opened := await _direct_start_verified(path)
		launching=false
		if opened:
			refresh()
			return
	launching=false
	launch_started_ms=Time.get_ticks_msec()
	launch_poll_ms=0
	if game_pid>0:
		status.text="Игра запускается…"
		details.text="Ожидание главного меню"
		log_download("Запуск: отслеживаемый процесс %d · %s"%[game_pid,path])
	else:
		direct_launch_offered=true
		status.text="Не удалось запустить EXE"
		details.text="Открой папку игры или нажми «Логи»"
		log_download("Запуск: OS.create_process вернул %d · %s"%[game_pid,path])
		show_download_log()
	refresh()

func repair_files() -> void:
	if busy or _game_running(): return
	if U.valid(local):
		busy=true
		status.text="Проверка файлов…"
		refresh()
		var verified: Variant=await run_disk(Callable(U,"verify").bind(local.duplicate(true)))
		busy=false
		refresh()
		if verified==true:
			status.text = "Файлы исправны · SHA-256 совпадает"
			return
		if verified==null:
			status.text="Не удалось запустить проверку файлов"
			return
		await install(local)
		return
	if not online and not await check_remote(): return
	await install(remote)

func _prune_game_versions(activated: bool=false) -> void:
	if not GameCache.enabled() or not pending_patch.is_empty() or patch_active or local.is_empty(): return
	if activated and GameCache.remember(settings,local): _save_settings()
	game_cache.request(get_tree(),local,pinned_commit,settings)

func install(m: Dictionary, restoring: bool=false) -> bool:
	if U.active_account.is_empty() or busy or not U.valid(m) or _game_running(): return false
	if U.active_account in U.STABLE_ACCOUNTS:
		if not online or not _same_stable_release(m,remote):
			status.text="Для %s доступен только подтверждённый Stable."%U.active_account
			return false
		# Use approved chunk metadata too, not the local resume pointer.
		m=remote.duplicate(true)
	busy = true
	refresh()
	var folder := U.directory(m)
	var folder_error := DirAccess.make_dir_recursive_absolute(folder)
	if folder_error!=OK:
		busy = false
		status.text = "Нет доступа к папке установки"
		report_download_error("Создание папки · код %d" % folder_error)
		refresh()
		return false
	status.text="Проверка места на диске…"
	var space: Variant=await run_disk(Callable(Maintenance,"space_plan").bind(m,folder))
	if not space is Dictionary or not space.get("ok",false):
		return patch_failed(str(space.get("error","Недостаточно места")) if space is Dictionary else "Не удалось проверить диск")
	if local.get("commit")!=m["commit"] and not await backup_career("rollback" if restoring else "update"):
		busy=false
		refresh()
		return false
	progress.value = 0
	percent.text = "0%"
	download_total = 0
	download_done = 0
	# Recovery uses the exact archived assets and must not replace a paused
	# forward update's resume pointer or follow the live latest channel.
	if not restoring and m.has("patch_chunks") and local.get("commit")!=m["commit"]:
		if not U.atomic_write(U.state_path("pending-update.json"),m): return patch_failed("Не удалось сохранить выбранную сборку")
		pending_patch=m.duplicate(true)
		patch_active=true
		patch_pause_requested=false
		refresh()
		var completed := await install_incremental(m,folder)
		patch_active=false
		patch_pause_requested=false
		refresh()
		return completed
	# Reuse identical verified files from the active or previous installation.
	var pending_files: Array[String] = []
	var candidates := [local,U.read(U.state_path("current.bak"))]
	for n in U.FILES:
		var target := U.file_path(folder,m,n)
		var size := int(m["files"][n]["size"])
		var digest := str(m["files"][n]["sha256"])
		if file_matches(target,size,digest): continue
		var reused := false
		for candidate in candidates:
			if not U.valid(candidate) or candidate["commit"]==m["commit"]: continue
			if str(candidate["files"][n]["sha256"])!=digest: continue
			var source := U.file_path(U.directory(candidate),candidate,n)
			if not file_matches(source,size,digest): continue
			var reuse_part := target+".reuse"
			if DirAccess.copy_absolute(source,reuse_part)==OK and file_matches(reuse_part,size,digest) and DirAccess.rename_absolute(reuse_part,target)==OK:
				reused = true
				break
			DirAccess.remove_absolute(reuse_part)
		if not reused:
			pending_files.append(n)
			# Stable releases already contain this same PCK inside the EXE.
			if n!="NextRound.pck" or str(m.get("channel",""))!="windows-smoke-tested":
				download_total += size
	start_ms = Time.get_ticks_msec()
	for n in pending_files:
		var target := U.file_path(folder,m,n)
		var part := target + ".part"
		var size := int(m["files"][n]["size"])
		if n=="NextRound.pck" and str(m.get("channel",""))=="windows-smoke-tested":
			status.text = "Извлечение игрового пакета…"
			details.text = "Без повторного скачивания PCK"
			await get_tree().process_frame
			if (await run_disk(Callable(U,"extract_pack").bind(U.file_path(folder,m,"NextRound.exe"),part,size,str(m["files"][n]["sha256"]))))==true and DirAccess.rename_absolute(part,target)==OK:
				log_download("PCK извлечён из EXE; сэкономлено %d байт" % size)
				continue
			DirAccess.remove_absolute(part)
			download_total += size
			log_download("Извлечение PCK не прошло проверку; обычная загрузка")
		status.text = "Загрузка " + U.asset_name(m,n)
		speed_sample_ms = 0
		var good := await download_self_asset(_asset_url(m,n),part,size,str(m["files"][n]["sha256"]))
		downloading = false
		var rename_error := DirAccess.rename_absolute(part,target) if good else OK
		if not good or rename_error!=OK:
			if rename_error!=OK: report_download_error("Не заменить файл · код %d" % rename_error)
			DirAccess.remove_absolute(part)
			busy = false
			status.text = "Не удалось загрузить " + U.asset_name(m,n)
			details.text = last_download_error if not last_download_error.is_empty() else "Подробности: Логи"
			refresh()
			return false
		download_done += size
	return await finish_install(m)

func finish_install(m: Dictionary) -> bool:
	status.text="Проверка и активация сборки…"
	var activated:=false
	if U.active_account in U.STABLE_ACCOUNTS:
		# Hashing may take time. Verify on the disk worker, then check the
		# shared Stable immediately before the short synchronous state write.
		var prepared: Variant=await run_disk(Callable(U,"prepare_activation").bind(m))
		if prepared is Dictionary and prepared.get("ok",false):
			var latest: Dictionary=await account_release_info.refresh_main(true)
			if not _same_stable_release(m,latest):
				return patch_failed("Последний Stable изменился или недоступен · установка сохранена")
			activated=U.commit_activation(m,prepared)
	else:
		activated=(await run_disk(Callable(U,"activate").bind(m)))==true
	if not activated:
		busy = false
		status.text = "Не удалось активировать сборку"
		report_download_error("Проверка файлов или запись current.json не удалась")
		refresh()
		return false
	local = m.duplicate(true)
	if pending_patch.get("commit")==m["commit"]:
		pending_patch={}
		DirAccess.remove_absolute(U.state_path("pending-update.json"))
	busy = false
	progress.value = 100
	percent.text = "100%"
	status.text = "Обновление установлено"
	details.text = "Целостность файлов подтверждена"
	details.tooltip_text = ""
	log_download("Активирована сборка " + str(m["commit"]))
	_prune_game_versions.call_deferred(true)
	refresh()
	return true

# A single click locks the chosen release. New releases cannot change these
# URLs or invalidate progress. No full-download fallback on a failed delta.
func install_incremental(m: Dictionary, folder: String) -> bool:
	var target := U.file_path(folder,m,"NextRound.exe")
	var stage := target+".part"
	var size := int(m["files"]["NextRound.exe"]["size"])
	var hash := str(m["files"]["NextRound.exe"]["sha256"])
	# A resumed installation may already have the complete target. This read-only
	# hint must not stall input; finish_install still re-verifies the whole build.
	var cached_exe: Variant = false
	if FileAccess.file_exists(target):
		cached_exe = await run_disk(Callable(U,"matches").bind(target,{"size":size,"sha256":hash}))
	if patch_pause_requested: return pause_patch()
	if not cached_exe is bool: return patch_failed("Не удалось запустить проверку EXE. Старая версия сохранена.")
	if not cached_exe:
		status.text = "Подготовка патча…"
		details.text = "Сравнение с установленными файлами"
		var old := U.file_path(U.directory(local),local,"NextRound.exe") if U.valid(local) else ""
		var worker := Thread.new()
		var err := worker.start(Callable(PatchData,"prepare").bind(old,local.get("patch_chunks",[]),stage,m["patch_chunks"],size))
		if err!=OK: return patch_failed("Не удалось запустить подготовку патча")
		while worker.is_alive(): await get_tree().process_frame
		var plan: Dictionary = worker.wait_to_finish()
		if patch_pause_requested: return pause_patch()
		if plan.has("error"): return patch_failed(str(plan["error"]))
		download_total=int(plan["bytes"])
		download_done=0
		log_download("Патч: %d байт из старой версии, %d сохранено, %d требуется скачать" % [plan["reused"],plan["resumed"],download_total])
		status.text = "Загрузка только изменений"
		details.text = "Нужно скачать %.1f МБ из %.1f МБ" % [float(download_total)/1048576.0,float(size)/1048576.0]
		speed_sample_ms=0
		var missing: Array = plan["missing"]
		log_download("Патч %s: %d отдельных диапазонов" % [str(m["commit"]).left(12),missing.size()])
		# A native manifest is a hint for the first range, not a permanent
		# transport decision for hundreds of independent patch requests.
		var native_left := 1 if prefer_native and native_http.available() else 0
		var offset := 0
		while offset<missing.size():
			if patch_pause_requested: return pause_patch()
			var native_only := native_left>0 and native_http.available()
			var first_hint := native_only and offset==0
			var batch_size := mini(native_left,6) if native_only else 6
			var stop := mini(missing.size(),offset+batch_size)
			if native_only: native_left-=(stop-offset)
			range_jobs.clear()
			for i in range(offset,stop):
				var job: Dictionary=missing[i]
				job["path"]=stage+".delta-%d"%i
				job["ok"]=false
				job["request"]=null
				range_jobs.append(job)
			downloading=true
			for attempt in range(0 if native_only else 2):
				if patch_pause_requested: break
				status.text = "Загрузка только изменений" if attempt==0 else "Повтор недостающих частей…"
				var accepted := 0
				for job in range_jobs:
					if not job["ok"]: start_range(job,_asset_url(m,"NextRound.exe"),size)
				while true:
					var pending := false
					for job in range_jobs:
						if job["done"]: continue
						var request: HTTPRequest=job["request"]
						if patch_pause_requested:
							request.cancel_request()
							job["done"]=true
							job["ok"]=false
							continue
						var received := request.get_downloaded_bytes()
						if received>int(job["last_bytes"]):
							job["last_bytes"]=received
							job["last_progress"]=Time.get_ticks_msec()
						elif Time.get_ticks_msec()-int(job["last_progress"])>=mini(stall_limit_ms(),15000):
							request.cancel_request()
							job["done"]=true
							job["ok"]=false
							job["error"]="Нет новых данных за %d с" % ceili(float(mini(stall_limit_ms(),15000))/1000.0)
							log_download("Патч Range %d-%d: %s (%d байт)" % [job["first"],job["last"],job["error"],received])
							continue
						pending=true
					if not pending: break
					await get_tree().process_frame
				var failed := false
				for job in range_jobs:
					var request: HTTPRequest=job["request"]
					if is_instance_valid(request): request.queue_free()
					job["request"]=null
					if job.get("applied",false): continue
					if job["ok"] and PatchData.apply_range(stage,str(job["path"]),job):
						job["applied"]=true
						accepted+=1
					else:
						if job["ok"]: job["error"]="SHA-256 части не совпал"
						job["ok"]=false
						failed=true
					DirAccess.remove_absolute(str(job["path"]))
				if not failed or patch_pause_requested: break
				# If the whole batch failed, change transport immediately instead
				# of repeating six identical stalled connections.
				if accepted==0 and native_http.available():
					# Only a whole failed first pass can suspend parallelism.
					# Probe HTTPRequest again after three batches on native TLS.
					if attempt==0 and range_jobs.size()>1:
						native_left=18
						log_download("Патч: переход на Windows curl ещё на 18 частей")
					break
				if attempt==0: await get_tree().create_timer(0.5).timeout
			# Native TLS can recover only missing ranges; previously verified chunks stay intact.
			if native_http.available():
				var consecutive_failures := 0
				var retry_timeout := not first_hint
				for job in range_jobs:
					if patch_pause_requested: break
					if job.get("applied",false): continue
					status.text="Резервное соединение Windows…"
					job["ok"]=await native_patch_range(job,_asset_url(m,"NextRound.exe"),size)
					# At most one delayed retry per batch for a transport
					# timeout, never for a bad payload.
					if retry_timeout and consecutive_failures==0 and job.get("range_timeout",false) and not patch_pause_requested:
						retry_timeout=false
						status.text="Повтор недостающей части…"
						await get_tree().create_timer(0.75).timeout
						if patch_pause_requested: break
						consecutive_failures+=1
						job["ok"]=await native_patch_range(job,_asset_url(m,"NextRound.exe"),size)
					if job["ok"] and PatchData.apply_range(stage,str(job["path"]),job):
						job["applied"]=true
						consecutive_failures=0
					else:
						if job["ok"]: job["error"]="SHA-256 части не совпал"
						job["ok"]=false
						consecutive_failures+=1
					DirAccess.remove_absolute(str(job["path"]))
					# Avoid minutes of sequential timeouts on an unavailable CDN.
					if consecutive_failures>=2: break
			downloading=false
			var failed := false
			var failure_reason := ""
			for job in range_jobs:
				if job.get("applied",false): download_done+=int(job["size"])
				else:
					failed=true
					var reason := str(job.get("error",""))
					if not reason.is_empty(): failure_reason=reason
			range_jobs.clear()
			if patch_pause_requested: return pause_patch()
			# A timed-out singleton hint has committed no bytes. Retry it
			# via the standard path, with the hint already consumed.
			if failed and first_hint and missing[0].get("range_timeout",false):
				log_download("Начальный Windows Range не передал данные · пробую другое соединение")
				continue
			if failed:
				return patch_failed("Патч приостановлен: "+(failure_reason if not failure_reason.is_empty() else "сервер не передал данные")+". Проверенные части сохранены. Нажми «Продолжить».")
			offset=stop
			await get_tree().process_frame
		status.text = "Проверка собранного EXE…"
		await get_tree().process_frame
		if patch_pause_requested: return pause_patch()
		if not file_matches(stage,size,hash): return patch_failed("Контрольная сумма патча не совпала. Старая версия сохранена.")
		if DirAccess.rename_absolute(stage,target)!=OK: return patch_failed("Не удалось завершить запись EXE")
	if patch_pause_requested: return pause_patch()
	# Final verified package extraction and activation are not interruptible.
	patch_active=false
	refresh()
	var pack := U.file_path(folder,m,"NextRound.pck")
	var pack_size := int(m["files"]["NextRound.pck"]["size"])
	var pack_hash := str(m["files"]["NextRound.pck"]["sha256"])
	var cached_pack: Variant = false
	if FileAccess.file_exists(pack):
		cached_pack = await run_disk(Callable(U,"matches").bind(pack,{"size":pack_size,"sha256":pack_hash}))
	if not cached_pack is bool: return patch_failed("Не удалось запустить проверку игрового пакета. Старая версия сохранена.")
	if not cached_pack:
		status.text = "Извлечение игрового пакета…"
		details.text = "Без повторного скачивания PCK"
		await get_tree().process_frame
		if (await run_disk(Callable(U,"extract_pack").bind(target,pack+".part",pack_size,pack_hash)))!=true or DirAccess.rename_absolute(pack+".part",pack)!=OK:
			return patch_failed("Не удалось проверить игровой пакет. Старая версия сохранена.")
	return await finish_install(m)

func patch_failed(message: String) -> bool:
	downloading=false
	busy=false
	status.text="Обновление приостановлено"
	report_download_error(message)
	refresh()
	return false

func rollback() -> void:
	if U.active_account in ["artem666","soul"]:
		status.text="Для канала Stable откат недоступен"
		return
	if busy or _game_running():
		status.text = "Сначала заверши загрузку или закрой игру"
		return
	var prev := U.read(U.state_path("current.bak"))
	if not U.valid(prev):
		status.text="Нет исправной предыдущей версии"
		return
	busy=true
	refresh()
	await game_cache.before_rollback(get_tree())
	if not U.present(prev):
		# current.bak is intentionally a manifest, not a second resident game.
		# Reuse the normal verified transfer and career snapshot before switching.
		busy=false
		status.text="Загрузка предыдущей версии…"
		if not await install(prev,true):
			status.text="Откат не выполнен · "+status.text
			refresh()
			return
	else:
		if not await backup_career("rollback"):
			busy=false
			refresh()
			return
		status.text="Проверка резервной версии…"
		var restored: Variant=await run_disk(Callable(U,"activate").bind(prev))
		busy=false
		if restored!=true:
			status.text="Нет исправной предыдущей версии"
			refresh()
			return
		local=prev
		_prune_game_versions.call_deferred(true)
	pinned_commit=str(prev["commit"])
	_save_settings()
	status.text="Восстановлена предыдущая версия"
	refresh()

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
	for slot in range(1,4):
		var primary:=folder.path_join("career_%d.json"%slot)
		var summary:=primary+".launcher-profile.json"
		if not FileAccess.file_exists(primary) or not FileAccess.file_exists(summary): continue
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
		var save_file:=FileAccess.open(primary,FileAccess.READ)
		if save_file==null: continue
		var matching_size:=save_file.get_length()==int(parsed.get("bytes",-1))
		save_file.close()
		if not matching_size: continue
		if latest.is_empty() or int(parsed.get("saved_ms",0))>int(latest.get("saved_ms",0)):
			latest=parsed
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

# Same thresholds as scripts/faceit_level_badge.gd and faceit_rules.gd.
static func career_level(elo: int) -> int:
	var limits: Array[int]=[500,750,900,1050,1200,1350,1530,1750,2000,2150,2385,2620,2855,3000,3235,3470,3705,3940,4175]
	for i in range(limits.size()):
		if elo<=limits[i]: return i+1
	return 20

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
	_poll_gpu_probe()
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
		if now-launch_poll_ms>=500 and (not game_ready or launch_cancelled):
			launch_poll_ms=now
			_read_native_start()
			if not game_ready and _launch_ready():
				var ready_source := str(WindowsGameProcess.read(launch_session+".ready").get("source","game-log")) if not launch_session.is_empty() else "game-log"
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
			var end_record := WindowsGameProcess.read(launch_session+".ended") if supervised else {}
			if supervised:
				was_cancelled=bool(end_record.get("cancelled",false))
				log_download("Запуск: Windows завершила игру "+JSON.stringify(end_record))
				WindowsGameProcess.cleanup(launch_session)
				launch_session=""
			# Do not query an already reaped Unix child after explicit cancellation.
			var failure := str(end_record.get("error",""))
			var code := int(end_record.get("code",-1 if supervised else 0))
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
			var cuda_failed := launch_cuda and not was_cancelled and (not was_ready or code!=0)
			launch_cuda=false
			if cuda_failed:
				compute_mode="cpu"
				_save_settings()
			direct_launch_offered=not was_cancelled and not was_ready and not cuda_failed and not _has_cuda_payload()
			status.text="Запуск отменён · можно повторить" if was_cancelled else ("Игра закрыта · готов к запуску" if was_ready and code==0 else "Игра завершилась с ошибкой" if was_ready else "Игра закрылась до главного меню")
			details.text="Можно играть без обновления" if was_cancelled or (was_ready and code==0) else (failure if not failure.is_empty() else "Код %d · нажми «Логи»"%code)
			if cuda_failed:
				last_compute_result="Запуск CUDA завершился ошибкой · выбран CPU"
				status.text="CUDA завершилась с ошибкой · выбран CPU Stable"
				details.text="Следующий запуск будет на CPU; причины в логах"
			elif not was_cancelled and not was_ready and not _use_opengl():
				details.text="Если игра не открывается, включи «Совместимость (OpenGL)» в настройках"
			details.tooltip_text=details.text
			refresh()
			if not was_cancelled and (not was_ready or code!=0):
				show_download_log()
			elif was_ready and not was_cancelled:
				_prune_game_versions.call_deferred()
