extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
const ListPager = preload("res://scripts/paged_list.gd")
const ControlFinish = preload("res://scripts/ui_control_finish.gd")
const SurfaceDetails = preload("res://scripts/ui_surface_details.gd")
const TextReadability = preload("res://scripts/ui_text_readability.gd")
const AnchoredButtonFit = preload("res://scripts/ui_anchored_button_fit.gd")
const ANCHORED_FIT_META := "_nr_anchored_button_fit_driver"

# Shared presentation tokens, original identity marks and interface preferences.
const PREFS_PATH := "user://next_round_ui.cfg"
# Shared native 100% density, with no second multiplier for saved settings.
const SCALE_MIN := 1.0
const SCALE_MAX := 1.0
const SCALE_DEFAULT := 1.0
const SCALE_LABELS := ["100%"]
const DENSITY_VERSION := 3
const DESIGN_RESOLUTION := Vector2i(1920,1080)
const LOGICAL_VIEWPORT := Vector2i(2133,1200)
const FONT_BODY := TextReadability.BODY
const FONT_SECONDARY := TextReadability.CAPTION
const FONT_HEADING := TextReadability.HEADING
const BUTTON_HEIGHT := 34
const PLAYER_CARD_HEIGHT := 58
const LIST_AVATAR := 40
const PROFILE_AVATAR := 88
const BG := Color("#090e19")
const SIDEBAR := Color("#0d1626")
const PANEL := Color("#111b2b")
const PANEL_ALT := Color("#1b2a40")
const LINE := Color("#2a394f")
const TEXT := Color("#f3f8ff")
const MUTED := Color("#b1c2db")
const FAINT := Color("#a1b1c3")
const ACCENT := Color("#56f5c5")
const ACCENT_DARK := Color("#143839")
const MAPS := ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
const MAP_COLORS := [Color("#d4a36f"), Color("#c66e50"), Color("#73a585"), Color("#73a1c8"), Color("#bfa769")]
const NAV_ITEMS := [["OVERVIEW","OVERVIEW","ОБЗОР"],["FACEIT","FACEIT","FACEIT"],["AIM","AIM 1V1","АИМ 1 НА 1"],["ROSTER","SQUAD","СОСТАВ"],["SCENE","PRO SCENE","ПРО-СЦЕНА"],["PRO_STATS","PRO STATS","ПРО-СТАТИСТИКА"],["TRAINING","TRAINING","ТРЕНИРОВКИ"],["LADDER","RANKING","РЕЙТИНГ"],["STATS","STATISTICS","СТАТИСТИКА"],["CAREER","TRANSFERS","ТРАНСФЕРЫ"],["TOURNAMENTS","TOURNAMENTS","ТУРНИРЫ"],["SOCIAL","FRIENDS","ДРУЗЬЯ"],["LIVE","LIVE MATCHES","ТЕКУЩИЕ МАТЧИ"],["INBOX","MAIL","ПОЧТА"],["MENU","INTERFACE","ИНТЕРФЕЙС"],["CALENDAR","CALENDAR","КАЛЕНДАРЬ"],["AWARDS","AWARDS","НАГРАДЫ"],["FACEIT_SEASON","FACEIT TOP 20","ТОП-20 FACEIT"]]

const RU := preload("res://scripts/interface/ru.gd").RU

static func translate(value: String, _language: String = "ru") -> String:
	if value == "INJURED": return "ТРАВМИРОВАН"
	if value == "Injured. Rest or advance time to recover.": return "Травма. Отдохни или перемотай время для восстановления."
	return str(RU.get(value, value))

static func load_preferences(path: String = PREFS_PATH) -> Dictionary:
	var config := ConfigFile.new()
	config.load(path)
	var language := "ru"
	# Older saved factors must not rescale the project viewport.
	return {"language": language, "scale": SCALE_DEFAULT, "animations": bool(config.get_value("interface", "animations", true))}

# Use the allocated scroll area after the browser chrome and time toolbar.
# Reserve the page margins (28 x 20) and scrollbar gutter, not a second UI scale.
static func workspace_size(ui,fallback_inset: Vector2=Vector2(225,150)) -> Vector2:
	var available: Vector2=ui.get_viewport_rect().size-fallback_inset
	if is_instance_valid(ui.page_scroll):
		if ui.page_scroll.size.x>100.0:
			available.x=ui.page_scroll.size.x-40.0
		if ui.page_scroll.size.y>100.0:
			available.y=ui.page_scroll.size.y-24.0
	return Vector2(maxf(320.0,available.x),maxf(240.0,available.y))

static func scale_index(_scale: float) -> int:
	return 0

static func scale_at(_index: int) -> float:
	return SCALE_DEFAULT

static func compact_font(requested: int) -> int:
	# Typography is independent of panel density and the saved interface scale.
	return TextReadability.label_size(requested)

static func compact_card_height(requested: float) -> float:
	return roundf(requested * 0.72)

static func save_preferences(_language: String, _scale: float, animations: bool, path: String = PREFS_PATH) -> Error:
	var config := ConfigFile.new()
	var language := "ru"
	config.set_value("interface", "language", language)
	config.set_value("interface", "scale", SCALE_DEFAULT)
	config.set_value("interface", "density_version", DENSITY_VERSION)
	config.set_value("interface", "animations", animations)
	return config.save(path)

# Convert legacy dark grey surfaces only. Leave semantic/team colors alone.
const NeutralPalette = preload("res://scripts/ui_neutral_palette.gd")

static func surface_tint(value: Color) -> Color:
	return NeutralPalette.surface(value)

static func surface(fill: Color, outline: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = surface_tint(fill)
	style.border_color = surface_tint(outline)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

# Shared native controls for all three workspaces; preserve their brand accents.
static func apply_control_skin(theme: Theme, bg: Color, raised: Color, edge: Color, accent: Color, text: Color, muted: Color) -> void:
	bg=surface_tint(bg)
	raised=surface_tint(raised)
	edge=surface_tint(edge)
	for kind in ["LineEdit", "TextEdit", "ItemList", "Tree", "PopupMenu"]:
		theme.set_color("font_color", kind, text)
		theme.set_color("font_selected_color", kind, text)
		theme.set_color("font_hovered_color", kind, text)
		theme.set_color("font_disabled_color", kind, muted)
	for kind in ["LineEdit", "TextEdit"]:
		theme.set_color("font_placeholder_color", kind, muted)
		theme.set_color("caret_color", kind, accent)
		theme.set_color("selection_color", kind, accent.darkened(0.55))
		theme.set_stylebox("normal", kind, surface(bg, edge, 2))
		theme.set_stylebox("focus", kind, surface(Color.TRANSPARENT, accent, 2))
	for kind in ["ItemList", "Tree"]:
		theme.set_stylebox("panel", kind, surface(bg, edge, 2))
		theme.set_stylebox("selected", kind, surface(raised, accent.darkened(0.35), 2))
		theme.set_stylebox("selected_focus", kind, surface(raised, accent, 2))
		theme.set_constant("v_separation", kind, 6)
	for kind in ["VScrollBar", "HScrollBar"]:
		var track := surface(bg, bg, 2)
		track.content_margin_left = 4
		track.content_margin_right = 4
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		theme.set_stylebox("scroll", kind, track)
		theme.set_stylebox("grabber", kind, surface(edge.lightened(0.12), edge.lightened(0.12), 2))
		theme.set_stylebox("grabber_highlight", kind, surface(muted, muted, 2))
		theme.set_stylebox("grabber_pressed", kind, surface(accent, accent, 2))
	var focus := surface(Color.TRANSPARENT, accent, 2)
	focus.set_border_width_all(2)
	for kind in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		theme.set_stylebox("focus", kind, focus)
	theme.set_stylebox("panel", "PopupMenu", surface(raised, edge, 2))
	theme.set_stylebox("hover", "PopupMenu", surface(edge, edge, 2))
	theme.set_constant("v_separation", "PopupMenu", 8)
	# Use the workspace accent for native tabs, dialogs and tooltips too.
	# Keep compact margins so internal pages remain usable at 720p.
	for kind in ["TabBar", "TabContainer"]:
		var selected := surface(raised, accent, 3)
		selected.content_margin_left = 10
		selected.content_margin_right = 10
		selected.content_margin_top = 5
		selected.content_margin_bottom = 5
		selected.set_border_width_all(0)
		selected.border_width_bottom = 2
		theme.set_stylebox("tab_selected", kind, selected)
		var inactive := selected.duplicate() as StyleBoxFlat
		inactive.bg_color = bg
		inactive.border_color = edge
		inactive.border_width_bottom = 1
		var hovered := inactive.duplicate() as StyleBoxFlat
		hovered.bg_color = raised.lightened(0.08)
		var disabled := inactive.duplicate() as StyleBoxFlat
		disabled.border_color = edge.darkened(0.25)
		theme.set_stylebox("tab_unselected", kind, inactive)
		theme.set_stylebox("tab_hovered", kind, hovered)
		theme.set_stylebox("tab_disabled", kind, disabled)
		theme.set_color("font_selected_color", kind, text)
		theme.set_color("font_unselected_color", kind, muted)
		theme.set_color("font_hovered_color", kind, text)
		theme.set_color("font_disabled_color", kind, muted.darkened(0.3))
	theme.set_stylebox("panel", "TabContainer", surface(bg, edge, 2))
	for kind in ["AcceptDialog","ConfirmationDialog","PopupPanel"]:
		theme.set_stylebox("panel",kind,surface(bg,edge,6))
	for kind in ["Window","AcceptDialog","ConfirmationDialog","FileDialog","PopupPanel"]:
		for item in ["embedded_border","embedded_unfocused_border"]:
			var original: StyleBox=ThemeDB.get_default_theme().get_stylebox(item,"Window")
			var frame := original.duplicate() as StyleBoxFlat if original is StyleBoxFlat else surface(raised,edge,6)
			if not original is StyleBoxFlat:
				frame.expand_margin_top=float(ThemeDB.get_default_theme().get_constant("title_height","Window"))
				frame.expand_margin_left=4
				frame.expand_margin_right=4
				frame.expand_margin_bottom=4
			frame.bg_color=raised
			frame.border_color=edge if item=="embedded_unfocused_border" else accent.darkened(0.35)
			theme.set_stylebox(item,kind,frame)
		theme.set_color("title_color",kind,text)
	theme.set_stylebox("panel","TooltipPanel",surface(raised,edge,5))
	theme.set_color("font_color","TooltipLabel",text)
	ControlFinish.polish(theme,bg,raised,edge,accent,text,muted)
	SurfaceDetails.polish(theme,bg,raised,edge,accent,text,muted)
	NeutralPalette.finish_theme(theme)
	TextReadability.apply_theme(theme)


static var _shared_theme: Theme
static var _strong_fonts: Dictionary = {}

# Reuse one weighted variation per base font; no per-label font resources.
static func strong_font(base: Font) -> Font:
	if base == null or base == TextReadability.REGULAR: return TextReadability.BOLD
	var key := base.get_instance_id()
	if not _strong_fonts.has(key):
		var variant := FontVariation.new()
		variant.base_font = base
		variant.variation_embolden = 0.35
		_strong_fonts[key] = variant
	return _strong_fonts[key]

static func make_theme() -> Theme:
	if _shared_theme != null:
		return _shared_theme
	var theme := Theme.new()
	theme.default_font = TextReadability.REGULAR
	theme.default_font_size = FONT_BODY
	for type in ["HBoxContainer", "VBoxContainer"]:
		theme.set_constant("separation", type, 6)
	for type in ["GridContainer", "HFlowContainer", "VFlowContainer"]:
		theme.set_constant("h_separation", type, 6)
		theme.set_constant("v_separation", type, 5)
	for type in ["Button", "OptionButton", "LineEdit", "CheckButton", "Label", "PopupMenu"]:
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, ACCENT)
		theme.set_color("font_pressed_color", type, ACCENT)
		theme.set_color("font_disabled_color", type, FAINT)
	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, surface(PANEL_ALT, LINE))
		theme.set_stylebox("hover", type, surface(PANEL_ALT.lightened(0.08), ACCENT))
		theme.set_stylebox("pressed", type, surface(ACCENT_DARK, ACCENT))
		theme.set_stylebox("disabled", type, surface(PANEL, LINE))
		var focus := surface(Color.TRANSPARENT, ACCENT)
		focus.set_border_width_all(2)
		theme.set_stylebox("focus", type, focus)
	theme.set_stylebox("normal", "LineEdit", surface(BG, LINE))
	theme.set_stylebox("focus", "LineEdit", surface(BG, ACCENT))
	theme.set_stylebox("panel", "PopupMenu", surface(PANEL, LINE))
	theme.set_stylebox("hover", "PopupMenu", surface(ACCENT_DARK, LINE))
	apply_control_skin(theme, BG, PANEL_ALT, LINE, ACCENT, TEXT, MUTED)
	_shared_theme = theme
	return theme

static func nav_style(selected: bool, hover: bool) -> StyleBoxFlat:
	var fill := Color("#223b2a") if selected else (Color("#1c3046") if hover else Color("#142236"))
	var outline := ACCENT if selected else Color("#304b65") if hover else Color("#20364b")
	var style := surface(fill, outline, 7)
	style.content_margin_left = 9
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	if selected:
		style.border_width_left = 3
		style.shadow_color = Color(0.55,0.8,0.14,0.12)
		style.shadow_size = 3
	return style

static func card_style() -> StyleBoxFlat:
	var style := surface(PANEL, LINE, 10)
	style.border_color = Color("#29425a")
	style.shadow_color = Color(0.02,0.035,0.06,0.24)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0,2)
	return style


# Runtime localization is presentation-only: never rewrite player IDs, saved history or simulation enums.
const EVENT_PATTERNS := [["^Searching · ELO ±(\\d+) · (\\d+)s$","Поиск · ELO ±$1 · $2 с"],["^Searching · open range · (\\d+)s$","Поиск · любой ELO · $1 с"],["^(.*) defused · ([AB]) site$","$1 обезвредил бомбу · плент $2"],["^Bomb exploded · ([AB]) site$","Бомба взорвалась · плент $1"],["^(.*) planted · ([AB]) site$","$1 установил бомбу · плент $2"],["^(.*) saved (.*)$","$1 сохранил $2"],["^(.*) · flash assist on (.*)$","$1 · помощь флешкой против $2"],["^(.*) · utility damage on (.*)$","$1 · урон гранатой по $2"],["^(.*) · flash support on (.*)$","$1 · помощь флешкой против $2"],["^(.*) · utility pressure on (.*)$","$1 · давление гранатами на $2"],["^(.*) · damage assist on (.*)$","$1 · помощь уроном по $2"],["^(.*) converted a clutch$","$1 выиграл клатч"],["^(.*) disbanded\\.$","$1: состав распущен."],["^(.*) formed (.*)\\.$","$1 создал команду $2."],["^(.*) switched role to (.*)\\.$","$1 сменил роль: $2."],["^Direct contract offer from (.*)\\.$","Прямое предложение контракта от $1."],["^Trial invitation from (.*)\\.$","Приглашение на просмотр от $1."],["^(.*) accepted your counteroffer\\.$","$1 принял встречное предложение."],["^(.*) rejected your counteroffer\\. Original terms remain\\.$","$1 отклонил встречное предложение. Условия прежние."],["^Loan to (.*) until day (\\d+)\\.$","Аренда в $1 до дня $2."],["^Founded amateur team (.*)$","Создана любительская команда $1"],["^Amateur cup map (\\d+):(\\d+)\\.$","Карта любительского кубка $1:$2."],["^Loan ended; returned to (.*)$","Аренда завершена; возврат в $1"],["^Trial / offer expired: (.*)\\.$","Срок просмотра / предложения истёк: $1."],["^Lost (.*) starting spot to (.*)\\.$","Потеряно место в основе ($1) в пользу $2."],["^Won back the starting spot in (.*)$","Возвращено место в основе: $1"],["^Started a three-map trial at (.*)\\.$","Начат просмотр из трёх карт в $1."],["^Transfer (.*) → (.*); acquiring club pays \\$(\\d+)\\.$","Трансфер $1 → $2; новый клуб платит $3 долл."],["^Signed first-team contract with (.*)\\.$","Подписан контракт основы с $1."],["^Contract extended with (.*)\\.$","Контракт с $1 продлён."],["^(.*) offered you a contract\\.$","$1 предложил контракт."],["^(.*) declined after the trial\\.$","$1 отказал после просмотра."],["^Searching · ELO ±(\\d+)$","Поиск · ELO ±$1"],["^WARMUP · (\\d+)s$","РАЗМИНКА · $1 с"],["^Match complete: (\\d+) - (\\d+)  \\|  ([+-]?\\d+) ELO$","Матч завершён: $1 — $2 | $3 ELO"]]
const ROLE_LINES_RU := {"Can I have my main role?":"Можно мне мою основную роль?","I practice this role every day.":"Я каждый день тренирую эту роль.","Why do I always have to fill?":"Почему я всегда должен закрывать чужую роль?","I am better on my main role.":"На своей роли я играю лучше.","I queued to play my main role.":"Я пошёл в поиск ради своей роли.","Fine. But I wanted my main role.":"Ладно. Но я хотел свою роль.","I can call the setup.":"Могу дать колл.","Let's organize the opening.":"Давайте организуем начало.","I'll coordinate rotations.":"Буду координировать перетяжки.","Works for me. I'll help.":"Подходит. Помогу.","Good plan. I'll cover you.":"Хороший план. Прикрою.","Let's make this work.":"Давайте сделаем это.","Fine by me.":"Меня устраивает.","Okay, locked.":"Хорошо, договорились.","Ready.":"Готов.","Can we review the setup?":"Можем обсудить расстановку?","Let's agree on the trade.":"Давайте договоримся о разменах.","Can we swap later if needed?":"Сможем потом поменяться?","Not my best spot, but okay.":"Не лучшая моя позиция, но ладно.","I would prefer something else.":"Я бы предпочёл другое.","I'll try to fill.":"Попробую закрыть позицию.","I'm not comfortable here.":"Мне здесь неудобно.","This isn't the setup I wanted.":"Это не та расстановка, которую я хотел.","We need a better plan.":"Нужен план получше.","I disagree with that call.":"Я не согласен с этим коллом.","Why are we forcing this setup?":"Зачем навязывать эту расстановку?","We should rethink these roles.":"Надо пересмотреть роли.","I'll play, but don't expect calls.":"Сыграю, но коллов не ждите.","I'm staying out of the discussion.":"Больше не участвую в споре.","Just start the match.":"Просто начинайте матч."}
static var _event_regex: Array[RegEx] = []

static func event_text(value: String, _language: String = "ru") -> String:
	value=ClubNames.display_club_event(value)
	var language := "ru"
	if value.is_empty():
		return value
	if RU.has(value):
		return str(RU[value])
	if value.contains(" · GRIEFING → "): return value.replace(" · GRIEFING → "," · НАМЕРЕННО РУИНИТ → ")
	if value.begins_with("DAY "):
		var divider := value.find("  ·  ")
		if divider > 4 and value.substr(4, divider-4).is_valid_int():
			return "ДЕНЬ " + value.substr(4,divider-4) + " · " + event_text(value.substr(divider+5),language)
	for prefix in ["ECO UPSET","CLUTCH"]:
		if value.begins_with(prefix+" · "):
			return translate(prefix,language)+" · "+event_text(value.substr(prefix.length()+3),language)
	for side in ["CT","T"]:
		var side_prefix: String = str(side)+" win · "
		if value.begins_with(side_prefix):
			return ("ЗАЩИТА" if side=="CT" else "АТАКА")+" ПОБЕДИЛА · "+event_text(value.substr(side_prefix.length()),language)
	var separator := value.find(": ")
	if separator >= 0:
		var body := value.substr(separator+2)
		if body.begins_with("I wanted ") and body.ends_with(".") and body.trim_prefix("I wanted ").trim_suffix(".") in ["ENTRY","AWP","SUPPORT","RIFLER","IGL"]:
			return value.substr(0,separator+2)+"Я хотел "+translate(body.trim_prefix("I wanted ").trim_suffix("."),language)+"."
		for phrase in ROLE_LINES_RU:
			if body.begins_with(str(phrase)+" "):
				var assignment := body.substr(str(phrase).length()+1).split(" / CT ",false)
				if assignment.size()==2:
					return value.substr(0,separator+2)+str(ROLE_LINES_RU[phrase])+" "+translate(assignment[0],language)+" / защита "+translate(assignment[1].trim_suffix("."),language)+"."
	if value.begins_with("BUY · "):
		var parts := value.split(" · ",false)
		if parts.size()==3:
			var banks := parts[1].split(" vs ",false)
			if banks.size()==2:
				for i in range(2):
					var bank: PackedStringArray = banks[i].split(" $",false)
					if bank.size()==2:
						banks[i]=translate(bank[0],language)+" $"+bank[1]
				return "ЗАКУП · "+banks[0]+" против "+banks[1]+" · "+translate(parts[2],language)
	if _event_regex.is_empty():
		for pair in EVENT_PATTERNS:
			var re := RegEx.new()
			re.compile(str(pair[0]))
			_event_regex.append(re)
	for i in range(_event_regex.size()):
		if _event_regex[i].search(value) != null:
			return _event_regex[i].sub(value,str(EVENT_PATTERNS[i][1]))
	return value


static func career_status(value: String, _language: String = "ru") -> String:
	var language := "ru"
	var divider := value.rfind(" / ")
	if divider >= 0:
		var suffix := value.substr(divider+3)
		if suffix in ["STARTER","BENCHED"]:
			return ClubNames.club_display_name(value.substr(0,divider))+" / "+("ОСНОВА" if suffix=="STARTER" else "ЗАПАС")
	return translate(value,language)


# Small labels must retain their natural width. Wrapping a number or a
# short title gives Label a near-zero minimum width in Godot containers.
# Measure in the actual inherited font, including Cyrillic and UI scaling.
static func readable_label(label: Label, known_width: float = -1.0) -> void:
	if label.text.is_empty() or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return
	var natural := known_width
	if natural<0.0:
		natural = widest_line(label.text,label.get_theme_font("font"),label.get_theme_font_size("font_size"))
	if not label.text.contains("\n") and natural <= 136.0:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		return
	# Long descriptions still wrap, but never into a one-letter column.
	var floor_width: float = minf(116.0,natural)
	label.custom_minimum_size.x = maxf(label.custom_minimum_size.x,ceilf(floor_width))

static func widest_line(value: String, font: Font, font_size: int) -> float:
	var width: float = 0.0
	for line in value.split("\n"):
		width = maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	return width

static func fit_flow_button(button: Button) -> void:
	TextReadability.fit_caption(button)

# Godot Button is not a Container: manually anchored content does not
# contribute to its minimum size. A retained driver owns the signal callbacks;
# no stack-local lambdas survive the call that creates a composite tile.
static func fit_anchored_button(button: Button,content: Control,padding: Vector2=Vector2.ZERO,fit_width: bool=false) -> void:
	if not is_instance_valid(button) or not is_instance_valid(content): return
	var driver: Variant = null
	if button.has_meta(ANCHORED_FIT_META):
		driver = button.get_meta(ANCHORED_FIT_META)
	if not driver is AnchoredButtonFit:
		driver = AnchoredButtonFit.new()
		button.set_meta(ANCHORED_FIT_META,driver)
	driver.attach(button,content,padding,fit_width)

static func set_button_hint(button: Button, reason: String, normal: String = "") -> void:
	var caption := normal if not normal.is_empty() else button.text
	if button.disabled and not reason.is_empty():
		caption += ("\n" if not caption.is_empty() else "") + reason
	# Assign the final tooltip only when it actually changes. Clock-driven
	# controls otherwise rewrite a disabled hint twice every refresh.
	if button.tooltip_text!=caption: button.tooltip_text=caption

static func ensure_button_caption(button: Button) -> void:
	if not button.text.is_empty() and button.tooltip_text.is_empty() and (button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
		button.tooltip_text = button.text

static func stabilize_layout(node: Node) -> void:
	# The same synchronous pass can share its label measurement. Standalone
	# and deferred callers still measure with the actual current theme.
	var natural := TextReadability.polish(node)
	if node is Label:
		readable_label(node,natural)
	for child in node.get_children():
		stabilize_layout(child)

# Regression check detects the actual symptom, not just horizontal scrollbar.
static func layout_defects(node: Node) -> PackedStringArray:
	var defects := PackedStringArray()
	if node is Control and not node.is_visible_in_tree():
		return defects
	if node is Label:
		var label: Label = node
		if not label.text.is_empty() and not label.clip_text and label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
			var font: Font = label.get_theme_font("font")
			var font_size: int = label.get_theme_font_size("font_size")
			var natural: float = widest_line(label.text,font,font_size)
			var required: float = natural if label.autowrap_mode == TextServer.AUTOWRAP_OFF else minf(natural,44.0)
			if label.size.x+2.0 < required:
				defects.append("%s: %.1f px for %s" % [str(label.get_path()),label.size.x,label.text.left(60)])
	if node is Button and not node is OptionButton and not node is CheckButton and not node is CheckBox:
		var button: Button = node
		if button.icon == null and not button.text.is_empty() and button.tooltip_text.is_empty() and (button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			var font: Font = button.get_theme_font("font")
			var font_size: int = button.get_theme_font_size("font_size")
			var padding: float = button.get_theme_stylebox("normal").get_minimum_size().x
			if button.size.x + 2.0 < widest_line(button.text,font,font_size) + padding:
				defects.append("%s: clipped button without tooltip: %s" % [str(button.get_path()),button.text.left(60)])
	for child in node.get_children():
		defects.append_array(layout_defects(child))
	return defects


# For dense data tables, preserve every column and scroll only the table.
# Do not let a wide table increase the minimum width of the whole page.
# Bounded data panes keep page navigation and primary actions stationary.
# Only the data list scrolls, never the surrounding headers or buttons.
static func bounded_list(parent: Control, height: float, key: String = "", start_latest: bool = false) -> VBoxContainer:
	var pager := ListPager.new()
	if not key.is_empty(): pager.name = key
	var body := pager.setup(height,start_latest)
	parent.add_child(pager)
	return body


static func workspace_tabs(ui,parent: Control,key: String,captions: Array) -> Array[VBoxContainer]:
	var tabs := TabContainer.new()
	tabs.name = key+"Tabs"
	tabs.use_hidden_tabs_for_min_size = false
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tabs)
	var pages: Array[VBoxContainer] = []
	for i in range(captions.size()):
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation",6)
		tabs.add_child(page)
		tabs.set_tab_title(i,str(captions[i]))
		pages.append(page)
	tabs.current_tab = clampi(int(ui.get_meta(key,0)),0,pages.size()-1)
	tabs.tab_changed.connect(func(index: int): ui.set_meta(key,index))
	return pages

static func table_view(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "WideDataTable"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	return scroll
