extends Node

const State = preload("res://controllers/state.gd")

var scene: State
var _preparing: Thread
var _manifest: Dictionary
var _apartments: bool
var _compatibility: bool


func _init(parent_scene: State) -> void:
	scene = parent_scene

# The only reusable result is a live supervisor holding both input files
# open without write/delete sharing. Never memoize a successful hash on disk.
func prepare_installed() -> void:
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless" or OS.has_environment("NR_LAUNCHER_TEST"): return
	if State.U.active_account.is_empty() or not scene.local_display_ok or scene._game_running() or scene.busy or _preparing!=null: return
	_manifest=scene.local.duplicate(true)
	_apartments=scene.settings.get("apartments",false)==true
	_compatibility=scene._use_opengl()
	OS.set_environment("ECS_APARTMENTS","1" if _apartments else "0")
	_preparing=Thread.new()
	if _preparing.start(scene._launch_task(_manifest,false))!=OK:
		_preparing=null
		scene.launch_session=""
		return
	scene.get_tree().create_timer(15.0).timeout.connect(retire_preparation)

func retire_preparation() -> void:
	while _preparing!=null and _preparing.is_alive(): await scene.get_tree().process_frame
	discard_preparation()

func discard_preparation() -> void:
	if _preparing==null: return
	var pending: Dictionary=_preparing.wait_to_finish()
	_preparing=null
	_manifest={}
	State.WindowsGameProcess.discard(pending.get("process",{}))
	scene.launch_session=""

func _claim_preparation(manifest: Dictionary, direct: bool) -> Dictionary:
	if _preparing==null: return {}
	if direct or _manifest!=manifest or _compatibility!=scene._use_opengl() or _apartments!=(scene.settings.get("apartments",false)==true):
		await retire_preparation()
		return {}
	scene.launch_worker=_preparing
	_preparing=null
	_manifest={}
	while scene.launch_worker.is_alive(): await scene.get_tree().process_frame
	var prepared: Dictionary=scene.launch_worker.wait_to_finish()
	scene.launch_worker=null
	var process: Dictionary=prepared.get("process",{})
	if prepared.get("locked",false) and OS.is_process_running(process.pid): return prepared
	State.WindowsGameProcess.discard(process)
	return {}

# Never terminate a game automatically because its log is slow or missing.
# The explicit recovery action targets only a child PID created by this launcher.
func _slow_launch() -> bool:
	return scene.game_pid>0 and not scene.game_ready and not scene.launch_cancelled and Time.get_ticks_msec()-scene.launch_started_ms>=State.LAUNCH_SLOW_MS

func _refresh_launch_recovery() -> void:
	if not is_instance_valid(scene.recovery_button): return
	if scene.direct_game_open:
		scene.recovery_button.text="Игра закрыта"
		scene.recovery_button.tooltip_text="Нажми только после закрытия игры, чтобы разрешить обновления."
		scene.recovery_button.disabled=false
		scene.launcher_home.set_recovery_glyph("check")
		return
	var stalled := _slow_launch()
	scene.recovery_button.text = "Отменить запуск" if stalled else "Папка игры"
	scene.recovery_button.tooltip_text = "Только если окно игры не появилось. Требуется подтверждение." if stalled else "Открыть папку установленной игры для прямого запуска EXE"
	scene.recovery_button.disabled = not stalled and (scene._game_running() or not scene.local_display_ok or (scene.busy and not scene.checking_remote))
	scene.launcher_home.set_recovery_glyph("stop" if stalled else "folder")

func launch_recovery() -> void:
	if scene.direct_game_open:
		var dialog := ConfirmationDialog.new()
		dialog.theme=scene.dialog_theme()
		dialog.title="Игра уже закрыта?"
		dialog.ok_button_text="Игра закрыта"
		dialog.cancel_button_text="Отмена"
		dialog.dialog_text="Подтверди, что закрыл игру. Это снова разрешит обновление и запуск."
		dialog.confirmed.connect(func():
			scene.direct_game_open=false
			scene.status.text="Готов к запуску"
			scene.details.text="Можно играть или обновить"
			scene.refresh())
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		scene.add_child(dialog)
		dialog.popup_centered(Vector2i(530,200))
		return
	if _slow_launch():
		var target := scene.game_pid
		var dialog := ConfirmationDialog.new()
		dialog.name = "ConfirmCancelLaunch"
		dialog.theme=scene.dialog_theme()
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
		scene.add_child(dialog)
		dialog.popup_centered(Vector2i(640,220))
		return
	if State.U.valid(scene.local) and not scene.launching and not scene._game_running() and (not scene.busy or scene.checking_remote):
		scene.open_folder(State.U.directory(scene.local))

func _mark_game_ready(ready_source: String) -> void:
	if scene.game_ready: return
	scene.game_ready=true
	scene.status.text="Игра запущена · главное меню готово"
	scene.details.text="Установленная версия · CPU"
	scene.log_download("Запуск: MENU READY · "+ready_source)
	scene.refresh()

func _launch_ready() -> bool:
	if not scene.launch_session.is_empty():
		var marker := State.WindowsGameProcess.read(scene.launch_session+".ready")
		return scene.native_game_pid>0 and int(marker.get("pid",-1))==scene.native_game_pid and not str(marker.get("source","")).is_empty()
	return FileAccess.file_exists(State.GAME_LOG) and FileAccess.get_file_as_string(State.GAME_LOG).contains("MENU READY:")

func _cancel_launch(target: int) -> void:
	# A delayed confirmation cannot kill a different launch or a ready game.
	if target<=0 or target!=scene.game_pid or not _slow_launch(): return
	if _launch_ready():
		_mark_game_ready("cancel-readiness-check")
		return
	if not OS.is_process_running(target): return
	# Native supervisor owns the actual process handle and performs the stop.
	var err := OS.kill(target) if scene.launch_session.is_empty() else State.WindowsGameProcess.cancel(scene.launch_session)
	scene.log_download("Запуск: запрос ручной остановки PID %d · код %d"%[target,err])
	if err==OK:
		scene.launch_cancelled=true
		scene.status.text="Остановка запуска…"
		scene.details.text="После остановки можно повторить"
	else:
		scene.status.text="Не удалось остановить запуск"
		scene.details.text="Код %d · открой Логи"%err
	scene.refresh()

func _direct_start_verified(path: String) -> bool:
	# ShellExecute is the same open operation as double-clicking the verified
	# standalone EXE. Never use it to start a separate-PCK build.
	# shell_open cannot forward the selected rendering arguments.
	if OS.get_name()!="Windows" or scene._use_opengl() or scene._has_cuda_payload() or not State.U.standalone(scene.local):
		return false
	scene.launch_worker=Thread.new()
	var err := scene.launch_worker.start(Callable(OS,"shell_open").bind(path))
	if err==OK:
		while scene.launch_worker.is_alive(): await scene.get_tree().process_frame
		err=int(scene.launch_worker.wait_to_finish())
	scene.launch_worker=null
	scene.log_download("Прямой запуск EXE: код %d · %s"%[err,path])
	if err!=OK:
		return false
	scene.direct_game_open=true
	scene.direct_launch_offered=false
	scene.status.text="Игра открыта через Windows"
	scene.details.text="После выхода нажми «Игра закрыта»"
	scene.details.tooltip_text="Windows приняла запрос запуска. Лаунчер не отслеживает процесс в этом режиме."
	scene.refresh()
	return true

func launch_installed(force_direct: bool=false,resume: bool=false) -> void:
	if State.U.active_account.is_empty() or (scene.busy and not scene.checking_remote) or scene._game_running(): return
	OS.set_environment("ECS_APARTMENTS","1" if scene.settings.get("apartments",false)==true else "0")
	scene.launch_serial+=1
	scene.launch_cancelled=false
	scene.direct_launch_offered=false
	scene.launching=true
	scene.game_ready=false
	scene.status.text="Проверка и запуск игры…"
	scene.details.text="Проверка целостности · без скачивания обновлений"
	scene.refresh()
	# Consume the one-shot verification or start a fresh check off the UI thread.
	var manifest := scene.local.duplicate(true)
	scene.log_download("Запуск установленной сборки "+str(manifest.get("commit",""))+" · CPU Stable")
	var prepared:=await _claim_preparation(manifest,force_direct)
	var err:=OK
	if prepared.is_empty():
		scene.launch_worker=Thread.new()
		err=scene.launch_worker.start(scene._launch_task(manifest,force_direct))
	if err!=OK:
		scene.launch_session=""
		scene.launch_worker=null
		scene.launching=false
		scene.status.text="Не удалось начать проверку игры"
		scene.log_download("Запуск: ошибка создания потока проверки %d"%err)
		scene.show_download_log()
		scene.refresh()
		return
	if prepared.is_empty():
		while scene.launch_worker.is_alive(): await scene.get_tree().process_frame
		prepared=scene.launch_worker.wait_to_finish()
		scene.launch_worker=null
	var verdict: String=prepared["verdict"]
	if verdict!="ok":
		scene.launch_session=""
		scene.launching=false
		if verdict=="missing":
			scene.status.text="Файлы игры отсутствуют · нажми «Проверить файлы»"
			scene.details.text="Обновление не запускается автоматически"
			scene.log_download("Запуск: отсутствует или неверный размер EXE")
		else:
			scene.status.text="Файлы повреждены · нажми «Проверить файлы»"
			scene.details.text="SHA-256 установленной игры не совпадает"
			scene.log_download("Запуск: проверка SHA-256 не пройдена")
		scene.refresh()
		return
	scene.status.text="Запуск игры…"
	scene.details.text="Файлы проверены · создание процесса"
	DirAccess.remove_absolute(State.GAME_LOG)
	var path: String=prepared["path"]
	if force_direct:
		var opened := await _direct_start_verified(path)
		scene.launching=false
		if not opened:
			scene.status.text="Не удалось запустить EXE напрямую"
			scene.details.text="Открой папку игры или нажми «Логи»"
		scene.refresh()
		return
	prepared["resume"]=resume
	scene.game_pid=scene._start_game(prepared)
	if scene.game_pid<=0:
		var opened := await _direct_start_verified(path)
		scene.launching=false
		if opened:
			scene.refresh()
			return
	scene.launching=false
	scene.launch_started_ms=Time.get_ticks_msec()
	scene.launch_poll_ms=0
	if scene.game_pid>0:
		scene.status.text="Игра запускается…"
		scene.details.text="Ожидание главного меню"
		scene.log_download("Запуск: отслеживаемый процесс %d · %s"%[scene.game_pid,path])
	else:
		scene.direct_launch_offered=true
		scene.status.text="Не удалось запустить EXE"
		scene.details.text="Открой папку игры или нажми «Логи»"
		scene.log_download("Запуск: OS.create_process вернул %d · %s"%[scene.game_pid,path])
		scene.show_download_log()
	scene.refresh()
