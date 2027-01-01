extends SceneTree

const Room=preload("res://scripts/team_scrims.gd")
const Team=Room.Team
const Activity=preload("res://scripts/npc_activity.gd")
const Battle=preload("res://scripts/battle_schedule.gd")

func _initialize() -> void:
	call_deferred("_run")

func _career(day: int=1) -> Dictionary:
	var c:=Room.Data.fresh_career()
	c.day=day
	c.preferred_role="IGL"
	c.calendar={"minute":600,"energy":100}
	c.pro_career={"contract":{"tag":"HOME","start":1,"end":day+10}}
	c.faceit_players=[]
	c.club_market={"clubs":{}}
	Team.state(c)
	for tag in ["HOME","BIG"]:
		var club:={"tag":tag,"tier":2,"roster":[]}
		c.club_market.clubs[tag]=club
		for role in Team.Roles.ROLES+["GUEST"]:
			var id:="npc_%04d"%c.faceit_players.size()
			var guest: bool=role=="GUEST"
			var duty: String="AWP" if guest else role
			c.faceit_players.append({"id":id,"name":tag+role,"elo":2200,"skill":65.0,
				"preferred_role":duty,"role_skills":{duty:65.0},"npc_category":"GRINDER",
				"career_life":{"club":"" if guest else tag},"condition":{"fatigue":0.0}})
			if guest:
				club.tryout={"id":id,"issued":day,"expires":day+7,"role":duty,"maps":[]}
			else:
				club.roster.append({"id":id,"role":role,"form":1.0})
	return c

func _book(c: Dictionary) -> Dictionary:
	var first: Dictionary={}
	for p in c.faceit_players: first[p.id]=p
	var context:={"clubs":c.club_market.clubs,"index":first,"first":first}
	Team.state(c).plan={"day":c.day,"sessions":[],"invites":[{"club":"HOME","rival":"BIG","day":c.day,"start":990,"map":"MIRAGE"}]}
	var result:=Room._request(c,"BIG",c.day,990,"MIRAGE",true,"npc_0000",context)
	assert(result.ok,result.message)
	c.calendar.minute=990
	return result.slot

func _run() -> void:
	var c:=_career()
	var slot:=_book(c)
	assert(Room.ready(c,slot).is_empty())
	for team in slot.teams:
		assert(team.has("trial_id") and team.has("backup_id"))
		assert(team.backup_id not in team.ids and Room.Slots.has(slot,team.backup_id))
		assert(team.trial_id in team.ids and team.roles[team.trial_id]=="AWP")
	print("PASS available guests can play, both starters remain reserved")
	var original:=c.duplicate(true)
	c.team_life=JSON.parse_string(JSON.stringify(c.team_life))
	slot=Room.upcoming(c)[0]
	var starters: Array=[]
	for team in slot.teams:
		starters.append(team.backup_id)
		Team.A.owner(c,team.trial_id).ranked_psychology={"until":1,"reaction":"REST"}
	slot.teams[1].erase("backup_id") # Previously saved bookings discarded the fallback.
	assert(Room.ready(c,slot).is_empty())
	for i in 2:
		var team: Dictionary=slot.teams[i]
		assert(not team.has("trial_id") and not team.has("backup_id"))
		assert(team.ids.size()==5 and team.roles.size()==5 and team.roles[starters[i]]=="AWP")
		assert(not Room.Slots.has(slot,c.club_market.clubs[team.key].tryout.id))
	assert(Room.ready(c,slot).is_empty())
	print("PASS recovery on both sides, legacy JSON, repeated check-in")
	c=original.duplicate(true)
	slot=Room.upcoming(c)[0]
	Team.LifeTime.reserve(Team.A.owner(c,slot.teams[0].trial_id),1,980,40,"IN MATCH")
	var session:=Room.prepare(c,slot.id)
	assert(session.participant_ids.size()==10 and starters[0] in session.participant_ids)
	assert("npc_0005" not in session.participant_ids and "npc_0011" in session.participant_ids)
	assert(session.own_players.any(func(p):return p.id==starters[0] and p.role=="AWP"))
	assert(not session.teams[0].has("trial_id") and session.teams[1].trial_id=="npc_0011")
	print("PASS direct match launch uses the repaired five and preserves the opposing trial")
	for event in ["AIM","BATTLE","EXPIRED","TRANSFER","LIMIT"]:
		c=original.duplicate(true)
		slot=Room.upcoming(c)[0]
		var guest: String=slot.teams[1].trial_id
		match event:
			"AIM": c.aim_hub={"daily_cups":[{"close":990,"roster":[guest]}]}
			"BATTLE":
				c.streamers_battle={"start":1,"round":0,"answer":"DECLINED","human":-1,"alive":[0],"booked":{guest:true}}
				Battle.release_scrims(c,c.streamers_battle)
			"EXPIRED": c.club_market.clubs.BIG.tryout.expires=1
			"TRANSFER": Team.A.owner(c,guest).career_life.club="OTHER"
			"LIMIT": c.club_market.clubs.BIG.tryout.maps=[{},{},{}]
		Room.Slots.release_conflicts(c)
		assert(Room.upcoming(c).size()==1 and not Room.Slots.has(slot,guest),event)
		assert(Room.ready(c,slot).is_empty() and slot.teams[0].has("trial_id"))
	print("PASS tournament draws, expired trials, transfers and completed trials")
	c=original.duplicate(true)
	slot=Room.upcoming(c)[0]
	var released: String=slot.teams[0].ids.back()
	var former:=Team.A.owner(c,released)
	former.career_life.club="OTHER"
	former.ranked_psychology={"until":1,"reaction":"REST"}
	c.aim_hub={"daily_cups":[{"close":990,"roster":[released]}]}
	Room.Slots.release_conflicts(c)
	assert(Room.upcoming(c).size()==1 and not Room.Slots.has(slot,released))
	assert(Room.ready(c,slot).is_empty() and slot.teams[0].has("trial_id"))
	print("PASS a former teammate's tournament and recovery cannot cancel a full five")
	c=original.duplicate(true)
	slot=Room.upcoming(c)[0]
	Team.A.owner(c,starters[0]).career_life.club="OTHER"
	Room.Slots.release_conflicts(c)
	assert(not Room.Slots.has(slot,starters[0]) and slot.teams[0].has("trial_id"))
	assert(Room.ready(c,slot).is_empty())
	print("PASS a transferred backup is released without dropping a healthy guest")
	c=original.duplicate(true)
	slot=Room.upcoming(c)[0]
	var signed: String=slot.teams[1].trial_id
	Team.A.owner(c,signed).career_life.club="BIG"
	c.club_market.clubs.BIG.roster.append({"id":signed,"role":"AWP"})
	c.club_market.clubs.BIG.erase("tryout")
	assert(Room.ready(c,slot).is_empty())
	assert(signed in slot.teams[1].ids and not slot.teams[1].has("trial_id"))
	print("PASS signed player stays in the five without trial credit")
	c=original.duplicate(true)
	slot=Room.upcoming(c)[0]
	var rival: Dictionary=slot.teams[1]
	Team.A.owner(c,rival.trial_id).ranked_psychology={"until":1,"reaction":"REST"}
	Team.LifeTime.reserve(Team.A.owner(c,rival.backup_id),1,1000,10,"IN MATCH")
	var why:=Room.ready(c,slot)
	assert("BIG" in why and "замены" in why and "BIGGUEST" not in why)
	await Room.arrive(c,slot,Callable(),true)
	assert(c.team_life.scrim_log[0].state=="CANCEL" and not c.team_life.scrim_log[0].has("confirmed_miss"))
	print("PASS no illegal substitute or false no-show when no five is possible")
	c=_career()
	var day:=2
	while day<150 and not Activity.personal_day_off(c.faceit_players[5],day): day+=1
	assert(day<150)
	c=_career(day)
	slot=_book(c)
	assert("npc_0005" not in slot.teams[0].ids and "npc_0001" in slot.teams[0].ids)
	var legacy:=Team.Tryouts.visiting(c,slot.teams[0],day)
	legacy.erase("fallback")
	slot.teams[0]=legacy
	assert("npc_0005" in legacy.ids)
	Room.Slots.release_conflicts(c)
	assert(not Room.Slots.has(slot,"npc_0005") and Room.Slots.has(slot,"npc_0001"))
	print("PASS personal day off at booking and on loading a legacy slot")
	quit()
