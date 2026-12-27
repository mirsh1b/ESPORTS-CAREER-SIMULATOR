extends RefCounted

const Art = preload("res://scripts/visual_assets.gd")
const Clubs = preload("res://scripts/game_data.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Awards = preload("res://scripts/annual_awards.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const Relay = preload("res://scripts/link_sections/relay_sections.gd")
const Desk = preload("res://scripts/link_workspace_ui.gd")

const GOLD := Color("#ebc57f")
const SILVER := Color("#c4cce1")
const BRONZE := Color("#dca984")
const PODIUM_TONES := [GOLD, SILVER, BRONZE]
const RANK_HEAD := ["RTG", "Карты", "MVP", "Титулы", "Очки"]
const RANK_WIDTH := [54, 60, 48, 67, 64]

static func build(ui, parent: Control = null) -> void:
	var target: Control = parent if parent != null else ui.page_container
	var root := Desk.v(target, 10)
	root.name = "LinkAwardsContent"
	var c: Dictionary = ui.career
	var state := Awards.state(c)
	var current_year := Awards.year_at(int(c["day"]))
	var choices: Array[int] = [current_year]
	for saved_year in state["years"]:
		var option := int(saved_year)
		if option > 0 and not choices.has(option):
			choices.append(option)
	choices.sort()
	choices.reverse()
	var year: int = ui.awards_year
	if not choices.has(year):
		year = current_year
		ui.awards_year = year
	var live := year == current_year
	var archive: Dictionary = state["years"].get(str(year), {})
	var space: float = float(target.get_meta("link_content_width", Layout.workspace_size(ui).x))
	var relay:=target.has_meta("link_content_width")
	var destinations: GridContainer
	if relay:
		_relay_year(ui,root,choices,year,current_year)
		destinations=Relay.deck(root,4,185)
		destinations.name="LinkAwardsDestinations"
	else:
		_header(ui, root, choices, year, current_year, space)
	var pages := Layout.workspace_tabs(ui, root, "AnnualAwards", ["Рейтинг", "Награды", "Зал славы", "Моя карьера"])
	var tabs := pages[0].get_parent() as TabContainer
	_tabs_skin(tabs)
	if relay:
		tabs.tabs_visible=false
		var group:=ButtonGroup.new()
		var sources: Array=[["AWARDS","Рейтинг года","Топ-20 и условия отбора"],["BOOKMARK","Награды","Титулы и турнирные MVP"],["PARTNERS","Зал славы","История прошедших сезонов"],["LINK_PROFILE","Моя карьера","Личные достижения"]]
		for i in sources.size():
			var entry: Array=sources[i]
			var pick:=Relay.destination(destinations,"LinkAwardSection%d"%i,entry[0],entry[1],entry[2],func(): tabs.current_tab=i)
			pick.toggle_mode=true
			pick.button_group=group
			pick.set_pressed_no_signal(i==tabs.current_tab)
		tabs.tab_changed.connect(func(index: int):
			if index>=0 and index<destinations.get_child_count(): destinations.get_child(index).set_pressed_no_signal(true))
	for page in pages:
		page.add_theme_constant_override("separation", 9)
	# Expensive archive rows and portraits belong to the tab the player opens.
	var fill_page := func(index: int):
		var page := pages[index]
		if page.get_child_count() > 0:
			return
		match index:
			0: _leaderboard(ui, page, c, state, archive, year, live)
			1: _honors(ui, page, c, archive, year, live)
			2: _hall(ui, page, c, state)
			3: _my_career(ui, page, c, state)
	tabs.tab_changed.connect(fill_page)
	fill_page.call(tabs.current_tab)

# Live seasons and archived summaries share one real season selector.
static func _relay_year(ui,root: Control,choices: Array[int],year: int,current: int) -> void:
	var strip:=_panel(root,Desk.SURFACE,Desk.LINE,14,7,10)
	strip.name="CyberAwardYear"
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",12)
	strip.add_child(flow)
	var heading:=_text(flow,"Сезон",15,Desk.TEXT,true)
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var picker:=OptionButton.new()
	picker.name="LinkAwardsYear"
	picker.fit_to_longest_item=false
	Desk.action(picker,false,"",104)
	picker.custom_minimum_size.y=34
	picker.tooltip_text="Текущий сезон или сохранённый год"
	picker.accessibility_name="Год рейтинга и наград"
	for option in choices: picker.add_item(str(option))
	picker.select(choices.find(year))
	flow.add_child(picker)
	_badge(flow,"Идёт сезон" if year==current else "Архив",Desk.MINT if year==current else Desk.ACCENT)
	picker.item_selected.connect(func(index: int):
		if index<0 or index>=choices.size(): return
		ui.awards_year=choices[index]
		ui._show_page("AWARDS"))

static func _text(parent: Control, value: String, px: int, tint: Color = Desk.TEXT,
		strong: bool = false, wrap: bool = false) -> Label:
	var label := Desk.line(parent, value, px, tint)
	if strong:
		label.add_theme_font_override("font", Layout.strong_font(parent.get_theme_default_font()))
	if wrap:
		label.clip_text = false
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label.tooltip_text = value
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label

static func _panel(parent: Control, fill: Color, edge: Color = Desk.LINE,
		pad_x: int = 14, pad_y: int = 10, radius: int = 11) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Desk.box(fill, edge, pad_x, pad_y, radius))
	parent.add_child(panel)
	return panel

static func _card(parent: Control, fill: Color = Desk.SURFACE, edge: Color = Desk.LINE, gap: int = 6) -> VBoxContainer:
	return Desk.v(_panel(parent, fill, edge), gap)

static func _badge(parent: Control, value: String, tone: Color, width: int = 0) -> void:
	var badge := _panel(parent, Desk.WELL.lerp(tone, 0.13), Desk.LINE.lerp(tone, 0.34), 8, 3, 5)
	badge.custom_minimum_size.x = float(width)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var text := _text(badge, value, 14, tone, true)
	text.clip_text = false
	text.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func _width_watch(holder: Control, change: Callable) -> void:
	var update := func():
		if is_instance_valid(holder) and holder.is_inside_tree() and not holder.is_queued_for_deletion() and holder.size.x > 0.0:
			change.call(holder.size.x)
	holder.resized.connect(update)
	# A tab may still be hidden when its original minimum size is allocated.
	holder.visibility_changed.connect(update)
	update.call_deferred()

static func _grid(parent: Control, wide: int, tight: int, threshold: float) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = tight
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	_width_watch(grid, func(width: float):
		var columns := wide if width >= threshold else tight
		if grid.columns != columns:
			grid.columns = columns)
	return grid

static func _hero_icon(parent: Control) -> void:
	var icon := _panel(parent, Desk.WELL.lerp(GOLD, 0.07), Desk.LINE.lerp(GOLD, 0.27), 10, 10, 10)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Desk.glyph(icon, "AWARDS", 35, GOLD)

static func _header(ui, root: Control, choices: Array[int], year: int, current: int, space: float) -> void:
	var panel := _panel(root, Color("#242030"), Desk.LINE.lerp(Desk.ACCENT, 0.24), 16, 11, 12)
	var composition := BoxContainer.new()
	composition.vertical = space < 680.0
	composition.add_theme_constant_override("separation", 11)
	panel.add_child(composition)
	var identity := Desk.h(composition, 12)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_icon(identity)
	var copy := Desk.v(identity, 2)
	_text(copy, "LINK  /  КАРЬЕРА", 13, Desk.ACCENT, true)
	var title := _text(copy, "Награды и зал славы", 34 if space >= 680.0 else 28, Desk.TEXT, true, true)
	_text(copy, "Годовой топ-20, турнирные MVP и твои достижения.", 15, Desk.DIM, false, true)
	var control := _card(composition, Desk.WELL)
	control.get_parent().name = "CyberAwardYear"
	var control_panel := control.get_parent() as PanelContainer
	control_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	control_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var year_label := _text(control, "Год рейтинга и наград", 14, Desk.DIM, true, true)
	year_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var year_row := Desk.h(control, 8)
	var picker := OptionButton.new()
	picker.name = "LinkAwardsYear"
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Desk.action(picker, false, "", 87)
	picker.custom_minimum_size.y = 34.0
	picker.tooltip_text = "Текущий год и сохранённые итоги прошлых лет"
	for option in choices:
		picker.add_item(str(option))
	picker.select(choices.find(year))
	picker.get_popup().add_theme_stylebox_override("panel", Desk.box(Desk.LIFT, Desk.LINE, 8, 6, 8))
	picker.get_popup().add_theme_stylebox_override("hover", Desk.box(Color("#3a304f"), Desk.ACCENT, 8, 6, 7))
	picker.get_popup().add_theme_font_size_override("font_size", 16)
	year_row.add_child(picker)
	_badge(year_row, "Идёт сезон" if year == current else "Итоги года", Desk.MINT if year == current else Desk.ACCENT)
	picker.item_selected.connect(func(index: int):
		if index < 0 or index >= choices.size():
			return
		ui.awards_year = choices[index]
		ui._show_page("AWARDS"))
	_width_watch(panel, func(width: float):
		var tight := width < 680.0
		composition.vertical = tight
		var title_size := 28 if tight else 34
		if title.get_theme_font_size("font_size") != title_size:
			title.add_theme_font_size_override("font_size", title_size)
		control_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if tight else Control.SIZE_SHRINK_END)

static func _tabs_skin(tabs: TabContainer) -> void:
	tabs.add_theme_stylebox_override("panel", Desk.box(Desk.BG, Desk.LINE, 9, 9, 10))
	var bar := tabs.get_tab_bar()
	var active := Desk.box(Desk.LIFT, Desk.ACCENT, 12, 8, 7)
	active.set_border_width_all(0)
	active.border_width_bottom = 2
	bar.add_theme_stylebox_override("tab_selected", active)
	bar.add_theme_stylebox_override("tab_unselected", Desk.box(Desk.WELL, Desk.LINE, 12, 8, 7))
	bar.add_theme_stylebox_override("tab_hovered", Desk.box(Color("#312944"), Desk.ACCENT, 12, 8, 7))
	bar.add_theme_font_size_override("font_size", 16)
	bar.add_theme_color_override("font_selected_color", Desk.TEXT)
	bar.add_theme_color_override("font_hovered_color", Desk.TEXT)
	bar.add_theme_color_override("font_unselected_color", Desk.DIM)
	tabs.add_theme_color_override("font_selected_color", Desk.TEXT)
	tabs.add_theme_color_override("font_unselected_color", Desk.DIM)

static func _player(ui, parent: Control, id: String, nickname: String, portrait: int = 32) -> Button:
	var player: Button = ui._profile_button(id, nickname, portrait, 92)
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	player.add_theme_font_size_override("font_size", 16)
	player.add_theme_stylebox_override("normal", Desk.box(Desk.WELL, Color.TRANSPARENT, 6, 3, 7))
	player.add_theme_stylebox_override("hover", Desk.box(Color("#352b4b"), Desk.ACCENT, 6, 3, 7))
	player.add_theme_stylebox_override("pressed", Desk.box(Color("#3e3155"), Desk.ACCENT, 6, 3, 7))
	player.add_theme_stylebox_override("focus", Desk.box(Color.TRANSPARENT, Desk.ACCENT, 6, 3, 7))
	player.add_theme_stylebox_override("disabled", Desk.box(Desk.WELL, Color.TRANSPARENT, 6, 3, 7))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		player.add_theme_color_override(color_name, Desk.TEXT if not player.disabled else Desk.DIM)
	if player.disabled:
		player.tooltip_text = "%s · Профиль недоступен" % nickname
	parent.add_child(player)
	return player

static func _pager(ui, parent: Control, key: String, height: float) -> VBoxContainer:
	var rows := Layout.bounded_list(parent, height, key)
	rows.add_theme_constant_override("separation", 4)
	var pager := rows.get_parent()
	if is_instance_valid(ui.page_scroll):
		pager.call("fit_to_viewport", ui.page_scroll, 22.0)
	return rows

static func _metric(parent: Control, value: String, title: String, tone: Color = Desk.TEXT) -> void:
	var card := _card(parent, Desk.WELL)
	_text(card, value, 26, tone, true)
	_text(card, title, 14, Desk.DIM, false, true)

static func _empty(parent: Control, title: String, explanation: String) -> void:
	var box := _card(parent, Desk.WELL)
	_text(box, title, 19, Desk.TEXT, true, true)
	_text(box, explanation, 15, Desk.DIM, false, true)

static func _leaderboard(ui, page: Control, c: Dictionary, state: Dictionary, archive: Dictionary,
		year: int, live: bool) -> void:
	var rows := Awards.standings(c, year)
	var cards := _card(page)
	cards.get_parent().name = "CyberAnnualTop"
	var summary := Desk.h(cards, 10)
	_text(summary, "Годовой топ-20", 25, Desk.TEXT, true, true)
	var participants := "Прошли отбор: %d" % int(archive.get("eligible", rows.size()))
	if not live and not archive.has("eligible"):
		participants = "В архиве: %d" % rows.size()
	_badge(summary, participants, Desk.ACCENT)
	if rows.is_empty():
		_rank_empty(cards, c, state, year, live)
		return

	_text(cards, "Отбор: карт — %d, турниров — %d. Учитываются завершённые официальные кубки; T1 весит больше." % [Awards.MIN_MAPS, Awards.MIN_EVENTS],
			14, Desk.DIM, false, true)
	var podium := _grid(cards, 3, 1, 650.0)
	for i in range(mini(3, rows.size())):
		_podium(ui, podium, rows[i], i, live)
	var header := _rank_header(cards)
	var listing := _pager(ui, cards, "AnnualTopRows", 245.0)
	var layouts: Array[Dictionary] = []
	for i in range(mini(20, rows.size())):
		layouts.append(_rank_row(ui, listing, i, rows[i]))
	_width_watch(cards, func(width: float):
		var stacked := width < 600.0
		header.visible = not stacked
		for view in layouts:
			var row: BoxContainer = view["row"]
			var numbers: HBoxContainer = view["numbers"]
			var detail: Label = view["detail"]
			numbers.visible = not stacked
			detail.visible = stacked
			row.vertical = stacked)

static func _rank_empty(parent: Control, c: Dictionary, state: Dictionary, year: int, live: bool) -> void:
	var cups := Awards.events(c, year).size()
	_empty(parent, "В рейтинге пока нет игроков" if live else "В этом году никто не прошёл отбор",
			"Зачтено турниров: %d. Для топ-20 учитываются только завершённые официальные кубки; T1 весит больше." % cups)
	var progress := _grid(parent, 2, 1, 635.0)
	parent.add_theme_constant_override("separation",16)
	# Archived boards contain only qualified players; unknown past progress
	# must not be presented as zero or reconstructed from recent matches.
	var your_year: Dictionary = state["active"].get(str(year), {}).get("players", {}).get("you", {}) if live else {}
	_eligibility(progress, "Карты в зачёт", Awards.MIN_MAPS, int(your_year.get("maps", 0)), live)
	_eligibility(progress, "Завершённые турниры", Awards.MIN_EVENTS, int(your_year.get("events", 0)), live)
	if live:
		_text(parent, "Показан твой прогресс по уже зачтённым кубкам. Итоги подводятся 1 января.", 14, Desk.DIM, false, true)

static func _eligibility(parent: Control, title: String, threshold: int, actual: int, live: bool) -> void:
	var card := _card(parent, Desk.WELL, Desk.LINE, 14)
	card.get_parent().custom_minimum_size.y=210
	card.alignment=BoxContainer.ALIGNMENT_CENTER
	Desk.glyph(card,"AWARDS",42,GOLD if live and actual>=threshold else Desk.ACCENT)
	_text(card, "%d / %d" % [actual, threshold] if live else "Минимум %d" % threshold, 25, Desk.ACCENT, true)
	_text(card, title, 15, Desk.DIM, false, true)
	if not live:
		return
	var bar := ProgressBar.new()
	_text(card, "Условие выполнено" if actual>=threshold else "Осталось до отбора  ·  %d"%(threshold-actual), 15, Desk.DIM)
	bar.name = "AnnualEligibility"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = 5.0
	bar.max_value = float(threshold)
	bar.value = float(actual)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", Desk.box(Desk.LIFT, Color.TRANSPARENT, 0, 0, 3))
	bar.add_theme_stylebox_override("fill", Desk.box(Desk.ACCENT, Color.TRANSPARENT, 0, 0, 3))
	card.add_child(bar)

static func _podium(ui, parent: Control, p: Dictionary, index: int, live: bool) -> void:
	var tone: Color = PODIUM_TONES[index]
	var card := _card(parent, Desk.WELL.lerp(tone, 0.06), Desk.LINE.lerp(tone, 0.32))
	var lead := Desk.h(card, 8)
	_badge(lead, "#%d" % (index + 1), tone, 38)
	_text(lead, ("Лидер гонки" if live else "Игрок года") if index == 0 else "%d-е место" % (index + 1),
			14, tone, true)
	_player(ui, card, str(p["id"]), str(p["name"]), 38)
	_text(card, "%.1f очк.  ·  %.2f RTG" % [float(p.get("score", 0.0)), float(p.get("rating", 0.0))], 15, Desk.DIM)

static func _rank_number(parent: Control, value: String, width: int, color: Color, strong: bool) -> void:
	var cell := _text(parent, value, 15, color, strong)
	cell.size_flags_horizontal = Control.SIZE_SHRINK_END
	cell.custom_minimum_size.x = float(width)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

static func _rank_header(parent: Control) -> PanelContainer:
	var panel := _panel(parent, Desk.LIFT, Color.TRANSPARENT, 9, 5, 6)
	var line := Desk.h(panel, 7)
	var id := Desk.h(line, 7)
	id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rank_number(id, "#", 40, Desk.DIM, true)
	_text(id, "Игрок", 14, Desk.DIM, true)
	var values := Desk.h(line, 7)
	for i in range(RANK_HEAD.size()):
		_rank_number(values, RANK_HEAD[i], RANK_WIDTH[i], Desk.DIM, true)
	panel.hide()
	return panel

static func _rank_row(ui, parent: Control, index: int, p: Dictionary) -> Dictionary:
	var rank: int = int(p.get("rank", index + 1))
	var own := str(p["id"]) == "you"
	var rank_color: Color = PODIUM_TONES[index] if index < PODIUM_TONES.size() else Desk.DIM
	var panel := _panel(parent, Color("#292138") if own else Desk.WELL if index % 2 == 0 else Desk.SURFACE,
		Desk.ACCENT if own else Color.TRANSPARENT, 9, 4, 6)
	var row := BoxContainer.new()
	row.vertical = true
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)
	var identity := Desk.h(row, 7)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badge(identity, str(rank), rank_color, 40)
	_player(ui, identity, str(p["id"]), str(p["name"]))
	if own:
		_badge(identity, "Ты", Desk.ACCENT)
	var numbers := Desk.h(row, 7)
	var values := ["%.2f" % float(p.get("rating", 0)), str(p.get("maps", 0)),
		str(p.get("mvps", 0)), str(p.get("titles", 0)), "%.1f" % float(p.get("score", 0))]
	for i in range(values.size()):
		_rank_number(numbers, values[i], RANK_WIDTH[i], Desk.ACCENT if i == 0 else GOLD if i == 4 else Desk.TEXT, i in [0, 4])
	numbers.hide()
	var detail := _text(row, "%s RTG  ·  Карт: %s  ·  MVP: %s  ·  Титулы: %s  ·  %s очк." %
			[values[0], values[1], values[2], values[3], values[4]], 14, Desk.DIM, false, true)
	return {"row": row, "numbers": numbers, "detail": detail}

static func _honors(ui, page: Control, c: Dictionary, archive: Dictionary, year: int, live: bool) -> void:
	var annually := _card(page)
	var headline := Desk.h(annually, 8)
	_text(headline, "Награды года", 24, Desk.TEXT, true, true)
	_badge(headline, str(year), Desk.ACCENT)
	if live:
		_empty(annually, "Итоги ещё не подведены",
				"Игрока года, лучшего молодого игрока и команду года определят 1 января. MVP завершённых кубков уже видны ниже.")
	elif archive.is_empty():
		_empty(annually, "Архив не содержит итогов", "Награды не восстанавливаются по неполной истории.")
	else:
		var covers := _grid(annually, 3, 1, 675.0)
		var top: Array = archive.get("top", [])
		var winner: Dictionary = top[0] if not top.is_empty() else {}
		_player_honor(ui, covers, "Игрок года", winner, "%.2f RTG" % float(winner["rating"]) if winner.has("rating") else "")
		var young: Dictionary = archive.get("young", {})
		_player_honor(ui, covers, "Лучший молодой игрок", young, "Возраст в архиве: %d" % int(young["age"]) if young.has("age") else "")
		var tag := str(archive.get("team", ""))
		var team := _card(covers, Desk.WELL)
		_text(team, "Команда года", 15, GOLD, true, true)
		if tag.is_empty():
			_text(team, "Не присуждена", 16, Desk.DIM, true, true)
		else:
			var line := Desk.h(team, 8)
			if not Art.ClubMarks.resolve(tag).is_empty():
				line.add_child(Art.view(Art.logo(tag), Vector2(32, 32)))
			else:
				Desk.glyph(line, "TEAM", 27, Desk.ACCENT)
			_text(line, Clubs.club_display_name(tag), 18, Desk.TEXT, true, true)

	var medals := _card(page)
	_text(medals, "MVP турниров", 23, Desk.TEXT, true, true)
	var events := Awards.events(c, year)
	if events.is_empty():
		_empty(medals, "Пока без медалей", "Здесь появятся MVP официальных кубков, для которых полностью записаны результаты.")
		return
	_text(medals, "Последние %d из %d · %d" % [mini(20, events.size()), events.size(), year], 14, Desk.DIM)
	var listing := _pager(ui, medals, "AnnualMvpRows", 222.0)
	for i in range(mini(20, events.size())):
		_medal_row(ui, listing, events[i])

static func _player_honor(ui, parent: Control, title: String, person: Dictionary, detail: String) -> void:
	var card := _card(parent, Desk.WELL)
	_text(card, title, 15, GOLD, true, true)
	if person.is_empty():
		_text(card, "Не присуждена", 16, Desk.DIM, true, true)
	else:
		_player(ui, card, str(person["id"]), str(person["name"]), 35)
		if not detail.is_empty():
			_text(card, detail, 14, Desk.DIM, false, true)

static func _event_title(event: Dictionary) -> String:
	var title := str(event.get("name", "Официальный кубок"))
	var edition := int(event.get("edition", 0))
	return "%s  #%d" % [title, edition] if edition > 0 else title

static func _event_date(event: Dictionary) -> String:
	var day := int(event.get("day", 0))
	if day < 1:
		return ""
	var stamp := Dates.date(day)
	return "%02d.%02d.%04d" % [int(stamp["day"]), int(stamp["month"]), int(stamp["year"])]

static func _medal_row(ui, parent: Control, event: Dictionary) -> void:
	var person: Dictionary = event.get("mvp", {})
	var own := str(person.get("id", "")) == "you"
	var tile := _card(parent, Color("#292138") if own else Desk.WELL, Desk.ACCENT if own else Desk.LINE, 3)
	var fixture := Desk.h(tile, 7)
	var tier := str(event.get("tier", ""))
	if not tier.is_empty():
		_badge(fixture, tier, Desk.ACCENT)
	_text(fixture, _event_title(event), 17, Desk.TEXT, true, true)
	if person.has("rating"):
		_badge(fixture, "%.2f RTG" % float(person["rating"]), GOLD)
	var recipient := Desk.h(tile, 8)
	_player(ui, recipient, str(person.get("id", "")), str(person.get("name", "Нет записи об игроке")))
	var date := _event_date(event)
	if not date.is_empty():
		_badge(recipient, date, Desk.DIM)

static func _hall(ui, page: Control, c: Dictionary, state: Dictionary) -> void:
	var rules := _card(page)
	var bar := Desk.h(rules, 8)
	_text(bar, "Зал славы", 24, Desk.TEXT, true, true)
	_badge(bar, "Легенд: %d" % state["hall"].size(), Desk.ACCENT)
	_text(rules, "Достаточно выполнить одно из условий. Итоги карьеры проверяются при закрытии года.", 15, Desk.DIM, false, true)
	# Mirrors Awards.close_before; the actual eligibility decision stays there.
	var routes := _grid(rules, 3, 1, 690.0)
	_hall_route(routes, "2 × #1", "Дважды стать игроком года.")
	_hall_route(routes, "5 лет в топ-20", "Из них не менее 2 сезонов в топ-5.")
	_hall_route(routes, "3 года в топ-20", "Плюс 6 MVP и 3 титула турниров T1.")
	var hall := _card(page)
	_text(hall, "Участники зала славы", 20, Desk.TEXT, true, true)
	var legends: Array = state["hall"].values()
	legends.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["year"]) < int(b["year"]) if int(a["year"]) != int(b["year"]) else str(a["id"]) < str(b["id"]))
	if legends.is_empty():
		_empty(hall, "Пока нет участников", "Список появится, когда первый игрок выполнит одно из условий.")
		return
	var listing := _pager(ui, hall, "AnnualHallRows", 230.0)
	for legend in legends:
		var id := str(legend["id"])
		var h := Awards.honors(c, id)
		var tile := _card(listing, Desk.WELL, Desk.LINE, 4)
		var line := Desk.h(tile, 8)
		_badge(line, str(legend["year"]), GOLD)
		_player(ui, line, id, str(legend["name"]))
		_text(tile, "#1: %d  ·  Лет в топ-20: %d  ·  MVP: %d" % [int(h.get("number_one", 0)), int(h.get("top20", 0)), int(h.get("mvps", 0))], 14, Desk.DIM, false, true)

static func _hall_route(parent: Control, title: String, detail: String) -> void:
	var card := _card(parent, Desk.WELL)
	_text(card, title, 20, Desk.ACCENT, true, true)
	_text(card, detail, 15, Desk.DIM, false, true)

static func _my_career(ui, page: Control, c: Dictionary, state: Dictionary) -> void:
	var personal := Awards.honors(c, "you")
	var totals := _card(page)
	var headline := Desk.h(totals, 8)
	_text(headline, "Моя карьера", 24, Desk.TEXT, true, true)
	_badge(headline, "За все годы", Desk.ACCENT)
	var metrics := _grid(totals, 6, 2, 960.0)
	var best := int(personal.get("best_rank", 21))
	_metric(metrics, str(personal.get("mvps", 0)), "MVP турниров", GOLD)
	_metric(metrics, str(personal.get("titles", 0)), "Титулы", GOLD)
	_metric(metrics, str(personal.get("top20", 0)), "Лет в топ-20")
	_metric(metrics, str(personal.get("number_one", 0)), "Годовых #1")
	_metric(metrics, str(personal.get("young_awards", 0)), "Награды U21")
	_metric(metrics, "#%d" % best if best >= 1 and best <= 20 else "—", "Лучшее место")
	var career := _card(page)
	_text(career, "Летопись наград", 21, Desk.TEXT, true, true)
	var history := _personal_history(state)
	if history.is_empty():
		_empty(career, "Пока нет записей", "Здесь появятся твои турнирные MVP, места в итоговом топ-20, награды U21 и включение в зал славы.")
		return
	_text(career, "Сначала новые годы. Только записи из официального архива карьеры.", 14, Desk.DIM, false, true)
	var listing := _pager(ui, career, "AnnualCareerRows", 215.0)
	for event in history:
		var tile := _card(listing, Desk.WELL, Desk.LINE, 3)
		var heading := Desk.h(tile, 8)
		_badge(heading, str(event["year"]), Desk.ACCENT)
		_text(heading, str(event["title"]), 17, GOLD, true, true)
		var detail := str(event.get("detail", ""))
		if not detail.is_empty():
			_text(tile, detail, 15, Desk.DIM, false, true)

static func _personal_history(state: Dictionary) -> Array[Dictionary]:
	var years: Dictionary = state["years"]
	var active: Dictionary = state["active"]
	var hall: Dictionary = state["hall"].get("you", {})
	var hall_year := int(hall.get("year", 0))
	var seasons: Array[int] = []
	for key in years.keys() + active.keys():
		var year := int(key)
		if year > 0 and not seasons.has(year):
			seasons.append(year)
	if hall_year > 0 and not seasons.has(hall_year):
		seasons.append(hall_year)
	seasons.sort()
	seasons.reverse()
	var history: Array[Dictionary] = []
	for year in seasons:
		var key := str(year)
		var archive: Dictionary = years.get(key, {})
		if year == hall_year:
			history.append({"year": year, "title": "Включение в зал славы"})
		for row in archive.get("top", []):
			if str(row.get("id", "")) != "you":
				continue
			var rank := int(row.get("rank", 0))
			var title := "Игрок года" if rank == 1 else "Место #%d в топ-20" % rank if rank > 0 else "Годовой топ-20"
			var detail := "%.2f RTG" % float(row["rating"]) if row.has("rating") else ""
			history.append({"year": year, "title": title, "detail": detail})
			break
		var young: Dictionary = archive.get("young", {})
		if str(young.get("id", "")) == "you":
			history.append({"year": year, "title": "Лучший молодой игрок"})
		# Titles have a career total, but historical winners only store
		# the club, not the roster. Never assign those cups by current club.
		var source: Dictionary = archive if years.has(key) else active.get(key, {})
		for event in source.get("events", []):
			var person: Dictionary = event.get("mvp", {})
			if str(person.get("id", "")) != "you":
				continue
			var metadata := PackedStringArray([_event_title(event)])
			var tier := str(event.get("tier", ""))
			if not tier.is_empty():
				metadata.append(tier)
			var date := _event_date(event)
			if not date.is_empty():
				metadata.append(date)
			if person.has("rating"):
				metadata.append("%.2f RTG" % float(person["rating"]))
			history.append({"year": year, "title": "MVP турнира", "detail": "  ·  ".join(metadata)})
	return history

# Shared summary used by the small profile and career cards; independent of
# this workspace's layout or the active LINK tab.
static func _line(ui, parent: Control, message: String, color: Color) -> void:
	var label: Label = ui._label(message, 13, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

static func profile(ui, parent: Control, id: String) -> void:
	var h := Awards.honors(ui.career, id)
	if h.is_empty():
		_line(ui, parent, ui._t("No tracked tournament awards yet."), ui.MUTED)
		return
	_line(ui, parent, "%d MVP  ·  %d %s  ·  %d TOP 20  ·  %d #1  ·  %d U21" % [h["mvps"], h["titles"], ui._t("TITLES"), h["top20"], h["number_one"], h["young_awards"]], ui.ACCENT)
	if Awards.state(ui.career)["hall"].has(id):
		_line(ui, parent, "%s  ·  %d" % [ui._t("HALL OF FAME"), Awards.state(ui.career)["hall"][id]["year"]], ui.ACCENT)
