extends Node

const ClockRates = preload("res://scripts/clock/rates.gd")
const NPCActivity = preload("res://scripts/npc_activity.gd")
const Generations = preload("res://scripts/npc_generations.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Challenges=preload("res://scripts/faceit_ui/challenges.gd")
const Views = preload("res://scripts/career_ui/views.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const AIM_WARMUP_SECONDS := 3.2
const AIM_ROUND_SECONDS := 0.86
const AIM_BREAK_SECONDS := 2.4
const AIM_RESULT_SECONDS := 0.75

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


func find_money(stake: int) -> void:
	if not await ui._await_player_boundary(): return
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.match_busy or ui.activity_busy or not ui.party_ids.is_empty(): return
	if ui.aim_cups.booking_prompt(Calendar.AIM_MAX_MINUTES,Callable(ui,"_aim_find_money").bind(stake)): return
	if int(Aim._cup_wallet(ui.career,"you").get("balance",0))<stake:
		ui.aim_notice = "Недостаточно денег"
		ui._show_page("AIM")
		return
	ui.activity_busy = true
	var mode: String = ui.aim_mode
	var waited := 0
	var found := false
	while waited<=30:
		if ui.active_page!="AIM" or ui.aim_mode!=mode or not Calendar.reason(ui.career,"AIM_DUEL").is_empty(): break
		ui.aim_notice = ("Поиск денежной дуэли · %d мин")%waited
		ui._show_page("AIM")
		await ui.get_tree().create_timer(0.7).timeout
		if ui.active_page!="AIM" or ui.aim_mode!=mode: break
		if not Aim.money_search(ui.career,mode,stake).is_empty():
			found = true
			break
		if waited==30: break
		await ui._advance_clock(3,true)
		waited += 3
	ui.activity_busy = false
	ui.aim_notice = ("Соперник найден") if found else ("Никто сейчас не ищет денежную дуэль")
	ui._save_faceit_social()
	if ui.active_page=="AIM": ui._show_page("AIM")


func cancel_search() -> void:
	if ui.aim_ranked_searching:
		ui.aim_cancel_requested=true


func find() -> void:
	if not await ui._await_player_boundary(): return
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.career.is_empty(): return
	if ui.aim_cups.booking_prompt(Calendar.AIM_MAX_MINUTES,Callable(ui,"_aim_find")): return
	if Aim.ranked_wait(ui.career)>0 or not Aim.ranked_offer(ui.career).is_empty():
		# A second click or an old browser tab is never a paid decline.
		if ui.active_page=="AIM": ui._show_page("AIM")
		return
	ui.aim_opponent=""
	ui.aim_ranked_searching=true
	ui.aim_cancel_requested=false
	# Ephemeral only: an outstanding search participates at the same tick
	# as the NPCs. Never serialize a request or a callback in the career.
	ui.aim_search_intent={"since":Aim._stamp(ui.career),"seed":0,"active":func():
		return ui.aim_ranked_searching and not ui.aim_cancel_requested and ui.active_page=="AIM" and Calendar.reason(ui.career,"AIM_DUEL").is_empty()}
	ui.activity_busy=true
	var waited := 0
	var found := false
	while waited<=30 and not ui.aim_cancel_requested:
		if ui.active_page!="AIM" or not Calendar.reason(ui.career,"AIM_DUEL").is_empty(): break
		ui.aim_notice="Поиск соперника · %d мин"%waited
		ui._show_page("AIM")
		# MAX removes only wall-clock pacing. Keep the same 0..30-minute
		# checks, one cancellation opportunity and the full calendar step.
		if is_equal_approx(ui.clock_speed,ClockRates.CLOCK_MAX_SPEED):
			await ui.get_tree().process_frame
		else:
			await ui.get_tree().create_timer(0.7).timeout
		if ui.aim_cancel_requested or ui.active_page!="AIM": break
		ui.aim_search_intent.seed=randi()
		var offer := Aim.find_ranked(ui.career,int(ui.aim_search_intent.seed))
		if not offer.is_empty():
			ui.aim_opponent=str(offer.id)
			found=true
			break
		if waited==30: break
		await ui._advance_clock(Aim.RANKED_POLL_MINUTES,true,[],false,true,Callable(),func():
			return ui.aim_cancel_requested or ui.active_page!="AIM" or not Aim.ranked_offer(ui.career).is_empty())
		offer=Aim.ranked_offer(ui.career)
		if not offer.is_empty():
			ui.aim_opponent=str(offer.id)
			found=true
			break
		waited+=Aim.RANKED_POLL_MINUTES
	ui.aim_search_intent={}
	ui.activity_busy=false
	ui.aim_ranked_searching=false
	ui.aim_notice="" if found else ("Поиск отменён. Штрафа нет." if ui.aim_cancel_requested else "Соперники сейчас недоступны.")
	ui.aim_cancel_requested=false
	ui._save_faceit_social()


func decline(ticket: int) -> void:
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.career.is_empty(): return
	var outcome := Aim.decline_ranked(ui.career,ticket)
	if outcome.is_empty():
		if ui.active_page=="AIM": ui._show_page("AIM")
		return
	ui.aim_opponent=""
	ui.aim_notice=""
	ui._save_faceit_social()


func refresh_aim_pairing() -> void:
	if ui.active_page=="AIM" and ui.aim_tab=="DUELS" and not ui.match_busy and not ui.activity_busy and not ui.planner_running:
		ui._show_page("AIM")


func open_duel_offers() -> void:
	ui.set_meta("SocialOffer",1)
	ui._set_social_tab("INVITES")


func build_duel_challenges(parent: Control) -> void:
	Challenges.duel_challenges(ui,parent)


func respond_duel_offer(id: String,accept: bool) -> void:
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	if not accept:
		if FaceitRules.decline_duel_offer(ui.career,id): ui._save_faceit_social()
		return
	var reason: String = Challenges.duel_block_reason(ui,id)
	if not reason.is_empty():
		ui.aim_notice=reason
		ui._show_page(ui.active_page)
		return
	ui.aim_notice=""
	ui.room_open=false
	ui.faceit_workspace=false
	ui.aim_tab="DUELS"
	ui.aim_opponent=""
	ui._show_page("AIM")
	play(false,id)


func wait_aim_live(seconds: float) -> void:
	await ui.get_tree().create_timer(maxf(0.05,seconds*ui.match_pacing_scale)).timeout


func play(cup: bool = false,challenge_id: String = "",money: bool = false,ranked_ticket: int=0) -> void:
	if not await ui._await_player_boundary(): return
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.match_busy or ui.activity_busy or ui.career.is_empty(): return
	if not cup and ui.aim_cups.booking_prompt(Calendar.AIM_MAX_MINUTES,Callable(ui,"_aim_play").bind(false,challenge_id,money,ranked_ticket)): return
	ui.aim_notice = ""
	Aim.expire(ui.career)
	var session: Dictionary = {}
	if cup:
		session = Aim.prepare_cup_session(ui.career)
		var cup_kind := str(session.get("session_kind",""))
		if session.is_empty() or cup_kind in ["CUP_AUTO","CUP_BYE"]:
			Aim.cup_match(ui.career)
			ui._show_page("AIM")
			return
	elif money:
		if not ui.party_ids.is_empty(): return
		session = Aim.prepare_money_session(ui.career,randi())
	elif not challenge_id.is_empty():
		if not ui.party_ids.is_empty(): return
		session = Aim.prepare_challenge_session(ui.career,challenge_id,randi())
	else:
		var ranked_offer := Aim.ranked_offer(ui.career)
		if ranked_offer.is_empty() or int(ranked_offer.ticket)!=ranked_ticket or Generations.retired(ui.career,str(ranked_offer.id)):
			ui.aim_opponent=""
			ui._show_page("AIM")
			return
		session=Aim.prepare_ranked_session(ui.career,str(ranked_offer.id),str(ranked_offer.mode),randi())
	if session.is_empty():
		if not challenge_id.is_empty():
			ui.aim_notice = "Не удалось начать дуэль. Вызов сохранён, попробуй позже."
		elif money:
			ui.aim_notice = "Предложение или соперник больше недоступны."
		else:
			ui.aim_opponent = ""
		ui._show_page("AIM")
		return
	var session_kind := str(session.get("session_kind",""))
	session["visual_events_enabled"] = true
	var reserve_duration := Calendar.AIM_MAX_MINUTES
	var start_day := int(ui.career.get("day",1))
	var start_minute := int(Calendar.state(ui.career)["minute"])
	if cup:
		var event: Dictionary = Aim.state(ui.career)["cup"]
		var block:=Aim.cup_start_block(ui.career,event)
		if not block.is_empty():
			ui.aim_notice = block
			ui._show_page("AIM")
			return
	var reason := Calendar.reason(ui.career,"AIM_DUEL",cup,reserve_duration)
	if not reason.is_empty():
		ui.aim_notice = reason
		ui._show_page("AIM")
		return
	if not Calendar.begin(ui.career,"AIM_DUEL",cup,reserve_duration):
		ui.aim_notice = Calendar.reason(ui.career,"AIM_DUEL",cup,reserve_duration)
		ui._show_page("AIM")
		return
	if session_kind=="RANKED":
		if not Aim.take_ranked(ui.career,ranked_ticket):
			Calendar.cancel_aim_start(ui.career)
			ui._show_page("AIM")
			return
		ui.aim_opponent=""
	var start := Calendar.stamp(ui.career)
	var raw_a := str(session.get("a","you"))
	var opponent_id := str(session.get("b","")) if raw_a=="you" else raw_a
	var reserve_ids: Array = []
	if cup and not Aim.state(ui.career)["cup"].get("clocked",false):
		for raw_id in Aim.state(ui.career)["cup"].get("remaining",[]):
			var id := str(raw_id)
			if not id.is_empty() and id!="you" and not id in reserve_ids:
				reserve_ids.append(id)
	elif not opponent_id.is_empty():
		reserve_ids.append(opponent_id)
	ui.aim_busy_ids = reserve_ids.duplicate()
	for id in reserve_ids:
		var person: Dictionary = FaceitAccounts.owner(ui.career,id)
		if not person.is_empty():
			NPCActivity.reserve_aim(person,start_day,start_minute,reserve_duration)
	if cup:
		Aim.begin_cup_map(ui.career)
		ui.set_meta("aim_display_cup",Aim.state(ui.career)["cup"].duplicate(true))
	var opponent: Dictionary = FaceitWorld.profile(ui.career,opponent_id)
	var opponent_name := str(opponent.get("name",opponent_id))
	ui.activity_return_page = ui.active_page
	ui.clock_running = false
	ui.clock_accumulator = 0.0
	ui.activity_busy = true
	ui.activity_name = "AIM_DUEL"
	ui.activity_progress = 0
	ui._leave_party_for_activity()
	var player_name := str(ui.career.get("player_name","Игрок"))
	ui.aim_live_session = {"type":session_kind,"mode":str(session.get("mode","RIFLE")),"map":str(session.get("map","AIM ARENA")),"player_name":player_name,"opponent_name":opponent_name,"score":[0,0],"rounds":[],"current_round":0,"elapsed_minutes":0,"duration_minutes":reserve_duration,"phase":"WARMUP"}
	ui._show_page("AIM")
	await wait_aim_live(AIM_WARMUP_SECONDS)
	# Publish each clock boundary once, after its progress is up to date.
	await ui._advance_clock(Calendar.AIM_WARMUP_MINUTES,true,[],true,false)
	var elapsed_minutes := Calendar.AIM_WARMUP_MINUTES
	ui.aim_live_session["elapsed_minutes"] = elapsed_minutes
	ui.aim_live_session["phase"] = "LIVE"
	ui.activity_progress = roundi(100.0*float(elapsed_minutes)/float(reserve_duration))
	Views.AimUI.refresh_live_duel(ui)
	ui._refresh_clock()
	for round_index in range(25):
		if round_index==12:
			ui.aim_live_session["phase"] = "HALFTIME"
			Views.AimUI.refresh_live_duel(ui)
			await wait_aim_live(AIM_BREAK_SECONDS)
			ui.aim_live_session["phase"] = "LIVE"
		ui.aim_live_session["current_round"] = round_index+1
		Views.AimUI.refresh_live_duel(ui)
		var winner := Aim.play_duel_round(session)
		if winner<0: break
		var player_winner := winner if raw_a=="you" else 1-winner
		var rounds: Array = ui.aim_live_session["rounds"]
		rounds.append(player_winner)
		var score: Array = ui.aim_live_session["score"]
		score[player_winner] = int(score[player_winner])+1
		ui.aim_live_session["rounds"] = rounds
		ui.aim_live_session["score"] = score
		var visual_event: Dictionary = session.get("last_event",{}).duplicate(true)
		if not visual_event.is_empty():
			visual_event["winner"] = player_winner
			visual_event["loser"] = 1-player_winner
			visual_event["killer"] = player_name if player_winner==0 else opponent_name
			visual_event["victim"] = opponent_name if player_winner==0 else player_name
			ui.aim_live_session["last_event"] = visual_event
		Views.AimUI.refresh_live_duel(ui)
		await wait_aim_live(AIM_ROUND_SECONDS)
		await ui._advance_clock(Calendar.AIM_ROUND_MINUTES,true,[],true,false)
		elapsed_minutes = Calendar.aim_duration(rounds.size())
		ui.aim_live_session["elapsed_minutes"] = elapsed_minutes
		ui.activity_progress = roundi(100.0*float(elapsed_minutes)/float(reserve_duration))
		if Aim.duel_finished(session): break
		Views.AimUI.refresh_live_duel(ui)
		ui._refresh_clock()
	var raw_result: Dictionary = Aim.duel_result(session)
	var actual_rounds: Array = session.get("rounds",[])
	var actual_duration := Calendar.aim_duration(actual_rounds.size())
	if raw_result.is_empty():
		Views.AimUI.refresh_live_duel(ui)
		ui._refresh_clock()
		ui.aim_notice = "Матч не удалось завершить корректно. Рейтинг и статистика не изменены."
	else:
		ui.aim_live_session["phase"] = "FINISHED"
		ui.aim_live_session["current_round"] = actual_rounds.size()
		ui.aim_live_session["elapsed_minutes"] = actual_duration
		ui.aim_live_session["duration_minutes"] = actual_duration
		ui.activity_progress = 100
		Views.AimUI.refresh_live_duel(ui)
		ui._refresh_clock()
		if not cup and ui.active_page=="AIM": Views.AimUI.warm_history_portraits(ui,opponent_id)
		await wait_aim_live(AIM_RESULT_SECONDS)
	var settlement_started := Time.get_ticks_usec()
	for id in reserve_ids:
		var person: Dictionary = FaceitAccounts.owner(ui.career,id)
		if not person.is_empty():
			NPCActivity.finish_aim(person,start_day,start_minute,reserve_duration,actual_duration)
	var result: Dictionary = {}
	if not raw_result.is_empty():
		match session_kind:
			"RANKED": result = Aim.settle_ranked_session(ui.career,session)
			"CHALLENGE": result = Aim.settle_challenge_session(ui.career,session)
			"MONEY": result = Aim.settle_money_session(ui.career,session)
			"CUP": result = Aim.cup_match(ui.career,raw_result)
	if cup:
		Aim.set_cup_match_in_progress(false)
		Aim.expire(ui.career)
	ui.aim_busy_ids.clear()
	if ui.has_meta("aim_display_cup"): ui.remove_meta("aim_display_cup")
	if result.is_empty():
		if raw_result.is_empty():
			Calendar.record(ui.career,"AIM_DUEL",start,"MATCH ERROR · "+session_kind)
		else:
			var rejected: Array = ui.career.get("recovery_aim_results",[]) if ui.career.get("recovery_aim_results",[]) is Array else []
			rejected.append({"day":int(ui.career.get("day",1)),"kind":session_kind,"result":raw_result.duplicate(true),"reason":"AIM_SETTLEMENT_REJECTED"})
			ui.career["recovery_aim_results"]=rejected
			ui.aim_notice = "Матч завершён, но не засчитан. Результат оставлен в памяти для диагностики."
	else:
		Calendar.record(ui.career, "AIM_DUEL", start, "%s %d:%d" % [result["mode"], result["our_score"], result["enemy_score"]])
		ui.aim_tab = "CUPS" if cup else "HISTORY"
		ui.aim_history_filter = "ALL"
		ui.aim_history_page = 0
		ui.aim_history_index = 0
	ui._note_ui_stall("aim_settlement",settlement_started)
	ui._finish_activity()
