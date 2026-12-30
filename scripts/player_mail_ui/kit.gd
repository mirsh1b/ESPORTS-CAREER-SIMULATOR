extends RefCounted

const ClubArt = preload("res://scripts/visual_assets.gd")
const UISizes = preload("res://scripts/interface_ui.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Links = preload("res://scripts/mail_event_links.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Network = preload("res://scripts/career_network.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Cal = preload("res://scripts/career_calendar.gd")

static func subject(ui,m: Dictionary) -> String:
	match str(m.get("subject","")):
		"WELCOME_MAIL": return "Добро пожаловать в карьерную почту"
		"TRIAL_REPORT": return "Отчёт тренера после просмотра"
		"TRIAL_INVITE": return "Просмотр по рекомендации" if not str(m.get("terms",{}).get("recommended_name","")).is_empty() else "Приглашение на просмотр"
		"NETWORK_INTRO": return "Знакомство через друга"
		"NETWORK_MIX": return "FACEIT · приглашение в трио"
		"CONTRACT_OFFER": return "Предложение контракта"
		"EXPIRY_REMINDER": return "Напоминание о сроке ответа"
		"FACEIT_ELO_REFUND": return "FACEIT: возврат ELO"
		"FACEIT: ELO correction", "FACEIT_ELO_REVOKED": return "FACEIT: корректировка ELO"
		"CAREER_UPDATE": return "Новости карьеры"
		"SCRIM_CANCELLED": return "Прак отменён"
		"SCRIM_MISSED": return "Прак пропущен"
		"SCRIM_BOOKED": return "Капитан назначил прак"
		"TRIAL_CALENDAR": return "Просмотр в календаре"
		"BATTLE_DRAW": return "Streamers Battle · расписание и составы"
		"BATTLE_INVITE": return "Streamers Battle · приглашение"
		"BATTLE_REPORT": return "Streamers Battle · итоги игрового дня"
		"CUP_DRAW": return "Прямой инвайт" if m.get("terms",{}).get("direct",false) else "Отбор на турнир"
		"CUP_LINEUP": return "Состав на турнир"
		"CALENDAR_WEEK": return "Матчи за неделю"
		"DM_PRO_ONLINE": return "Профессионалы онлайн на DM"
		"DM_ELITE_DROP": return "ELITE: тебе выпал скин!"
		"MEDICAL_INJURY": return "Травма игрока"
		"MEDICAL_RETURNED": return "Возвращение к игре"
		"MEDICAL_RECOVERED": return "Полное восстановление"
		"BIRTHDAY": return "С днём рождения!"
		"SALARY": return "Ведомость зарплаты"
		"AIM_MONTHLY_RESULT": return "AIM HUB: итоги месяца"
		"DM_MONTHLY_RESULT": return "CYBERSHOKE: итоги сезона"
	return ui._t(str(m.get("subject","")))

static func sender(ui,m: Dictionary) -> String:
	var name := str(m.get("sender",""))
	if m.get("kind")=="INFO" and name in ["From FACEIT to Legend","NEXT ROUND"]: return "ESPORTS CAREER SIMULATOR"
	if name=="Career office": return "Карьерный центр"
	if str(m.get("kind","")) in ["OFFER","TRIAL"] or str(m.get("subject","")) in ["EXPIRY_REMINDER","CUP_LINEUP","CUP_DRAW","TRIAL_CALENDAR","SALARY"]:
		return preload("res://scripts/game_data.gd").club_display_name(name)
	return name

static func status_text(ui,m: Dictionary,active: Dictionary) -> String:
	if not active.is_empty(): return "Ожидает ответа"
	match str(m.get("status","")):
		"ACCEPTED": return "Принято"
		"DECLINED": return "Отклонено"
		"EXPIRED": return "Срок истёк"
		"CLOSED": return "Больше недоступно"
	if m.get("kind")=="MIX": return "Срок истёк" if 0<int(m.get("expires",0)) and int(ui.career["day"])>=int(m["expires"]) else "Больше недоступно"
	return ""

static func is_connection(m: Dictionary) -> bool:
	return str(m.get("kind","")) in ["INTRO","MIX"] or not str(m.get("terms",{}).get("recommended_name","")).is_empty()

static func letter_category(m: Dictionary) -> String:
	if str(m.get("kind","")) in ["OFFER","TRIAL"]: return "contract"
	if is_connection(m): return "network"
	if str(m.get("subject","")) in ["FACEIT: ELO correction","FACEIT_ELO_REVOKED"]: return "security"
	if str(m.get("subject","")).begins_with("MEDICAL_"): return "medical"
	if str(m.get("subject",""))=="SALARY": return "finance"
	if str(m.get("subject","")) in ["DM_ELITE_DROP","FACEIT_ELO_REFUND","AIM_MONTHLY_RESULT","DM_MONTHLY_RESULT"]: return "reward"
	if str(m.get("kind",""))=="CAREER": return "career"
	return "message"

const Art := preload("res://scripts/mail_art.gd")
const REGULAR := preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD := preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const BG := Color("#090e19")
const PAPER := Color("#111b2b")
const RAISED := Color("#1b2a40")
const EDGE := Color("#30435e")
const INK := Color("#f3f8ff")
const MUTED := Color("#b1c2db")
const DIM := Color("#95a9c5")
const BRICK := Color("#8ec1ff")
const BRICK_SOFT := Color("#203957")
const AMBER := Color("#f2c583")
const MINT := Color("#56f5c5")
const ROSE := Color("#f69697")
const PAGE_SIZE := 12
const FOLDERS := [["ALL","Входящие","inbox"],["UNREAD","Непрочитанные","unread"],["OFFERS","Предложения","contract"],["NETWORK","Связи","network"],["ARCHIVE","Архив","archive"]]

static func letter_tint(category: String) -> Color:
	match category:
		"medical": return Color("#ff98ad")
		"network": return Color("#96caff")
		"contract": return AMBER
		"finance": return Color("#b7dc8e")
		"security": return ROSE
		"reward": return MINT
		"career": return Color("#ccb9e5")
		_: return BRICK

static func sender_tint(m: Dictionary) -> Color:
	# Keep service mail recognizable across categories without matching player nicknames.
	if m.get("kind")=="INFO":
		match m.get("sender"):
			"FACEIT": return Color("#ff904f")
			"AIM HUB": return Color("#ed9af8")
			"CYBERSHOKE": return Color("#63dfc4")
			"From FACEIT to Legend", "NEXT ROUND", "ESPORTS CAREER SIMULATOR": return Color("#56f5c5")
	match m.get("subject"):
		"EXPIRY_REMINDER", "TRIAL_CALENDAR", "CUP_LINEUP","CUP_DRAW", "TEAM OFFER": return AMBER
	return letter_tint(letter_category(m))

static func status_tint(status: String) -> Color:
	match status:
		"Принято": return MINT
		"Отклонено": return ROSE
		"Ожидает ответа": return AMBER
		_: return MUTED

static func paint(fill: Color,radius: int=0,x: int=0,y: int=0,edge: Color=Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.set_corner_radius_all(radius)
	style.content_margin_top=y
	style.content_margin_bottom=y
	style.content_margin_left=x
	style.content_margin_right=x
	if edge.a>0:
		style.set_border_width_all(1)
		style.border_color=edge
	return style

static func platform_theme() -> Theme:
	var skin:=Theme.new()
	skin.default_font=REGULAR
	UISizes.TextReadability.apply_theme(skin)
	skin.set_stylebox("panel","PopupMenu",paint(RAISED,12,10,9,EDGE))
	skin.set_stylebox("hover","PopupMenu",paint(BRICK_SOFT,7,10,6))
	skin.set_constant("v_separation","PopupMenu",12)
	skin.set_color("font_color","PopupMenu",INK)
	skin.set_color("font_hover_color","PopupMenu",BRICK)
	skin.set_stylebox("scroll","VScrollBar",paint(PAPER,6,4))
	for field in ["grabber","grabber_pressed","grabber_highlight"]:
		skin.set_stylebox(field,"VScrollBar",paint(Color("#756860") if field=="grabber" else BRICK,6,5))
	return skin

static func _text(parent: Control,caption: String,points: int=16,tint: Color=INK,strong: bool=false,wrap: bool=false) -> Label:
	var item := Label.new()
	item.text=caption
	item.add_theme_font_override("font",BOLD if strong else REGULAR)
	item.add_theme_font_size_override("font_size",maxi(points,UISizes.FONT_SECONDARY))
	item.add_theme_color_override("font_color",tint)
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if wrap:
		item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		item.add_theme_constant_override("line_spacing",5)
	parent.add_child(item)
	return item

static func _fit(item: Label,minimum: float=0.0,expand: bool=true) -> Label:
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	item.clip_text=true
	item.max_lines_visible=1
	item.tooltip_text=item.text
	item.custom_minimum_size.x=minimum
	if expand: item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return item

static func _box(parent: Control,horizontal: bool,gap: int=10) -> BoxContainer:
	var box: BoxContainer=HBoxContainer.new() if horizontal else VBoxContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation",gap)
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	return box

static func _row(parent: Control,gap: int=10) -> HBoxContainer:
	return _box(parent,true,gap) as HBoxContainer

static func _column(parent: Control,gap: int=10) -> VBoxContainer:
	return _box(parent,false,gap) as VBoxContainer

static func _panel(parent: Control,skin: StyleBoxFlat) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel",skin)
	parent.add_child(card)
	return card

static func _rule(parent: Control,vertical: bool=false) -> void:
	var line := ColorRect.new()
	line.color=EDGE
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size=Vector2(1,24) if vertical else Vector2(0,1)
	if vertical: line.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(line)

static func _image(parent: Control,texture: Texture2D,side: int) -> TextureRect:
	var image := TextureRect.new()
	image.texture=texture
	image.custom_minimum_size=Vector2(side,side)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(image)
	return image

static func _chip(parent: Control,caption: String,tint: Color,solid: bool=false) -> Label:
	var item := _text(parent,caption,14,BG if solid else tint,true)
	item.add_theme_stylebox_override("normal",paint(tint if solid else PAPER.lerp(tint,0.12),8,11,6))
	item.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	item.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return item

static func _style(b: Button,primary: bool=false,tint: Color=INK,plain: bool=false) -> void:
	var normal := BRICK if primary else Color.TRANSPARENT if plain else RAISED
	var hover := BRICK.lightened(0.1) if primary else RAISED.lightened(0.065)
	b.add_theme_stylebox_override("normal",paint(normal,10,12,6))
	b.add_theme_stylebox_override("hover",paint(hover,10,12,6))
	b.add_theme_stylebox_override("pressed",paint(BRICK.darkened(0.16) if primary else BRICK_SOFT,10,12,6))
	b.add_theme_stylebox_override("disabled",paint(normal.lerp(PAPER,0.78),10,12,6))
	var focus:=paint(Color.TRANSPARENT,10,0,0,BRICK)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_font_override("font",BOLD if primary else REGULAR)
	b.add_theme_font_size_override("font_size",16)
	for state in ["font_color","font_pressed_color","font_focus_color","font_hover_color","font_hover_pressed_color"]:
		b.add_theme_color_override(state,BG if primary else tint)
	b.add_theme_color_override("font_disabled_color",DIM)
	b.add_theme_constant_override("h_separation",9)
	b.add_theme_constant_override("icon_max_width",21)
	b.custom_minimum_size.y=42
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func _button(parent: Control,caption: String,id: String,callback: Callable,icon: String="",primary: bool=false,tint: Color=INK,plain: bool=false) -> Button:
	var b := Button.new()
	b.name=id
	b.text=caption
	b.pressed.connect(callback)
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_style(b,primary,tint,plain)
	if not icon.is_empty(): b.icon=Art.icon(icon,BG if primary else tint,21)
	parent.add_child(b)
	return b

static func _hit_area(parent: Control,id: String,callback: Callable,title: String,busy: bool=false,radius: int=0) -> Button:
	# Overlay last so even a click over a truncated label hits the whole row.
	var b := _button(parent,"",id,callback)
	b.size_flags_vertical=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2.ZERO
	b.accessibility_name=title
	b.tooltip_text=title
	b.disabled=busy
	b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover",paint(Color("#ffffff0b"),radius))
	b.add_theme_stylebox_override("pressed",paint(Color("#ff986816"),radius))
	b.add_theme_stylebox_override("focus",paint(Color.TRANSPARENT,radius,0,0,BRICK))
	return b

static func _scroll(parent: Control,id: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name=id
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	return scroll

# Keep the inner reading position on a live update or when returning to
# the same tab, not on a new search, page or different letter.
static func _remember_scroll(ui,scroll: ScrollContainer) -> void:
	var route: Array=[ui.mail_filter,ui.mail_query,ui.mail_category,ui.mail_sort,ui.mail_page,ui.mail_selected]
	var key: String="mail_scroll_reader" if ui.mail_selected!=0 else "mail_scroll_list"
	var previous: Array=ui.get_meta(key,[])
	if previous.size()==2 and previous[0]==route:
		scroll.set_deferred("scroll_vertical",int(previous[1]))
	else:
		ui.set_meta(key,[route,0])
	scroll.get_v_scroll_bar().value_changed.connect(func(y: float):
		if scroll.is_inside_tree(): ui.set_meta(key,[route,int(y)]))

# Public category artwork keeps the original 32 px default. The sender
# rows share the same cached glyphs at their smaller display resolution.
static func letter_icon(category: String,pixels: int=32,tint: Color=Color.TRANSPARENT) -> Texture2D:
	var key:=category if Art.GLYPHS.has(category) else "message"
	return Art.icon(key,letter_tint(key) if tint==Color.TRANSPARENT else tint,pixels)

static func _sender_face(ui,parent: Control,message: Dictionary,pixels: int,tint: Color) -> void:
	var category := letter_category(message)
	var tag := str(message.get("tag",""))
	var icon := letter_icon(category,28,tint)
	var pad := roundi(pixels*0.21)
	var real_club: bool=(category=="contract" or message.get("subject","") in ["EXPIRY_REMINDER","CUP_LINEUP","CUP_DRAW","TRIAL_CALENDAR","SALARY"]) and not ClubArt.ClubMarks.resolve(tag).is_empty()
	if real_club:
		icon=ClubArt.logo(tag)
		pad=roundi(pixels*0.1)
	elif category=="network":
		var person := tag if message.get("kind")=="INTRO" else _mix_sender(ui,message.get("terms",{})) if message.get("kind")=="MIX" else str(message.get("terms",{}).get("sponsor",""))
		if not person.is_empty():
			icon=ClubArt.account_avatar(ui.career,person)
			pad=0
	var shell:=_panel(parent,paint(RAISED if real_club else PAPER.lerp(tint,0.14),12 if real_club else pixels/2,pad,pad))
	shell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	shell.custom_minimum_size=Vector2(pixels,pixels)
	_image(shell,icon,pixels-2*pad)

const CATEGORY_FILTERS := [["","Все типы"],["contract","Контракты"],["network","Связи"],["reward","Награды"],["finance","Финансы"],["medical","Здоровье"],["security","Безопасность"],["career","Карьера"],["message","Сообщения"]]
const SORT_LABELS := ["Сначала новые","Сначала старые","Непрочитанные первыми","Требуют ответа"]

static func _mix_sender(ui,terms: Dictionary) -> String:
	var member:=Network.mix_member(ui.career,terms,0)
	var id:=str(member.get("id",""))
	return id if id==terms.get("sponsor","") else ""
