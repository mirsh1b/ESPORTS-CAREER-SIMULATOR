extends Control
signal authenticated(account: String)
signal manual_update_requested
const Auth = preload("res://account_auth.gd")
const Remember = preload("res://remembered_account.gd")
const U = preload("res://updater.gd")
const BuildInfo = preload("res://build_info.gd")
const ReleaseInfo = preload("res://account_release_info.gd")
const Build = preload("res://build_version.gd")
const INK := Color("f6f7fa")
const MUTED := Color("9da6b6")
const ORANGE := Color("ff6527")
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
		var box := skin("151b25" if state=="focus" else "10151e","ff6527" if state=="focus" else "394353",9)
		box.content_margin_left=16
		box.content_margin_right=16
		e.add_theme_stylebox_override(state,box)
	parent.add_child(e)
	return e

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color=Color("090c12")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var left := card(self,Rect2(44,44,890,840),"101722","263344",22)
	card(left,Rect2(36,38,10,46),"ff6527","ff6527",4)
	text(left,"FTL  /  PRIVATE ACCESS",Rect2(60,40,710,42),23,ORANGE)
	text(left,"FROM FACEIT",Rect2(54,130,770,90),66)
	text(left,"TO LEGEND",Rect2(54,212,770,90),66)
	text(left,"ТВОЯ КАРЬЕРА. ТВОЙ ТЕМП.",Rect2(59,323,770,40),25,MUTED)
	card(left,Rect2(58,385,774,2),"354152","354152",0)
	text(left,"ДОСТУПНЫЕ АККАУНТЫ",Rect2(58,405,540,36),23)
	refresh_versions=Button.new()
	refresh_versions.text="↻  Версии"
	refresh_versions.position=Vector2(669,402)
	refresh_versions.size=Vector2(163,42)
	refresh_versions.add_theme_font_size_override("font_size",17)
	refresh_versions.add_theme_stylebox_override("normal",skin("182130","354152",8))
	refresh_versions.add_theme_stylebox_override("hover",skin("263344","65778d",8))
	refresh_versions.pressed.connect(_refresh_versions)
	refresh_versions.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	left.add_child(refresh_versions)
	_account_row(left,"demon2","MAIN  /  Автообновления",Rect2(58,456,774,88),ORANGE)
	_account_row(left,"artem666","STABLE  /  По разрешению",Rect2(58,552,774,88),Color("87b6f9"))
	_account_row(left,"soul","STABLE  /  Автообновления",Rect2(58,648,774,88),Color("74dbbd"))
	text(left,"Выберите аккаунт, затем введите пароль.",Rect2(58,749,774,32),18,MUTED)
	text(left,"Игровые файлы загружаются только после входа.",Rect2(58,782,774,30),16,MUTED)
	var right := card(self,Rect2(960,44,644,840),"121822","303b4b",22)
	text(right,"ВХОД В ЛАУНЧЕР",Rect2(46,57,552,44),30)
	text(right,"Авторизуйтесь, чтобы открыть свой канал.",Rect2(46,110,552,38),20,MUTED)
	text(right,"ЛОГИН",Rect2(46,211,552,32),17,MUTED)
	login=field(right,Rect2(46,250,552,64),"Имя аккаунта")
	text(right,"ПАРОЛЬ",Rect2(46,339,552,32),17,MUTED)
	password=field(right,Rect2(46,378,552,64),"Введите пароль",true)
	var reveal := CheckButton.new()
	reveal.text="Показать пароль"
	reveal.position=Vector2(46,458)
	reveal.size=Vector2(290,38)
	reveal.toggled.connect(func(on: bool): password.secret=not on)
	right.add_child(reveal)
	remember_login=CheckButton.new()
	remember_login.name="RememberAccount"
	remember_login.text="Запомнить вход"
	remember_login.position=Vector2(322,458)
	remember_login.size=Vector2(276,38)
	remember_login.add_theme_font_size_override("font_size",17)
	remember_login.button_pressed=Remember.supported()
	remember_login.disabled=not Remember.supported()
	remember_login.tooltip_text="Автоматический вход после перезапуска. Данные защищены Windows DPAPI."
	if not Remember.supported(): remember_login.tooltip_text="Автовход доступен в Windows. Логин сохраняется отдельно."
	right.add_child(remember_login)
	submit=Button.new()
	submit.text="ВОЙТИ  →"
	submit.position=Vector2(46,527)
	submit.size=Vector2(552,72)
	submit.add_theme_font_size_override("font_size",26)
	submit.add_theme_stylebox_override("normal",skin("e95018","ff895c",10))
	submit.add_theme_stylebox_override("hover",skin("ff6527","ffae8b",10))
	submit.add_theme_stylebox_override("pressed",skin("a53810","ff6527",10))
	submit.add_theme_stylebox_override("disabled",skin("343b47","454e60",10))
	submit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	submit.pressed.connect(_submit)
	right.add_child(submit)
	message=text(right,"Обновление игры начнётся только после входа.",Rect2(46,610,552,62),18,MUTED)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card(right,Rect2(46,678,552,1),"303b4b","303b4b",0)
	var product:=str(ProjectSettings.get_setting("application/config/version","1.0")).trim_suffix(".0")
	var edition:=str(ProjectSettings.get_setting("launcher/product_edition","Final Beta"))
	var version_label:=text(right,"ЛАУНЧЕР v"+product+" - "+edition,Rect2(46,688,552,34),22,INK)
	version_label.name="LoginLauncherVersion"
	var build_text: String="№%d"%Build.NUMBER if Build.NUMBER>0 else "DEV"
	text(right,"Сборка "+build_text+"  ·  Автопроверка каждые 5 сек.",Rect2(46,723,552,25),16,MUTED)
	launcher_status=text(right,"Ожидание проверки лаунчера…",Rect2(46,750,552,27),15,MUTED)
	launcher_status.name="LoginLauncherUpdateStatus"
	manual_update=Button.new()
	manual_update.name="ManualLauncherUpdate"
	manual_update.text="↻  Обновить лаунчер вручную"
	manual_update.position=Vector2(46,783)
	manual_update.size=Vector2(552,42)
	manual_update.add_theme_font_size_override("font_size",18)
	manual_update.add_theme_stylebox_override("normal",skin("182130","46566a",8))
	manual_update.add_theme_stylebox_override("hover",skin("253448","ff895c",8))
	manual_update.add_theme_stylebox_override("pressed",skin("32271e","ff6527",8))
	manual_update.add_theme_stylebox_override("disabled",skin("171c24","303b4b",8))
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
			remember_login.button_pressed=Remember.supported() and not str(saved_session.get("protected","")).is_empty()
	_focus_login.call_deferred()
	_sync_selection()
	if not is_instance_valid(release_info):
		release_info=ReleaseInfo.new()
		add_child(release_info)
	release_info.approved_changed.connect(_live_approved)
	release_info.main_changed.connect(_live_main)
	if U.valid(release_info.snapshot()): _live_approved(release_info.snapshot())
	if U.valid(release_info.main_snapshot()): _live_main(release_info.main_snapshot())
	if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		release_info.start_live()
		_refresh_versions.call_deferred()
	else:
		for account in account_versions:
			_set_version(account,{},"Не проверена")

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
	b.add_theme_stylebox_override("normal",skin("141e2b","36475b",12))
	b.add_theme_stylebox_override("hover",skin("202e40",tint.to_html(false),12))
	b.add_theme_stylebox_override("pressed",skin("273345",tint.to_html(false),12))
	var focus := skin("202e40",tint.to_html(false),12)
	focus.bg_color=Color.TRANSPARENT
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	parent.add_child(b)
	account_buttons[account]=b
	var mark := card(b,Rect2(18,12,6,64),tint.to_html(false),tint.to_html(false),3)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text(b,account,Rect2(39,7,205,36),25)
	text(b,channel,Rect2(39,43,345,31),17,tint)
	var line := card(b,Rect2(385,11,1,66),"354152","354152",0)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text(b,"ДОСТУПНАЯ ВЕРСИЯ",Rect2(405,4,345,21),13,MUTED)
	account_versions[account]=text(b,"Проверка…",Rect2(405,23,345,34),22,tint)
	account_details[account]=text(b,"—",Rect2(405,56,345,25),15,MUTED)
	var selection := text(b,"ВЫБРАТЬ  →",Rect2(252,12,125,25),13,MUTED)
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
	for account in account_buttons:
		var b: Button=account_buttons[account]
		var selected: bool=login.text.strip_edges().to_lower()==account
		var tint := ORANGE if account=="demon2" else (Color("74dbbd") if account=="soul" else Color("87b6f9"))
		var normal := skin("29251f" if selected and account=="demon2" else ("1c2b40" if selected else "141e2b"),tint.to_html(false) if selected else "36475b",12)
		if selected: normal.set_border_width_all(2)
		b.add_theme_stylebox_override("normal",normal)
		var choice: Label=account_selected[account]
		choice.text="✓  ВЫБРАН" if selected else "ВЫБРАТЬ  →"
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
	_set_version("soul",ReleaseInfo.soul_release(manifest))

func _live_approved(manifest: Dictionary) -> void:
	if is_inside_tree(): _set_version("artem666",manifest)

# Shared read-only lookup used by the signed-in Accounts tab as well.
func _refresh_versions() -> void:
	if loading_versions or not is_inside_tree(): return
	loading_versions=true
	refresh_versions.disabled=true
	# Signals update each account independently as soon as it resolves.
	await release_info.refresh_both()
	if not is_inside_tree(): return
	_live_main(release_info.main_snapshot())
	_set_version("artem666",release_info.snapshot())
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
