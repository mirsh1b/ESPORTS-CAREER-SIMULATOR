extends SceneTree
const Game=preload("res://scripts/game_data.gd")
const World=preload("res://scripts/faceit_world.gd")
const R=preload("res://scripts/amateur_roster.gd")
const C=preload("res://scripts/amateur_circuit.gd")
const Pro=preload("res://scripts/pro_career.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
func _check_rotation()->void:
	var archive: Array=[{"teams":[{"key":"player"}]},{}]
	var visited: Dictionary={}
	for draw in range(6):
		var counts:=C._recent_entries(archive)
		assert(not counts.has("player"))
		var pool: Array=[]
		for i in range(24):
			var key:="mix_%d"%i
			pool.append({"team":{"key":key},"entries":counts.get(key,0),"gap":0,"final_busy":0,"draw":i})
		pool.sort_custom(C._draw_before)
		var selected: Array=[]
		for row in pool.slice(0,4):
			assert(not visited.has(row.team.key))
			visited[row.team.key]=true
			selected.append(row.team)
		archive.push_front({"teams":selected})
	assert(visited.size()==24 and C._recent_entries(archive).size()==20)
	var regular:={"entries":5,"gap":0,"final_busy":0,"draw":3}
	assert(C._draw_before(regular,{"entries":0,"gap":1,"final_busy":0,"draw":0}))
	assert(C._draw_before(regular,{"entries":0,"gap":0,"final_busy":1,"draw":0}))
	print("PASS cup rotation, archive window and eligibility priorities")

func _initialize()->void:
	_check_rotation()
	var c:=Game.fresh_career()
	c["matches"]=30
	World.ensure_world(c)
	var d:=R.draft(c)
	for id in Rules.social(c)["friends"].slice(0,4):
		d["members"].append(id)
		d["requests"][id]={"day":1,"status":"ACCEPTED"}
	assert(Pro.create_amateur(c,"Five"))
	assert(C.field(c,5,true).size()==1,"No fabricated opposition")
	var roster: Array=[]
	for p in c["faceit_players"]:
		if p["id"] in R.members(c) or not R.membership_reason(c,str(p["id"])).is_empty(): continue
		roster.append(p)
		if roster.size()==20: break
	assert(roster.size()==20)
	for i in range(4):
		var key: String="qa_mix_%d"%i
		var ids: Array=[]
		for p in roster.slice(i*5,i*5+5):
			p["career_life"]["mix"]=key
			ids.append(p["id"])
		c["living_world"]["mixes"][key]={"name":"QA Club %d"%i,"roster":ids,"created":1,"maps":0,"wins":0}
	var room:=C.Ballot.Groups.team_key(c)
	assert(C.Ballot.apply(c,5,room))
	assert(not C.Ballot.apply(c,5,room))
	c.day=4
	c.calendar={"minute":C.Format.CLOSE}
	assert(C.auto_schedule(c))
	assert(not C.auto_schedule(c))
	print("PASS draw and duplicate guards")
	var e:=C.current(c)
	assert(e["day"]==5 and e["reserved"].size()==19)
	c["day"]=5
	var own:=str(R.members(c)[0])
	assert(Activity.commitment(c,A.owner(c,own),5,1080)=="TEAM MATCH DAY")
	assert(C.player_reserve(c,5)==1)
	assert(C.player_reserve(c,6)==0)
	c["calendar"]={"minute":1050,"energy":100}
	assert(not Calendar.reason(c,"FACEIT").is_empty())
	var elo:=int(c["elo"])
	var prior:=int(c["matches"])
	var tournaments: Dictionary=load("res://scripts/tournaments.gd").state(c)
	tournaments["last_day"]=4
	tournaments["next_start"]=100
	var prompts: Array=[]
	var join:=func(info: Dictionary,warning: bool,reason: String) -> bool:
		assert(info.cup and info.cost==20 and reason.is_empty())
		prompts.append([int(c.calendar.minute),warning])
		return true
	c.calendar.minute=1019
	Calendar.advance(c,61,false,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,join)
	assert(prompts==[[1020,true],[1080,false]])
	var score:=str(e.results[0].score).split(":")
	var expected_minutes:=Activity.LifeTime.map_minutes(int(score[0])+int(score[1]))
	assert(expected_minutes>0 and expected_minutes==int(e.results[0].duration_minutes))
	assert(int(Calendar.state(c)["energy"])==80 and int(Calendar.state(c)["minute"])==1080+expected_minutes)
	assert(int(Pro.state(c)["amateur"]["matches"])==1)
	assert(e["results"].size()==2 and e["round"]==1 and e["day"]==6)
	assert(e["results"][0]["kind"]=="PLAYED" and e["results"][1]["kind"]=="PLAYED")
	assert(e["results"][0]["participants"].size()==10)
	assert(int(A.owner(c,own)["career_life"]["amateur_maps"])==1)
	assert(int(c["elo"])==elo and int(c["matches"])==prior)
	assert(await C.advance(c,true)==0,"duplicate settlement")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(e))
	assert(saved["results"].size()==2 and saved["finalists"].size()==2)
	c["day"]=6
	# The remaining NPC final resolves even when the player does not attend.
	await C.advance(c,false)
	assert(C.current(c).is_empty())
	assert(C.state(c)["archive"][0]["results"].size()==3)
	assert(await C.advance(c,true)==0)
	assert(C.state(c)["archive"].size()==1)
	var human_maps:=int(Pro.state(c)["amateur"]["matches"])
	print("PASS player bracket, attendance and archive")
	c["day"]=18
	c.calendar.minute=C.Format.CLOSE
	assert(C.auto_schedule(c))
	assert(not C.auto_schedule(c))
	e=C.current(c)
	assert(e["day"]==19 and C.Format.human_index(e)==-1 and e["reserved"].size()==20)
	assert(R.can_recruit(c),"NPC-only cups must not lock human recruitment")
	assert(C.player_reserve(c,19)==0)
	c["day"]=19
	assert(await C.advance(c,false)==0)
	assert(e["results"].size()==2)
	assert(e["results"][0]["kind"]=="PLAYED" and e["results"][1]["kind"]=="PLAYED","NPC index zero is not the human")
	assert(e["day"]==20)
	c["day"]=20
	assert(await C.advance(c,false)==0)
	assert(C.current(c).is_empty())
	var final: Dictionary=C.state(c)["archive"][0]["results"][2]
	assert(final["best_of"]==3 and final["kind"]=="PLAYED")
	assert(final["maps"].size() in [2,3])
	var seen: Array=[]
	var wins: Dictionary={}
	for row in final["maps"]:
		assert(not row["map"] in seen and row["scoreboard"].size()==10)
		seen.append(row["map"])
		wins[row["winner"]]=int(wins.get(row["winner"],0))+1
	assert(wins[final["winner"]]==2)
	assert(int(Pro.state(c)["amateur"]["matches"])==human_maps and int(c["elo"])==elo)
	assert(C.state(c)["archive"].size()==2)
	print("PASS real teams, calendar reservation, two actual semifinals, NPC progress, no Elo changes, missed final and archive; autonomous NPC cup and actual BO3")
	quit()
