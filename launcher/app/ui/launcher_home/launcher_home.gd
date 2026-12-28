extends Control
## ESPORTS CAREER SIMULATOR • launcher presentation. All coordinates refer to the
## original 1648 × 928 canvas. This component never reads a save or a credential.
## Launcher owns all actions, game state, permissions and network traffic.

const Glyph = preload("res://ui/launcher_home/glyphs.gd")
const Style = preload("res://ui/launcher_style.gd")
const Boot = preload("res://launcher_boot.gd")
const REG = Style.REG
const BOLD = Style.BOLD
const DISPLAY = Style.DISPLAY
const INK := Style.INK
const SHEET := Style.SHEET
const EDGE := Style.EDGE
const WHITE := Style.WHITE
const MUTED := Style.MUTED
const DIM := Style.DIM
const ACCENT := Style.ACCENT
const BLUE := Style.BLUE
const GREEN := Style.GREEN
const CLEAR := Color.TRANSPARENT
const NAV_NAMES := ["Главная","Новости","Сервисы","Скриншоты","Настройки","Аккаунты"]
const NAV_GLYPHS := ["home","news","services","screens","settings","users"]
var refs: Dictionary = {}
var home: Control
var nav: Array[Button] = []
var _underline: ColorRect
var _status_icon: TextureRect
var _state_dot: Panel
var _buttons: Array[Button] = []
var _last_action_skin := ""

signal constructed
var staged := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill(self, Rect2(0,0,1648,928), INK)
	_header()
	# Give the parent time to connect constructed before a fast build ends.
	if staged: await get_tree().process_frame
	var started:=Time.get_ticks_usec()
	home = Control.new()
	home.name = "Home"
	add_child(home)
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for section: Callable in [_hero,_transfer,_career,_versions,_news,_footer]:
		section.call()
		if staged and Time.get_ticks_usec()-started>=Style.BUILD_BUDGET_USEC:
			await get_tree().process_frame
			started=Time.get_ticks_usec()
	refs.DiscardPatch.visibility_changed.connect(_layout_auxiliary)
	refs.TransferEta.visibility_changed.connect(_layout_auxiliary)
	refs.TransferEta.hide()
	refs.CareerFaceitLevelBadge.hide()
	set_career_layout(false)
	set_active_tab(0)
	for b in _buttons:
		_align_button(b)
		if staged and Time.get_ticks_usec()-started>=Style.BUILD_BUDGET_USEC:
			await get_tree().process_frame
			started=Time.get_ticks_usec()
	constructed.emit()

# Static presentation only. The launcher binds its real controller actions
# after authentication. Keep the same Play node across the transition.
var play_requested := false

func show_sign_in(account: String) -> void:
	for button in _buttons: button.disabled=true
	refs.ActiveAccount.text=account
	refs.Avatar.text=account.left(1).to_upper()
	refs.LauncherEdition.text=str(ProjectSettings.get_setting("launcher/product_edition","Final Beta")).to_upper()
	refs.Status.text="Вход в аккаунт…"
	refs.Details.text="Можно нажать «Играть» уже сейчас"
	refs.Connection.text="Проверяем сохранённый вход"
	_state_dot.get_theme_stylebox("panel").bg_color=BLUE
	set_indicator("Вход в аккаунт",BLUE,"clock")
	refs.Play.text="ИГРАТЬ"
	refs.Play.disabled=false
	refs.Play.pressed.connect(_queue_play)
	layout_actions(false,false,"refresh",false)
	refs.Play.grab_focus()

func _queue_play() -> void:
	play_requested=true
	refs.Play.disabled=true
	refs.Play.text="ЗАПУСК…"
	refs.Details.text="Запустим игру сразу после проверки входа"
	_align_button(refs.Play)

func finish_sign_in() -> bool:
	refs.Play.pressed.disconnect(_queue_play)
	for button in _buttons: button.disabled=false
	var requested:=play_requested
	play_requested=false
	return requested

func _skin(bg: Color, stroke: Color = CLEAR, radius: int = 0, border_width: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = stroke
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border_width if stroke.a > 0 else 0)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		s.set_content_margin(side, 0)
	return s

func _at(parent: Control, node: Control, r: Rect2, key: String = "") -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not key.is_empty():
		node.name = key
		refs[key] = node
	parent.add_child(node)
	node.position = r.position
	node.size = r.size

func _fill(parent: Control, r: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	_at(parent, rect, r)
	return rect

func _panel(parent: Control, r: Rect2, bg: Color, border: Color, radius: int, key: String = "") -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _skin(bg,border,radius))
	_at(parent,panel,r,key)
	return panel

func _label(parent: Control, value: String, r: Rect2, px: int, color: Color = WHITE, face: Font = REG, key: String = "", align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, lines: int = 1) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font",face)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.add_theme_constant_override("line_spacing",2)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if lines == 1 else VERTICAL_ALIGNMENT_TOP
	label.max_lines_visible = lines
	if lines > 1: label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = value
	_at(parent,label,r,key)
	if not key.is_empty(): label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label

func _pic(parent: Control, texture: Texture2D, r: Rect2, color: Color = Color.WHITE, key: String = "") -> TextureRect:
	var img := TextureRect.new()
	img.texture = texture
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.modulate = color
	_at(parent,img,r,key)
	return img

func _tint(b: Button, idle: Color, hot: Color, off: Color) -> void:
	for prefix in ["font","icon"]:
		b.add_theme_color_override("font_color" if prefix == "font" else "icon_normal_color",idle)
		b.add_theme_color_override(prefix + "_hover_color",hot)
		b.add_theme_color_override(prefix + "_focus_color",hot)
		b.add_theme_color_override(prefix + "_pressed_color",hot)
		b.add_theme_color_override(prefix + "_disabled_color",off)

func _btn(parent: Control, key: String, text: String, glyph: String, r: Rect2, px: int = 17, mode: String = "default", icon_px: int = 21) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = Glyph.get_icon(glyph)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_constant_override("icon_max_width",icon_px)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var quiet := mode in ["nav","text","link"]
	var bg := CLEAR if quiet else Color("19273b")
	var br := CLEAR if quiet else Color("354c66")
	b.add_theme_stylebox_override("normal",_skin(bg,br,8))
	b.add_theme_stylebox_override("hover",_skin(Color("17283b") if quiet else Color("253d58"),CLEAR if quiet else Color("597da5"),8))
	b.add_theme_stylebox_override("pressed",_skin(Color("113832"),Color("47bda5"),8))
	b.add_theme_stylebox_override("disabled",_skin(CLEAR if quiet else Color("111b2b"),CLEAR if quiet else EDGE,8))
	b.add_theme_stylebox_override("focus",_skin(CLEAR,Color("92baff"),8,2))
	var fg := ACCENT if mode == "link" else (Color("c2d3e6") if quiet else WHITE)
	_tint(b,fg,WHITE,Color("859bb6"))
	_at(parent,b,r,key)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_ALL
	_buttons.append(b)
	return b

func _align_button(b: Button) -> void:
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
	if b == refs.PatchHistory: return
	# Button normally pins the icon to a border. Give each state identical
	# margins so caption, icon and hitbox remain aligned even during hover.
	var icon := b.get_theme_constant("icon_max_width") if b.icon != null else 0
	var gap := b.get_theme_constant("h_separation") if icon > 0 else 0
	var txt_width := b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
	var inset := maxf(5.0,floor((b.size.x - txt_width - icon - gap)*0.5))
	for state in ["normal","hover","pressed","disabled","focus"]:
		var skin := b.get_theme_stylebox(state)
		var right := inset-2 if b.icon_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 4.0
		if skin.content_margin_left != inset: skin.content_margin_left = inset
		if skin.content_margin_right != right: skin.content_margin_right = right

func _header() -> void:
	_fill(self,Rect2(0,0,1648,84),Color("0c1422"))
	_pic(self,Style.CREST,Rect2(42,12,60,60))
	_label(self,"ECS",Rect2(110,9,78,60),42,WHITE,DISPLAY)
	_fill(self,Rect2(189,23,1,38),EDGE)
	var xs := [207,361,510,674,861,1041]
	var widths := [132,129,137,171,170,152]
	for i in range(6):
		var b := _btn(self,"Nav"+str(i),NAV_NAMES[i],NAV_GLYPHS[i],Rect2(xs[i],15,widths[i],54),18,"nav",22)
		nav.append(b)
	_fill(self,Rect2(0,83,1648,1),EDGE)
	_underline = _fill(self,Rect2(215,81,120,3),ACCENT)
	_fill(self,Rect2(1279,23,1,38),EDGE)
	var avatar := _panel(self,Rect2(1309,19,46,46),Color("113832"),Color("266358"),23)
	_label(avatar,"",Rect2(0,0,46,46),20,Color("56f5c5"),BOLD,"Avatar",HORIZONTAL_ALIGNMENT_CENTER)
	_label(self,"",Rect2(1370,20,109,44),19,WHITE,BOLD,"ActiveAccount")
	var sw := _btn(self,"SwitchAccount","Сменить","switch",Rect2(1482,18,134,48),16,"text",19)
	sw.tooltip_text = "Выйти из аккаунта, удалить сохранённый вход и выбрать другой аккаунт."

func set_active_tab(idx: int) -> void:
	if idx < 0 or idx >= nav.size(): return
	for i in range(nav.size()):
		_tint(nav[i],ACCENT if i==idx else MUTED,WHITE,DIM)
		nav[i].get_theme_stylebox("normal").bg_color = Color("10302e") if i==idx else CLEAR
	_underline.position.x = nav[idx].position.x + 8
	_underline.size.x = nav[idx].size.x - 16
	home.visible = idx == 0
	_layout_auxiliary()

func _hero() -> void:
	var hero := Control.new()
	hero.clip_contents = true
	_at(home,hero,Rect2(0,84,1648,428),"LauncherHeroCard")
	# Keep the portrait undistorted and the player's eyes above the midline.
	var img := _pic(hero,null,Rect2(0,-178,1648,928),Color.WHITE,"LauncherBrandHero")
	var boot:=get_node_or_null("/root/LauncherBoot") as Boot
	if boot!=null: boot.bind_art(img,Boot.STAGE_PATH)
	else: img.texture=load(Boot.STAGE_PATH) as Texture2D
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Style.slashes(hero,Vector2(61,35),19)
	var spaced := FontVariation.new()
	spaced.base_font = BOLD
	spaced.spacing_glyph = 4
	_label(hero,"",Rect2(107,28,511,32),15,ACCENT,spaced,"LauncherEdition")
	_label(hero,"ESPORTS CAREER",Rect2(56,48,746,123),105,WHITE,DISPLAY)
	_label(hero,"SIMULATOR",Rect2(56,134,700,124),105,ACCENT,DISPLAY)
	_label(hero,"От первой игры на FACEIT до мировой сцены",Rect2(61,257,730,40),22,Color("c2d3e6"))
	_btn(hero,"Play","Играть","play",Rect2(61,322,245,68),24,"default",24)
	_btn(hero,"UpdateGame","Обновить","refresh",Rect2(320,322,195,68),18,"default",22)
	var repair := _btn(hero,"Repair","Проверить файлы","shield",Rect2(529,322,238,68),18,"default",22)
	repair.tooltip_text = "Проверка целостности файлов игры."
	var resume := _btn(hero,"ContinueCareer","Продолжить","play",Rect2(781,322,200,68),18,"default",20)
	resume.tooltip_text = "Открыть последнюю сохранённую карьеру"
	resume.hide()

func _transfer() -> void:
	_fill(home,Rect2(0,512,1648,91),Color("101c2d"))
	_fill(home,Rect2(0,512,1648,1),Color("2b4460"))
	_fill(home,Rect2(0,602,1648,1),EDGE)
	_status_icon = _pic(home,Glyph.get_icon("check"),Rect2(55,540,36,36),GREEN)
	_label(home,"",Rect2(106,527,486,31),19,WHITE,BOLD,"Status")
	_label(home,"",Rect2(106,557,478,28),16,MUTED,REG,"Details")
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",_skin(Color("2b405b"),CLEAR,4))
	bar.add_theme_stylebox_override("fill",_skin(ACCENT,CLEAR,4))
	_at(home,bar,Rect2(610,554,242,8),"Progress")
	_label(home,"",Rect2(865,538,73,38),18,WHITE,BOLD,"Percent",HORIZONTAL_ALIGNMENT_CENTER)
	_label(home,"",Rect2(580,565,325,27),15,MUTED,REG,"TransferEta",HORIZONTAL_ALIGNMENT_CENTER)
	_fill(home,Rect2(972,536,1,42),EDGE)
	_btn(home,"ApartmentMode","Без квартир  ▾","home",Rect2(990,533,251,49),17,"default",21)
	_btn(home,"LaunchRecovery","Папка игры","folder",Rect2(1248,533,200,49),17,"text",22)
	_fill(home,Rect2(1463,541,1,34),EDGE)
	_btn(home,"DownloadLogs","Логи","logs",Rect2(1474,533,136,49),17,"text",21).tooltip_text="Причины ошибок загрузки и копирование диагностики."

func _heading(parent: Control, glyph: String, text: String) -> void:
	_pic(parent,Glyph.get_icon(glyph),Rect2(24,22,25,25),ACCENT)
	_label(parent,text,Rect2(61,15,268,38),22,WHITE,BOLD)

func _career() -> void:
	var card := _panel(home,Rect2(48,624,476,239),SHEET,EDGE,10,"CareerCard")
	_heading(card,"cup","Карьера")
	Style.slashes(card,Vector2(419,26),16)
	_fill(card,Rect2(24,63,428,1),EDGE)
	_pic(card,null,Rect2(23,78,73,73),Color.WHITE,"CareerFaceitLevelBadge")
	_label(card,"",Rect2(105,74,175,46),28,WHITE,BOLD,"CareerElo")
	_label(card,"",Rect2(105,116,169,32),17,MUTED,REG,"CareerRankDetails")
	_fill(card,Rect2(274,80,1,69),EDGE)
	_label(card,"Время в игре",Rect2(292,77,173,28),16,MUTED)
	_label(card,"",Rect2(292,108,171,40),22,WHITE,BOLD,"TotalPlaytime")
	_btn(card,"OpenSavesHome","Сохранения на этом ПК","save",Rect2(23,170,430,45),16,"default",19)

func _versions() -> void:
	var card := _panel(home,Rect2(544,624,522,239),SHEET,EDGE,10,"LauncherVersionCard")
	_heading(card,"box","Версии игры")
	_btn(card,"CheckUpdates","Проверить","refresh",Rect2(350,12,153,44),16,"link",18)
	_btn(home,"DiscardPatch","Выбрать новый патч","refresh",Rect2(630,876,302,43),16,"link",18).hide()
	var labels := ["На этом ПК","Доступна вам","Доступна Артёму","Доступна soul"]
	var ids := ["InstalledGameBuild","AvailableGameBuild","ArtemAvailableBuild","SoulAvailableBuild"]
	for i in labels.size():
		var top := 63 + i * 42
		_fill(card,Rect2(24,top,474,1),EDGE)
		_label(card,labels[i],Rect2(24,top+7,172,28),17,MUTED,REG,"VersionLabel"+str(i))
		var color := WHITE if i==0 else (GREEN if i==1 else BLUE)
		_label(card,"",Rect2(208,top+7,154 if i<2 else 290,28),17,color,BOLD,ids[i])
		if i<2: _label(card,"",Rect2(365,top+7,132,28),15,MUTED,REG,"InstalledReleaseDate" if i==0 else "AvailableReleaseDate",HORIZONTAL_ALIGNMENT_RIGHT)

func _news() -> void:
	var card := _panel(home,Rect2(1086,624,514,239),SHEET,EDGE,10,"LauncherFeaturedNews")
	var history := _btn(card,"PatchHistory","Новости и патчи","news",Rect2(24,15,285,38),22,"text",25)
	history.add_theme_constant_override("h_separation",12)
	_tint(history,WHITE,ACCENT,DIM)
	history.add_theme_color_override("icon_normal_color",ACCENT)
	history.tooltip_text = "Открыть историю патчей"
	var news := _btn(card,"AllNews","Все новости","right",Rect2(337,12,163,44),16,"link",21)
	news.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(card,"",Rect2(24,64,467,27),14,ACCENT,BOLD,"LauncherNewsMeta")
	_label(card,"",Rect2(24,94,466,33),22,WHITE,BOLD,"NewsTitle")
	_label(card,"",Rect2(24,128,466,50),18,Color("e8f2ff"),BOLD,"NewsBody",HORIZONTAL_ALIGNMENT_LEFT,2)
	_label(card,"",Rect2(24,178,466,45),16,MUTED,REG,"LauncherNewsExcerpt",HORIZONTAL_ALIGNMENT_LEFT,2)

func _footer() -> void:
	_state_dot = _panel(self,Rect2(51,893,10,10),GREEN,CLEAR,5)
	_label(self,"",Rect2(75,876,411,43),16,MUTED,REG,"Connection")
	_label(self,"Tab   Навигация      /      Esc   Главная",Rect2(554,876,473,43),15,DIM,REG,"NavigationHint",HORIZONTAL_ALIGNMENT_CENTER)
	_label(self,"",Rect2(1000,876,358,43),15,MUTED,REG,"LauncherFooterVersion",HORIZONTAL_ALIGNMENT_RIGHT)
	_btn(self,"UpdateLauncher","Обновить лаунчер","refresh",Rect2(1378,876,239,43),16,"text",19)

func _layout_auxiliary() -> void:
	refs.NavigationHint.visible = not home.visible or not refs.DiscardPatch.visible
	refs.Progress.position.y = 545 if refs.TransferEta.visible else 554

func set_indicator(caption: String, tint: Color, glyph: String) -> void:
	_status_icon.texture = Glyph.get_icon(glyph)
	_status_icon.modulate = tint
	_status_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	_status_icon.tooltip_text = caption

func set_online(connected: bool) -> void:
	_state_dot.get_theme_stylebox("panel").bg_color = GREEN if connected else DIM
	refs.Connection.text = "Сервис обновлений доступен" if connected else "Сервис обновлений: нет подтверждения"
	refs.Connection.tooltip_text = refs.Connection.text

func set_career_layout(has_badge: bool) -> void:
	for key in ["CareerElo","CareerRankDetails"]:
		refs[key].position.x = 105 if has_badge else 24
		refs[key].size.x = 163 if has_badge else 240

func layout_news() -> void:
	var one_line := BOLD.get_string_size(refs.NewsBody.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x <= 466
	refs.LauncherNewsExcerpt.position.y = 161 if one_line else 180
	refs.NewsTitle.tooltip_text = refs.NewsTitle.text
	refs.LauncherNewsMeta.tooltip_text = refs.LauncherNewsMeta.text

func set_recovery_glyph(glyph: String) -> void:
	var recovery: Button = refs.LaunchRecovery
	recovery.icon = Glyph.get_icon(glyph)
	_align_button(recovery)

func _action_skin(button: Button, primary: bool, running: bool = false) -> void:
	var idle := ACCENT if primary else Color("19273b")
	var edge := Color("85ffe1") if primary else Color("354c66")
	var ink := INK if primary else WHITE
	button.add_theme_stylebox_override("normal",_skin(idle,edge,8))
	button.add_theme_stylebox_override("hover",_skin(Color("8cffe1") if primary else Color("253d58"),Color("b2ffec") if primary else BLUE,8))
	button.add_theme_stylebox_override("pressed",_skin(Color("3fc49e") if primary else Color("113832"),ACCENT,8))
	button.add_theme_stylebox_override("disabled",_skin(Color("113832") if running else SHEET,Color("33635d") if running else EDGE,8))
	_tint(button,ink,ink,GREEN if running else DIM)

func layout_actions(running: bool, primary_update: bool, update_glyph: String, launcher_available: bool) -> void:
	var play: Button = refs.Play
	var update: Button = refs.UpdateGame
	var promote := primary_update and not update.disabled
	var skin_key := str(running, ":", promote, ":", launcher_available)
	if _last_action_skin != skin_key:
		_last_action_skin = skin_key
		play.icon = Glyph.get_icon("check" if running else "play")
		play.add_theme_font_size_override("font_size",19 if running else 23)
		_action_skin(play,not promote,running)
		_action_skin(update,promote)
		_tint(refs.UpdateLauncher,ACCENT if launcher_available else MUTED,WHITE,Color("859bb6"))
	update.icon = Glyph.get_icon(update_glyph)
	var long_caption := update.text.length() > 13
	# Clear previous insets before narrowing a button, otherwise the previous
	# theme's minimum size can keep a long caption overlapping its neighbour.
	if update.size.x!=(233 if long_caption else 195) or play.size.x!=(207 if long_caption else 245):
		for b in [play,update]:
			for state in ["normal","hover","pressed","disabled","focus"]:
				b.get_theme_stylebox(state).content_margin_left = 0
	update.position.x = 282 if long_caption else 320
	update.size.x = 233 if long_caption else 195
	update.add_theme_font_size_override("font_size",16 if long_caption else 18)
	play.size.x = 207 if long_caption else 245
	refs.UpdateLauncher.add_theme_font_size_override("font_size",14 if refs.UpdateLauncher.text.length()>22 else 16)
	for b in [play,update,refs.Repair,refs.ContinueCareer,refs.CheckUpdates,refs.DiscardPatch,refs.UpdateLauncher,refs.SwitchAccount]:
		_align_button(b)
	_layout_auxiliary()

