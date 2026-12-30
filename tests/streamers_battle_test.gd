extends SceneTree
const B=preload("res://scripts/streamers_battle.gd")
const Cups=preload("res://scripts/tournaments.gd")
func _show(session:Dictionary)->void:
	assert(session.battle and session.mix_cup and session.human_side in [0,1])
	assert(not session.simulator.finished and session.simulator.result.rounds.is_empty())
	session.simulator.play_round()
	await process_frame
	assert(session.simulator.result.rounds.size()==1)
	print("LIVE ",session.stage," ",session.map," side=",session.human_side)
func _initialize()->void:
	call_deferred("_test")
func _test()->void:
	var c:=Cups.Data.fresh_career()
	c.player_name="QA"
	var dates:=[]
	for d in range(32,397):
		if B.stage(d)==0:
			dates.append(d)
			assert(B.Circuit.anchor(d)>d+4)
	assert(dates.size()==6)
	var start:int=dates[0]
	c.day=start-7
	c.world_seed=11233
	Cups.World.ensure_world(c,Callable(),false)
	var pool:=B._pool(c,start)
	print("Pools ",pool.hosts.size()," ",pool.guests.size()," ",pool.pros.size())
	var pro:=B.A.Data.state(c)
	pro.contract={"start":1,"end":500,"tag":"VIT","tier":"T1"}
	while posmod(("battle/%d/%s"%[start,c.world_seed]).hash(),100)>=40: c.world_seed+=1
	B.prepare(c,c.day)
	var e:Dictionary=c[B.KEY]
	assert(e.teams.size()==8)
	var seen:={}
	for team in e.teams:
		print(team.names)
		for player in team.ids.slice(2): assert(player in pool.pros)
		for id in team.ids:
			assert(not seen.has(id))
			seen[id]=true
	assert(e.teams.any(func(t):return B.Activity.dota_occupation(pool.people[t.ids[1]])=="DOTA_PRO"))
	assert(e.teams.any(func(t):return str(pool.people[t.ids[1]].get("npc_occupation_label_ru","")).to_lower().contains("блогер")))
	var m:Dictionary=B.Mail.state(c).messages[0]
	var declined:={"day":c.day,"streamers_battle":e.duplicate(true)}
	assert(B.reply(declined,m,false) and declined.streamers_battle.answer=="DECLINED")
	assert(not B.reply(declined,m,true))
	assert(not B.Mail.opportunity(c,m).is_empty())
	var slots=B.Schedule.Slots
	c.team_life={}
	c.calendar={"minute":480}
	slots.add(c,{"id":"early","club":"VIT","rival":"QA","name":"QA","day":start,"start":600,"map":"NUKE",
		"teams":[{"roles":{"you":"IGL"}},{"roles":{}}]})
	assert(B.reply(c,m,true))
	assert(slots.on_day(c,start).is_empty() and c.team_life.scrim_log[0].state=="CANCEL")
	assert(not B.reply(c,m,false))
	c[B.KEY]=JSON.parse_string(JSON.stringify(e))
	e=c[B.KEY]
	assert(B.reserve(c,start)==1)
	var unavailable:=B._side(c,e.teams[int(e.human)],pool,seen.duplicate(),[],false)
	assert(unavailable.size()==5 and unavailable[4].id!="you")
	var busy:Dictionary=pool.people[unavailable[4].id]
	var saved:Dictionary=busy.get("npc_activity",{})
	busy.npc_activity={"calendar":{str(c.day):{"pro_scrims":1}}}
	var replacement:=B._side(c,e.teams[int(e.human)],pool,seen.duplicate(),[],false)
	busy.npc_activity=saved
	assert(replacement.size()==5 and replacement[4].id!=unavailable[4].id)
	print("PASS morning booking released and busy substitute skipped")
	await _decline_during_rest(c,start)
	for offset in B.DAYS:
		c.day=start+offset
		var maps:=await B.play(c,true,_show)
		print("STAGE ",e.round," matches ",e.matches.size()," human ",maps)
		assert(await B.play(c,true)==0)
		if offset==0: assert(maps==1)
		preload("res://tests/daily_test_report.gd").day(e.round,B.DAYS.size(),{"phase":"streamers_battle","day":c.day,"maps":maps})
	assert(e.champion>=0 and e.matches.size()==7 and e.matches[-1].maps.size()>=2)
	var studio:=preload("res://scripts/hltv_tournament_studio.gd").new()
	root.add_child(studio)
	studio.body=VBoxContainer.new()
	studio.add_child(studio.body)
	studio._battle_panel(e)
	var toggle:=studio.find_child("ShowBattle",true,false) as Button
	assert(is_instance_valid(toggle))
	toggle.pressed.emit()
	studio.free()
	print("PASS: six editions, unique draft, reply, JSON, 7 series, final")
	quit()

func _decline_during_rest(original: Dictionary,start:int) -> void:
	const Calendar=preload("res://scripts/career_calendar.gd")
	var c:=original.duplicate(true)
	c.day=start
	Calendar.state(c).minute=1073
	Cups.state(c).last_day=start-1
	var prompts: Array=[]
	var skip:=func(info,warning,reason):
		assert(not warning and reason.is_empty())
		prompts.append(info.title)
		return false
	var rest:=Calendar.ManualRest.new(c,func(minutes):assert(minutes==7))
	await Calendar.advance(c,30,true,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,skip,Callable(),Callable(),Callable(),rest)
	assert(rest.done and prompts==["Streamers Battle"] and c.calendar.minute==1080)
	var show: Dictionary=c[B.KEY]
	assert(show.round==1)
	for row in show.matches:
		for lineup in row.lineups: assert("you" not in lineup)
	print("PASS Streamers Battle rest decline and substitute")
