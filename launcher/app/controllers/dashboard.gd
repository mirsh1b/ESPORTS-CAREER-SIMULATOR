extends RefCounted

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# Stable metadata describes the exact installed EXE. An older local manifest
# may borrow metadata only when the remote commit AND both hashes match.
func _has_cuda_payload() -> bool:
	# Shell launch cannot guarantee a CPU-only environment for native CUDA builds.
	if scene.local.get("native_cuda")==true: return true
	if not State.U.valid(scene.local) or not State.U.valid(scene.remote) or scene.local.get("commit")!=scene.remote.get("commit"): return false
	for name in State.U.FILES:
		if scene.local["files"][name].get("sha256")!=scene.remote["files"][name].get("sha256") or int(scene.local["files"][name].get("size",0))!=int(scene.remote["files"][name].get("size",0)): return false
	return scene.remote.get("native_cuda")==true

func update_available() -> bool:
	return _can_update(scene.online and State.U.valid(scene.remote))

func _can_update(remote_ok: bool) -> bool:
	return remote_ok and scene.remote.get("commit")!=scene.local.get("commit") and scene.pinned_commit.is_empty()

func refresh_settings_summary() -> void:
	if scene.selected_tab!=4 or not is_instance_valid(scene.overlay): return
	var game_auto := scene.overlay.find_child("SettingsAutoGameState",true,false) as Label
	var launcher_auto := scene.overlay.find_child("SettingsAutoLauncherState",true,false) as Label
	if is_instance_valid(game_auto):
		game_auto.text="Игра  /  "+("Автоматически" if scene.auto_update else "Вручную")
		game_auto.add_theme_color_override("font_color",State.GREEN if scene.auto_update else State.MUTED)
	if is_instance_valid(launcher_auto):
		launcher_auto.text="Лаунчер  /  "+("Автоматически" if scene.auto_self else "Вручную")
		launcher_auto.add_theme_color_override("font_color",State.GREEN if scene.auto_self else State.MUTED)

func refresh_hero_state(installed_ok: bool, remote_ok: bool, same_build: bool) -> void:
	var caption := "Установлена"
	var tint := State.LauncherHome.MUTED
	var glyph := "check"
	if scene.launching or (scene.game_pid>0 and not scene.game_ready):
		caption="Запуск игры"
		tint=State.LauncherHome.BLUE
		glyph="clock"
	elif scene._game_running():
		caption="Игра запущена"
		tint=State.LauncherHome.GREEN
	elif scene.busy:
		caption="Идёт операция"
		tint=State.LauncherHome.BLUE
		glyph="download" if scene.patch_active else "clock"
	elif not scene.pinned_commit.is_empty() and installed_ok:
		caption="Версия зафиксирована"
		tint=State.LauncherHome.BLUE
		glyph="shield"
	elif not scene.pending_patch.is_empty():
		caption="Незавершённый патч"
		tint=State.LauncherHome.BLUE
		glyph="pause"
	elif not installed_ok:
		caption="Не установлена"
		tint=State.LauncherHome.BLUE
		glyph="download"
	elif same_build:
		caption="Актуальная версия"
		tint=State.LauncherHome.GREEN
	elif _can_update(remote_ok):
		caption="Доступно обновление"
		tint=State.LauncherHome.BLUE
		glyph="download"
	scene.launcher_home.set_indicator(caption,tint,glyph)

func refresh() -> void:
	# Build numbers are presentation only; equality still uses the complete SHA.
	var installed_ok := scene.local_display_ok
	var remote_ok := scene.online and scene.remote_display_ok
	var can_update := _can_update(remote_ok)
	var same_build: bool = installed_ok and remote_ok and scene.local["commit"] == scene.remote["commit"]
	var installed_display := State.BuildInfo.installed_display_from_valid(scene.local,scene.remote) if same_build else scene.local
	scene._release_row(scene.installed_label,scene.installed_date_label,installed_display,installed_ok,"Не установлена")
	scene._release_row(scene.available_label,scene.available_date_label,scene.remote,remote_ok,"—")
	if not remote_ok: scene.available_label.tooltip_text = "Проверка релиза недоступна"
	scene.available_label.add_theme_color_override("font_color",State.LauncherHome.GREEN if same_build else (State.LauncherHome.ACCENT if can_update else State.LauncherHome.MUTED))
	scene.launcher_home.refs.VersionLabel0.tooltip_text = scene.installed_label.tooltip_text
	scene.launcher_home.refs.OpenSavesHome.tooltip_text = scene.game_data_path().path_join("careers")
	scene.launcher_home.refs.VersionLabel1.tooltip_text = scene.available_label.tooltip_text
	refresh_hero_state(installed_ok,remote_ok,same_build)
	var locked: bool = scene.busy or scene._game_running()
	scene.apartment_button.disabled=scene._game_running()
	if is_instance_valid(scene.switch_button): scene.switch_button.disabled=locked or scene.manual_self_pending or scene.patch_self_probe_running
	scene.self_button.disabled = (locked and not scene.patch_active) or scene.patch_pause_requested or scene.manual_self_pending or not scene._self_supported()
	var target_version := State.SelfUpdate.product_label(scene.self_remote)
	scene.self_button.text = ("Обновить до "+target_version if not target_version.is_empty() and target_version!=scene._self_product_version() else "Обновить лаунчер") if scene.self_available() else "Проверить лаунчер"
	scene.self_button.tooltip_text = scene.self_status if not scene.self_status.is_empty() else ("Обновить лаунчер до "+target_version if scene.self_available() else "Проверить обновление самого лаунчера")
	# A missing/corrupt install has an actionable Play response, never a silent button.
	scene.play.disabled = (scene.busy and not scene.checking_remote) or scene._game_running() or not installed_ok
	scene.launcher_home.refs.ContinueCareer.disabled=scene.play.disabled
	scene.repair.disabled = locked
	scene.check_button.disabled = locked
	var starting := scene.launching or (scene.game_pid>0 and not scene.game_ready)
	scene.play.text = "ЗАПУСК…" if starting else ("Игра запущена" if scene._game_running() else "ИГРАТЬ")
	scene.play.tooltip_text = "Запустить установленную версию без скачивания обновлений"
	if not installed_ok: scene.play.tooltip_text="Сначала установи игру"
	elif scene._game_running(): scene.play.tooltip_text="Игра запускается" if starting else "Игра уже запущена"
	elif scene.play.disabled: scene.play.tooltip_text="Дождись завершения текущей операции"
	scene._refresh_launch_recovery()
	var pending_number := int(State.BuildInfo.metadata(scene.pending_patch).get("stable_number",0)) if not scene.pending_patch.is_empty() else 0
	var remote_number := int(State.BuildInfo.metadata(scene.remote).get("stable_number",0)) if remote_ok else 0
	var newer_patch_available: bool = not scene.pending_patch.is_empty() and can_update and scene.remote.get("commit")!=scene.pending_patch.get("commit")
	var update_glyph := "download" if not installed_ok or not scene.pending_patch.is_empty() else "refresh"
	scene.update_button.text = ("Продолжить №%d"%pending_number if pending_number>0 else "Продолжить") if not scene.pending_patch.is_empty() else ("Установить" if not installed_ok else "Обновить")
	scene.update_button.disabled = (locked or (installed_ok and (not scene.pinned_commit.is_empty() or (scene.pending_patch.is_empty() and remote_ok and same_build)))) and not scene.patch_active
	if scene.patch_active:
		update_glyph = "pause"
		scene.update_button.text = "Пауза…" if scene.patch_pause_requested else "Пауза"
		scene.update_button.disabled = scene.patch_pause_requested
	scene.discard_patch.visible = scene.selected_tab==0 and not scene.pending_patch.is_empty()
	scene.discard_patch.disabled = locked
	if newer_patch_available:
		scene.discard_patch.text = "Скачать №%d"%remote_number if remote_number>0 else "Скачать новую"
		scene.discard_patch.tooltip_text = "Заменить незавершённый патч №%d на проверенную версию №%d и сразу начать загрузку."%[pending_number,remote_number]
	else:
		scene.discard_patch.text = "Сбросить патч"
		scene.discard_patch.tooltip_text = "Отменить незавершённый патч. Чтобы продолжить его, нажми «ПРОДОЛЖИТЬ»."
	var update_primary := not installed_ok or can_update or not scene.pending_patch.is_empty()
	scene.launcher_home.layout_actions(scene._game_running() and not starting,update_primary,update_glyph,scene.self_available())
	if not scene.pending_patch.is_empty():
		var pending_caption := "№%d"%pending_number if pending_number>0 else "выбранную версию"
		var newer_caption := " Для перехода на новую версию нажми нижнюю кнопку." if newer_patch_available else ""
		scene.update_button.tooltip_text = "Продолжить загрузку "+pending_caption+" без повторного скачивания проверенных частей."+newer_caption
	else:
		scene.update_button.tooltip_text = "Скачать проверенное обновление без автоматического запуска игры"
	if scene.patch_active:
		scene.update_button.tooltip_text = "Приостановить загрузку. Проверенные части останутся на диске."
		scene.self_button.tooltip_text = "Приостановить игровой патч и проверить обновление лаунчера."
	scene.launcher_home.set_online(scene.online)
	scene._refresh_service_state()
	# check_remote already sanitized the current release's news on receipt.
	var feed: Dictionary = scene.news_cache if remote_ok and scene.news_cache.get("commit")==scene.remote["commit"] else scene.news_source()
	var items: Array=feed.get("news",[])
	scene.news_title.text=State.BuildInfo.title(feed) if not feed.is_empty() else "Последняя версия игры"
	scene.news_body.text=str(items[0]["title"]) if not items.is_empty() else "Важные изменения появятся в новостях."
	scene.news_meta.text="ПОСЛЕДНЕЕ ОБНОВЛЕНИЕ" if items.is_empty() else str(items[0]["category"]).to_upper()+"    /    "+State.News.date_caption(str(items[0]["date"]))
	scene.news_body.tooltip_text=str(items[0]["title"]) if not items.is_empty() else ""
	scene.news_body.mouse_filter=Control.MOUSE_FILTER_PASS
	scene.news_excerpt.text=str(items[0]["body"]) if not items.is_empty() else "Открой ленту новостей, чтобы узнать подробности."
	scene.news_excerpt.tooltip_text=scene.news_excerpt.text
	scene.launcher_home.layout_news()
	if scene.selected_tab==1: scene.render_news()
	scene.refresh_save_controls()
	refresh_settings_summary()
