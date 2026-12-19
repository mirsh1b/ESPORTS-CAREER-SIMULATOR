extends RefCounted

const MatchBoard = preload("res://scripts/faceit/match_board.gd")
const CareerColors = preload("res://scripts/career_ui/colors.gd")
const Matchroom = preload("res://scripts/matchroom_layout.gd")
const MatchChatUI = preload("res://scripts/faceit_match_chat_ui.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const CTPositions = preload("res://scripts/ct_positions.gd")
const MatchAnalysis = preload("res://scripts/match_analysis.gd")
const MatchSimulator = preload("res://scripts/match_simulator.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const FaceitPortal = preload("res://scripts/faceit_portal.gd")
const StatsUI = preload("res://scripts/stats_ui.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const FaceitUI = preload("res://scripts/faceit_ui.gd")
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const ACCENT := InterfaceUI.ACCENT
const RED := CareerColors.RED
const ROOM_CLOCK_SPEEDS := [0.5, 1.0, 2.0, 4.0, 8.0]
const FACEIT_ORANGE := CareerColors.FACEIT_ORANGE


static func _room_option(ui: Control, parent: Control, heading: String, choices: Array, current: int, callback: Callable) -> OptionButton:
	var group: BoxContainer = HBoxContainer.new() if InterfaceUI.workspace_size(ui).x>=1560 else VBoxContainer.new()
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation",8)
	parent.add_child(group)
	group.add_child(ui._label(heading, 10, MUTED, true))
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size.y = 30
	for value in choices:
		option.add_item(ui._t(str(value)))
	option.select(maxi(0, current))
	option.item_selected.connect(callback)
	group.add_child(option)
	return option


static func build_match_controls(ui: Control, parent: Control) -> void:
	var box := MatchBoard.make_panel(ui, parent)
	(box.get_parent() as MarginContainer).add_theme_constant_override("margin_top",2)
	(box.get_parent() as MarginContainer).add_theme_constant_override("margin_bottom",2)
	box.add_theme_constant_override("separation",3)
	var controls := HFlowContainer.new()
	controls.name = "RoomRoundControls"
	controls.add_theme_constant_override("h_separation",6)
	controls.add_theme_constant_override("v_separation",3)
	box.add_child(controls)
	var speed_option := _room_option(ui, controls, "Скорость", ["0.5x", "1x", "2x", "4x", "8x"], ROOM_CLOCK_SPEEDS.find(ui.room_speed), func(i: int) -> void: ui._set_room_speed(float(ROOM_CLOCK_SPEEDS[i])))
	speed_option.name = "RoomTimeSpeed"
	speed_option.disabled = ui.room_quick_sim
	var tactic_options: Array = ["AUTO_META"]+MatchSimulator.TACTICS
	_room_option(ui, controls, "Тактика", ["AUTO / IGL"]+MatchSimulator.TACTICS, tactic_options.find(ui.room_tactic), func(i: int) -> void: ui.room_tactic = tactic_options[i])
	_room_option(ui, controls, "Закупка", MatchSimulator.BUY_MODES, MatchSimulator.BUY_MODES.find(ui.room_buy), func(i: int) -> void:
		ui.room_buy = MatchSimulator.BUY_MODES[i]
		ui._refresh_economy_preview())
	ui.room_pause_button = ui._button("RESUME" if ui.room_paused else "PAUSE", Callable(ui, "_toggle_room_pause"), false)
	ui.room_pause_button.name = "RoomPause"
	ui.room_pause_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	ui.room_pause_button.custom_minimum_size.x = 112
	ui.room_pause_button.disabled = ui.room_quick_sim
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	controls.add_child(actions)
	actions.add_child(ui.room_pause_button)
	var simulate: Button = ui._button("SIMULATE REMAINING", Callable(ui, "_simulate_remaining"), false)
	simulate.name = "RoomSimulateRemaining"
	simulate.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	simulate.custom_minimum_size.x = 340
	simulate.disabled = ui.room_quick_sim
	actions.add_child(simulate)
	ui.room_economy_label = ui._label("", 12, TEXT, false)
	ui.room_economy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(ui.room_economy_label)
	ui.room_economy_label.set_meta("broadcast",Broadcast.economy(box,ui.ui_language=="ru"))
	ui._refresh_economy_preview()


static func build_unsettled_match_room(ui: Control) -> void:
	var card: VBoxContainer = ui._card(ui.page_container,"МАТЧ ЗАВЕРШЁН","РЕЗУЛЬТАТ НЕ ЗАСЧИТАН",0)
	card.add_child(ui._label("%s  :  %s" % [str(ui.room_result.get("our_score","—")),str(ui.room_result.get("enemy_score","—"))],36,TEXT,true))
	var detail: Label = ui._label(ui.match_status + " ELO и статистика не начислены повторно или другому аккаунту.",14,MUTED,false)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(detail)
	var code: Label = ui._label("Код: " + str(ui.room_result.get("_settlement_error","UNKNOWN")).get_slice(":",0),13,RED,true)
	code.name = "FaceitSettlementError"
	card.add_child(code)
	var back: Button = ui._button("ВЕРНУТЬСЯ В МАТЧМЕЙКИНГ",Callable(ui,"_close_room"),false)
	card.add_child(back)


static func build_report(ui: Control, id: String, section: Control) -> void:
	if id=="STATS":
		var lobby: Dictionary = ui.room_result.get("lobby",{})
		StatsUI.build_scoreboard(ui,section,ui.room_result)
		if lobby.has("role_plan_ours"):
			var plan := MatchBoard.make_panel(ui, section,"ROLE REVIEW")
			plan.add_child(ui._label(ui._t("CT fit %.1f · T fit %.1f · team friction %.1f") % [float(ui.room_result.get("role_advantage_ct",0.0)),float(ui.room_result.get("role_advantage_t",0.0)),float(lobby["role_plan_ours"].get("friction",0.0))],12,MUTED,false))
	elif id=="ANALYSIS":
		MatchAnalysis.build(ui,section,ui.room_result)


static func build(ui: Control) -> void:
	if ui.room_result.has("_settlement_error"):
		build_unsettled_match_room(ui)
		return
	var lobby: Dictionary = ui.room_result.get("lobby",{})
	if lobby.is_empty():
		ui.room_open = false
		ui._build_faceit()
		return
	var top := Matchroom.header(ui,ui.fixed_page_bar,[lobby.get("ours",[]),lobby.get("theirs",[])],0,0,"МАТЧ НАЙДЕН")
	ui.room_score_label=top["score"]
	ui.room_phase_label=top["phase"]
	var options := [["OVERVIEW","Матч","Match room"],["BOARD","Счёт","Scoreboard"],["EVENTS","Раунды","Rounds"],["CHAT","Чат","Chat"]]
	if not ui.match_busy:
		options.append(["STATS","Статистика","Advanced stats"])
		options.append(["ANALYSIS","Разбор матча","Match review"])
		options.append(["SOCIAL","После матча","Post-match"])
	var tabs: HFlowContainer = ui._section_bar("MATCH",options,"OVERVIEW")
	if not ui.match_busy:
		var back: Button = ui._button("BACK TO MATCHMAKING",Callable(ui,"_close_room"),false)
		back.name = "RoomBack"
		MatchBoard.style_tab(back,false,true)
		tabs.add_child(back)
		if ui.npc_party_host.is_empty():
			# The old match report stays historical. Show the later departure
			# separately, in the same strip that previously showed the captain.
			var loss: Dictionary=ui.get_meta("npc_party_room_loss",{})
			if loss.get("queue",-1)==ui.queue_generation and loss.get("notice","")==ui.social_notice and not ui.social_notice.is_empty():
				var departure: Label = ui._label(ui.social_notice,13,FACEIT_ORANGE,true)
				departure.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				ui.fixed_page_bar.add_child(departure)
			var rematch: Button = ui._button("REMATCH",Callable(ui,"_request_rematch"),true)
			rematch.name = "RoomRematch"
			MatchBoard.style_tab(rematch,true,true)
			rematch.disabled = ui.activity_busy or not Calendar.reason(ui.career,"FACEIT").is_empty()
			tabs.add_child(rematch)
		else:
			tabs.add_child(ui._npc_party_ready_button())
			var captain_status: Label = ui._label(ui._npc_party_caption(),13,FACEIT_ORANGE,true)
			captain_status.name="NpcPartyCaptainStatus"
			captain_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			ui.fixed_page_bar.add_child(captain_status)
		if not ui.npc_party_host.is_empty() or not ui.party_ids.is_empty():
			var leave_party: Button = ui._button("Покинуть пати",Callable(ui,"_leave_own_party" if ui.npc_party_host.is_empty() else "_leave_npc_host_party"),false)
			leave_party.disabled=ui.activity_busy or ui.planner_running or ui.dm_waiting
			ui.fixed_page_bar.add_child(leave_party)
	if ui.match_busy:
		build_match_controls(ui, ui.fixed_page_bar)
	var board: VBoxContainer = ui._section_content("BOARD")
	ui.room_position_label = ui._label("",13,FACEIT_ORANGE,true)
	ui.room_position_label.name = "RoomPositionHint"
	ui.room_position_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.room_position_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(ui.room_position_label)
	MatchBoard.build(ui, board)
	ui._add_match_friend_notice(board)
	var events: VBoxContainer = ui._section_content("EVENTS")
	MatchBoard.build_round_timeline(ui, events)
	ui.room_note_label = ui._label("",11,MUTED,false)
	ui.room_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	events.add_child(ui.room_note_label)
	var overview: VBoxContainer = ui._section_content("OVERVIEW")
	if not ui.match_busy and not ui.room_result.get("npc_party_notes",[]).is_empty():
		var discussion := MatchBoard.make_panel(ui, overview,"РЕШЕНИЕ ПАТИ")
		var outcome: Label = ui._label(str(ui.room_result.get("npc_party_outcome","")),15,FACEIT_ORANGE,true)
		outcome.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		discussion.add_child(outcome)
		for line in ui.room_result["npc_party_notes"]:
			var message: Label = ui._label(str(line),13,TEXT,false)
			message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			discussion.add_child(message)
	var chat_in_middle: bool = ui.match_busy and ui.get_viewport_rect().size.x>=1560
	if not chat_in_middle: MatchChatUI.build(ui,overview,ui.room_result,ui.match_busy,false,true)
	var chat: VBoxContainer = ui._section_content("CHAT")
	MatchChatUI.build(ui,chat,ui.room_result,ui.match_busy)
	if not ui.match_busy: FaceitUI.duel_challenges(ui,overview,ui.room_result)
	var middle := FaceitPortal.room_overview(ui,lobby,ui.match_busy,overview)
	if chat_in_middle: MatchChatUI.build(ui,middle,ui.room_result,ui.match_busy,false,true)
	var chemistry_scores: Array=lobby.get("chemistry",{}).get("scores",[])
	if chemistry_scores.size()==100:
		var chemistry_summary: Label = ui._label(("Сыгранность: %.0f / %.0f · 50 — нейтрально")%[Chemistry.team_mean(chemistry_scores,0),Chemistry.team_mean(chemistry_scores,1)],13,MUTED,false)
		chemistry_summary.name="MatchTeamChemistry"
		chemistry_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		overview.add_child(chemistry_summary)
	if not ui.match_busy:
		# Presentation only. Settlement, coaching and archives are already final.
		# Keep restored reports eager so the page's normal layout pass covers them.
		for id in ["STATS","ANALYSIS"]:
			var section: VBoxContainer = ui._section_content(id)
			if ui.section_preferences.get("MATCH")==id:
				build_report(ui, id,section)
			else:
				section.set_meta("pending_match_report",true)
		var social: VBoxContainer = ui._section_content("SOCIAL")
		FaceitUI.post_match(ui,social,ui.room_result)
	ui._finish_sections("OVERVIEW")
	update_room_score(ui, true)


# Old saved results predate position bonuses; do not imply they used this model.
static func room_position_hint(ui: Control, round_side: String) -> String:
	if int(ui.room_result.get("position_model",0))!=CTPositions.VERSION: return ""
	var ru: bool = ui.ui_language=="ru"
	for p in ui.room_result.get("scoreboard",[]):
		if str(p.get("id",""))!="you": continue
		var map_name := str(ui.room_result.get("map",""))
		var pos := str(p.get("ct_position",""))
		var role := str(p.get("role",""))
		var ct_hint := CTPositions.short_hint(map_name,pos,ru)
		if round_side=="CT" and not ct_hint.is_empty():
			return ("Твоя позиция: " if ru else "Your position: ")+ui._t(pos)+" · "+CTPositions.hint(map_name,pos,ru)
		if round_side=="T":
			return ("Твоя роль: " if ru else "Your role: ")+ui._t(role)+" · "+CTPositions.role_hint(role,ru)
		if not ct_hint.is_empty():
			return "CT "+ui._t(pos)+" · "+ct_hint+" | T "+ui._t(role)+" · "+CTPositions.role_hint(role,ru)
	return ""


static func refresh_match_chat(ui: Control) -> void:
	if not is_instance_valid(ui.page_container): return
	for key in ["FaceitChatPreview","FaceitMatchChat"]:
		var view := ui.page_container.find_child(key,true,false) as Control
		if is_instance_valid(view): MatchChatUI.refresh(ui,view,ui.room_result,ui.match_busy,false,key=="FaceitChatPreview")


static func update_room_score(ui: Control, room_just_built: bool = false) -> void:
	if not is_instance_valid(ui.room_score_label) or not is_instance_valid(ui.room_phase_label):
		return
	var rounds: Array = ui.room_result.get("rounds", [])
	var our_ct: bool = ui._room_our_ct()
	MatchBoard.refresh_room_side_colors(ui, our_ct)
	if is_instance_valid(ui.room_position_label):
		var hint_side := Broadcast.side_caption(0,our_ct) if ui.match_busy else ""
		var upcoming: bool = ui.match_busy and ui.room_simulator!=null and (ui.room_stage.begins_with("HALFTIME") or ui.room_stage.begins_with("OVERTIME"))
		if upcoming:
			var next_ct := MatchFormat.ct_side(ui.room_simulator.starts_ct,ui.room_round,ui.room_simulator.overtime_rules_version)
			hint_side = "CT" if next_ct else "T"
		var hint := room_position_hint(ui, hint_side)
		if upcoming and not hint.is_empty(): hint = ("Следующий раунд · ")+hint
		ui.room_position_label.text = hint
		var compact_room := ui.get_viewport_rect().size.y <= 800.0
		# The round-side hint is already represented by the pinned phase label.
		# On short screens keep it as a tooltip instead of spending a whole row.
		ui.room_phase_label.tooltip_text = hint if compact_room else ""
		ui.room_position_label.visible = not hint.is_empty() and not compact_room
	var remaining_note := ""
	if ui.room_round > 0 and ui.room_round <= rounds.size():
		var entry: Dictionary = rounds[ui.room_round - 1]
		ui.room_score_label.text = "%d : %d" % [int(entry["our_score"]), int(entry["enemy_score"])]
		ui.room_phase_label.text = ui._t("ROUND %d / %s") % [ui.room_round+1 if ui.match_busy and ui.room_simulator!=null and not ui.room_simulator.finished else ui.room_round, Broadcast.side_caption(0,our_ct)]
		var remaining: Array = entry.get("alive_counts", [])
		if remaining.size() == 2:
			remaining_note = "После раунда %d в живых: %d против %d" % [ui.room_round, int(remaining[0]), int(remaining[1])]
	if is_instance_valid(ui.room_note_label):
		ui.room_note_label.text = remaining_note
		ui.room_note_label.visible = not remaining_note.is_empty()
	if ui.match_busy and (ui.room_stage != "LIVE" or ui.room_round == 0):
		ui.room_phase_label.text = InterfaceUI.event_text(ui.room_stage if ui.room_stage != "LIVE" else "ROUND 1 · LIVE",ui.ui_language)+" · "+Broadcast.side_caption(0,our_ct)
	if ui.match_busy and ui.room_paused:
		ui.room_phase_label.text = ui._t("PAUSED · ") + ui.room_phase_label.text.trim_prefix(ui._t("PAUSED · "))
	MatchBoard.refresh_live_details(ui)
	MatchBoard.refresh_round_timeline(ui)
	ui._refresh_economy_preview()
	# MatchChatUI.build populates both chat views itself.
	if not room_just_built:
		refresh_match_chat(ui)
	if not ui.match_busy:
		ui.room_phase_label.text = "%s  ·  %s ELO" % [ui._t("VICTORY" if bool(ui.room_result["won"]) else "DEFEAT"), ui._signed(int(ui.room_result["elo_delta"]))]
		ui.room_phase_label.add_theme_color_override("font_color", ACCENT if bool(ui.room_result["won"]) else RED)
	if ui.room_score_label.has_meta("left"):
		var scores: PackedStringArray = ui.room_score_label.text.split(":")
		var a := int(ui.room_result.get("our_score",0)) if not ui.match_busy else int(scores[0])
		var b := int(ui.room_result.get("enemy_score",0)) if not ui.match_busy else int(scores[1])
		Matchroom.set_score(ui.room_score_label,a,b,not ui.match_busy,our_ct)
