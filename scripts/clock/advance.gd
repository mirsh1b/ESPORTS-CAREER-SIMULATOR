extends Node

signal live_match_started

const PartySessions = preload("res://scripts/party_sessions.gd")
const CaptainLFG = preload("res://scripts/faceit_party_recruitment.gd")
const SharedQueue = preload("res://scripts/shared_faceit_queue.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Planner = preload("res://scripts/career_planner.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Views = preload("res://scripts/career_ui/views.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const LinkGroups = preload("res://scripts/link_group_store.gd")

var ui: Control
var _clock_schedule := Calendar.AimSchedule.new()
var _next_online_sample_ms := 0
var _mix_room: String=""
var _private_link
var _contract_room
# Peripheral HUD samples may share a frame. Authoritative minutes, event
# handling and player queue actions still run at every settled boundary.
const MAX_HUD_INTERVAL_MS := 50
var _next_hud_ms:=0
var _hud_pending:=false
var _hud_page: String=""
var max_between_steps: Dictionary={}
var _profile_max := OS.get_environment("NR_PROFILE_MAX")=="1"

func _exit_tree() -> void:
	if _clock_schedule.rolls!=null: _clock_schedule.rolls.close()


func _init(scene: Control) -> void:
	ui = scene
	_clock_schedule.rolls=preload("res://scripts/calendar/arrival_rolls.gd").new()


func flush_max_hud() -> void:
	if not _hud_pending or ui.clock_step_active: return
	if ui.clock_running and ui.clock_speed==0.0 and Time.get_ticks_msec()<_next_hud_ms: return
	_hud_pending=false
	var started:=Time.get_ticks_usec() if _profile_max else 0
	ui._refresh_clock(false)
	if ui.active_page=="CYBERSHOKE": Views.DMUI.refresh(ui)
	_next_hud_ms=Time.get_ticks_msec()+MAX_HUD_INTERVAL_MS
	if _profile_max:
		max_between_steps["hud_us"]=int(max_between_steps.get("hud_us",0))+Time.get_ticks_usec()-started


func advance_clock(minutes: int, occupied: bool = false, extra_excluded: Array = [], smooth: bool = false, refresh_clock: bool = true, settled_progress: Callable = Callable(), stop_requested: Callable = Callable(), idle_max: bool = false, rest: Calendar.ManualRest = null) -> void:
	# Initialise the patience clock at the committed start, not after a skip.
	if not ui.match_busy and not ui.party_ids.is_empty():
		PartySessions.sync_idle(ui.career,ui.party_ids,ui.party_idle)
	var excluded: Array = ui.aim_busy_ids.duplicate()
	excluded.append_array(extra_excluded)
	if ui.match_busy:
		for side in ["ours", "theirs"]:
			for player in ui.pending_lobby.get(side, []):
				excluded.append(str(player["id"]))
		excluded.append_array(SharedQueue.reserved(ui.career))
	excluded.append_array(ui.party_ids)
	# Life schedulers use physical owners while FACEIT can use alias slots.
	# Iterate the original slots only, even when aliases append their owners.
	for slot in range(excluded.size()):
		var owner_id := FaceitAccounts.owner_id(str(excluded[slot]))
		if not excluded.has(owner_id): excluded.append(owner_id)
	# All clock owners can reuse the same roster layout and deterministic
	# arrival slots. A player action retains its own frame budget and
	# exclusions, including a live DM session or an active AIM search.
	var dispatch:=_clock_dispatch()
	dispatch.idle_dm=idle_max and (ui.clock_speed==0.0 or ui.activity_name=="END DAY / SLEEP")
	var trace: bool=_profile_max and idle_max and dispatch.idle_dm
	var profile: Dictionary={}
	var started:=0
	if trace:
		profile={
			"trace_max":true,"day":int(ui.career["day"]),"start_stamp":ui._live_page_stamp(),
			"dm_us":0,"aim_us":0,"aim_duels":0,"faceit_us":0,"personal_us":0,
			"midnight_us":0,"world_us":0,"review_us":0,"social_day_us":0,"retired_us":0
		}
		profile["rounds_before"]=int(ui.career.get("live_faceit",{}).get("completed_rounds",0))
		# Work outside a calendar step belongs to the following sample,
		# but must not be added to its total_us.
		profile["between_steps"]=max_between_steps
		max_between_steps={}
		dispatch.max_profile=profile
		DM.set_dm_route_measurement(true)
		started=Time.get_ticks_usec()
	var live_progress := Callable(ui,"_advance_live_segment").bind(ui.get_tree(),dispatch)
	await Calendar.advance(ui.career,minutes,occupied,excluded,ui.get_tree(),live_progress,profile,settled_progress,stop_requested,Callable(ui,"_prepare_live_segment"),ui.aim_search_intent,idle_max,dispatch,_mix_prompt,_scrim_prompt,_cover_prompt,_cup_live,rest)
	if trace:
		profile["calendar_us"]=Time.get_ticks_usec()-started
		profile["other_calendar_us"]=int(profile["calendar_us"])-int(profile["dm_us"])
		profile["dm"]=DM.dm_route_metrics()
		DM.set_dm_route_measurement(false)
	# If pause/speed changed while the cooperative step was yielding, let the
	# new controls paint before the synchronous social and UI settlement.
	if smooth and ui.clock_playback.clock_input_recent():
		await ui.get_tree().process_frame
	var social_started := Time.get_ticks_usec()
	var post_slice:=Time.get_ticks_usec()
	Aim.expire(ui.career)
	FaceitRules.process_dm_offer(ui.career)
	if not occupied and not ui.match_busy and not ui.activity_busy and not ui.planner_running and not ui.room_open and ui.npc_party_host.is_empty():
		FaceitRules.process_reciprocal_invite(ui.career,ui.party_ids)
	FaceitRules.tick_dialogue(ui.career,ui.party_ids)
	ui._note_ui_stall("clock_social",post_slice)
	post_slice=Time.get_ticks_usec()
	if trace: profile["social_us"]=post_slice-social_started
	_tick_link(profile)
	ui._note_ui_stall("clock_link",post_slice)
	if not ui.match_busy:
		ui._prune_guest_party()
		if ui.has_meta(CaptainLFG.LiveKey): CaptainLFG.tick(ui,occupied)
	if trace:
		profile["party_us"]=Time.get_ticks_usec()-post_slice-int(profile["link_us"])
		post_slice=Time.get_ticks_usec()
	# Publish the final stamp only after the calendar and social changes agree.
	if ui.clock_step_active: ui._idle_segment_committed(ui._live_page_stamp())
	# An active search publishes elapsed time and queue size together.
	if not ui.queue_clock_advancing: ui._refresh_queue_count(false)
	if not ui.match_busy: ui._refresh_queue_action()
	# The social transaction is complete. Let the renderer catch up before
	# optional presentation work, never between dependent social mutations.
	if smooth and Time.get_ticks_usec()-social_started>=4000:
		await ui.get_tree().process_frame
	# Keep the last complete projection between MAX samples.
	if ui.active_page=="FACEIT":
		var fast: bool=ui.clock_step_active and ui.clock_running and ui.clock_speed==0.0
		if not fast or Time.get_ticks_msec()>=_next_online_sample_ms:
			await Views.FaceitLobby.refresh_online(ui,true)
			_next_online_sample_ms=Time.get_ticks_msec()+250
	var max_hud: bool=idle_max and refresh_clock and ui.clock_step_active and ui.clock_running and ui.clock_speed==0.0 and not ui._player_boundary_pending and not ui.close_requested
	_hud_pending=max_hud and ui.active_page==_hud_page and Time.get_ticks_msec()<_next_hud_ms
	if not _hud_pending:
		if refresh_clock: ui._refresh_clock(false)
		if ui.active_page=="CYBERSHOKE" and ui.activity_name!="END DAY / SLEEP":
			Views.DMUI.refresh(ui)
		_hud_page=ui.active_page
		_next_hud_ms=Time.get_ticks_msec()+MAX_HUD_INTERVAL_MS if max_hud else 0
	elif trace:
		profile["hud_coalesced"]=1
	# Schedule only after the actual calendar/queue/match state has settled.
	ui._mark_live_page_refresh()
	if trace:
		profile["presentation_us"]=Time.get_ticks_usec()-post_slice
		profile["total_us"]=Time.get_ticks_usec()-started
		profile["stamp"]=ui._live_page_stamp()
		profile["minutes"]=int(profile["stamp"])-int(profile["start_stamp"])
		profile["population"]=ui.career.get("faceit_players",[]).size()
		profile["newcomers"]=ui.career.get("npc_generations",{}).get("newcomers",0)
		profile["rounds"]=int(ui.career.get("live_faceit",{}).get("completed_rounds",0))-int(profile["rounds_before"])
		profile.erase("rounds_before")
		profile["memory_bytes"]=OS.get_static_memory_usage()
		print("MAX_PROFILE ",JSON.stringify(profile))


# Resolve lazily to keep the inbox dependency out of the preload graph.
# Presence must still see mutations from earlier deliveries in this tick.
func _link_presence(id: String) -> String:
	return str(_private_link.presence(ui.career,id))


func _tick_link(profile: Dictionary={}) -> void:
	var trace:=not profile.is_empty()
	var started:=Time.get_ticks_usec() if trace else 0
	if _private_link==null: _private_link=load("res://scripts/link_private_inbox.gd")
	_private_link.tick(ui.career)
	var after_private:=Time.get_ticks_usec() if trace else 0
	if _contract_room==null: _contract_room=load("res://scripts/darknet_contract_room.gd")
	_contract_room.tick(ui.career,_link_presence)
	var after_contract:=Time.get_ticks_usec() if trace else 0
	var room:=LinkGroups.team_key(ui.career)
	if room!=_mix_room:
		_mix_room=room
		if room.begins_with("team:amateur:"): Calendar.Ballot.propose(ui.career)
	LinkGroups.tick(ui.career,_link_presence)
	if trace:
		var end:=Time.get_ticks_usec()
		profile["link_private_us"]=after_private-started
		profile["link_contract_us"]=after_contract-after_private
		profile["link_groups_us"]=end-after_contract
		profile["link_us"]=end-started


# Cooperative planner-only advancement. Do not yield halfway through the
# calendar mutation itself; finish all LIVE rounds before settling the activity.
func planner_stop_requested() -> bool:
	return ui.planner_cancel or ui.close_requested or not Planner.has_coach(ui.career)


func _clock_dispatch() -> Calendar.DispatchIndex:
	# The ordered roster and deterministic hourly rolls can span steps.
	# Reservations, team plans and mutable availability never do.
	var dispatch:=Calendar.DispatchIndex.new()
	dispatch.aim=_clock_schedule
	return dispatch


func advance_planner_clock(minutes: int, occupied: bool = false, extra_excluded: Array = [], interrupt_sleep: bool=false) -> void:
	if interrupt_sleep and occupied and minutes>0 and not planner_stop_requested():
		ui._leave_party_for_sleep()
	var excluded: Array = ui.aim_busy_ids.duplicate()
	excluded.append_array(extra_excluded)
	excluded.append_array(ui.party_ids)
	excluded.append_array(SharedQueue.reserved(ui.career))
	# Iterate the original slots only, even when aliases append their owners.
	for slot in range(excluded.size()):
		var owner_id := FaceitAccounts.owner_id(str(excluded[slot]))
		if not excluded.has(owner_id): excluded.append(owner_id)
	var started := Time.get_ticks_usec()
	var interrupt := Callable(ui,"_planner_stop_requested") if not occupied or interrupt_sleep else Callable()
	var dispatch:=_clock_dispatch()
	dispatch.idle_dm=true
	await Calendar.advance(ui.career,minutes,occupied,excluded,ui.get_tree(),Callable(ui,"_advance_live_segment").bind(ui.get_tree(),dispatch),ui.planner_profile,ui._planner_settled_observer(),interrupt,Callable(ui,"_prepare_live_segment"),{},true,dispatch,_mix_prompt,_scrim_prompt,_cover_prompt,_cup_live)
	ui.planner_profile["calendar_us"] = int(ui.planner_profile.get("calendar_us",0))+Time.get_ticks_usec()-started
	started = Time.get_ticks_usec()
	Aim.expire(ui.career)
	FaceitRules.process_dm_offer(ui.career)
	FaceitRules.tick_dialogue(ui.career,ui.party_ids)
	_tick_link()
	ui._prune_guest_party()
	ui.planner_profile["social_us"] = int(ui.planner_profile.get("social_us",0))+Time.get_ticks_usec()-started
	if ui.active_page=="FACEIT":
		await Views.FaceitLobby.refresh_online(ui,true)


func prepare_live_segment(start: int,minutes: int) -> void:
	ui.live_world.begin_segment_round(ui.career,start,minutes)


func advance_live_segment(start: int, minutes: int, excluded: Array, tree: SceneTree = null, dispatch: Variant = null) -> void:
	# Calendar.advance already advanced DM and appended its occupied NPC IDs
	# to this segment's exclusions before dispatching the LIVE world callback.
	var started := Time.get_ticks_usec()
	if tree != null:
		await ui.live_world.advance(ui.career,start,minutes,excluded,tree,dispatch)
	else:
		ui.live_world.advance(ui.career,start,minutes,excluded)
	if ui.planner_running:
		ui.planner_profile["live_us"] = int(ui.planner_profile.get("live_us",0))+Time.get_ticks_usec()-started

func _mix_prompt(info: Dictionary,warning: bool,reason: String) -> bool:
	var joined:=await preload("res://scripts/mix_match_prompt.gd").ask(ui,info,warning,reason)
	if joined and not warning and reason.is_empty() and not info.get("cup",false):
		live_match_started.emit()
	return joined

func _cover_prompt(offer: Dictionary) -> String:
	return await preload("res://scripts/mix_match_prompt.gd").choose(ui,offer,ui.career)

func pause_after_match() -> void:
	# The calendar finishes reserved minutes (including subsequent maps)
	# before honoring a stop. Never start a second advance from a broadcast.
	if ui._morning_requested:
		ui.clock_morning.cancel_morning_skip()
	elif ui.planner_running:
		ui._cancel_calendar_simulation()
	else:
		ui._pause_clock(false,true)

func _cup_live(session: Dictionary) -> void:
	live_match_started.emit()
	await load("res://scripts/scrim_prompt.gd").broadcast_session(ui,session)
	if session.get("official",false):
		pause_after_match()

func _scrim_prompt(stage: String,slot: Dictionary,why: String,action) -> bool:
	var popup=load("res://scripts/scrim_prompt.gd")
	if stage=="LIVE":
		live_match_started.emit()
		ui._leave_party_for_activity()
		await popup.broadcast(ui,action)
		pause_after_match()
		return true
	return await popup.ask(ui,slot,stage=="REMINDER",why)
