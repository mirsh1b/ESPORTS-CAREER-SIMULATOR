extends "res://scripts/aim_hub_ui/kit.gd"

const TournamentMap=preload("res://scripts/aim_hub_ui/cup_map_view.gd")
const Bracket = preload("res://scripts/aim_hub_ui/bracket.gd")
const CupCards = preload("res://scripts/aim_hub_ui/cup_cards.gd")
const Fixtures = preload("res://scripts/aim_hub_ui/fixtures.gd")

# Read the actual settled tournament ledger, without calling daily_events()
# or simulating anything from a UI refresh.
static func _confirmed_bracket(reg: Dictionary,bracket: Dictionary) -> bool:
	if reg.get("status","") not in ["STARTED","FINISHED"] or bracket.is_empty(): return false
	if str(bracket.get("id","legacy"))!=str(reg.get("id","legacy")): return false
	var confirmed: Array=reg.get("roster",[])
	var draw: Variant=bracket.get("roster",[])
	if not draw is Array: return false
	# Linear set equality, including a duplicate check on both ledgers.
	var accepted:={}
	for raw in confirmed:
		var id:=str(raw)
		if id.is_empty(): continue
		if accepted.has(id): return false
		accepted[id]=true
	if accepted.size()<2: return false
	for raw in draw:
		var id:=str(raw)
		if not id.is_empty() and not accepted.erase(id): return false
	return accepted.is_empty()

static func _cup_play_message(reason:String) -> String:
	# Common calendar messages already have translations in the shared UI.
	if reason.begins_with("Team practice at "):
		return "Командная тренировка в %s. Оставь время на неё."%reason.get_slice(" ",3).trim_suffix(".")
	match reason:
		"Reserve energy for the next team practice.": return "Оставь энергию на командную тренировку."
		"Amateur cup scheduled at 18:00. Leave time for it.": return "В 18:00 любительский кубок. Оставь время на него."
		_: return SharedSkin.translate(reason)

static func _cup_view_data(ui) -> Dictionary:
	var s: Dictionary=ui.career.get("aim_hub",{})
	var events: Array=s.get("daily_cups",[])
	var reg: Dictionary={}
	for event in events:
		if str(event.get("id",""))==ui.aim_cup_id:
			reg=event
			break
	if reg.is_empty():
		for event in events:
			if event.get("roster",[]).has("you") and event.get("status","") in ["OPEN","STARTED"]:
				reg=event
				break
	if reg.is_empty():
		for event in events:
			if event.get("status","") in ["OPEN","PENDING"]:
				reg=event
				break
	if reg.is_empty() and not events.is_empty(): reg=events.back()
	if reg.is_empty(): return {}
	ui.aim_cup_id=str(reg["id"])
	var cup: Dictionary=s.get("cup",{})
	var frozen: Dictionary=ui.get_meta("aim_display_cup",{})
	var display_live: bool=ui.activity_busy and ui.activity_name=="AIM_DUEL" and not frozen.is_empty()
	if display_live and str(frozen.get("id",""))==str(reg["id"]):
		cup=frozen
		reg=reg.duplicate()
		reg["status"]="STARTED"
		var presented: Array=events.duplicate()
		for index in range(presented.size()):
			if str(presented[index].get("id",""))==str(reg["id"]): presented[index]=reg
		events=presented
	var active: bool=cup.get("status","")=="ACTIVE" and str(cup.get("id","legacy"))==str(reg["id"])
	var bracket: Dictionary=cup if active else reg.get("bracket",{})
	# An old cached or projected bracket must never override the registration ledger.
	var preview := not _confirmed_bracket(reg,bracket)
	# An unopened draw only needs the public ledger. No preview seeding,
	# candidate reads or random duel creation during a clock refresh.
	bracket={} if preview else bracket.duplicate()
	bracket["display_live"]=display_live and active
	var reason := "ACTIVE_CUP" if active else Aim.entry_reason_for(ui.career,reg,s)
	var now := (int(ui.career.get("day",1))-1)*1440+int(ui.career.get("calendar",{}).get("minute",0))
	var busy:bool=ui.match_busy or ui.activity_busy
	var play_reason:=""
	var walkover:=false
	if active:
		# _aim_play advances byes and already-settled finals directly.
		# Only a real duel needs the full calendar reservation.
		var opponent:=Aim.next_opponent(cup)
		walkover=opponent.is_empty() or World.profile(ui.career,opponent).is_empty()
		if Aim.is_final(cup):
			var series:=Aim.final_series(cup)
			walkover=walkover or series.is_empty() or maxi(int(series["wins"][0]),int(series["wins"][1]))>=2
		if not busy:
			if cup.get("awaiting_round",false):
				play_reason="Остальные матчи ещё идут. Продвинь время до следующего раунда."
			elif not walkover:
				play_reason=Aim.cup_start_block(ui.career,cup)
				if play_reason.is_empty(): play_reason=_cup_play_message(Calendar.reason(ui.career,"AIM_DUEL",true,Calendar.AIM_MAX_MINUTES))
	var blocked:=busy or not play_reason.is_empty()
	return {"state":s,"events":events,"reg":reg,"cup":cup,"active":active,"bracket":bracket,"preview":preview,
		"reason":reason,"blocked":blocked,"play_reason":play_reason,"walkover":walkover,"now":now}

static func _cup_view_revision(ui,data:Dictionary) -> Array:
	var own_faceit:=_primary_faceit_elo(ui.career,"you")
	# A synchronous probe can compare the current membership directly against
	# the previous owned snapshot. Only copy live arrays when keeping it.
	var rosters: Array=[]
	var revision: Array=[own_faceit,rosters]
	for event in data["events"]:
		var id:=str(event["id"])
		var status:=str(event["status"])
		var roster: Variant=event["roster"]
		rosters.append(roster if roster is Array else roster.duplicate())
		revision.append([id,status,Aim.prize_pool(event)])
	for raw_id in data["reg"].get("roster",[]):
		var id := str(raw_id)
		var participant: Dictionary=data["state"] if id=="you" else data["state"].get("npc_stats",{}).get(id,{})
		var faceit:=own_faceit if id=="you" else _primary_faceit_elo(ui.career,id)
		revision.append([id,faceit,int(participant.get("played",0)),int(participant.get("wins",0)),int(data["state"].get("npc_delta",{}).get(id,0))])
	var bracket: Dictionary=data["bracket"]
	# Only read the settled records. Building the entire projected tree on
	# every minute tick used to duplicate work even when nothing had changed.
	var state:Dictionary=data["state"]
	var results:Array=bracket.get("results",[])
	var series:Variant=bracket.get("final_series",{})
	var draw_roster: Variant=bracket.get("roster",[])
	rosters.append(draw_roster if draw_roster is Array else draw_roster.duplicate())
	revision.append([data["reg"]["id"],data["reason"],data["blocked"],data["play_reason"],data["walkover"],
		data["active"],data["preview"],bracket.get("champion",""),bracket.get("status",""),bracket.get("stage",-1),
		bracket.get("capacity",0),bracket.get("next_round_at",-1),bracket.get("prize",-1),bracket.get("display_live",false),
		results.size(),results.hash(),hash(series),hash(bracket.get("clock_slots",[])),bracket.get("deadline_stamp",-1),int(state.get("played",0)),int(state.get("wins",0)),int(state.get("elo",0))])
	return revision

static func _own_cup_revision_rosters(revision: Array) -> void:
	var rosters: Array=revision[1]
	for index in range(rosters.size()):
		# Keep the old shallow snapshot semantics. Legal rosters store IDs;
		# any legacy non-array container was copied during projection.
		if rosters[index] is Array: rosters[index]=rosters[index].duplicate()

static func _cups(ui,page:Control,_s:Dictionary) -> void:
	var host := column(page,9)
	host.name="AimCupLiveHost"
	_refresh_cup_host(ui,host)

static func cup_host(ui) -> Control:
	if ui.active_page!="AIM" or ui.aim_tab!="CUPS" or not is_instance_valid(ui.page_container): return null
	return ui.page_container.find_child("AimCupLiveHost",true,false) as Control

# Called by settled clock updates, signup/withdraw and map completion.
# No timer invokes the simulation engine. Unchanged clock ticks touch labels.
static func refresh_cups(ui) -> bool:
	var host := cup_host(ui)
	if not is_instance_valid(host): return false
	_refresh_cup_host(ui,host)
	var busy: bool=ui.match_busy or ui.activity_busy
	if host.get_meta("cup_busy",not busy)!=busy:
		host.set_meta("cup_busy",busy)
		for tab in TABS:
			var button:=ui.page_container.find_child("AimTab"+tab,true,false) as Button
			if is_instance_valid(button): button.disabled=busy
		for key in ["AimBrowserClose","AimDevelopment"]:
			var extra:=ui.page_container.find_child(key,true,false) as Button
			if is_instance_valid(extra): extra.disabled=busy
	var rating:=int(ui.career.get("aim_hub",{}).get("elo",0))
	if int(host.get_meta("cup_header_rating",-1))!=rating:
		host.set_meta("cup_header_rating",rating)
		var elo:=ui.page_container.find_child("AimHeroElo",true,false) as Label
		if is_instance_valid(elo): elo.text="AIM Elo  %d"%rating
	return true

static func _refresh_cup_host(ui,host:Control) -> void:
	var data := _cup_view_data(ui)
	if data.is_empty():
		if host.get_meta("cup_revision",[])!=["empty"]:
			for child in host.get_children():
				host.remove_child(child)
				child.queue_free()
			host.set_meta("cup_revision",["empty"])
			CupCards._cup_section(host).add_child(label("На сегодня кубков нет.",18,MUTED))
		return
	var revision := _cup_view_revision(ui,data)
	if host.get_meta("cup_revision",[])!=revision:
		var old: Control=host.find_child("AimCupBracket",true,false) as Control
		if is_instance_valid(old) and not old.has_meta("tournament_map"): old=null
		var old_frame: Control=null
		var old_scroll := Vector2i.ZERO
		var old_scroll_node: ScrollContainer=null
		var key := str(data["reg"]["id"])
		if is_instance_valid(old) and not ui.activity_busy:
			var picker := old.find_child("AimBracketRound",true,false) as OptionButton
			if is_instance_valid(picker) and picker.get_popup().visible: return
		# Freeze the new signature before detaching or drawing controls.
		_own_cup_revision_rosters(revision)
		if is_instance_valid(old) and str(host.get_meta("cup_event",""))==key and not data["preview"] and int((old as TournamentMap).cup.get("capacity",0))==int(data["bracket"].get("capacity",0)):
			var scroll := old.find_child("AimBracketScroll",true,false) as ScrollContainer
			if is_instance_valid(scroll):
				old_scroll_node=scroll
				old_scroll=Vector2i(scroll.scroll_horizontal,scroll.scroll_vertical)
			old_frame=old.get_parent() as Control
			old_frame.get_parent().remove_child(old_frame)
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
		_draw_cups(ui,host,data,old_frame)
		if is_instance_valid(old_frame):
			var scroll := old_frame.find_child("AimBracketScroll",true,false) as ScrollContainer
			if is_instance_valid(scroll) and scroll==old_scroll_node:
				scroll.set_deferred("scroll_horizontal",old_scroll.x)
				scroll.set_deferred("scroll_vertical",old_scroll.y)
		host.set_meta("cup_revision",revision)
		host.set_meta("cup_event",key)
	elif int(host.get_meta("cup_minute",-1))!=int(data["now"]):
		for event in data["events"]:
			if event.get("status","") not in ["OPEN","PENDING"]: continue
			var card := host.find_child("AimCupCard_"+str(event["id"]),true,false) as Control
			if not is_instance_valid(card): continue
			var countdown := card.find_child("AimCupCountdown",true,false) as Label
			if is_instance_valid(countdown): countdown.text=CupCards._cup_countdown(ui,event,int(data["now"]))
	host.set_meta("cup_minute",int(data["now"]))
	if data["bracket"].get("display_live",false):
		var progress:=host.find_child("AimCupMapProgress",true,false) as ProgressBar
		if is_instance_valid(progress): progress.value=float(ui.activity_progress)

static func _cup_limit(reg:Dictionary) -> String:
	if str(reg.get("eligibility_band",""))=="ROOKIE": return "Для новичков"
	if int(reg.get("max_elo",0))>0: return "До %d AIM Elo"%int(reg["max_elo"])
	return "Открытый кубок"

static func _cup_schedule(parent:Control,reg:Dictionary,ink:Color) -> void:
	var steps:=[["Начало записи",int(reg["open"])],["Жеребьёвка",int(reg["close"])]]
	if reg.has("deadline_stamp"): steps.append(["Явка до" if int(reg.get("format_version",0))==Aim.EVENING_VERSION else "Сыграть до",int(reg["deadline_stamp"])])
	var rail:=Control.new()
	rail.custom_minimum_size.y=20
	rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rail)
	var count:=steps.size()
	var active:=0 if reg["status"]=="PENDING" else 1
	rail.draw.connect(func():
		var pitch:=rail.size.x/count
		for index in count:
			var point:=Vector2((index+.5)*pitch,10.)
			var color:=ink if index==active else (GREEN if index<active else MUTED)
			if index<count-1:
				rail.draw_line(point+Vector2(12.,0.),point+Vector2(pitch-12.,0.),Color(color,.4) if index<active else LINE,2.,true)
			if index==active: rail.draw_arc(point,9.,0.,TAU,32,Color(ink,.55),1.6,true)
			rail.draw_circle(point,4.5,color,true,-1.,true))
	rail.resized.connect(rail.queue_redraw)
	var dates:=row(parent,0)
	for i in steps.size():
		var step:Array=steps[i]
		var part:=column(dates,3)
		var stamp:=int(step[1])
		var display:=Calendar.clock_text(stamp%1440)
		if stamp/1440!=int(reg["open"])/1440: display=_cup_stamp(stamp)
		part.add_child(fixed_label(display,23,ink if i==active else (GREEN if i<active else WHITE)))
		part.add_child(fixed_label(str(step[0]),15,MUTED))

static func _cup_registration(ui,parent:Control,data:Dictionary) -> void:
	var reg:Dictionary=data["reg"]
	var reason:=str(data["reason"])
	var status:=str(reg["status"])
	var entered:bool=reg["roster"].has("you")
	var fee:=Aim.entry_fee(reg)
	var played:=mini(5,int(data["state"].get("played",0)))
	var busy:bool=ui.match_busy or ui.activity_busy
	var messages:={
		"INJURED":"Из-за травмы пока нельзя участвовать.",
		"NO_MONEY":"На взнос не хватает денег.",
		"REGISTERED":"Место за тобой. Если планы сменятся, отмени заявку до старта. При занятости на жеребьёвке взнос вернётся.",
		"SCRIM":"На этот день уже назначен командный прак.",
		"BUSY":"Сначала закончи текущую игру или поиск.",
		"COMPLETED":"Для тебя турнир завершён.",
		"FULL":"Все места заняты.",
		"CLOSED":"Запись закрыта.",
		"NOT_OPEN":"Запись с "+_cup_stamp(int(reg["open"])),
		"QUALIFICATION":"Для участия сыграй 5 дуэлей в AIM HUB.",
		"ACTIVE_CUP":"Ты уже участвуешь в другом кубке.",
		"RATING_LIMIT":"Выбери кубок без ограничения по рейтингу." if reg.get("eligibility_band","")!="ROOKIE" else "Этот кубок только для новичков. Выбери открытый кубок."
	}
	var title:="Заявка принята" if entered and status=="OPEN" else "Регистрация"
	parent.add_child(strong_label(title,20,WHITE))
	if status=="OPEN" and entered:
		var leave:=action(parent,"Отменить заявку",Callable(ui,"_aim_leave_cup"),false,false,40)
		leave.name="AimCupWithdraw"
		leave.disabled=busy
		if fee>0: leave.tooltip_text="До старта можно отменить заявку и вернуть взнос."
	else:
		var caption:="Записаться   ·   $%d"%fee if fee>0 else "Записаться бесплатно"
		var enter:=action(parent,caption,Callable(ui,"_aim_enter_cup"),true,false,42)
		enter.name="AimCupEnter"
		enter.disabled=busy or not reason.is_empty()
		if fee>0: enter.tooltip_text="Списание при записи. Возврат при выходе до старта или отмене кубка."
	if not reason.is_empty():
		var ink:=GREEN if reason=="REGISTERED" else (MUTED if reason=="NOT_OPEN" else ORANGE)
		parent.add_child(label(str(messages.get(reason,reason)),16,ink,true))
	elif fee>0:
		parent.add_child(label("Взнос спишется при записи. До старта его можно вернуть.",15,MUTED,true))
	if reason=="ACTIVE_CUP":
		for other in data["events"]:
			if other.get("id","")==reg["id"] or other.get("status","") not in ["OPEN","STARTED"] or not other.get("roster",[]).has("you"): continue
			var resume:=action(parent,"Перейти к моему кубку   →",Callable(ui,"_aim_pick_cup").bind(str(other["id"])),false,false,35)
			resume.disabled=busy
			break
	CupCards._cup_rule(parent)
	CupCards._cup_info(parent,"Категория",_cup_limit(reg))
	CupCards._cup_info(parent,"Дуэли для участия","%d / 5"%played,GREEN if played>=5 else WHITE)
	CupCards._cup_bar(parent,played,5,GREEN if played>=5 else ORANGE,5)
	if played<5 and not entered:
		var duels:=action(parent,"Перейти к дуэлям   →",Callable(ui,"_aim_switch_tab").bind("DUELS"),false,false,35)
		duels.disabled=busy

static func _cup_play_panel(ui,parent:Control,data:Dictionary) -> void:
	var cup:Dictionary=data["cup"]
	var final:=Aim.is_final(cup)
	var names:=Bracket._round_captions(ui,int(cup["capacity"]))
	var stage:=clampi(int(cup.get("stage",0)),0,names.size()-1)
	var live:=bool(data["bracket"].get("display_live",false))
	var walkover:=bool(data["walkover"])
	var opponent:=Aim.next_opponent(cup)
	parent.add_child(strong_label(str(names[stage])+("" if final else "   ·   BO1"),20,ORANGE,true))
	if final:
		var series:=Aim.final_series(cup)
		if not series.is_empty():
			var wins:Array=series["wins"]
			var own_score:Array=wins if series["a"]=="you" else [wins[1],wins[0]]
			CupCards._cup_info(parent,"Счёт серии","%d : %d"%own_score)
			if not walkover: CupCards._cup_info(parent,"Карта","%d / 3"%(series["maps"].size()+1))
	var players:=CupCards._cup_section(parent,ALT,8,4)
	players.name="AimCupCurrentMatch"
	Bracket._cup_bracket_player(ui,players,"you","",false,"")
	CupCards._cup_rule(players)
	Bracket._cup_bracket_player(ui,players,opponent,"",false,"Без соперника")
	if not walkover:
		var deadline:=Aim.deadline_stamp(cup)
		if cup.get("clocked",false):
			if not live and not cup.get("awaiting_round",false): CupCards._cup_info(parent,"Начни карту до",_cup_stamp(deadline),ORANGE)
		else:
			CupCards._cup_info(parent,"Сыграть до",_cup_stamp(deadline))
			if not live: CupCards._cup_info(parent,"Последний старт карты",_cup_stamp(deadline-Calendar.AIM_MAX_MINUTES),ORANGE)
		CupCards._cup_info(parent,"На карту","до %d мин  ·  %d энергии"%[Calendar.AIM_MAX_MINUTES,Calendar.AIM_ENERGY])
	var caption:="Дальше по сетке" if walkover else ("Играть следующую карту" if final else "Играть матч")
	if cup.get("awaiting_round",false):
		caption="Ждём остальные пары"
		if cup.has("next_round_at"): CupCards._cup_info(parent,"Ближайший результат",_cup_stamp(int(cup["next_round_at"])))
	var play:=action(parent,"Карта идёт" if live else caption,Callable(ui,"_aim_play").bind(true),true,false,41)
	play.name="AimCupPlay"
	play.disabled=bool(data["blocked"])
	if live:
		var progress:=CupCards._cup_bar(parent,float(ui.activity_progress),100.0,ORANGE,8)
		progress.name="AimCupMapProgress"
	elif not str(data["play_reason"]).is_empty():
		parent.add_child(label(str(data["play_reason"]),16,ORANGE,true))
	elif walkover and opponent.is_empty():
		parent.add_child(label("Проход без игры не расходует время на дуэль.",15,MUTED,true))

static func _cup_awards(parent:Control,reg:Dictionary) -> void:
	var prizes:=CupCards._cup_section(parent,PANEL,14,9)
	var total:=row(prizes)
	var title:=label("ЗАЯВЛЕННЫЙ ФОНД" if reg["status"]=="CANCELLED" else "ПРИЗОВОЙ ФОНД",14,MUTED)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	total.add_child(title)
	total.add_child(fixed_label("$%d"%Aim.prize_pool(reg),36,GOLD))
	CupCards._cup_rule(prizes)
	if reg["status"]=="CANCELLED":
		var caption:="Взносы возвращены участникам." if Aim.entry_fee(reg)>0 else "Призы не разыграны."
		prizes.add_child(label(caption,15,MUTED,true))
		return
	var shares:=row(prizes,8)
	for index in 2:
		var share:=column(shares,3)
		share.add_child(label("%d-е место"%(index+1),15,MUTED))
		share.add_child(strong_label("$%d"%Aim.prize_for(reg,index==0),21,GOLD if index==0 else WHITE))
	if Aim.semifinal_prize(reg)>0: CupCards._cup_info(prizes,"3–4-е места","$%d каждому"%Aim.semifinal_prize(reg))
	if Aim.pooled_prizes(reg):
		var pending:bool=reg.get("status","") in ["PENDING","OPEN"]
		var maximum:=int(reg["capacity"])*Aim.entry_fee(reg)
		if pending: prizes.add_child(label("Фонд из взносов, до $%d. Суммы станут окончательными при жеребьёвке."%maximum,15,MUTED,true))
		else: prizes.add_child(label("Сумма взносов на момент жеребьёвки.",15,MUTED,true))

static func _cup_my_form(ui,parent:Control) -> void:
	var own:=CupCards._cup_section(parent,PANEL,14,8)
	var aim:=Bracket._cup_aim_rating(ui,"you")
	var record:=Bracket._cup_aim_record(ui.career,"you")
	var played:=int(record["played"])
	var wins:=int(record["wins"])
	var hero:=row(own,12)
	avatar(hero,ui,"you",42)
	var player:=column(hero,2)
	profile_link(ui,player,"you",name_for(ui,"you"),18,WHITE)
	player.add_child(label("AIM Elo  "+(str(aim) if aim>=0 else "—"),15,ORANGE))
	Bracket._cup_faceit_badge(ui,hero,"you")
	var summary:="Нет дуэлей" if played==0 else "%.1f%%   ·   %d В / %d П"%[record["winrate"],wins,record["losses"]]
	CupCards._cup_info(own,"Победы в AIM",summary,GREEN if played>0 else MUTED)
	CupCards._cup_bar(own,wins,played,GREEN,5)

static func _cup_sidebar(ui,side:Control,data:Dictionary) -> void:
	side.add_theme_constant_override("separation",8)
	var reg:Dictionary=data["reg"]
	var entry:=CupCards._cup_section(side,PANEL.lerp(ACTIVE,.19),16,9)
	entry.name="AimCupRegistration"
	if data["active"]:
		_cup_play_panel(ui,entry,data)
	elif reg["status"] in ["PENDING","OPEN"]:
		_cup_registration(ui,entry,data)
	else:
		var bracket:Dictionary=data["bracket"]
		var winner:=str(bracket.get("champion",""))
		var tag:=label("ТУРНИР",13,GOLD)
		entry.add_child(tag)
		var heading:=row(entry,8)
		var title:=strong_label(CupCards._cup_title(ui,CupCards._cup_class_fund(reg)),23,WHITE,true)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		heading.add_child(title);CupCards._cup_art(heading,CupCards._cup_class_fund(reg),49.)
		CupCards._cup_chip(entry,CupCards._cup_status(ui,str(reg["status"])),CupCards._cup_status_color(str(reg["status"])))
		if not winner.is_empty():
			var victor:=row(entry,12)
			CupCards._cup_art(victor,200,52.)
			var identity:=column(victor,3)
			identity.add_child(label("Чемпион",15,GOLD))
			profile_link(ui,identity,winner,name_for(ui,winner),18,WHITE)
			# The registration owns the locked pool. A historical draw can
			# omit monetary fields; computing a prize from it invents a fallback.
			var earned:=fixed_label("$%d"%Aim.prize_for(reg,true),21,GOLD)
			earned.name="AimCupChampionPrize"
			victor.add_child(earned)
		if reg.get("status","")=="STARTED" and not data["preview"]:
			var stages:=Bracket._round_captions(ui,int(bracket.get("capacity",8)))
			var stage:=int(bracket.get("stage",-1))
			if stage>=0 and stage<stages.size(): CupCards._cup_info(entry,"Сейчас",stages[stage],ORANGE)
			if bracket.has("next_round_at"): CupCards._cup_info(entry,"Следующий результат",_cup_stamp(int(bracket["next_round_at"])))
		if reg["roster"].has("you") and reg["status"]=="FINISHED":
			var result:Dictionary=bracket if bracket.has("prize") else data["cup"]
			if str(result.get("id",""))==str(reg["id"]) and result.has("prize"):
				CupCards._cup_info(entry,"Твой приз","$%d"%int(result["prize"]),GREEN if int(result["prize"])>0 else MUTED)
		CupCards._cup_info(entry,"Плановый старт" if reg["status"]=="CANCELLED" else "Старт",_cup_stamp(int(reg["close"])))
		CupCards._cup_info(entry,"Участники","%d / %d"%[reg["roster"].size(),int(reg.capacity)])
		CupCards._cup_bar(entry,reg["roster"].size(),int(reg.capacity),GOLD,4)
	_cup_awards(side,reg)
	if not data["preview"]:
		var inspector:=column(side,0)
		inspector.name="AimMapSideDetail"
	_cup_my_form(ui,side)
	if not data["preview"]:
		var find_me:=action(side,"Мой матч",Callable(),false,false,35)
		find_me.name="AimSideMyMatch";find_me.disabled=not reg.roster.has("you")
		find_me.tooltip_text="Показать последний матч с твоим участием" if not find_me.disabled else "Нет матча в этом кубке"

# Only the public applications are visible before the draw. No slots
# from the invitation queue, synthetic names or projected matches.
static func _cup_lobby(ui,view:Control,reg:Dictionary,tabs:TabContainer,cols:int) -> void:
	var fund:=CupCards._cup_class_fund(reg)
	var ink:=CupCards._cup_ink(fund)
	var roster:Array=reg["roster"]
	var status:=str(reg["status"])
	var limit:=int(reg["capacity"])
	var close_time:=Calendar.clock_text(int(reg["close"])%1440)
	var headline:="Запись откроется в "+Calendar.clock_text(int(reg["open"])%1440)
	var caption:="Соперников определит жеребьёвка в "+close_time+"."
	var archive:=status in ["STARTED","FINISHED"]
	match status:
		"OPEN":
			headline="Жеребьёвка в "+close_time
			if roster.size()>=limit: caption="Все места заняты. Пары появятся после закрытия записи."
			elif roster.is_empty(): caption="Заявок пока нет. Пары появятся после закрытия записи."
			else: caption="Свободно мест: %d из %d. Пары появятся после закрытия записи."%[limit-roster.size(),limit]
		"CANCELLED":
			headline="Кубок отменён"
			caption="Для старта нужны хотя бы два участника." if int(reg.get("format_version",0))==Aim.EVENING_VERSION else "Не удалось собрать полный состав."
		"STARTED","FINISHED":
			headline="Сетка недоступна"
			caption="В архиве нет подтверждённых пар. Список участников сохранён."
	var lobby:=CupCards._cup_section(view,PANEL,18,14)
	lobby.name="AimCupBracket"
	var hero:=column(lobby,7)
	hero.name="AimCupLobby"
	var preview:=not roster.is_empty()
	if preview:
		var feature:=row(hero,18)
		CupCards._cup_art(feature,fund,84.)
		var copy:=column(feature,6)
		copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		copy.add_child(strong_label(headline,27,WHITE,true))
		copy.add_child(label(caption,17,MUTED,true))
		CupCards._cup_rule(lobby)
	else:
		var heading:=fixed_label(CupCards._cup_title(ui,fund)+"    /    "+str(reg["mode"]),17,ink)
		hero.add_child(heading)
	var grid:=GridContainer.new()
	grid.name="AimCupLobbyGrid"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.columns=cols if preview else 1
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	if preview:
		var legend:=row(lobby,10)
		var heading:=strong_label("Участники   ·   %d"%roster.size(),20,WHITE)
		heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		legend.add_child(heading)
		if roster.size()>cols*3:
			var all:=action(legend,"Весь список   →",func(): tabs.current_tab=1,false,false,34)
			all.custom_minimum_size.x=168
			all.size_flags_horizontal=Control.SIZE_SHRINK_END
		lobby.add_child(grid)
		# Always surface the player's real position, including late entries.
		var shown:=mini(roster.size(),cols*3)
		var own:=roster.find("you")
		for i in shown:
			var index:=own if i==shown-1 and own>=shown else i
			var id:=str(roster[index])
			if not id.is_empty(): Bracket._cup_entrant_card(ui,grid,id,index+1)
	else:
		hero.add_child(grid)
		var art:=CupCards._cup_art(grid,fund,235.,true)
		art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		hero.add_child(fixed_label(headline,29,WHITE))
		var note:=label(caption,18,MUTED,true)
		note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		hero.add_child(note)
	if not archive and status!="CANCELLED":
		_cup_schedule(lobby,reg,ink)

# Paging only rebuilds the visible participant rows, not the live tree,
# its inspector, or the whole platform. Keep positions scoped to an event.
static func _cup_entrants_page(ui,view:Control,reg:Dictionary,cols:int,destination:int) -> void:
	ui.set_meta("AimCupRosterEvent",str(reg["id"]))
	ui.set_meta("AimCupRosterPage",destination)
	for child in view.get_children():
		view.remove_child(child)
		child.queue_free()
	var viewport:=view.get_parent() as ScrollContainer
	if is_instance_valid(viewport): viewport.scroll_vertical=0
	_cup_roster(ui,view,reg,cols)

static func _cup_roster(ui,view:Control,reg:Dictionary,cols:int,tabs:TabContainer=null) -> void:
	var roster:Array=reg["roster"]
	var capacity:=int(reg["capacity"])
	var per_page:=cols*6
	var pages:=maxi(1,ceili(float(roster.size())/per_page))
	var same_event:=str(ui.get_meta("AimCupRosterEvent",""))==str(reg["id"])
	var current:=clampi(int(ui.get_meta("AimCupRosterPage",0)),0,pages-1) if same_event else 0
	var entrants:=CupCards._cup_section(view,PANEL,14,9)
	entrants.name="AimCupEntrants"
	var head:=row(entrants,10)
	var title:=strong_label("Участники   ·   %d / %d"%[roster.size(),capacity],21,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	if pages>1:
		var pager:=row(head,8)
		pager.size_flags_horizontal=Control.SIZE_SHRINK_END
		var own:=roster.find("you")
		if own>=0 and own/per_page!=current:
			var locate:=action(pager,"Найти себя",_cup_entrants_page.bind(ui,view,reg,cols,own/per_page),false,false,33)
			locate.custom_minimum_size.x=125
		for delta in [-1,1]:
			var destination:=current+int(delta)
			var button:=action(pager,"‹" if delta<0 else "›",_cup_entrants_page.bind(ui,view,reg,cols,destination),false,false,33)
			button.custom_minimum_size.x=44
			button.disabled=destination<0 or destination>=pages
			button.tooltip_text="Предыдущая страница" if delta<0 else "Следующая страница"
			if delta<0: pager.add_child(fixed_label("%d / %d"%[current+1,pages],16,WHITE,66))
	CupCards._cup_bar(entrants,roster.size(),capacity,CupCards._cup_ink(CupCards._cup_class_fund(reg)))
	var grid:=GridContainer.new()
	grid.name="AimCupEntrantsGrid"
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.columns=cols
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",8)
	entrants.add_child(grid)
	if roster.is_empty():
		var note:="Запись откроется "+_cup_stamp(int(reg["open"]))+"." if reg["status"]=="PENDING" else "Никто не записался."
		entrants.add_child(label(note,18,MUTED,true))
		return
	# Do not create a second set of player portraits just to hide a tab.
	var populate:=func():
		if not is_instance_valid(grid) or grid.get_child_count()!=0: return
		for index in range(current*per_page,mini(roster.size(),(current+1)*per_page)):
			var id:=str(roster[index])
			if not id.is_empty(): Bracket._cup_entrant_card(ui,grid,id,index+1)
	if is_instance_valid(tabs) and tabs.current_tab!=1:
		tabs.tab_changed.connect(func(tab:int):
			if tab==1: populate.call())
	else:
		populate.call()
	entrants.add_child(label("Номер в списке не определяет место в сетке. Наведи курсор на процент побед, чтобы увидеть статистику по дисциплинам.",15,MUTED,true))

static func _cup_rules(ui,view:Control,data:Dictionary) -> void:
	var reg:Dictionary=data["reg"]
	var cup:Dictionary=data["cup"]
	var modern:=int(reg.get("format_version",0))==Aim.EVENING_VERSION
	var fee:=Aim.entry_fee(reg)
	var info:=CupCards._cup_section(view,PANEL,16,10)
	info.add_child(strong_label("Условия участия",22,WHITE))
	CupCards._cup_info(info,"Категория",_cup_limit(reg))
	CupCards._cup_info(info,"Необходимые дуэли AIM","5")
	CupCards._cup_info(info,"Вступительный взнос","$%d"%fee if fee>0 else "Бесплатно",ORANGE if fee>0 else GREEN)
	CupCards._cup_info(info,"Открытие записи",_cup_stamp(int(reg["open"])))
	CupCards._cup_info(info,"Закрытие и старт",_cup_stamp(int(reg["close"])))
	if reg.has("deadline_stamp"): CupCards._cup_info(info,"Явка до" if modern else "Нужно успеть до",_cup_stamp(int(reg["deadline_stamp"])))
	if int(reg.get("interest_version",0))>=6 or (modern and reg["status"]=="PENDING"):
		info.add_child(label("Дедлайн действует на выход к первой игре. Начатую карту можно доиграть. На выход к следующей карте даётся %d мин после завершения раунда."%Aim.NEXT_MAP_WINDOW,16,MUTED,true))
	CupCards._cup_rule(info)
	info.add_child(strong_label("Как проходит кубок",21,WHITE))
	info.add_child(label("До финала играют одну карту (BO1). В финале нужно выиграть две карты из трёх (BO3). Кубковые дуэли не меняют AIM Elo.",17,WHITE,true))
	if modern:
		info.add_child(label("Для старта нужны минимум два игрока. Размер сетки зависит от числа заявок. Если соперника нет, игрок проходит дальше без сыгранной карты.",16,MUTED,true))
		info.add_child(label("Игроки решают, участвовать ли, с учётом занятости, дохода, фонда, взноса, знакомых соперников и прошлых результатов.",16,MUTED,true))
	else:
		info.add_child(label("Для этого формата нужен полный состав. Жеребьёвка проходит после закрытия записи.",16,MUTED,true))
	if fee>0:
		CupCards._cup_rule(info)
		info.add_child(strong_label("Взносы и выплаты",21,WHITE))
		info.add_child(label("Взнос списывается при записи и возвращается при отмене кубка или выходе до старта.",16,MUTED,true))
		if Aim.pooled_prizes(reg):
			CupCards._cup_info(info,"Собрано взносов","$%d"%Aim.collected_fees(reg),GREEN)
			CupCards._cup_info(info,"Максимальный фонд","$%d"%(int(reg["capacity"])*fee))
			info.add_child(label("Все взносы идут в призовой фонд. Финалист получает 20% с округлением вниз, чемпион забирает остаток.",16,MUTED,true))
	if not data["active"] and data["preview"] and not str(cup.get("champion","")).is_empty():
		var previous:=CupCards._cup_section(view,PANEL,18,10)
		previous.add_child(strong_label("Твой последний кубок",19,WHITE))
		profile_line(ui,previous,"Чемпион",str(cup["champion"]),GREEN)
		CupCards._cup_info(previous,"Твой приз","$%d"%int(cup.get("prize",0)))

# Group by actual scheduled start, not array order: yesterday's brackets
# may still be running, and a legacy event can occupy an additional date.
static func _cup_cards(ui,page:Control,data:Dictionary) -> void:
	var reg:Dictionary=data["reg"]
	var selected_day:=floori(float(reg["close"])/1440.0)+1
	var groups:Dictionary={}
	for event in data["events"]:
		var day:=floori(float(event["close"])/1440.0)+1
		if not groups.has(day): groups[day]=[]
		groups[day].append(event)
	if groups.size()>1:
		var dates:=HFlowContainer.new()
		dates.name="AimCupDates"
		dates.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		dates.add_theme_constant_override("h_separation",8)
		page.add_child(dates)
		var days:=groups.keys()
		days.sort()
		days.reverse()
		for day in days:
			var events:Array=groups[day]
			var pick:Dictionary=events[0]
			for event in events:
				if event["roster"].has("you"):
					pick=event
					break
				if CupCards._cup_class_fund(event)==CupCards._cup_class_fund(reg): pick=event
			var caption:=Calendar.date_text(int(day))
			if int(day)==int(ui.career.get("day",1)): caption="Сегодня  ·  "+caption
			var selected:bool=int(day)==selected_day
			var tab:=action(dates,caption,Callable(ui,"_aim_pick_cup").bind(str(pick["id"])),false,selected,35)
			style_tab(tab,selected)
			tab.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
			tab.custom_minimum_size.x=ceilf(BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,UISizes.TextReadability.CONTROL_TEXT).x)+32.
			tab.disabled=selected or ui.match_busy or ui.activity_busy
			if selected: tab.add_theme_color_override("font_disabled_color",ORANGE)
	var cards:=HFlowContainer.new()
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation",10)
	cards.add_theme_constant_override("v_separation",8)
	page.add_child(cards)
	for event in groups[selected_day]:
		CupCards._cup_card(ui,cards,event,str(event["id"])==str(reg["id"]),int(data["now"]))

static func _draw_cups(ui,page:Control,data:Dictionary,old_frame:Control=null) -> void:
	var reg:Dictionary=data["reg"]
	var bracket:Dictionary=data["bracket"]
	# Cup selection is locked during play. Give the open draw, roster and
	# rules the whole secondary view instead of a wall of disabled tiles.
	if not (ui.activity_busy and ui.activity_name=="AIM_DUEL"):
		_cup_cards(ui,page,data)
	var width:=float(ui.page_scroll.size.x)
	var win:=ui.get_window() as Window
	var physical:=width*minf(1.,float(win.size.x)/maxf(1.0,ui.get_viewport_rect().size.x)) if is_instance_valid(win) else width
	var wide:=width>=1240. and physical>=1030.
	var content:Control=row(page,10) if wide else column(page)
	var body:=column(content,5)
	body.size_flags_stretch_ratio=2.75
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var titles:=["Сетка","Участники  ·  %d"%reg["roster"].size(),"Правила"]
	if not wide: titles.append("Регистрация" if reg["status"] in ["PENDING","OPEN"] else ("Играть" if data["active"] else "Итоги"))
	var header:=HFlowContainer.new()
	header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("h_separation",14)
	header.add_theme_constant_override("v_separation",4)
	body.add_child(header)
	var copy:=column(header,2)
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.add_child(strong_label("%s  /  %s"%[CupCards._cup_title(ui,CupCards._cup_class_fund(reg)).to_upper(),reg.mode],13,ORANGE))
	copy.custom_minimum_size.x=292
	copy.add_child(strong_label("Турнирная сетка",39,WHITE))
	var buttons:=HBoxContainer.new()
	buttons.add_theme_constant_override("separation",5)
	buttons.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	header.add_child(buttons)
	var views:=ViewportFit.tabs(ui,body,"AimCupView",titles,false)
	var tabs:=body.get_node("AimCupViewViews") as TabContainer
	tabs.tabs_visible=false
	var group:=ButtonGroup.new()
	for i in range(titles.size()):
		var b:=action(buttons,str(titles[i]),func():tabs.current_tab=i,false,false,38)
		b.toggle_mode=true;b.button_group=group;b.set_pressed_no_signal(i==tabs.current_tab)
		b.name="AimCupSection%d"%i
		b.custom_minimum_size.x=maxf(96.,BOLD.get_string_size(str(titles[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+30.)
		b.add_theme_stylebox_override("pressed",CupCards._cup_skin(ALT,10,5,5,LINE.lightened(.1)))
		tabs.tab_changed.connect(func(tab:int):b.set_pressed_no_signal(tab==i))
	var bracket_view:Control=views[0]
	var side:Control
	if wide:
		side=ViewportFit.scroller(content)
		var side_scroll:=side.get_parent() as ScrollContainer
		side_scroll.custom_minimum_size.x=334
		side_scroll.size_flags_stretch_ratio=1.0
	else:
		side=views[3]
	ViewportFit.attach(ui,content)
	var cols:=2 if width>=(1640. if wide else 1190.) else 1
	_cup_sidebar(ui,side,data)
	if data["preview"]:
		if is_instance_valid(old_frame): old_frame.queue_free()
		_cup_lobby(ui,bracket_view,reg,tabs,cols)
	else:
		var map:TournamentMap
		if is_instance_valid(old_frame):
			bracket_view.add_child(old_frame)
			map=old_frame.get_node("AimCupBracket") as TournamentMap
		else:
			var frame:=PanelContainer.new()
			frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			frame.add_theme_stylebox_override("panel",CupCards._cup_skin(PANEL,10,10,7,LINE))
			bracket_view.add_child(frame)
			map=TournamentMap.new()
			frame.add_child(map)
		var detail:=side.find_child("AimMapSideDetail",true,false) as VBoxContainer if wide else null
		var jump:=side.find_child("AimSideMyMatch",true,false) as Button
		map.bind(ui,bracket,detail,jump if wide else null)
		if not wide and is_instance_valid(jump):
			jump.pressed.connect(func():tabs.current_tab=0;map._go_mine())
	_cup_roster(ui,views[1],reg,cols,tabs)
	_cup_rules(ui,views[2],data)
