extends SceneTree
# Independent kickoff snapshots. No calendar days elapse.
const Game=preload("res://scripts/game_data.gd")
const C=preload("res://scripts/amateur_circuit.gd")
const Life=preload("res://scripts/living_world.gd")
const Aim=preload("res://scripts/aim_hub/motivation.gd")
const Calendar=preload("res://scripts/career_calendar.gd")

func fixture(extras:int=4) -> Dictionary:
	var c:=Game.fresh_career()
	c.day=5
	c.calendar={"minute":1080,"energy":100}
	c.matches=30
	c.living_world={"mixes":{},"events":[],"created":0}
	var teams:=[{"key":"player","name":"Пять","roster":["you"]}]
	for i in range(1,4):
		var key:="mix%d"%i
		var mix:={"name":"Микс %d"%i,"roster":[],"maps":0,"wins":0}
		c.living_world.mixes[key]=mix
		teams.append({"key":key,"name":mix.name,"roster":mix.roster})
	for i in range(19+extras):
		var id:="npc_%04d"%(i+1601)
		var p:={"id":id,"name":"Игрок%d"%i,"elo":620+i,"skill":34.0,"matches":25,"npc_category":"GRINDER"}
		Life._init_player(p,4)
		c.faceit_players.append(p)
		if i>=19: continue
		var team:Dictionary=teams[floori(float(i+1)/5.0)]
		team.roster.append(id)
		if i>=4: p.career_life.mix=team.key
	C.state(c).event=C.create_event(teams,c.day)
	c.pro_career.amateur={"roster":teams[0].roster.slice(1),"name":"Пять","matches":0,"wins":0,"titles":0,"created":4,"recruitment_v1":true}
	return c

func _initialize()->void:
	var c:=fixture()
	var e:=C.current(c)
	var own:Dictionary=c.faceit_players[0]
	var kick:=C.Activity.LifeTime.stamp(5,C.TIME)
	assert(Aim._cup_entry_conflict(c,own.id,{"close":kick-130,"deadline_stamp":kick+5}))
	assert(not Aim._cup_entry_conflict(c,own.id,{"close":kick-130,"deadline_stamp":kick}))
	assert(C.Activity.commitment(c,own,5,1030)=="TEAM MATCH DAY")
	var original:=var_to_bytes(e.teams)
	C.Activity.LifeTime.reserve(own,5,C.TIME-10,30,"IN MATCH")
	C.Activity.LifeTime.reserve(c.faceit_players[4],5,C.TIME,30,"DEATHMATCH")
	c.pro_career.amateur["reserves"]=[c.faceit_players[22].id]
	c.faceit_players[19].elo=1000
	C.Activity.LifeTime.reserve(c.faceit_players[20],5,C.TIME,30,"TRAINING")
	assert(C.advance(c,true)==1)
	var semi:Dictionary=e.results[0]
	assert(semi.kind=="PLAYED" and semi.participants.size()==10 and semi.changes.size()==2)
	assert(not own.id in semi.participants and not c.faceit_players[4].id in semi.participants)
	assert(c.faceit_players[21].id in semi.participants and c.faceit_players[22].id in semi.participants)
	assert(C.match_note(semi).contains("матч FACEIT") and C.match_note(semi).contains("DM"))
	assert(var_to_bytes(e.teams)==original and c.pro_career.amateur.roster[0]==own.id)
	assert(not c.pro_career.amateur.has("role_plan_v1"))
	var team=preload("res://scripts/team_life.gd")
	var log:=team.summary(c,team.own_key(c))
	assert(log.cup_maps==1 and log.attendance[own.id].present==0)
	assert(log.attendance[c.faceit_players[22].id].present==1)
	assert(is_equal_approx(c.faceit_players[22].development.pro_game_xp,0.25))
	assert(log.scout_reputation in [2,6] and C.Plan.current_five(c).is_empty())
	print("PASS semifinal: distinct eligible substitutes, overlapping AIM signup blocked, registration intact")
	c=fixture()
	e=C.current(c)
	e.round=1
	e.finalists=[0,2]
	e.final_bo=3
	C.reserve(e,e.finalists)
	C.Activity.LifeTime.reserve(c.faceit_players[9],5,C.TIME,30,"AIM DUEL")
	assert(C.advance(c,true) in [2,3])
	var final:Dictionary=C.state(c).archive[0].results[0]
	assert(final.kind=="PLAYED" and final.changes.size()==1)
	for m in final.maps:
		assert(m.scoreboard.size()==10 and m.scoreboard.any(func(p):return p.id==final.changes[0]["in"]))
	assert(C.advance(c,true)==0)
	print("PASS final: real BO3, same stand-in on all maps, single settlement")
	c=fixture(0)
	e=C.current(c)
	C.Activity.LifeTime.reserve(c.faceit_players[4],5,C.TIME,30,"DEATHMATCH")
	assert(C.advance(c,true)==0)
	assert(e.results[0].winner==0 and e.results[0].maps.is_empty() and e.results[0].reason.contains("Игрок4 — DM, нет замены"))
	c=fixture()
	e=C.current(c)
	e.round=1
	e.finalists=[0,2]
	e.final_bo=1
	C.reserve(e,e.finalists)
	c.calendar={"minute":1079,"energy":0}
	Calendar.advance(c,1)
	var missed:Dictionary=C.state(c).archive[0].results[0]
	assert(missed.kind=="FORFEIT" and missed.winner==2 and missed.reason.contains("энергии"))
	assert(C.match_note({"kind":"FORFEIT"})=="Причина не записана")
	print("PASS no cover, attendance, legacy receipts")
	quit()
