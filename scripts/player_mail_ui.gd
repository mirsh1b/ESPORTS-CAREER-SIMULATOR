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
		"TRIAL_INVITE": return "Просмотр по рекомендации" if m.get("terms",{}).get("source","")=="NETWORK" else "Приглашение на просмотр"
		"NETWORK_INTRO": return "Знакомство через друга"
		"NETWORK_MIX": return "FACEIT · приглашение в трио"
		"CONTRACT_OFFER": return "Предложение контракта"
		"EXPIRY_REMINDER": return "Напоминание о сроке ответа"
		"FACEIT_ELO_REFUND": return "FACEIT: возврат ELO"
		"FACEIT: ELO correction", "FACEIT_ELO_REVOKED": return "FACEIT: корректировка ELO"
		"CAREER_UPDATE": return "Новости карьеры"
		"TRIAL_CALENDAR": return "Просмотр в календаре"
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
	if str(m.get("kind","")) in ["OFFER","TRIAL"] or str(m.get("subject","")) in ["EXPIRY_REMINDER","CUP_LINEUP","TRIAL_CALENDAR","SALARY"]:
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
	return str(m.get("kind","")) in ["INTRO","MIX"] or m.get("terms",{}).get("source","")=="NETWORK"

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
		"EXPIRY_REMINDER", "TRIAL_CALENDAR", "CUP_LINEUP", "TEAM OFFER": return AMBER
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
	var real_club: bool=(category=="contract" or message.get("subject","") in ["EXPIRY_REMINDER","CUP_LINEUP","TRIAL_CALENDAR","SALARY"]) and not ClubArt.ClubMarks.resolve(tag).is_empty()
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

static func folder_matches(m: Dictionary,folder: String,active: bool=false) -> bool:
	if bool(m.get("archived",false))!=(folder=="ARCHIVE"): return false
	if folder=="PENDING": return active
	if folder=="UNREAD": return not bool(m.get("read",false))
	if folder=="OFFERS": return str(m.get("kind","")) in ["OFFER","TRIAL"]
	if folder=="NETWORK": return is_connection(m)
	return true

const CATEGORY_FILTERS := [["","Все типы"],["contract","Контракты"],["network","Связи"],["reward","Награды"],["finance","Финансы"],["medical","Здоровье"],["security","Безопасность"],["career","Карьера"],["message","Сообщения"]]
const SORT_LABELS := ["Сначала новые","Сначала старые","Непрочитанные первыми","Требуют ответа"]

static func category_name(category: String) -> String:
	for entry in CATEGORY_FILTERS:
		if entry[0]==category: return str(entry[1])
	return "Сообщения"

# The letter is a historical receipt, never an input to standings or payouts.
# Accept integer JSON values after reload, but do not turn missing/invalid data into zeros.
static func _aim_mail_integer(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and value==floor(value))

static func _aim_mail_terms(m: Dictionary) -> Dictionary:
	if str(m.get("subject",""))!="AIM_MONTHLY_RESULT": return {}
	var stored: Variant = m.get("terms")
	if not stored is Dictionary: return {}
	var terms: Dictionary = stored
	for key in ["month","rank","elo","played","prize"]:
		if not _aim_mail_integer(terms.get(key)): return {}
	var month := int(terms["month"])
	if month<1 or Dates.month_bounds(month).x!=month: return {}
	if int(terms["rank"])<1 or int(terms["elo"])<0 or int(terms["played"])<1 or int(terms["prize"])<0: return {}
	return terms

static func _aim_mail_paid_day(career: Dictionary,month: int,amount: int) -> int:
	if amount<=0: return 0
	var monthly: Variant = career.get("aim_monthly")
	if not monthly is Dictionary: return 0
	var archive: Variant = monthly.get("archives")
	if not archive is Array: return 0
	for saved in archive:
		if not saved is Dictionary or not _aim_mail_integer(saved.get("start")) or int(saved["start"])!=month: continue
		var amounts: Variant = saved.get("awards")
		var paid: Variant = saved.get("paid_days")
		if not amounts is Dictionary or not paid is Dictionary: return 0
		var recorded: Variant = amounts.get("you")
		var day: Variant = paid.get("you")
		if not _aim_mail_integer(recorded) or int(recorded)!=amount or not _aim_mail_integer(day): return 0
		return int(day) if int(day)>Dates.month_bounds(month).y else 0
	return 0

static func _aim_mail_card(ui,parent: Control,terms: Dictionary,width: float,tint: Color) -> void:
	var month := int(terms["month"])
	var prize := int(terms["prize"])
	var paid := _aim_mail_paid_day(ui.career,month,prize)
	var card_skin := paint(PAPER.lerp(tint,0.045),14,16,14,PAPER.lerp(tint,0.30))
	card_skin.border_width_left = 3
	var panel := _panel(parent,card_skin)
	panel.name = "MailAimMonthly"
	var stack := _column(panel,12)
	var header := _row(stack,11)
	var badge := _panel(header,paint(PAPER.lerp(tint,0.16),10,9,9))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_image(badge,Art.icon("clock",tint,23),23)
	var heading := _column(header,2)
	_text(heading,"РЕЙТИНГОВЫЙ МЕСЯЦ  /  ЗАКРЫТ",12,tint,true,true)
	_text(heading,Dates.month_title(month,ui.ui_language),24,INK,true,true).name = "MailAimMonthlyPeriod"
	var last := Dates.month_bounds(month).y
	_text(heading,"%s – %s"%[Cal.date_text(month),Cal.date_text(last)],13,MUTED,false,true)
	var grid := GridContainer.new()
	grid.name = "MailAimMonthlyMetrics"
	grid.columns = 4 if width>=560.0 else (2 if width>=256.0 else 1)
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(grid)
	var metrics := [
		["Rank","Место","#%d"%int(terms["rank"]),INK],
		["Elo","Elo месяца",str(int(terms["elo"])),tint],
		["Duels","Рейтинговые дуэли",str(int(terms["played"])),INK],
		["Prize","Приз","$%d"%prize,AMBER if prize>0 else INK],
	]
	for metric in metrics:
		var tile := _panel(grid,paint(PAPER.lerp(tint,0.095),9,11,8))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number := _column(tile,3)
		_text(number,str(metric[1]),13,MUTED,false,true)
		_text(number,str(metric[2]),24,metric[3],true,true).name = "MailAimMonthly"+str(metric[0])
	var transfer := _row(stack,8)
	_image(transfer,Art.icon("reward",MINT if paid>0 else MUTED,18),18)
	var settlement := "Без денежного приза."
	if paid>0:
		settlement = "Зачислено на баланс · %s"%Cal.date_text(paid)
	elif prize>0:
		settlement = "Дата зачисления в архиве не сохранилась."
	var settlement_label := _text(transfer,settlement,14,MINT if paid>0 else MUTED,false,true)
	settlement_label.name = "MailAimMonthlySettlement"
	settlement_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rule(stack)
	_text(stack,"Новый месячный рейтинг начинается с нуля. Общий AIM Elo сохранён.",14,MUTED,false,true).name = "MailAimMonthlyNote"

static func _body(ui,selected: Dictionary) -> String:
	var content := ""
	match str(selected["subject"]):
		"WELCOME_MAIL": content="Сюда будут приходить реальные приглашения на просмотр и контракты клубов. Проверяй почту после перемотки времени."
		"TRIAL_INVITE":
			content="Приглашаем тебя на просмотр из трёх карт. По результатам решим, предложить ли контракт."
			content+=preload("res://scripts/club_scout_vacancy.gd").letter(selected.get("terms"),true)
			if selected.get("terms",{}).get("source","")=="NETWORK":
				content="%s порекомендовал тебя нашему тренерскому штабу. "%str(selected["terms"].get("recommended_name",""))+content
		"NETWORK_INTRO":
			content="%s рассказал мне о тебе. Давай добавимся и будем на связи."%str(selected.get("terms",{}).get("recommended_name",""))
		"NETWORK_MIX":
			content="Сыграем втроём в рейтинговом 5×5? После вступления откроется FACEIT → Играть. Ты капитан: чтобы начать поиск, нажми «Найти матч». «Готов» нажимать не нужно."
			if not str(selected.get("status","")).is_empty(): content="Приглашение в пати для рейтингового 5×5. Напарники: "+_mix_roster(selected.get("terms",{}))+"."
		"CONTRACT_OFFER":
			content="Хотим предложить тебе место в составе. Ознакомься с условиями ниже."
			content+=preload("res://scripts/club_scout_vacancy.gd").letter(selected.get("terms"),false)
		"EXPIRY_REMINDER": content="Крайний срок ответа: %s включительно."%_last_day(selected) if int(selected.get("expires",0))>1 else "В письме не указана дата. Проверь действующие предложения."
		"TRIAL_CALENDAR":
			var terms: Dictionary=selected.get("terms",{})
			if int(terms.get("expires",0))<2: return "Просмотр принят. Дата окончания в письме не сохранена."
			content="Просмотр в клубе %s: три карты по %s включительно. Время каждой карты выбираешь сам."%[sender(ui,selected),Cal.date_text(int(terms["expires"])-1)]
		"CUP_LINEUP":
			var terms: Dictionary=selected.get("terms",{})
			if not terms.has_all(["opponent","cup","tier","edition","map","names","playing"]): return "Полные сведения о составе на эту карту не сохранились."
			var opponent:=preload("res://scripts/game_data.gd").club_display_name(str(terms.get("opponent","")))
			var names:=", ".join(PackedStringArray(terms.get("names",[])))
			content="%s · %s, выпуск №%d\n%s против %s · %s\n\nСтартовая пятёрка: %s.\n%s"%[str(terms.get("cup","")),str(terms.get("tier","")),int(terms.get("edition",0)),sender(ui,selected),opponent,str(terms.get("map","")),names,"Ты в составе на эту карту." if terms.get("playing",false) else "Тебя нет в составе на эту карту."]
		"CALENDAR_WEEK":
			var terms: Dictionary=selected.get("terms",{})
			if not terms.has_all(["first","last","count","faceit","aim"]): return "Полная сводка за неделю в письме не сохранилась."
			content="%s — %s. Записей в журнале матчей: %d. FACEIT: %d, дуэлей AIM: %d, остальных: %d.\n\nСводка учитывает только сохранённые к концу недели записи календаря."%[Cal.date_text(int(terms.get("first",1))),Cal.date_text(int(terms.get("last",1))),int(terms.get("count",0)),int(terms.get("faceit",0)),int(terms.get("aim",0)),int(terms.get("count",0))-int(terms.get("faceit",0))-int(terms.get("aim",0))]
		"MEDICAL_INJURY":
			var injury: Dictionary = selected.get("terms",{})
			if not injury.has_all(["end","leave_until"]): return "Травма игрока. Сроки восстановления в письме не сохранились."
			content = "%s. Полное восстановление: %s. Возвращение к игре: %s. Пока идёт восстановление, эффективность тренировок и игр снижена." % [Injuries.title(injury,ui.ui_language=="ru"),Cal.date_text(int(injury.get("end",selected["day"]))),Cal.date_text(int(injury.get("leave_until",selected["day"])))]
		"MEDICAL_RETURNED":
			var episode: Dictionary=selected.get("terms",{})
			content="Ограничение на участие в матчах и тренировках снято."
			if episode.has("end"): content+=" %s. Полное восстановление: %s."%[Injuries.title(episode,true),Cal.date_text(int(episode["end"]))]
		"MEDICAL_RECOVERED":
			var episode: Dictionary=selected.get("terms",{})
			content="Восстановление завершено. Эта травма больше не снижает эффективность."
			if episode.has("start"): content+="\n%s · с %s."%[Injuries.title(episode,true),Cal.date_text(int(episode["start"]))]
		"DM_ELITE_DROP":
			var reward: Dictionary = selected.get("terms",{})
			if not reward.has_all(["value","map","wear"]): return "Предмет зачислен в инвентарь при получении. Полные сведения о выдаче не сохранились."
			content = "Редкий подарок за реальную тренировку на CYBERSHOKE (%s): %s (%s). Стоимость на момент получения: $%d игровых денег. На момент выдачи предмет зачислен в инвентарь."%[str(reward.get("map","")),str(reward.get("name",selected.get("detail",""))),str(reward.get("wear","")),int(reward.get("value",0))]
		"DM_PRO_ONLINE":
			if str(selected.get("detail","")).is_empty() or str(selected.get("tag","")).is_empty(): return "Уведомление с DM. Данные сервера и состава не сохранились."
			content="На момент уведомления %s тренировались на %s. Открой CYBERSHOKE, чтобы проверить, кто сейчас на сервере."%[str(selected.get("detail","")),str(selected.get("tag",""))]
		"BIRTHDAY": content="Поздравляем! Тебе исполнилось %s."%str(selected["detail"])
		"FACEIT_ELO_REFUND":
			var terms: Dictionary = selected.get("terms", {})
			if not terms.has_all(["case","elo","account","matches"]): return "Возврат Elo. Полные сведения о возврате в письме не сохранились."
			content = "Жалоба №%d подтверждена. +%d Elo возвращено на аккаунт %s. Матчей с компенсацией: %d. Результаты матчей не изменены." % [int(terms.get("case", 0)), int(terms.get("elo", 0)), str(terms.get("account", "")), int(terms.get("matches", 0))]
		"SALARY":
			var net:=int(selected.get("terms",{}).get("net",selected.get("detail",0)))
			if net<=0: return "Сумма зарплаты в этом письме не сохранилась."
			content="Чистая зарплата за расчётный период: $%d. Деньги уже зачислены на баланс."%net
		"AIM_MONTHLY_RESULT":
			var terms := _aim_mail_terms(selected)
			if terms.is_empty():
				var legacy := "" if selected.get("detail")==null else str(selected["detail"])
				return legacy if not legacy.strip_edges().is_empty() else "Итоги месяца AIM HUB. Полные сведения в письме не сохранились."
			content = "%s: место #%d, %d Elo месяца, %d рейтинговых дуэлей. Приз: $%d. Новый месяц начинается с нуля; общий AIM Elo сохранён."%[Dates.month_title(int(terms["month"]),ui.ui_language),int(terms["rank"]),int(terms["elo"]),int(terms["played"]),int(terms["prize"])]
		"DM_MONTHLY_RESULT":
			var terms: Dictionary=selected.get("terms",{})
			if not terms.has_all(["month","rank","points","prize"]): return "Итоги сезона CYBERSHOKE. Полные сведения в письме не сохранились."
			content="%s: место #%d, %d очков. Начислено: $%d. Новый сезон начался; общая статистика DM сохранена."%[Dates.month_title(int(terms.get("month",1)),ui.ui_language),int(terms.get("rank",0)),int(terms.get("points",0)),int(terms.get("prize",0))]
		_:
			var detail := "" if selected.get("detail")==null else str(selected["detail"])
			if not detail.strip_edges().is_empty():
				return UISizes.event_text(detail,ui.ui_language)
			# DynamicCareer records phase changes and transfer decisions by subject
			# alone. Explain the rules, never infer past stats from today's career.
			match str(selected["subject"]):
				"BREAKTHROUGH":
					content="В карьере начался «Прорыв». Для него нужны мотивация от 72% и рейтинг не ниже 1,15 хотя бы в четырёх из пяти последних матчей.\n\nСкауты могут рассмотреть твою кандидатуру раньше, но это ещё не приглашение на просмотр."
				"CAREER CRISIS":
					content="В карьере начался кризис. Он наступает, если мотивация падает до 30% или ниже. Другая возможная причина: мотивация ниже 55% и рейтинг ниже 0,85 хотя бы в четырёх из пяти последних матчей."
				"TRANSFER REQUEST APPROVED": content="Клуб одобрил твой запрос на трансфер. Само по себе одобрение не означает переход в другой клуб."
				"TRANSFER REQUEST REJECTED": content="Клуб отклонил твой запрос на трансфер."
				"TRANSFER REQUEST EXPIRED": content="Срок действия твоего запроса на трансфер истёк."
				_:
					if selected.get("kind")=="CAREER": content="Подробности этого события в письме не сохранились."
	return content

static func _terms_preview(m: Dictionary) -> String:
	var terms: Dictionary=m.get("terms",{})
	match str(m.get("subject","")):
		"CONTRACT_OFFER":
			if terms.has("daily") and terms.has("duration"):
				if not terms.has("win_bonus"): return "$%d в день, срок %d дн."%[int(terms.daily),int(terms.duration)]
				return "$%d в день, бонус за победу $%d, срок %d дн."%[int(terms.daily),int(terms.get("win_bonus",0)),int(terms.duration)]
		"NETWORK_MIX":
			return "Рейтинг 5×5   ·   "+_mix_roster(terms)
		"DM_ELITE_DROP":
			if not terms.has("value"): return ""
			return "%s   ·   $%d   ·   Дроп зачислен"%[str(terms.get("name",m.get("detail",""))),int(terms.get("value",0))]
	return ""

static func preview(ui,m: Dictionary) -> String:
	var specific:=_terms_preview(m)
	if not specific.is_empty(): return specific
	return _body(ui,m).replace("\n"," ").replace("\r"," ").strip_edges()

static func _searchable(value: String) -> String:
	return value.strip_edges().to_lower().replace("ё","е")

static func _folder_name(value: String) -> String:
	if value=="PENDING": return "Ждут ответа"
	for spec in FOLDERS:
		if value==spec[0]: return str(spec[1])
	return "Входящие"

# An opportunity stops being actionable when day == expires. Match the
# home page and show the final playable day, never a day the player cannot use.
static func _last_day(m: Dictionary) -> String:
	return Cal.date_text(maxi(1,int(m.get("expires",0))-1))

static func _deadline(m: Dictionary,day: int) -> String:
	var expires := int(m.get("expires",0))
	if expires<=0: return "Ждёт ответа"
	if expires-day==1: return "Ответить сегодня"
	return "По "+_last_day(m).left(5)

static func _busy(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running

static func filtered(ui,messages: Array,search_index: Dictionary={}) -> Array:
	var result: Array=[]
	var query: String=_searchable(ui.mail_query)
	var category_index := clampi(int(ui.mail_category),0,CATEGORY_FILTERS.size()-1)
	var category := str(CATEGORY_FILTERS[category_index][0])
	var sort_mode: int=ui.mail_sort
	var priority := {}
	var words := query.split(" ",false)
	for m in messages:
		if not m is Dictionary: continue
		var waiting: bool=ui.mail_filter=="PENDING" and not Mail.opportunity(ui.career,m).is_empty()
		if not folder_matches(m,ui.mail_filter,waiting): continue
		var kind := letter_category(m)
		if not category.is_empty() and kind!=category: continue
		if not query.is_empty():
			# Build each localized search record at most once while this
			# mailbox is mounted. A fresh render discards the entire index.
			var id:=int(m.id)
			if not search_index.has(id):
				var fields:=PackedStringArray([
					sender(ui,m),subject(ui,m),_terms_preview(m),_body(ui,m),
					category_name(kind),_received(m),
					str(m.get("tag","")),str(m.get("sender","")),str(m.get("detail","")),
					str(m.get("terms",{}).get("recommended_name",""))
				])
				search_index[id]=_searchable(" ".join(fields))
			var haystack: String=search_index[id]
			var matches := true
			for word in words:
				if not haystack.contains(word):
					matches=false
					break
			if not matches: continue
		if sort_mode==3: priority[int(m["id"])]=not Mail.opportunity(ui.career,m).is_empty()
		result.append(m)
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if sort_mode==2 and bool(a.get("read",false))!=bool(b.get("read",false)):
			return not bool(a.get("read",false))
		if sort_mode==3:
			var aa := bool(priority.get(int(a["id"]),false))
			var bb := bool(priority.get(int(b["id"]),false))
			if aa!=bb: return aa
			if aa and int(a.get("expires",0))!=int(b.get("expires",0)):
				return int(a.get("expires",0))<int(b.get("expires",0))
		var ad := int(a.get("day",0))
		var bd := int(b.get("day",0))
		if ad!=bd: return ad<bd if sort_mode==1 else ad>bd
		var am:=int(a.get("minute",-1))
		var bm:=int(b.get("minute",-1))
		if am!=bm: return am<bm if sort_mode==1 else am>bm
		return int(a["id"])<int(b["id"]) if sort_mode==1 else int(a["id"])>int(b["id"])
	)
	return result

static func build(ui,parent: Control) -> void:
	Mail.sync(ui.career)
	var messages: Array=Mail.state(ui.career).messages
	var selected:=Mail.find(ui.career,ui.mail_selected)
	if selected.is_empty(): ui.mail_selected=0
	var reading:=not selected.is_empty()
	if not reading and ui.has_meta("mail_read_order"): ui.remove_meta("mail_read_order")
	var size:=UISizes.workspace_size(ui)
	var wide:=size.x>=1480.0
	var compact:=size.x<1110.0
	var counts:={"PENDING":0}
	var waiting: Array=[]
	var reward_id:=0
	for spec in FOLDERS: counts[spec[0]]=0
	for m in ([] if reading else messages):
		if not m is Dictionary: continue
		for spec in FOLDERS:
			if folder_matches(m,spec[0]): counts[spec[0]]+=1
		if not bool(m.get("archived",false)):
			if not Mail.opportunity(ui.career,m).is_empty(): waiting.append(m)
			if reward_id==0 and Mail.requires_open(m): reward_id=int(m.id)
	waiting.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return int(a.get("expires",0))<int(b.get("expires",0)))
	counts.PENDING=waiting.size()

	var bar:=_row(_panel(parent,paint(BG,0,9,3 if size.y<750 else 10)),16)
	bar.name="MailToolbar"
	var brand:=_row(bar,11)
	brand.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	brand.custom_minimum_size.x=246 if wide else 131
	_image(brand,Art.icon("brand",BRICK,45),45)
	_text(brand,"Почта",28,INK,true).name="MailPageTitle"
	var search: LineEdit
	var adjacent: Array=[]
	if reading:
		adjacent=_reader_nav(ui,bar,messages,selected,compact)
	else:
		var frame:=_panel(bar,paint(RAISED,30,17,5))
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var search_row:=_row(frame,14)
		_image(search_row,Art.icon("search",MUTED,24),24)
		search=LineEdit.new()
		search.name="MailSearch"
		search.placeholder_text="Поиск по отправителю, теме и тексту"
		search.accessibility_name=search.placeholder_text
		search.text=ui.mail_query
		search.clear_button_enabled=true
		search.max_length=120
		search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		search.custom_minimum_size.y=42
		search.add_theme_font_size_override("font_size",17)
		search.add_theme_color_override("font_placeholder_color",DIM)
		search.add_theme_color_override("font_color",INK)
		search.add_theme_color_override("caret_color",BRICK)
		search.add_theme_color_override("selection_color",BRICK_SOFT)
		for state in ["normal","focus","read_only"]: search.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		search_row.add_child(search)
		search.focus_entered.connect(func(): frame.add_theme_stylebox_override("panel",paint(RAISED,30,17,5,BRICK)))
		search.focus_exited.connect(func(): frame.add_theme_stylebox_override("panel",paint(RAISED,30,17,5)))
		if wide:
			var gap:=Control.new()
			gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			gap.size_flags_stretch_ratio=0.36
			bar.add_child(gap)
		if counts.PENDING>0 and not compact:
			var jump:=_button(bar,"Ждут ответа  ·  %d"%counts.PENDING,"MailFilter_PENDING",Callable(ui,"_mail_filter").bind("PENDING"),"clock",false,AMBER)
			jump.add_theme_stylebox_override("normal",paint(Color("#59432e") if ui.mail_filter=="PENDING" else Color("#433526"),22,18,8))
			jump.tooltip_text="Показать письма, на которые ещё можно ответить"
	if not compact:
		_rule(bar,true)
		var account:=_row(bar,10)
		account.size_flags_horizontal=Control.SIZE_SHRINK_END
		account.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var names:=_column(account,1)
		names.custom_minimum_size.x=150
		var user_name:=_fit(_text(names,str(ui.career.get("player_name","Игрок")),17,INK,true))
		user_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_text(names,"Личная почта",14,DIM).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_image(account,ClubArt.account_avatar(ui.career,"you"),42)
	var box:=_column(parent,10)
	box.name="PlayerMailbox"
	box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if not ui.mail_notice.is_empty():
		var notice:=_panel(box,paint(RAISED,9,16,10))
		_text(notice,ui.mail_notice,16,AMBER,true,true).name="MailNotice"
	if reading:
		letter_view(ui,box,selected,size,adjacent)
		return

	var workspace:=_box(box,wide,16 if wide else 10)
	workspace.name="MailWorkspace"
	workspace.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_folders(ui,workspace,counts,waiting,wide,compact,size)
	var card:=_panel(workspace,paint(PAPER,18))
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var list:=_column(card,0)
	list.name="MailList"
	var tools:=_row(_panel(list,paint(Color.TRANSPARENT,0,14 if compact else 20,6 if compact else 10)),8 if compact else 12)
	if not compact: _text(tools,_folder_name(ui.mail_filter),21,INK,true)
	var count:=_text(tools,"",15,MUTED,true)
	count.name="MailResultCount"
	count.visible=not compact and size.x>=1170
	var busy:=_busy(ui)
	var gift: Button
	if reward_id>0 and size.x>=1750 and ui.mail_filter in ["ALL","UNREAD"]:
		gift=_button(tools,"Подарок ELITE","MailOpenReward",_open_one.bind(ui,reward_id),"reward",false,MINT)
		gift.add_theme_stylebox_override("normal",paint(Color("#2e3b32"),20,14,7))
		gift.disabled=busy
		UISizes.set_button_hint(gift,ui._t("Finish the current activity first."),"Открыть непрочитанное письмо с наградой")
	var filler:=Control.new()
	filler.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tools.add_child(filler)
	var category:=_picker(tools,"MailCategory",CATEGORY_FILTERS.map(func(entry):return entry[1]),ui.mail_category,"filter",176)
	var sort:=_picker(tools,"MailSort",SORT_LABELS,ui.mail_sort,"sort",292)
	_rule(tools,true)
	# Reserve the page controls even for three-digit counts, long folder
	# names, and a live query in a narrow workspace.
	var dense_toolbar:=size.x-(271.0 if wide else 0.0)<1300.0
	var read:=_button(tools,"" if dense_toolbar else "Прочитать все","MailReadAll",Callable(ui,"_mail_read_all"),"read",false,MUTED,true)
	read.accessibility_name="Отметить все входящие как прочитанные"
	read.disabled=Mail.bulk_unread(ui.career)==0 or busy
	var reason: String=ui._t("Finish the current activity first.") if busy else "Нет новых писем." if reward_id==0 else "Подарки отмечаются прочитанными только при открытии."
	UISizes.set_button_hint(read,reason,read.accessibility_name+("\nПисьмо с подарком нужно открыть отдельно." if reward_id>0 and not read.disabled else ""))
	var pages:=_row(tools,6)
	pages.name="MailPagination"
	pages.size_flags_horizontal=Control.SIZE_SHRINK_END
	_rule(list)
	var results:=_column(list,0)
	results.name="MailResults"
	results.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var search_index: Dictionary={}
	var update:=func():
		if is_instance_valid(gift): gift.visible=ui.mail_query.strip_edges().is_empty() and ui.mail_category==0
		_render_results(ui,results,count,pages,messages,size,search_index)
	update.call()
	search.text_changed.connect(func(value: String):
		ui.mail_query=value
		ui.mail_page=0
		update.call())
	# Enter from the search box focuses, but never silently reads a letter.
	search.text_submitted.connect(func(_value: String):
		var first:=results.find_child("MailOpen_*",true,false) as Button
		if is_instance_valid(first) and not first.disabled: first.grab_focus())
	category.item_selected.connect(func(index: int):
		ui.mail_category=index
		ui.mail_page=0
		update.call())
	sort.item_selected.connect(func(index: int):
		ui.mail_sort=index
		ui.mail_page=0
		update.call())

static func _picker(parent: Control,id: String,options: Array,index: int,icon: String,width: int) -> OptionButton:
	var picker:=OptionButton.new()
	picker.name=id
	picker.fit_to_longest_item=false
	picker.accessibility_name="Тип письма" if id=="MailCategory" else "Порядок писем"
	for option in options:
		picker.add_icon_item(Art.icon(icon,MUTED,20),str(option))
	picker.select(clampi(index,0,options.size()-1))
	_style(picker,false,MUTED)
	picker.custom_minimum_size.x=width
	parent.add_child(picker)
	return picker

static func _folders(ui,parent: Control,counts: Dictionary,waiting: Array,wide: bool,compact: bool,size: Vector2) -> void:
	var nav: BoxContainer=_box(parent,not wide,4)
	nav.name="MailFolders"
	nav.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if wide else Control.SIZE_EXPAND_FILL
	if wide: nav.custom_minimum_size.x=255
	var specs:=FOLDERS.duplicate()
	if compact and (counts.PENDING>0 or ui.mail_filter=="PENDING"): specs.insert(2,["PENDING","Ждут ответа","clock"])
	for entry in specs:
		var key:=str(entry[0])
		var active: bool=ui.mail_filter==key
		var tone:=BRICK if active else INK if counts[key]>0 else DIM
		var item:=_panel(nav,paint(BRICK_SOFT if active else Color.TRANSPARENT,24))
		item.custom_minimum_size.y=51 if wide else 43
		if not wide: item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var content:=_row(_panel(item,paint(Color.TRANSPARENT,0,16 if wide else 9,4)),12 if wide else 8)
		if not compact: _image(content,Art.icon(entry[2],tone),22)
		var label:=_text(content,entry[1],17 if wide else 15,tone,active)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_text(content,str(counts[key]),15,tone,active or key=="UNREAD")
		var hit:=_hit_area(item,"MailFilter_"+key,Callable(ui,"_mail_filter").bind(key),"%s: %d"%[entry[1],counts[key]],false,24)
		hit.accessibility_name=("%s: %d"%[entry[1],counts[key]])+(" · выбрана" if active else "")
	if not wide or waiting.is_empty() or size.y<550.0: return
	var soon: Dictionary=waiting.front()
	var note:=_column(_panel(nav,paint(Color.TRANSPARENT,0,16,20)),12)
	_rule(note)
	_text(note,"Ближайший срок ответа",14,DIM,true)
	var tile:=_panel(note,paint(PAPER,12))
	var copy:=_column(_panel(tile,paint(Color.TRANSPARENT,0,14,14)),8)
	var author:=_row(copy,8)
	var tint:=sender_tint(soon)
	_sender_face(ui,author,soon,32,tint)
	_fit(_text(author,sender(ui,soon),16,tint,true))
	_text(copy,subject(ui,soon),15,MUTED,false,true)
	var time:=_row(copy,6)
	_image(time,Art.icon("clock",AMBER,19),19)
	_text(time,"По "+_last_day(soon),15,AMBER,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_image(time,Art.icon("open",AMBER,18),18)
	_hit_area(tile,"MailClosestDeadline",_open_one.bind(ui,int(soon.id)),"Открыть письмо от "+sender(ui,soon),_busy(ui),12)

static func _reset_search(ui) -> void:
	ui.mail_query=""
	ui.mail_category=0
	ui.mail_page=0
	ui._mail_refresh()

static func _clear(control: Control) -> void:
	for child in control.get_children():
		control.remove_child(child)
		child.queue_free()

static func _render_results(ui,parent: VBoxContainer,count: Label,tools: HBoxContainer,messages: Array,size: Vector2,search_index: Dictionary) -> void:
	_clear(parent)
	_clear(tools)
	var found:=filtered(ui,messages,search_index)
	var searching: bool=not ui.mail_query.strip_edges().is_empty() or ui.mail_category!=0
	count.text="Найдено: %d"%found.size() if searching else str(found.size())
	var pages:=maxi(1,ceili(float(found.size())/PAGE_SIZE))
	ui.mail_page=clampi(ui.mail_page,0,pages-1)
	var start:=int(ui.mail_page)*PAGE_SIZE
	var end:=mini(start+PAGE_SIZE,found.size())
	tools.visible=pages>1
	if pages>1:
		_rule(tools,true)
		_text(tools,"%d–%d из %d"%[start+1,end,found.size()],15,MUTED)
		for step in [-1,1]:
			var back: bool=step<0
			var turn:=_button(tools,"","MailPrev" if back else "MailNext",Callable(ui,"_mail_page").bind(step),"prev" if back else "next",false,MUTED,true)
			turn.disabled=ui.mail_page==0 if back else ui.mail_page==pages-1
			turn.accessibility_name="Предыдущая страница" if back else "Следующая страница"
			UISizes.set_button_hint(turn,"Первая страница" if back else "Последняя страница",turn.accessibility_name)
	var scroll:=_scroll(parent,"MailListScroll")
	_remember_scroll(ui,scroll)
	var rows:=_column(scroll,0)
	if found.is_empty():
		rows.size_flags_vertical=Control.SIZE_EXPAND_FILL
		_empty(ui,rows,size)
		return
	var order:=PackedInt64Array()
	for m in found: order.append(int(m.id))
	var first_letter: bool=messages.size()==1 and found[0].get("subject","")=="WELCOME_MAIL" and ui.mail_filter=="ALL" and not searching
	var line_height:=clampi(floori((size.y-140.0)/PAGE_SIZE),47,74)
	for i in range(start,end):
		var message: Dictionary=found[i]
		var open:=_read.bind(ui,int(message.id),order)
		if first_letter:
			_welcome(ui,rows,message,open,size)
		else:
			_letter_row(ui,rows,message,open,size.x,line_height)


static func _empty(ui,parent: Control,size: Vector2) -> void:
	var holder:=CenterContainer.new()
	holder.name="MailEmptyState"
	holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(holder)
	var copy:=_column(holder,12)
	copy.custom_minimum_size.x=minf(480,size.x-60)
	var art:=Art.new()
	art.custom_minimum_size.y=175 if size.y>730 else 104
	copy.add_child(art)
	var searching: bool=not ui.mail_query.strip_edges().is_empty() or ui.mail_category!=0
	var titles:={"UNREAD":"Всё прочитано","OFFERS":"Предложений пока нет","NETWORK":"Нет приглашений","PENDING":"Все письма разобраны","ARCHIVE":"Архив пуст"}
	var notes:={"UNREAD":"Новые письма будут отмечены точкой.","OFFERS":"Здесь появятся приглашения на просмотр и предложения контрактов.","NETWORK":"Здесь появятся знакомства по рекомендации и приглашения в миксы.","PENDING":"Сейчас ни одно письмо не требует ответа.","ARCHIVE":"Сюда можно перенести прочитанные письма и вернуть их во входящие в любой момент."}
	var heading:=_text(copy,"Ничего не найдено" if searching else str(titles.get(ui.mail_filter,"Входящие пусты")),24,INK,true)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var hint:=_text(copy,"Попробуй другую тему, имя отправителя или тип письма." if searching else str(notes.get(ui.mail_filter,"Приглашения, новости и награды карьеры появятся здесь.")),16,MUTED,false,true)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if searching:
		var reset:=_button(copy,"Сбросить поиск","MailClearSearch",_reset_search.bind(ui),"close",false,BRICK)
		reset.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	elif ui.mail_filter!="ALL":
		var back:=_button(copy,"Ко входящим","MailEmptyBack",Callable(ui,"_mail_filter").bind("ALL"),"back",false,BRICK)
		back.size_flags_horizontal=Control.SIZE_SHRINK_CENTER

static func _welcome(ui,rows: Control,m: Dictionary,open: Callable,size: Vector2) -> void:
	# A fresh career normally has a single welcome letter.
	rows.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var holder:=CenterContainer.new()
	holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rows.add_child(holder)
	var tile:=_panel(holder,paint(PAPER,18))
	tile.custom_minimum_size.x=minf(size.x-(340.0 if size.x>=1480.0 else 80.0),1120.0)
	var body:=_row(_panel(tile,paint(Color.TRANSPARENT,0,14,12)),34)
	var copy:=_column(body,14)
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var sender_row:=_row(copy,12)
	var fresh:=not bool(m.get("read",false))
	_chip(sender_row,"Новое" if fresh else "Прочитано",BRICK if fresh else MUTED)
	_text(sender_row,sender(ui,m),16,sender_tint(m),true)
	_text(sender_row,Cal.date_text(int(m.day)),15,DIM)
	_text(copy,subject(ui,m),31,INK,true,true)
	_text(copy,"Здесь будут приглашения на просмотр, контракты клубов и сообщения от игроков.",17,MUTED,false,true)
	var link:=_chip(copy,"Открыть письмо   →",BRICK,true)
	link.add_theme_stylebox_override("normal",paint(BRICK,11,18,12))
	link.add_theme_font_size_override("font_size",16)
	if size.x>=1110 and size.y>470:
		var art:=Art.new()
		art.custom_minimum_size=Vector2(clampf(size.x*0.22,260,400),245)
		body.add_child(art)
	_hit_area(tile,"MailOpen_"+str(m.id),open,subject(ui,m),_busy(ui),18)

static func _received(m: Dictionary) -> String:
	var date:=Cal.date_text(int(m.get("day",1)))
	var minute:=int(m.get("minute",-1))
	return date+", "+Cal.clock_text(minute) if minute>=0 and minute<1440 else date

static func _letter_row(ui,rows: Control,m: Dictionary,open: Callable,width: float,height: int) -> void:
	var fresh:=not bool(m.get("read",false))
	var id:=str(m.id)
	var small:=width<1110
	var medium:=width<1570
	var active:=Mail.opportunity(ui.career,m)
	var muted:=MUTED if fresh else DIM
	var ink:=INK if fresh else MUTED
	var tint:=sender_tint(m)
	var style:=paint(PAPER.lerp(tint,0.105 if fresh else 0.035))
	style.border_width_bottom=1
	style.border_color=Color("#3a3531")
	var tile:=_panel(rows,style)
	tile.name="MailRow_"+id
	tile.custom_minimum_size.y=68 if small else height
	var line:=_row(_panel(tile,paint(Color.TRANSPARENT,0,18,4)),12 if medium else 17)
	var indicator:=_panel(line,paint(BRICK if fresh else Color.TRANSPARENT,5))
	indicator.custom_minimum_size=Vector2(9,9)
	indicator.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if fresh: indicator.name="MailUnread_"+id
	_sender_face(ui,line,m,37 if height<58 else 42,tint)
	var words: Control=line
	if small:
		words=_column(line,4)
		words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var author:=sender(ui,m).replace("\n"," ").replace("\r"," ")
	var label:=_text(words,author,18 if fresh else 17,tint,fresh)
	_fit(label,0 if small else 214 if medium else 255,small)
	var item:=_row(words,12)
	var title:=subject(ui,m).replace("\n"," ").replace("\r"," ")
	var topic:=_fit(_text(item,title,UISizes.FONT_BODY,ink,fresh))
	var hint:=preview(ui,m)
	if not small and not hint.is_empty() and hint!=title:
		var natural:=topic.get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,topic.get_theme_font_size("font_size")).x
		topic.custom_minimum_size.x=clampf(ceilf(natural)+3,44,292 if medium else 426)
		topic.size_flags_horizontal=Control.SIZE_FILL
		_fit(_text(item,"·   "+hint,16,muted))
	if not active.is_empty():
		var until:=_deadline(m,int(ui.career.get("day",1)))
		_chip(line,until,BRICK if int(m.expires)-int(ui.career.get("day",1))<=1 else AMBER).name="MailDeadline_"+id
	elif Mail.requires_open(m):
		_chip(line,"Награда",MINT)
	else:
		var state:=status_text(ui,m,active)
		if not state.is_empty() and not small: _chip(line,state,status_tint(state))
	var date:=Cal.date_text(int(m.get("day",1)))
	var stamp:=_received(m)
	var current:=int(m.get("day",1))==int(ui.career.get("day",1))
	var received:=_text(line,(Cal.clock_text(int(m.minute)) if stamp!=date else "Сегодня") if current else date,16,BRICK if fresh else DIM,fresh)
	received.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	received.custom_minimum_size.x=105
	var description := "%s%s   ·   %s\n%s"%["Новое   ·   " if fresh else "",author,stamp,title]
	if not hint.is_empty(): description+="\n"+hint.left(260)
	if not active.is_empty(): description+="\nПоследний день для ответа: "+_last_day(m)
	var link:=_hit_area(tile,"MailOpen_"+id,open,description,_busy(ui))
	UISizes.set_button_hint(link,ui._t("Finish the current activity first."),description)

# Capture the current filtered order before _mail_open marks a message read.
# This keeps next/previous stable in Unread even after rows drop out or reorder.
static func _read(ui,id: int,order: PackedInt64Array) -> void:
	if _busy(ui): return
	ui.set_meta("mail_read_order",order)
	ui._mail_open(id)

static func _open_one(ui,id: int) -> void:
	if _busy(ui): return
	var order:=PackedInt64Array()
	for m in filtered(ui,Mail.state(ui.career).messages): order.append(int(m.id))
	if not order.has(id): order=PackedInt64Array([id])
	_read(ui,id,order)

static func _step(ui,id: int,index: int) -> void:
	if _busy(ui) or Mail.find(ui.career,id).is_empty(): return
	ui.mail_page=floori(float(index)/PAGE_SIZE)
	ui._mail_open(id)

static func _reader_nav(ui,bar: Control,messages: Array,selected: Dictionary,compact: bool) -> Array:
	var back:=_button(bar,"К письмам" if compact else _folder_name(ui.mail_filter),"MailClose",Callable(ui,"_mail_open").bind(0),"back")
	back.tooltip_text="К письмам: "+_folder_name(ui.mail_filter)
	var edge:=Control.new()
	edge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(edge)
	var valid:={}
	for m in messages:
		if m is Dictionary: valid[int(m.id)]=m
	var order:=PackedInt64Array()
	for id in ui.get_meta("mail_read_order",PackedInt64Array()):
		if valid.has(id): order.append(id)
	# Home and LINK can open an exact letter without going through a row.
	# In that case recover a sensible order only from the current filters.
	if not order.has(int(selected.id)):
		order.clear()
		for letter in filtered(ui,messages): order.append(int(letter.id))
		if order.has(int(selected.id)): ui.set_meta("mail_read_order",order)
	var pos:=order.find(int(selected.id))
	var adjacent: Array=[]
	if pos<0 or order.size()<2: return adjacent
	_text(bar,"%d из %d"%[pos+1,order.size()],16,MUTED)
	for delta in [-1,1]:
		var next:=pos+int(delta)
		var prev: bool=delta<0
		var exists:=next>=0 and next<order.size()
		var cb:=_step.bind(ui,order[next] if exists else 0,next)
		var link:=_button(bar,"","MailDetailPrevious" if prev else "MailDetailNext",cb,"prev" if prev else "next")
		link.disabled=not exists or _busy(ui)
		link.accessibility_name="Предыдущее письмо" if prev else "Следующее письмо"
		var note: String=ui._t("Finish the current activity first.") if _busy(ui) else "Первое письмо" if prev else "Последнее письмо"
		if exists:
			var item: Dictionary=valid[order[next]]
			adjacent.append({"letter":item,"index":next,"prev":prev})
			link.tooltip_text="%s: %s"%[sender(ui,item),subject(ui,item)]
		UISizes.set_button_hint(link,note,link.tooltip_text)
	return adjacent

static func letter_view(ui,box: VBoxContainer,m: Dictionary,size: Vector2,adjacent: Array) -> void:
	var scroll:=_scroll(box,"MailReaderScroll")
	_remember_scroll(ui,scroll)
	var frame:=_panel(scroll,paint(Color.TRANSPARENT,0,maxi(0,roundi((size.x-1620.0)*0.5)),0))
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var detail:=_column(frame,18)
	detail.name="MailDetail"
	var columns:=size.x>=1010
	var body:=_box(detail,columns,14)
	var category:=letter_category(m)
	var active:=Mail.opportunity(ui.career,m)
	var tint:=sender_tint(m)
	var kind:=str(m["kind"])
	var compact:=size.y<740
	var paper:=_panel(body,paint(PAPER,18,24 if compact else 36,22 if compact else 32))
	paper.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	paper.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var letter:=_column(paper,18 if compact else 24)
	var narrow_aim := str(m.subject)=="AIM_MONTHLY_RESULT" and size.x<420.0
	var line:=_box(letter,not narrow_aim,6 if narrow_aim else 12)
	_chip(line,category_name(category),tint)
	if bool(m.get("archived",false)): _chip(line,"В архиве",MUTED)
	var date:=_text(line,"Получено: "+_received(m),16,MUTED,false,narrow_aim)
	date.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	date.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if narrow_aim else HORIZONTAL_ALIGNMENT_RIGHT
	_text(letter,subject(ui,m),27 if compact else 32,INK,true,true).name="MailSubject"
	var header:=_row(letter,14)
	_sender_face(ui,header,m,54,tint)
	var names:=_column(header,3)
	var saved: Dictionary=m.get("terms",{})
	var sender_id:=str(m.get("tag","")) if kind=="INTRO" else _mix_sender(ui,saved) if kind=="MIX" else ""
	if not sender_id.is_empty():
		var profile: Button=ui._nickname_button(sender_id,sender(ui,m),18,tint)
		profile.add_theme_color_override("font_hover_color",BRICK)
		profile.add_theme_font_override("font",BOLD)
		profile.disabled=profile.disabled or _busy(ui)
		names.add_child(profile)
	else:
		_text(names,sender(ui,m),18,tint,true,true)
	_text(names,"Кому: "+str(ui.career.get("player_name","Игрок")),15,MUTED,false,true)
	_rule(letter)
	var monthly := _aim_mail_terms(m)
	if not monthly.is_empty():
		var rail_width := clampf(size.x*0.26,350.0,438.0)+14.0 if columns else 0.0
		var width := minf(size.x,1620.0)-rail_width-(48.0 if compact else 72.0)-32.0
		_aim_mail_card(ui,letter,monthly,width,tint)
	else:
		var content:=_body(ui,m)
		if str(m.subject)=="WELCOME_MAIL" and size.x>1200:
			var welcome:=_row(letter)
			var intro:=_text(welcome,content,19,INK,false,true)
			intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var art:=Art.new()
			art.custom_minimum_size=Vector2(250,156)
			welcome.add_child(art)
		else:
			var text:=_text(letter,content if not content.is_empty() else "Письмо без текста.",18,INK,false,true)
			text.add_theme_constant_override("line_spacing",8)
			if str(m.subject)=="AIM_MONTHLY_RESULT": text.name = "MailAimMonthlyLegacyText"
	var review: Dictionary={}
	if kind=="MIX" and not active.is_empty():
		review=_mix_review(ui,active)
		_mix_sheet(ui,letter,saved,review)
	if kind=="OFFER":
		_contract(letter,active if not active.is_empty() else saved,compact)
		if is_connection(m):
			_text(letter,"Рекомендовал: "+str(saved.get("recommended_name","—")),16,MUTED,false,true).name="MailReferralCredit"
	var rail:=_column(body,14)
	rail.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	if columns:
		rail.custom_minimum_size.x=clampf(size.x*0.26,350,438)
		rail.size_flags_horizontal=Control.SIZE_SHRINK_END
	var aside:=_panel(rail,paint(PAPER,18,24,24))
	var actions:=_column(aside,14)
	var status:=status_text(ui,m,active)
	var head:=_row(actions)
	_text(head,"Действия" if not active.is_empty() else "О письме",19,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not status.is_empty(): _chip(head,status,status_tint(status))
	_rule(actions)
	var expiry:=int(m.get("expires",0))
	if expiry>1:
		var remaining:=expiry-int(ui.career["day"])
		var deadline:="Последний день для ответа\n"+_last_day(m)
		if kind=="MIX":
			deadline="До %s, 00:00\nПо %s включительно · игровое время"%[Cal.date_text(expiry),_last_day(m)]
		elif not active.is_empty() and remaining<=2:
			deadline+="   ·   "+("сегодня" if remaining==1 else "завтра")
		var limit:=_row(actions,10)
		var urgent:=not active.is_empty() and remaining<=1
		_image(limit,Art.icon("clock",BRICK if urgent else AMBER),22)
		var time:=_text(limit,deadline,16,BRICK if urgent else INK,true,true)
		time.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		time.name="MailExpiryDetail"
	if active.is_empty():
		if m.has("read_minute") and int(m.read_minute)>=0:
			var stamp:=int(m.read_minute)
			_text(actions,"Прочитано: %s, %s"%[Cal.date_text(1+floori(float(stamp)/1440.0)),Cal.clock_text(stamp%1440)],16,MUTED,false,true)
	_actions(ui,actions,m,active,review)
	if columns and size.y>=740 and not adjacent.is_empty():
		_adjacent_cards(ui,rail,adjacent)

# The same neighbors as the toolbar arrows, with enough context to choose
# the next message without leaving the letter or losing the search.
static func _adjacent_cards(ui,parent: Control,items: Array) -> void:
	var cards:=_column(_panel(parent,paint(PAPER,18,16,14)),5)
	for link in items:
		var message: Dictionary=link.letter
		var tile:=_panel(cards,paint(Color.TRANSPARENT,10))
		var content:=_row(_panel(tile,paint(Color.TRANSPARENT,0,9,10)),12)
		var tint:=sender_tint(message)
		_sender_face(ui,content,message,36,tint)
		var copy:=_column(content,4)
		_text(copy,"Предыдущее" if link.prev else "Следующее",14,DIM)
		_fit(_text(copy,sender(ui,message),16,tint,true))
		_fit(_text(copy,subject(ui,message),15,MUTED))
		_image(content,Art.icon("open",MUTED),20)
		var title:="%s: %s"%[sender(ui,message),subject(ui,message)]
		var click:=_hit_area(tile,"MailAdjacent_"+str(message.id),_step.bind(ui,int(message.id),int(link.index)),title,_busy(ui),10)
		UISizes.set_button_hint(click,ui._t("Finish the current activity first."),title)

static func _contract(parent: Control,terms: Dictionary,compact: bool) -> void:
	var sheet:=_panel(parent,paint(RAISED,14,18,16))
	sheet.name="MailContract"
	var stack:=_column(sheet,13)
	_text(stack,"Условия контракта",17,MUTED,true)
	var line:=_row(stack,20)
	var items:=[["daily","Зарплата в день","$%d"],["win_bonus","Бонус за победу","$%d"],["duration","Срок","%d дн."]]
	for entry in items:
		var key:=str(entry[0])
		if key!="daily": _rule(line,true)
		var column:=_column(line,4)
		var value:=str(entry[2])%int(terms[key]) if terms.has(key) else "—"
		_text(column,value,22 if compact else 27,AMBER if key!="duration" else INK,true)
		_text(column,entry[1],15,MUTED,false,true)

static func _mix_roster(terms: Dictionary) -> String:
	var names: Variant=terms.get("names",[])
	if not names is Array or names.size()!=2: return "Состав не сохранился"
	if not names[0] is String or not names[1] is String or names[0].is_empty() or names[1].is_empty(): return "Состав не сохранился"
	return "%s + %s"%[names[0],names[1]]

static func _mix_sender(ui,terms: Dictionary) -> String:
	var member:=Network.mix_member(ui.career,terms,0)
	var id:=str(member.get("id",""))
	return id if id==terms.get("sponsor","") else ""

static func mix_gate(ui) -> String:
	if ui.close_requested or ui.closing_career: return "Сейчас идёт сохранение карьеры."
	if ui.match_busy or ui.room_open or ui.role_selecting or not ui.pending_lobby.is_empty() or ui.room_simulator!=null:
		return "Сначала заверши текущий поиск или матч."
	if ui.dm_waiting: return "Сначала выйди из очереди CYBERSHOKE."
	if ui.planner_running or ui.activity_busy: return "Сначала заверши текущее занятие."
	if not ui.party_ids.is_empty() or not ui.npc_party_host.is_empty():
		return "Твоя пати уже заполнена (3/3). Чтобы принять приглашение, выйди из неё." if ui.party_ids.size()>=Rules.PARTY_LIMIT else "В трио осталось одно место. Сначала выйди из своей пати."
	if not ui._faceit_can_resume() or not Network._mix_primary(ui.career):
		return "Войди в основной аккаунт FACEIT и вернись к этому письму."
	return ""

static func _mix_review(ui,active: Dictionary) -> Dictionary:
	var gate:=mix_gate(ui)
	if not gate.is_empty(): return {"reason":gate}
	var info: Dictionary={}
	var code:=Network.mix_reason(ui.career,active,info)
	if not code.is_empty() and info.get("reason")==code: info["reason"]=ui._t(code)
	if code.is_empty():
		var wait:=Cal.reason(ui.career,"FACEIT",false,-1,true,false)
		if not wait.is_empty(): info["wait"]=ui._t(wait)
	return info

static func _mix_sheet(ui,parent: Control,saved: Dictionary,info: Dictionary) -> void:
	var panel:=_column(_panel(parent,paint(RAISED,14,18,16)),10)
	panel.name="MailTrio"
	_text(panel,"FACEIT   /   Рейтинг 5×5   ·   Трио",17,INK,true,true)
	var rows: Array=info.get("rows",[])
	if rows.size()==2:
		var minute:=int(ui.career.get("calendar",{}).get("minute",-1))
		if minute>=0: _text(panel,"Проверено: %s, %s"%[Cal.date_text(int(ui.career["day"])),Cal.clock_text(minute)],15,MUTED,false,true)
		_text(panel,"Ты   ·   капитан",16,MINT,true,true)
		for p in rows:
			_rule(panel)
			var line:=_row(panel)
			_fit(_text(line,str(p.name),16,INK,true))
			if int(p.elo)>=0: _text(line,"%d ELO"%int(p.elo),15,MUTED)
			var note:=str(p.note)
			_text(panel,"Доступен" if note.is_empty() else note,15,MINT if note.is_empty() else AMBER,false,true)
	else:
		_text(panel,"Ты   ·   капитан\n"+_mix_roster(saved),16,INK,true,true)
	_rule(panel)
	_text(panel,"Место не забронировано. Оба напарника должны быть свободны одновременно. Если они заняты, продолжи игровое время и проверь ещё раз.",15,MUTED,false,true)
	if info.has("wait"):
		_text(panel,"Пати собрать можно. Поиск пока недоступен: "+str(info.wait),15,AMBER,false,true)

static func _mix_tools(ui,actions: Control,selected: Dictionary,reason: String) -> void:
	var locked: bool=_busy(ui) or ui.dm_waiting or ui.role_selecting or ui.room_open or ui.close_requested or ui.closing_career
	if not locked:
		if not ui.party_ids.is_empty() or not ui.npc_party_host.is_empty():
			_button(actions,"Открыть мою пати","MailTrioParty",Callable(ui,"_open_faceit_social").bind("LFG"),"open")
		elif not ui._faceit_can_resume() or not Network._mix_primary(ui.career):
			_button(actions,"Аккаунты FACEIT","MailTrioLogin",Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),"open")
	if reason.is_empty():
		_text(actions,"Состав доступен. Поиск не запустится автоматически.",15,MINT,false,true)
	var check:=_button(actions,"Проверить сейчас","MailTrioRefresh",Callable(ui,"_mail_action").bind("check",int(selected.id)),"clock")
	check.disabled=locked
	UISizes.set_button_hint(check,"Сначала заверши текущее занятие.","Обновить статус напарников без перемотки времени.")

static func _actions(ui,actions: Control,selected: Dictionary,active: Dictionary,review: Dictionary={}) -> void:
	var busy:=_busy(ui)
	var busy_reason: String=ui._t("Finish the current activity first.")
	if not active.is_empty():
		var titles := {"TRIAL":"Принять приглашение","OFFER":"Подписать контракт","INTRO":"Принять заявку","MIX":"Вступить в пати"}
		var accept:=_button(actions,str(titles[selected["kind"]]),"MailAccept",Callable(ui,"_mail_action").bind("accept",int(selected["id"])),"check",true)
		accept.custom_minimum_size.y=50
		var p: Dictionary=ui.career.get("pro_career",{})
		var reason := ""
		match str(selected["kind"]):
			"TRIAL":
				if not p.get("trial",{}).is_empty(): reason="Уже идёт просмотр"
				else: reason=preload("res://scripts/club_scout_vacancy.gd").reply_block(ui.career,active)
			"OFFER":
				if not p.get("loan",{}).is_empty(): reason="Действует аренда"
				else: reason=preload("res://scripts/club_scout_vacancy.gd").reply_block(ui.career,active)
			"INTRO":
				reason="Войди в основной аккаунт FACEIT" if Accounts.active_id(ui.career)!="main" or not Accounts.signed_in(ui.career) else ui._t(Rules.friend_accept_reason(ui.career,str(selected["tag"])))
			"MIX":
				if review.is_empty(): review=_mix_review(ui,active)
				reason=str(review.get("reason",""))
				if busy and not reason.is_empty(): busy_reason=reason
		accept.disabled=busy or not reason.is_empty()
		UISizes.set_button_hint(accept,busy_reason if busy else reason)
		if busy or not reason.is_empty():
			_text(actions,busy_reason if busy else reason,15,AMBER,false,true)
		if selected.kind=="MIX": _mix_tools(ui,actions,selected,reason)
		var decline:=_button(actions,"Отклонить","MailDecline",Callable(ui,"_mail_action").bind("decline",int(selected.id)),"close",false,ROSE)
		decline.disabled=busy or (selected.kind=="INTRO" and (Accounts.active_id(ui.career)!="main" or not Accounts.signed_in(ui.career)))
		UISizes.set_button_hint(decline,busy_reason if busy else "Войди в основной аккаунт FACEIT")
		if selected.kind=="INTRO" and Accounts.active_id(ui.career)=="main" and Accounts.signed_in(ui.career):
			var profile:=_button(actions,"Открыть профиль","MailContact",Callable(ui,"_open_profile").bind(str(selected.tag),"SOCIAL"),"network",false,INK,true)
			profile.disabled=busy
			UISizes.set_button_hint(profile,busy_reason)
		_rule(actions)
	if selected.get("subject","")=="EXPIRY_REMINDER":
		# Follow the exact opportunity only. A newer invitation from the same
		# club must not become the action on an old reminder.
		for letter in Mail.state(ui.career).messages:
			if not letter is Dictionary or letter.get("kind") not in ["TRIAL","OFFER"]: continue
			if selected.get("terms",{}).get("kind",letter.kind)!=letter.kind: continue
			if letter.get("tag")!=selected.get("tag") or int(letter.get("expires",0))!=int(selected.get("expires",0)): continue
			if Mail.opportunity(ui.career,letter).is_empty(): continue
			var go:=_button(actions,"Открыть приглашение" if letter.kind=="TRIAL" else "Открыть контракт","MailReminder_"+str(letter.id),_open_one.bind(ui,int(letter.id)),"open",false,BRICK)
			go.disabled=busy
			UISizes.set_button_hint(go,busy_reason)
	var target:=Links.destination(ui,selected)
	if not target.is_empty():
		var transfer:=str(target.key)=="offers"
		var route:=_button(actions,str(target.caption),"MailTransfers" if transfer else "MailEvent",Links.open.bind(ui,int(selected.id),str(target.key)),"contract" if transfer else "open",active.is_empty(),INK if transfer else BRICK)
		route.disabled=busy or ui.dm_waiting or ui.role_selecting or ui.room_open
		UISizes.set_button_hint(route,busy_reason,str(target.note))
		if not str(target.note).is_empty(): _text(actions,str(target.note),15,MUTED,false,true)
	var restoring:=bool(selected.get("archived",false))
	var archive:=_button(actions,"Вернуть во входящие" if restoring else "В архив","MailArchive",Callable(ui,"_mail_action").bind("archive",int(selected.id)),"out" if restoring else "archive",false,MUTED)
	archive.disabled=not active.is_empty() or busy or Mail.requires_open(selected)
	var hint:="Сначала открой письмо с наградой." if Mail.requires_open(selected) else "Сначала ответь на действующее предложение."
	UISizes.set_button_hint(archive,busy_reason if busy else hint)
