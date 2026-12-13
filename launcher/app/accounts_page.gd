extends Control
const ReleaseInfo = preload("res://account_release_info.gd")
const BuildInfo = preload("res://build_info.gd")
const INK := Color("f6f6f7")
const MUTED := Color("a5a6ad")
const ORANGE := Color("ff8b4c")
const BLUE := Color("87b6f9")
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
		var font:=SystemFont.new()
		font.font_names=PackedStringArray(["Segoe UI","DejaVu Sans"])
		font.font_weight=700
		l.add_theme_font_override("font",font)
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
	refresh_button.text="↻  Обновить"
	refresh_button.position=Vector2(1240,0)
	refresh_button.size=Vector2(258,44)
	refresh_button.add_theme_font_size_override("font_size",18)
	refresh_button.add_theme_stylebox_override("normal",_skin("191c23","3e444f",8))
	refresh_button.add_theme_stylebox_override("hover",_skin("30251e","d87b43",8))
	refresh_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	refresh_button.pressed.connect(refresh_versions)
	add_child(refresh_button)
	_row("demon2",115,ORANGE,"2a201b","644127")
	_row("artem666",249,BLUE,"182333","3c5371")
	_row("soul",383,Color("74dbbd"),"142924","305d50")
	status_label=_label(self,"Автопроверка каждые 5 сек.",Rect2(24,510,1450,42),17,MUTED)
	if not is_instance_valid(release_info):
		release_info=ReleaseInfo.new()
		add_child(release_info)
	release_info.approved_changed.connect(_live_approved)
	release_info.main_changed.connect(_live_main)
	if not release_info.snapshot().is_empty(): _live_approved(release_info.snapshot())
	if not release_info.main_snapshot().is_empty(): _live_main(release_info.main_snapshot())
	timer=Timer.new()
	timer.wait_time=ReleaseInfo.LIVE_SECONDS
	timer.timeout.connect(_refresh_snapshot)
	add_child(timer)
	# Existing editor fixture/preview paths remain network-free.
	if not OS.has_environment("NR_LAUNCHER_TEST") and not "--preview" in OS.get_cmdline_user_args():
		release_info.start_live()
		timer.start()
		refresh_versions.call_deferred()
	else:
		status_label.text="Версии не проверены"
		for account in versions: set_version(account,{},"Не проверена")

func _row(account: String, y: float, tint: Color, fill: String, border: String) -> void:
	var row:=_panel(self,Rect2(0,y,1498,122),"15191f",border,12)
	_panel(row,Rect2(0,14,5,94),tint.to_html(false),tint.to_html(false),3)
	var avatar:=_panel(row,Rect2(28,20,82,82),fill,border,16)
	var initial:=_label(avatar,account.left(1).to_upper(),Rect2(0,0,82,82),37,tint,true)
	initial.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_label(row,account,Rect2(139,0,585,122),32,INK,true)
	_panel(row,Rect2(750,20,1,82),"30343d","30343d",0)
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
	set_version("soul",ReleaseInfo.soul_release(manifest))

func _live_approved(manifest: Dictionary) -> void:
	if is_inside_tree(): set_version("artem666",manifest)

func _refresh_snapshot() -> void:
	if refreshing or not is_inside_tree(): return
	var latest:=release_info.main_snapshot()
	var approved:=release_info.snapshot()
	_live_main(latest)
	set_version("artem666",approved)
	status_label.text=("Версии проверены" if not ReleaseInfo.soul_release(latest).is_empty() and not approved.is_empty() else "Не все версии доступны")+"  ·  Автопроверка каждые 5 сек."

func refresh_versions() -> void:
	if refreshing or not is_inside_tree(): return
	refreshing=true
	refresh_button.disabled=true
	status_label.text="Проверяем доступные версии…"
	# Shared resolver refreshes both channels concurrently and coalesces
	# duplicate requests from the sign-in and signed-in screens.
	await release_info.refresh_both()
	if not is_inside_tree(): return
	var latest:=release_info.main_snapshot()
	var approved:=release_info.snapshot()
	_live_main(latest)
	set_version("artem666",approved)
	var stamp:=Time.get_time_string_from_system()
	status_label.text=("Проверено в "+stamp if not ReleaseInfo.soul_release(latest).is_empty() and not approved.is_empty() else "Не все версии доступны · "+stamp)+"  ·  Автопроверка каждые 5 сек."
	refresh_button.disabled=false
	refreshing=false

func _exit_tree() -> void:
	if is_instance_valid(timer): timer.stop()
