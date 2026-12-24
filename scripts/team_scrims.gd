extends RefCounted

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

static func _entry(c: Dictionary,tag: String,tier: String,human: bool,context: Dictionary,minute: int) -> Dictionary:
	var lineup: Array
	if tier=="AMATEUR":
		var roster: Array=["you"]+c.pro_career.amateur.roster if human else c.living_world.mixes[tag].roster
		lineup=load("res://scripts/amateur_circuit.gd").lineup(c,{"key":"player" if human else tag,"roster":roster},c.day,false)
	else:
		lineup=load("res://scripts/club_market.gd").lineup(c,tag,human,Callable(),context,true)
	return Team.entry(c,tag,tier,lineup,c.day,minute)

static func prepare(c: Dictionary,map_name: String) -> Dictionary:
	var tag:=key(c)
	if tag.is_empty() or map_name not in Team.Attr.MAPS: return {}
	var day:=int(c.day)
	var minute:=int(Calendar.state(c).minute)
	var market=load("res://scripts/club_market.gd")
	var amateur=load("res://scripts/amateur_circuit.gd")
	var pro: bool=not c.pro_career.contract.is_empty()
	var context: Dictionary=market.lineup_context(c) if pro else {}
	var pool: Dictionary=context.clubs if pro else c.get("living_world",{}).get("mixes",{})
	if pro and not pool.has(tag): return {}
	var tier: String=["T3","T2","T1"][int(pool[tag].tier)] if pro else "AMATEUR"
	var live: Array=load("res://scripts/faceit_world.gd").live_ids(c)
	var home:=_entry(c,tag,tier,true,context,minute)
	if home.is_empty() or "you" not in home.ids: return {}
	home.ids.erase("you")
	home.ids.push_front("you")
	if pro: home=Team.Tryouts.visiting(c,home,day)
	var ours:=Team.lineup(c,home,day,live,minute)
	if ours.size()!=5 and home.has("fallback"):
		home=home.fallback
		ours=Team.lineup(c,home,day,live,minute)
	if ours.size()!=5: return {}
	var keys:=pool.keys()
	var offset:=posmod(("%s/%d/%d"%[tag,day,minute]).hash(),maxi(1,keys.size()))
	for i in keys.size():
		var rival:=str(keys[(offset+i)%keys.size()])
		if rival==tag or (pro and pool[rival].tier!=pool[tag].tier): continue
		var slot:=Team.next_session(c,day,minute,rival)
		if not slot.is_empty() and int(slot.start)<=minute+Calendar.MATCH_RESERVE: continue
		var away:=_entry(c,rival,tier,false,context,minute)
		if away.is_empty() or away.ids.any(func(id):return id in home.ids): continue
		if pro: away=Team.Tryouts.visiting(c,away,day)
		var theirs:=Team.lineup(c,away,day,live,minute)
		if theirs.size()!=5 and away.has("fallback"):
			away=away.fallback
			theirs=Team.lineup(c,away,day,live,minute)
		if theirs.size()!=5: continue
		var lobby:={"ours":ours,"theirs":theirs,"our_avg":amateur.average(ours),"enemy_avg":amateur.average(theirs),"chemistry_official":true}
		if pro: lobby["pro_tier"]=tier
		market.prepare_lobby(lobby,map_name)
		Team.Chemistry.freeze(c,lobby,day)
		var sim=load("res://scripts/match_simulator.gd").new()
		var result: Dictionary=sim.start_match(c,map_name,-1,lobby)
		var a:={"tag":tag,"name":Team.team_snapshot(c,home).name}
		var b:={"tag":rival,"name":Team.team_snapshot(c,away).name}
		result["team_meta"]={"0":a,"1":b}
		return {"simulator":sim,"scrim":true,"teams":[home,away],"ours":a,"theirs":b,
			"own_players":ours,"enemy_players":theirs,"trial_match":false,"tag":tag,"tier":tier,
			"opponent":b.name,"map":map_name,"day":day,"minute":minute,"participant_ids":home.ids+away.ids}
	return {}

static func finish(c: Dictionary,session: Dictionary) -> bool:
	if session.get("_settled",false) or not session.get("scrim",false) or not session.simulator.finished: return false
	if key(c)!=session.tag or c.day!=session.day: return false
	var result: Dictionary=session.simulator.result
	if result.scoreboard.size()!=10 or not result.scoreboard.any(func(row):return row.id=="you" and row.team==0): return false
	var duration:=Team.LifeTime.map_minutes(result.rounds.size())
	load("res://scripts/npc_activity.gd").reserve_roster(c,result.scoreboard,c.day,session.minute,duration,"TEAM PRACTICE",false)
	result["start_minute"]=session.minute
	Team._settle_scrim(c,session.teams,result,result.rounds.size(),c.day)
	session["duration"]=duration
	session["_settled"]=true
	return true
