extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func self_available() -> bool:
	return State.SelfUpdate.valid(scene.self_remote) and int(scene.self_remote["number"])>scene._self_number()

func _fresh_self_pointer() -> String:
	var url: String = scene._release_base()+State.SelfUpdate.POINTER
	# Keep the existing local integration fixtures' exact URL contract.
	if OS.has_environment("NR_LAUNCHER_TEST"): return url
	return url+"?ftl_check=%d-%d"%[int(Time.get_unix_time_from_system()*1000.0),Time.get_ticks_usec()]

func check_self(manual: bool = false) -> bool:
	if scene.busy or scene._game_running() or not scene._self_supported(): return false
	scene.last_self_check_ms=Time.get_ticks_msec()
	scene.busy = true
	scene.checking_remote = true
	var before_launch := scene.launch_serial
	if manual: scene.status.text = "Проверка версии лаунчера…"
	scene.refresh()
	scene.self_remote = {}
	var response: Array = await scene.request_manifest(_fresh_self_pointer(),"Проверка лаунчера")
	if response[0]==HTTPRequest.RESULT_SUCCESS and response[1]==200:
		var parsed = JSON.parse_string(response[3].get_string_from_utf8())
		if State.SelfUpdate.valid(parsed): scene.self_remote = parsed
		else: scene.log_download("Проверка лаунчера: некорректный манифест")
	var target_version := State.SelfUpdate.product_label(scene.self_remote)
	scene.self_status = ("Доступно обновление лаунчера"+(" · "+target_version if not target_version.is_empty() else "")) if self_available() else ("Лаунчер актуален" if not scene.self_remote.is_empty() else "Не удалось проверить версию лаунчера")
	if self_available() and int(scene.self_remote["number"])==State.SelfUpdate.failed_number():
		scene.self_status = "Предыдущая попытка не удалась · можно повторить вручную"
	if manual and before_launch==scene.launch_serial and not scene._game_running(): scene.status.text = scene.self_status
	scene.checking_remote = false
	scene.busy = false
	scene.refresh()
	return not scene.self_remote.is_empty()

func self_action() -> void:
	if scene.manual_self_pending or scene._game_running() or not scene._self_supported(): return
	if scene.busy:
		if not scene.patch_active: return
		scene.manual_self_pending=true
		request_patch_pause()
		while scene.busy: await scene.get_tree().process_frame
		scene.manual_self_pending=false
	# Always recheck the published pointer before a manual installation.
	if not await check_self(true): return
	if self_available(): await install_self()

func install_self(automatic: bool = false) -> bool:
	if scene.busy or scene._game_running() or not scene._self_supported() or not self_available(): return false
	var m := scene.self_remote.duplicate(true)
	var target: String = scene._self_target()
	var token := State.SelfUpdate.make_token()
	var part := State.SelfUpdate.staged(target,token)
	scene.busy = true
	scene.refresh()
	scene.progress.value = 0
	scene.percent.text = "0%"
	scene.download_total = int(m["size"])
	scene.download_done = 0
	scene.start_ms = Time.get_ticks_msec()
	scene.status.text = "Загрузка новой версии лаунчера…"
	var good := false
	if State.SelfUpdate.has_compressed(m):
		var packed := part + ".gz"
		scene.download_total = int(m["compressed_size"])
		good = await scene.download_self_asset(State.SelfUpdate.asset(scene._release_base(),m)+".gz",packed,scene.download_total,str(m["compressed_sha256"]))
		if good:
			scene.downloading = false
			scene.status.text = "Распаковка и проверка лаунчера…"
			await scene.get_tree().process_frame
			good = (await scene.run_disk(Callable(State.SelfUpdate,"unpack").bind(packed,part,m)))==true
		DirAccess.remove_absolute(packed)
	if not good:
		scene.download_total = int(m["size"])
		scene.start_ms = Time.get_ticks_msec()
		scene.status.text = "Загрузка новой версии лаунчера…"
		good = await scene.download_self_asset(State.SelfUpdate.asset(scene._release_base(),m),part,scene.download_total,str(m["sha256"]))
		good = good and State.SelfUpdate.verified(part,m)
	scene.downloading = false
	if not good:
		DirAccess.remove_absolute(part)
		scene.busy = false
		scene.status.text = "Обновление лаунчера не прошло проверку"
		scene.log_download("Самообновление: проверка файла не пройдена · версия %s"%str(m.get("number","?")))
		if not automatic: scene.show_download_log()
		if not scene.last_download_error.is_empty(): scene.details.text = scene.last_download_error
		scene.refresh()
		return false
	scene.progress.value = 100
	scene.percent.text = "100%"
	scene.status.text = "Обновление проверено · перезапуск…"
	scene.details.text = "Сохранения и установленная игра не изменяются"
	if not scene._handoff_self(target,token,m):
		DirAccess.remove_absolute(part)
		scene.busy = false
		scene.status.text = "Не удалось заменить лаунчер · проверь папку"
		scene.log_download("Самообновление: не удалось запустить замену EXE")
		if not automatic: scene.show_download_log()
		scene.refresh()
		return false
	return true

static func _stable_release_allowed(m: Dictionary, installed_manifest: Dictionary) -> bool:
	if not State.U.windows_stable(m): return false
	if not State.U.windows_stable(installed_manifest): return true
	# A stale CDN redirect after restarting must not downgrade an install.
	var incoming:=int(m["stable_number"])
	var installed:=int(installed_manifest["stable_number"])
	return incoming>installed or (incoming==installed and m["commit"]==installed_manifest["commit"])

func _same_stable_release(m: Dictionary, approved: Dictionary) -> bool:
	return _stable_release_allowed(m,scene.local) and State.U.windows_stable(approved) and m["commit"]==approved["commit"] and m["files"]==approved["files"] and int(m["stable_number"])==int(approved["stable_number"])

static func _checked_release(source: Dictionary, installed: Dictionary, stable: bool) -> Dictionary:
	var snapshot:=source.duplicate(true)
	if stable:
		if not _stable_release_allowed(snapshot,installed): return {}
	elif not State.U.valid(snapshot): return {}
	return {"manifest":snapshot,"news":State.News.snapshot(snapshot)}

func check_remote(force_channel: bool=false) -> bool:
	if State.U.active_account.is_empty() or scene.busy or scene._game_running(): return false
	scene.checking_remote = true
	scene.busy = true
	var before_launch := scene.launch_serial
	scene.status.text = "Проверка обновлений…"
	scene.refresh()
	var live := is_instance_valid(scene.account_release_info) and scene.account_release_info.live_enabled
	var parsed: Variant = null
	var source: Dictionary={}
	var unchanged:=false
	var missing := false
	var reason := "Некорректный manifest.json"
	if live:
		# Always finish the live lookup. Failed polls publish an empty
		# manifest. Reuse only the same source with the same installation.
		await scene.account_release_info.refresh_display(force_channel)
		source=scene.account_release_info.main_manifest
		unchanged=not source.is_empty() and is_same(source,scene.remote_source)
	else:
		var result: Array=await scene.request_manifest(scene._release_base()+"latest/download/manifest.json","manifest.json")
		missing=int(result[1])==404
		if result[0]==HTTPRequest.RESULT_SUCCESS and result[1]==200:
			parsed=JSON.parse_string(result[3].get_string_from_utf8())
		elif result[0]==HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			reason="Ошибка TLS · проверь дату, время и сертификаты Windows; подробности в логах"
		else:
			reason=scene.transfer_error(int(result[0]),int(result[1]))
		if parsed is Dictionary: source=parsed
	var checked: Variant={}
	if not unchanged and not source.is_empty():
		var validate:=_checked_release.bind(source,scene.local,State.U.active_account in State.U.STABLE_ACCOUNTS)
		checked=await scene.run_disk(validate)
		# The disk worker can be occupied by an earlier operation or fail
		# to start. Preserve all validation in the synchronous fallback.
		if checked==null: checked=validate.call()
	var ok: bool=unchanged or (checked is Dictionary and not checked.is_empty())
	var show_result: bool = before_launch==scene.launch_serial and not scene._game_running()
	if live and not ok: reason=scene.transfer_error(HTTPRequest.RESULT_CANT_CONNECT,0)
	if not ok:
		if show_result: scene.report_download_error(reason)
		else: scene.log_download(reason)
	else:
		if not unchanged: scene.accept_remote(source,checked.manifest)
		if State.U.active_account in ["artem666","soul"] and not scene.pending_patch.is_empty() and scene.pending_patch.get("commit")!=scene.remote.get("commit"):
			# Keep staged bytes; only drop the obsolete selection pointer.
			scene.pending_patch={}
			DirAccess.remove_absolute(State.U.state_path("pending-update.json"))
		if not unchanged and checked.news!=scene.news_cache:
			scene.news_cache=checked.news
			State.U.atomic_write(State.U.account_path("release-news.json"),scene.news_cache)
		# A completed metadata check is not download progress. Never leave a
		# stale percentage from a previous interrupted transfer on screen.
		if not scene.downloading:
			scene.progress.value = 0.0
			scene.percent.text = "0%"
		if show_result:
			scene.details.text = "Проверка релиза выполнена"
			scene.details.tooltip_text = ""
	scene.online = ok
	var pending_patch_superseded: bool = scene.pending_patch.size()>0 and scene.remote.get("commit","") != scene.pending_patch.get("commit","") and scene.remote.get("commit","") != scene.local.get("commit","")
	if show_result and ok and pending_patch_superseded:
		var pending_number := int(State.BuildInfo.metadata(scene.pending_patch).get("stable_number",0))
		var remote_number := int(State.BuildInfo.metadata(scene.remote).get("stable_number",0))
		if pending_number>0 and remote_number>0:
			scene.details.text = "Незавершён патч №%d · доступна новая версия №%d" % [pending_number,remote_number]
		else:
			scene.details.text = "Есть незавершённый патч · доступна более новая версия"
		scene.details.tooltip_text = "Нажми нижнюю кнопку, чтобы заменить старый патч и сразу начать загрузку новой версии."
	if not ok: scene.remote = {}
	scene.checking_remote = false
	scene.busy = false
	if show_result:
		if ok:
			scene.status.text = "Версия зафиксирована · обновление по выбору" if not scene.pinned_commit.is_empty() else ("Установлена актуальная версия" if scene.remote.get("commit") == scene.local.get("commit") else "Доступна проверенная сборка")
		elif missing and scene.local.is_empty(): scene.status.text = "Стабильная сборка ещё не опубликована"
		else: scene.status.text = "Релиз недоступен" if scene.local.is_empty() else "Офлайн · можно запустить установленную версию"
	scene.refresh()
	return ok

func request_patch_pause() -> void:
	if not scene.patch_active or scene.patch_pause_requested: return
	scene.patch_pause_requested=true
	scene.auto_retry_at_ms=Time.get_ticks_msec()+State.AUTO_INSTALL_RETRY_MS
	scene.status.text="Приостанавливаю патч…"
	scene.log_download("Запрошена пауза игрового патча")
	scene.refresh()

func pause_patch() -> bool:
	scene.patch_active=false
	scene.patch_pause_requested=false
	scene.downloading=false
	scene.busy=false
	scene.auto_retry_at_ms=Time.get_ticks_msec()+State.AUTO_INSTALL_RETRY_MS
	scene.status.text="Патч на паузе"
	scene.details.text="Проверенные части сохранены · нажми «Продолжить»"
	scene.log_download("Игровой патч приостановлен по запросу")
	scene.refresh()
	return false

func update_game() -> void:
	if State.U.active_account.is_empty(): return
	if scene.patch_active:
		request_patch_pause()
		return
	if scene.busy or scene.manual_self_pending or scene._game_running(): return
	# Freeze the chosen manifest until completion; checking never starts a download.
	if not scene.pinned_commit.is_empty():
		scene.status.text = "Сначала сними фиксацию версии в настройках"
		return
	if State.U.active_account in State.U.STABLE_ACCOUNTS:
		# The normal timer already checked this release. A manual resume
		# must also follow the current shared lookup, never an old pointer.
		if not scene.online or not _same_stable_release(scene.remote,scene.account_release_info.main_manifest):
			if not await check_remote(): return
	if scene.busy or scene._game_running(): return
	if not scene.pending_patch.is_empty():
		await scene.install(scene.pending_patch.duplicate(true))
		return
	if not scene.online and not await check_remote(): return
	if scene._game_running(): return
	if not State.U.valid(scene.remote): return
	if State.U.valid(scene.local) and scene.remote["commit"]==scene.local["commit"]:
		scene.status.text = "Установлена актуальная версия"
		return
	await scene.install(scene.remote.duplicate(true))

func discard_pending() -> void:
	if scene.busy or scene._game_running() or scene.pending_patch.is_empty(): return
	var previous := scene.pending_patch.duplicate(true)
	# When a newer verified release is already known, this button now selects
	# it and starts the download in one action. It no longer silently just
	# deletes the resume pointer and leaves the user wondering what to click.
	if scene.pinned_commit.is_empty() and scene.online and State.U.valid(scene.remote) and scene.remote.get("commit")!=previous.get("commit") and scene.remote.get("commit")!=scene.local.get("commit"):
		var selected := scene.remote.duplicate(true)
		if not State.U.atomic_write(State.U.state_path("pending-update.json"),selected):
			scene.status.text = "Не удалось сохранить выбранную сборку"
			return
		scene.pending_patch=selected.duplicate(true)
		scene.status.text = "Выбрана новая сборка · начинаю загрузку"
		var completed: bool = await scene.install(selected)
		if completed:
			cleanup_abandoned_patch(previous)
		return
	if FileAccess.file_exists(State.U.state_path("pending-update.json")) and DirAccess.remove_absolute(State.U.state_path("pending-update.json"))!=OK:
		scene.status.text = "Не удалось изменить выбранную сборку"
		return
	scene.pending_patch={}
	scene.progress.value=0.0
	scene.percent.text="0%"
	scene.download_total=0
	scene.download_done=0
	scene.status.text = "Незавершённый патч сброшен"
	scene.details.text = "Нажми «Обновить», чтобы начать загрузку доступной версии."
	scene.refresh()

func cleanup_abandoned_patch(manifest: Dictionary) -> void:
	if not State.U.valid(manifest) or manifest.get("commit")==scene.local.get("commit"): return
	var folder := State.U.directory(manifest)
	for name in DirAccess.get_files_at(folder):
		for stem in ["NextRound","From-FACEIT-to-Legend","ESPORTS-CAREER-SIMULATOR"]:
			if name in [stem+".exe.part",stem+".pck.part"] or name.begins_with(stem+".exe.part.delta-"):
				DirAccess.remove_absolute(folder.path_join(name))
				break
