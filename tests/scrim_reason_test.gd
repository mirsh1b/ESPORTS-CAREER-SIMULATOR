extends SceneTree

const Scrims=preload("res://scripts/team_scrims.gd")
const Mail=preload("res://scripts/player_mail.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var c:=Scrims.Data.fresh_career()
	c.day=1
	c["calendar"]={"minute":990,"energy":100}
	c["team_life"]={}
	c["pro_career"]={"contract":{"tag":"HOME","start":1,"end":10}}
	c["faceit_players"]=[]
	var teams: Array=[]
	for tag in ["HOME","BIG"]:
		var team:={"key":tag,"tier":"T1","ids":[],"roles":{}}
		for i in 5:
			var id:="npc_%04d"%c.faceit_players.size()
			c.faceit_players.append({"id":id,"name":tag+str(i),"elo":2000,"career_life":{"club":tag},"condition":{"fatigue":0.0}})
			team.ids.append(id)
			team.roles[id]="RIFLER"
		teams.append(team)
	var slot:={"id":"test","name":"BIG","day":1,"start":990,"map":"MIRAGE","club":"HOME","rival":"BIG","captain_id":"npc_0000","teams":teams}
	Scrims.Slots.add(c,slot)
	var p: Dictionary=c.faceit_players[5]
	p["retired_day"]=1
	var why:=Scrims.ready(c,slot)
	print(why)
	assert("BIG " in why and "BIG0 завершил карьеру." in why)
	Scrims.Slots.close(c,slot,"CANCEL",why)
	var letter: Dictionary=Mail.state(c).messages[0]
	assert(letter.subject=="SCRIM_CANCELLED" and why in letter.detail)
	assert(c.team_life.scrim_log[0].detail==why)
	print(letter.detail)
	p.erase("retired_day")
	p.career_life.club="OTHER"
	why=Scrims.ready(c,slot)
	print(why)
	assert("BIG " in why and "BIG0" in why)
	p.career_life.club="BIG"
	assert(Scrims.ready(c,slot).is_empty())
	c.faceit_players[2].career_life.club="OTHER"
	assert("HOME2" in Scrims.ready(c,slot) and "BIG" not in Scrims.ready(c,slot))
	c.faceit_players[2].career_life.club="HOME"
	teams[0].ids.pop_back()
	assert("4 из 5" in Scrims.ready(c,slot))
	var variants: Dictionary={}
	for start in Scrims.Slots.STARTS:
		slot.start=start
		var issue:={"id":p.id,"nick":p.name,"reason":"травма"}
		var text:=Scrims.Slots.Notice.lineup(slot,false,issue,0)
		print(text)
		assert("BIG0" in text and "травм" in text)
		assert(text==Scrims.Slots.Notice.lineup(slot,false,issue,0))
		variants[text]=true
		assert("официального" in Scrims.Slots.Notice.official(slot,false))
		assert("подтверж" in Scrims.Slots.Notice.missed(slot,false) or "подтвердил" in Scrims.Slots.Notice.missed(slot,false))
	assert(variants.size()==3)
	c["aim_hub"]={"daily_cups":[{"close":990,"roster":[p.id]}]}
	var conflict:=Scrims.ready(c,slot)
	print(conflict)
	assert("BIG0" in conflict and "кубке AIM" in conflict)
	slot.id="aim"
	Scrims.Slots.add(c,slot)
	Scrims.Slots.release_conflicts(c)
	assert(conflict in Mail.state(c).messages[0].detail)
	c.erase("aim_hub")
	teams[0].ids.append("npc_0004")
	for busy in [true,false]:
		slot.id="missed/"+str(busy)
		Scrims.Slots.add(c,slot)
		c.calendar.minute=slot.start
		await Scrims.arrive(c,slot,Callable(),busy)
		var missed: Dictionary=Mail.state(c).messages[0]
		assert(missed.subject=="SCRIM_MISSED")
		assert(Scrims.Slots.Notice.missed(slot,busy) in missed.detail)
		print(missed.detail)
	var saved: Dictionary=JSON.parse_string(JSON.stringify(Mail.state(c)))
	assert(saved.messages.size()==4 and saved.messages[3].detail==letter.detail)
	assert("MIRAGE" in letter.detail and "16:30" in letter.detail and "01.12.2026" in letter.detail)
	print("PASS scrim cancellation")
	await _checks(c,slot,teams)
	print("PASS background training, legal reserve and scrim reputation")
	quit()

func _checks(c: Dictionary,slot: Dictionary,teams: Array) -> void:
	var rival: Dictionary=c.faceit_players[5]
	rival.retired_day=1
	slot.id="both"
	Scrims.Slots.add(c,slot)
	await Scrims.arrive(c,slot,Callable(),true)
	assert(c.team_life.scrim_log[0].state=="CANCEL" and "BIG0" in c.team_life.scrim_log[0].detail)
	rival.erase("retired_day")
	var misses: Array=c.team_life.scrim_log.filter(func(row):return row.state=="MISSED")
	assert(misses.size()==2 and misses[0].confirmed_miss and misses[1].confirmed_miss)
	c.team_life.scrim_log=[]
	var checked:=false
	for day in range(2,8):
		for at in Scrims.Slots.STARTS:
			var probe:={"day":day,"start":at,"club":"HOME","rival":"BIG","map":"MIRAGE"}
			var answer:=Scrims._answer(probe,c)
			if not answer.is_empty(): continue
			c.team_life.scrim_log=misses
			if not "неявок" in Scrims._answer(probe,c):
				c.team_life.scrim_log=[]
				continue
			for r in misses: r.rival="OTHER"
			assert(Scrims._answer(probe,c)==answer)
			for r in misses:
				r.rival="BIG"
				r.erase("confirmed_miss")
			assert(Scrims._answer(probe,c)==answer)
			checked=true
			break
		if checked: break
	assert(checked)
	print("PASS only a confirmed absence against this opponent affects the reply")
	var life:=Scrims.Team.state(c)
	var plan:={"day":1,"sessions":[],"reserved":{},"by_person":{},"ends":{}}
	life.plan=plan
	Scrims.Team.LifeTime.reserve(rival,1,985,50,"IN MATCH")
	Scrims.Team._book(plan,"SCRIM",teams,990,100,"SCRIM")
	await Scrims.Team.advance(c,1,true,null,true,990)
	for tag in ["HOME","BIG"]:
		var event: Dictionary=life.teams[tag].history[0]
		assert(event.kind=="MISSED" and "BIG0" in event.detail and "FACEIT" in event.detail)
		assert("16:30" in event.detail and "17:15" in event.detail and "RIFLER" in event.detail)
		assert(life.teams[tag].scrims==0 and life.teams[tag].missed==1)
	assert(plan.settled and life.pending_sessions.is_empty())
	print("PASS both logs name the unavailable side, role and real end time")
	var original: Dictionary=teams[0]
	var starter: Dictionary=c.faceit_players[0]
	starter.retired_day=1
	var reserve: Dictionary=c.faceit_players[1].duplicate(true)
	reserve.id="npc_0010"
	reserve.name="Reserve"
	reserve.skill=60.0
	reserve.preferred_role="AWP"
	reserve.role_skills={"AWP":65.0}
	c.faceit_players.append(reserve)
	c.club_market={"clubs":{"HOME":{"roster":[{"id":reserve.id,"role":"AWP"}]}}}
	original.roles[starter.id]="AWP"
	var guarded: Dictionary=original.duplicate(true)
	assert(Scrims.Team._cover(c,original,starter.id,1,1125,45,[reserve.id]).is_empty())
	reserve._ac_convictions=1
	assert(Scrims.Team._cover(c,original,starter.id,1,1125,45,[]).is_empty())
	reserve.erase("_ac_convictions")
	Scrims.Team.LifeTime.reserve(reserve,1,1140,10,"IN MATCH")
	assert(Scrims.Team._cover(c,original,starter.id,1,1125,45,[]).is_empty())
	plan.settled=false
	Scrims.Team._book(plan,"TRAIN",[original],1260,45,"DEMO")
	await Scrims.Team.advance(c,1,true,null,true,1260)
	assert(life.pending_sessions.size()==1)
	var trained: Dictionary=life.pending_sessions[0].teams[0]
	assert(trained.ids.size()==5 and reserve.id in trained.ids and starter.id not in trained.ids)
	assert(trained.roles[reserve.id]=="AWP" and original==guarded)
	assert(life.pending_people.has(reserve.id) and not life.pending_people.has(starter.id))
	assert(life.teams.HOME.missed==1 and life.teams.HOME.training==0)
