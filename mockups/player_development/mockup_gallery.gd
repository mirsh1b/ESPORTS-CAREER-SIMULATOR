extends Control

const Art = preload("res://scripts/visual_assets.gd")

const BG := Color("#08131f")
const PANEL := Color("#111f2d")
const PANEL_ALT := Color("#172a39")
const EDGE := Color("#2b4859")
const INK := Color("#edf4f8")
const MUTED := Color("#9eb2c2")
const FAINT := Color("#71899b")
const LIME := Color("#c2f34a")
const CYAN := Color("#55d8dc")
const GOLD := Color("#e8c36c")
const RED := Color("#e98583")

const MECHANICS := [
	{"label":"Стрельба","value":33.0},
	{"label":"Реакция","value":40.5},
	{"label":"Контроль спрея","value":33.4},
	{"label":"Движение","value":36.6},
	{"label":"Положение прицела","value":37.4}
]
const INTELLIGENCE := [
	{"label":"Понимание игры","value":34.5},
	{"label":"Позиционирование","value":33.6},
	{"label":"Гранаты","value":35.9},
	{"label":"Коммуникация","value":37.8},
	{"label":"Клатчи","value":31.3}
]
const MAP_KNOWLEDGE := [
	{"label":"MIRAGE","value":48.7},
	{"label":"INFERNO","value":34.5},
	{"label":"ANCIENT","value":32.6},
	{"label":"NUKE","value":41.9},
	{"label":"ANUBIS","value":30.6}
]
const DEMO_TREND: Array[float] = [28.9,29.7,30.1,30.8,31.2,31.8,32.4,33.2,34.0,34.6,35.4]

var _variant := 0
var _content: VBoxContainer
var _variant_buttons: Array[Button] = []
var _variant_group: ButtonGroup


class TrendChart extends Control:
	var values: Array[float] = []
	var accent: Color = Color("#c2f34a")

	func _draw() -> void:
		if size.x < 30.0 or size.y < 30.0:
			return
		var plot := Rect2(Vector2(12.0, 10.0), Vector2(size.x - 24.0, size.y - 22.0))
		for step in range(1, 5):
			var y := plot.position.y + plot.size.y * float(step) / 5.0
			draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color("#29404e"), 1.0)
		for step in range(1, 7):
			var x := plot.position.x + plot.size.x * float(step) / 7.0
			draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), Color("#203644"), 1.0)
		if values.size() < 2:
			return
		var minimum: float = values.min()
		var maximum: float = values.max()
		var span := maxf(0.1, maximum - minimum)
		var points := PackedVector2Array()
		for index in range(values.size()):
			var x := plot.position.x + plot.size.x * float(index) / float(values.size() - 1)
			var normalized := (values[index] - minimum) / span
			var y := plot.end.y - 8.0 - normalized * (plot.size.y - 20.0)
			points.append(Vector2(x, y))
		var fill := PackedVector2Array()
		fill.append(Vector2(plot.position.x, plot.end.y))
		for point in points:
			fill.append(point)
		fill.append(Vector2(plot.end.x, plot.end.y))
		draw_colored_polygon(fill, Color(accent.r, accent.g, accent.b, 0.10))
		draw_polyline(points, accent, 2.5, true)
		for point in points:
			draw_circle(point, 2.7, accent)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	_render_variant()


func _build_shell() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = BG
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var glow := ColorRect.new()
	glow.color = Color("#0e2630")
	glow.anchor_left = 0.0
	glow.anchor_top = 0.0
	glow.anchor_right = 1.0
	glow.anchor_bottom = 0.28
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var root := VBoxContainer.new()
	root.name = "MockupWorkspace"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 22.0
	root.offset_top = 14.0
	root.offset_right = -22.0
	root.offset_bottom = -12.0
	root.add_theme_constant_override("separation", 9)
	add_child(root)

	_topbar(root)

	var intro := HBoxContainer.new()
	intro.add_theme_constant_override("separation", 12)
	root.add_child(intro)
	var intro_text := VBoxContainer.new()
	intro_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_text.add_child(_label("РАЗВИТИЕ И ХАРАКТЕРИСТИКИ ИГРОКА", 21, INK, true))
	intro_text.add_child(_label("ТРИ ВАРИАНТА РЕДИЗАЙНА · ОТДЕЛЬНЫЕ ПРОТОТИПЫ ДЛЯ СОГЛАСОВАНИЯ", 10, MUTED))
	intro.add_child(intro_text)
	intro.add_child(_pill("ПРОТОТИПЫ · НЕ ВЛИЯЮТ НА СОХРАНЕНИЯ", CYAN, Color("#12333b")))

	_variant_selector(root)

	var scroll := ScrollContainer.new()
	scroll.name = "MockupPreviewScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(scroll)

	_content = VBoxContainer.new()
	_content.name = "MockupPreviewContent"
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 11)
	scroll.add_child(_content)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	root.add_child(footer)
	var footer_left := _label("ДЕМО-ДАННЫЕ · 35.4 OVR · 0 ОФИЦИАЛЬНЫХ ПРО-КАРТ", 9, FAINT, true)
	footer_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_left)
	footer.add_child(_label("ПЕРЕКЛЮЧАЙ ВАРИАНТЫ ВЫШЕ", 9, FAINT))


func _topbar(parent: Control) -> void:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.y = 48
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_stylebox_override("panel", _skin(Color("#0d1b28"), EDGE, 9, 8))
	parent.add_child(shell)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	shell.add_child(row)

	row.add_child(_label("ECS", 22, LIME, true))
	row.add_child(_label("ESPORTS CAREER SIMULATOR", 14, INK, true))
	_vdivider(row, Color("#365163"), 27)

	for item in ["ГЛАВНАЯ", "КАРЬЕРА", "ИГРОКИ", "КОМАНДА", "ТУРНИРЫ"]:
		var tint := LIME if item == "ИГРОКИ" else MUTED
		row.add_child(_label(item, 10, tint, true))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(_label("СЕЗОН 1", 10, MUTED, true))
	row.add_child(_label("МАКЕТЫ", 10, CYAN, true))


func _variant_selector(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	parent.add_child(row)

	_variant_group = ButtonGroup.new()
	_variant_group.allow_unpress = false
	_variant_buttons.clear()

	var captions := [
		"01  ·  HERO DASHBOARD",
		"02  ·  ДОСЬЕ ИГРОКА",
		"03  ·  PRO ANALYTICS"
	]
	for index in range(captions.size()):
		var button := Button.new()
		button.name = "MockupVariant_%d" % index
		button.text = captions[index]
		button.toggle_mode = true
		button.button_group = _variant_group
		button.custom_minimum_size = Vector2(0, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 11)
		button.add_theme_stylebox_override("normal", _skin(PANEL, EDGE, 7, 7))
		button.add_theme_stylebox_override("hover", _skin(PANEL_ALT, CYAN, 7, 7))
		button.add_theme_stylebox_override("pressed", _skin(Color("#243b2c"), LIME, 7, 7, 2))
		button.add_theme_stylebox_override("focus", _skin(Color(0, 0, 0, 0), CYAN, 7, 5, 1))
		button.add_theme_color_override("font_color", MUTED)
		button.add_theme_color_override("font_pressed_color", LIME)
		button.pressed.connect(_on_variant_selected.bind(index))
		row.add_child(button)
		_variant_buttons.append(button)
	_variant_buttons[_variant].button_pressed = true


func _on_variant_selected(index: int) -> void:
	_variant = clampi(index, 0, 2)
	for i in range(_variant_buttons.size()):
		var active: bool = i == _variant
		_variant_buttons[i].add_theme_color_override("font_color", LIME if active else MUTED)
		_variant_buttons[i].button_pressed = active
	_render_variant()


func _render_variant() -> void:
	if not is_instance_valid(_content):
		return
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	match _variant:
		0:
			_render_hero_dashboard(_content)
		1:
			_render_player_dossier(_content)
		2:
			_render_pro_analytics(_content)


func _render_hero_dashboard(parent: Control) -> void:
	var hero := _panel(parent, "", "", LIME, 13)
	hero.name = "HeroDashboardPlayerHeader"
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 14)
	hero.add_child(hero_row)

	_add_portrait(hero_row, Vector2(112, 126))
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x = 155
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", 4)
	hero_row.add_child(identity)
	identity.add_child(_label("ПРОФИЛЬ ИГРОКА", 9, CYAN, true))
	identity.add_child(_label("ROOKIE", 23, INK, true))
	identity.add_child(_label("СТРЕЛОК · УНИВЕРСАЛЬНЫЙ", 10, MUTED, true))
	identity.add_child(_label("ДЕМО-ПРОФИЛЬ · БЕЗ СОХРАНЕНИЯ", 8, FAINT))

	var ovr := _metric_block(hero_row, "OVR", "35.4", "ТЕКУЩИЙ УРОВЕНЬ", LIME, 142)
	ovr.name = "HeroDashboardOVR"
	for spec in [
		["ВОЗРАСТ", "16", "лет", INK],
		["ПОТЕНЦИАЛ", "99", "из 99", LIME],
		["СТАБИЛЬНОСТЬ", "82", "из 100", CYAN]
	]:
		_metric_block(hero_row, str(spec[0]), str(spec[1]), str(spec[2]), spec[3], 115)
	_vdivider(hero_row, Color("#385263"), 82)
	var role := VBoxContainer.new()
	role.custom_minimum_size.x = 170
	role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role.add_child(_label("РОЛЬ / СПЕЦИАЛИЗАЦИЯ", 9, MUTED, true))
	role.add_child(_label("СТРЕЛОК", 17, INK, true))
	role.add_child(_label("Индивидуальный контроль, пик и размены", 9, MUTED))
	hero_row.add_child(role)

	_progression_strip(parent)
	_pro_adaptation_panel(parent)
	_metrics_strip(parent)
	_stats_columns(parent)
	_bottom_analysis(parent)


func _render_player_dossier(parent: Control) -> void:
	var page_tabs := HBoxContainer.new()
	page_tabs.add_theme_constant_override("separation", 5)
	parent.add_child(page_tabs)
	for item in ["ОБЗОР", "ХАРАКТЕРИСТИКИ", "ПРО-СЦЕНА", "РАЗВИТИЕ"]:
		var active: bool = str(item) == "ХАРАКТЕРИСТИКИ"
		var tab := _pill(item, LIME if active else MUTED, Color("#263b2b") if active else PANEL)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page_tabs.add_child(tab)

	var columns: BoxContainer = HBoxContainer.new() if not _compact() else VBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(columns)

	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 285
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.size_flags_stretch_ratio = 0.78
	sidebar.add_theme_constant_override("separation", 10)
	columns.add_child(sidebar)
	_dossier_identity(sidebar)
	_dossier_pro_scene(sidebar)

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_stretch_ratio = 2.5
	main.add_theme_constant_override("separation", 10)
	columns.add_child(main)

	var title := _panel(main, "ХАРАКТЕРИСТИКИ ИГРОКА", "Индивидуальное развитие и специализация игрока", CYAN, 11)
	title.add_child(_label("35.4 OVR   ·   возраст 16   ·   потенциал 99   ·   стабильность 82", 12, LIME, true))

	var overview_row: BoxContainer = HBoxContainer.new() if not _compact() else VBoxContainer.new()
	overview_row.add_theme_constant_override("separation", 8)
	main.add_child(overview_row)
	_dossier_overview_card(overview_row, "ОБЗОР РАЗВИТИЯ", "ПРО-ИГРА", "0.0 / 99", "Без официальных про-карт", LIME)
	_dossier_overview_card(overview_row, "ТРЕНИРОВКИ", "СЕССИЙ", "24", "Опыт в день · 0.47", CYAN)
	_dossier_overview_card(overview_row, "ПРОГНОЗ РАЗВИТИЯ", "ПОТОЛОК OVR", "69.5", "Прогноз пика · 24 года", GOLD)

	_stats_columns(main)
	_bottom_analysis(main)


func _render_pro_analytics(parent: Control) -> void:
	var header := _panel(parent, "ПРОФИЛЬ ИГРОКА  /  АНАЛИТИКА", "Сводка профессионального развития и индивидуальной эффективности", CYAN, 11)
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 12)
	header.add_child(summary)
	_metric_block(summary, "OVR", "35.4", "ТЕКУЩИЙ РЕЙТИНГ", LIME, 130)
	_metric_block(summary, "ВОЗРАСТ", "16", "лет", INK, 105)
	_metric_block(summary, "ПОТЕНЦИАЛ", "99", "максимум", LIME, 110)
	_metric_block(summary, "СТАБИЛЬНОСТЬ", "82", "из 100", CYAN, 130)

	var top_row: BoxContainer = HBoxContainer.new() if not _compact() else VBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	parent.add_child(top_row)
	_pro_adaptation_panel(top_row)
	var metric_stack := VBoxContainer.new()
	metric_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metric_stack.add_theme_constant_override("separation", 8)
	top_row.add_child(metric_stack)
	var metric_row: BoxContainer = HBoxContainer.new() if not _compact() else VBoxContainer.new()
	metric_row.add_theme_constant_override("separation", 8)
	metric_stack.add_child(metric_row)
	_metric_block(metric_row, "ТРЕНИРОВОК", "24", "занятия", CYAN, 110)
	_metric_block(metric_row, "ОПЫТ В ДЕНЬ", "0.47", "условных ед.", LIME, 110)
	_metric_block(metric_row, "ПИК ВОЗРАСТА", "24", "года", GOLD, 110)
	_metric_block(metric_row, "ПОТОЛОК OVR", "69.5", "прогноз", LIME, 110)

	var note := _label("Адаптация растёт только после завершённых официальных профессиональных карт. Уровень не меняет OVR или FACEIT.", 10, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(note)

	_stats_columns(parent)
	_bottom_analysis(parent)


func _dossier_identity(parent: Control) -> void:
	var card := _panel(parent, "ДОСЬЕ ИГРОКА", "ДЕМОНСТРАЦИОННЫЙ ПРОФИЛЬ", LIME, 11)
	_add_portrait(card, Vector2(0, 164), true)
	card.add_child(_label("ROOKIE", 22, INK, true))
	card.add_child(_label("Стрелок · универсальный", 11, MUTED))
	_divider(card)
	var ovr_row := HBoxContainer.new()
	card.add_child(ovr_row)
	var ovr := VBoxContainer.new()
	ovr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ovr.add_child(_label("OVR", 10, MUTED, true))
	ovr.add_child(_label("35.4", 34, LIME, true))
	ovr_row.add_child(ovr)
	var details := VBoxContainer.new()
	details.add_child(_label("ВОЗРАСТ     16", 11, INK, true))
	details.add_child(_label("ПОТЕНЦИАЛ   99", 11, LIME, true))
	details.add_child(_label("СТАБИЛЬНОСТЬ 82", 11, CYAN, true))
	ovr_row.add_child(details)
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 5)
	badges.add_theme_constant_override("v_separation", 5)
	card.add_child(badges)
	badges.add_child(_pill("НОВИЧОК", LIME, Color("#293b24")))
	badges.add_child(_pill("ВЫСОКИЙ ПОТЕНЦИАЛ", CYAN, Color("#17323a")))


func _dossier_pro_scene(parent: Control) -> void:
	var card := _panel(parent, "ПРО-СЦЕНА", "ОПЫТ ОФИЦИАЛЬНЫХ МАТЧЕЙ", CYAN, 11)
	card.add_child(_label("УРОВЕНЬ ПРО-ИГРЫ", 10, MUTED, true))
	card.add_child(_label("0.0 / 99", 29, LIME, true))
	card.add_child(_progress_bar(0.0, LIME, 9))
	card.add_child(_pill("БЕЗ ОФИЦИАЛЬНЫХ ПРО-КАРТ", MUTED, PANEL_ALT))
	card.add_child(_label("Штраф к эффективности зависит от уровня турнира.", 9, MUTED))


func _dossier_overview_card(parent: Control, title: String, caption: String, value: String, note: String, accent: Color) -> void:
	var card := _panel(parent, title, "", accent, 9)
	card.add_child(_label(caption, 9, MUTED, true))
	card.add_child(_label(value, 24, accent, true))
	var detail := _label(note, 9, MUTED)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(detail)


func _progression_strip(parent: Control) -> void:
	var box := _panel(parent, "ЭТАП РАЗВИТИЯ", "Текущая ступень отделена от потенциала и потолка OVR", EDGE, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	box.add_child(row)
	var stages := ["Новичок", "Любитель", "Полупро", "Про", "Киберспортсмен", "Элита"]
	for index in range(stages.size()):
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 3)
		row.add_child(cell)
		cell.add_child(_label("●" if index == 0 else "○", 15, LIME if index == 0 else FAINT, true))
		cell.add_child(_label(stages[index], 9, LIME if index == 0 else MUTED, index == 0))


func _pro_adaptation_panel(parent: Control) -> void:
	var box := _panel(parent, "УРОВЕНЬ ПРО-ИГРЫ", "АДАПТАЦИЯ К ПРО-СЦЕНЕ", LIME, 12)
	var compact := _compact()
	var row: BoxContainer = HBoxContainer.new() if not compact else VBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.add_theme_constant_override("separation", 5)
	row.add_child(left)
	var value_row := HBoxContainer.new()
	value_row.add_theme_constant_override("separation", 9)
	left.add_child(value_row)
	value_row.add_child(_label("0.0", 31, LIME, true))
	value_row.add_child(_label("/ 99", 19, INK, true))
	value_row.add_child(_pill("БЕЗ ОФИЦИАЛЬНЫХ ПРО-КАРТ", MUTED, PANEL_ALT))
	left.add_child(_progress_bar(0.0, LIME, 10))

	if compact:
		_divider(row)
	else:
		_vdivider(row, Color("#365061"), 72)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	right.add_child(_label("ШТРАФ К БОЕВОЙ ЭФФЕКТИВНОСТИ", 9, MUTED, true))
	var penalties := HFlowContainer.new()
	penalties.add_theme_constant_override("h_separation", 6)
	right.add_child(penalties)
	penalties.add_child(_pill("T3  −19%", RED, Color("#3a252b")))
	penalties.add_child(_pill("T2  −24%", RED, Color("#3a252b")))
	penalties.add_child(_pill("T1  −28%", RED, Color("#3a252b")))
	var explanation := _label("Опыт начисляется только за завершённые официальные карты. Поражение тоже даёт опыт; OVR и FACEIT не меняются.", 9, MUTED)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(explanation)


func _metrics_strip(parent: Control) -> void:
	var box := _panel(parent, "", "", CYAN, 9)
	var row: BoxContainer = HBoxContainer.new() if not _compact() else VBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	box.add_child(row)
	_metric_block(row, "ТЕКУЩИЙ ПОТОЛОК OVR", "69.5", "расчётный предел", LIME, 120)
	_metric_block(row, "ПРОГНОЗ ПИКА", "24", "года", GOLD, 100)
	_metric_block(row, "ЛУЧШИЙ OVR", "35.4", "за карьеру", LIME, 100)
	_metric_block(row, "ТРЕНИРОВОК", "24", "сессии", CYAN, 100)
	_metric_block(row, "ОПЫТ В ДЕНЬ", "0.47", "условных ед.", CYAN, 100)


func _stats_columns(parent: Control) -> void:
	var row: BoxContainer = HBoxContainer.new() if not _compact() else VBoxContainer.new()
	row.name = "PlayerAttributeGroups"
	row.add_theme_constant_override("separation", 9)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	_stat_group(row, "◎", "МЕХАНИКА", MECHANICS, LIME)
	_stat_group(row, "◈", "ИГРОВОЙ ИНТЕЛЛЕКТ", INTELLIGENCE, CYAN)
	_stat_group(row, "▤", "ЗНАНИЕ КАРТ", MAP_KNOWLEDGE, GOLD)


func _stat_group(parent: Control, icon_text: String, title: String, rows: Array, accent: Color) -> void:
	var box := _panel(parent, "", "", accent, 11)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.0
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 7)
	box.add_child(heading)
	heading.add_child(_label(icon_text, 19, accent, true))
	var heading_text := VBoxContainer.new()
	heading_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_text.add_child(_label(title, 12, INK, true))
	heading_text.add_child(_label("ИНДИВИДУАЛЬНЫЕ ПОКАЗАТЕЛИ", 8, FAINT))
	heading.add_child(heading_text)
	_divider(box)
	for spec in rows:
		_bar_row(box, str(spec["label"]), float(spec["value"]), accent)


func _bottom_analysis(parent: Control) -> void:
	var row: BoxContainer = HBoxContainer.new() if not _compact() else VBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	parent.add_child(row)
	_trend_card(row)
	_role_card(row)


func _trend_card(parent: Control) -> void:
	var box := _panel(parent, "ДИНАМИКА РАЗВИТИЯ OVR", "ДЕМО-ГРАФИК · НЕ ИСТОРИЯ СОХРАНЕНИЙ", CYAN, 11)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.55
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 5)
	box.add_child(controls)
	for period in ["7 ДНЕЙ", "30 ДНЕЙ", "90 ДНЕЙ", "СЕЗОН"]:
		var active: bool = str(period) == "30 ДНЕЙ"
		controls.add_child(_pill(period, LIME if active else MUTED, Color("#293b24") if active else PANEL_ALT))
	var chart := TrendChart.new()
	chart.custom_minimum_size = Vector2(0, 112)
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.values = DEMO_TREND.duplicate()
	chart.accent = LIME
	box.add_child(chart)
	var note := _label("Исторические значения подключаются только в утверждённой версии.", 8, FAINT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)


func _role_card(parent: Control) -> void:
	var box := _panel(parent, "РОЛЬ И СПЕЦИАЛИЗАЦИЯ", "ПРОФИЛЬ ИГРОКА", GOLD, 11)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_role_tile(row, "ОСНОВНАЯ РОЛЬ", "СТРЕЛОК", "◎", LIME)
	_role_tile(row, "СПЕЦИАЛИЗАЦИЯ", "УНИВЕРСАЛЬНЫЙ", "▤", CYAN)
	var note := _label("Роль и специализация описывают игровой профиль, но не заменяют реальные характеристики.", 9, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)


func _role_tile(parent: Control, caption: String, value: String, icon_text: String, accent: Color) -> void:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", _skin(PANEL_ALT, EDGE, 8, 8))
	parent.add_child(tile)
	var body := VBoxContainer.new()
	body.add_child(_label(icon_text, 20, accent, true))
	body.add_child(_label(caption, 8, MUTED, true))
	var value_label := _label(value, 12, INK, true)
	value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(value_label)
	tile.add_child(body)


func _metric_block(parent: Control, caption: String, value: String, note: String, accent: Color, min_width: float = 100.0) -> Control:
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = min_width
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 2)
	parent.add_child(body)
	body.add_child(_label(caption, 8, MUTED, true))
	body.add_child(_label(value, 24, accent, true))
	body.add_child(_label(note, 8, FAINT))
	return body


func _bar_row(parent: Control, caption: String, value: float, accent: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.custom_minimum_size.y = 24
	parent.add_child(row)
	var title := _label(caption, 9, MUTED)
	title.custom_minimum_size.x = 112
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(title)
	var bar := _progress_bar(value, accent, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.x = 48
	row.add_child(bar)
	var number := _label("%.1f" % value, 10, accent, true)
	number.custom_minimum_size.x = 35
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)


func _progress_bar(value: float, accent: Color, height: float = 8.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = clampf(value, 0.0, 100.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	bar.add_theme_stylebox_override("background", _skin(Color("#243746"), Color("#2e4858"), 7, 0))
	bar.add_theme_stylebox_override("fill", _skin(accent, accent.darkened(0.12), 7, 0))
	return bar


func _add_portrait(parent: Control, requested_size: Vector2, fill_width: bool = false) -> void:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = requested_size
	if fill_width:
		frame.custom_minimum_size.x = 0
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", _skin(Color("#172c39"), CYAN, 9, 4))
	parent.add_child(frame)
	var portrait := TextureRect.new()
	portrait.name = "DemoPlayerPortrait"
	portrait.texture = Art.portrait("npc_1")
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = requested_size
	if fill_width:
		portrait.custom_minimum_size.x = 0
		portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(portrait)


func _pill(text_value: String, tint: Color, fill: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", _skin(fill, Color(tint.r, tint.g, tint.b, 0.40), 6, 6))
	var caption := _label(text_value, 8, tint, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(caption)
	return pill


func _panel(parent: Control, title: String, subtitle: String = "", accent: Color = EDGE, padding: int = 10) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_stylebox_override("panel", _skin(PANEL, accent, 9, padding))
	parent.add_child(shell)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 7)
	shell.add_child(body)
	if not title.is_empty():
		var heading := HBoxContainer.new()
		heading.add_theme_constant_override("separation", 6)
		body.add_child(heading)
		heading.add_child(_label(title, 12, INK, true))
		if not subtitle.is_empty():
			var spacer := Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			heading.add_child(spacer)
			var sub := _label(subtitle, 8, MUTED, true)
			sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			heading.add_child(sub)
	elif not subtitle.is_empty():
		body.add_child(_label(subtitle, 9, MUTED))
	return body


func _label(value: String, pixels: int = 12, tint: Color = INK, bold: bool = false) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", pixels)
	item.add_theme_color_override("font_color", tint)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bold:
		var face := FontVariation.new()
		face.base_font = ThemeDB.fallback_font
		face.variation_embolden = 0.65
		item.add_theme_font_override("font", face)
	return item


func _divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color("#2d4655")
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _vdivider(parent: Control, tint: Color, height: float) -> void:
	var line := ColorRect.new()
	line.color = tint
	line.custom_minimum_size = Vector2(1, height)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _skin(fill: Color, edge: Color, radius: int = 8, padding: int = 8, border: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


func _compact() -> bool:
	return get_viewport_rect().size.x < 1260.0
