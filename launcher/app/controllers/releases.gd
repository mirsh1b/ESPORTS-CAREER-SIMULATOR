extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _refresh_artem_available(manifest: Dictionary) -> void:
	if not is_instance_valid(scene.artem_available_label): return
	var explanation := "Последний опубликованный Stable для artem666. Не подтверждает установку на другом ПК."
	if State.U.valid(manifest):
		var stable:=int(State.BuildInfo.metadata(manifest)["stable_number"])
		scene.artem_available_label.text="Stable №%d"%stable if stable>0 else State.BuildInfo.title(manifest)
		scene.artem_available_label.add_theme_color_override("font_color",State.LauncherHome.BLUE)
		scene.artem_available_label.tooltip_text=explanation+"\n"+State.BuildInfo.tooltip(manifest)
	else:
		var waiting:=scene.account_release_info.main_polling or scene.account_release_info.main_last_poll_ms<0
		scene.artem_available_label.text="Проверка…" if waiting else "Не подтверждена"
		scene.artem_available_label.add_theme_color_override("font_color",State.LauncherHome.MUTED)
		scene.artem_available_label.tooltip_text=explanation+"\nНет подтверждённого манифеста."
	scene.launcher_home.refs.VersionLabel2.tooltip_text=scene.artem_available_label.tooltip_text

# Availability only: shared metadata lookup, no local install or account
# mutation. Triggered on build and after every completed MAIN check.
func _refresh_stable_available() -> void:
	if not is_instance_valid(scene.soul_available_label) or not is_instance_valid(scene.account_release_info): return
	var manifest:=State.ReleaseInfo.stable_release(scene.account_release_info.display_snapshot())
	_refresh_artem_available(manifest)
	if not manifest.is_empty():
		scene.soul_available_label.text="Stable №%d"%int(manifest["stable_number"])
		scene.soul_available_label.add_theme_color_override("font_color",State.Style.VIOLET)
		scene.soul_available_label.tooltip_text="Последний опубликованный Stable для soul. Не подтверждает установку.\n"+State.BuildInfo.tooltip(manifest)
	else:
		var waiting:=scene.account_release_info.main_polling or scene.account_release_info.main_last_poll_ms<0
		scene.soul_available_label.text="Проверка…" if waiting else "Не подтверждена"
		scene.soul_available_label.add_theme_color_override("font_color",State.LauncherHome.MUTED)
		scene.soul_available_label.tooltip_text="Для soul нет подтверждённого релиза Windows."
	scene.launcher_home.refs.VersionLabel3.tooltip_text=scene.soul_available_label.tooltip_text

func periodic_check() -> void:
	if State.U.active_account.is_empty() or scene.manual_self_pending: return
	if scene._game_running():
		if not OS.has_environment("NR_LAUNCHER_TEST"): await probe_self_during_patch()
		return
	if scene.busy:
		# A game transfer owns the ordinary HTTP clients. Only the small
		# independent launcher-manifest probe may run alongside it.
		if scene.patch_active: await probe_self_during_patch()
		return
	if scene.patch_self_probe_running: return
	# Discover the game pointer first, but never start an automatic game
	# transfer before giving launcher updates their opportunity.
	var found := false
	if scene.auto_update:
		found = await scene.check_remote()
	if scene.busy or scene.manual_self_pending or scene._game_running(): return
	if scene._self_supported() and Time.get_ticks_msec()-scene.last_self_check_ms>=State.SELF_CHECK_INTERVAL_MS:
		if not scene.self_cleanup_done:
			scene.self_cleanup_done=true
			scene.busy=true
			var cleaned: Variant=await scene.run_disk(Callable(State.SelfCleanup,"prune").bind(scene._self_target(),scene._self_number()))
			scene.busy=false
			if cleaned is int and cleaned>0: scene.log_download("Самообновление: удалено временных файлов %d"%cleaned)
		await scene.check_self()
		if scene.busy or scene._game_running(): return
		if scene.auto_self and scene.self_available() and int(scene.self_remote["number"])!=State.SelfUpdate.failed_number() and Time.get_ticks_msec()>=scene.self_retry_at_ms:
			if await scene.install_self(true): return
			scene.self_retry_at_ms=Time.get_ticks_msec()+State.AUTO_INSTALL_RETRY_MS
	if found and scene.auto_update and not scene.busy and not scene.manual_self_pending and not scene._game_running() and scene.update_available() and Time.get_ticks_msec()>=scene.auto_retry_at_ms:
		var target := str(scene.pending_patch.get("commit",scene.remote.get("commit","")))
		await scene.update_game()
		scene.auto_retry_at_ms=0 if str(scene.local.get("commit",""))==target else Time.get_ticks_msec()+State.AUTO_INSTALL_RETRY_MS

# This probe never touches the main HTTPRequest, native download process,
# progress counters or staged game files. A verified newer build alone
# justifies interrupting an otherwise healthy game patch.
func probe_self_during_patch() -> void:
	if not scene.auto_self or not scene._self_supported() or scene.patch_self_probe_running or scene.manual_self_pending or scene.patch_pause_requested or (not scene.patch_active and not scene._game_running()): return
	var now := Time.get_ticks_msec()
	if now-scene.last_self_check_ms<State.SELF_CHECK_INTERVAL_MS: return
	scene.patch_self_probe_running=true
	scene.last_self_check_ms=now
	var url: String = scene._fresh_self_pointer()
	var probe := HTTPRequest.new()
	probe.use_threads=true
	probe.timeout=12.0
	probe.body_size_limit=1048576
	scene.add_child(probe)
	var body := PackedByteArray()
	var code := 0
	var result := int(HTTPRequest.RESULT_CANT_CONNECT)
	if probe.request(url,PackedStringArray(["Accept: application/json","Cache-Control: no-cache"]))==OK:
		var response: Array=await probe.request_completed
		result=int(response[0])
		code=int(response[1])
		if result==HTTPRequest.RESULT_SUCCESS and code==200: body=response[3]
	probe.queue_free()
	if body.is_empty() and code==0 and scene.native_http.available() and not scene.manual_self_pending and not scene._game_running():
		var transport := State.NativeHTTP.new()
		scene.add_child(transport)
		transport.executable=scene.native_http.executable
		transport.protocols=scene.native_http.protocols
		var path := "user://self-probe-%d.part"%OS.get_process_id()
		var fallback: Dictionary=await transport.fetch(url,path,1048576,"",20,12000)
		if fallback.get("ok",false) and int(fallback.get("code",0))==200: body=FileAccess.get_file_as_bytes(path)
		DirAccess.remove_absolute(path)
		transport.queue_free()
		scene.log_download("Фоновая проверка лаунчера curl: HTTP %d"%int(fallback.get("code",0)))
	scene.patch_self_probe_running=false
	scene.log_download("Фоновая проверка лаунчера: HTTP %d, result %d"%[code,result])
	if body.is_empty() or not scene.auto_self or scene.manual_self_pending: return
	var candidate: Variant=JSON.parse_string(body.get_string_from_utf8())
	if not State.SelfUpdate.valid(candidate): return
	if int(candidate["number"])<=scene._self_number() or int(candidate["number"])==State.SelfUpdate.failed_number(): return
	if scene._game_running():
		scene.self_remote=candidate
		scene.self_status="Обновление лаунчера · установится после выхода из игры"
		scene.refresh()
		return
	if Time.get_ticks_msec()<scene.self_retry_at_ms or (scene.busy and not scene.patch_active): return
	# Claim the self-update before releasing the game transfer, so a timer or
	# a second click cannot start another install during the handoff.
	scene.manual_self_pending=true
	if scene.patch_active:
		scene.request_patch_pause()
		while scene.busy: await scene.get_tree().process_frame
	scene.manual_self_pending=false
	if not scene.auto_self or scene._game_running():
		scene.refresh()
		return
	scene.self_remote=candidate
	scene.self_status="Доступно автоматическое обновление лаунчера"
	if not await scene.install_self(true):
		scene.self_retry_at_ms=Time.get_ticks_msec()+State.AUTO_INSTALL_RETRY_MS
