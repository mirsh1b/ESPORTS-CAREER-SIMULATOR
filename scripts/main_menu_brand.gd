extends "res://scripts/main_menu.gd"
## Launch screen only; the established career, settings and recovery pages stay intact.

const BRAND_NAME := GameBrand.TITLE
const BRAND_RED := Color("#56f5c5")
const BRAND_WHITE := Color("#f5f2f1")
var brand_top: Control
var brand_sidebar: Control
var brand_footer: Control

func _build_shell() -> void:
	super._build_shell()
	var frame := menu_shell.get_child(0).get_child(0)
	brand_top = frame.get_child(0) as Control
	brand_sidebar = frame.get_child(1).get_child(0) as Control
	brand_footer = frame.get_child(2) as Control
	get_window().title = BRAND_NAME

func _show_view(view: String) -> void:
	super._show_view(view)
	var home := current_view == "HOME"
	for control in [brand_top, brand_sidebar, brand_footer]:
		if is_instance_valid(control):
			control.visible = not home
	queue_redraw()

func _brand_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.15
	font.variation_transform = Transform2D(Vector2(1, 0.18), Vector2(0, 1), Vector2.ZERO)
	return font

func _brand_title(value: String, pixels: int, tint: Color) -> Label:
	var title := Label.new()
	title.text = value
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", _brand_font())
	title.add_theme_font_size_override("font_size", pixels)
	title.add_theme_color_override("font_color", tint)
	return title

# Main-menu controls use restrained surfaces instead of skewed arcade buttons.
func _home_text(ru: String, en: String, pixels: int, tint: Color, wrap: bool = false) -> Label:
	var item := _label(ru if ui_language=="ru" else en,pixels,tint,wrap)
	return item

func _home_surface(parent: Control, fill: Color, edge: Color, padding: int=20) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := _style(fill,edge,12)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		skin.set_content_margin(side,padding)
	card.add_theme_stylebox_override("panel",skin)
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	card.add_child(stack)
	return stack

func _home_action(ru: String, en: String, action: Callable, primary: bool=false) -> Button:
	var item := Button.new()
	item.text=ru if ui_language=="ru" else en
	item.tooltip_text=item.text
	item.alignment=HORIZONTAL_ALIGNMENT_LEFT
	item.custom_minimum_size=Vector2(0,58 if primary else 49)
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	item.add_theme_font_size_override("font_size",19 if primary else 17)
	item.clip_text=true
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for state in ["normal","hover","pressed","disabled"]:
		var fill := Color("#191c23")
		var edge := Color("#333943")
		if primary:
			fill=Color("#13675b")
			edge=Color("#56f5c5")
		if state=="hover":
			fill=Color("#217b70") if primary else Color("#272c35")
			edge=Color("#91ffdb")
		elif state=="pressed":
			fill=Color("#164c48") if primary else Color("#20242b")
		elif state=="disabled":
			fill=Color("#0c1524")
			edge=Color("#292e36")
		var box := _style(fill,edge,8)
		box.content_margin_left=18
		box.content_margin_right=18
		box.content_margin_top=8
		box.content_margin_bottom=8
		item.add_theme_stylebox_override(state,box)
	var focus := _style(Color.TRANSPARENT,Color("#ffc1a8"),8)
	focus.set_border_width_all(2)
	item.add_theme_stylebox_override("focus",focus)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		item.add_theme_color_override(state,BRAND_WHITE)
	item.add_theme_color_override("font_disabled_color",Color("#838b97"))
	item.pressed.connect(action)
	return item

func _build_home() -> void:
	var margin := MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,18)
	content.add_child(margin)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation",18)
	margin.add_child(frame)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	frame.add_child(header)
	var identity := _home_text("ESPORTS CAREER SIMULATOR","ESPORTS CAREER SIMULATOR",15,Color("#dfe3eb"))
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(identity)
	header.add_child(_home_text("●  ОФЛАЙН-КАРЬЕРА","●  OFFLINE CAREER",13,Color("#a3b3a8")))
	var line := HSeparator.new()
	line.add_theme_stylebox_override("separator",_style(Color("#2a3b54"),Color("#2a3b54"),0))
	frame.add_child(line)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation",24)
	split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x=336
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio=0.82
	left.add_theme_constant_override("separation",10)
	split.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x=310
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio=1.18
	right.add_theme_constant_override("separation",14)
	split.add_child(right)
	left.add_child(_home_text("01  /  ТВОЯ ИСТОРИЯ","01  /  YOUR STORY",14,Color("#56f5c5")))
	var title := _home_text("Путь к вершине","The road to pro",42,BRAND_WHITE,true)
	title.add_theme_font_size_override("font_size",40)
	left.add_child(title)
	left.add_child(_home_text("Начни с первого матча. Заработай имя, место в команде и шанс выйти на мировую сцену.","Start with your first match. Earn a name, a place on a team and a shot at the world stage.",17,Color("#aeb6c4"),true))
	var gap := Control.new()
	gap.custom_minimum_size.y=12
	left.add_child(gap)
	var latest := 0
	var occupied := 0
	if not menu_boot_pending:
		latest=SaveManager.browser_latest_slot()
		for slot in range(1,SaveManager.SLOT_COUNT+1):
			if bool(SaveManager.browser_slot_info(slot).get("occupied",false)): occupied+=1
	if latest>0:
		var resume := _home_action("Продолжить карьеру   →","Continue career   →",_open_slot.bind(latest),true)
		resume.name="HomeContinueCareer"
		left.add_child(resume)
	var careers := _home_action("Карьеры и сохранения" if occupied>0 else "Начать карьеру   →","Careers and saves" if occupied>0 else "Start career   →",_show_view.bind("SLOTS"),latest==0)
	careers.name="PrimaryCareerAction"
	careers.disabled=menu_boot_pending
	left.add_child(careers)
	var settings := _home_action("Настройки","Settings",_show_view.bind("SETTINGS"))
	settings.name="BrandHomeSettings"
	settings.disabled=menu_boot_pending
	left.add_child(settings)
	var about := _home_action("Об игре","About the game",_show_view.bind("ABOUT"))
	about.name="BrandHomeAbout"
	about.disabled=menu_boot_pending
	left.add_child(about)
	var exit := _home_action("Выход","Exit game",_quit_prompt)
	exit.name="BrandHomeExit"
	left.add_child(exit)
	var spare := Control.new()
	spare.size_flags_vertical=Control.SIZE_EXPAND_FILL
	left.add_child(spare)
	var local_note := _home_text("СОХРАНЕНИЯ НА ЭТОМ ПК","SAVES ON THIS PC",13,Color("#a3b3a8"))
	left.add_child(local_note)
	left.add_child(_home_text("Интернет и реальный аккаунт FACEIT не нужны.","No internet or real FACEIT account required.",14,Color("#929aa8"),true))
	var hero := _home_surface(right,Color("#14171e"),Color("#2a3b54"),18)
	hero.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var hero_card := hero.get_parent() as PanelContainer
	hero_card.size_flags_vertical=Control.SIZE_EXPAND_FILL
	hero.add_child(_home_text("ESPORTS CAREER SIMULATOR","ESPORTS CAREER SIMULATOR",13,Color("#56f5c5")))
	var artwork := GameBrand.view(Vector2(280,185),true,"HomeBrand")
	artwork.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	artwork.size_flags_vertical=Control.SIZE_EXPAND_FILL
	hero.add_child(artwork)
	var journey := _home_text("FACEIT  /  КОМАНДА  /  PRO","FACEIT  /  TEAM  /  PRO",16,Color("#c1c8d3"))
	journey.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hero.add_child(journey)
	var recent := _home_surface(right,Color("#111b2b"),Color("#39404b"),16)
	var caption := _home_text("ПОСЛЕДНЯЯ КАРЬЕРА","LAST PLAYED",13,Color("#56f5c5"))
	recent.add_child(caption)
	if menu_boot_pending:
		recent.add_child(_home_text("Читаем сохранения…","Reading saves…",19,BRAND_WHITE,true))
	elif latest>0:
		var info := SaveManager.browser_slot_info(latest)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",14)
		recent.add_child(row)
		var portrait := TextureRect.new()
		portrait.texture=Portraits.texture(int(info.get("player_portrait",0)))
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(72,72)
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(portrait)
		var details := VBoxContainer.new()
		details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		details.add_theme_constant_override("separation",5)
		row.add_child(details)
		var player := _label(str(info.get("name","ROOKIE")),24,BRAND_WHITE)
		player.clip_text=true
		player.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		player.tooltip_text=player.text
		player.mouse_filter=Control.MOUSE_FILTER_PASS
		details.add_child(player)
		details.add_child(_home_text("Слот %02d  ·  День %d"%[latest,int(info.get("day",1))],"Slot %02d  ·  Day %d"%[latest,int(info.get("day",1))],14,Color("#aeb6c4")))
		details.add_child(_home_text("%d ELO  ·  Матчей: %d"%[int(info.get("elo",650)),int(info.get("matches",0))],"%d ELO  ·  %d matches"%[int(info.get("elo",650)),int(info.get("matches",0))],17,Color("#e1a798"),true))
	else:
		recent.add_child(_home_text("Нет доступной карьеры" if occupied>0 else "Твоя история ещё не началась","No available career" if occupied>0 else "Your story starts here",21,BRAND_WHITE,true))
		recent.add_child(_home_text("Открой слоты, чтобы создать игрока или восстановить сохранение." if occupied>0 else "Создай игрока и начни с 650 Elo.","Open slots to create a player or recover a save." if occupied>0 else "Create a player and start at 650 Elo.",15,Color("#aeb6c4"),true))
	if not menu_boot_pending:
		recent.add_child(_home_text("Занято слотов: %d / %d"%[occupied,SaveManager.SLOT_COUNT],"Slots used: %d / %d"%[occupied,SaveManager.SLOT_COUNT],13,Color("#929aa8")))
	var footer := HBoxContainer.new()
	frame.add_child(footer)
	var build := _label(BuildInfo.diagnostic(),12,Color("#929aa8"),true)
	build.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(build)
	footer.add_child(_home_text("ЛОКАЛЬНЫЙ ПРОФИЛЬ","LOCAL PROFILE",12,Color("#929aa8")))

func _draw() -> void:
	if size.x<=0 or size.y<=0: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0d1016"))
	# Static, low-contrast editorial lighting; no per-frame noise or random calls.
	var focus := Vector2(size.x*0.78,size.y*0.27)
	var radius := maxf(size.x,size.y)*0.55
	for i in range(16,0,-1):
		draw_circle(focus,radius*float(i)/16.0,Color(0.08,0.23,0.32,0.018))
	for i in range(6):
		var x := size.x*0.69+float(i)*90.0
		draw_line(Vector2(x,0),Vector2(x-size.y*0.18,size.y),Color(0.35,0.75,0.87,0.055),1.0,true)
	draw_line(Vector2(0,0),Vector2(size.x,0),Color("#56f5c5"),2.0)
