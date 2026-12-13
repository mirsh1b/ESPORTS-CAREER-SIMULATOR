extends RefCounted
## Lifetime AIM standings. The game owns rank eligibility, tie-breaks and scores.
const Aim = preload("res://scripts/aim_hub.gd")
const RankBadge = preload("res://scripts/aim_rank_badge.gd")
const Role = preload("res://scripts/role_choice.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const PANEL := Color("#141F2F")
const HEADER := Color("#19283B")
const LINE := Color("#273A50")
const INK := Color("#F2F6FC")
const DIM := Color("#A3B5CA")
const AMBER := Color("#FF993D")

# Loaded after the caller is compiled, like the other AIM views.
var hub: Script = load("res://scripts/aim_hub_ui.gd")

func build(ui, page: Control, state: Dictionary) -> void:
	var ranks := Aim.ladder(ui.career)
	var active := 0
	var mine := 0
	var player: Dictionary
	for entry in ranks:
		if bool(entry["ranked"]):
			active += 1
		if entry["id"] == "you":
			player = entry
			if bool(entry["ranked"]):
				mine = active
	var room := Layout.workspace_size(ui)
	var rail := roundi(clampf(room.x * 0.235, 364, 520)) if room.x >= 1450 else 0
	var table_width := room.x - rail - 48
	# Keep space for the personal row even when it happens to be on this page.
	var row_height := 60 if room.y >= 980 else 54
	var per_page := 10 if room.y >= 960 else clampi(floori((room.y - 360) / row_height) - 1, 4, 9)
	if not rail:
		per_page = maxi(3, per_page - 2)
	var pages := maxi(1, ceili(float(active) / per_page))
	var current := clampi(int(ui.get_meta("aim_ladder_page", 0)), 0, pages - 1)
	ui.set_meta("aim_ladder_page", current)
	var start := current * per_page
	var stop := mini(active, start + per_page)
	var visible := mine > start and mine <= stop
	var body: HBoxContainer = hub.row(page, 16)
	var table := _box(body, PANEL, 0, 0, true)
	table.name = "AimLadderTable"
	table.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.get_parent().size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var top: HBoxContainer = hub.row(_box(table, PANEL, 20, 14), 16)
	_text(top, "Общий рейтинг", 25, INK, true)
	_text(top, "Все дисциплины   /   За всё время", 16, DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(top, "В рейтинге:  %d из %d" % [active, ranks.size()], 16, DIM, true)
	_standing(ui, body if rail else table, state, ranks, active, mine, visible, per_page, rail)
	var widths := _widths(table_width)
	var head: HBoxContainer = hub.row(_box(table, HEADER, 8, 0), 0)
	head.custom_minimum_size.y = 42
	_cell(head, "Место", widths[0], DIM, 15)
	var name_column := _cell(head, "Игрок", 0, DIM, 15)
	name_column.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if widths[1]:
		_cell(head, "Роль", widths[1], DIM, 15)
	var headings := ["AIM Elo  ↓", "Пик", "Дуэли", "Победы / поражения", "% побед", "Сила"]
	var hints := [
		"Места по убыванию AIM Elo", "Лучший AIM Elo", "Все сыгранные дуэли",
		"Победы / поражения", "Доля побед во всех дуэлях", "Сила в дисциплине %s" % ui.aim_mode,
	]
	for i in headings.size():
		var caption: String = headings[i]
		if i == 3 and widths[5] < 180:
			caption = "В / П"
		var cell := _cell(head, caption, widths[i + 2], AMBER if i == 0 else DIM, 15, i == 0)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.tooltip_text = hints[i]
	if active == 0:
		var empty := _box(table, PANEL, 20, 32)
		_cell(empty, "Рейтинг пока пуст", 0, INK, 22, true)
		_cell(empty, "Здесь появятся участники рейтинговых дуэлей.", 0, DIM, 16)
	for i in range(start, stop):
		_player_row(ui, table, ranks[i], i + 1, state, widths, row_height)
	if not visible:
		_player_row(ui, table, player, mine, state, widths, row_height)
	_pager(ui, table, current, pages, start, stop, active)
	if int(state["rating_version"]) < Aim.RATING_VERSION:
		_text(table, "   История прежнего рейтинга сохранена.", 14, DIM)

# Identical column widths in the heading, ranked rows and pinned personal row.
# At small widths the role moves beneath the nickname beside the age.
func _widths(width: float) -> Array:
	var factor := clampf(width / 1440.0, 0.65, 1.28)
	return [
		maxi(62, roundi(86 * factor)), roundi(172 * factor) if width >= 1120 else 0,
		maxi(94, roundi(136 * factor)), roundi(107 * factor), roundi(111 * factor),
		maxi(132, roundi(198 * factor)), maxi(94, roundi(166 * factor)), roundi(108 * factor)
	]

func _player_row(ui, table: Control, entry: Dictionary, rank: int, state: Dictionary, widths: Array, height: int) -> void:
	var id := str(entry["id"])
	var own := id == "you"
	var profile: Dictionary = ui.career if own else World.profile(ui.career, id)
	var stats: Dictionary = state if own else state["npc_stats"].get(id, {})
	var shade := Color("#332820") if own else PANEL
	var strip := _box(table, shade, 8, 0)
	var style: StyleBoxFlat = strip.get_parent().get_theme_stylebox("panel")
	style.border_width_bottom = 1
	if own:
		style.border_width_left = 4
		style.border_color = AMBER
	var row: HBoxContainer = hub.row(strip, 0)
	row.custom_minimum_size.y = height
	var place := CenterContainer.new()
	place.custom_minimum_size.x = widths[0]
	row.add_child(place)
	place.add_child(RankBadge.create(rank, own, 42))
	var person: HBoxContainer = hub.row(row, 12)
	person.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hub.avatar(person, ui, id, 42)
	var info: VBoxContainer = hub.column(person, 1)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nick: Button = hub.profile_link(ui, info, id, str(entry["name"]), 18, AMBER if own else INK)
	nick.add_theme_font_override("font", BOLD)
	var day := int(ui.career.get("day", 1))
	var details := Age.hint(profile, day, ui.ui_language)
	if not details.is_empty():
		nick.tooltip_text += "\n" + details
	if not own:
		nick.tooltip_text += "\nТитулы AIM / призовые: %d / $%d" % [int(stats.get("cup_titles", 0)), int(stats.get("cup_prize", 0))]
	var role := Role.preferred(profile)
	var age := Age.caption(profile, day, ui.ui_language)
	var extra := "Ты" if own else ""
	if not age.is_empty():
		extra += ("   ·   " if own else "") + age
	if not widths[1]:
		extra += ("   ·   " if not extra.is_empty() else "") + role
	if not extra.is_empty():
		var sub: Label = hub.label(extra, 15, DIM)
		info.add_child(sub)
	if widths[1]:
		var tag := _cell(row, Role.title(role, true), widths[1], Role.ink(role), 16)
		tag.mouse_filter = Control.MOUSE_FILTER_PASS
		tag.tooltip_text = Role.hint(role, true, false)
	_cell(row, str(int(entry["elo"])), widths[2], AMBER if own else INK, 21, true)
	_cell(row, str(int(stats["peak"])) if stats.has("peak") else "—", widths[3], DIM)
	_cell(row, str(int(stats["played"])) if stats.has("played") else "—", widths[4])
	var played := int(stats.get("played", 0)) if stats.has("wins") else 0
	var wins := int(stats.get("wins", 0))
	var losses := int(stats.get("losses", 0))
	_cell(row, "%d / %d" % [wins, losses] if stats.has("wins") and stats.has("losses") else "—", widths[5])
	var ratio := VBoxContainer.new()
	ratio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ratio.custom_minimum_size.x = widths[6]
	row.add_child(ratio)
	_cell(ratio, hub.winrate(wins, played), 0, INK, 16, true)
	if played > 0 and stats.has("losses"):
		var ribbon: HBoxContainer = hub.row(ratio, 0)
		ribbon.custom_minimum_size = Vector2(widths[6] * 0.69, 4)
		ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		hub.result_ribbon(ribbon, wins, losses, 4)
	_cell(row, "%.1f" % Aim.power(profile, ui.aim_mode) if not profile.is_empty() else "—", widths[7], DIM)

func _standing(ui, parent: Control, state: Dictionary, ranks: Array, count: int, mine: int, visible: bool, per_page: int, rail: int) -> void:
	var side: BoxContainer = hub.column(parent, 14) if rail else hub.row(_box(parent, PANEL, 20, 8), 16)
	side.name = "AimLadderSide"
	if rail:
		side.custom_minimum_size.x = rail
		side.size_flags_horizontal = Control.SIZE_FILL
	var card: VBoxContainer = _box(side, PANEL, 22, 20, true) if rail else hub.column(side, 1)
	card.name = "AimStanding"
	card.add_theme_constant_override("separation", 13 if rail else 0)
	var heading: HBoxContainer = hub.row(card)
	_text(heading, "Твоё место", 17, DIM, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if rail and mine > 0:
		_text(heading, "из %d" % count, 16, DIM)
	_text(card, "#%d" % mine if mine else "Без места", 36 if rail else 21, AMBER, true)
	var scores: HBoxContainer = hub.row(card if rail else side, 12)
	for key in ["elo", "peak", "played"]:
		var item: VBoxContainer = hub.column(scores, 3)
		_text(item, {"elo":"AIM Elo", "peak":"Пик", "played":"Дуэли"}[key], 15, DIM)
		_text(item, str(int(state[key])), 22, INK, true)
	if rail:
		var summary: HBoxContainer = hub.row(card)
		_text(summary, "Победы", 16, DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text(summary, hub.winrate(int(state["wins"]), int(state["played"])), 17, INK, true)
		if int(state["played"]) > 0:
			hub.result_ribbon(card, int(state["wins"]), int(state["losses"]), 6)
		if not mine:
			card.add_child(hub.label("Сыграй рейтинговую дуэль, чтобы получить место. Начальный рейтинг — 0 Elo.", 16, DIM, true))
	var action: Button
	if mine > 0:
		var personal_page := floori(float(mine - 1) / per_page)
		var caption := "На этой странице" if visible else "К моему месту"
		action = hub.action(card if rail else side, caption, _turn.bind(ui, personal_page), true, false, 44)
		action.name = "AimLadderMyRank"
		action.disabled = visible
	else:
		action = hub.action(card if rail else side, "Перейти к дуэлям", Callable(ui, "_aim_switch_tab").bind("DUELS"), true, false, 44)
		action.name = "AimLadderDuels"
		action.disabled = ui.activity_busy or ui.match_busy
	if not rail:
		action.custom_minimum_size.x = 195
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif count > 0:
		_targets(ui, side, ranks, count, per_page)

func _targets(ui, side: Control, ranks: Array, count: int, per_page: int) -> void:
	var card := _box(side, PANEL, 22, 20, true)
	card.add_theme_constant_override("separation", 15)
	_text(card, "Ориентиры", 22, INK, true)
	_text(card, "AIM Elo по местам", 16, DIM)
	var best := maxi(1, int(ranks[0]["elo"]))
	for place in [1, 3, 10, 50, 100, 500]:
		if place > count:
			break
		var point: Dictionary = ranks[place - 1]
		var line: HBoxContainer = hub.row(card, 14)
		var btn: Button = hub.action(line, "#%d" % place, _turn.bind(ui, floori(float(place - 1) / per_page)), false, false, 36)
		btn.name = "AimLadderTarget%d" % place
		btn.tooltip_text = "К месту №%d: %s" % [place, point["name"]]
		btn.size_flags_horizontal = Control.SIZE_FILL
		btn.custom_minimum_size.x = 68
		var bar: ProgressBar = hub.meter(line, int(point["elo"]), best, 9)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_cell(line, str(int(point["elo"])), 56, INK, 18, true)
	card.add_child(hub.label("Нажми на место, чтобы перейти к нему в таблице.", 15, DIM, true))

func _pager(ui, table: Control, current: int, pages: int, start: int, stop: int, total: int) -> void:
	var strip: HBoxContainer = hub.row(_box(table, PANEL, 18, 12), 8)
	var range_text := "%d–%d из %d" % [start + 1, stop, total] if total > 0 else "Нет мест"
	_text(strip, range_text, 16, DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for spec in [
		["«", "First", "Первая", 0], ["‹", "Previous", "Предыдущая", current - 1],
		["›", "Next", "Следующая", current + 1], ["»", "Last", "Последняя", pages - 1],
	]:
		if spec[1] == "Next":
			_cell(strip, "%d / %d" % [current + 1, pages], 105, INK, 16, true)
		var button: Button = hub.action(strip, spec[0], _turn.bind(ui, spec[3]), false, false, 38)
		button.name = "AimLadder" + spec[1]
		button.tooltip_text = spec[2] + " страница"
		button.custom_minimum_size.x = 48
		button.add_theme_font_size_override("font_size", 22)
		button.size_flags_horizontal = Control.SIZE_FILL
		button.disabled = spec[3] < 0 or spec[3] >= pages or spec[3] == current

# The builder is short-lived; the buttons must outlive it.
static func _turn(ui, index: int) -> void:
	if index == int(ui.get_meta("aim_ladder_page", 0)):
		return
	ui.set_meta("aim_ladder_page", index)
	ui._show_page("AIM")

func _box(parent: Control, fill: Color, x: int, y: int, frame: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = LINE
	if frame:
		skin.set_border_width_all(1)
		skin.set_corner_radius_all(10)
	skin.content_margin_left = x
	skin.content_margin_right = x
	skin.content_margin_top = y
	skin.content_margin_bottom = y
	panel.add_theme_stylebox_override("panel", skin)
	parent.add_child(panel)
	return hub.column(panel, 0)

func _text(parent: Control, caption: String, font_size: int, ink: Color, bold := false) -> Label:
	var label: Label = hub.label(caption, font_size, ink)
	if bold:
		label.add_theme_font_override("font", BOLD)
	label.clip_text = false
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

func _cell(parent: Control, caption: String, width: float, ink := INK, font_size := 17, bold := false) -> Label:
	var label: Label = hub.label(caption, font_size, ink)
	if bold:
		label.add_theme_font_override("font", BOLD)
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if width == 0:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label
