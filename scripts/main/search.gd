extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _run_match(npc_started: bool=false) -> void:
	if not scene.npc_party_host.is_empty() and not npc_started: return
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	scene.section_preferences["FACEIT_HOME"]="QUEUE"
	if scene.faceit_login_required or not State.FaceitAccounts.signed_in(scene.career):
		scene.faceit_tab = "ACCOUNTS"
		scene._show_page("FACEIT")
		return
	if not npc_started and scene.aim_cups.booking_prompt(State.Calendar.MATCH_RESERVE,Callable(scene,"_run_match")): return
	var guest_ready: bool = npc_started and scene._npc_party_ready()
	if npc_started and not guest_ready: return
	if not scene.startup_complete or scene.match_busy or scene.room_open or scene.activity_busy or scene.planner_running or scene.close_requested or scene.closing_career or not State.Calendar.reason(scene.career,"FACEIT",false,-1,false,guest_ready).is_empty():
		return
	var queue_now := State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]))
	var cooldown_left := State.SharedQueue.cooldown_remaining(scene.career,"you",queue_now)
	if cooldown_left>0:
		scene.match_status = ""
		scene._show_page("FACEIT")
		return
	var before_party:=scene.party_ids.duplicate()
	scene._prune_guest_party()
	if before_party!=scene.party_ids or (npc_started and scene.npc_party_host.is_empty()):
		scene.match_status=State.FaceitPortal.words(scene,"Party changed. Review the current roster.","Состав пати изменился. Проверь группу.")
		scene._show_page("FACEIT")
		return
	var party_error := State.FaceitRules.queue_party_reason(scene.career,scene.party_ids)
	if not party_error.is_empty():
		scene.match_status = scene._t(party_error) + " · " + scene._t("Remove incompatible party members.")
		scene._show_page("FACEIT")
		return
	for id in scene.party_ids:
		if State.Moderation.banned(scene.career, str(id)):
			scene.match_status = "A party member is suspended from FACEIT."
			scene._show_page("FACEIT")
			return
		if State.FaceitWorld.live_ids(scene.career).has(State.FaceitAccounts.owner_id(str(id))):
			scene.match_status = scene._t("A party member is in a live match. Advance time or watch them finish.")
			scene._show_page("FACEIT")
			return
		var party_cooldown := State.SharedQueue.cooldown_remaining(scene.career,str(id),queue_now)
		if party_cooldown>0:
			scene.match_status = "%s · FACEIT cooldown: %d min" % [str(State.FaceitWorld.profile(scene.career,str(id)).get("name",id)),party_cooldown]
			scene._show_page("FACEIT")
			return
		if not State.FaceitRules.available(scene.career,str(id),int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"])):
			scene.match_status = "%s · %s" % [str(State.FaceitWorld.profile(scene.career,str(id)).get("name",id)),scene._t(State.FaceitRules.presence(scene.career,str(id)))]
			scene._show_page("FACEIT")
			return
	scene.clock_running = false
	scene.match_busy = true
	scene.queue_generation += 1
	var token := scene.queue_generation
	var queued_map := scene.selected_map
	var queued_party := scene.party_ids.duplicate()
	scene.pending_lobby = {}
	var started_at := State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]))
	State.CaptainLFG.stop(scene)
	State.SharedQueue.begin_human(scene.career,queued_party,started_at)
	scene.queue_cancel_pending=false
	scene.queue_cancel_refresh=true
	scene.queue_search_info.clear()
	scene.clock_accumulator=0.0
	var ranges := State.FaceitRules.search_ranges(scene.career,queued_party)
	if ranges.is_empty():
		_cancel_search(false)
		if npc_started: scene._npc_party_end("Капитан завершил поиск: нет подходящего диапазона.")
		scene.match_status = "Поиск недоступен. Попробуй позже."
		scene._show_page("FACEIT")
		return
	var waited_minutes := 0
	var failure_reason := ""
	var last_step_us := 0
	# The same elapsed-time bands apply to human and autonomous anchors.
	var radius := int(ranges[0])
	State.SharedQueue.set_human_radius(scene.career,radius)
	scene.queue_search_info={"stamp":started_at,"waited":0,"radius":radius,"queued":State.SharedQueue.count(scene.career),"compatible":-1}
	scene._show_page("FACEIT")
	while true:
		if token!=scene.queue_generation or not scene.match_busy: return
		# Search owns the clock while normal manual time is locked. Use the
		# ordinary three-minute quantum and selected career-time rate. Count
		# simulation work toward pacing rather than sleeping on top of it.
		var step := mini(State.SEARCH_STEP_MINUTES,State.SEARCH_LIMIT_MINUTES-waited_minutes)
		if step<=0: break
		var rate:=scene.clock_playback.normalize_ordinary_clock()
		var interval: float = 0.0 if rate==State.ClockRates.CLOCK_MAX_SPEED else State.ClockRates.step_interval(step,rate)*maxf(0.05,scene.match_pacing_scale)
		var delay := maxf(0.0,interval-float(last_step_us)/1000000.0)
		if delay>0.0:
			await scene.get_tree().create_timer(delay).timeout
		else:
			await scene.get_tree().process_frame
		if token!=scene.queue_generation or not scene.match_busy: return
		var step_started := Time.get_ticks_usec()
		var before := State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]))
		scene.queue_clock_advancing=true
		await scene._advance_clock(step,true,queued_party,true)
		scene.queue_clock_advancing=false
		# A cooperative simulation can yield to Cancel or OS-close. Never
		# unlock the career or save it halfway through a calendar segment.
		if scene.queue_cancel_pending:
			var refresh_cancel := scene.queue_cancel_refresh and not scene.close_requested
			_cancel_search(refresh_cancel)
			return
		if token!=scene.queue_generation or not scene.match_busy: return
		var after := State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]))
		if after<=before: break
		waited_minutes=after-started_at
		if waited_minutes>=State.SEARCH_LIMIT_MINUTES and State.SharedQueue.state(scene.career)["human"].get("phase","")!="OFFER": break
		radius=State.SharedQueue.Policy.stage_radius(ranges,waited_minutes)
		State.SharedQueue.set_human_radius(scene.career,radius)
		failure_reason=State.Calendar.reason(scene.career,"FACEIT",false,-1,false,guest_ready and queued_party==scene.party_ids and scene._npc_party_ready())
		if not failure_reason.is_empty(): break
		# Friends cannot be silently retained past the start of work, practice,
		# an injury or another real commitment.
		for id in queued_party:
			if not State.FaceitRules.available(scene.career,str(id),int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"])) or State.Moderation.banned(scene.career,str(id)):
				failure_reason="%s · %s" % [str(State.FaceitWorld.profile(scene.career,str(id)).get("name",id)),scene._t(State.FaceitRules.presence(scene.career,str(id)))]
				break
		if not failure_reason.is_empty(): break
		scene.queue_search_info={"stamp":after,"waited":waited_minutes,"radius":radius,"compatible":-1}
		scene.pending_lobby=State.FaceitWorld.search_shared(scene.career,queued_party,queued_map,-1,radius,scene.aim_busy_ids,scene.queue_search_info)
		# Keep the count captured before invitation decisions. If an NPC
		# declines, the older compatible pool must not be shown as current.
		if scene.pending_lobby.get("ours",[]).size()==5 and scene.pending_lobby.get("theirs",[]).size()==5:
			if scene.active_page=="FACEIT": scene._show_page("FACEIT")
			_offer_match(token)
			return
		scene.pending_lobby={}
		var registry := State.SharedQueue.state(scene.career)
		var declined := int(registry.get("last_player_declines",0))
		registry["last_player_declines"]=0
		if declined>0:
			scene.queue_search_info["declined"]=declined
			scene.queue_search_info["compatible"]=-1
		# LIVE can sample inside the three-minute segment. An earlier count
		# is labelled as such, never silently promoted to a new reservation.
		elif int(scene.queue_search_info["compatible"])<0:
			var measured: Dictionary=registry["human"].get("diagnostics",{})
			var sample := int(measured.get("stamp",-1))
			if sample>=before and sample<after and int(measured.get("radius",-1))==radius and int(measured.get("queued",-1))==int(scene.queue_search_info["queued"]):
				scene.queue_search_info["compatible"]=int(measured.get("compatible",-1))
				scene.queue_search_info["sample_age"]=after-sample
		_refresh_queue_count()
		last_step_us=Time.get_ticks_usec()-step_started
	_cancel_search(false)
	if failure_reason.is_empty():
		scene.match_status = ("Поиск завершён: нет подходящего матча за %d мин.") % waited_minutes
	else:
		scene.match_status = scene._t(failure_reason)
	if npc_started and not scene.npc_party_host.is_empty():
		var leader := str(scene.npc_party_host["leader"])
		var p := State.FaceitWorld.profile(scene.career,leader)
		var now: int = scene._npc_party_now()
		if failure_reason.is_empty() and int(scene.npc_party_host.get("retry",0))<1 and State.SharedQueue.LFG.wants_next(p,now,1,false):
			scene.npc_party_host["retry"]=1
			State.NpcPartySession.schedule(scene.npc_party_host, now+State.SharedQueue.LFG.captain_delay(leader,now,true))
			scene.clock_running=true
			scene.clock_accumulator=0.0
		else:
			scene._npc_party_event(leader,"Не получилось найти матч. Заканчиваю этот поиск.")
			scene._npc_party_end("Капитан завершил поиск и распустил группу.")
		SaveManager.stage_career(scene.career)
	scene._show_page(scene.active_page)

func _refresh_queue_count(refresh_population: bool = true) -> void:
	if is_instance_valid(scene.queue_count_label):
		var queued := State.SharedQueue.count(scene.career)
		var needed := maxi(0,9-scene.party_ids.size())
		var caption := ("NPC в очереди: %d · нужно вне группы: %d") % [queued,needed]
		if scene.match_busy and scene.pending_lobby.is_empty() and queued<needed:
			caption += (" · не хватает минимум %d") % (needed-queued)
		var stamp := State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]))
		var radius := int(State.SharedQueue.state(scene.career)["human"].get("radius",-1))
		if scene.match_busy and scene.pending_lobby.is_empty() and not scene.queue_cancel_pending:
			var current := int(scene.queue_search_info.get("stamp",-1))==stamp and int(scene.queue_search_info.get("radius",-2))==radius and int(scene.queue_search_info.get("queued",-1))==queued
			var compatible := int(scene.queue_search_info.get("compatible",-1)) if current else -1
			if compatible>=0:
				caption += ("\nПодходят по ELO: %d / %d") % [compatible,needed]
			if queued<needed:
				var arrival := State.SharedQueue.STEP-posmod(stamp,State.SharedQueue.STEP)
				caption += ("\nСледующая проверка новых NPC: через %d мин") % arrival
		if scene.queue_count_label.text!=caption:
			scene.queue_count_label.text=caption
			if scene.queue_count_label.has_meta("summary_caption"):
				var heading := (scene.queue_count_label.get_meta("summary_caption") as WeakRef).get_ref() as Label
				if is_instance_valid(heading): heading.tooltip_text=caption
		var hint := "Общая очередь NPC. Подходящие — обычные кандидаты последней попытки с учётом ELO, занятости, блокировок и доступности. Матч требует принятия приглашения."
		if scene.queue_count_label.tooltip_text!=hint: scene.queue_count_label.tooltip_text=hint
		if scene.queue_count_label.autowrap_mode!=TextServer.AUTOWRAP_WORD_SMART: scene.queue_count_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if scene.queue_count_label.mouse_filter!=Control.MOUSE_FILTER_PASS: scene.queue_count_label.mouse_filter=Control.MOUSE_FILTER_PASS
	_refresh_search_console()
	if refresh_population and scene.active_page=="FACEIT":
		State.Views.FaceitLobby.refresh_online(scene,false,true)

func _refresh_search_console() -> void:
	if scene.queue_console.is_empty(): return
	var searching := scene.match_busy and scene.pending_lobby.is_empty() and not scene.room_open
	if not searching:
		State.MatchmakingDesign.refresh_search_console(scene.queue_console,{"active":false},scene.ui_language=="ru")
		return
	if scene.queue_search_info.is_empty(): return
	# One immutable-per-step view for the pinned status and both counters.
	var view := scene.queue_search_info.duplicate()
	view["active"]=true
	view["cancelling"]=scene.queue_cancel_pending
	view["limit"]=State.SEARCH_LIMIT_MINUTES
	view["needed"]=maxi(0,9-scene.party_ids.size())
	view["arrival"]=State.SharedQueue.STEP-posmod(int(view["stamp"]),State.SharedQueue.STEP)
	view["speed"]=State.ClockRates.ordinary(scene.clock_speed)
	if int(view["queued"])==0: view["compatible"]=0
	if not scene.queue_cancel_pending:
		var radius := int(view["radius"])
		var range_text := "ELO ±%d"%radius if radius<999999 else "любой ELO"
		scene.match_status="Поиск · %s · %02d / %d игровых мин"%[range_text,int(view["waited"]),State.SEARCH_LIMIT_MINUTES]
		if is_instance_valid(scene.match_status_label) and scene.match_status_label.text!=scene.match_status:
			scene.match_status_label.text=scene.match_status
	State.MatchmakingDesign.refresh_search_console(scene.queue_console,view,scene.ui_language=="ru")

# Match-found overlay uses its own graphite/orange chrome. Do not recolor the
# rest of FACEIT or replace the actual map vote with a decorative image.
func _offer_match(token: int) -> void:
	State.SharedQueue.reserve_human(scene.career,scene.pending_lobby,false)
	_refresh_queue_count()
	scene.match_status = "Match found · choose map, then accept."
	if is_instance_valid(scene.match_status_label):
		scene.match_status_label.text = State.InterfaceUI.event_text(scene.match_status,scene.ui_language)
	scene.accept_dialog=ConfirmationDialog.new()
	var width := mini(900,maxi(480,int(scene.get_viewport_rect().size.x)-36))
	var offer := State.MatchOffer.new()
	offer.build(scene.accept_dialog, scene.get_viewport_rect().size, width, scene._t("FACEIT · MATCH FOUND"), scene._label, scene.pending_lobby, scene.selected_map)
	scene.vote_map = offer.vote_map
	scene.accept_dialog.confirmed.connect(func():
		if token==scene.queue_generation: _accept_match())
	scene.accept_dialog.canceled.connect(func():
		if token==scene.queue_generation: _decline_match())
	scene.add_child(scene.accept_dialog)
	State.MatchOffer.present(scene.accept_dialog,width)
	State.MatchmakingDesign.play_match_found(scene)
	if scene.animate_pages: State.MatchmakingDesign.animate_match_offer(offer.frame)
	for remaining in range(State.ACCEPT_SECONDS, 0, -1):
		if token != scene.queue_generation or not scene.match_busy or scene.room_open:
			return
		if is_instance_valid(offer.countdown):
			offer.countdown.text="%02d"%remaining
			if remaining<=5: offer.countdown.add_theme_color_override("font_color",State.RED)
		if is_instance_valid(offer.timer_bar): offer.timer_bar.value=remaining
		await scene.get_tree().create_timer(1.0 * scene.match_pacing_scale).timeout
	if token == scene.queue_generation and not scene.room_open:
		_decline_match(true)

func _close_accept_dialog() -> void:
	State.MatchmakingDesign.stop_match_found(scene)
	if is_instance_valid(scene.accept_dialog):
		scene.accept_dialog.hide()
		scene.accept_dialog.queue_free()
	scene.accept_dialog = null
	scene.vote_map = null

func _player_cancel_search() -> void:
	if not scene.match_busy or (scene.room_open and not scene.role_selecting): return
	if not scene.npc_party_host.is_empty(): scene.set_meta("npc_party_cancel_departure",true)
	_cancel_search()

func _cancel_search(refresh: bool = true) -> void:
	# Role selection has reserved players but has not started the match.
	# A live match must settle rather than be silently cancelled.
	if not scene.match_busy or (scene.room_open and not scene.role_selecting):
		return
	if scene.queue_clock_advancing:
		scene.queue_cancel_pending=true
		scene.queue_cancel_refresh=scene.queue_cancel_refresh and refresh
		scene.match_status="Отмена поиска · завершаем текущий шаг мира"
		if is_instance_valid(scene.match_status_label): scene.match_status_label.text=scene.match_status
		if is_instance_valid(scene.find_match_button): scene.find_match_button.disabled=true
		_refresh_search_console()
		return
	scene.queue_cancel_pending=false
	scene.queue_cancel_refresh=true
	scene.queue_search_info.clear()
	scene.queue_generation += 1
	_close_accept_dialog()
	State.SharedQueue.release_human(scene.career)
	scene.pending_lobby = {}
	scene.match_busy = false
	scene.room_open = false
	scene.role_selecting = false
	scene.match_status = "Search cancelled. Ready to queue."
	if scene.has_meta("npc_party_cancel_departure"):
		scene.remove_meta("npc_party_cancel_departure")
		scene._npc_party_depart("Ты отменил свой поиск и покинул группу NPC.")
		scene.match_status="Ты вышел из поиска. Остальные участники решают сами, продолжать ли игру."
		SaveManager.stage_career(scene.career)
	if refresh:
		scene._show_page(scene.active_page)

func _decline_match(expired: bool = false) -> void:
	var now := State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]))
	State.SharedQueue.leave(scene.career,"you",now,State.SharedQueue.DECLINE_COOLDOWN)
	_cancel_search(false)
	if not scene.npc_party_host.is_empty():
		var leader := str(scene.npc_party_host["leader"])
		scene.npc_party_host["ready_account"]=""
		var count := int(scene.npc_party_host.get("declines",0))+1
		scene.npc_party_host["declines"]=count
		var traits := State.NpcPartyDecisions.Personality.traits(leader)
		var threshold := 1 if int(traits["patience"])<35 else 2 if int(traits["patience"])<75 else 3
		if count>=threshold:
			scene._npc_party_event(leader,"Ты не принял матч. Продолжим без тебя.")
			scene._npc_party_record_rejection(leader,"DECLINE")
			scene._npc_party_depart("Капитан исключил тебя после отклонения матча.")
		else:
			State.NpcPartySession.schedule(scene.npc_party_host, now+State.SharedQueue.DECLINE_COOLDOWN+State.SharedQueue.LFG.captain_delay(leader,now))
			scene._npc_party_event(leader,"Не приняли матч. Подождём окончания блокировки.")
			scene.clock_running=true
			scene.clock_accumulator=0.0
	scene.queue_decline_note = "Время принятия истекло" if expired else "Матч отклонён"
	scene.match_status = ""
	scene._show_page(scene.active_page)

func _accept_match() -> void:
	if not scene.match_busy or scene.pending_lobby.is_empty() or scene.room_open:
		return
	var map_choice := scene.selected_map
	if is_instance_valid(scene.vote_map):
		map_choice = scene.vote_map.get_item_text(scene.vote_map.selected)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Role selection reserves the offer; only actual start consumes the queue.
	State.SharedQueue.reserve_human(scene.career,scene.pending_lobby,false)
	State.FaceitRules.vote(scene.pending_lobby, map_choice, "EU CENTRAL", rng)
	scene.queue_generation += 1
	_close_accept_dialog()
	scene.room_open = true
	scene.role_selecting = true
	scene.room_round = 0
	scene.room_details_open = false
	scene.section_preferences["MATCH"]="OVERVIEW"
	scene.section_preferences["NEGOTIATION"]="ROLES"
	scene.requested_role = str(scene.career["preferred_role"])
	scene.requested_ct = ""
	scene.insist_role = false
	var relationships: Dictionary = State.FaceitRules.social(scene.career)["relationships"].duplicate(true)
	scene.negotiation_context = {"seed": State.Negotiation.roll_seed(scene.pending_lobby["ours"], relationships, rng), "style": "BALANCED", "relationships": relationships, "backed_id": ""}
	scene._refresh_role_preview()
	scene._show_page("FACEIT")
	if scene.animate_pages and scene.active_page=="FACEIT" and scene.room_open and scene.role_selecting:
		State.MatchmakingDesign.animate_lobby_entry(scene,str(scene.pending_lobby.get("map","")),scene.ui_language=="ru")
