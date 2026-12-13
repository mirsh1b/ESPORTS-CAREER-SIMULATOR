extends Control
## Body of the two non-club directories. The parent owns the same HLTV
## masthead, tier selector and browser routes as the professional teams.
const K = preload("res://scripts/hltv_teams/kit.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Role = preload("res://scripts/role_choice.gd")
const EVENTS := {
	"DEBUT":["Дебют на FACEIT",K.GREEN],
	"PRO_DEBUT":["Дебют на про-сцене",K.SKY],
	"RETIREMENT":["Завершил карьеру",K.MUTED],
	"PRO_RETIREMENT":["Ушёл с про-сцены",K.GOLD],
	"CAREER_RETURN":["Возвращение",K.GREEN],
	"WORLD_CLASS":["Мировой класс",K.GOLD],
	"ELITE":["Элита",K.SKY],
}
const MIX_ROWS := 8
const FEED_ROWS := 8
const ARCHIVE_ROWS := 8
var model: Dictionary
var state: Dictionary
var send: Callable
var people := {}
var left: Panel
var right: Panel
var list: Control
var archive: ArchiveList
var open_button: Button
var archive_message: Label
var retired: Array = []
var filtered: Array = []
var entries: Array = []
var pagers := {}

func setup(section: String, data: Dictionary, preferences: Dictionary, route: Callable) -> void:
	model = data
	state = preferences
	send = route
	var w := roundf(size.x * 0.506)
	left = K.block(self, 0, 0, w, size.y, K.CARD, K.LINE, 16)
	right = K.block(self, w + 26, 0, size.x - w - 26, size.y, K.CARD, K.LINE, 16)
	if section == "MIXES":
		_mixes()
	else:
		_generations()

func _date(day: int) -> String:
	if day <= 0: return "—"
	var d := Dates.date(day)
	return "%02d.%02d.%04d" % [d.day, d.month, d.year]

func _person(id: String) -> Dictionary:
	if not people.has(id):
		people[id] = model.person.call(id)
	return people[id]

# Search can inspect all members, but portraits are fetched only for visible rows.
func _portrait(person: Dictionary) -> Texture2D:
	if person.available and not person.has("photo"):
		person.photo = person.portrait.call()
	return person.get("photo")

func _photo(parent: Control, person: Dictionary, x: float, y: float, side: float) -> void:
	var photo := K.block(parent, x, y, side, side, K.HIGH, K.CLEAR, 8)
	photo.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	if _portrait(person) != null:
		K.pic(photo, person.photo, 0, 0, side, side)
	else:
		K.txt(photo, str(person.name).left(1), 0, 0, side, side, 19, K.MUTED, true, K.MID)

func _search(parent: Control, x: float, y: float, width: float, key: String, caption: String, change: Callable) -> void:
	var field := LineEdit.new()
	field.name = key
	field.placeholder_text = caption
	field.clear_button_enabled = true
	field.text = str(state.get("query", ""))
	field.add_theme_font_override("font", K.REG)
	field.add_theme_font_size_override("font_size", 18)
	field.add_theme_color_override("font_color", K.WHITE)
	field.add_theme_color_override("font_placeholder_color", K.MUTED)
	for kind in ["normal", "focus"]:
		var shape := K.skin(K.DARK, K.SKY if kind == "focus" else K.LINE, 9)
		shape.content_margin_left = 48
		shape.content_margin_right = 14
		field.add_theme_stylebox_override(kind, shape)
	parent.add_child(field)
	K.place(field, x, y, width, 54)
	K.icon(field, "search", 16, 16, 22, K.MUTED)
	field.text_changed.connect(change)

func _empty(parent: Control, title: String, subtitle: String, glyph: String) -> void:
	var mid := parent.size * 0.5
	K.icon(parent, glyph, mid.x - 26, mid.y - 78, 52, K.DIM)
	K.txt(parent, title, 26, mid.y - 10, parent.size.x - 52, 40, 23, K.WHITE, true, K.MID)
	K.txt(parent, subtitle, 26, mid.y + 35, parent.size.x - 52, 35, 18, K.MUTED, false, K.MID)

# Reuse navigation controls when paging, including keyboard focus and the
# native archive selection. Store only UI preferences, never nodes, in state.
func _pager(parent: Control, prefix: String, key: String, redraw: Callable) -> void:
	var y := parent.size.y - 70
	var w := parent.size.x
	K.block(parent, 20, y, w - 40, 1, K.LINE)
	var count := K.txt(parent, "", 28, y + 9, w - 288, 50, 17, K.MUTED)
	count.name = prefix + "PageCounter"
	var number := K.txt(parent, "", w - 186, y + 9, 108, 50, 18, K.INK, true, K.MID)
	var nodes := {"count":count, "page":number}
	for back in [true, false]:
		var suffix := "Previous" if back else "Next"
		var turn := _turn.bind(key, -1 if back else 1, redraw)
		var btn := K.btn(parent, "Предыдущая страница" if back else "Следующая страница",
			w - (240 if back else 74), y + 12, 50, 44, turn, K.HIGH, K.LINE, 9, K.SELECTED)
		btn.name = prefix + suffix
		K.icon(btn, "prev" if back else "chev", 14, 11, 22, K.SKY)
		nodes[suffix] = btn
	pagers[key] = nodes

func _turn(key: String, delta: int, redraw: Callable) -> void:
	state[key] = int(state.get(key, 0)) + delta
	redraw.call()

func _range(key: String, total: int, amount: int) -> Vector2i:
	var pages := maxi(1, ceili(float(total) / amount))
	var current := clampi(int(state.get(key, 0)), 0, pages - 1)
	state[key] = current
	var start := current * amount
	var stop := mini(start + amount, total)
	var nodes: Dictionary = pagers[key]
	nodes.count.text = "%d–%d из %d" % [start + 1, stop, total] if total else "Нет записей"
	nodes.page.text = "%d / %d" % [current + 1, pages] if total else "—"
	for back in [true, false]:
		var button: Button = nodes.Previous if back else nodes.Next
		button.disabled = current == 0 if back else current == pages - 1
		button.modulate = Color(1, 1, 1, 0.4) if button.disabled else Color.WHITE
	return Vector2i(start, stop)

func _mixes() -> void:
	var w := left.size.x
	K.txt(left, "Миксы", 28, 16, w * 0.35, 60, 28, K.WHITE, true)
	_search(left, w * 0.40, 20, w * 0.60 - 24, "HLTVMixSearch", "Команда или ник игрока", _filter_mixes)
	K.block(left, 1, 92, w - 2, 48, K.DARK)
	K.txt(left, "Команда", 30, 92, 250, 48, 17, K.MUTED, true)
	for i in 4:
		K.txt(left, ["Состав", "Карты ↓", "Победы", "% побед"][i], w - 525 + i * 114, 92, 114, 48, 16, K.MUTED, true, K.MID)
	list = K.block(left, 10, 141, w - 20, size.y - 211, K.CLEAR)
	list.name = "SceneMixList"
	for id in model.source:
		if not model.source[id] is Dictionary or not model.source[id].get("roster", []) is Array: continue
		var team: Dictionary = model.source[id]
		entries.append({"key":id, "name":str(team.get("name", id)), "team":team})
	entries.sort_custom(func(a, b):
		var maps_a := int(a.team.get("maps", 0))
		var maps_b := int(b.team.get("maps", 0))
		return maps_a > maps_b if maps_a != maps_b else str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	_pager(left, "HLTVMix", "page", _mix_list)
	_filter_mixes(str(state.get("query", "")))

func _filter_mixes(query: String) -> void:
	if query != state.get("query", ""):
		state.page = 0
	state.query = query
	var needle := query.strip_edges().to_lower()
	filtered = entries.filter(func(entry):
		if needle.is_empty() or str(entry.name).to_lower().contains(needle): return true
		for member in entry.team.get("roster", []):
			if str(_person(str(member)).name).to_lower().contains(needle): return true
		return false)
	_mix_list()

func _mix_list() -> void:
	K.wipe(list)
	var bounds := _range("page", filtered.size(), MIX_ROWS)
	if filtered.is_empty():
		var none := entries.is_empty()
		_empty(list, "Миксов пока нет" if none else "Ничего не найдено",
			"Игроки собирают команды в течение карьеры." if none else "Проверь название команды или ник.", "team" if none else "search")
		K.wipe(right)
		_empty(right, "Состав команды", "Здесь появятся игроки выбранного микса.", "list")
		return
	var current: Array = filtered.slice(bounds.x, bounds.y)
	var active := current.find_custom(func(entry): return entry.key == state.get("selected"))
	if active < 0: active = 0
	var h := floorf(list.size.y / MIX_ROWS)
	var w := list.size.x
	for i in current.size():
		var entry: Dictionary = current[i]
		var team: Dictionary = entry.team
		var b := K.btn(list, str(entry.name), 0, i * h, w, h - 2, _choose.bind(entry), K.CLEAR, K.CLEAR, 8, K.HIGH)
		b.name = "HLTVMixRow%d" % i
		b.set_meta("mix_key", entry.key)
		K.icon(b, "team", 18, h / 2 - 15, 29, K.SKY)
		K.txt(b, entry.name, 65, 0, w - 587, h - 2, 20, K.WHITE, true)
		var n: int = team.get("roster", []).size()
		var maps := int(team.get("maps", 0))
		var wins := int(team.get("wins", 0))
		var values := ["%d / 5" % n, K.number(team, "maps"), K.number(team, "wins"),
			"%.1f%%" % (100.0 * wins / maps) if maps > 0 and team.has("wins") else "—"]
		for j in values.size():
			var color := K.GOLD if j == 0 and n < 5 else K.INK
			K.txt(b, values[j], w - 515 + j * 114, 0, 114, h - 2, 18, color, j == 3, K.MID)
		K.icon(b, "chev", w - 36, h / 2 - 11, 21, K.DIM)
		K.block(b, 14, h - 2, w - 28, 1, K.LINE)
	_choose(current[active])

func _choose(entry: Dictionary) -> void:
	state.selected = entry.key
	for b in list.get_children():
		var active: bool = b.get_meta("mix_key") == entry.key
		b.add_theme_stylebox_override("normal", K.skin(K.SELECTED if active else K.CLEAR, K.CLEAR, 9))
		b.add_theme_stylebox_override("hover", K.skin(K.SELECTED if active else K.HIGH, K.CLEAR, 9))
	K.wipe(right)
	var team: Dictionary = entry.team
	var roster: Array = team.get("roster", [])
	var w := right.size.x
	var header := K.block(right, 1, 1, w - 2, 174, K.DARK, K.CLEAR, 15)
	header.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var photo := K.pic(header, Art.map_art("ANCIENT"), 0, 0, w, 174)
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var shade := GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("#10294b"), Color("#0c284ae0"), Color("#142e5060")])
	shade.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	K.pic(header, shade, 0, 0, w, 174).stretch_mode = TextureRect.STRETCH_SCALE
	K.txt(header, "ЛЮБИТЕЛЬСКАЯ КОМАНДА", 32, 18, w - 64, 30, 16, K.SKY, true)
	K.txt(header, entry.name, 30, 51, w - 60, 59, 38, K.WHITE, true)
	var created := int(team.get("created", 0))
	var caption := "Создана %s    /    " % _date(created) if created > 0 else ""
	K.txt(header, caption + "Карт: %s    /    Побед: %s" % [K.number(team, "maps"), K.number(team, "wins")], 32, 112, w - 60, 38, 19, K.INK)
	K.txt(right, "Состав", 30, 191, 320, 49, 25, K.WHITE, true)
	K.txt(right, "%d из 5" % roster.size(), w - 198, 191, 162, 49, 18, K.SKY, true, K.END)
	K.txt(right, "Игрок", 32, 249, 304, 38, 17, K.MUTED, true)
	K.txt(right, "Роль в миксе", w - 507, 249, 215, 38, 17, K.MUTED, true, K.MID)
	K.txt(right, "FACEIT ELO", w - 237, 249, 174, 38, 17, K.MUTED, true, K.MID)
	if roster.is_empty():
		K.txt(right, "Состав пока неизвестен", 20, 350, w - 40, 90, 22, K.MUTED, true, K.MID)
		return
	var h := floorf((right.size.y - 305) / maxi(roster.size(), 5))
	var plan: Dictionary = team.get("role_plan_v1", {}) if team.get("role_plan_v1") is Dictionary else {}
	for i in roster.size():
		var id := str(roster[i])
		var p := _person(id)
		var y := 295 + i * h
		K.block(right, 23, y, w - 46, 1, K.LINE)
		var link := K.hit(right, str(p.name), 16, y + 3, w - 530, h - 6, send.bind("PROFILE", {"id":id}))
		link.name = "HLTVMixProfile%d" % i
		model.hint.call(link, p)
		_photo(link, p, 16, h / 2 - 34, 62)
		K.txt(link, p.name, 94, h / 2 - 35, w - 635, 34, 22, K.WHITE, true)
		K.txt(link, p.age, 94, h / 2 - 1, w - 635, 28, 17, K.MUTED)
		var role := str(plan.get(id, "—"))
		K.txt(right, Role.title(role, true) if role in Role.ROLES else "—", w - 507, y, 215, h, 18, Role.ink(role), true, K.MID)
		if int(p.elo) < 100:
			K.txt(right, "—", w - 237, y, 174, h, 20, K.MUTED, false, K.MID)
			continue
		var rank := K.hit(right, "Открыть FACEIT", w - 244, y + 4, 212, h - 8, send.bind("FACEIT", {"id":id}))
		rank.name = "HLTVFaceitRank_" + id
		K.pic(rank, Badge.texture(p.elo), 27, (h - 48) / 2, 40, 40)
		K.txt(rank, str(p.elo), 80, 0, 85, h - 8, 21, K.INK, true)
		K.icon(rank, "open", 177, (h - 28) / 2, 20, K.DIM)

func _generations() -> void:
	var source: Dictionary = model.source
	if source.get("news") is Array:
		entries = source.news.filter(func(entry): return entry is Dictionary)
	if source.get("retired") is Dictionary:
		retired = source.retired.values().filter(func(entry): return entry is Dictionary)
	retired.sort_custom(func(a, b):
		var first := int(a.get("retired_day", 0))
		var second := int(b.get("retired_day", 0))
		return first > second if first != second else str(a.get("id","")) < str(b.get("id","")))
	var w := left.size.x
	K.txt(left, "Хроника игроков", 28, 17, 350, 57, 26, K.WHITE, true)
	K.txt(left, "Дебюты: %d" % int(source.get("newcomers", 0)), w - 583, 17, 245, 57, 18, K.GREEN, true, K.END)
	K.txt(left, "Завершили карьеру: %d" % int(source.get("retired_count", retired.size())), w - 330, 17, 301, 57, 18, K.INK, true, K.END)
	K.block(left, 1, 92, w - 2, 48, K.DARK)
	K.txt(left, "Дата", 32, 92, 170, 48, 17, K.MUTED, true)
	K.txt(left, "Игрок", 211, 92, 250, 48, 17, K.MUTED, true)
	K.txt(left, "Событие", w - 335, 92, 295, 48, 17, K.MUTED, true)
	list = K.block(left, 10, 141, w - 20, size.y - 211, K.CLEAR)
	list.name = "GenerationNewsList"
	_pager(left, "HLTVGen", "feed", _feed)
	_feed()
	_archive()

func _feed() -> void:
	K.wipe(list)
	var bounds := _range("feed", entries.size(), FEED_ROWS)
	if entries.is_empty():
		_empty(list, "Событий пока нет", "Здесь появятся дебюты и новости о карьере игроков.", "calendar")
		return
	var h := floorf(list.size.y / FEED_ROWS)
	var w := list.size.x
	for i in range(bounds.x, bounds.y):
		var event: Dictionary = entries[i]
		var id := str(event.get("id", ""))
		var p := _person(id)
		var title := str(event.get("name", p.name))
		var kind: Array = EVENTS.get(event.get("kind", ""), ["Событие", K.MUTED])
		var row := K.hit(list, str(event.get("text", title)), 0, (i - bounds.x) * h, w, h - 1, send.bind("PROFILE", {"id":id}))
		row.name = "HLTVGeneration%d" % i
		row.set_meta("profile_id", id)
		row.disabled = not p.available
		row.mouse_default_cursor_shape = Control.CURSOR_ARROW if row.disabled else Control.CURSOR_POINTING_HAND
		K.txt(row, _date(int(event.get("day", 0))), 22, 0, 170, h, 18, K.MUTED)
		_photo(row, p, 201, h / 2 - 25, 50)
		K.txt(row, title, 270, 0, w - 616, h, 20, K.WHITE, true)
		K.txt(row, kind[0], w - 325, 0, 278, h, 18, kind[1], true)
		if not row.disabled: K.icon(row, "open", w - 42, h / 2 - 10, 20, K.DIM)
		K.block(row, 16, h - 1, w - 32, 1, K.LINE)

# Keep native keyboard navigation, activation and selection, while aligning
# the two numeric columns independently of nickname length.
class ArchiveList extends ItemList:
	var columns: Array = []
	func _draw() -> void:
		var px := 18
		for i in mini(item_count, columns.size()):
			var rect := get_item_rect(i, true)
			var baseline := rect.get_center().y + K.REG.get_ascent(px) - K.REG.get_height(px) / 2.0
			draw_string(K.REG, Vector2(size.x * 0.53, baseline), columns[i][0], K.MID, size.x * 0.2, px, K.INK)
			draw_string(K.REG, Vector2(size.x * 0.75, baseline), columns[i][1], K.MID, size.x * 0.25, px, K.MUTED)

func _archive() -> void:
	var w := right.size.x
	K.txt(right, "Архив игроков", 28, 17, w * 0.40, 57, 26, K.WHITE, true)
	_search(right, w * 0.40, 20, w * 0.60 - 24, "RetiredSearch", "Поиск по нику", _filter_archive)
	K.block(right, 1, 92, w - 2, 48, K.DARK)
	K.txt(right, "Игрок", 29, 92, 250, 48, 17, K.MUTED, true)
	var inner := w - 50
	K.txt(right, "Последний ELO", 25 + inner * 0.53, 92, inner * 0.2, 48, 16, K.MUTED, true, K.MID)
	K.txt(right, "Завершение карьеры", 25 + inner * 0.75, 92, inner * 0.25, 48, 16, K.MUTED, true, K.MID)
	archive = ArchiveList.new()
	archive.name = "RetiredPlayerArchive"
	archive.max_columns = 1
	archive.fixed_icon_size = Vector2i(42, 42)
	archive.add_theme_font_override("font", K.BOLD)
	archive.add_theme_font_size_override("font_size", 19)
	archive.add_theme_color_override("font_color", K.INK)
	archive.add_theme_color_override("font_selected_color", K.WHITE)
	archive.add_theme_constant_override("icon_margin", 19)
	archive.add_theme_constant_override("v_separation", 16)
	archive.add_theme_stylebox_override("panel", K.skin(K.CLEAR))
	for style in ["selected", "selected_focus"]:
		archive.add_theme_stylebox_override(style, K.skin(K.SELECTED, K.CLEAR, 8))
	right.add_child(archive)
	K.place(archive, 25, 155, w - 50, size.y - 315)
	archive_message = K.txt(right, "", 32, 246, w - 64, 92, 21, K.MUTED, true, K.MID)
	open_button = K.btn(right, "Открыть профиль", 24, size.y - 142, w - 48, 54, _open_retired, K.SELECTED, Color("#2b527b"), 10, Color("#21496f"))
	open_button.name = "RetiredOpenProfile"
	K.txt(open_button, "Открыть профиль", 0, 0, w - 48, 54, 19, K.WHITE, true, K.MID)
	K.icon(open_button, "open", w - 98, 16, 22, K.SKY)
	archive.item_selected.connect(_retired_selected)
	archive.item_activated.connect(func(index): _retired_selected(index); _open_retired())
	_pager(right, "Retired", "archive", _archive_page)
	_filter_archive(str(state.get("query", "")))

func _filter_archive(query: String) -> void:
	if query != state.get("query", ""):
		state.archive = 0
	state.query = query
	var needle := query.strip_edges().to_lower()
	filtered = retired.filter(func(entry): return needle.is_empty() or str(entry.get("name", "")).to_lower().contains(needle))
	_archive_page()

func _archive_page() -> void:
	var bounds := _range("archive", filtered.size(), ARCHIVE_ROWS)
	archive.clear()
	archive.columns.clear()
	archive.set_meta("archive_page", state.archive)
	archive.set_meta("archive_pages", maxi(1, ceili(float(filtered.size()) / ARCHIVE_ROWS)))
	var selected := 0
	for i in range(bounds.x, bounds.y):
		var p: Dictionary = filtered[i]
		var id := str(p.get("id", ""))
		var person := _person(id)
		var title := str(p.get("name", id))
		var elo := "%d ELO" % int(p.elo) if p.has("elo") else "—"
		var date := _date(int(p.get("retired_day", 0)))
		var label := title.left(64)
		while label.length() > 1 and K.BOLD.get_string_size(label, K.START, -1, 19).x > archive.size.x * 0.53 - 95:
			label = label.left(label.length() - 1)
		var index := archive.add_item(label + ("…" if label != title else ""), _portrait(person))
		archive.columns.append([elo, date])
		archive.set_item_metadata(index, id)
		archive.set_item_tooltip(index, "%s  ·  %s  ·  %s" % [title, elo, date])
		if state.get("selected") == id: selected = index
	archive_message.visible = archive.item_count == 0
	archive_message.text = "Архив пока пуст" if retired.is_empty() else "Игроки не найдены"
	if archive.item_count > 0: archive.select(selected)
	_retired_selected(selected if archive.item_count else -1)

func _retired_selected(index: int) -> void:
	state.selected = str(archive.get_item_metadata(index)) if index >= 0 else ""
	open_button.disabled = state.selected.is_empty() or not _person(state.selected).available
	open_button.modulate = Color(1, 1, 1, 0.42) if open_button.disabled else Color.WHITE

func _open_retired() -> void:
	if not open_button.disabled: send.call("PROFILE", {"id":state.selected})
