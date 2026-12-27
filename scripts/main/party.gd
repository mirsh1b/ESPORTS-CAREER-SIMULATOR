extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _toggle_party(enabled: bool, id: String) -> void:
	if not scene.npc_party_host.is_empty(): return
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if not State.FaceitAccounts.signed_in(scene.career):
		return
	if scene.match_busy or scene.activity_busy:
		return
	if enabled and not scene.party_ids.has(id):
		var candidate := scene.party_ids.duplicate()
		candidate.append(id)
		var reason := State.FaceitRules.validate_party(scene.career,candidate)
		if not reason.is_empty():
			scene.social_notice = reason
			scene._save_faceit_social()
			return
		var online := State.FaceitRules.available(scene.career,id,int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]))
		var busy: bool = State.FaceitWorld.live_ids(scene.career).has(State.FaceitAccounts.owner_id(id)) or State.Moderation.banned(scene.career, id)
		for member in scene.party_ids:
			if State.FaceitAccounts.owner_id(str(member)) == State.FaceitAccounts.owner_id(id):
				busy = true
		scene.social_notice = State.FaceitRules.request_party(scene.career,id,online,busy)
		if scene.social_notice == "PARTY INVITATION ACCEPTED":
			State.SharedQueue.leave(scene.career,id,State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"])))
			scene.party_ids.append(id)
			State.PartySessions.resolve_plan(scene.career,id,true)
	elif not enabled:
		scene.party_ids.erase(id)
		State.FaceitRules.social(scene.career)["requeue_until"].erase(id)
	scene._save_faceit_social()

func _open_npc_parties(id: String="") -> void:
	if scene.match_busy or scene.activity_busy or scene.room_open or scene.planner_running or scene.dm_waiting or scene.role_selecting: return
	if not id.is_empty():
		var p := State.FaceitWorld.profile(scene.career,id)
		if p.is_empty(): return
		scene.set_meta("FaceitPartyFinderFilters",{"query":str(p.get("name",id))})
	scene._open_faceit_social("LFG")

func _request_join_npc_party(id: String,_public_lfg: bool = true,expected_members: Array = [],expected_offer: Dictionary = {}) -> void:
	var was_running := scene.clock_running
	var was_guest := not scene.npc_party_host.is_empty()
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if was_guest and scene.npc_party_host.is_empty(): return
	if scene.match_busy or scene.room_open or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.role_selecting or not State.FaceitAccounts.signed_in(scene.career):
		scene.clock_running=was_running
		return
	if not scene.party_ids.is_empty():
		scene.social_notice="LEAVE YOUR PARTY FIRST"
	else:
		var advert := State.SharedQueue.LFG.advert(scene.career,id)
		var members: Array=advert.get("members",[])
		var changed := not expected_members.is_empty() and members!=expected_members
		if not expected_offer.is_empty():
			changed=changed or advert.is_empty() or int(advert.get("posted",-1))!=int(expected_offer.get("posted",-2)) or State.SharedQueue.LFG.target_size(advert)!=int(expected_offer.get("target",0))
		if changed:
			scene.social_notice="Объявление изменилось. Выбери актуальную пати."
		else:
			var feedback: Dictionary={}
			var result:=State.FaceitRules.request_join_party(scene.career,members,true,feedback)
			scene.social_notice=str(feedback.get("notice","Заявка в пати отклонена." if result=="PARTY INVITATION DECLINED" else result))
			if result=="JOINED NPC PARTY":
				var now := _npc_party_now()
				var target := State.SharedQueue.LFG.target_size(advert)
				State.CaptainLFG.stop(scene)
				State.SharedQueue.LFG.transfer(scene.career,id,now,members)
				scene.party_ids=members.duplicate()
				State.PartySessions.sync_idle(scene.career,scene.party_ids,scene.party_idle)
				var leader := str(members[0])
				var ready := now+State.SharedQueue.LFG.captain_delay(leader,now)
				var inherited: Dictionary=advert.get("pressure",{}).duplicate(true)
				inherited.erase("you")
				scene.npc_party_host={"leader":leader,"members":members.duplicate(),"ready_account":"","ready_at":ready,"played":int(advert.get("matches",0)),"retry":0,"pressure":inherited,"events":[],"target":target,"wait_until":ready+State.NpcPartyDecisions.waiting_budget(leader),"excluded":advert.get("excluded",[]).duplicate()}
				if target>members.size()+1:
					State.NpcPartySession.plan_recruit(scene.npc_party_host, ready)
					_npc_party_event(leader,"Ты с нами. Теперь найдём третьего.")
				for member in scene.party_ids: State.SharedQueue.leave(scene.career,str(member),now)
				scene.faceit_tab="PLAY"
				scene.clock_running=true
				scene.clock_accumulator=0.0
				var saved: bool=SaveManager.stage_career(scene.career)
				scene._show_page("FACEIT")
				if not saved: scene.page_container.add_child(scene._label("Не удалось сохранить изменения общения. Пока они только в памяти.",12,State.RED,true))
				return
	scene.clock_running=was_running
	scene._save_faceit_social()

func _npc_party_now() -> int:
	return State.SharedQueue.stamp(int(scene.career.get("day",1)),int(State.Calendar.state(scene.career)["minute"]))

# Session intent only: never store consent in a save or transfer it to
# another account. A captain can still recruit while the guest decides.
func _npc_party_ready() -> bool:
	if scene.npc_party_host.is_empty() or scene.party_ids.is_empty() or scene.party_ids.size()>State.FaceitRules.PARTY_LIMIT: return false
	if scene.party_ids!=scene.npc_party_host.get("members",[]) or not scene.npc_party_host.get("leader","") in scene.party_ids: return false
	var account := str(scene.npc_party_host.get("ready_account",""))
	return not account.is_empty() and account==str(scene.career.get("faceit_accounts",{}).get("active",""))

func _npc_party_ready_button() -> Button:
	var button := Button.new()
	button.name="NpcPartyReady"
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size",15)
	button.pressed.connect(scene._toggle_npc_party_ready.bind(button,scene.npc_party_host,str(scene.npc_party_host.get("leader","")),scene.queue_generation))
	_paint_npc_party_ready(button)
	return button

func _paint_npc_party_ready(button: Button) -> void:
	var confirmed := _npc_party_ready()
	button.text="Снять готовность" if confirmed else "Готов"
	button.tooltip_text="Снять готовность до начала поиска. Капитан может не дождаться." if confirmed else "Капитан начнёт поиск, когда группа будет готова и игровое время идёт."
	button.disabled=scene.npc_party_host.is_empty() or scene.match_busy or scene.role_selecting or not scene.pending_lobby.is_empty() or scene.activity_busy or scene.dm_waiting or scene.planner_running or scene.queue_cancel_pending
	State.Views.MatchBoard.style_tab(button,not confirmed,true)

func _toggle_npc_party_ready(button: Button,host: Dictionary,leader: String,generation: int) -> void:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled or button.is_queued_for_deletion(): return
	if not scene.startup_complete or scene.closing_career or scene.close_requested or scene._close_save_failed or scene._player_boundary_pending: return
	if scene.match_busy or scene.role_selecting or scene.queue_cancel_pending or scene.activity_busy or scene.planner_running or scene.dm_waiting or not scene.pending_lobby.is_empty(): return
	if scene.room_open and (scene.room_result.is_empty() or scene.room_result.has("_settlement_error")): return
	if scene.active_page!="FACEIT" or not scene.faceit_workspace or scene.faceit_login_required or not State.FaceitAccounts.signed_in(scene.career): return
	if generation!=scene.queue_generation or not is_same(host,scene.npc_party_host) or leader!=str(host.get("leader","")): return
	if not leader in scene.party_ids or scene.party_ids!=host.get("members",[]) or scene.party_ids.size()>State.FaceitRules.PARTY_LIMIT: return
	# Only flip intent, even on a cooperative clock slice. The next settled
	# captain tick is the sole entry point. Never unpause or restart a timer.
	host["ready_account"]="" if _npc_party_ready() else State.FaceitAccounts.active_id(scene.career)
	_paint_npc_party_ready(button)
	host["refresh_ready"]=true
	if not scene.clock_step_active: _refresh_npc_party_status()

func _refresh_npc_party_status() -> void:
	for parent in [scene.page_container,scene.fixed_page_bar]:
		if is_instance_valid(parent):
			var status := parent.find_child("NpcPartyCaptainStatus",true,false) as Label
			if is_instance_valid(status): status.text=_npc_party_caption()
	if scene.npc_party_host.erase("refresh_ready") and scene._is_faceit_play_dashboard(): scene._refresh_queue_action(true)

func _npc_party_caption() -> String:
	if scene.npc_party_host.is_empty(): return ""
	var leader := str(scene.npc_party_host["leader"])
	var nick := str(State.FaceitWorld.profile(scene.career,leader).get("name",leader))
	var wait := maxi(0,int(scene.npc_party_host["ready_at"])-_npc_party_now())
	var status := ("Поиск не раньше чем через %d мин."%wait) if wait>0 else "Ожидает готовности группы"
	if scene.match_busy: status="Поиск или матч"
	elif not scene.clock_running: status="Игровое время на паузе"
	elif int(scene.npc_party_host.get("recruit_until",0))>_npc_party_now(): status="Ищет третьего участника"
	if not scene.match_busy:
		status=("Ты готов" if _npc_party_ready() else "Нажми «Готов»")+" · "+status
		if int(scene.career.get("calendar",{}).get("energy",100))<State.Calendar.MATCH_ENERGY:
			status+=" · При старте спишется остаток энергии. Усталость сохранится."
	return "Капитан: %s · %s · %s · сыграно %d"%[nick,"Дуо" if int(scene.npc_party_host.get("target",scene.party_ids.size()+1))==2 else "Трио",status,int(scene.npc_party_host.get("played",0))]

func _npc_session() -> State.NpcPartySession:
	return State.NpcPartySession.new(scene.career, scene.npc_party_host, scene.party_ids, scene.party_idle)

func _npc_party_end(message: String) -> void:
	if scene.npc_party_host.is_empty(): return
	var session := _npc_session()
	session.finish(message)
	_apply_party_session(session)

func _apply_party_session(session: State.NpcPartySession) -> void:
	scene.party_ids = session.members
	if not session.notice.is_empty(): scene.social_notice = session.notice
	if scene.npc_party_host.is_empty() and scene.has_meta("party_waiting"):
		scene.remove_meta("party_waiting")

func _npc_party_depart(message: String) -> void:
	if scene.npc_party_host.is_empty(): return
	var remaining := scene.party_ids.duplicate()
	var played := int(scene.npc_party_host.get("played",0))
	var pressure: Dictionary=scene.npc_party_host.get("pressure",{}).duplicate()
	var excluded: Array=scene.npc_party_host.get("excluded",[]).duplicate()
	pressure.erase("you")
	_npc_party_end(message)
	if remaining.size()==2: State.SharedQueue.LFG.resume_npc_duo(scene.career,remaining,played,pressure,excluded)

# Resolve only the action described when this control was drawn. A stale
# button must never cancel a new search, a match offer or role selection.
func _leave_party_from_panel(npc_led: bool,cancel_search: bool=false,search_id: int=-1) -> void:
	if not scene.startup_complete or scene.closing_career or scene.close_requested or scene._close_save_failed or scene._player_boundary_pending: return
	if scene.activity_busy or scene.dm_waiting or scene.planner_running or scene.role_selecting or scene.room_open or scene.queue_cancel_pending: return
	if npc_led != (not scene.npc_party_host.is_empty()): return
	if cancel_search:
		if npc_led and scene.match_busy and scene.pending_lobby.is_empty() and search_id==scene.queue_generation: scene._player_cancel_search()
		return
	if scene.match_busy: return
	if npc_led: await _leave_npc_host_party()
	else: await _leave_own_party()

func _leave_npc_host_party() -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.npc_party_host.is_empty(): return
	var was_running := scene.clock_running
	if not await scene._await_player_boundary(): return
	if not scene.npc_party_host.is_empty():
		_npc_party_depart("Ты покинул группу NPC.")
		scene.clock_running=was_running
	scene._save_faceit_social()

func _npc_party_record_rejection(leader: String,action: String) -> void:
	var old:=State.FaceitRules.npc_party_review(scene.career,leader)
	State.FaceitRules.record_npc_party_review(scene.career,leader,maxf(2.0,float(old.get("pressure",0.0))),action,_npc_party_now()+180)

func _npc_reviewed_room() -> Dictionary:
	if scene.room_open and not scene.match_busy and not scene.room_result.get("npc_party_notes", []).is_empty():
		return scene.room_result
	return {}

func _npc_party_event(speaker: String, message: String) -> void:
	var session := _npc_session()
	session.record_event(speaker, message, _npc_reviewed_room())
	_apply_party_session(session)

func _npc_party_after_match(result: Dictionary) -> void:
	var session := _npc_session()
	session.after_match(result, _npc_party_now())
	_apply_party_session(session)
	if not scene.npc_party_host.is_empty():
		scene.clock_running = true
		scene.clock_accumulator = 0.0

func _npc_party_tick() -> void:
	if scene.npc_party_host.is_empty() or scene.match_busy or scene.activity_busy or scene.planner_running or scene.close_requested or scene.closing_career or scene._player_boundary_pending: return
	if scene.party_ids!=scene.npc_party_host.get("members",[]):
		_npc_party_end("Группа NPC распалась: состав изменился.")
		_pause_after_guest_loss()
		scene._show_page(scene.active_page)
		return
	_refresh_npc_party_status()
	if not scene.clock_running or not scene.faceit_workspace or scene.faceit_login_required or scene.role_selecting or scene.dm_waiting or not State.FaceitAccounts.signed_in(scene.career): return
	if is_instance_valid(scene.get_node_or_null("RestOptions")) or is_instance_valid(scene.role_choice_window): return
	for child in find_children("*","Window",true,false):
		if child is Window and child.visible: return
	if scene.room_open and (scene.room_result.is_empty() or scene.room_result.has("_settlement_error")): return
	var now := _npc_party_now()
	if now<int(scene.npc_party_host["ready_at"]): return
	var guest_ready := _npc_party_ready()
	var recruiting := int(scene.npc_party_host.get("target",2))==3 and scene.party_ids.size()==1
	if not guest_ready and not recruiting: return
	if not State.Calendar.reason(scene.career,"FACEIT",false,-1,false,guest_ready).is_empty() or not State.FaceitRules.queue_party_reason(scene.career,scene.party_ids).is_empty(): return
	if State.SharedQueue.cooldown_remaining(scene.career,"you",now)>0: return
	var live := State.FaceitWorld.live_ids(scene.career)
	for id in scene.party_ids:
		if live.has(State.FaceitAccounts.owner_id(str(id))) or State.Moderation.banned(scene.career,str(id)) or State.SharedQueue.cooldown_remaining(scene.career,str(id),now)>0 or not State.FaceitRules.available(scene.career,str(id),int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"])): return
	if recruiting:
		var session := _npc_session()
		var outcome := session.recruit(now, _npc_reviewed_room())
		_apply_party_session(session)
		if outcome == State.NpcPartySession.Recruitment.JOINED:
			scene._save_faceit_social()
		if outcome != State.NpcPartySession.Recruitment.INACTIVE: return
	if not guest_ready:
		# A timed-out trio can fall back to a duo, but not start without us.
		if recruiting: State.PartySessions.refresh_wait_ui(scene)
		return
	scene.room_open=false
	scene.faceit_tab="PLAY"
	scene._run_match(true)

# Release the live roster before any independent activity advances the world.
# A player leaving an NPC-led trio uses the existing NPC continuation decision.
func _release_party(message: String) -> void:
	State.CaptainLFG.stop(scene)
	if scene.has_meta("party_waiting"): scene.remove_meta("party_waiting")
	if scene.has_meta("npc_party_cancel_departure"): scene.remove_meta("npc_party_cancel_departure")
	if scene.party_ids.is_empty() and scene.npc_party_host.is_empty():
		State.PartySessions.sync_idle(scene.career,scene.party_ids,scene.party_idle)
		return
	if not scene.npc_party_host.is_empty():
		_npc_party_depart(message)
	else:
		var members:=scene.party_ids.duplicate()
		for id in scene.party_idle.keys():
			if not id in members: members.append(id)
		State.PartySessions.clear_departed(scene.career,members)
		scene.party_ids.clear()
		scene.party_idle.clear()
		scene.social_notice=message

func _leave_party_for_sleep() -> void:
	_release_party(State.FaceitPortal.words(scene,"You left the party to sleep. Teammates are free to continue playing.","Ты вышел из пати на время сна. Напарники могут продолжить играть."))

func _leave_party_for_activity() -> void:
	_release_party(State.FaceitPortal.words(scene,"You left the party for another activity.","Ты вышел из пати для другого занятия. Напарники свободны."))

func _leave_own_party() -> void:
	if scene.party_ids.is_empty() or not scene.npc_party_host.is_empty(): return
	var was_running:=scene.clock_running
	if not await scene._await_player_boundary(): return
	_release_party(State.FaceitPortal.words(scene,"You left the party.","Ты покинул пати."))
	scene.clock_running=was_running
	scene._save_faceit_social()

# Only after automatic loss of the player's NPC-led group. The calendar
# transaction (including LIVE) settles normally; stop scheduling the next
# step, not the current match, an explicit activity or the save pipeline.
func _pause_after_guest_loss() -> void:
	scene.clock_running=false
	scene.clock_accumulator=0.0
	if scene.close_restore_valid:
		# Cancelling a concurrent OS close must not undo the later pause.
		scene.close_restore_clock_running=false
		scene.close_restore_clock_accumulator=0.0
	if scene.room_open and not scene.match_busy:
		scene.set_meta("npc_party_room_loss",{"queue":scene.queue_generation,"notice":scene.social_notice})

func _prune_guest_party() -> void:
	if scene.match_busy: return
	var was_guest := not scene.npc_party_host.is_empty()
	State.PartySessions.sync_idle(scene.career,scene.party_ids,scene.party_idle)
	var previous := scene.party_ids.duplicate()
	var old_breaks: Dictionary = State.FaceitRules.social(scene.career).get("party_sessions",{}).get("breaks",{}).duplicate() if State.FaceitAccounts.signed_in(scene.career) else {}
	State.PartySessions.tick(scene.career,scene.party_ids)
	var departures := PackedStringArray()
	for raw in previous:
		if not raw in scene.party_ids:
			var person := State.FaceitWorld.profile(scene.career,str(raw))
			var status := State.FaceitRules.presence(scene.career,str(raw))
			var reason := State.FaceitRules.party_departure_label(scene.career,str(raw),status,scene.ui_language=="ru") if status not in ["ONLINE","PARTY","ON BREAK",State.SharedQueue.STATUS] else State.FaceitPortal.words(scene,"Agreed session ended","Договорённая серия закончилась")
			departures.append(str(person.get("name",raw))+" · "+reason)
	for member in scene.party_ids.duplicate():
		var id := str(member)
		var status := State.FaceitRules.presence(scene.career,id)
		var reason := State.FaceitRules.party_reason(scene.career,id)
		var pause := State.FaceitRules.party_break(scene.career,id,status)
		var departure := ""
		if State.PartySessions.member_replaced(scene.career,scene.party_idle,id):
			departure=State.FaceitPortal.words(scene,"Account no longer available","Аккаунт больше недоступен")
		elif status not in ["ONLINE","PARTY",State.SharedQueue.STATUS] and pause.is_empty():
			departure=State.FaceitRules.party_departure_label(scene.career,id,status,scene.ui_language=="ru")
		elif not reason.is_empty():
			departure=scene._t(reason)
		elif scene.npc_party_host.is_empty() and State.PartySessions.idle_expired(scene.party_idle,id,_npc_party_now()):
			departure=State.FaceitPortal.words(scene,"Finished waiting","Не дождался начала игры")
		if departure.is_empty(): continue
		scene.party_ids.erase(id)
		var person := State.FaceitWorld.profile(scene.career,id)
		departures.append("%s · %s" % [str(person.get("name",id)),departure])
	State.PartySessions.sync_idle(scene.career,scene.party_ids,scene.party_idle)

	if not scene.npc_party_host.is_empty() and scene.party_ids!=scene.npc_party_host.get("members",[]):
		# An actual departure may leave a playable duo. Never adopt an
		# unsolicited addition or silently give captaincy to the player.
		var original: Array=scene.npc_party_host.get("members",[])
		if scene.party_ids.is_empty() or scene.party_ids.any(func(id): return not id in original):
			_npc_party_end("Группа NPC распалась: участник ушёл по своим делам.")
		else:
			scene.npc_party_host["members"]=scene.party_ids.duplicate()
			if not scene.npc_party_host["leader"] in scene.party_ids:
				scene.npc_party_host["leader"]=str(scene.party_ids[0])
				scene.npc_party_host["ready_account"]=""
				scene.npc_party_host["pressure"]={}
				scene.npc_party_host["captain_pressure"]={}
			State.NpcPartySession.schedule(scene.npc_party_host, maxi(_npc_party_now()+3,int(scene.npc_party_host["ready_at"])))
			scene.npc_party_host["target"]=scene.party_ids.size()+1
			scene.npc_party_host.erase("recruit_until")
			_npc_party_event(str(scene.npc_party_host["leader"]),"Состав изменился. Продолжим оставшейся группой.")
	# Captains keep their own patience even when the player browses another
	# site or is in a short rest. A known NPC break may extend it, once
	# within a bounded session horizon, never indefinitely.
	if not scene.npc_party_host.is_empty():
		var known_return:=0
		for raw in scene.party_ids:
			var pause:=State.FaceitRules.party_break(scene.career,str(raw),State.FaceitRules.presence(scene.career,str(raw)))
			if not pause.is_empty(): known_return=maxi(known_return,int(pause["until"]))
		var ready:=int(scene.npc_party_host.get("ready_at",_npc_party_now()))
		var deadline:=int(scene.npc_party_host.get("wait_until",ready+60))
		if known_return>_npc_party_now() and _npc_party_now()<deadline:
			deadline=maxi(deadline,mini(ready+120,known_return+State.NpcPartyDecisions.waiting_budget(str(scene.npc_party_host["leader"]))))
			scene.npc_party_host["wait_until"]=deadline
		if _npc_party_now()>=deadline:
			_npc_party_event(str(scene.npc_party_host["leader"]),"Слишком долго ждём готовности. Давай в другой раз.")
			_npc_party_depart("Капитан завершил ожидание.")
	if not departures.is_empty():
		scene.social_notice=State.FaceitPortal.words(scene,"Left the party: ","Покинули пати: ")+"; ".join(departures)
	# _npc_party_end also clears party_waiting, so finish_wait alone cannot
	# catch a dissolved group. A surviving duo with a new captain is intact.
	var lost_guest := was_guest and scene.npc_party_host.is_empty()
	if lost_guest: _pause_after_guest_loss()
	var new_breaks: Dictionary = State.FaceitRules.social(scene.career).get("party_sessions",{}).get("breaks",{}) if State.FaceitAccounts.signed_in(scene.career) else {}
	if lost_guest or previous!=scene.party_ids or old_breaks!=new_breaks:
		if scene.active_page=="FACEIT" or (scene.active_page=="SOCIAL" and scene.social_tab=="PARTNERS"):
			State.PartySessions.refresh_wait_ui(scene)
	State.PartySessions.finish_wait(scene)
