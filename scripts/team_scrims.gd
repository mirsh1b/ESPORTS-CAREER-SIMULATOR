extends RefCounted

const Slots=preload("res://scripts/scrim_slots.gd")
const Data=preload("res://scripts/game_data.gd")
const Team = preload("res://scripts/team_life.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

static func key(c: Dictionary) -> String:
	var deal: Dictionary=c.get("pro_career",{}).get("contract",{})
	if deal.is_empty():
		var a: Dictionary=c.get("pro_career",{}).get("amateur",{})
		if a.is_empty() or a.get("archived",false): return ""
	elif int(c.day)<int(deal.get("start",1)) or int(c.day)>=int(deal.get("end",0)):
		return ""
	return Team.own_key(c)

static func reason(c: Dictionary) -> String:
	if key(c).is_empty(): return "Сначала вступи в команду."
	if int(c.pro_career.get("bench_since",0))>0: return "Сейчас ты в запасе."
	var blocked:=Calendar.reason(c,"TEAM SCRIM")
	if blocked.is_empty(): return ""
	return str({
		"Injured. Rest or advance time to recover.":"Ты травмирован. Дождись восстановления.",
		"Finish the current activity first.":"Заверши текущую активность.",
		"Not enough time today. Rest or advance to morning.":"На карту уже не хватит времени. Возвращайся утром.",
		"Not enough energy. Take a break or sleep.":"Мало энергии. Отдохни или поспи.",
		"Reserve energy for the next team practice.":"Оставь энергию на сбор команды.",
		"Too tired to play or train. Rest or sleep.":"Слишком высокая усталость. Отдохни или поспи."
	}.get(blocked,blocked))

static func _entry(c: Dictionary,tag: String,tier: String,human: bool,context: Dictionary,minute: int,day: int=0) -> Dictionary:
	if day<=0: day=int(c.day)
	var lineup: Array
	if tier=="AMATEUR":
		var roster: Array=["you"]+c.pro_career.amateur.roster if human else c.living_world.mixes[tag].roster
		if human:
			var chosen:=Team.AmateurPlan.select(c,Team.AmateurPlan.raw_team(c,tag,roster),day,minute,Slots.LENGTH)
			return chosen if chosen.ids.size()==5 and "you" in chosen.ids else {}
		lineup=load("res://scripts/amateur_circuit.gd").lineup(c,{"key":tag,"roster":roster},day,false)
	else:
		lineup=load("res://scripts/club_market.gd").lineup(c,tag,human,Callable(),context,true)
	return Team.entry(c,tag,tier,lineup,day,minute)

static func reconcile(c: Dictionary) -> void:
	Calendar.state(c)
	Team.state(c)
	Team.migrate_invitations(c)
	Slots.reconcile(c,key(c))

static func upcoming(c: Dictionary) -> Array:
	var result: Array=[]
	var club:=key(c)
	for day in range(int(c.day),int(c.day)+Slots.DAYS):
		for slot in Slots.on_day(c,day):
			if slot.club==club: result.append(slot)
	return result

static func invitations(c: Dictionary) -> Array:
	var result: Array=[]
	var plan: Dictionary=c.get("team_life",{}).get("plan",{})
	for offer in plan.get("invites",[]):
		if offer.club!=key(c) or offer.day!=c.day or offer.start<int(c.calendar.minute)+15: continue
		if not home_day_reason(c,offer.club,offer.day).is_empty(): continue
		if not Slots.day_reason(c,offer.day,offer.get("teams",[])).is_empty(): continue
		if not offer.get("answered",false) and not Slots.reserved(c,"you",offer.day,offer.start,false):
			result.append(offer)
	return result

static func opponents(c: Dictionary,day: int) -> Array:
	var tag:=key(c)
	if tag.is_empty(): return []
	var pro: bool=not c.pro_career.contract.is_empty()
	var pool: Dictionary=c.club_market.clubs if pro else c.get("living_world",{}).get("mixes",{})
	if pro and not pool.has(tag): return []
	var result: Array=[]
	for id in pool:
		var b: Dictionary=pool[id]
		if id==tag or b.get("roster",[]).size()<5: continue
		if pro and pool[tag].tier!=b.tier: continue
		if not pro and b.roster.size()!=5: continue
		result.append({"tag":id,"name":Data.club_display_name(id) if pro else b.get("name",id),
			"tier":["T3","T2","T1"][int(b.tier)] if pro else "Любители",
			"order":("%s/%s/%d"%[tag,id,day]).hash()})
	if not pro:
		for id in c.get("club_market",{}).get("clubs",{}):
			var club: Dictionary=c.club_market.clubs[id]
			if int(club.tier)!=0 or club.roster.size()<5: continue
			result.append({"tag":id,"name":Data.club_display_name(id),"tier":"T3","order":("%s/%s/%d"%[tag,id,day]).hash()})
	result.sort_custom(func(a,b):return a.order<b.order)
	return result

static func _answer(slot: Dictionary,c: Dictionary) -> String:
	# Stable decisions for the same proposal, even after reloading the career.
	# Avoid repeating yesterday's matchup and respect the other captain's map pool.
	var recent:=upcoming(c).any(func(other):return other.rival==slot.rival and absi(other.day-slot.day)<=1)
	var missed:=0
	for event in c.team_life.get("scrim_log",[]):
		if event.club!=slot.club or event.day<slot.day-7: continue
		if event.rival==slot.rival and event.state=="PLAYED" and absi(event.day-slot.day)<=1:
			recent=true
		if event.state=="MISSED" and event.rival==slot.rival and event.get("confirmed_miss",false) and event.day<=slot.day:
			missed+=1
	var veto:=posmod(("%s/%d"%[slot.rival,Team.Dates.week(slot.day)]).hash(),Team.Attr.MAPS.size())
	if slot.map==Team.Attr.MAPS[veto]: return "Соперник не тренирует эту карту на этой неделе."
	var roll:=posmod(("%s/%s/%d/%d"%[slot.club,slot.rival,slot.day,slot.start/120]).hash(),100)
	if recent and roll<70: return "Соперник хочет сыграть с другой командой."
	if missed>0 and roll<mini(65,20+15*missed): return "После прошлых неявок соперник выбрал другую команду."
	if roll<20: return "Капитан отклонил время. Предложи другой тренировочный блок."
	return ""

# The time picker can explain known calendar conflicts before a request.
# Captain preferences and individual calendars are evaluated on submission.
static func home_day_reason(c: Dictionary,tag: String,day: int) -> String:
	var ids: Array=["you"]
	if not c.pro_career.contract.is_empty():
		if Slots.official(c,tag,day): return "В день официального матча команда не играет праки."
		if c.has("streamers_battle") or not c.get("aim_hub",{}).get("daily_cups",[]).is_empty():
			var market=load("res://scripts/club_market.gd")
			for member in market.lineup(c,tag,true,Callable(),market.lineup_context(c,true),true):
				if member.id!="you": ids.append(member.id)
	else:
		ids.append_array(c.pro_career.get("amateur",{}).get("roster",[]))
	return Slots.participant_reason(c,day,ids)

static func time_options(c: Dictionary,day: int) -> Dictionary:
	var tag:=key(c)
	var sessions:=Team.day_sessions(c,tag,day)
	var deal: Dictionary=c.pro_career.contract
	var blocked:=home_day_reason(c,tag,day)
	var full:=Slots.daily_count(c,tag,day)>=Slots.STARTS.size()
	var options: Dictionary={}
	for at in range(600,1261,30):
		var why:=""
		if day==c.day and at<int(c.calendar.minute)+Slots.LEAD: why="Нужно минимум 90 минут до старта."
		elif not deal.is_empty() and day>=int(deal.end): why="Контракт заканчивается до этой даты."
		elif int(c.pro_career.get("bench_since",0))>0: why="Сейчас ты в запасе."
		elif Team.Injuries.blocked(c,day): why="Сначала восстановись после травмы."
		elif full: why="Четыре карты уже согласованы."
		elif not blocked.is_empty(): why=blocked
		elif Slots.conflicts(c,day,[{"key":tag,"ids":["you"]}],at,Slots.LENGTH,true): why="Пересечение с другим праком."
		else:
			for session in sessions:
				if session.get("done",false): continue
				var minute:=int(session.get("start",Team.TIME))
				if minute<at+Slots.LENGTH+30 and minute+int(session.get("duration",100))>at-30:
					why="У команды уже назначен сбор."
					break
		options[at]=why
	return options

static func _conflict(c: Dictionary,team: Dictionary,day: int,start: int) -> String:
	var activity=load("res://scripts/npc_activity.gd")
	var blocked:=Slots.day_reason(c,day,[team])
	if not blocked.is_empty(): return blocked
	var end:=start+Slots.LENGTH
	var planned:=0
	for session in Team.day_sessions(c,team.key,day):
		if session.kind=="SCRIM": planned+=1
		if session.get("done",false): continue
		var minute:=int(session.get("start",Team.TIME))
		if minute<end+30 and minute+int(session.get("duration",100))>start-30: return "У команды уже назначен сбор."
	if planned>=Slots.STARTS.size(): return "У команды уже четыре прака на этот день."
	for id in team.ids:
		var person: Dictionary=c if id=="you" else Team.A.owner(c,id)
		if person.is_empty(): return "Состав изменился."
		# Queue buffers must not block a previous map in the same practice block.
		for span in Team.session_spans(c,id,day,true):
			if span.x<end and span.y>start: return "У игрока уже назначен сбор."
		for block in activity.Fixtures._pending_blocks(c,person,day,true):
			if block.span.x>=end or block.span.y<=start: continue
			if block.kind in ["TEAM MATCH DAY","IN TOURNAMENT"]: return "Время зарезервировано под официальный матч."
			return "В расписании игрока уже есть занятие."
		if activity.cup_overlaps(person,day,start,Slots.LENGTH): return "Игрок участвует в кубке AIM."
		if id=="you": continue
		if day>int(c.day) and activity.sleep_window(person,day).y>=start:
			return "Не все игроки успеют к утреннему сбору."
		if team.tier=="AMATEUR" and activity.personal_day_off(person,day):
			return "У одного из игроков выходной."
		for at in range(start,end,15):
			if not activity.work_status(person,day,at).is_empty() or not Team.LifeTime.status(person,day,at).is_empty():
				return "Игрок не может освободить весь блок."
	return ""

static func _reject(message: String) -> Dictionary:
	return {"ok":false,"message":message}

static func request(c: Dictionary,rival: String,day: int,start: int,map_name: String,invitation: bool=false) -> Dictionary:
	reconcile(c)
	if load("res://scripts/scrim_captain.gd").identity(c)!="you":
		return _reject("Соперника и время выбирает капитан команды.")
	return _request(c,rival,day,start,map_name,invitation,"you",{})

static func _request(c: Dictionary,rival: String,day: int,start: int,map_name: String,invitation: bool,leader: String,context: Dictionary) -> Dictionary:
	var tag:=key(c)
	if tag.is_empty() or int(c.pro_career.get("bench_since",0))>0: return _reject("Нужно место в основной пятёрке.")
	var offer: Dictionary={}
	if invitation:
		for row in invitations(c):
			if row.rival==rival and row.start==start and row.map==map_name and row.day==day: offer=row
		if offer.is_empty(): return _reject("Приглашение уже недоступно.")
	var lead:=15 if invitation else Slots.LEAD
	if day<c.day or day>=c.day+Slots.DAYS or (day==c.day and start<int(c.calendar.minute)+lead):
		return _reject("До начала нужно не менее %d мин."%lead)
	if start<600 or start>1260 or start%15!=0 or map_name not in Team.Attr.MAPS:
		return _reject("Выбери карту и время с 10:00 до 21:00.")
	var deal: Dictionary=c.pro_career.contract
	var pro:=not deal.is_empty()
	if pro and day>=int(deal.end): return _reject("Контракт заканчивается до этого прака.")
	if Team.Injuries.blocked(c,day): return _reject("Сначала восстановись после травмы.")
	var blocked:=home_day_reason(c,tag,day)
	if not blocked.is_empty(): return _reject(blocked)
	if Slots.daily_count(c,tag,day)>=Slots.STARTS.size(): return _reject("Уже согласованы четыре карты на этот день.")
	if Slots.conflicts(c,day,[{"key":tag,"ids":["you"]}],start,Slots.LENGTH,true):
		return _reject("Оставь время на отдых между праками.")
	if pro and context.is_empty(): context=load("res://scripts/club_market.gd").lineup_context(c,true)
	var pool: Dictionary=context.clubs if pro else c.get("living_world",{}).get("mixes",{})
	var challenge: bool=not pro and not pool.has(rival) and int(c.get("club_market",{}).get("clubs",{}).get(rival,{}).get("tier",-1))==0
	if rival==tag or (not pool.has(rival) and not challenge) or (pro and (not pool.has(tag) or pool[rival].tier!=pool[tag].tier)):
		return _reject("Соперник больше не доступен в твоём дивизионе.")
	var tier: String=["T3","T2","T1"][int(pool[tag].tier)] if pro else "AMATEUR"
	var slot:={"id":"%s/%s/%d/%d/%s"%[tag,rival,day,start,map_name],"club":tag,"rival":rival,
		"name":Data.club_display_name(rival) if pro or challenge else pool[rival].get("name",rival),
		"day":day,"start":start,"duration":Slots.LENGTH,"kind":"SCRIM","focus":"SCRIM",
		"booked":true,"captain_id":leader,"map":map_name,"teams":[],"incoming":invitation}
	for side in 2:
		var side_tier: String="T3" if challenge and side==1 else tier
		if challenge and side==1: context=load("res://scripts/club_market.gd").lineup_context(c,true)
		var t:=_entry(c,tag if side==0 else rival,side_tier,side==0,context,start,day)
		if pro and not t.is_empty():
			var with_guest:=Team.Tryouts.visiting(c,t,day)
			if with_guest.has("trial_id") and not Team.guest_resting(c,with_guest,day) and _conflict(c,with_guest,day,start).is_empty():
				# Reserve the displaced starter, but never trust a saved lineup
				# as proof that the player is still contracted and available.
				if _conflict(c,t,day,start).is_empty():
					with_guest["backup_id"]=t.ids[with_guest.ids.find(with_guest.trial_id)]
				t=with_guest
				t.erase("fallback")
		var refusal:="Нет свободной пятёрки на это время." if t.is_empty() else _conflict(c,t,day,start)
		if not refusal.is_empty():
			if side==0: return _reject("Твоя команда · "+refusal)
			return _reject(slot.name+" · "+refusal)
		if side==0:
			if "you" not in t.ids: return _reject("Ты не в стартовой пятёрке.")
			t.ids.erase("you")
			t.ids.push_front("you")
		elif t.ids.any(func(id):return id in slot.teams[0].ids): return _reject("Составы пересекаются.")
		slot.teams.append(t)
	var answer:="" if invitation else _answer(slot,c)
	if not answer.is_empty():
		var log: Array=c.team_life.get("scrim_log",[])
		if not log.any(func(e):return e.id==slot.id and e.state=="DECLINED"):
			Slots.log_event(c,slot,"DECLINED",answer)
		return _reject(slot.name+" · "+answer)
	if invitation: offer["answered"]=true
	Slots.add(c,slot)
	Slots.log_event(c,slot,"BOOKED","Договорились о карте")
	return {"ok":true,"slot":slot,"message":"Прак согласован. В момент старта подтверди участие."}

static func cancel(c: Dictionary,id: String) -> bool:
	if load("res://scripts/scrim_captain.gd").identity(c)!="you": return false
	for slot in upcoming(c):
		if slot.id!=id: continue
		var late: bool=slot.day==c.day and int(slot.start)-int(c.calendar.minute)<30
		Slots.close(c,slot,"MISSED" if late else "CANCEL","Поздняя отмена" if late else "Отменено заранее",late)
		return true
	return false

static func _contracted(c: Dictionary,club: Dictionary,tag: String,id: String) -> bool:
	if not club.get("roster",[]).any(func(row):return row.id==id): return false
	return Team.A.owner(c,id).get("career_life",{}).get("club")==tag

# Use the same five for calendar cancellations, check-in (including a busy
# player) and the actual match. Older saves have a trial_id but no backup_id.
static func booking_reason(c: Dictionary,slot: Dictionary,check_in: bool=false) -> String:
	var live: Array=load("res://scripts/faceit_world.gd").live_ids(c) if check_in else []
	for side in slot.teams.size():
		var team: Dictionary=slot.teams[side]
		if team.get("tier","AMATEUR")=="AMATEUR": continue
		var club: Dictionary=c.get("club_market",{}).get("clubs",{}).get(team.key,{})
		if team.has("backup_id") and not _contracted(c,club,team.key,team.backup_id):
			team.erase("backup_id")
		for id in team.ids:
			if id=="you": continue
			var guest: bool=id==team.get("trial_id")
			if _contracted(c,club,team.key,id):
				if guest:
					# The club signed its candidate after the booking.
					for field in ["trial_id","issued","backup_id","fallback"]: team.erase(field)
				continue
			if guest:
				var valid:=Team.Tryouts.valid(c,team,slot.day) and not Team.guest_resting(c,team,slot.day) and Slots.participant_reason(c,slot.day,[id]).is_empty()
				if valid and check_in:
					var probe:=team.duplicate(false)
					probe.ids=[id]
					valid=Team.lineup(c,probe,slot.day,live,slot.start).size()==1
				if valid: continue
			elif not club.has("roster"): continue
			var cover:=Team._cover(c,team,id,slot.day,slot.start,Slots.LENGTH,live,slot,not check_in)
			if cover.is_empty():
				# A vacancy today need not still exist at check-in.
				if not check_in: continue
				var tag: String="нас" if side==0 else slot.name
				return "У %s нет свободной замены для игрока на просмотре."%tag if guest else "У %s изменился состав. Не удалось собрать пятёрку."%tag
			team=cover
			slot.teams[side]=team
	return Slots.day_reason(c,slot.day,slot.teams,slot)

static func ready(c: Dictionary,slot: Dictionary) -> String:
	if key(c)!=slot.club: return "Ты больше не в этой команде."
	var blocked:=booking_reason(c,slot,true)
	if blocked.is_empty(): blocked=reason(c)
	if not blocked.is_empty(): return blocked
	var live: Array=load("res://scripts/faceit_world.gd").live_ids(c)
	for i in slot.teams.size():
		var team: Dictionary=slot.teams[i]
		if team.tier=="AMATEUR" and "you" in team.ids:
			var ready_team:=Team.AmateurPlan.select(c,team,c.day,slot.start,Slots.LENGTH,live,true)
			if ready_team.ids.size()!=5 or "you" not in ready_team.ids:
				var missing:=Team.AmateurPlan.reason(c,ready_team)
				if missing.is_empty():
					if "you" not in ready_team.ids: return "Ты не попал в пятёрку на эту карту."
					return Slots.Notice.lineup(slot,true,{},ready_team.ids.size())
				return "Не получается собрать нашу пятёрку. %s."%missing
			team=ready_team
			slot.teams[i]=team
		var failure: Dictionary={}
		var players:=Team.lineup(c,team,c.day,live,slot.start,failure)
		if players.size()!=5:
			return Slots.Notice.lineup(slot,i==0,failure,players.size())
	return ""

static func prepare(c: Dictionary,id: String) -> Dictionary:
	var day:=int(c.day)
	var minute:=int(c.calendar.minute)
	var slot:=Slots.next(c,day,minute)
	if slot.is_empty() or slot.id!=id or slot.start!=minute or slot.club!=key(c): return {}
	if not booking_reason(c,slot,true).is_empty(): return {}
	var home: Dictionary=slot.teams[0]
	var away: Dictionary=slot.teams[1]
	var live: Array=load("res://scripts/faceit_world.gd").live_ids(c)
	var ours:=Team.lineup(c,home,day,live,minute)
	var theirs:=Team.lineup(c,away,day,live,minute)
	if ours.size()!=5 or theirs.size()!=5: return {}
	Team.recover_lineups(c,[ours,theirs],day,minute)
	var market=load("res://scripts/club_market.gd")
	var amateur=load("res://scripts/amateur_circuit.gd")
	var map_name:=str(slot.map)
	var tag:=str(slot.club)
	var rival:=str(slot.rival)
	var tier:=str(home.tier)
	var pro:=tier!="AMATEUR"
	var lobby:={"ours":ours,"theirs":theirs,"our_avg":amateur.average(ours),"enemy_avg":amateur.average(theirs),"chemistry_official":true}
	if pro: lobby["pro_tier"]=tier
	market.prepare_lobby(lobby,map_name)
	Team.Chemistry.freeze(c,lobby,day)
	Team.AmateurPlan.tactics(c,lobby,[home,away],map_name)
	var sim=load("res://scripts/match_simulator.gd").new()
	var result: Dictionary=sim.start_match(c,map_name,-1,lobby)
	var a:={"tag":tag,"name":Team.team_snapshot(c,home).name}
	var b:={"tag":rival,"name":Team.team_snapshot(c,away).name}
	result["team_meta"]={"0":a,"1":b}
	return {"simulator":sim,"scrim":true,"booking":slot.id,"teams":[home,away],"ours":a,"theirs":b,
		"own_players":ours,"enemy_players":theirs,"trial_match":false,"tag":tag,"tier":tier,
		"opponent":b.name,"map":map_name,"day":day,"minute":minute,"participant_ids":home.ids+away.ids}

static func finish(c: Dictionary,session: Dictionary) -> bool:
	if session.get("_settled",false) or not session.get("scrim",false) or not session.simulator.finished: return false
	if key(c)!=session.tag or c.day!=session.day: return false
	var slot:=Slots.next(c,c.day,session.minute)
	if slot.get("id")!=session.get("booking") or slot.start!=session.minute: return false
	var result: Dictionary=session.simulator.result
	if result.scoreboard.size()!=10 or not result.scoreboard.any(func(row):return row.id=="you" and row.team==0): return false
	var duration:=Team.LifeTime.map_minutes(result.rounds.size())
	load("res://scripts/npc_activity.gd").reserve_roster(c,result.scoreboard,c.day,session.minute,duration,"TEAM PRACTICE",true)
	result["start_minute"]=session.minute
	Team._settle_scrim(c,session.teams,result,result.rounds.size(),c.day)
	session["duration"]=duration
	session["_settled"]=true
	Slots.close(c,slot,"PLAYED","%d : %d"%[result.our_score,result.enemy_score])
	return true

# The existing cooperative calendar owns time, including the live match.
# Never enter a second clock step or save a half-settled match from the popup.
static func arrive(c: Dictionary,slot: Dictionary,prompt: Callable,busy: bool) -> void:
	if slot.club!=key(c):
		Slots.close(c,slot,"CANCEL","Ты сменил команду и больше не играешь за этот состав.")
		return
	var blocked:=booking_reason(c,slot,c.calendar.minute>=slot.start)
	if not blocked.is_empty():
		Slots.close(c,slot,"CANCEL",blocked)
		return
	if c.calendar.minute<slot.start:
		if prompt.is_valid() and not busy:
			var warning:="" if int(c.calendar.energy)>=Calendar.MATCH_ENERGY and float(Team.Form.ensure(c).fatigue)<48.0 else "До начала лучше отдохнуть. Проверь энергию и усталость."
			await prompt.call("REMINDER",slot,warning,null)
		return
	# A simultaneous opponent failure is a cancellation even when the
	# player is busy. A stale booking alone is not proof of a no-show.
	if busy and slot.teams.size()==2:
		var rival: Dictionary=slot.teams[1]
		var live: Array=load("res://scripts/faceit_world.gd").live_ids(c)
		var failure: Dictionary={}
		var lineup:=Team.lineup(c,rival,c.day,live,slot.start,failure)
		if lineup.size()!=5:
			Slots.close(c,slot,"CANCEL",Slots.Notice.lineup(slot,false,failure,lineup.size()))
			return
	var why:=Slots.Notice.missed(slot,true) if busy else ready(c,slot)
	var joined:=false
	if prompt.is_valid():
		joined=await prompt.call("CHECKIN",slot,why,null)
	if not why.is_empty() or not joined:
		var missed:=busy or why.is_empty()
		Slots.close(c,slot,"MISSED" if missed else "CANCEL",why if not why.is_empty() else Slots.Notice.missed(slot,false),missed)
		return
	var action=load("res://scripts/career/match_action.gd").new()
	if action.execute(c,"scrim",slot.id)!=action.Outcome.LIVE:
		var latest:=ready(c,slot)
		Slots.close(c,slot,"CANCEL",latest if not latest.is_empty() else "Не удалось запустить карту после подтверждения участия.")
		return
	var start:=Calendar.stamp(c)
	await prompt.call("LIVE",slot,"",action)
	while not action.finished(): action.play_round()
	if action.settle_live():
		var r: Dictionary=action.session.simulator.result
		Calendar.record(c,"TEAM SCRIM",start,"%s · %s · %d:%d"%[slot.name,slot.map,r.our_score,r.enemy_score],Team.LifeTime.latest_end(c))
