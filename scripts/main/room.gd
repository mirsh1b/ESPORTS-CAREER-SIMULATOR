extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _refresh_role_preview() -> void:
	scene.role_preview = State.Roles.assign(scene.pending_lobby["ours"], scene.requested_role, scene.insist_role, scene.requested_ct, str(scene.pending_lobby["map"]), scene.negotiation_context)

func _choose_match_role(role: String) -> void:
	if not scene.role_selecting or not role in State.Roles.ROLES:
		return
	scene.requested_role = role
	_refresh_role_preview()
	scene._show_page("FACEIT")

func _choose_ct(position: String) -> void:
	if not scene.role_selecting:
		return
	scene.requested_ct = position
	_refresh_role_preview()
	scene._show_page("FACEIT")

func _set_insist(value: bool) -> void:
	if not scene.role_selecting:
		return
	scene.insist_role = value
	_refresh_role_preview()
	scene._show_page("FACEIT")

func _confirm_roles() -> void:
	if not scene.role_selecting or not scene.match_busy or scene.pending_lobby.is_empty():
		return
	var queued_party: Array = scene.pending_lobby.get("party_ids",scene.party_ids)
	var party_error := State.FaceitRules.queue_party_reason(scene.career,queued_party)
	if not party_error.is_empty():
		scene._cancel_search()
		scene.match_status = scene._t(party_error)
		scene._show_page("FACEIT")
		return
	if not State.FaceitAccounts.matches_session(scene.career,scene.pending_lobby) or not State.FaceitWorld.matches_npc_sessions(scene.career,scene.pending_lobby):
		scene._cancel_search(false)
		scene.match_status = "Состав изменился. Начни новый поиск."
		scene._show_page("FACEIT")
		return
	var guest_ready: bool=scene._npc_party_ready() and scene.pending_lobby.get("party_ids",[])==scene.party_ids and scene.pending_lobby.get("ours",[]).size()==5 and scene.pending_lobby.get("theirs",[]).size()==5
	if not State.Calendar.begin(scene.career,"FACEIT",false,-1,guest_ready):
		return
	if guest_ready: scene.npc_party_host["ready_account"]=""
	scene.role_selecting = false
	State.FaceitWorld.claim_shared(scene.career,scene.pending_lobby)
	State.SharedQueue.reserve_human(scene.career,scene.pending_lobby,true)
	scene.calendar_start_stamp = State.Calendar.stamp(scene.career)
	scene.room_quick_sim = false
	scene.incident_waiting = false
	scene.incident_event = {}
	scene.incident_answer = ""
	scene.match_friend_notice = ""
	await scene._advance_clock(10, true)
	State.Roles.prepare(scene.pending_lobby,scene.requested_role,scene.insist_role,scene.requested_ct,str(scene.pending_lobby["map"]),scene.negotiation_context)
	scene.room_stage = "WARMUP"
	scene.room_paused = false
	scene.room_speed = 1.0
	scene.room_tactic = "AUTO_META"
	scene.room_buy = "AUTO"
	scene.scoreboard_sort = "KILLS"
	scene.scoreboard_ascending = false
	scene.pending_lobby["party_ids"] = queued_party.duplicate()
	scene.pending_lobby["friend_cohesion"] = State.SocialDialogue.cohesion(State.FaceitRules.social(scene.career), queued_party)
	scene.room_simulator = State.MatchSimulator.new()
	scene.pending_lobby["match_start"]=State.Form.dm_clock(scene.career)
	scene.pending_lobby["warmup_policy"]=State.MatchSimulator.RoundV4.WARMUP_POLICY
	scene.room_result = scene.room_simulator.start_match(scene.career, str(scene.pending_lobby["map"]), -1, scene.pending_lobby)
	scene.room_simulator.interactive_incidents = true
	scene._show_page("FACEIT")
	for remaining in range(int(State.WARMUP_SECONDS), 0, -1):
		scene.room_stage = "WARMUP · %ds" % remaining
		scene._update_room_score()
		await _wait_room(1.0)
	var format_version := State.MatchFormat.version_of(scene.room_result)
	var half_rounds := State.MatchFormat.half(format_version)
	var regulation := State.MatchFormat.regulation(format_version)
	while not scene.room_simulator.finished:
		if scene.room_round == half_rounds or State.MatchFormat.overtime_reset(scene.room_round,format_version):
			scene.room_stage = "HALFTIME · SIDE SWITCH" if scene.room_round == half_rounds else ("OVERTIME · MR3" if scene.room_round == regulation else "OVERTIME · SIDE SWITCH")
			scene._update_room_score()
			await _wait_room(State.BREAK_SECONDS)
			# MR15 uses the same three-minute round slot as background LIVE.
			# The presentation break does not add a second clock charge.
			if format_version < State.MatchFormat.CURRENT:
				await scene._advance_clock(5, true)
		scene.room_stage = "LIVE"
		scene._update_room_score()
		await _wait_room(State.ROUND_SECONDS)
		var incidents_before: int = scene.room_result.get("incidents",[]).size()
		scene.room_simulator.play_round(scene.room_tactic, scene.room_buy)
		if not scene.room_simulator.incident_pending.is_empty():
			await _resolve_live_incident()
		# Both automatic NPC replies and manual replies affect the relationship once.
		var resolved: Array = scene.room_result.get("incidents",[])
		for idx in range(incidents_before,resolved.size()):
			var settled: Dictionary = resolved[idx]
			var challenge := _apply_incident_social(settled,str(settled["action"]))
			if not challenge.is_empty(): settled["duel_challenge"]=challenge
		# The deciding score is known before the last cooperative calendar step.
		# Do not leave the previous round on screen or announce uncredited Elo.
		if scene.room_simulator.finished:
			scene.room_round = scene.room_result["rounds"].size()
			scene._update_room_score()
			_room_finish_progress("Подводим итоги матча…")
			# Even when no background room needs a frame, paint the score first.
			await scene.get_tree().process_frame
			if scene.closing_career: return
		await scene._advance_clock(State.MatchFormat.ROUND_MINUTES if format_version >= State.MatchFormat.CURRENT else 2, true)
		if not scene.room_simulator.finished:
			scene.room_round = scene.room_result["rounds"].size()
			scene._update_room_score()
	_finish_match(scene.room_result)
	scene.room_simulator = null

# A dialog must survive page re-renders: it is attached to the root, not the
# match page, and the round coroutine stops until an explicit answer.
func _resolve_live_incident() -> void:
	if scene.room_simulator==null or scene.room_simulator.incident_pending.is_empty(): return
	scene.incident_event = scene.room_simulator.incident_pending.duplicate(true)
	scene.incident_waiting = true
	scene.incident_answer = ""
	State.Views.IncidentDialog.open(scene)
	while scene.incident_waiting and scene.is_inside_tree():
		# The exit modal owns input above the match. A close request may
		# also arrive while the player is already choosing a response.
		if scene.close_requested and not scene.closing_career and is_instance_valid(scene.exit_dialog) and scene.exit_dialog.visible:
			scene.exit_dialog.hide()
		await scene.get_tree().process_frame
	if scene.room_simulator!=null and not scene.incident_answer.is_empty():
		scene.room_simulator.resolve_incident(scene.incident_event,scene.incident_answer)
	scene.incident_event = {}
	if scene.close_requested and not scene.closing_career and scene.is_inside_tree():
		scene._show_exit_dialog()

func _apply_incident_social(event: Dictionary,action: String) -> Dictionary:
	var target := str(event.get("target",""))
	var speaker := str(event.get("speaker",""))
	var other := speaker if target=="you" else target
	if other=="you" or not [target,speaker].has("you"): return {}
	var social := State.FaceitRules.social(scene.career)
	var effect := State.MatchIncidents.effect(action)
	State.SocialDialogue.adjust(social,other,int(effect["trust"]),0,int(effect["tension"]))
	var challenge: Dictionary={}
	# Only the player can issue a challenge on their own behalf.
	if action=="DUEL" and target=="you":
		var day := int(scene.career.get("day",1))
		var chance := clampf(0.25+State.MatchIncidents.toxicity(other)*0.45,0.25,0.70)
		var roll := float(posmod(("%s/%d/%d"%[other,day,int(event["round"])]).hash(),10000))/10000.0
		challenge=State.FaceitRules.conflict_duel(scene.career,other,int(event["round"]),roll<chance)
		challenge["name"]=str(event.get("speaker_name",other))
	var journal: Array = scene.career.get("match_conflict_history",[])
	journal.append({"day":int(scene.career.get("day",1)),"npc":other,"action":action,"round":int(event["round"])})
	while journal.size()>80: journal.pop_front()
	scene.career["match_conflict_history"] = journal
	return challenge

func _choose_incident(action: String) -> void:
	if not scene.incident_waiting or not action in State.MatchIncidents.ACTIONS: return
	if action=="GRIEF" and bool(scene.incident_event.get("grief_forbidden",false)): return
	scene.incident_answer = action
	scene.incident_waiting = false
	if is_instance_valid(scene.incident_window):
		scene.incident_window.queue_free()
		scene.incident_window = null

func _wait_room(seconds: float) -> void:
	var remaining := seconds * scene.match_pacing_scale
	while remaining > 0.0:
		await scene.get_tree().process_frame
		# A pending close skips presentation only. Still pump a frame for
		# cancellation, run every round and await each player decision.
		# Don't latch quick simulation if the player chooses to stay.
		if scene.room_quick_sim or (scene.close_requested and not scene.closing_career):
			return
		if not scene.room_paused:
			remaining -= get_process_delta_time() * scene.room_speed

func _toggle_room_pause() -> void:
	if not scene._playing_room() or scene.room_quick_sim:
		return
	scene.room_paused = not scene.room_paused
	if is_instance_valid(scene.room_pause_button):
		scene.room_pause_button.text = scene._t("RESUME" if scene.room_paused else "PAUSE")
	if is_instance_valid(scene.room_phase_label):
		var prefix: String = scene._t("PAUSED · ")
		var caption := scene.room_phase_label.text.trim_prefix(prefix)
		scene.room_phase_label.text = prefix+caption if scene.room_paused else caption
	# Pausing does not change score, economy, journal or match chat.
	scene.clock_playback.clock_control_feedback()

# Live views follow the upcoming round; final and archived views use the last played side.
func _room_our_ct() -> bool:
	var rounds: Array=scene.room_result.get("rounds",[])
	if scene.match_busy and scene.room_simulator!=null and not scene.room_simulator.finished:
		return State.MatchFormat.ct_side(scene.room_simulator.starts_ct,scene.room_round,scene.room_simulator.overtime_rules_version)
	if not rounds.is_empty():
		var recorded:=str(rounds.back().get("side",""))
		if recorded=="CT": return true
		if recorded=="T": return false
	return false

func _refresh_economy_preview() -> void:
	if not is_instance_valid(scene.room_economy_label) or scene.room_simulator == null:
		return
	var ours := scene.room_simulator.economy_preview(0, scene.room_buy)
	var theirs := scene.room_simulator.economy_preview(1)
	var view: Dictionary=scene.room_economy_label.get_meta("broadcast",{})
	if not view.is_empty():
		State.Broadcast.update_economy(view,ours,theirs,[scene._t(str(ours.get("plan",""))),scene._t(str(theirs.get("plan","")))],_room_our_ct())
		scene.room_economy_label.visible=not view["root"].visible
	if ours.is_empty() or theirs.is_empty():
		scene.room_economy_label.text = scene._t("MATCH COMPLETE")
		return
	scene.room_economy_label.text = scene._t("NEXT ROUND · TEAM BANK $%d · %d/5 rifle-ready · %s\nOPPONENT · $%d · %d/5 rifle-ready · %s%s") % [int(ours["cash"]), int(ours["ready"]), scene._t(str(ours["plan"])), int(theirs["cash"]), int(theirs["ready"]), scene._t(str(theirs["plan"])), scene._t(" · ECONOMY RESET") if bool(ours["reset"]) else ""]

func _match_team_name(side: int) -> String:
	return State.Views.MatchBoard.match_team_name(scene, side)

func _request_rematch() -> void:
	if not scene.npc_party_host.is_empty(): return
	# Play again is a normal new search, never an instant private ranked room.
	if scene.match_busy or scene.activity_busy or not State.Calendar.reason(scene.career,"FACEIT").is_empty(): return
	scene.room_open=false
	await scene._run_match()

func _room_finish_progress(stage: String) -> void:
	if is_instance_valid(scene.room_phase_label):
		scene.room_phase_label.text = "ИТОГОВЫЙ СЧЁТ"
	if not is_instance_valid(scene.room_economy_label) or not scene.room_economy_label.is_inside_tree(): return
	var controls := scene.room_economy_label.get_parent().get_node_or_null("RoomRoundControls") as Control
	if is_instance_valid(controls): controls.hide()
	scene.room_economy_label.visible = true
	scene.room_economy_label.text = stage

func _finish_match(result: Dictionary) -> void:
	if scene.pending_lobby.is_empty() or not scene.match_busy or not scene.room_open or scene.closing_career:
		return
	# Claim completion and settle synchronously. In either outcome the lobby
	# is consumed before we yield, so a signal cannot credit this match twice.
	var started := Time.get_ticks_usec()
	scene.match_busy = false
	_settle_room_result(result)
	scene._note_ui_stall("faceit_settlement",started)

	# Paint the final page before any elapsed-time checkpoint. Match
	# completion itself does not pause the game tree or start a write.
	scene._autosave_after_frame = Engine.get_process_frames()
	scene._show_page("FACEIT")

func _settle_room_result(result: Dictionary) -> bool:
	if not State.CareerProgress.apply_faceit_result(scene.career, scene.pending_lobby, result):
		var rejection := State.CareerProgress.faceit_rejection_reason(scene.career,scene.pending_lobby,result)
		State.SharedQueue.release_human(scene.career)
		scene.pending_lobby = {}
		# Keep the final score on screen even when settlement was rejected.
		# Never present rejected Elo as awarded or enable post-match actions.
		scene.room_result = result.duplicate(false)
		scene.room_result["_settlement_error"] = rejection if not rejection.is_empty() else "UNKNOWN"
		scene.room_round = scene.room_result.get("rounds",[]).size() if scene.room_result.get("rounds",[]) is Array else 0
		scene.room_open = true
		scene._npc_party_end("Серия остановлена: результат матча не засчитан.")
		scene.match_status = "Матч завершён, но результат не засчитан."
		return false
	var won:=int(result["our_score"])>int(result["enemy_score"])
	State.PartySessions.record_match(scene.career,scene.pending_lobby.get("party_ids",[]),won)
	State.SharedQueue.release_human(scene.career)
	if scene.npc_party_host.is_empty():
		var departures:=PackedStringArray()
		for id in State.PartySessions.decide_own_rematch(scene.career,scene.party_ids,scene.party_idle,won):
			departures.append(str(State.FaceitWorld.profile(scene.career,str(id)).get("name",id)))
		if not departures.is_empty():
			scene.social_notice=State.FaceitPortal.words(scene,"Finished playing: ","Завершили игровую сессию: ")+"; ".join(departures)
	else:
		scene._npc_party_after_match(result)
	# Only a settled match renews patience for another session.
	State.PartySessions.sync_idle(scene.career,scene.party_ids,scene.party_idle,true)
	State.DM.review_program(scene.career,State.MatchAnalysis.analyze(result))
	scene._prune_guest_party()
	State.Calendar.record(scene.career, "FACEIT", scene.calendar_start_stamp, "%s  %d:%d" % [result["map"], result["our_score"], result["enemy_score"]])
	scene.room_result = result
	# Let readers see the deciding round or the end of the chat transcript.
	if scene.section_preferences.get("MATCH") not in ["CHAT","BOARD","EVENTS"]:
		scene.section_preferences["MATCH"]="OVERVIEW"
	scene.pending_lobby = {}
	scene.room_round = result["rounds"].size()
	scene.match_status = "Матч завершён: %d - %d  |  %s ELO" % [int(result["our_score"]), int(result["enemy_score"]), scene._signed(int(result["elo_delta"]))]
	return true

func _open_previous_room() -> void:
	if not State.FaceitAccounts.signed_in(scene.career):
		scene.faceit_tab = "ACCOUNTS"
		scene._show_page("FACEIT")
		return
	if scene.match_busy or scene.activity_busy:
		return
	scene.room_details_open = false
	scene.section_preferences["MATCH"]="OVERVIEW"
	if scene.has_meta("npc_party_room_loss"): scene.remove_meta("npc_party_room_loss")
	scene.room_result = scene.career.get("last_match", {})
	if scene.room_result.get("lobby", {}).is_empty():
		return
	scene.room_round = scene.room_result.get("rounds", []).size()
	scene.room_open = true
	scene._show_page("FACEIT")

func _close_room() -> void:
	if scene.match_busy:
		return
	scene.room_open = false
	scene._show_page("FACEIT")

func _toggle_match_details() -> void:
	if scene.match_busy:
		return
	scene._select_page_section("BOARD" if scene.room_details_open else "STATS")
