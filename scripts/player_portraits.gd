extends RefCounted

# Cosmetic character identity, independent of individual FACEIT accounts.
const COUNT := 30
const LEGACY_COUNT := 10
const FIELD := "player_portrait"
const BASE := "res://assets/player_portraits/portrait_%02d.webp"
const TextureCache=preload("res://scripts/texture_cache.gd")
static var _cache:=TextureCache.new(12,16*1024*1024)

static func cache_metrics() -> Dictionary:
	return _cache.metrics()

static func clear_cache() -> void:
	_cache.clear()


static func valid(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and int(value) >= 0 and int(value) < COUNT

static func choice(c: Dictionary) -> int:
	var value: Variant = c.get(FIELD, -1)
	return int(value) if valid(value) else posmod(str(c.get("player_name", "ROOKIE")).hash(), LEGACY_COUNT)

static func texture(index: int) -> Texture2D:
	if not valid(index): return null
	var key:=str(index)
	var cached:=_cache.lookup(key)
	if cached!=null: return cached
	var path := BASE % (index + 1)
	if not ResourceLoader.exists(path, "Texture2D"): return null
	var result := ResourceLoader.load(path, "Texture2D") as Texture2D
	return _cache.store(key,result)

static func available() -> bool:
	for index in range(COUNT):
		if texture(index) == null: return false
	return true

static func _gallery_textures() -> Array[Texture2D]:
	# Snapshot only handles already in the LRU before loading any misses.
	# Otherwise the first rows evict the last rows before the same gallery
	# can reuse them. The returned array is temporary; the buttons own their
	# textures for the lifetime of the gallery, as before.
	var images: Array[Texture2D] = []
	images.resize(COUNT)
	for index in range(COUNT):
		images[index] = _cache.lookup(str(index))
	for index in range(COUNT):
		if images[index] == null:
			images[index] = texture(index)
	return images

static func surface(fill: Color, edge: Color, radius: int = 9, border: int = 1, padding: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding
	s.content_margin_bottom = padding
	return s

static func style_button(button: Button, accent: Color, primary: bool = false) -> void:
	var ink := Color("#dbe6ef")
	button.add_theme_stylebox_override("normal", surface(accent.darkened(0.7) if primary else Color("#15212e"), accent if primary else Color("#304457")))
	button.add_theme_stylebox_override("hover", surface(accent.darkened(0.68), accent))
	button.add_theme_stylebox_override("pressed", surface(accent.darkened(0.65), accent, 9, 2))
	button.add_theme_stylebox_override("hover_pressed", surface(accent.darkened(0.55), accent, 9, 2))
	button.add_theme_stylebox_override("focus", surface(Color(0,0,0,0), accent.lightened(0.35), 9, 2, 0))
	button.add_theme_stylebox_override("disabled", surface(Color("#111820"), Color("#27343e")))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_font_size_override("font_size", 13)

static func caption(value: String, tint: Color, size: int = 13) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", size)
	return label

# Creation fills the actual available gallery width, not the monitor width.
# Keep the dialog's existing scroll/jump layout and sizing independent.
static func _fit_creation_grid(scroll: ScrollContainer, grid: GridContainer, selected: int) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(grid) or scroll.size.x <= 0.0:
		return
	var gap := grid.get_theme_constant("h_separation")
	var reserved := maxf(16.0, scroll.get_v_scroll_bar().get_combined_minimum_size().x)
	var usable := maxi(1, floori(scroll.size.x - reserved))
	const MIN_TILE := 76
	var capacity := floori(float(usable + gap) / float(MIN_TILE + gap))
	# Full rows whenever possible; ten columns expose all three collections.
	var columns := 10 if capacity >= 10 else (6 if capacity >= 6 else (5 if capacity >= 5 else 3))
	var changed := grid.columns != columns
	grid.columns = columns
	var cell_width := maxi(MIN_TILE, floori(float(usable - gap * (columns - 1)) / float(columns)))
	var cell_height := clampi(cell_width + 20, 100, 154)
	if columns == 10:
		var row_gap := grid.get_theme_constant("v_separation")
		cell_height = clampi(mini(cell_height, floori((scroll.size.y - 2.0 * row_gap - 2.0) / 3.0)), 96, 154)
	for child in grid.get_children():
		var card := child as Button
		if card == null:
			continue
		var minimum := Vector2(MIN_TILE, cell_height)
		if card.custom_minimum_size != minimum:
			card.custom_minimum_size = minimum
		var icon_width := maxi(1, mini(cell_width - 16, cell_height - 34))
		if card.get_theme_constant("icon_max_width") != icon_width:
			card.add_theme_constant_override("icon_max_width", icon_width)
	scroll.scroll_horizontal = 0
	if changed and selected >= 0 and selected < grid.get_child_count():
		scroll.call_deferred("ensure_control_visible", grid.get_child(selected))

static func picker(parent: Control, selected: int, ru: bool, on_change: Callable, tile: int = 106, accent: Color = Color("#55dce8"), dialog_mode: bool = false, viewport_size: Vector2 = Vector2.ZERO) -> GridContainer:
	var initial := selected if valid(selected) else 0
	var portraits := _gallery_textures()
	var viewport := parent.get_viewport_rect().size if viewport_size == Vector2.ZERO else viewport_size
	var compact := viewport.x < 1000.0
	var side := 142 if compact else 190
	var card_size := mini(tile, 84 if compact else 100)
	var shell := HBoxContainer.new()
	shell.name = "PlayerPortraitGallery"
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_constant_override("separation", 14)
	parent.add_child(shell)
	var preview := PanelContainer.new()
	preview.custom_minimum_size.x = side + 20
	preview.add_theme_stylebox_override("panel", surface(Color("#101a25"), Color("#354b5e"), 12, 1, 10))
	shell.add_child(preview)
	var preview_body := VBoxContainer.new()
	preview_body.add_theme_constant_override("separation", 9)
	preview.add_child(preview_body)
	preview_body.add_child(caption("ВЫБРАННЫЙ ПОРТРЕТ" if ru else "SELECTED PORTRAIT", accent, 12))
	var image := TextureRect.new()
	image.name = "PlayerPortraitPreview"
	image.custom_minimum_size = Vector2(side, side)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_body.add_child(image)
	var number := caption("", Color("#f1f5fa"), 20)
	number.name = "PlayerPortraitSelection"
	preview_body.add_child(number)
	var collection := caption("", Color("#a6b8ca"), 13)
	preview_body.add_child(collection)
	var note := caption("Только внешний вид.\nНавыки не меняются." if ru else "Appearance only.\nSkills are unchanged.", Color("#8fa2b5"), 12)
	preview_body.add_child(note)
	var library := VBoxContainer.new()
	library.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	library.add_theme_constant_override("separation", 8)
	shell.add_child(library)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	library.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.name = "PlayerPortraitScroll"
	scroll.custom_minimum_size = Vector2((card_size + 7) * (4 if compact else 5) + 15, clampf(viewport.y * (0.50 if dialog_mode else 0.39), 220, 450 if dialog_mode else 350))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if not dialog_mode:
		# A disabled horizontal axis propagates the grid minimum to the outer
		# menu, preventing the columns from shrinking on window resize.
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroll.custom_minimum_size.x = 3 * 76 + 2 * 7 + 18
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	library.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "PlayerPortraitGrid"
	grid.columns = 4 if compact else 5
	if not dialog_mode:
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)
	var update_preview := func(index: int, portrait: Texture2D):
		image.texture = portrait
		number.text = ("Портрет %02d / %02d" if ru else "Portrait %02d / %02d") % [index + 1, COUNT]
		collection.text = (["Основная серия", "Неоновая серия", "Повседневная серия"] if ru else ["Original series", "Neon series", "Everyday series"])[floori(index / 10.0)]
	update_preview.call(initial, portraits[initial])
	var group := ButtonGroup.new()
	group.allow_unpress = false
	for index in range(COUNT):
		var button := Button.new()
		button.name = "PlayerPortrait%d" % index
		button.text = ("✓  %02d" if index == initial else "%02d") % (index + 1)
		button.tooltip_text = ("Портрет %02d" if ru else "Portrait %02d") % (index + 1)
		button.icon = portraits[index]
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(card_size, card_size + 20)
		if not dialog_mode:
			button.custom_minimum_size.x = 76
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_constant_override("icon_max_width", card_size - 16)
		style_button(button, accent)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == initial
		button.disabled = button.icon == null
		button.pressed.connect(func():
			for item in grid.get_children():
				item.text = ("✓  %02d" if item == button else "%02d") % (item.get_index() + 1)
			update_preview.call(index, _cache.store(str(index), button.icon))
			on_change.call(index))
		grid.add_child(button)
	for index in range(0, COUNT, 10):
		var jump := Button.new()
		jump.name = "PlayerPortraitSeries%d" % floori(index / 10.0)
		jump.text = "%02d–%02d" % [index + 1, mini(index + 10, COUNT)]
		jump.tooltip_text = ("Перейти к портретам %s" if ru else "Go to portraits %s") % jump.text
		style_button(jump, accent)
		jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jump.pressed.connect(func(): scroll.ensure_control_visible(grid.get_child(index)))
		tabs.add_child(jump)
	if not dialog_mode:
		var reflow := func():
			var current := group.get_pressed_button()
			var active := current.get_index() if current != null else initial
			_fit_creation_grid(scroll, grid, active)
		scroll.resized.connect(reflow, CONNECT_DEFERRED)
		reflow.call_deferred()
	scroll.call_deferred("ensure_control_visible", grid.get_child(initial))
	return grid

static func open_picker(owner: Control, selected: int, ru: bool, on_confirm: Callable) -> void:
	if is_instance_valid(owner.find_child("PlayerPortraitDialog", false, false)): return
	var dialog := ConfirmationDialog.new()
	dialog.name = "PlayerPortraitDialog"
	dialog.title = "ПОРТРЕТ ПЕРСОНАЖА" if ru else "CHARACTER PORTRAIT"
	dialog.ok_button_text = "Сохранить портрет" if ru else "Save portrait"
	dialog.cancel_button_text = "Отмена" if ru else "Cancel"
	dialog.set_meta("portrait", selected if valid(selected) else 0)
	owner.add_child(dialog)
	var accent := Color("#55dce8")
	var theme := Theme.new()
	if owner.theme != null: theme.merge_with(owner.theme)
	var window_border := surface(Color("#0b1420"), Color("#37536a"), 10, 1, 0)
	window_border.expand_margin_top = 32
	window_border.expand_margin_left = 4
	window_border.expand_margin_right = 4
	window_border.expand_margin_bottom = 4
	theme.set_stylebox("embedded_border", "Window", window_border)
	theme.set_stylebox("embedded_unfocused_border", "Window", window_border)
	theme.set_stylebox("panel", "AcceptDialog", surface(Color("#0b1420"), Color("#37536a"), 12, 1, 12))
	dialog.theme = theme
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	dialog.add_child(body)
	body.add_child(caption(("ГАЛЕРЕЯ  /  %d ПОРТРЕТОВ" if ru else "GALLERY  /  %d PORTRAITS") % COUNT, accent, 19))
	body.add_child(caption("Выбери аватар и подтверди изменение." if ru else "Choose an avatar and confirm the change.", Color("#a6b8ca"), 13))
	var grid := picker(body, selected, ru, func(index: int): dialog.set_meta("portrait", index), 100, accent, true, owner.get_viewport_rect().size)
	style_button(dialog.get_ok_button(), accent, true)
	style_button(dialog.get_cancel_button(), accent)
	var all_loaded := grid.get_child_count() == COUNT
	for node in grid.get_children():
		var card := node as Button
		if card == null or card.icon == null:
			all_loaded = false
			break
	dialog.get_ok_button().disabled = not all_loaded
	dialog.confirmed.connect(func():
		on_confirm.call(int(dialog.get_meta("portrait")))
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

static func avatar_button(ui, dimensions: Vector2, fallback: Texture2D = null) -> Button:
	var button := Button.new()
	button.name = "ChangePlayerPortrait"
	var image := texture(choice(ui.career))
	button.icon = image if image != null else fallback
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = dimensions
	button.add_theme_constant_override("icon_max_width", int(dimensions.x) - 6)
	button.tooltip_text = "Изменить портрет" if ui.ui_language == "ru" else "Change portrait"
	button.disabled = ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
	button.pressed.connect(func():
		if ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running: return
		open_picker(ui, choice(ui.career), ui.ui_language == "ru", func(index: int):
			if ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running: return
			if not valid(index) or texture(index) == null: return
			ui.career[FIELD] = index
			ui._save_faceit_social()))
	return button
