extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# A single click locks the chosen release. New releases cannot change these
# URLs or invalidate progress. No full-download fallback on a failed delta.
func install_incremental(m: Dictionary, folder: String) -> bool:
	var target := State.U.file_path(folder,m,"NextRound.exe")
	var stage := target+".part"
	var size := int(m["files"]["NextRound.exe"]["size"])
	var hash := str(m["files"]["NextRound.exe"]["sha256"])
	# A resumed installation may already have the complete target. This read-only
	# hint must not stall input; finish_install still re-verifies the whole build.
	var cached_exe: Variant = false
	if FileAccess.file_exists(target):
		cached_exe = await scene.run_disk(Callable(State.U,"matches").bind(target,{"size":size,"sha256":hash}))
	if scene.patch_pause_requested: return scene.pause_patch()
	if not cached_exe is bool: return scene.patch_failed("Не удалось запустить проверку EXE. Старая версия сохранена.")
	if not cached_exe:
		scene.status.text = "Подготовка патча…"
		scene.details.text = "Сравнение с установленными файлами"
		var old := State.U.file_path(State.U.directory(scene.local),scene.local,"NextRound.exe") if State.U.valid(scene.local) else ""
		var worker := Thread.new()
		var err := worker.start(Callable(State.PatchData,"prepare").bind(old,scene.local.get("patch_chunks",[]),stage,m["patch_chunks"],size))
		if err!=OK: return scene.patch_failed("Не удалось запустить подготовку патча")
		while worker.is_alive(): await scene.get_tree().process_frame
		var plan: Dictionary = worker.wait_to_finish()
		if scene.patch_pause_requested: return scene.pause_patch()
		if plan.has("error"): return scene.patch_failed(str(plan["error"]))
		scene.download_total=int(plan["bytes"])
		scene.download_done=0
		scene.log_download("Патч: %d байт из старой версии, %d сохранено, %d требуется скачать" % [plan["reused"],plan["resumed"],scene.download_total])
		scene.status.text = "Загрузка только изменений"
		scene.details.text = "Нужно скачать %.1f МБ из %.1f МБ" % [float(scene.download_total)/1048576.0,float(size)/1048576.0]
		scene.speed_sample_ms=0
		var missing: Array = plan["missing"]
		scene.log_download("Патч %s: %d отдельных диапазонов" % [str(m["commit"]).left(12),missing.size()])
		# A native manifest is a hint for the first range, not a permanent
		# transport decision for hundreds of independent patch requests.
		var native_left := 1 if scene.prefer_native and scene.native_http.available() else 0
		var offset := 0
		while offset<missing.size():
			if scene.patch_pause_requested: return scene.pause_patch()
			var native_only := native_left>0 and scene.native_http.available()
			var first_hint := native_only and offset==0
			var batch_size := mini(native_left,6) if native_only else 6
			var stop := mini(missing.size(),offset+batch_size)
			if native_only: native_left-=(stop-offset)
			scene.range_jobs.clear()
			for i in range(offset,stop):
				var job: Dictionary=missing[i]
				job["path"]=stage+".delta-%d"%i
				job["ok"]=false
				job["request"]=null
				scene.range_jobs.append(job)
			scene.downloading=true
			for attempt in range(0 if native_only else 2):
				if scene.patch_pause_requested: break
				scene.status.text = "Загрузка только изменений" if attempt==0 else "Повтор недостающих частей…"
				var accepted := 0
				for job in scene.range_jobs:
					if not job["ok"]: scene.start_range(job,scene._asset_url(m,"NextRound.exe"),size)
				while true:
					var pending := false
					for job in scene.range_jobs:
						if job["done"]: continue
						var request: HTTPRequest=job["request"]
						if scene.patch_pause_requested:
							request.cancel_request()
							job["done"]=true
							job["ok"]=false
							continue
						var received := request.get_downloaded_bytes()
						if received>int(job["last_bytes"]):
							job["last_bytes"]=received
							job["last_progress"]=Time.get_ticks_msec()
						elif Time.get_ticks_msec()-int(job["last_progress"])>=mini(scene.stall_limit_ms(),15000):
							request.cancel_request()
							job["done"]=true
							job["ok"]=false
							job["error"]="Нет новых данных за %d с" % ceili(float(mini(scene.stall_limit_ms(),15000))/1000.0)
							scene.log_download("Патч Range %d-%d: %s (%d байт)" % [job["first"],job["last"],job["error"],received])
							continue
						pending=true
					if not pending: break
					await scene.get_tree().process_frame
				var failed := false
				for job in scene.range_jobs:
					var request: HTTPRequest=job["request"]
					if is_instance_valid(request): request.queue_free()
					job["request"]=null
					if job.get("applied",false): continue
					if job["ok"] and State.PatchData.apply_range(stage,str(job["path"]),job):
						job["applied"]=true
						accepted+=1
					else:
						if job["ok"]: job["error"]="SHA-256 части не совпал"
						job["ok"]=false
						failed=true
					DirAccess.remove_absolute(str(job["path"]))
				if not failed or scene.patch_pause_requested: break
				# If the whole batch failed, change transport immediately instead
				# of repeating six identical stalled connections.
				if accepted==0 and scene.native_http.available():
					# Only a whole failed first pass can suspend parallelism.
					# Probe HTTPRequest again after three batches on native TLS.
					if attempt==0 and scene.range_jobs.size()>1:
						native_left=18
						scene.log_download("Патч: переход на Windows curl ещё на 18 частей")
					break
				if attempt==0: await scene.get_tree().create_timer(0.5).timeout
			# Native TLS can recover only missing ranges; previously verified chunks stay intact.
			if scene.native_http.available():
				var consecutive_failures := 0
				var retry_timeout := not first_hint
				for job in scene.range_jobs:
					if scene.patch_pause_requested: break
					if job.get("applied",false): continue
					scene.status.text="Резервное соединение Windows…"
					job["ok"]=await scene.native_patch_range(job,scene._asset_url(m,"NextRound.exe"),size)
					# At most one delayed retry per batch for a transport
					# timeout, never for a bad payload.
					if retry_timeout and consecutive_failures==0 and job.get("range_timeout",false) and not scene.patch_pause_requested:
						retry_timeout=false
						scene.status.text="Повтор недостающей части…"
						await scene.get_tree().create_timer(0.75).timeout
						if scene.patch_pause_requested: break
						consecutive_failures+=1
						job["ok"]=await scene.native_patch_range(job,scene._asset_url(m,"NextRound.exe"),size)
					if job["ok"] and State.PatchData.apply_range(stage,str(job["path"]),job):
						job["applied"]=true
						consecutive_failures=0
					else:
						if job["ok"]: job["error"]="SHA-256 части не совпал"
						job["ok"]=false
						consecutive_failures+=1
					DirAccess.remove_absolute(str(job["path"]))
					# Avoid minutes of sequential timeouts on an unavailable CDN.
					if consecutive_failures>=2: break
			scene.downloading=false
			var failed := false
			var failure_reason := ""
			for job in scene.range_jobs:
				if job.get("applied",false): scene.download_done+=int(job["size"])
				else:
					failed=true
					var reason := str(job.get("error",""))
					if not reason.is_empty(): failure_reason=reason
			scene.range_jobs.clear()
			if scene.patch_pause_requested: return scene.pause_patch()
			# A timed-out singleton hint has committed no bytes. Retry it
			# via the standard path, with the hint already consumed.
			if failed and first_hint and missing[0].get("range_timeout",false):
				scene.log_download("Начальный Windows Range не передал данные · пробую другое соединение")
				continue
			if failed:
				return scene.patch_failed("Патч приостановлен: "+(failure_reason if not failure_reason.is_empty() else "сервер не передал данные")+". Проверенные части сохранены. Нажми «Продолжить».")
			offset=stop
			await scene.get_tree().process_frame
		scene.status.text = "Проверка собранного EXE…"
		await scene.get_tree().process_frame
		if scene.patch_pause_requested: return scene.pause_patch()
		if not scene.file_matches(stage,size,hash): return scene.patch_failed("Контрольная сумма патча не совпала. Старая версия сохранена.")
		if DirAccess.rename_absolute(stage,target)!=OK: return scene.patch_failed("Не удалось завершить запись EXE")
	if scene.patch_pause_requested: return scene.pause_patch()
	# Final verified package extraction and activation are not interruptible.
	scene.patch_active=false
	scene.refresh()
	var pack := State.U.file_path(folder,m,"NextRound.pck")
	var pack_size := int(m["files"]["NextRound.pck"]["size"])
	var pack_hash := str(m["files"]["NextRound.pck"]["sha256"])
	var cached_pack: Variant = false
	if FileAccess.file_exists(pack):
		cached_pack = await scene.run_disk(Callable(State.U,"matches").bind(pack,{"size":pack_size,"sha256":pack_hash}))
	if not cached_pack is bool: return scene.patch_failed("Не удалось запустить проверку игрового пакета. Старая версия сохранена.")
	if not cached_pack:
		scene.status.text = "Извлечение игрового пакета…"
		scene.details.text = "Без повторного скачивания PCK"
		await scene.get_tree().process_frame
		if (await scene.run_disk(Callable(State.U,"extract_pack").bind(target,pack+".part",pack_size,pack_hash)))!=true or DirAccess.rename_absolute(pack+".part",pack)!=OK:
			return scene.patch_failed("Не удалось проверить игровой пакет. Старая версия сохранена.")
	return await scene.finish_install(m)
