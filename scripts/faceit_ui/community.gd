extends "res://scripts/faceit_ui/kit.gd"

static func _community_surface(parent: Control, fill: Color, edge: Color, minimum: float = 0.0, accent: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = minimum
	var skin := MatchmakingDesign.skin(fill, edge, 10, 11, accent)
	panel.add_theme_stylebox_override("panel", skin)
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	panel.add_child(body)
	return body

static func _community_text(ui, parent: Control, value: String, size: int, tint: Color, strong: bool = false) -> Label:
	var item: Label = ui._label(value, size, tint, strong)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

static func _community_flow(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	parent.add_child(flow)
	return flow

static func _community_button(ui, parent: Control, value: String, action: Callable, primary: bool, disabled: bool, reason: String = "") -> Button:
	var button: Button = ui._button(value, action, primary)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(120, 36)
	button.disabled = disabled
	parent.add_child(button)
	if disabled and not reason.is_empty():
		RuntimeUI.set_button_hint(button, reason)
	return button

static func _community_requirement(ui, parent: Control, caption: String, value: String, met: bool) -> void:
	var cell := _community_surface(parent, Color("#161616"), Color("#383838"), 130)
	_community_text(ui, cell, caption, 12, MUTED, true)
	_community_text(ui, cell, value, 21, WHITE, true)
	_community_text(ui, cell, "ВЫПОЛНЕНО" if met else "НЕ ВЫПОЛНЕНО", 12, Color("#69d6a5") if met else Color("#ff9251"), true)

static func _community_progress(ui, parent: Control, caption: String, current: int, goal: int, tint: Color) -> void:
	var value := "%d / %d" % [current, goal] if current <= goal else "%d · цель %d" % [current, goal]
	_community_text(ui, parent, "%s  ·  %s" % [caption, value], 14, WHITE, true)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = goal
	bar.value = clampi(current, 0, goal)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("background", MatchmakingDesign.skin(Color("#101010"), Color("#343434"), 3, 0))
	bar.add_theme_stylebox_override("fill", MatchmakingDesign.skin(tint, tint, 3, 0))
	parent.add_child(bar)

static func community(ui, parent: Control = null) -> void:
	if parent == null: parent = ui.page_container
	var s := Rules.social(ui.career)
	var q: Dictionary = s["qualification"]
	var joined := str(s["community"])
	var status := str(q.get("status", "NOT ENTERED"))
	var busy: bool = ui.match_busy or ui.activity_busy
	var locked := status == "ACTIVE"
	var busy_reason := "Сначала заверши текущее занятие." if busy else ("Нельзя сменить сообщество во время отбора." if locked else "")
	var season := Rules.season_number(ui.career)
	var attempt_used := int(q.get("season", 0)) == season
	var elo := int(ui.career.get("elo", 0))
	var matches := int(ui.career.get("matches", 0))
	var played := int(q.get("played", 0))
	var wins := int(q.get("wins", 0))
	var orange := Color("#ff5500")
	var success := Color("#69d6a5")

	var hero := _community_surface(parent, Color("#231b17"), Color("#784125"), 0, true)
	var hero_row := _community_flow(hero)
	var intro := VBoxContainer.new()
	intro.custom_minimum_size.x = 320
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.size_flags_stretch_ratio = 4.0
	intro.add_theme_constant_override("separation", 3)
	hero_row.add_child(intro)
	_community_text(ui, intro, "FACEIT  /  СООБЩЕСТВА  /  СЕЗОН %d" % season, 12, Color("#ff9251"), true)
	_community_text(ui, intro, "Найди свою команду", 29, WHITE, true)
	_community_text(ui, intro, "Играй с единомышленниками и заслужи внимание скаутов.", 14, MUTED)
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 170
	nav.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nav.add_theme_constant_override("separation", 5)
	hero_row.add_child(nav)
	_community_button(ui, nav, "НАЙТИ ИГРОКОВ", Callable(ui, "_show_page").bind("LADDER"), false, false)
	var back := _community_button(ui, nav, "НАЗАД В FACEIT", Callable(ui, "_faceit_open_play"), false, busy, busy_reason)
	back.name = "FaceitSocialBack"
	if not ui.social_notice.is_empty():
		_community_text(ui, hero, ui.social_notice, 13, success, true)

	# One population scan, not one full scan per card; UI-only, no world generation.
	var counts: Dictionary = {}
	for community_name in Rules.COMMUNITIES:
		counts[community_name] = 0
	for person in ui.career.get("faceit_players", []):
		if not person is Dictionary: continue
		var id := str(person.get("id", ""))
		if id.is_empty() or id == "you": continue
		var assigned := Rules.community_for(id)
		counts[assigned] = int(counts.get(assigned, 0)) + 1

	var section := _community_flow(parent)
	var heading := _community_text(ui, section, "Любительские сообщества", 22, WHITE, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var membership := _community_text(ui, section, "Твоё сообщество: %s" % (joined if not joined.is_empty() else "не выбрано"), 14, Color("#ff9251"), true)
	membership.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	membership.autowrap_mode = TextServer.AUTOWRAP_OFF
	var clubs := _community_flow(parent)
	var descriptors := {
		"OPEN MIX": ["01 / MIX", "Открытое сообщество для знакомств и совместной игры.", Color("#ff5500")],
		"TACTICAL HUB": ["02 / HUB", "Площадка для поиска партнёров по командной игре.", Color("#75b8ff")],
		"NIGHT OWLS": ["03 / NIGHT", "Сообщество для тех, кто ищет компанию на FACEIT.", Color("#b39bf7")]
	}
	for community_name in Rules.COMMUNITIES:
		var name := str(community_name)
		var selected := joined == name
		var details: Array = descriptors.get(name, ["FACEIT", "Любительское сообщество FACEIT.", orange])
		var tint: Color = details[2]
		var club := _community_surface(clubs, Color("#2a211c") if selected else Color("#1b1b1b"), orange if selected else tint.darkened(0.55), 220, true)
		club.name = "CommunityCard_" + name.replace(" ", "_")
		_community_text(ui, club, str(details[0]), 12, tint, true)
		_community_text(ui, club, name, 23, WHITE, true)
		_community_text(ui, club, str(details[1]), 14, MUTED)
		var actions := _community_flow(club)
		var population := _community_text(ui, actions, "%d игроков" % (int(counts.get(name, 0)) + int(selected)), 17, WHITE, true)
		population.autowrap_mode = TextServer.AUTOWRAP_OFF
		population.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var join := _community_button(ui, actions, "ТЫ УЧАСТНИК" if selected else ("СМЕНИТЬ СООБЩЕСТВО" if not joined.is_empty() else "ВСТУПИТЬ"), Callable(ui, "_join_community").bind(name), not selected and joined.is_empty(), busy or locked or selected, "Ты уже состоишь в этом сообществе." if selected else busy_reason)
		join.name = "CommunityJoin_" + name.replace(" ", "_")

	var lower := _community_flow(parent)
	var qualifier := _community_surface(lower, Color("#1b1b1b"), Color("#784125"), 390, true)
	_community_text(ui, qualifier, "ОТБОР  /  ПУТЬ К ПРОФИ", 12, Color("#ff9251"), true)
	_community_text(ui, qualifier, "Отбор перспективных игроков", 24, WHITE, true)
	_community_text(ui, qualifier, "Выиграй 3 из следующих 5 матчей FACEIT. Одна попытка в сезон.", 15, MUTED)
	var requirements := _community_flow(qualifier)
	_community_requirement(ui, requirements, "РЕЙТИНГ ELO", "%d / 1400" % elo, elo >= 1400)
	_community_requirement(ui, requirements, "МАТЧИ FACEIT", "%d / 15" % matches, matches >= 15)
	_community_requirement(ui, requirements, "СООБЩЕСТВО", "Есть" if not joined.is_empty() else "Нет", not joined.is_empty())
	var status_text: String = {"ACTIVE":"Отбор в процессе", "QUALIFIED":"Отбор пройден", "FAILED":"Отбор не пройден"}.get(status, "Отбор не начат")
	var status_tint := success if status == "QUALIFIED" else (RED if status == "FAILED" else (orange if locked else MUTED))
	_community_text(ui, qualifier, status_text + (" · сезон %d" % int(q.get("season", 0)) if int(q.get("season", 0)) > 0 else "") + " · наград: %d" % int(s["qualification_titles"]), 14, status_tint, true)
	var progress_row := _community_flow(qualifier)
	for item in [["Матчи отбора", played, 5, orange], ["Победы", wins, 3, success]]:
		var progress_column := VBoxContainer.new()
		progress_column.custom_minimum_size.x = 145
		progress_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress_column.add_theme_constant_override("separation", 3)
		progress_row.add_child(progress_column)
		_community_progress(ui, progress_column, str(item[0]), int(item[1]), int(item[2]), item[3])
	var reason := ""
	if busy: reason = "Сначала заверши текущее занятие."
	elif joined.is_empty(): reason = "Вступи в одно из сообществ выше."
	elif elo < 1400: reason = "Не хватает %d ELO для допуска." % (1400 - elo)
	elif matches < 15: reason = "Осталось сыграть %d матчей FACEIT." % (15 - matches)
	elif locked: reason = "Отбор уже идёт: играй следующие матчи FACEIT."
	elif attempt_used: reason = "Попытка в этом сезоне уже использована."
	var enter := _community_button(ui, qualifier, "НАЧАТЬ ОТБОР" if not locked else "ОТБОР В ПРОЦЕССЕ", Callable(ui, "_enter_qualification"), true, not reason.is_empty(), reason)
	enter.name = "CommunityQualificationEnter"
	_community_text(ui, qualifier, reason if not reason.is_empty() else "Все условия выполнены. Можно начать отбор.", 14, Color("#ff9251") if not reason.is_empty() else success, true)
	var scout_until := QualificationIdentity.until(ui.career, "you", int(ui.career["day"]), q)
	if scout_until > 0:
		_community_text(ui, qualifier, "Личный приоритет скаутинга до дня %d. Обычные условия допуска действуют." % scout_until, 13, success, true)

	var own := _community_surface(lower, Color("#1b1b1b"), Color("#393939"), 250)
	_community_text(ui, own, "МОЁ СООБЩЕСТВО", 12, MUTED, true)
	if joined.is_empty():
		_community_text(ui, own, "Ты пока не участник", 22, WHITE, true)
		_community_text(ui, own, "Выбери одно из трёх сообществ. После вступления здесь появятся твой прогресс и игроки сообщества.", 14, MUTED)
		return
	_community_text(ui, own, joined, 23, WHITE, true)
	var progress: Dictionary = s["community_stats"].get(joined, {})
	var points := int(progress.get("points", 0))
	var rank := Rules.community_rank(points)
	var rank_text: String = {"CORE MEMBER":"Активист", "REGULAR":"Постоянный участник", "NEW MEMBER":"Новичок"}.get(rank, rank)
	_community_text(ui, own, rank_text + " · %d очков" % points, 18, success, true)
	_community_text(ui, own, "Победы: %d / %d матчей" % [int(progress.get("wins", 0)), int(progress.get("played", 0))], 14, MUTED)
	_community_text(ui, own, "Игроки сообщества", 17, WHITE, true)
	var shown := 0
	for person in World.ladder(ui.career):
		var id := str(person["id"])
		if id == "you" or Rules.community_for(id) != joined or Rules.is_blocked(ui.career, id): continue
		var profile: Button = ui._profile_button(id, "%s · %d ELO · %s" % [person["name"], person["elo"], ui._t(str(person.get("preferred_role", "")))], 30,120,"",true)
		profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		own.add_child(profile)
		shown += 1
		if shown >= 5: break
	if shown == 0:
		_community_text(ui, own, "Нет доступных профилей сообщества.", 14, MUTED)
	_community_button(ui, own, "ПОКИНУТЬ СООБЩЕСТВО", Callable(ui, "_join_community").bind(""), false, busy or locked, busy_reason)
