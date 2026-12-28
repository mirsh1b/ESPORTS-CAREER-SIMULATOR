extends Control
signal authenticated(account: String)
signal manual_update_requested
signal constructed
var staged:=false
const Auth = preload("res://account_auth.gd")
const Remember = preload("res://remembered_account.gd")
const U = preload("res://updater.gd")
const BuildInfo = preload("res://build_info.gd")
const ReleaseInfo = preload("res://account_release_info.gd")
const Build = preload("res://build_version.gd")
const Style = preload("res://ui/launcher_style.gd")
const INK := Style.WHITE
const MUTED := Style.MUTED
const ACCENT := Style.ACCENT
var login: LineEdit
var password: LineEdit
var submit: Button
var message: Label
var worker: Thread
var failures := 0
var retry_at := 0
var account_buttons: Dictionary = {}
var account_versions: Dictionary = {}
var account_details: Dictionary = {}
var account_selected: Dictionary = {}
var refresh_versions: Button
var loading_versions := false
var release_info: ReleaseInfo
var launcher_status: Label
var manual_update: Button
var update_locked := false
var remember_login: CheckButton
var remember_failed := false
var saved_session: Dictionary={}
var restore_attempted := false

func skin(bg: String, border: String, radius: int=12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=Color(bg)
	s.border_color=Color(border)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func card(parent: Control, rect: Rect2, bg: String, border: String, radius: int=12) -> Panel:
	var p := Panel.new()
	p.position=rect.position
	p.size=rect.size
	p.add_theme_stylebox_override("panel",skin(bg,border,radius))
	parent.add_child(p)
	return p

func text(parent: Control, value: String, rect: Rect2, px: int, color: Color=INK) -> Label:
	var l := Label.new()
	l.text=value
	l.position=rect.position
	l.size=rect.size
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if px>=21: l.add_theme_font_override("font",Style.BOLD)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.clip_text=true
	parent.add_child(l)
	return l

func field(parent: Control, rect: Rect2, hint: String, secret: bool=false) -> LineEdit:
	var e := LineEdit.new()
	e.position=rect.position
	e.size=rect.size
	e.placeholder_text=hint
	e.secret=secret
	e.max_length=128 if secret else 32
	e.add_theme_font_size_override("font_size",22)
	for state in ["normal","read_only","focus"]:
		var box := skin("102437" if state=="focus" else "090e19","56f5c5" if state=="focus" else "354c66",8)
		box.content_margin_left=16
		box.content_margin_right=16
		e.add_theme_stylebox_override(state,box)
	parent.add_child(e)
	return e

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color=Style.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var left := card(self,Rect2(44,40,890,848),"111b2b","283a51",14)
	var banner := Control.new()
	banner.position=Vector2(1,1)
	banner.size=Vector2(888,345)
	banner.clip_contents=true
	banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	left.add_child(banner)
	Style.arena(banner,Rect2(-244,0,1328,345))
	Style.slashes(banner,Vector2(46,45),18)
	text(banner,"ЛАУНЧЕР",Rect2(90,36,310,36),17,ACCENT)
	text(banner,"ESPORTS CAREER",Rect2(42,82,475,88),69).add_theme_font_override("font",Style.DISPLAY)
	text(banner,"SIMULATOR",Rect2(42,140,450,86),69,ACCENT).add_theme_font_override("font",Style.DISPLAY)
	text(banner,"От первого матча до мировой сцены",Rect2(46,240,480,34),18)
	# Always yield once: the parent subscribes to constructed after add_child.
	if staged: await get_tree().process_frame
	var started:=Time.get_ticks_usec()
	text(left,"Выбери аккаунт",Rect2(46,373,540,42),27)
	refresh_versions=Button.new()
	refresh_versions.text="Обновить версии"
	refresh_versions.position=Vector2(630,373)
	refresh_versions.size=Vector2(214,44)
	refresh_versions.add_theme_font_size_override("font_size",17)
	refresh_versions.add_theme_stylebox_override("normal",skin("19273b","354c66",8))
	refresh_versions.add_theme_stylebox_override("hover",skin("253d58","74a8ff",8))
	refresh_versions.pressed.connect(_refresh_versions)
	refresh_versions.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	left.add_child(refresh_versions)
	if staged and Time.get_ticks_usec()-started>=Style.BUILD_BUDGET_USEC:
		await get_tree().process_frame
		started=Time.get_ticks_usec()
	_account_row(left,"demon2","Основной канал",Rect2(46,441,798,100),ACCENT)
	_account_row(left,"artem666","Стабильная версия",Rect2(46,555,798,100),Style.BLUE)
	if staged and Time.get_ticks_usec()-started>=Style.BUILD_BUDGET_USEC:
		await get_tree().process_frame
		started=Time.get_ticks_usec()
	_account_row(left,"soul","Стабильная версия",Rect2(46,669,798,100),Style.VIOLET)
	text(left,"Лаунчер проверяет обновления автоматически каждые 5 секунд.",Rect2(46,783,798,42),17,MUTED)
	if staged and Time.get_ticks_usec()-started>=Style.BUILD_BUDGET_USEC:
		await get_tree().process_frame
		started=Time.get_ticks_usec()
	var right := card(self,Rect2(960,40,644,848),"111b2b","283a51",14)
	var crest := TextureRect.new()
	crest.texture=Style.CREST
	crest.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	crest.position=Vector2(46,49)
	crest.size=Vector2(72,72)
	crest.mouse_filter=Control.MOUSE_FILTER_IGNORE
	right.add_child(crest)
	text(right,"Вход в игру",Rect2(137,44,460,49),35)
	text(right,"Выбери аккаунт или введи логин",Rect2(137,96,460,30),18,MUTED)
	text(right,"Логин",Rect2(46,171,552,32),19)
	login=field(right,Rect2(46,213,552,64),"Имя аккаунта")
	text(right,"Пароль",Rect2(46,304,552,32),19)
	password=field(right,Rect2(46,346,552,64),"Введи пароль",true)
	var reveal := CheckButton.new()
	reveal.text="Показать пароль"
	reveal.position=Vector2(46,431)
	reveal.size=Vector2(290,38)
	reveal.toggled.connect(func(on: bool): password.secret=not on)
	right.add_child(reveal)
	remember_login=CheckButton.new()
	remember_login.name="RememberAccount"
	remember_login.text="Запомнить вход"
	remember_login.position=Vector2(329,431)
	remember_login.size=Vector2(269,38)
	remember_login.add_theme_font_size_override("font_size",17)
	var supported:=Remember.supported()
	remember_login.button_pressed=supported
	remember_login.disabled=not supported
	remember_login.tooltip_text="Автоматический вход после перезапуска. Данные защищены Windows DPAPI."
	if not supported: remember_login.tooltip_text="Автовход доступен в Windows. Логин сохраняется отдельно."
	right.add_child(remember_login)
	if staged and Time.get_ticks_usec()-started>=Style.BUILD_BUDGET_USEC:
		await get_tree().process_frame
	submit=Button.new()
	submit.text="Войти  →"
	submit.position=Vector2(46,496)
	submit.size=Vector2(552,72)
	submit.add_theme_font_size_override("font_size",24)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		submit.add_theme_color_override(key,Style.INK)
	submit.add_theme_stylebox_override("normal",skin("56f5c5","85ffe1",10))
	submit.add_theme_stylebox_override("hover",skin("8cffe1","b2ffec",10))
	submit.add_theme_stylebox_override("pressed",skin("3fc49e","8cffe1",10))
	submit.add_theme_stylebox_override("disabled",skin("19273b","354c66",10))
	submit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	submit.pressed.connect(_submit)
	right.add_child(submit)
	message=text(right,"Обновление игры начнётся только после входа.",Rect2(46,578,552,62),18,MUTED)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card(right,Rect2(46,656,552,1),"283a51","283a51",0)
	var product:=str(ProjectSettings.get_setting("application/config/version","1.0")).trim_suffix(".0")
	var edition:=str(ProjectSettings.get_setting("launcher/product_edition","Final Beta"))
	var version_label:=text(right,"ЛАУНЧЕР v"+product+" - "+edition,Rect2(46,680,552,34),22,INK)
	version_label.name="LoginLauncherVersion"
	var build_text: String="№%d"%Build.NUMBER if Build.NUMBER>0 else "DEV"
	text(right,"Сборка "+build_text+"",Rect2(46,716,552,25),16,MUTED)
	launcher_status=text(right,"Ожидание проверки лаунчера…",Rect2(46,743,552,27),15,MUTED)
	launcher_status.name="LoginLauncherUpdateStatus"
	manual_update=Button.new()
	manual_update.name="ManualLauncherUpdate"
	manual_update.text="Обновить лаунчер вручную"
	manual_update.position=Vector2(46,783)
	manual_update.size=Vector2(552,42)
	manual_update.add_theme_font_size_override("font_size",18)
	manual_update.add_theme_stylebox_override("normal",skin("19273b","354c66",8))
	manual_update.add_theme_stylebox_override("hover",skin("253d58","85ffe1",8))
	manual_update.add_theme_stylebox_override("pressed",skin("113832","8cffe1",8))
	manual_update.add_theme_stylebox_override("disabled",skin("0e1625","283a51",8))
	manual_update.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	manual_update.disabled=true
	manual_update.pressed.connect(func(): manual_update_requested.emit())
	right.add_child(manual_update)
	login.text_changed.connect(func(_value: String): _sync_selection())
	login.text_submitted.connect(func(_value: String): password.grab_focus())
	password.text_submitted.connect(func(_value: String): _submit())
	if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		saved_session=Remember.read_state()
		var saved_account:=str(saved_session.get("account",""))
		if saved_account in Auth.ACCOUNTS:
			login.text=saved_account
			remember_login.button_pressed=supported and not str(saved_session.get("protected","")).is_empty()
	_focus_login.call_deferred()
	_sync_selection()
	if not is_instance_valid(release_info):
		release_info=ReleaseInfo.new()
		add_child(release_info)
	release_info.main_changed.connect(_live_main)
	var initial:=release_info.display_snapshot()
	if not initial.is_empty(): _live_main(initial)
	if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		release_info.start_live()
		_refresh_versions.call_deferred()
	else:
		for account in account_versions:
			_set_version(account,{},"Не проверена")
	constructed.emit()

func set_launcher_status(value: String, tint: Color=MUTED) -> void:
	if is_instance_valid(launcher_status):
		launcher_status.text=value
		launcher_status.tooltip_text=value
		launcher_status.mouse_filter=Control.MOUSE_FILTER_PASS
		launcher_status.add_theme_color_override("font_color",tint)

func set_manual_update_enabled(enabled: bool) -> void:
	if is_instance_valid(manual_update): manual_update.disabled=not enabled or update_locked

func selected_login() -> String:
	return login.text.strip_edges().to_lower()

func restore_login(account: String) -> void:
	if account in Auth.ACCOUNTS:
		login.text=account
		_sync_selection()
		password.grab_focus.call_deferred()

func lock_for_launcher_update() -> bool:
	if update_locked or worker!=null or not login.editable or submit.disabled: return false
	update_locked=true
	remember_login.disabled=true
	set_manual_update_enabled(false)
	submit.disabled=true
	login.editable=false
	password.editable=false
	password.clear()
	for account in account_buttons:
		var button: Button=account_buttons[account]
		button.disabled=true
	message.text="Обновляется только лаунчер. Игра и сохранения не затрагиваются."
	return true

func unlock_launcher_update() -> void:
	update_locked=false
	remember_login.disabled=not Remember.supported()
	submit.disabled=false
	login.editable=true
	password.editable=true
	for account in account_buttons:
		var button: Button=account_buttons[account]
		button.disabled=false
	message.text="Обновление игры начнётся только после входа."

func _account_row(parent: Control, account: String, channel: String, rect: Rect2, tint: Color) -> void:
	var b := Button.new()
	b.position=rect.position
	b.size=rect.size
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",skin("0d1626","2c415b",12))
	b.add_theme_stylebox_override("hover",skin("1c3048",tint.to_html(false),12))
	b.add_theme_stylebox_override("pressed",skin("243d55",tint.to_html(false),12))
	var focus := skin("1c3048",tint.to_html(false),12)
	focus.bg_color=Color.TRANSPARENT
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	parent.add_child(b)
	account_buttons[account]=b
	var mark := card(b,Rect2(0,22,4,56),tint.to_html(false),tint.to_html(false),3)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text(b,account,Rect2(26,17,210,36),25)
	text(b,channel,Rect2(26,52,345,31),17,tint)
	var line := card(b,Rect2(366,18,1,64),"354c66","354c66",0)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text(b,"ДОСТУПНАЯ ВЕРСИЯ",Rect2(392,10,380,21),13,MUTED)
	account_versions[account]=text(b,"Проверка…",Rect2(392,31,380,34),22,tint)
	account_details[account]=text(b,"—",Rect2(392,65,380,25),15,MUTED)
	var selection := text(b,"ВЫБРАТЬ  →",Rect2(246,21,116,25),13,MUTED)
	account_selected[account]=selection
	b.pressed.connect(_choose_account.bind(account))

func _choose_account(account: String) -> void:
	if worker!=null or not login.editable: return
	if login.text!=account: password.clear()
	login.text=account
	_sync_selection()
	password.grab_focus()

func _sync_selection() -> void:
	if not is_instance_valid(login): return
	var current:=login.text.strip_edges().to_lower()
	for account in account_buttons:
		var b: Button=account_buttons[account]
		var selected: bool=current==account
		# Typing a partial login rarely changes the highlighted account.
		if selected==bool(b.get_meta("account_highlight",false)): continue
		b.set_meta("account_highlight",selected)
		var tint := ACCENT if account=="demon2" else (Style.VIOLET if account=="soul" else Style.BLUE)
		var normal := skin("10332e" if selected and account=="demon2" else ("192a45" if selected else "0d1626"),tint.to_html(false) if selected else "2c415b",12)
		if selected: normal.set_border_width_all(2)
		b.add_theme_stylebox_override("normal",normal)
		var choice: Label=account_selected[account]
		choice.text="ВЫБРАН" if selected else "ВЫБРАТЬ  →"
		choice.add_theme_color_override("font_color",tint if selected else MUTED)

func _set_version(account: String, manifest: Dictionary, unavailable: String="Недоступна") -> void:
	var version_label: Label=account_versions[account]
	var detail_label: Label=account_details[account]
	if manifest.is_empty():
		version_label.text=unavailable
		detail_label.text="Повторите проверку версий" if unavailable=="Недоступна" else "—"
		version_label.tooltip_text=""
		detail_label.tooltip_text=""
		return
	var info := BuildInfo.metadata(manifest)
	var stable := int(info["stable_number"])
	var commit := str(manifest["commit"])
	version_label.text="Stable №%d"%stable if stable>0 else "SHA "+commit.left(7)
	detail_label.text="Релиз игры  ·  "+commit.left(7)
	version_label.tooltip_text=BuildInfo.tooltip(manifest)
	detail_label.tooltip_text=version_label.tooltip_text

func _live_main(manifest: Dictionary) -> void:
	if not is_inside_tree(): return
	_set_version("demon2",manifest)
	var stable := ReleaseInfo.stable_release(manifest)
	_set_version("artem666",stable)
	_set_version("soul",stable)

# Shared read-only lookup used by the signed-in Accounts tab as well.
func _refresh_versions() -> void:
	if loading_versions or not is_inside_tree(): return
	loading_versions=true
	refresh_versions.disabled=true
	var latest:=await release_info.refresh_display(true)
	if not is_inside_tree(): return
	_live_main(latest)
	loading_versions=false
	refresh_versions.disabled=false

# Preview and fixture login can be removed before the deferred focus runs.
func _focus_login() -> void:
	if is_inside_tree() and is_instance_valid(login) and login.is_inside_tree() and login.is_visible_in_tree():
		if login.text.is_empty(): login.grab_focus()
		else: password.grab_focus()

# Deferred by the parent only after its authentication signal is awaited.
func restore_session() -> void:
	if restore_attempted or update_locked or worker!=null or not is_inside_tree(): return
	restore_attempted=true
	if not Remember.supported() or str(saved_session.get("protected","")).is_empty(): return
	if not remember_login.button_pressed: return
	submit.disabled=true
	login.editable=false
	password.editable=false
	remember_login.disabled=true
	message.text="Восстанавливаем сохранённый вход…"
	worker=Thread.new()
	if worker.start(Callable(Remember,"restore"))!=OK:
		worker=null
		_restore_failed()
		return
	while worker.is_alive(): await get_tree().process_frame
	var account: String=worker.wait_to_finish()
	worker=null
	if account in Auth.ACCOUNTS:
		authenticated.emit(account)
		return
	_restore_failed()

func _restore_failed() -> void:
	saved_session={}
	submit.disabled=false
	login.editable=true
	password.editable=true
	remember_login.disabled=not Remember.supported()
	message.text="Сохранённый вход недоступен. Введите пароль."
	password.grab_focus()

func _submit() -> void:
	if update_locked or worker!=null or Time.get_ticks_msec()<retry_at: return
	var account := login.text.strip_edges().to_lower()
	var secret := password.text
	password.clear()
	if account.is_empty() or secret.is_empty():
		message.text="Введите логин и пароль."
		return
	submit.disabled=true
	login.editable=false
	password.editable=false
	message.text="Проверка данных аккаунта…"
	var keep:=remember_login.button_pressed and Remember.supported()
	remember_login.disabled=true
	worker=Thread.new()
	if worker.start(Callable(Remember,"authenticate").bind(account,secret,keep))!=OK:
		worker=null
		_finish(false,account)
		return
	while worker.is_alive(): await get_tree().process_frame
	var result: Dictionary=worker.wait_to_finish()
	worker=null
	remember_failed=bool(result.get("accepted",false)) and not bool(result.get("saved",false))
	_finish(bool(result.get("accepted",false)),account)

func _finish(accepted: bool, account: String) -> void:
	if accepted:
		authenticated.emit(account)
		return
	failures+=1
	var seconds := mini(30,2*failures)
	retry_at=Time.get_ticks_msec()+seconds*1000
	message.text="Неверные данные. Повторите через %d сек."%seconds
	await get_tree().create_timer(seconds).timeout
	message.text="Введите логин и пароль."
	submit.disabled=false
	login.editable=true
	password.editable=true
	remember_login.disabled=not Remember.supported()
	password.grab_focus()

func _exit_tree() -> void:
	if worker!=null and worker.is_started(): worker.wait_to_finish()
