extends RefCounted

enum RoomColumn { PLAYER, ROLE, KILLS, DEATHS, ASSISTS, ADR, HS_PERCENT, RATING, GEAR }

const CareerColors = preload("res://scripts/career_ui/colors.gd")
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const FaceitTeamName = preload("res://scripts/faceit_team_name.gd")
const Matchroom = preload("res://scripts/matchroom_layout.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const CTPositions = preload("res://scripts/ct_positions.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const RoundTimeline = preload("res://scripts/match_round_timeline.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const StatsUI = preload("res://scripts/stats_ui.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const TEXT := InterfaceUI.TEXT
const ROOM_TABLE_SIZE := InterfaceUI.TextReadability.CONTROL_TEXT
const BoardText = InterfaceUI.TextReadability
const ROOM_COLUMN_GAP := 11
const FACEIT_ORANGE := CareerColors.FACEIT_ORANGE


# Graphite matchroom styling is isolated from the career hub.
static func make_panel(ui: Control, parent: Control, heading: String = "") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Broadcast.skin(Color("#18212b"),Broadcast.MUTED,1))
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 10)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)
	if not heading.is_empty():
		content.add_child(ui._label(heading, 11, Color("#b5b6ba"), true))
	return content


static func match_team_name(ui: Control, side: int) -> String:
	var lobby: Dictionary = ui.room_result.get("lobby", {})
	var team: Array = lobby.get("ours" if side == 0 else "theirs", [])
	return FaceitTeamName.label(team,"Твоя команда" if side==0 else "Соперники")


static func match_metric(ui: Control, value: String, width: float, color: Color) -> Label:
	var cell: Label = ui._label(value, ROOM_TABLE_SIZE, color, false)
	cell.set_meta(&"nr_control_text",true)
	cell.add_theme_font_override("font", BoardText.overlay_font())
	cell.add_theme_font_size_override("font_size", ROOM_TABLE_SIZE)
	cell.custom_minimum_size.x = width
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell.autowrap_mode = TextServer.AUTOWRAP_OFF
	cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return cell


# FACEIT match table: keep the original two-team layout and canonical row
# indices, but use the site's flat graphite surfaces and orange navigation.
static func room_table_skin(fill: Color,edge: Color,padding: int=0) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color=fill
	st.border_color=edge
	st.set_corner_radius_all(3)
	st.set_content_margin_all(padding)
	# Preserve explicit FACEIT colors through the generic UI palette pass.
	st.set_meta("lobby_surface",true)
	return st


static func style_tab(button: Button,selected: bool,action: bool=false) -> void:
	var orange := Color("#ff5500")
	var active_fill := orange if action and selected else Color("#242424")
	var base := room_table_skin(active_fill if selected else Color("#161616"),orange if selected else Color("#333333"),7)
	base.border_width_bottom=3 if selected and not action else 1
	var hover := room_table_skin(Color("#ff762e") if action and selected else Color("#2a2a2a"),orange,7)
	hover.border_width_bottom=3 if selected and not action else 1
	var pressed := room_table_skin(Color("#e64b00") if action and selected else Color("#282828"),orange,7)
	pressed.border_width_bottom=3 if not action else 1
	var focus := room_table_skin(Color.TRANSPARENT,orange,7)
	focus.set_border_width_all(1)
	var disabled := room_table_skin(Color("#171717"),Color("#292929"),7)
	button.add_theme_stylebox_override("normal",base)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",hover)
	button.add_theme_stylebox_override("focus",focus)
	button.add_theme_stylebox_override("disabled",disabled)
	var ink := Color("#101010") if action and selected else (orange if selected else Color("#d0d0d0"))
	for key in ["font_color","font_pressed_color","font_hover_pressed_color","font_hover_color"]:
		button.add_theme_color_override(key,ink)
	button.add_theme_color_override("font_disabled_color",Color("#777777"))
	button.custom_minimum_size.y=34


static func build(ui: Control, parent: Control) -> void:
	var board: Array = ui.room_result.get("scoreboard", [])
	var lobby: Dictionary = ui.room_result.get("lobby", {})
	var parties:=Matchroom.MatchParties.index(ui.room_result,board,ui.ui_language=="ru")
	var headings := ["ROLE","K","D","A","ADR","HS%","RTG","ЗАКУПКА / БАНК"]
	var face := BoardText.overlay_font()
	# Leave room for the enlarged small-window font even after a live resize.
	var measure_size := BoardText.SMALL_CONTROL_TEXT
	# Reserve the same space on both teams, including during live updates.
	var samples := ["ПОДДЕРЖКА", "99", "99", "99", "999.9", "100%", "9.99", "M4A1-S · $16000 · S"]
	var widths: Array[float] = []
	for j in range(headings.size()):
		var title_width := face.get_string_size(ui._t(headings[j]), HORIZONTAL_ALIGNMENT_LEFT, -1, measure_size).x
		var value_width := face.get_string_size(samples[j], HORIZONTAL_ALIGNMENT_LEFT, -1, measure_size).x
		widths.append(ceilf(maxf(title_width, value_width)) + 8.0)
	var compact := InterfaceUI.workspace_size(ui).y<=800.0
	# The standard 31px rank badge forced compact 5v5 rows below the 720p fold.
	# Keep the marker legible while allowing all ten players to remain visible.
	var badge_size := LevelBadge.COMPACT_MATCH_SIZE if compact else LevelBadge.MIN_DISPLAY_SIZE
	# Both teams share a rating slot measured from the recorded lobby, not
	# the nickname. Even a long party-prefixed name can only trim itself.
	var elo_width := face.get_string_size("0000", HORIZONTAL_ALIGNMENT_LEFT, -1, measure_size).x
	for team_key in ["ours", "theirs"]:
		var roster: Array = lobby.get(team_key, [])
		for snapshot in roster:
			if snapshot is Dictionary:
				elo_width = maxf(elo_width, face.get_string_size(str(int(snapshot.get("elo", 0))), HORIZONTAL_ALIGNMENT_LEFT, -1, measure_size).x)
	elo_width = ceilf(elo_width) + 6.0
	# Keep the former nickname allocation even in a one-column viewport.
	# The extra rating space must not leave only an avatar and party prefix.
	var name_width := roundi(140.0 - badge_size - 3.0)
	var identity_width := 140.0 + 3.0 + elo_width
	var boards := HFlowContainer.new()
	boards.name = "FaceitLiveBoard"
	boards.add_theme_constant_override("h_separation",6)
	boards.add_theme_constant_override("v_separation",4 if compact else 6)
	parent.add_child(boards)
	for side in range(2):
		var box := make_panel(ui, boards)
		box.add_theme_constant_override("separation",4 if compact else 7)
		var margin := box.get_parent() as MarginContainer
		var frame := margin.get_parent() as PanelContainer
		var frame_skin := room_table_skin(Color("#161616"),Color("#353535"))
		frame_skin.set_border_width_all(1)
		frame.add_theme_stylebox_override("panel",frame_skin)
		for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,8)
		for edge in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge,4 if compact else 7)
		var heading := HBoxContainer.new()
		box.add_child(heading)
		heading.add_child(VisualAssets.view(VisualAssets.logo(match_team_name(ui, side)), Vector2(26,26)))
		var name: Label = ui._label(match_team_name(ui, side), ROOM_TABLE_SIZE, Color("#f0f0f0"), false)
		name.add_theme_font_override("font", face)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		heading.add_child(name)
		var side_label: Label = ui._label("ВАША КОМАНДА" if side == 0 else "СОПЕРНИКИ", ROOM_TABLE_SIZE, Broadcast.team_tint(side,ui._room_our_ct()), false)
		side_label.add_theme_font_override("font", face)
		side_label.name="RoomBoardSide%d"%side
		heading.add_child(side_label)
		if not ui.match_busy:
			var own_score:=int(ui.room_result.get("our_score",-1))
			var enemy_score:=int(ui.room_result.get("enemy_score",-1))
			Matchroom.ResultBadge.make(heading,own_score if side==0 else enemy_score,enemy_score if side==0 else own_score,ui.ui_language=="ru")
		var columns := HBoxContainer.new()
		columns.add_theme_constant_override("separation", ROOM_COLUMN_GAP)
		box.add_child(columns)
		var player_heading := match_metric(ui, "PLAYER / ELO", identity_width, Color("#a8a8a8"))
		player_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		player_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(player_heading)
		for j in range(headings.size()):
			var stat: int = j + 1 # Player identity occupies the first column.
			var column := match_metric(ui, headings[j], widths[j], FACEIT_ORANGE if stat == RoomColumn.KILLS else Color("#a8a8a8"))
			if stat in [RoomColumn.KILLS, RoomColumn.HS_PERCENT]:
				column.tooltip_text = "По убыванию убийств, затем ADR" if stat == RoomColumn.KILLS else "Доля убийств в голову"
				column.accessibility_name = column.tooltip_text
				column.mouse_filter = Control.MOUSE_FILTER_PASS
			columns.add_child(column)
		for i in range(side*5, mini(side*5+5, board.size())):
			var p: Dictionary = board[i]
			var own := str(p["id"]) == "you"
			var row_panel := PanelContainer.new()
			var row_skin := room_table_skin(Color("#302117") if own else (Color("#202020") if i%2==0 else Color("#1a1a1a")),Color("#353535"),4 if compact else 7)
			row_skin.border_width_bottom=1
			if own:
				row_skin.border_width_left=3
				row_skin.border_color=FACEIT_ORANGE
			row_panel.add_theme_stylebox_override("panel",row_skin)
			row_panel.set_meta("faceit_flat_score_row",true)
			box.add_child(row_panel)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", ROOM_COLUMN_GAP)
			row_panel.add_child(row)
			var team: Array = lobby.get("ours" if side == 0 else "theirs", [])
			var snapshot: Dictionary = team[i%5] if team.size() == 5 else {}
			var identity := str(p["id"])
			var party: Dictionary=parties.get(identity,{})
			var elo := int(snapshot.get("elo", 0))
			var player: Button = ui._profile_button(identity, Matchroom.MatchParties.prefix(party)+str(p["name"]), 24, name_width)
			ClubBadge.attach_recorded(ui,player,p,lobby)
			player.custom_minimum_size.y = 24 if compact else 30
			player.add_theme_font_size_override("font_size", ROOM_TABLE_SIZE)
			player.add_theme_font_override("font", face)
			player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			player.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
			player.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
			var link_hover := room_table_skin(Color("#303030"),FACEIT_ORANGE,0)
			player.add_theme_stylebox_override("hover",link_hover)
			player.add_theme_stylebox_override("pressed",link_hover)
			player.add_theme_color_override("font_hover_color",FACEIT_ORANGE)
			player.add_theme_color_override("font_disabled_color", FACEIT_ORANGE if own else TEXT)
			player.add_theme_color_override("font_color", NPCParties.tint(lobby,identity,FACEIT_ORANGE if own else TEXT))
			player.add_theme_color_override("font_disabled_color", NPCParties.tint(lobby,identity,FACEIT_ORANGE if own else TEXT))
			player.tooltip_text = "%s · %d ELO" % [p["name"], elo]
			Matchroom.MatchParties.decorate(player,party,ui.ui_language=="ru")
			var prospect := Attributes.prospect_kind(snapshot) if load("res://scripts/link_faceit_connections.gd").person_fields_visible(ui.career,snapshot) else ""
			var identity_parent: Control = row
			if not prospect.is_empty():
				var identity_stack := VBoxContainer.new()
				identity_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				identity_stack.custom_minimum_size.x = identity_width
				identity_stack.add_theme_constant_override("separation",0)
				row.add_child(identity_stack)
				identity_parent = identity_stack
			var name_row := HBoxContainer.new()
			name_row.name = "FaceitLevelName"
			name_row.custom_minimum_size.x = identity_width
			name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_row.add_theme_constant_override("separation", 3)
			identity_parent.add_child(name_row)
			if elo >= 100:
				name_row.add_child(LevelBadge.make(elo, ui.ui_language=="ru", badge_size, int(snapshot.get("rank", 0)), badge_size))
			name_row.add_child(player)
			var rating := match_metric(ui, str(elo), elo_width, Color("#eeeeee"))
			rating.name = "FaceitScoreboardElo"
			rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			rating.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			rating.accessibility_name = "%d ELO" % elo
			name_row.add_child(rating)
			if not prospect.is_empty():
				ui._add_prospect_badge(identity_parent,prospect)
			var cells: Array[Control] = [player]
			for j in range(widths.size()):
				var muted := (j + 1) in [RoomColumn.ROLE, RoomColumn.GEAR]
				var cell := match_metric(ui, "—", widths[j], Color("#a8a8a8") if muted else Color("#eeeeee"))
				row.add_child(cell)
				cells.append(cell)
			ui.room_cells.append(cells)
			ui.room_rows.append(row_panel)


static func build_round_timeline(ui: Control, parent: Control) -> void:
	var history := RoundTimeline.new()
	ui.room_timeline = history
	var box := make_panel(ui, parent)
	box.add_theme_constant_override("separation",0)
	var margin := box.get_parent() as MarginContainer
	for edge in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge,2)
	history.mount(ui,box,MatchFormat.version_of(ui.room_result))
	# _update_room_score populates the new timeline once all controls exist.
	ui.room_journal = history.attach_journal(make_panel(ui, parent))


static func refresh_round_timeline(ui: Control) -> void:
	if not is_instance_valid(ui.room_timeline) or not is_instance_valid(ui.room_journal):
		return
	var history := ui.room_timeline as RoundTimeline
	history.refresh(ui.room_result,ui.room_round,ui._playing_room(),ui.room_stage)
	ui.room_timeline_round = ui.room_round
	ui.room_journal_round = ui.room_round


# Presentation only: canonical scoreboard/purchases/event indices stay unchanged.
static func sort_live_board(ui: Control, board: Array) -> void:
	if ui.room_round <= 0 or ui.room_rows.size() != board.size():
		return
	var slots := {}
	for i in range(board.size()):
		slots[str(board[i]["id"])] = i
	for side in range(2):
		var ordered := StatsUI.sorted_team(board, side, "KILLS", false, ui.room_round)
		for rank in range(ordered.size()):
			var slot := int(slots[str(ordered[rank]["id"])])
			var row: Control = ui.room_rows[slot]
			if is_instance_valid(row):
				# Header and column labels occupy the first two children.
				var position := rank + 2
				if row.get_index() != position:
					row.get_parent().move_child(row, position)


static func refresh_room_side_colors(ui: Control, our_ct: bool) -> void:
	if not is_instance_valid(ui.page_container): return
	if ui.room_score_label.has_meta("room_side_revision") and bool(ui.room_score_label.get_meta("room_side_revision"))==our_ct: return
	ui.room_score_label.set_meta("room_side_revision",our_ct)
	var board: Array=ui.room_result.get("scoreboard",[])
	for i in range(mini(board.size(),ui.room_rows.size())):
		if is_instance_valid(ui.room_rows[i]) and not ui.room_rows[i].has_meta("faceit_flat_score_row"):
			Broadcast.refresh_panel(ui.room_rows[i],0 if i<5 else 1,our_ct)
	for side in range(2):
		var heading:=ui.page_container.find_child("RoomBoardSide%d"%side,true,false) as Label
		if is_instance_valid(heading):
			heading.text=("ВАША КОМАНДА" if side==0 else "СОПЕРНИКИ") if ui.ui_language=="ru" else ("YOUR TEAM" if side==0 else "OPPONENTS")
			heading.text+=" · "+Broadcast.side_caption(side,our_ct)
			heading.add_theme_color_override("font_color",Broadcast.team_tint(side,our_ct))
	var overview:=ui.page_container.find_child("FaceitRoomOverview",true,false) as Control
	if is_instance_valid(overview):
		for panel in overview.find_children("MatchroomCompactPlayer*","PanelContainer",true,false):
			if panel.has_meta("broadcast_team"):
				Broadcast.refresh_panel(panel,int(panel.get_meta("broadcast_team")),our_ct)


static func refresh_live_details(ui: Control) -> void:
	var board: Array = ui.room_result.get("scoreboard", [])
	var parties := Matchroom.MatchParties.index(ui.room_result,board,ui.ui_language=="ru")
	# Bind overview totals by player id, independent of scoreboard sorting.
	if not ui.room_score_label.has_meta("overview_totals"):
		var totals: Dictionary={}
		for tally in ui.page_container.find_children("MatchroomKDA","Label",true,false):
			totals[tally.get_meta("account")]=tally
		ui.room_score_label.set_meta("overview_totals",totals)
	var overview_totals: Dictionary=ui.room_score_label.get_meta("overview_totals")
	var rounds: Array = ui.room_result.get("rounds", [])
	var purchases: Array = []
	if ui.room_round > 0 and ui.room_round <= rounds.size():
		purchases = rounds[ui.room_round - 1].get("purchases", [])
	for i in range(mini(board.size(), ui.room_cells.size())):
		var p: Dictionary = board[i]
		var gear := "—"
		if i < purchases.size():
			var buy: Dictionary = purchases[i]
			gear = "%s · $%d%s" % [buy.get("weapon","—"), int(buy.get("cash_end",0)), " · S" if bool(buy.get("saved", false)) else ""]
		var nickname := Matchroom.MatchParties.prefix(parties.get(str(p["id"]),{})) + str(p.get("name","Player"))
		if not ui.match_busy and int(ui.room_result.get("mvp_index",-1)) == i:
			nickname += " ★"
		# Use the recorded counters; no kills or an absent counter means no percentage.
		var kills := int(p.get("kills",0))
		var tally:=overview_totals.get(str(p["id"])) as Label
		if is_instance_valid(tally):
			tally.text="%d / %d / %d"%[kills,int(p.get("deaths",0)),int(p.get("assists",0))]
		var raw_hs: Variant = p.get("headshots")
		var hs_percent := "—"
		if kills > 0 and (raw_hs is int or raw_hs is float) and raw_hs >= 0 and raw_hs <= kills and raw_hs == int(raw_hs):
			hs_percent = "%.0f%%" % (100.0 * float(raw_hs) / float(kills))
		var values := [nickname, ui._t(str(p.get("role","—"))), str(kills), str(p.get("deaths",0)), str(p.get("assists",0)),
			"%.0f" % (float(p.get("damage",0)) / maxf(1.0, float(ui.room_round))), hs_percent, "%.2f" % float(p.get("rating",0)), gear]
		for j in range(values.size()):
			var cell: Control = ui.room_cells[i][j]
			if is_instance_valid(cell):
				cell.set("text", values[j])
				if j == RoomColumn.ROLE and int(ui.room_result.get("position_model",0))==CTPositions.VERSION:
					var map_name := str(ui.room_result.get("map",""))
					var pos := str(p.get("ct_position",""))
					cell.tooltip_text = "CT "+ui._t(pos)+" · "+CTPositions.hint(map_name,pos,ui.ui_language=="ru")+"\nT · "+CTPositions.role_hint(str(p.get("role","")),ui.ui_language=="ru")
					cell.mouse_filter = Control.MOUSE_FILTER_PASS
				if j == RoomColumn.KILLS or j == RoomColumn.HS_PERCENT:
					if j == RoomColumn.KILLS:
						cell.tooltip_text = "Убийства: %d" % kills
					elif hs_percent != "—":
						cell.tooltip_text = "В голову: %d из %d · %s" % [int(raw_hs), kills, hs_percent]
					else:
						cell.tooltip_text = "Пока нет убийств" if kills == 0 else "Нет данных о попаданиях в голову"
					cell.accessibility_name = cell.tooltip_text
					cell.mouse_filter = Control.MOUSE_FILTER_PASS
				if j == RoomColumn.RATING and cell is Label:
					cell.add_theme_color_override("font_color", Color("#65d69a") if float(p.get("rating",0)) >= 1.15 else (Color("#ff767c") if ui.room_round > 0 and float(p.get("rating",0)) < 0.85 else Color("#eeeeee")))
				if j == RoomColumn.GEAR:
					cell.tooltip_text=gear
					cell.mouse_filter=Control.MOUSE_FILTER_PASS
	sort_live_board(ui, board)
