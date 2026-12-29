extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _add_prospect_badge(parent: Control, kind: String) -> void:
	if kind.is_empty():
		return
	var badge := _label(State.Attributes.prospect_label(kind,scene.ui_language),11,State.Attributes.prospect_color(kind),true)
	badge.name = "TalentBadge"
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.tooltip_text = State.Attributes.prospect_hint(kind,scene.ui_language)
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(badge)

func _add_faceit_player(parent: Control, p: Dictionary) -> void:
	var card := _card(parent, "", "", 76)
	var margin := card.get_parent() as MarginContainer
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	card.add_child(row)
	var nickname := _profile_button(str(p["id"]), "%s%s" % [p["name"], scene._t(" · YOU") if p["id"] == "you" else ""], 36)
	State.ClubBadge.attach_current(scene,nickname,str(p["id"]))
	nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(nickname)
	row.add_child(_label("%d ELO  ·  #%d" % [int(p["elo"]), int(p["rank"])], 12, State.FACEIT_ORANGE, true))
	if load("res://scripts/link_faceit_connections.gd").person_fields_visible(scene.career,p):
		_add_prospect_badge(card,State.Attributes.prospect_kind(p))
	if State.FaceitWorld.public_rating_anomaly(p,p.get("stats",{})):
		var warning := _label("Необычные результаты · не доказательство", 11, Color("#f4bd63"), true)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(warning)
	if bool(p.get("potential_smurf", false)):
		card.add_child(_label("Potential smurf", 11, Color("#f4bd63"), true))
	var s: Dictionary = p["stats"]
	var line := "%d matches  ·  Last %d:  %.0f%% WR  |  %.1f K  |  %.2f K/D  |  %.0f%% HS" % [int(p["matches"]), int(s["count"]), float(s["winrate"]), float(s["avg_kills"]), float(s["kd"]), float(s["hs"])]
	if int(s["count"]) == 0:
		line = "%d matches  ·  No recorded recent stats" % int(p["matches"])
	var line_label := _label(line, 11, State.MUTED, false)
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(line_label)
	if p.has("role"):
		card.add_child(_label(scene._t("%s  ·  %.1f ROLE SKILL  ·  CT %s") % [p["role"],float(p["role_skill"]),p["ct_position"]], 11, State.ACCENT if p["id"]=="you" else State.TEXT, false))
	if not scene.match_busy:
		var detail: Dictionary = scene.room_result.get("player_stats", {}).get(p["id"], {})
		if not detail.is_empty():
			card.add_child(_label(scene._t("THIS MATCH  ·  %d K / %d D  ·  %d HS") % [int(detail["kills"]), int(detail["deaths"]), int(detail["headshots"])], 10, State.TEXT, false))

func _refresh_match_chat() -> void:
	State.Views.MatchRoomView.refresh_match_chat(scene)

func _update_room_score(room_just_built: bool = false) -> void:
	State.Views.MatchRoomView.update_room_score(scene, room_just_built)

func _on_map_selected(index: int) -> void:
	if scene.match_busy or scene.activity_busy or index < 0 or index >= State.VisualAssets.MAPS.size():
		return
	scene.selected_map = State.VisualAssets.MAPS[index]
	if is_instance_valid(scene.map_picker_ref):
		scene.map_picker_ref.select(index)
	var preferred:=scene.page_container.find_child("FaceitPreferredMap",true,false) as Label
	if is_instance_valid(preferred): preferred.text=scene.selected_map
	var artwork := scene.fixed_page_bar.find_child("FaceitLobbyArtwork",true,false) as TextureRect
	if is_instance_valid(artwork): artwork.texture=State.VisualAssets.map_art(scene.selected_map)
	State.Views.QueueView.refresh_map_cards(scene)

func _build_map_cards(parent: Control = null) -> void:
	State.Views.QueueView.build_map_cards(scene, parent)

func _profile_button(id: String, title: String, icon_size: int = 32, min_width: int = 120, requested_tab: String = "", show_club: bool=false, context: Dictionary={}) -> Button:
	var identity := id
	if id.is_empty() or (id != "you" and not id.begins_with("npc_")):
		var found := State.PlayerProfile.resolve_id(scene.career,id,title)
		if not found.is_empty():
			identity = found
	icon_size = maxi(18, roundi(float(icon_size) * 0.85))
	var button := _button("", Callable(scene, "_open_context_profile").bind(identity,requested_tab), false)
	# Nicknames are user data, not translation keys.
	button.text = title
	button.icon = State.VisualAssets.account_avatar(scene.career,identity if not identity.is_empty() else title)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", icon_size)
	var width := min_width if min_width > 0 else maxi(76, icon_size + 15 + title.length() * 8)
	button.custom_minimum_size = Vector2(width, icon_size + 6)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = scene._t("Open profile: ") + title
	button.set_meta("profile_id",identity)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var person := State.FaceitWorld.profile(scene.career,identity) if not identity.is_empty() else {}
	button.disabled = person.is_empty()
	# Generic account buttons can be rendered by archived matches, friends,
	# ladders and popups. Never use an owner's private age in their tooltip.
	if scene.active_page in ["SCENE","CLUBS","PRO_STATS","TOURNAMENTS","ROSTER","MARKET"] and not scene.faceit_workspace:
		# Verify the current account only when the hint is actually requested.
		# Never eagerly scan the entire account inventory once per roster cell.
		button.mouse_entered.connect(scene._hltv_profile_hint.bind(button,identity,title))
		button.mouse_exited.connect(func(): button.tooltip_text=scene._t("Open profile: ")+title)
	elif State.LinkConnections.person_fields_visible(scene.career,person,"you",context.get("verification")):
		var age_hint := State.AgeUI.hint(person,int(scene.career.get("day",1)),scene.ui_language)
		if not age_hint.is_empty(): button.tooltip_text += "\n"+age_hint
	State.ProfileHover.button(button,scene._profile_hover_color())
	if show_club: State.ClubBadge.attach_current(scene,button,identity,false,State.ClubBadge.INLINE_SIZE,context)
	return button

func _hltv_profile_hint(button: Button,id: String,title: String) -> void:
	if not is_instance_valid(button): return
	button.tooltip_text=scene._t("Open profile: ")+title
	var person := State.FaceitWorld.profile(scene.career,id)
	if State.LinkConnections.person_fields_visible(scene.career,person):
		var age_hint := State.AgeUI.hint(person,int(scene.career.get("day",1)),scene.ui_language)
		if not age_hint.is_empty(): button.tooltip_text+="\n"+age_hint

func _add_page_header(kicker: String, title: String, description: String) -> void:
	if not scene.faceit_workspace and State.CyberDesign.enabled(scene.active_page):
		State.CyberDesign.header(scene, scene.page_container, kicker, title, description)
		return
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 3)
	scene.page_container.add_child(header)
	header.add_child(_label(kicker, 11, State.ACCENT, true))
	var heading := _label(title, 31, State.TEXT, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(heading)
	var accent_rule := ColorRect.new()
	accent_rule.color = State.FaceitPortal.ORANGE if scene.faceit_workspace else State.ACCENT
	accent_rule.custom_minimum_size = Vector2(42, 3)
	accent_rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(accent_rule)
	var description_label := _label(description, 14, State.MUTED, false)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(description_label)

func _add_stat_card(parent: Control, title: String, value: String, note: String) -> void:
	var card := _card(parent, title, "", 108)
	card.add_child(_label(value, 30, State.ACCENT if title == "CURRENT ELO" else State.TEXT, true))
	card.add_child(_label(note, 11, State.MUTED, false))

func _card(parent: Control, heading: String = "", subheading: String = "", min_height: float = 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0, State.InterfaceUI.compact_card_height(min_height))
	var card_skin: StyleBoxFlat = _make_style(State.FaceitPalette.FACEIT_PANEL,State.FaceitPalette.FACEIT_LINE,5) if scene.faceit_workspace else (State.CyberDesign.workspace_card(scene.active_page,State.CyberDesign.page_accent(scene.active_page),not heading.is_empty()) if State.CyberDesign.enabled(scene.active_page) else State.InterfaceUI.card_style())
	var card_accent: Color = State.FaceitPortal.ORANGE if scene.faceit_workspace else (State.CyberDesign.page_accent(scene.active_page) if State.CyberDesign.enabled(scene.active_page) else State.ACCENT)
	panel.add_theme_stylebox_override("panel", State.InterfaceUI.SurfaceDetails.card(card_skin,card_skin.border_color,card_accent,not heading.is_empty()))
	parent.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)
	if not heading.is_empty():
		var heading_label := _label(heading, 15 if scene.faceit_workspace else 16, State.FaceitPortal.WHITE if scene.faceit_workspace else (State.CyberDesign.WHITE if State.CyberDesign.enabled(scene.active_page) else State.TEXT), true)
		heading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(heading_label)
	if not subheading.is_empty():
		var subheading_label := _label(subheading, 11, State.MUTED, false)
		subheading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(subheading_label)
	return column

func _badge(text_value: String, background: Color, foreground: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.add_theme_stylebox_override("panel", _make_style(background, background, 6))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	badge.add_child(margin)
	margin.add_child(_label(text_value, 9, foreground, true))
	return badge

func _button(text_value: String, callback: Callable, accent: bool) -> Button:
	var button := Button.new()
	button.text = scene._t(text_value)
	button.begin_bulk_theme_override()
	if accent: button.add_theme_font_override("font",State.InterfaceUI.TextReadability.BOLD)
	button.custom_minimum_size = Vector2(0, 31)
	if not State.CyberDesign.is_hltv(scene.active_page) or button.text.length()>32:
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", State.InterfaceUI.TextReadability.CONTROL_TEXT)
	button.tooltip_text = button.text
	# Both workspace skins supply every state. Only the fallback needs
	# these colors and styles before the final polish.
	if not scene.faceit_workspace and not State.CyberDesign.enabled(scene.active_page):
		button.add_theme_color_override("font_disabled_color", State.MUTED)
		button.add_theme_stylebox_override("disabled", _make_style(State.PANEL_ALT, State.LINE, 8))
		button.add_theme_color_override("font_color", State.BG if accent else State.TEXT)
		button.add_theme_color_override("font_hover_color", State.BG if accent else State.ACCENT)
		button.add_theme_color_override("font_pressed_color", State.BG if accent else State.ACCENT)
		button.add_theme_stylebox_override("normal", _make_style(State.ACCENT if accent else State.PANEL_ALT, State.ACCENT if accent else State.LINE, 8))
		button.add_theme_stylebox_override("hover", _make_style(Color(0.84, 1.0, 0.40, 1.0) if accent else Color(0.10, 0.13, 0.16, 1.0), State.ACCENT if accent else State.LINE, 8))
		button.add_theme_stylebox_override("pressed", _make_style(State.ACCENT if accent else State.PANEL, State.ACCENT if accent else State.LINE, 8))
	button.end_bulk_theme_override()
	if scene.faceit_workspace:
		State.FaceitPortal.decorate_button(scene,button,accent)
	elif State.CyberDesign.enabled(scene.active_page):
		State.CyberDesign.action(button,accent,State.CyberDesign.page_accent(scene.active_page),scene.active_page)
	else:
		State.InterfaceUI.SurfaceDetails.action(button,State.ACCENT)
	if callback.get_method() in [&"_open_profile",&"_open_context_profile",&"_preview_profile"]:
		State.ProfileHover.button(button,scene._profile_hover_color())
	button.pressed.connect(callback)
	return button

func _label(text_value: String, size: int, color: Color, strong: bool) -> Label:
	var label := Label.new()
	label.text = scene._t(text_value)
	label.begin_bulk_theme_override()
	label.add_theme_font_size_override("font_size", State.InterfaceUI.compact_font(size))
	var ink := color
	if scene.faceit_workspace:
		if color == State.ACCENT:
			ink = State.FaceitPortal.ORANGE
		elif color == State.TEXT:
			ink = State.FaceitPortal.WHITE
		elif color == State.MUTED or color == State.FAINT:
			ink = State.FaceitPortal.MUTED
		else:
			ink = State.FaceitPalette.faceit_ink(color)
	elif State.CyberDesign.enabled(scene.active_page):
		ink = State.CyberDesign.ink(color,scene.active_page)
	label.add_theme_color_override("font_color", ink)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if label.text.length() > 32 else TextServer.AUTOWRAP_OFF
	if strong:
		label.add_theme_font_override("font", State.InterfaceUI.strong_font(State.InterfaceUI.make_theme().default_font))
	label.end_bulk_theme_override()
	return label

func _make_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	if not scene.faceit_workspace and State.CyberDesign.enabled(scene.active_page):
		background = State.CyberDesign.surface_color(background,scene.active_page)
		border = State.CyberDesign.surface_color(border,scene.active_page)
	var style := StyleBoxFlat.new()
	style.bg_color = State.FaceitPalette.faceit_surface(background) if scene.faceit_workspace else State.InterfaceUI.surface_tint(background)
	style.border_color = State.FaceitPalette.faceit_surface(border) if scene.faceit_workspace else State.InterfaceUI.surface_tint(border)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style

func _progress(value: float, fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = clampf(value, 0.0, 100.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 9)
	bar.add_theme_stylebox_override("background", _make_style(State.FaceitPalette.FACEIT_RAISED,State.FaceitPalette.FACEIT_LINE,4) if scene.faceit_workspace else (_make_style(State.CyberDesign.ALT, State.CyberDesign.LINE, 5) if State.CyberDesign.enabled(scene.active_page) else _make_style(State.PANEL_ALT, State.PANEL_ALT, 5)))
	var ink := State.FaceitPortal.ORANGE if scene.faceit_workspace and fill_color==State.ACCENT else (State.CyberDesign.ink(fill_color,scene.active_page) if not scene.faceit_workspace and scene.active_page=="TRAINING" else (State.CyberDesign.ink(fill_color) if not scene.faceit_workspace and State.CyberDesign.enabled(scene.active_page) else fill_color))
	bar.add_theme_stylebox_override("fill", State.InterfaceUI.SurfaceDetails.progress_fill(_make_style(ink, ink, 5),ink))
	return bar

func _add_rule(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color = State.FaceitPalette.FACEIT_LINE if scene.faceit_workspace else State.LINE
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.custom_minimum_size = Vector2(0, 1)
	parent.add_child(rule)

func _tier_progress() -> float:
	var elo := int(scene.career.get("elo", 650))
	var target: Dictionary = State.GameData.next_target(elo)
	var floor_value := int(target["floor"])
	var target_value := int(target["elo"])
	if target_value <= floor_value:
		return 100.0
	return clampf(float(elo - floor_value) / float(target_value - floor_value) * 100.0, 0.0, 100.0)

func _tier_unlocked(tier: String) -> bool:
	var elo := int(scene.career.get("elo", 650))
	match tier:
		"T3":
			return elo >= 1400
		"T2":
			return elo >= 1750
		"T1":
			return elo >= 2100
	return false

func _signed(value: int) -> String:
	return ("+" if value >= 0 else "") + str(value)
