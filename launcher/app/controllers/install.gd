extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func repair_files() -> void:
	if scene.busy or scene._game_running(): return
	if State.U.valid(scene.local):
		scene.busy=true
		scene.status.text="Проверка файлов…"
		scene.refresh()
		var verified: Variant=await scene.run_disk(Callable(State.U,"verify").bind(scene.local.duplicate(true)))
		scene.busy=false
		scene.refresh()
		if verified==true:
			scene.status.text = "Файлы исправны · SHA-256 совпадает"
			return
		if verified==null:
			scene.status.text="Не удалось запустить проверку файлов"
			return
		await install(scene.local)
		return
	if not scene.online and not await scene.check_remote(): return
	await install(scene.remote)

func _prune_game_versions(activated: bool=false) -> void:
	if not State.GameCache.enabled() or not scene.pending_patch.is_empty() or scene.patch_active or scene.local.is_empty(): return
	if activated and State.GameCache.remember(scene.settings,scene.local): scene._save_settings()
	scene.game_cache.request(scene.get_tree(),scene.local,scene.pinned_commit,scene.settings)

func install(m: Dictionary, restoring: bool=false) -> bool:
	if State.U.active_account.is_empty() or scene.busy or not State.U.valid(m) or scene._game_running(): return false
	if State.U.active_account in State.U.STABLE_ACCOUNTS:
		if not scene.online or not scene._same_stable_release(m,scene.remote):
			scene.status.text="Для %s доступен только подтверждённый Stable."%State.U.active_account
			return false
		# Use approved chunk metadata too, not the local resume pointer.
		m=scene.remote.duplicate(true)
	scene.busy = true
	scene.refresh()
	await scene.launch_controller.retire_preparation()
	var folder := State.U.directory(m)
	var folder_error := DirAccess.make_dir_recursive_absolute(folder)
	if folder_error!=OK:
		scene.busy = false
		scene.status.text = "Нет доступа к папке установки"
		scene.report_download_error("Создание папки · код %d" % folder_error)
		scene.refresh()
		return false
	scene.status.text="Проверка места на диске…"
	var space: Variant=await scene.run_disk(Callable(State.Maintenance,"space_plan").bind(m,folder))
	if not space is Dictionary or not space.get("ok",false):
		return patch_failed(str(space.get("error","Недостаточно места")) if space is Dictionary else "Не удалось проверить диск")
	if scene.local.get("commit")!=m["commit"] and not await scene.backup_career("rollback" if restoring else "update"):
		scene.busy=false
		scene.refresh()
		return false
	scene.progress.value = 0
	scene.percent.text = "0%"
	scene.download_total = 0
	scene.download_done = 0
	# Recovery uses the exact archived assets and must not replace a paused
	# forward update's resume pointer or follow the live latest channel.
	if not restoring and m.has("patch_chunks") and scene.local.get("commit")!=m["commit"]:
		if not State.U.atomic_write(State.U.state_path("pending-update.json"),m): return patch_failed("Не удалось сохранить выбранную сборку")
		scene.pending_patch=m.duplicate(true)
		scene.patch_active=true
		scene.patch_pause_requested=false
		scene.refresh()
		var completed: bool = await scene.install_incremental(m,folder)
		scene.patch_active=false
		scene.patch_pause_requested=false
		scene.refresh()
		return completed
	# Reuse identical verified files from the active or previous installation.
	var pending_files: Array[String] = []
	var candidates := [scene.local,State.U.read(State.U.state_path("current.bak"))]
	for n in State.U.FILES:
		var target := State.U.file_path(folder,m,n)
		var size := int(m["files"][n]["size"])
		var digest := str(m["files"][n]["sha256"])
		if scene.file_matches(target,size,digest): continue
		var reused := false
		for candidate in candidates:
			if not State.U.valid(candidate) or candidate["commit"]==m["commit"]: continue
			if str(candidate["files"][n]["sha256"])!=digest: continue
			var source := State.U.file_path(State.U.directory(candidate),candidate,n)
			if not scene.file_matches(source,size,digest): continue
			var reuse_part := target+".reuse"
			if DirAccess.copy_absolute(source,reuse_part)==OK and scene.file_matches(reuse_part,size,digest) and DirAccess.rename_absolute(reuse_part,target)==OK:
				reused = true
				break
			DirAccess.remove_absolute(reuse_part)
		if not reused:
			pending_files.append(n)
			# Stable releases already contain this same PCK inside the EXE.
			if n!="NextRound.pck" or str(m.get("channel",""))!="windows-smoke-tested":
				scene.download_total += size
	scene.start_ms = Time.get_ticks_msec()
	for n in pending_files:
		var target := State.U.file_path(folder,m,n)
		var part := target + ".part"
		var size := int(m["files"][n]["size"])
		if n=="NextRound.pck" and str(m.get("channel",""))=="windows-smoke-tested":
			scene.status.text = "Извлечение игрового пакета…"
			scene.details.text = "Без повторного скачивания PCK"
			await scene.get_tree().process_frame
			if (await scene.run_disk(Callable(State.U,"extract_pack").bind(State.U.file_path(folder,m,"NextRound.exe"),part,size,str(m["files"][n]["sha256"]))))==true and DirAccess.rename_absolute(part,target)==OK:
				scene.log_download("PCK извлечён из EXE; сэкономлено %d байт" % size)
				continue
			DirAccess.remove_absolute(part)
			scene.download_total += size
			scene.log_download("Извлечение PCK не прошло проверку; обычная загрузка")
		scene.status.text = "Загрузка " + State.U.asset_name(m,n)
		scene.speed_sample_ms = 0
		var good: bool = await scene.download_self_asset(scene._asset_url(m,n),part,size,str(m["files"][n]["sha256"]))
		scene.downloading = false
		var rename_error := DirAccess.rename_absolute(part,target) if good else OK
		if not good or rename_error!=OK:
			if rename_error!=OK: scene.report_download_error("Не заменить файл · код %d" % rename_error)
			DirAccess.remove_absolute(part)
			scene.busy = false
			scene.status.text = "Не удалось загрузить " + State.U.asset_name(m,n)
			scene.details.text = scene.last_download_error if not scene.last_download_error.is_empty() else "Подробности: Логи"
			scene.refresh()
			return false
		scene.download_done += size
	return await finish_install(m)

func finish_install(m: Dictionary) -> bool:
	scene.status.text="Проверка и активация сборки…"
	var activated:=false
	if State.U.active_account in State.U.STABLE_ACCOUNTS:
		# Hashing may take time. Verify on the disk worker, then check the
		# shared Stable immediately before the short synchronous state write.
		var prepared: Variant=await scene.run_disk(Callable(State.U,"prepare_activation").bind(m))
		if prepared is Dictionary and prepared.get("ok",false):
			var latest: Dictionary=await scene.account_release_info.refresh_main(true)
			if not scene._same_stable_release(m,latest):
				return patch_failed("Последний Stable изменился или недоступен · установка сохранена")
			activated=State.U.commit_activation(m,prepared)
	else:
		activated=(await scene.run_disk(Callable(State.U,"activate").bind(m)))==true
	if not activated:
		scene.busy = false
		scene.status.text = "Не удалось активировать сборку"
		scene.report_download_error("Проверка файлов или запись current.json не удалась")
		scene.refresh()
		return false
	scene.local = m.duplicate(true)
	if scene.pending_patch.get("commit")==m["commit"]:
		scene.pending_patch={}
		DirAccess.remove_absolute(State.U.state_path("pending-update.json"))
	scene.busy = false
	scene.progress.value = 100
	scene.percent.text = "100%"
	scene.status.text = "Обновление установлено"
	scene.details.text = "Целостность файлов подтверждена"
	scene.details.tooltip_text = ""
	scene.log_download("Активирована сборка " + str(m["commit"]))
	scene._prune_game_versions.call_deferred(true)
	scene.refresh()
	return true

func patch_failed(message: String) -> bool:
	scene.downloading=false
	scene.busy=false
	scene.status.text="Обновление приостановлено"
	scene.report_download_error(message)
	scene.refresh()
	return false

func rollback() -> void:
	if State.U.active_account in ["artem666","soul"]:
		scene.status.text="Для канала Stable откат недоступен"
		return
	if scene.busy or scene._game_running():
		scene.status.text = "Сначала заверши загрузку или закрой игру"
		return
	var prev := State.U.read(State.U.state_path("current.bak"))
	if not State.U.valid(prev):
		scene.status.text="Нет исправной предыдущей версии"
		return
	scene.busy=true
	scene.refresh()
	await scene.launch_controller.retire_preparation()
	await scene.game_cache.before_rollback(scene.get_tree())
	if not State.U.present(prev):
		# current.bak is intentionally a manifest, not a second resident game.
		# Reuse the normal verified transfer and career snapshot before switching.
		scene.busy=false
		scene.status.text="Загрузка предыдущей версии…"
		if not await install(prev,true):
			scene.status.text="Откат не выполнен · "+scene.status.text
			scene.refresh()
			return
	else:
		if not await scene.backup_career("rollback"):
			scene.busy=false
			scene.refresh()
			return
		scene.status.text="Проверка резервной версии…"
		var restored: Variant=await scene.run_disk(Callable(State.U,"activate").bind(prev))
		scene.busy=false
		if restored!=true:
			scene.status.text="Нет исправной предыдущей версии"
			scene.refresh()
			return
		scene.local=prev
		scene._prune_game_versions.call_deferred(true)
	scene.pinned_commit=str(prev["commit"])
	scene._save_settings()
	scene.status.text="Восстановлена предыдущая версия"
	scene.refresh()
