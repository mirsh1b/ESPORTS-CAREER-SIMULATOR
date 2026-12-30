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
	assert(why=="BIG · BIG0 — завершил карьеру.")
	Scrims.Slots.close(c,slot,"CANCEL",why)
	var letter: Dictionary=Mail.state(c).messages[0]
	assert(letter.subject=="SCRIM_CANCELLED" and why in letter.detail)
	assert(c.team_life.scrim_log[0].detail==why)
	print(letter.detail)
	p.erase("retired_day")
	p.career_life.club="OTHER"
	why=Scrims.ready(c,slot)
	print(why)
	assert(why=="BIG · BIG0 — больше не в составе клуба.")
	p.career_life.club="BIG"
	assert(Scrims.ready(c,slot).is_empty())
	c.faceit_players[2].career_life.club="OTHER"
	assert(Scrims.ready(c,slot)=="Твоя команда · HOME2 — больше не в составе клуба.")
	c.faceit_players[2].career_life.club="HOME"
	teams[0].ids.pop_back()
	assert(Scrims.ready(c,slot)=="Твоя команда · В составе 4 из 5 игроков.")
	print("PASS scrim cancellation")
	quit()
