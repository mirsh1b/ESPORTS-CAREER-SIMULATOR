extends Control
const ReleaseInfo = preload("res://account_release_info.gd")
const BuildInfo = preload("res://build_info.gd")
const Style = preload("res://ui/launcher_style.gd")
const U = preload("res://updater.gd")
const INK := Style.WHITE
const MUTED := Style.MUTED
var versions: Dictionary={}
var tints: Dictionary={}
var release_info: ReleaseInfo
var refresh_button: Button
var status_label: Label
var refreshing := false
var timer: Timer

func _skin(bg: String, border: String, radius: int=10) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(bg)
	s.border_color=Color(border)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func _panel(parent: Control, rect: Rect2, bg: String, border: String, radius: int=10) -> Panel:
	var p:=Panel.new()
	p.position=rect.position
	p.size=rect.size
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel",_skin(bg,border,radius))
	parent.add_child(p)
	return p

func _label(parent: Control, value: String, rect: Rect2, font_size: int, color: Color=INK, bold: bool=false) -> Label:
	var l:=Label.new()
	l.text=value
	l.position=rect.position
	l.size=rect.size
	l.clip_text=true
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	if bold:
		l.add_theme_font_override("font",Style.BOLD)
	parent.add_child(l)
	return l

func _ready() -> void:
	name="AccountsOverview"
	size=Vector2(1498,590)
	_label(self,"ЛОГИН",Rect2(25,70,650,32),15,MUTED,true)
	_label(self,"ДОСТУПНАЯ ВЕРСИЯ ИГРЫ",Rect2(785,70,650,32),15,MUTED,true)
	_label(self,"Доступные версии по аккаунтам",Rect2(0,0,1000,42),22,INK)
	refresh_button=Button.new()
	refresh_button.name="RefreshAccountVersions"
	refresh_button.text="Обновить версии"
	refresh_button.position=Vector2(1240,0)
	refresh_button.size=Vector2(258,44)
	refresh_button.add_theme_font_size_override("font_size",18)
	refresh_button.add_theme_stylebox_override("normal",_skin("19273b","354c66",8))
	refresh_button.add_theme_stylebox_override("hover",_skin("113832","56f5c5",8))
	refresh_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	refresh_button.pressed.connect(refresh_versions)
	add_child(refresh_button)
	_row("demon2",115,Style.ACCENT,"10332e","215950")
	_row("artem666",249,Style.BLUE,"182333","3c5371")
	_row("soul",383,Style.VIOLET,"24243f","474278")
	status_label=_label(self,"Автопроверка каждые 5 сек.",Rect2(24,510,1450,42),17,MUTED)
	if not is_instance_valid(release_info):
		release_info=ReleaseInfo.new()
		add_child(release_info)
	release_info.main_changed.connect(_live_main)
	var initial:=release_info.display_snapshot()
	if not initial.is_empty(): _live_main(initial)
	timer=Timer.new()
	timer.wait_time=ReleaseInfo.LIVE_SECONDS
	timer.timeout.connect(_refresh_snapshot)
	add_child(timer)
	# Existing editor fixture/preview paths remain network-free.
	if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in OS.get_cmdline_user_args():
		release_info.start_live()
		timer.start()
		refresh_versions.call_deferred(false)
	else:
		status_label.text="Версии не проверены"
		for account in versions: set_version(account,{},"Не проверена")

func _row(account: String, y: float, tint: Color, fill: String, border: String) -> void:
	var row:=_panel(self,Rect2(0,y,1498,122),"111b2b",border,12)
	_panel(row,Rect2(0,14,5,94),tint.to_html(false),tint.to_html(false),3)
	var avatar:=_panel(row,Rect2(28,20,82,82),fill,border,16)
	var initial:=_label(avatar,account.left(1).to_upper(),Rect2(0,0,82,82),37,tint,true)
	initial.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_label(row,account,Rect2(139,0,350,122),32,INK,true)
	if account==U.active_account:
		var active:=_panel(row,Rect2(490,39,232,44),fill,border,8)
		_label(active,"Текущий аккаунт",Rect2(0,0,232,44),17,tint,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_panel(row,Rect2(750,20,1,82),"283a51","283a51",0)
	var version_box:=_panel(row,Rect2(780,20,686,82),fill,border,10)
	var value:=_label(version_box,"Проверка…",Rect2(22,0,642,82),30,tint,true)
	value.name="AvailableVersion_"+account
	versions[account]=value
	tints[account]=tint

func set_version(account: String, manifest: Dictionary, unavailable: String="Недоступна") -> void:
	var value: Label=versions[account]
	if manifest.is_empty():
		value.text=unavailable
		value.tooltip_text=""
		value.mouse_filter=Control.MOUSE_FILTER_IGNORE
		value.add_theme_color_override("font_color",MUTED)
		return
	var stable:=int(BuildInfo.metadata(manifest)["stable_number"])
	value.text="Stable №%d"%stable if stable>0 else "SHA "+str(manifest.get("commit","")).left(7)
	value.tooltip_text=BuildInfo.tooltip(manifest)
	value.mouse_filter=Control.MOUSE_FILTER_PASS
	value.add_theme_color_override("font_color",tints[account])

func _live_main(manifest: Dictionary) -> void:
	if not is_inside_tree(): return
	set_version("demon2",manifest)
	var stable := ReleaseInfo.stable_release(manifest)
	set_version("artem666",stable)
	set_version("soul",stable)

func _refresh_snapshot() -> void:
	if refreshing or not is_inside_tree(): return
	var latest:=release_info.display_snapshot()
	_live_main(latest)
	status_label.text=("Версии проверены" if not ReleaseInfo.stable_release(latest).is_empty() else "Не все версии доступны")+"  ·  Автопроверка каждые 5 сек."

func refresh_versions(force: bool=true) -> void:
	if refreshing or not is_inside_tree(): return
	refreshing=true
	refresh_button.disabled=true
	status_label.text="Проверяем доступные версии…"
	# Use one shared request for all visible rows.
	var latest:=await release_info.refresh_display(force)
	if not is_inside_tree(): return
	_live_main(latest)
	var stamp:=Time.get_time_string_from_system()
	status_label.text=("Проверено в "+stamp if not ReleaseInfo.stable_release(latest).is_empty() else "Не все версии доступны · "+stamp)+"  ·  Автопроверка каждые 5 сек."
	refresh_button.disabled=false
	refreshing=false

func _exit_tree() -> void:
	if is_instance_valid(timer): timer.stop()
