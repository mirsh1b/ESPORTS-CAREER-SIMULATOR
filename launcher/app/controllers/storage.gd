extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# Old installed revisions still use NEXT ROUND. The new release carries
# an explicit fixed directory identifier, never an arbitrary path.
func game_data_path() -> String:
	var parent := OS.get_user_data_dir().get_base_dir()
	# Reinstalling just the launcher must not hide an existing ftl-v1 career.
	if scene.local.get("save_data_dir")=="ftl-v1" or (scene.local.is_empty() and DirAccess.dir_exists_absolute(parent.path_join(State.U.PREVIOUS_NAME))):
		return parent.path_join(State.U.PREVIOUS_NAME)
	return parent.path_join("NEXT ROUND")

func _other_game_data_path() -> String:
	var name := "NEXT ROUND" if game_data_path().get_file()==State.U.PREVIOUS_NAME else State.U.PREVIOUS_NAME
	return OS.get_user_data_dir().get_base_dir().path_join(name)

func backup_path() -> String:
	return ProjectSettings.globalize_path(State.U.account_path("career-backups"))

func run_disk(task: Callable) -> Variant:
	if scene.disk_worker!=null: return null
	scene.disk_worker=Thread.new()
	if scene.disk_worker.start(task)!=OK:
		scene.disk_worker=null
		return null
	while scene.disk_worker.is_alive(): await scene.get_tree().process_frame
	var result: Variant=scene.disk_worker.wait_to_finish()
	scene.disk_worker=null
	return result

func backup_career(reason: String) -> bool:
	scene.status.text="Резервное копирование карьеры…"
	var result: Variant=await run_disk(Callable(State.Maintenance,"snapshot").bind(game_data_path(),backup_path(),str(scene.local.get("commit","")),reason))
	if not result is Dictionary or not result.get("ok",false):
		var error := str(result.get("error","Не удалось начать резервное копирование")) if result is Dictionary else "Не удалось начать резервное копирование"
		scene.report_download_error(error)
		scene.status.text="Карьера не скопирована · операция отменена"
		return false
	scene.log_download("Резервная копия: "+JSON.stringify(result))
	var total := int(result.get("count",0))
	# Back up both generations before rollback/update, in separate catalogs.
	# This avoids losing progress made with either directory layout.
	var other := _other_game_data_path()
	if DirAccess.dir_exists_absolute(other):
		var other_result: Variant=await run_disk(Callable(State.Maintenance,"snapshot").bind(other,backup_path().path_join("other-"+other.get_file()),str(scene.local.get("commit","")),reason))
		if not other_result is Dictionary or not other_result.get("ok",false):
			scene.status.text="Не удалось защитить вторую папку карьер · операция отменена"
			return false
		total+=int(other_result.get("count",0))
		scene.log_download("Резервная копия второй папки: "+JSON.stringify(other_result))
	scene.status.text="Сохранения не найдены" if total==0 else "Резервная копия проверена · файлов: %d"%total
	return true

func manual_backup() -> void:
	if scene.busy or scene._game_running():
		if is_instance_valid(scene.tab_status): scene.tab_status.text="Сначала закрой игру и заверши обновление"
		return
	scene.busy=true
	scene.refresh()
	await backup_career("manual")
	scene.busy=false
	if is_instance_valid(scene.tab_status): scene.tab_status.text=scene.status.text
	scene.refresh()

func show_storage(target: Label) -> void:
	if not is_instance_valid(target): return
	if scene.busy or scene._game_running() or scene.storage_worker!=null:
		target.text="Диск: завершите текущую операцию для проверки"
		return
	scene.storage_worker=Thread.new()
	if scene.storage_worker.start(Callable(State.Maintenance,"storage").bind(State.U.root()))!=OK:
		scene.storage_worker=null
		target.text="Не удалось проверить диск"
		return
	while scene.storage_worker.is_alive(): await scene.get_tree().process_frame
	var data: Dictionary=scene.storage_worker.wait_to_finish()
	scene.storage_worker=null
	if is_instance_valid(target):
		target.text="Версий: %d · Занято %.1f МБ · Свободно %.1f ГБ"%[data["versions"],float(data["bytes"])/1048576.0,float(data["free"])/1073741824.0]

func open_link(path: String) -> void:
	var result: int = scene._open_external(path)
	var message := "Открыто" if result == OK else "Не удалось открыть: " + path
	if is_instance_valid(scene.tab_status): scene.tab_status.text = message
	else: scene.status.text = message

func open_folder(path: String) -> void:
	if DirAccess.make_dir_recursive_absolute(path)!=OK:
		if is_instance_valid(scene.tab_status): scene.tab_status.text = "Не удалось создать папку"
		else: scene.status.text = "Не удалось создать папку"
		return
	open_link(ProjectSettings.globalize_path(path))

func open_save_folder() -> void:
	# Career slots live in the game data directory, not the launcher or install folder.
	open_folder(game_data_path().path_join("careers"))

func open_screenshots() -> void:
	open_folder(game_data_path().path_join("screenshots"))

func capture_launcher() -> void:
	scene.show_tab(0)
	if DisplayServer.get_name()=="headless":
		scene.status.text = "Снимок требует графического режима"
		return
	await RenderingServer.frame_post_draw
	var folder := game_data_path().path_join("screenshots")
	var result := DirAccess.make_dir_recursive_absolute(folder)
	if result==OK:
		result = scene.get_viewport().get_texture().get_image().save_png(folder.path_join("launcher-%d.png" % Time.get_ticks_msec()))
	scene.status.text = "Скриншот сохранён" if result==OK else "Не удалось сохранить скриншот"
