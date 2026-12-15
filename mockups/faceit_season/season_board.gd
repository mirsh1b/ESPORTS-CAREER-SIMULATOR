extends Control
## Reusable view: consumes ranked rows, never changes career or awards.
signal player_selected(id: String)
signal back_requested
const D = preload("res://scripts/faceit_season_design.gd")
const BG := D.BG
const SURFACE := D.PANEL
const EDGE := D.EDGE
const INK := D.INK
const MUTED := D.MUTED
const ORANGE := D.ORANGE
const GOLD := D.GOLD
const GREEN := D.GREEN
const RED := D.RED
const RAIL_AT := 1450.0
const CELL_GAP := 5
# One grid definition for the frozen heading and every page of rows, including
# the unranked "inspect" control. W/L still sorts by wins; losses use the picker.
const COLUMNS := [
	["rank", 51, "#", "Место в официальном рейтинге"],
	["name", 156, "Игрок", "Никнейм"],
	["role", 80, "Роль", "Игровая роль"],
	["level", 46, "LVL", "Уровень FACEIT"],
	["elo", 61, "ELO", "Рейтинг ELO"],
	["gap", 72, "До №1", "Отставание от лидера в ELO"],
	["gain", 65, "± ELO", "Прирост ELO"],
	["played", 58, "Матчи", "Матчи сезона"],
	["wins", 78, "W/L", "Количество побед; поражения в меню"],
	["winrate", 67, "WIN%", "Процент побед"],
	["adr", 59, "ADR", "Урон за раунд"],
	["avg_kills", 68, "AVG K", "Убийств за матч"],
	["kdr", 55, "KDR", "Убийства / смерти"],
	["inspect", 56, "Обзор", "Сравнение с твоими показателями"]]
var rows: Array = []
var season: Dictionary = {}
var page := 0
var per_page := 20
var body: VBoxContainer
var pager: HBoxContainer
var counter: Label
var title: Label
var search: LineEdit
var filtered: Array = []
var root: VBoxContainer
var detail: Label
var ready_layout := false
var rail_scroll: ScrollContainer
var table_scroll: ScrollContainer
var sort_key := "rank"
var descending := false
var sort_picker: OptionButton
var sort_direction: Button
const SORT_KEYS := ["rank","elo","gain","played","wins","winrate","adr","avg_kills","kdr","name","role","level","gap","losses"]
const SORT_NAMES := ["Место","ELO","Прирост ELO","Матчи","Победы","Процент побед","ADR","AVG KILLS","KDR","Игрок","Роль","Уровень","До лидера","Поражения"]
const TOP_LIMITS := [50,100,200]
var top_limit := 200
var limit_picker: OptionButton
var header_buttons: Dictionary = {}
var header_captions: Dictionary = {}
var header_hints: Dictionary = {}
var jump_button: Button
var rail_jump: Button
var search_hint: Label
var expand_search: Button
var reset_button: Button
var outside_count := 0
var inspector: VBoxContainer
var selected_id := ""
var selected_row: Dictionary = {}
var narrow_inspect := false
var table_frame: Control
var close_inspector: Button
const COLUMN_FLEX := {"name":3.0,"role":1.0,"elo":0.9,"gap":0.9,"gain":0.8,"played":0.6,"wins":0.9,"winrate":0.7,"adr":0.7,"avg_kills":0.8,"kdr":0.7}

func skin(bg: Color, edge: Color = EDGE, radius: int = 8, pad: int = 10) -> StyleBoxFlat:
	return D.skin(bg, edge, radius, pad)

func vbox(parent: Control, gap: int = 8) -> VBoxContainer:
	return D.column(parent, gap)

func hbox(parent: Control, gap: int = 8) -> HBoxContainer:
	return D.row(parent, gap)

func txt(parent: Control, value: String, px: int = 15, color: Color = INK, width: int = 0, heavy: bool = false) -> Label:
	var label := D.text(parent, value, maxi(px, 13), color, heavy)
	label.custom_minimum_size.x = width
	return label

func flex(parent: Control) -> void:
	var c := Control.new()
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(c)

func btn(parent: Control, caption: String, action: Callable, active: bool = false, width: int = 0) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(width, 34)
	D.action(b, active, 5 if width > 0 else 10)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func weight_column(control: Control, key: String) -> void:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL if COLUMN_FLEX.has(key) else Control.SIZE_FILL
	if COLUMN_FLEX.has(key): control.size_flags_stretch_ratio = float(COLUMN_FLEX[key])

func metric_text(p: Dictionary,key: String,format: String) -> String:
	if p.get(key)==null: return "—"
	var covered:=int(p.get("adr_sample",p.get("sample",0))) if key=="adr" else int(p.get("sample",0))
	return (format%float(p[key]))+("*" if covered<int(p.get("played",0)) else "")

func card(parent: Control, gap: int = 8, accent: Color = EDGE) -> VBoxContainer:
	var frame := PanelContainer.new()
	var s := skin(SURFACE,accent,7,13)
	s.content_margin_top=9
	s.content_margin_bottom=9
	frame.add_theme_stylebox_override("panel",s)
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	return vbox(frame,gap)
func medal(rank: int) -> Color:
	return GOLD if rank==1 else Color("#c9d0d7") if rank==2 else Color("#d49a74") if rank==3 else MUTED
func level(elo: int) -> int:
	var bounds := [2150,2385,2620,2855,3000,3235,3470,3705,3940,4175]
	for i in range(bounds.size()):
		if elo<=bounds[i]: return i+10
	return 20
func badge(parent: Control, elo: int) -> void:
	var factory: Callable=season.get("badge_factory",Callable())
	if factory.is_valid():
		parent.add_child(factory.call(elo))
		return
	var n := level(elo)
	var col := GOLD if n==20 else Color("#58d4e4") if n>=18 else ORANGE
	var path := "res://assets/faceit/levels/%d.svg"%n
	if ResourceLoader.exists(path,"Texture2D"):
		var icon := TextureRect.new()
		icon.texture=load(path)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(27,27)
		parent.add_child(icon)
		return
	var p := PanelContainer.new()
	p.custom_minimum_size=Vector2(27,27)
	p.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel",skin(BG,col,14,0))
	parent.add_child(p)
	var l := txt(p,str(n),14,col,0,true)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
# Use the same account-specific art in the table and the summary cards.
func portrait(parent: Control, p: Dictionary, extent: int) -> void:
	var factory: Callable=season.get("avatar_factory",Callable())
	if not factory.is_valid(): return
	var texture: Texture2D=factory.call(p)
	if texture==null: return
	var photo:=TextureRect.new()
	photo.texture=texture
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.custom_minimum_size=Vector2(extent,extent)
	photo.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(photo)

# A single sort state drives both the header buttons and the compact selector.
func select_sort(key: String, toggle: bool = true) -> void:
	if not key in SORT_KEYS: return
	if sort_key==key and toggle:
		descending=not descending
	else:
		sort_key=key
		descending=not key in ["rank","name","role","gap"]
	sync_sort_controls()
	filter_rows()

func sync_sort_controls() -> void:
	sort_picker.select(SORT_KEYS.find(sort_key))
	sort_direction.text="↓" if descending else "↑"
	for key in header_buttons:
		var b: Button=header_buttons[key]
		var selected: bool=key==sort_key
		b.text=str(header_captions[key])+(" ↓" if descending else " ↑") if selected else str(header_captions[key])
		b.add_theme_color_override("font_color",ORANGE if selected else MUTED)
		b.add_theme_stylebox_override("normal",skin(Color("#35251e"),ORANGE.darkened(0.55),4,0) if selected else StyleBoxEmpty.new())
		b.tooltip_text=str(header_hints[key])+" · нажми для сортировки"+(" · "+("по убыванию" if descending else "по возрастанию") if selected else "")

func sort_header(parent: Control, caption: String, key: String, width: int, hint: String, expand: bool = false) -> void:
	var b:=Button.new()
	b.text=caption
	b.custom_minimum_size=Vector2(width,28)
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT if expand else HORIZONTAL_ALIGNMENT_CENTER
	weight_column(b,key)
	b.add_theme_font_size_override("font_size",14)
	b.add_theme_font_override("font",D.BOLD)
	b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover",skin(D.RAISED,EDGE,4,0))
	b.add_theme_stylebox_override("pressed",skin(Color("#35271f"),ORANGE,4,0))
	b.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,4,0))
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",ORANGE)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): select_sort(key))
	parent.add_child(b)
	header_buttons[key]=b
	header_captions[key]=caption
	header_hints[key]=hint

func summary(parent: Control) -> void:
	var strip := D.flow(D.frame(parent, SURFACE, 16, 8), 20)
	var picker := season.get("season_picker") as OptionButton
	if picker != null:
		strip.add_child(picker)
	var live := bool(season.get("live", true))
	var days := int(season.get("days_left", 0))
	var unit := "дней"
	if days%100 < 11 or days%100 > 14:
		if days%10 == 1: unit = "день"
		elif days%10 in [2,3,4]: unit = "дня"
	var time := D.metric(strip, "До конца сезона" if live else "Статус сезона", "%d %s" % [days, unit] if live else "Завершён", ORANGE)
	var total := int(season.get("days_total", 0))
	if live and total > 0:
		var progress := ProgressBar.new()
		progress.show_percentage = false
		progress.max_value = total
		progress.value = clampi(total-days, 0, total)
		progress.custom_minimum_size = Vector2(130, 3)
		progress.add_theme_stylebox_override("background", skin(EDGE, Color.TRANSPARENT, 1, 0))
		progress.add_theme_stylebox_override("fill", skin(ORANGE, Color.TRANSPARENT, 1, 0))
		progress.tooltip_text = "Прошло дней: %d из %d" % [int(progress.value), total]
		time.add_child(progress)
	D.metric(strip, "Участники", str(season.get("eligible", rows.size())))
	D.metric(strip, "Порог топ-20", "%d ELO" % int(rows[19].elo) if rows.size() >= 20 else "—", GOLD)
	var own_rank := int(season.get("personal", {}).get("rank", 0))
	D.metric(strip, "Моё место", "#%d" % own_rank if own_rank > 0 else "—", D.BLUE)

func select_preview(p: Dictionary) -> void:
	selected_row=p
	selected_id=str(p.get("id",""))
	update_inspector()
	if size.x<RAIL_AT:
		narrow_inspect=true
		adapt()
	else:
		render_page()

func _compare_value(parent: Control, value: String, tint: Color, width: int = 58, heavy: bool = false) -> void:
	var cell := txt(parent, value, 13, tint, width, heavy)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.tooltip_text = value
	cell.clip_text = true
	cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func comparison_line(parent: Control, p: Dictionary, own: Dictionary, key: String, caption: String, fmt: String) -> void:
	var r := hbox(parent, 5)
	txt(r, caption, 13, MUTED, 0, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_value(r, metric_text(p, key, fmt), INK, 58, true)
	_compare_value(r, metric_text(own, key, fmt), D.BLUE)
	var diff: String="—"
	var tint:=MUTED
	if p.get(key)!=null and own.get(key)!=null:
		var d:=float(p[key])-float(own[key])
		diff=("%+.2f" if key=="kdr" else "%+.1f")%d
		if metric_text(p,key,fmt).ends_with("*") or metric_text(own,key,fmt).ends_with("*"): diff+="*"
		tint=GREEN if d>0.0 else RED if d<0.0 else MUTED
	_compare_value(r, diff, tint, 64, true)

func _short_name(parent: Control, value: String, px: int = 20) -> Label:
	var n := txt(parent, value, px, INK, 0, true)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.tooltip_text = value
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	return n

func _elo(parent: Control, p: Dictionary, px: int) -> void:
	var r := hbox(parent, 7)
	badge(r, int(p.get("elo", 0)))
	txt(r, "%d ELO" % int(p.get("elo", 0)), px, ORANGE, 0, true)
	flex(r)
	var gain := int(p.get("gain", 0))
	var amount := txt(r, "%+d" % gain, 15, GREEN if gain >= 0 else RED, 0, true)
	amount.mouse_filter = Control.MOUSE_FILTER_PASS
	amount.tooltip_text = "Изменение ELO за сезон"

func update_inspector() -> void:
	if not is_instance_valid(inspector): return
	for child in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	var p := selected_row
	if p.is_empty():
		txt(inspector, "Участников пока нет" if rows.is_empty() else "Выбери игрока в таблице", 14, MUTED)
		return
	var head := hbox(inspector, 10)
	portrait(head, p, 50)
	var identity := vbox(head, 1)
	_short_name(identity, str(p.get("name", "—")), 22)
	var role := txt(identity, str(p.get("role", "—")), 13, p.get("role_color", MUTED), 0, true)
	role.clip_text = true
	var rank := int(p.get("rank", 0))
	txt(head, "#%d" % rank, 20, medal(rank), 0, true)
	_elo(inspector, p, 21)
	var outcomes:=int(p.get("wins",0))+int(p.get("losses",0))
	if outcomes>0:
		var w:=hbox(inspector,4)
		txt(w,"%d W"%int(p.get("wins",0)),12,GREEN,0,true)
		flex(w)
		var wl_partial:=not bool(p.get("wl_full",false)) and int(p.get("sample",0))<int(p.get("played",0))
		txt(w,"%.1f%%%s"%[100.0*int(p.get("wins",0))/outcomes,"*" if wl_partial else ""],13,INK,0,true)
		flex(w)
		txt(w,"%d L"%int(p.get("losses",0)),12,RED,0,true)
		var bar:=ProgressBar.new()
		bar.show_percentage=false
		bar.max_value=outcomes
		bar.value=int(p.get("wins",0))
		bar.custom_minimum_size.y=6
		bar.add_theme_stylebox_override("background",skin(RED,Color.TRANSPARENT,3,0))
		bar.add_theme_stylebox_override("fill",skin(GREEN,Color.TRANSPARENT,3,0))
		inspector.add_child(bar)
	D.rule(inspector)
	var compare := hbox(inspector, 5)
	txt(compare, "Сравнение", 13, MUTED, 0, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_value(compare, "Игрок", MUTED, 58, true)
	_compare_value(compare, "Ты", D.BLUE, 58, true)
	_compare_value(compare, "Разница", MUTED, 64, true)
	var own: Dictionary = season.get("personal", {})
	comparison_line(inspector, p, own, "adr", "ADR", "%.1f")
	comparison_line(inspector, p, own, "avg_kills", "AVG KILLS", "%.1f")
	comparison_line(inspector, p, own, "kdr", "KDR", "%.2f")
	txt(inspector, "Доступно матчей: %d из %d" % [int(p.get("sample", 0)), int(p.get("played", 0))], 13, MUTED)
	var hint := "Разница с твоим результатом." if not own.is_empty() else "Для сравнения нужна твоя статистика за сезон."
	var coverage := txt(inspector, hint + "  * Неполные данные.", 13, MUTED)
	coverage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var factory: Callable=season.get("profile_factory",Callable())
	if factory.is_valid():
		var open_button: Button=factory.call(p)
		D.action(open_button)
		open_button.text="Открыть профиль  →"
		open_button.custom_minimum_size.y=34
		open_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		inspector.add_child(open_button)
	else:
		var open_button:=btn(inspector,"Открыть профиль  →",func(): pass,true)
		open_button.disabled=true
		open_button.tooltip_text="В макете только просмотр; полный профиль подключается в игре"

func _rank(parent: Control, rank: int, width: int) -> void:
	var color := medal(rank)
	if rank in [1, 2, 3]:
		var place := PanelContainer.new()
		place.custom_minimum_size = Vector2(width, 24)
		place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		place.add_theme_stylebox_override("panel", skin(color, Color.TRANSPARENT, 4, 0))
		parent.add_child(place)
		txt(place, "#%d" % rank, 14, BG, 0, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		txt(parent, "#%d" % rank, 14, MUTED, width, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _row_style(selected: bool, own: bool, alternate: bool) -> StyleBoxFlat:
	var fill := Color("#1b2634") if own else Color("#1c222c") if alternate else SURFACE
	if selected: fill = Color("#34261f")
	var result := D.skin(fill, ORANGE if selected else Color.TRANSPARENT, 4, 6)
	if selected or own:
		result.border_width_left = 3
		if not selected: result.border_color = D.BLUE
	return result

func configure(data: Array, context: Dictionary) -> void:
	rows=data.slice(0,200)
	season=context
	var bg := ColorRect.new()
	bg.color=BG
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,0 if bool(season.get("embedded",false)) else 18)
	root=vbox(margin,8)
	if not bool(season.get("embedded",false)):
		var nav:=hbox(root,8)
		btn(nav,"‹ FACEIT",func(): back_requested.emit())
		txt(nav,"/  СЕЗОННЫЙ РЕЙТИНГ",12,MUTED,0,true)
		flex(nav)
		txt(nav,"КОНЦЕПТ / ДЕМО-ДАННЫЕ",11,MUTED,0,true)
		var heading:=hbox(root,10)
		var copy:=vbox(heading,1)
		txt(copy,"СЕЗОН %02d   ·   FACEIT"%int(season.get("number",1)),12,ORANGE,0,true)
		txt(copy,"Сезонный рейтинг",29,INK,0,true)
		txt(copy,"Минимум 10 матчей  ·  Награды за топ-20",12,MUTED)
	summary(root)
	var split := hbox(root, 12)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var table := card(split, 6)
	table_frame = table.get_parent() as Control
	table_frame.size_flags_stretch_ratio = 4.0
	# Wrap whole control groups, not individual labels separated from their selectors.
	var tools := D.flow(table, 12)
	var lookup := hbox(tools, 8)
	title = txt(lookup, "Топ-200", 19, INK, 0, true)
	search = LineEdit.new()
	search.placeholder_text = "Ник или #место"
	search.clear_button_enabled = true
	search.tooltip_text = "Например, #87 — точное место в рейтинге"
	search.custom_minimum_size = Vector2(192, 34)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_font_override("font", D.BODY)
	search.add_theme_font_size_override("font_size", 14)
	search.add_theme_color_override("font_color", INK)
	search.add_theme_color_override("font_placeholder_color", MUTED)
	search.add_theme_stylebox_override("normal", skin(BG, EDGE, 5, 10))
	search.add_theme_stylebox_override("focus", skin(Color.TRANSPARENT, ORANGE, 5, 10))
	search.text = str(season.get("view_state", {}).get("query", ""))
	search.text_changed.connect(func(_value: String): filter_rows())
	lookup.add_child(search)
	jump_button = btn(lookup, "Моё место", func(): jump_to_me())
	jump_button.disabled = int(season.get("personal", {}).get("rank", 0)) < 1 or int(season.get("personal", {}).get("rank", 0)) > rows.size()
	jump_button.tooltip_text = "Нет позиции в доступной части рейтинга" if jump_button.disabled else "Перейти к своей строке в рейтинге"
	var sorting := hbox(tools, 6)
	sorting.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	txt(sorting, "Сортировка", 13, MUTED)
	sort_picker = OptionButton.new()
	sort_picker.custom_minimum_size = Vector2(164, 34)
	D.option(sort_picker)
	for caption in SORT_NAMES: sort_picker.add_item(caption)
	var saved: Dictionary=season.get("view_state",{})
	top_limit=int(saved.get("top_limit",200))
	if not top_limit in TOP_LIMITS: top_limit=200
	sort_key=str(saved.get("sort","rank"))
	if not sort_key in SORT_KEYS: sort_key="rank"
	descending=bool(saved.get("descending",sort_key!="rank"))
	sort_picker.select(SORT_KEYS.find(sort_key))
	sorting.add_child(sort_picker)
	sort_direction=btn(sorting,"↓" if descending else "↑",func():
		select_sort(sort_key),false,38)
	sort_direction.custom_minimum_size.y=34
	sort_direction.tooltip_text="Изменить направление сортировки"
	sort_picker.item_selected.connect(func(index: int): select_sort(SORT_KEYS[index],false))
	var limits := hbox(tools, 6)
	limits.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	limit_picker=OptionButton.new()
	limit_picker.custom_minimum_size=Vector2(112,34)
	D.option(limit_picker)
	for limit in TOP_LIMITS: limit_picker.add_item("Топ-%d"%limit,limit)
	limit_picker.select(TOP_LIMITS.find(top_limit))
	limit_picker.tooltip_text="Ограничить рейтинг первыми местами по ELO, затем сортировать выбранных игроков"
	limit_picker.item_selected.connect(func(index: int):
		top_limit=TOP_LIMITS[index]
		filter_rows())
	limits.add_child(limit_picker)
	reset_button=btn(limits,"Сброс",func(): reset_filters())
	reset_button.custom_minimum_size.y=34
	reset_button.tooltip_text="Очистить поиск, вернуть сортировку по месту и топ-200"
	var search_status:=hbox(table,6)
	search_hint=txt(search_status,"",12,MUTED)
	search_hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search_hint.clip_text=true
	expand_search=btn(search_status,"Искать в топ-200",func():
		top_limit=200
		limit_picker.select(TOP_LIMITS.find(top_limit))
		filter_rows())
	expand_search.custom_minimum_size.y=28
	expand_search.visible=false
	search_status.visible=false
	var status:=txt(table,str(season.get("status","Статистика за доступные матчи сезона · * неполные данные")),13,MUTED)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	# Header and body share the same horizontal scroller and reserved scrollbar
	# gutter. Only the body scrolls vertically, including when a page is short.
	var sheet := ScrollContainer.new()
	sheet.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.add_child(sheet)
	var grid := vbox(sheet, 2)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var headings := ScrollContainer.new()
	headings.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	headings.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	headings.custom_minimum_size.y = 34
	grid.add_child(headings)
	var header_panel := PanelContainer.new()
	header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_panel.add_theme_stylebox_override("panel", D.skin(D.RAISED, Color.TRANSPARENT, 4, 6, 2))
	headings.add_child(header_panel)
	var header := hbox(header_panel, CELL_GAP)
	for column in COLUMNS:
		var key := str(column[0])
		var width := int(column[1])
		if key == "inspect":
			txt(header, str(column[2]), 13, MUTED, width, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			sort_header(header, str(column[2]), key, width, str(column[3]), key == "name")
	sync_sort_controls()
	table_scroll = ScrollContainer.new()
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	table_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_child(table_scroll)
	body = vbox(table_scroll, 1)
	var footer := D.flow(table, 6)
	counter = txt(footer, "", 13, MUTED)
	counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager = hbox(footer, 4)
	pager.size_flags_horizontal = Control.SIZE_SHRINK_END
	rail_scroll = ScrollContainer.new()
	rail_scroll.custom_minimum_size.x=334
	rail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(rail_scroll)
	var rail := vbox(rail_scroll,10)
	var focus_card:=card(rail,8,Color("#82523a"))
	var focus_head:=hbox(focus_card,4)
	txt(focus_head,"ОБЗОР ИГРОКА",13,ORANGE,0,true)
	flex(focus_head)
	close_inspector=btn(focus_head,"‹ К таблице",func():
		narrow_inspect=false
		adapt())
	close_inspector.visible=false
	inspector=vbox(focus_card,7)
	if not rows.is_empty():
		selected_row=rows[0]
		var previous_id:=str(saved.get("selected_id",""))
		for entry in rows:
			if str(entry.id)==previous_id:
				selected_row=entry
				break
		selected_id=str(selected_row.id)
	update_inspector()
	var mine := card(rail, 6)
	var p: Dictionary = season.get("personal", {})
	var my_head := hbox(mine, 9)
	if not p.is_empty():
		portrait(my_head, p, 36)
	var my_copy := vbox(my_head, 1)
	txt(my_copy, "МОЯ ПОЗИЦИЯ", 13, D.BLUE, 0, true)
	if not p.is_empty():
		_short_name(my_copy, str(p.get("name", "—")), 17)
		var my_rank := int(p.get("rank", 0))
		txt(my_head, "#%d" % my_rank if my_rank > 0 else "—", 22, D.BLUE, 0, true)
		_elo(mine, p, 18)
		if rows.size() >= 20:
			var need := maxi(0, int(rows[19].elo)-int(p.get("elo", 0)))
			var gap_caption := "До ELO 20-го места: +%d" % need if bool(season.get("live", true)) else "Отставание от 20-го: %d ELO" % need
			var threshold := txt(mine, gap_caption if need > 0 else "Порог ELO топ-20 достигнут", 13, GOLD)
			threshold.mouse_filter = Control.MOUSE_FILTER_PASS
			threshold.tooltip_text = "При одинаковом ELO позиции могут различаться. Сравниваются прирост ELO и число матчей."
	else:
		var reason := "Пока нет позиции. Для участия нужно 10 матчей." if bool(season.get("live", true)) else "В архиве сезона нет твоей позиции."
		txt(mine, reason, 14, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rail_jump = btn(mine, "Показать меня  →", func(): jump_to_me(), true)
	rail_jump.disabled = jump_button.disabled
	rail_jump.tooltip_text = jump_button.tooltip_text
	rail_jump.visible = not p.is_empty()
	var podium := card(rail, 6)
	var podium_title := hbox(podium)
	txt(podium_title, "ЛИДЕРЫ СЕЗОНА", 13, GOLD, 0, true)
	flex(podium_title)
	txt(podium_title, "ELO", 13, MUTED, 0, true)
	if rows.is_empty():
		txt(podium, "Пока нет участников", 14, MUTED)
	for leader in rows.slice(0, 3):
		var row := hbox(podium, 7)
		_rank(row, int(leader.rank), 32)
		portrait(row, leader, 28)
		var who := btn(row, str(leader.name), func(): select_preview(leader))
		who.alignment = HORIZONTAL_ALIGNMENT_LEFT
		who.clip_text = true
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		who.tooltip_text = "Сравнить: %s" % str(leader.name)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.custom_minimum_size.y = 30
		who.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		txt(row, str(leader.elo), 16, medal(int(leader.rank)), 0, true)
	player_selected.connect(func(id: String):
		for entry in rows:
			if str(entry.id)==id:
				select_preview(entry)
				break)
	ready_layout=true
	per_page=10
	if get_viewport_rect().size.y>=1000: per_page=20
	page=floori(float(maxi(0,int(saved.get("offset",0))))/per_page)
	resized.connect(adapt)
	adapt()
func adapt() -> void:
	if not ready_layout: return
	var wide:=size.x>=RAIL_AT
	if wide: narrow_inspect=false
	rail_scroll.visible=wide or narrow_inspect
	table_frame.visible=wide or not narrow_inspect
	rail_scroll.size_flags_horizontal=Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
	close_inspector.visible=not wide and narrow_inspect
	var next := 20 if (get_viewport_rect().size.y if bool(season.get("embedded",false)) else size.y)>=1000.0 else 10
	var first := page*per_page
	per_page=next
	page=floori(float(first)/per_page)
	filter_rows(false)
func sort_value(p: Dictionary) -> Variant:
	if sort_key=="name": return str(p.get("name","")).to_lower()
	if sort_key=="role": return str(p.get("role","—")) if str(p.get("role","—"))!="—" else null
	if sort_key=="gap": return int(rows[0].elo)-int(p.elo) if not rows.is_empty() else null
	if sort_key=="level":
		var factory: Callable=season.get("level_factory",Callable())
		return factory.call(int(p.elo)) if factory.is_valid() else level(int(p.elo))
	if sort_key=="winrate":
		if not p.has("wins") or not p.has("losses"): return null
		var games:=int(p["wins"])+int(p["losses"])
		return float(p["wins"])/games if games>0 else null
	return p.get(sort_key)
func filter_rows(reset: bool = true) -> void:
	if reset:
		page=0
		table_scroll.scroll_vertical=0
	var q := search.text.strip_edges().to_lower()
	var scope:=rows.slice(0,top_limit)
	filtered=scope.filter(func(p): return matches_query(p,q))
	outside_count=0
	if not q.is_empty() and top_limit<rows.size():
		for p in rows.slice(top_limit):
			if matches_query(p,q): outside_count+=1
	expand_search.visible=outside_count>0
	search_hint.text="Ещё %d за пределами топ-%d"%[outside_count,top_limit] if outside_count>0 else ""
	(search_hint.get_parent() as Control).visible=outside_count>0
	reset_button.disabled=q.is_empty() and top_limit==200 and sort_key=="rank" and not descending
	filtered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var av: Variant=sort_value(a)
		var bv: Variant=sort_value(b)
		if av==null: return bv==null and int(a.rank)<int(b.rank)
		if bv==null: return true
		if av==bv: return int(a.rank)<int(b.rank)
		if av is String and bv is String:
			var cmp: int=av.naturalnocasecmp_to(bv)
			if cmp==0: return int(a.rank)<int(b.rank)
			return cmp>0 if descending else cmp<0
		return av>bv if descending else av<bv)
	render_page()
func matches_query(p: Dictionary,q: String) -> bool:
	if q.is_empty(): return true
	if q.begins_with("#"):
		var number:=q.trim_prefix("#").strip_edges()
		return number.is_valid_int() and int(number)==int(p.rank)
	return str(p.name).to_lower().contains(q) or (q.is_valid_int() and int(q)==int(p.rank))

func reset_filters() -> void:
	search.text=""
	top_limit=200
	limit_picker.select(TOP_LIMITS.find(top_limit))
	sort_key="rank"
	descending=false
	sync_sort_controls()
	filter_rows()

func jump_to_me() -> void:
	if narrow_inspect:
		narrow_inspect=false
		adapt()
	var own_rank:=int(season.get("personal",{}).get("rank",0))
	if own_rank<1 or own_rank>rows.size(): return
	# Expand only when necessary so a top-50 filter cannot hide the player's jump.
	if own_rank>top_limit:
		for limit in TOP_LIMITS:
			if own_rank<=limit:
				top_limit=limit
				break
		limit_picker.select(TOP_LIMITS.find(top_limit))
	search.text=""
	sort_key="rank"
	descending=false
	sync_sort_controls()
	filter_rows()
	for i in range(filtered.size()):
		if bool(filtered[i].get("active",filtered[i].get("own",false))):
			page=floori(float(i)/per_page)
			render_page()
			return
func set_page(n: int) -> void:
	page=n
	table_scroll.scroll_vertical=0
	render_page()
func render_page() -> void:
	for node in body.get_children(): body.remove_child(node); node.queue_free()
	for node in pager.get_children(): pager.remove_child(node); node.queue_free()
	var pages := maxi(1,ceili(float(filtered.size())/per_page))
	page=clampi(page,0,pages-1)
	var first := page*per_page
	var last := mini(first+per_page,filtered.size())
	var save_view: Callable=season.get("save_view",Callable())
	if save_view.is_valid(): save_view.call({"offset":first,"query":search.text,"sort":sort_key,"descending":descending,"top_limit":top_limit,"selected_id":selected_id})
	title.text="Топ-%d"%top_limit
	counter.text="Показано %d–%d из %d · топ-%d · %d на странице"%[first+1 if last>0 else 0,last,filtered.size(),top_limit,per_page]
	for i in range(first,last):
		var p: Dictionary=filtered[i]
		var frame := PanelContainer.new()
		var own := bool(p.get("active",p.get("own",false)))
		var rank := int(p.rank)
		var selected := str(p.id) == selected_id
		frame.add_theme_stylebox_override("panel", _row_style(selected, own, i%2 == 0))
		frame.custom_minimum_size.y = 32
		body.add_child(frame)
		var r := hbox(frame, CELL_GAP)
		_rank(r, rank, int(COLUMNS[0][1]))
		var factory: Callable=season.get("profile_factory",Callable())
		var name: Button
		if factory.is_valid():
			name=factory.call(p)
		else:
			name=Button.new()
			name.text=str(p.name)
			var avatar_factory: Callable=season.get("avatar_factory",Callable())
			if avatar_factory.is_valid():
				name.icon=avatar_factory.call(p)
				name.expand_icon=true
				name.add_theme_constant_override("icon_max_width",26)
			name.pressed.connect(func(): player_selected.emit(str(p.id)))
		if own: name.text+=" · ВЫ"
		name.alignment=HORIZONTAL_ALIGNMENT_LEFT
		name.clip_text=true
		name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		name.add_theme_constant_override("h_separation",7)
		name.add_theme_color_override("icon_disabled_color",Color.WHITE)
		name.add_theme_font_size_override("font_size",14)
		name.add_theme_font_override("font",D.BOLD)
		name.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		name.add_theme_stylebox_override("hover",skin(D.RAISED,ORANGE.darkened(0.35),4,0))
		name.add_theme_stylebox_override("pressed",skin(Color("#38271f"),ORANGE,4,0))
		name.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,4,0))
		name.add_theme_color_override("font_color",D.BLUE if own else INK)
		r.add_child(name)
		var role := str(p.get("role","—"))
		txt(r,role,13,p.get("role_color",Color("#af9be8")),0,true)
		var rank_box := hbox(r,0)
		rank_box.size_flags_horizontal=Control.SIZE_FILL
		rank_box.alignment=BoxContainer.ALIGNMENT_CENTER
		badge(rank_box,int(p.elo))
		txt(r,str(p.elo),15,INK,0,true)
		var delta := int(rows[0].elo)-int(p.elo) if not rows.is_empty() else 0
		var gap := "Лидер" if rank == 1 else "0" if delta == 0 else "−%d" % delta
		txt(r, gap, 13, GOLD if rank == 1 else MUTED)
		txt(r,"%+d"%int(p.gain),14,GREEN if int(p.gain)>=0 else RED,0,true)
		txt(r,str(p.played),14,MUTED)
		var sample:=int(p.get("sample",0))
		var partial:=sample<int(p.played)
		var suffix: String="*" if partial else ""
		var wl_suffix: String="" if bool(p.get("wl_full",false)) else suffix
		var adr_suffix: String="*" if int(p.get("adr_sample",sample))<int(p.played) else ""
		var wl:=txt(r,"%d/%d%s"%[int(p.get("wins",0)),int(p.get("losses",0)),wl_suffix] if p.has("wins") else "—",13,INK)
		var total_wl:=int(p.get("wins",0))+int(p.get("losses",0))
		var win_percent:=txt(r,"%.1f%%%s"%[100.0*int(p.get("wins",0))/total_wl,wl_suffix] if total_wl>0 else "—",13,GREEN if total_wl>0 and int(p.get("wins",0))*2>=total_wl else RED if total_wl>0 else MUTED,0,true)
		var adr:=txt(r,"%.1f%s"%[float(p["adr"]),adr_suffix] if p.get("adr")!=null else "—",14,INK)
		var avg:=txt(r,"%.1f%s"%[float(p["avg_kills"]),suffix] if p.get("avg_kills")!=null else "—",14,INK)
		var kd:=txt(r,"%.2f%s"%[float(p["kdr"]),suffix] if p.get("kdr")!=null else "—",14,INK)
		var outcomes:=int(p.get("wins",0))+int(p.get("losses",0))
		var wl_note: String=" · %.1f%% побед"%(100.0*int(p.get("wins",0))/outcomes) if outcomes>0 else ""
		wl.tooltip_text="Победы / поражения. Доступно: %d / %d матчей."%[int(p.played) if bool(p.get("wl_full",false)) else sample,int(p.played)]+wl_note
		if outcomes>0:
			wl.add_theme_color_override("font_color",GREEN if int(p.get("wins",0))>int(p.get("losses",0)) else RED if int(p.get("wins",0))<int(p.get("losses",0)) else MUTED)
		adr.tooltip_text="Средний урон за раунд. Матчей с уроном: %d / %d."%[int(p.get("adr_sample",sample)),int(p.played)]
		avg.tooltip_text="Убийств за матч. Доступно: %d / %d."%[sample,int(p.played)]
		kd.tooltip_text="Убийства / смерти. Доступно: %d / %d."%[sample,int(p.played)]
		var inspect_button:=btn(r,"›",func(): select_preview(p),selected,48)
		inspect_button.custom_minimum_size.y=26
		inspect_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		inspect_button.add_theme_font_size_override("font_size", 18)
		inspect_button.tooltip_text="Сравнить статистику игрока со своей"
		win_percent.tooltip_text=wl.tooltip_text
		for column in range(r.get_child_count()):
			var cell:=r.get_child(column) as Control
			var key := str(COLUMNS[column][0])
			cell.custom_minimum_size.x = float(COLUMNS[column][1])
			weight_column(cell,key)
			if cell is Label:
				cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				cell.clip_text=true
				cell.mouse_filter=Control.MOUSE_FILTER_PASS
				if cell.tooltip_text.is_empty(): cell.tooltip_text=cell.text
				if sort_key==key and key in ["adr","avg_kills","kdr","played","gap"]:
					cell.add_theme_color_override("font_color",Color("#ffd1b9"))
	if filtered.is_empty():
		var no_entries := rows.is_empty()
		var no_season := "Пока нет участников" if bool(season.get("live", true)) else "В архиве нет строк рейтинга"
		var no_match := "Нет совпадений в выбранном топе" if outside_count > 0 else "По запросу ничего не найдено"
		var empty := vbox(body, 3)
		var heading := txt(empty, no_season if no_entries else no_match, 18, INK, 0, true)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		heading.custom_minimum_size.y = 56
		var hint := "Попробуй другой ник или точное место, например #87." if outside_count == 0 else "Расширь поиск до топ-200."
		if no_entries:
			hint = "Для участия нужно сыграть 10 матчей сезона." if bool(season.get("live", true)) else "Выбери другой сезон."
		txt(empty, hint, 14, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn(pager,"‹",func(): set_page(page-1),false,42).disabled=page==0
	var previous_visible:=-1
	for n in range(pages):
		if pages>10 and n!=0 and n!=pages-1 and absi(n-page)>2: continue
		if previous_visible>=0 and n>previous_visible+1: txt(pager,"…",14,MUTED)
		btn(pager,str(n+1),func(): set_page(n),n==page,34)
		previous_visible=n
	btn(pager,"›",func(): set_page(page+1),false,42).disabled=page==pages-1
