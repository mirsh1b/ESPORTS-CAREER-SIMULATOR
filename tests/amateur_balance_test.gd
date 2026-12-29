extends "res://tests/team_life_feature_test.gd"
const Plan=preload("res://scripts/amateur_schedule.gd")
const Rules=preload("res://scripts/match_controller_rules.gd")

func _alternate_side() -> void:
	var c:=fixture()
	# Find two full squads on a common evening. A third team is missing
	# a player at kickoff. Which side was listed first cannot decide the game.
	var day:=80
	var ready:Array=[]
	while day<445:
		c.day=day
		ready=[]
		for p in c.faceit_players:
			if TL.available(c,p,day,false,1080) and Plan.conflict(c,p,p.id,day,1080,100).is_empty(): ready.append(p.id)
		if ready.size()>=15: break
		day+=1
	assert(ready.size()>=15)
	var first:=ready.slice(0,5)
	var second:=ready.slice(5,10)
	var absent:=ready.slice(10,15)
	mix(c,"ready",first)
	mix(c,"alternate",second)
	mix(c,"absent",absent)
	for index in [0,1]:
		var state:=c.duplicate(true)
		var scheduled:=[team("ready",first),team("absent",absent)]
		if index==0: scheduled.reverse()
		var session:={"teams":scheduled,"kind":"SCRIM","duration":100}
		var plan:={"day":day,"sessions":[],"by_person":{}}
		var lineup:=Plan.resolve(state,plan,session,day,1080,absent,false)
		assert(lineup.size()==2 and session.kind=="SCRIM")
		assert(lineup[index].key=="alternate" and lineup[1-index].key=="ready")
		assert(TL.summary(state,"absent").missed==1)
		state=c.duplicate(true)
		var live_plan:={"day":day,"sessions":[],"by_person":{},"ends":{},"reserved":{},"settled":false}
		TL.state(state).plan=live_plan
		Plan._book(live_plan,"SCRIM",scheduled,1080,100)
		A.owner(state,absent[0]).career_life.club="SIGNED"
		await TL.advance(state,day,false,null,true,1080)
		assert(live_plan.settled and live_plan.sessions.size()==2)
		assert(TL.state(state).pending_sessions.size()==2)
		await TL.finish_due(state,Activity.LifeTime.stamp(day,1350))
		assert(TL.summary(state,"ready").scrims==1 and TL.summary(state,"alternate").scrims==1)
		var short_log:=TL.summary(state,"absent")
		assert(short_log.training==1 and short_log.missed==0)
		assert(short_log.attendance[absent[0]].present==0 and short_log.attendance[absent[1]].present==1)
		await TL.advance(state,day,false,null,true,1080)
		assert(TL.state(state).pending_sessions.is_empty())
	print("PASS a full squad finds a replacement on either side and the short squad trains once")

func run() -> void:
	await _alternate_side()
	var c:=fixture()
	var s:=Calendar.state(c)
	s.energy=100
	Form.ensure(c).fatigue=0.0
	var starters:=["npc_0000","npc_0001","npc_0002","npc_0003"]
	var key:="player/1/NEW"
	var day:=80
	var base:=Plan.raw_team(c,key,["you"]+starters)
	var ready: Array=[]
	while day<445:
		c.day=day
		ready=[]
		for person in c.faceit_players:
			if R.membership_reason(c,person.id).is_empty() and TL.available(c,person,day,false,1080) and Plan.conflict(c,person,person.id,day,1080,100).is_empty(): ready.append(person.id)
		if ready.size()>=11: break
		day+=1
	assert(ready.size()>=11)
	starters=ready.slice(0,4)
	var reserves:=ready.slice(4,6)
	var enemies:=ready.slice(6,11)
	var a:={"name":"NEW","created":1,"roster":starters.duplicate(),"reserves":reserves.duplicate(),"recruitment_v1":true,"week_v1":[]}
	for i in 7: a.week_v1.append("TRAIN")
	R.Data.state(c).amateur=a
	base=Plan.raw_team(c,key,["you"]+starters)
	assert(R.swap_reserve(c,reserves[1],starters[0]))
	assert(R.swap_reserve(c,starters[0],reserves[1]))
	assert(Plan.select(c,base,day,1080,90,[starters[2]],true).ids.has(reserves[0]))
	assert(Plan.select(c,base,day,1080,90,starters,true).ids.size()==3)
	var before:=c.duplicate(true)
	var moved:=before.duplicate(true)
	moved.pro_career.amateur.preferred_time=1110
	await TL.plan(moved,day)
	var planned:=TL.next_session(moved,day)
	assert(planned.start==1110 and not TL.reserved(moved,starters[0],day,1049))
	assert(TL.reserved(moved,starters[0],day,1050))
	assert(TL.Slots.reminder({"start":1110,"teams":[base]})==1050)
	assert(TL.Slots.reminder({"start":1110,"teams":[{"tier":"T3"}]})==1080)
	var ballot=preload("res://scripts/mix_ballot.gd")
	assert(ballot.match_info(moved,1110).details.contains("18:30"))
	assert(ballot.match_info(moved,1080).is_empty())
	Form.ensure(moved).fatigue=85
	assert(Plan.select(moved,base,day,1110,90,[],true).ids.size()<5)
	var promoted:=before.duplicate(true)
	A.owner(promoted,starters[0]).career_life.club="SIGNED"
	R.reconcile(promoted)
	assert(promoted.pro_career.amateur.roster.has(reserves[0]) and promoted.pro_career.amateur.reserves.size()==1)
	print("PASS captain timing, 60-minute lead, player seat and promotion")

	await TL.plan(c,day)
	var session:=TL.next_session(c,day)
	assert(session.kind=="TRAIN" and session.start==1080 and TL.reserved(c,starters[0],day,1020))
	var groups: Array=session.teams
	assert(groups.size()==1)
	var person:=A.owner(c,starters[0])
	Form.ensure(person).fatigue=95.0
	var result: Dictionary=await TL.advance(c,day,true,null,false,1080)
	assert(result.kind=="TRAIN")
	assert(TL.summary(c,key).attendance[starters[0]].present==0)
	assert(TL.summary(c,key).attendance[reserves[0]].present==1)
	assert((await TL.advance(c,day,true,null,false,1080)).is_empty())
	print("PASS roster rotation, volunteer substitution, attendance and idempotent settlement")
	for size in [3,4,5]:
		var probe:=before.duplicate(true)
		var t:=Plan.raw_team(probe,key,base.ids.slice(0,size))
		var prev:=float(Attr.ensure(probe,"you").training_units)
		TL._settle_training(probe,t,day)
		assert(is_equal_approx(float(probe.development.training_units)-prev,0.9*Plan.efficiency(size)))
	print("PASS partial practice 65/85/100 percent")
	var retry:=before.duplicate(true)
	retry.pro_career.amateur.reserves=[]
	await TL.plan(retry,day)
	Form.ensure(A.owner(retry,starters[0])).fatigue=95.0
	await TL.advance(retry,day,true,null,false,1080)
	var next:=TL.next_session(retry,day)
	assert(next.get("retry",false) and next.start>=1140 and next.start<=1200)
	print("PASS fatigue retry bounded to one later booking")
	var full:=before.duplicate(true)
	full.pro_career.amateur.week_v1[Calendar.Dates.weekday(day)]="SCRIM"
	mix(full,"enemy",enemies)
	await TL.plan(full,day)
	var booked:=TL.next_session(full,day)
	assert(booked.kind=="SCRIM" and booked.teams.size()==2)
	var failed:=full.duplicate(true)
	var enemy:=A.owner(failed,enemies[2])
	enemy.career_life.club="SIGNED"
	var alt: Dictionary=await TL.advance(failed,day,true,null,false,int(booked.start))
	assert(alt.kind=="TRAIN" and TL.summary(failed,key).training==1)
	var played: Dictionary=await TL.advance(full,day,true,null,false,int(booked.start))
	assert(played.kind=="SCRIM" and TL.summary(full,key).scrims==1)
	assert(is_equal_approx(full.development.pro_game_xp,0.10))
	assert(Plan.current_five(full).maps.size()==1)
	var lobby:={"chemistry":{"scores":[]}}
	lobby.chemistry.scores.resize(100)
	lobby.chemistry.scores.fill(50.0)
	Plan.tactics(full,lobby,[base],played.map)
	assert(lobby.chemistry.scores[1]>50.1 and lobby.chemistry.scores[5]==50.0)
	var different:=base.duplicate(true)
	different.ids[1]=reserves[0]
	var score: float=lobby.chemistry.scores[1]
	Plan.tactics(full,lobby,[different],played.map)
	assert(lobby.chemistry.scores[1]==score)
	print("PASS real scheduled 5v5, no-rival fallback, map knowledge and amateur XP")
	quit()
