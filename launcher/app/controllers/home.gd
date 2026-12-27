extends RefCounted

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func build() -> void:
	# Presentation is shared with the approved scene. Keep work, permissions
	# and all update / account decisions in the existing launcher controller.
	if not is_instance_valid(scene.launcher_home):
		scene.launcher_home = State.HomeScene.instantiate() as State.LauncherHome
		scene.add_child(scene.launcher_home)
	var ui := scene.launcher_home.refs
	scene.nav = scene.launcher_home.nav
	for i in range(scene.nav.size()):
		scene.nav[i].pressed.connect(scene.show_tab.bind(i))
	scene.switch_button = ui.SwitchAccount
	scene.switch_button.pressed.connect(scene.switch_account)
	scene.switch_button.tooltip_text = "Выйти из "+State.U.active_account+", удалить сохранённый вход и выбрать другой аккаунт"
	scene.self_version = ui.ActiveAccount
	scene.self_version.text = State.U.active_account
	var channel := "Последний Stable · автообновления" if State.U.active_account in State.U.STABLE_ACCOUNTS else "Автоматический канал main"
	scene.self_version.tooltip_text = State.U.active_account+" · "+channel+" · Версия лаунчера: "+scene._self_product_version()+" · Техническая сборка №%d"%scene._self_number()
	ui.Avatar.text = State.U.active_account.left(1).to_upper()
	ui.LauncherEdition.text = str(ProjectSettings.get_setting("launcher/product_edition","Final Beta")).to_upper()
	var build_text := "№%d"%scene._self_number() if scene._self_number()>0 else "DEV"
	ui.LauncherFooterVersion.text = "Лаунчер "+scene._self_product_version().replace(" - ","  ·  ")+"  ·  сборка "+build_text
	ui.LauncherFooterVersion.tooltip_text = "Техническая сборка лаунчера №%d"%scene._self_number()
	scene.self_button = ui.UpdateLauncher
	scene.self_button.pressed.connect(scene.self_action)

	scene.play = ui.Play
	scene.play.pressed.connect(scene.launch_installed)
	ui.ContinueCareer.pressed.connect(scene.launch_installed.bind(false,true))
	scene.update_button = ui.UpdateGame
	scene.update_button.pressed.connect(scene.update_game)
	scene.repair = ui.Repair
	scene.repair.pressed.connect(scene.repair_files)
	scene.check_button = ui.CheckUpdates
	scene.check_button.pressed.connect(scene.check_remote.bind(true))
	scene.check_button.tooltip_text = "Проверить обновления игры"
	scene.discard_patch = ui.DiscardPatch
	scene.discard_patch.pressed.connect(scene.discard_pending)
	scene.apartment_button = ui.ApartmentMode
	scene.apartment_menu = PopupMenu.new()
	scene.apartment_menu.name = "ApartmentChoices"
	scene.apartment_menu.add_theme_stylebox_override("panel",scene.style("111e30","36516d",10))
	scene.apartment_menu.add_theme_stylebox_override("hover",scene.style("183b46","276059",6))
	scene.apartment_menu.add_theme_font_size_override("font_size",17)
	scene.apartment_menu.add_theme_constant_override("v_separation",18)
	scene.apartment_menu.add_radio_check_item("Без квартир",0)
	scene.apartment_menu.add_radio_check_item("С квартирами  ·  Экспериментальный",1)
	scene.apartment_menu.set_item_tooltip(1,"Вход в карьеру через компьютер, сон до утра и три квартиры.")
	scene.apartment_button.add_child(scene.apartment_menu)
	scene.apartment_menu.id_pressed.connect(scene._choose_apartments)
	scene.apartment_button.pressed.connect(scene._open_apartment_menu)
	scene._sync_apartments()
	scene.recovery_button = ui.LaunchRecovery
	scene.recovery_button.pressed.connect(scene.launch_recovery)
	ui.DownloadLogs.pressed.connect(scene.show_download_log)
	ui.OpenSavesHome.pressed.connect(scene.open_save_folder)
	ui.OpenSavesHome.tooltip_text = scene.game_data_path().path_join("careers")
	ui.PatchHistory.pressed.connect(scene.show_tab.bind(1))
	ui.AllNews.pressed.connect(scene.show_tab.bind(1))

	scene.status = ui.Status
	scene.status.text = "Игра готова к запуску" if scene.local_display_ok else "Игра не установлена"
	scene.details = ui.Details
	scene.details.text = "Готов к проверке обновлений"
	scene.progress = ui.Progress
	scene.percent = ui.Percent
	scene.percent.text = "0%"
	scene.transfer_hint = ui.TransferEta
	scene.installed_label = ui.InstalledGameBuild
	scene.available_label = ui.AvailableGameBuild
	scene.installed_date_label = ui.InstalledReleaseDate
	scene.available_date_label = ui.AvailableReleaseDate
	ui.VersionLabel1.text = "Общий канал"
	scene.artem_available_label = ui.ArtemAvailableBuild
	scene.soul_available_label = ui.SoulAvailableBuild
	scene._refresh_stable_available()
	scene.news_meta = ui.LauncherNewsMeta
	scene.news_title = ui.NewsTitle
	scene.news_body = ui.NewsBody
	scene.news_excerpt = ui.LauncherNewsExcerpt
	scene.playtime_label = ui.TotalPlaytime
	scene.playtime_label.text = "—"
	scene.playtime_label.tooltip_text = "Общее время открытой игры на этом ПК: меню, загрузки, паузы и все карьеры. Старые записанные сессии учтены без дублей. Часы до появления счётчика неизвестны."
	scene.career_rank_icon = ui.CareerFaceitLevelBadge
	scene.career_elo_label = ui.CareerElo
	scene.career_elo_label.text = "Нет рейтинга"
	scene.career_elo_label.tooltip_text = "Последний сохранённый рейтинг этой карьеры."
	scene.career_rank_label = ui.CareerRankDetails
	scene.career_rank_label.text = "После сохранения игры"

# Display a compact date beside the build. Retain the full caption, timezone,
# complete commit and technical EXE number in both native tooltips.
func _release_row(caption: Label, date: Label, data: Dictionary, present: bool, missing: String) -> void:
	var full := State.BuildInfo.stable_caption(data) if present else missing
	caption.text = full.get_slice("\n",0)
	var stamp := full.get_slice("\n",1)
	date.text = stamp.left(5)+" · "+stamp.substr(11,5) if stamp.ends_with("UTC+3") else ""
	date.tooltip_text = State.BuildInfo.tooltip(data) if present else ""
	caption.tooltip_text = date.tooltip_text if present else missing

func show_tab(tab: int) -> void:
	if tab<0 or tab>=scene.nav.size(): return
	scene.selected_tab = tab
	scene.launcher_home.set_active_tab(tab)
	if is_instance_valid(scene.overlay):
		scene.remove_child(scene.overlay)
		scene.overlay.queue_free()
		scene.overlay = null
	scene.tab_status = null
	# The home group becomes completely non-interactive beneath secondary pages.
	if tab==0:
		scene.discard_patch.visible=not scene.pending_patch.is_empty()
		scene.transfer_hint.visible=scene.downloading
		scene.nav[0].grab_focus()
		return
	scene.overlay = scene.panel(Rect2(40,118,1568,750),"0c1422","283a51")
	scene.animate_page(scene.overlay)
	scene.panel(Rect2(15,10,1538,65),"111b2b","283a51",scene.overlay)
	scene.button("×  Закрыть",Rect2(1400,20,145,45),scene.show_tab.bind(0),false,scene.overlay).name = "CloseTab"
	State.Style.slashes(scene.overlay,Vector2(35,36),22)
	var titles := ["","Новости и обновления","Сервисы","Скриншоты","Настройки","Аккаунты"]
	scene.label(titles[tab],Rect2(92,18,990,56),30,State.WHITE,true,scene.overlay)
	scene.tab_status = scene.label("",Rect2(35,700,1450,35),17,State.MUTED,false,scene.overlay)
	match tab:
		1:
			scene.news_page=0
			scene.news_signature=""
			scene.news_content=null
			render_news()
			scene.button("Открыть все релизы",Rect2(35,640,290,50),func(): scene.open_link(State.U.BASE),false,scene.overlay).name = "OpenReleases"
		2:
			var service_card: Panel = scene.panel(Rect2(35,108,739,491),"111b2b","283a51",scene.overlay)
			State.Style.icon(service_card,"cloud",Rect2(33,38,78,78),State.ACCENT)
			scene.label("Сервис обновлений",Rect2(34,146,666,46),32,State.WHITE,true,service_card)
			var release_state: Label = scene.label("",Rect2(34,212,666,38),22,State.MUTED,true,service_card)
			release_state.name="ReleaseState"
			_refresh_service_state()
			scene.label("Лаунчер проверяет новые версии на GitHub Releases.\nПосле загрузки он сверяет контрольные суммы файлов.",Rect2(34,279,666,76),20,State.MUTED,false,service_card)
			scene.button("Проверить обновления",Rect2(34,393,438,60),func(): show_tab(0); scene.check_remote(true),true,service_card).name = "ServicesCheck"
			var offline_card: Panel = scene.panel(Rect2(794,108,739,491),"111b2b","283a51",scene.overlay)
			State.Style.icon(offline_card,"save",Rect2(33,38,78,78),State.Style.BLUE)
			scene.label("Карьера",Rect2(34,146,666,46),32,State.WHITE,true,offline_card)
			scene.label("Сохранения на этом ПК",Rect2(34,212,666,38),22,State.Style.BLUE,true,offline_card)
			scene.label("Карьера работает без интернета. Матчи FACEIT проходят\nв игре без подключения к реальным серверам.",Rect2(34,279,666,76),20,State.MUTED,false,offline_card)
			scene.button("Открыть настройки сохранений",Rect2(34,393,438,60),scene.show_tab.bind(4),false,offline_card).name="ServicesSaves"
		3:
			var shots: Panel = scene.panel(Rect2(35,108,1498,390),"111b2b","283a51",scene.overlay)
			State.Style.arena(shots,Rect2(0,0,1498,390))
			State.Style.slashes(shots,Vector2(42,64),18)
			scene.label("МЕДИАТЕКА",Rect2(86,54,580,36),17,State.ACCENT,true,shots)
			scene.label(State.U.PRODUCT_NAME,Rect2(42,108,720,54),35,State.WHITE,true,shots)
			scene.label("Сохрани снимок главного экрана лаунчера\nили открой папку с изображениями.",Rect2(42,175,640,72),21,State.MUTED,false,shots)
			var open_shots: Button = scene.button("Открыть папку",Rect2(42,281,254,60),scene.open_screenshots,false,shots)
			open_shots.name="OpenScreenshots"
			scene.set_button_icon(open_shots,State.Glyph.get_icon("folder"))
			var capture: Button = scene.button("Снимок лаунчера",Rect2(314,281,270,60),scene.capture_launcher,false,shots)
			capture.name="CaptureLauncher"
			scene.set_button_icon(capture,State.Glyph.get_icon("screens"))
			var location: Panel = scene.panel(Rect2(35,516,1498,102),"111b2b","283a51",scene.overlay)
			scene.label("ПАПКА СКРИНШОТОВ",Rect2(26,12,1440,32),15,State.Style.BLUE,true,location)
			var shot_path: Label = scene.label(scene.game_data_path().path_join("screenshots"),Rect2(26,44,1440,40),19,State.WHITE,false,location)
			shot_path.tooltip_text=shot_path.text
			shot_path.mouse_filter=Control.MOUSE_FILTER_PASS
			shot_path.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		4:
			scene.panel(Rect2(35,91,1498,229),"111b2b","283a51",scene.overlay)
			scene.label("ОБНОВЛЕНИЯ И УСТАНОВКА",Rect2(53,99,780,23),13,State.ACCENT,true,scene.overlay)
			var update_info: Panel = scene.panel(Rect2(845,109,669,193),"0c1422","283a51",scene.overlay)
			scene.label("ПОЛИТИКА ОБНОВЛЕНИЙ",Rect2(16,10,635,28),14,State.Style.BLUE,true,update_info)
			var auto_game_state: Label = scene.label("",Rect2(16,48,635,29),18,State.WHITE,true,update_info)
			auto_game_state.name="SettingsAutoGameState"
			var auto_launcher_state: Label = scene.label("",Rect2(16,80,635,29),18,State.WHITE,true,update_info)
			auto_launcher_state.name="SettingsAutoLauncherState"
			scene.label("Обновления не запускаются во время игры.",Rect2(16,119,635,26),16,State.MUTED,false,update_info)
			scene.label("Сохранения хранятся отдельно от файлов игры.",Rect2(16,149,635,26),16,State.MUTED,false,update_info)
			var toggle := CheckButton.new()
			toggle.name = "AutoCheck"
			toggle.text = "Автоматически проверять и устанавливать обновления игры"
			toggle.position = Vector2(53,132)
			toggle.add_theme_font_size_override("font_size",18)
			toggle.button_pressed = scene.auto_update
			if State.U.active_account in State.U.STABLE_ACCOUNTS:
				toggle.disabled=true
				toggle.tooltip_text="Для %s автоматически устанавливается последний Stable."%State.U.active_account
			toggle.toggled.connect(func(value):
				scene.auto_update=value
				scene._save_settings()
				scene.tab_status.text="Настройки сохранены" if State.U.read(State.U.account_path("settings.json")).get("auto_check")==value else "Ошибка записи настроек"
				scene.refresh_settings_summary())
			scene.overlay.add_child(toggle)
			scene.self_toggle = CheckButton.new()
			scene.self_toggle.name = "AutoLauncherUpdate"
			scene.self_toggle.text = "Автообновление лаунчера · каждые 5 секунд"
			scene.self_toggle.position = Vector2(53,168)
			scene.self_toggle.add_theme_font_size_override("font_size",18)
			scene.self_toggle.button_pressed = true
			scene.self_toggle.disabled=true
			scene.self_toggle.tooltip_text="Обязательная проверка даже до авторизации"
			scene.overlay.add_child(scene.self_toggle)
			scene.save_secondary("Открыть папку игры",Rect2(53,215,345,40),"OpenGameFolder",State.Glyph.get_icon("folder"),func(): scene.open_folder(State.U.directory(scene.local) if State.U.valid(scene.local) else State.U.root()),scene.overlay)
			var graphics := CheckButton.new()
			graphics.name = "GameCompatibility"
			graphics.text = "Совместимость (OpenGL)"
			graphics.position = Vector2(430,215)
			graphics.size = Vector2(360,40)
			graphics.add_theme_font_size_override("font_size",18)
			graphics.tooltip_text = "По умолчанию игра использует Forward+. Включи OpenGL, если игра не запускается или тормозит. Изменение вступит в силу при следующем запуске."
			graphics.button_pressed = scene._use_opengl()
			graphics.toggled.connect(func(enabled: bool):
				var previous: Variant = scene.settings.get("game_renderer")
				scene.settings["game_renderer"] = "gl_compatibility" if enabled else "default"
				if not scene._save_settings():
					scene.settings["game_renderer"] = previous
					graphics.set_pressed_no_signal(scene._use_opengl())
					scene.tab_status.text = "Не удалось сохранить режим графики"
					return
				scene.tab_status.text = "При следующем запуске игры — "+("OpenGL" if enabled else "Forward+"))
			scene.overlay.add_child(graphics)
			var rollback_button: Button = scene.button("Вернуть предыдущую версию",Rect2(53,265,365,40),func(): show_tab(0); scene.rollback(),false,scene.overlay)
			rollback_button.name = "Rollback"
			rollback_button.tooltip_text="После очистки кэша предыдущая сборка загружается заново. Нужен интернет."
			rollback_button.disabled=State.U.active_account in ["artem666","soul"]
			var resume_button: Button = scene.button("Снять фиксацию версии",Rect2(430,265,360,40),func(): show_tab(0); scene.resume_updates(),false,scene.overlay)
			resume_button.name="ResumeUpdates"
			resume_button.disabled=State.U.active_account in State.U.STABLE_ACCOUNTS
			scene.refresh_settings_summary()
			var save_card: Panel = scene.panel(Rect2(35,330,1498,196),"10212e","265361",scene.overlay)
			save_card.name = "SaveManagementCard"
			scene.label("СОХРАНЕНИЯ И РЕЗЕРВНЫЕ КОПИИ",Rect2(18,10,800,29),20,State.WHITE,true,save_card)
			var local_badge: Panel = scene.panel(Rect2(1230,12,250,26),"113832","33635d",save_card)
			scene.label("●  ДАННЫЕ НА ЭТОМ ПК",Rect2(12,1,226,24),13,State.GREEN,true,local_badge)
			scene.label("Карьеры хранятся отдельно от установки игры.",Rect2(18,42,1440,25),16,State.MUTED,false,save_card)
			scene.save_shortcut(Rect2(18,76,365,48),"OpenSaves",save_card)
			scene.save_secondary("Создать резервную копию",Rect2(397,76,350,48),"BackupCareer",State.Glyph.get_icon("shield"),scene.manual_backup,save_card)
			scene.save_secondary("Резервные копии",Rect2(761,76,300,48),"OpenBackups",State.Glyph.get_icon("box"),func(): scene.open_folder(scene.backup_path()),save_card)
			scene.label("Копии проверяются по SHA-256",Rect2(1080,76,395,48),15,State.MUTED,false,save_card)
			var path_panel: Panel = scene.panel(Rect2(18,139,1462,40),"090e19","283a51",save_card)
			scene.label("ПУТЬ",Rect2(12,5,55,30),12,State.ACCENT,true,path_panel)
			var save_path_label: Label = scene.label(scene.game_data_path().path_join("careers"),Rect2(78,5,1130,30),15,State.WHITE,false,path_panel)
			save_path_label.name="SaveFolderPath"
			save_path_label.mouse_filter=Control.MOUSE_FILTER_PASS
			save_path_label.tooltip_text=save_path_label.text
			save_path_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var copy: Button = scene.save_secondary("Копировать путь",Rect2(1220,4,236,32),"CopySavePath",State.Glyph.get_icon("copy"),scene.copy_save_path,path_panel)
			copy.tooltip_text="Скопировать полный путь к папке сохранений"
			scene.refresh_save_controls()
			var location: Label = scene.label("Игра: "+ProjectSettings.globalize_path(State.U.root()),Rect2(35,534,790,35),16,State.WHITE,false,scene.overlay)
			location.tooltip_text=ProjectSettings.globalize_path(State.U.root())
			location.mouse_filter=Control.MOUSE_FILTER_PASS
			location.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			scene.label("Фиксация: " + (scene.pinned_commit.left(12) if not scene.pinned_commit.is_empty() else "отключена"),Rect2(35,572,790,35),18,State.ACCENT,false,scene.overlay)
			var storage_label: Label = scene.label("Проверка диска…",Rect2(35,610,790,35),16,State.WHITE,false,scene.overlay)
			storage_label.name="StorageInfo"
			scene.show_storage.call_deferred(storage_label)
			scene.label("Перед сменой версии лаунчер создаёт копии и сохраняет оригиналы.",Rect2(35,650,790,35),14,State.MUTED,false,scene.overlay)
		5:
			var accounts_page := State.AccountsPage.new()
			accounts_page.release_info=scene.account_release_info
			accounts_page.position=Vector2(35,100)
			scene.overlay.add_child(accounts_page)

func _refresh_service_state() -> void:
	if scene.selected_tab!=2 or not is_instance_valid(scene.overlay): return
	var release_state := scene.overlay.find_child("ReleaseState",true,false) as Label
	if not is_instance_valid(release_state): return
	release_state.text="Сервис доступен" if scene.online else "Нет подтверждения связи"
	release_state.add_theme_color_override("font_color",State.GREEN if scene.online else State.MUTED)

func news_source() -> Dictionary:
	if scene.remote_display_ok: return State.News.snapshot(scene.remote)
	if not scene.news_cache.is_empty(): return scene.news_cache
	return State.News.snapshot(scene.local) if scene.local_display_ok else {}

func render_news() -> void:
	if scene.selected_tab!=1 or not is_instance_valid(scene.overlay): return
	var data := news_source()
	scene.news_page=clampi(scene.news_page,0,State.News.page_count(data.get("news",[]))-1)
	var signature := JSON.stringify([data,scene.news_page,scene.online])
	if signature==scene.news_signature and is_instance_valid(scene.news_content): return
	scene.news_signature=signature
	if is_instance_valid(scene.news_content):
		scene.overlay.remove_child(scene.news_content)
		scene.news_content.queue_free()
	scene.news_content=Control.new()
	scene.news_content.name="NewsContent"
	scene.news_content.size=scene.overlay.size
	scene.news_content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	scene.overlay.add_child(scene.news_content)
	State.News.render(scene,scene.news_content,data,scene.news_page,not scene.online)

func change_news_page(delta: int) -> void:
	scene.news_page+=delta
	scene.render_news.call_deferred()
	# The new card list fades without moving navigation or changing hitboxes.
	scene.animate_news_cards.call_deferred()

func animate_news_cards() -> void:
	if is_instance_valid(scene.news_content) and scene.selected_tab==1:
		var cards := scene.news_content.find_child("NewsCards",true,false) as Control
		if is_instance_valid(cards): scene.animate_page(cards)
