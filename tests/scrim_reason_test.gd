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
	quit()
