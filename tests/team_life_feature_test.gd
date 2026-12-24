extends SceneTree
const Game=preload("res://scripts/game_data.gd")
const R=preload("res://scripts/amateur_roster.gd")
const TL=preload("res://scripts/team_life.gd")
const TP=preload("res://scripts/team_promotion.gd")
const Roles=preload("res://scripts/role_system.gd")
const Attr=preload("res://scripts/player_attributes.gd")
const Form=preload("res://scripts/player_form.gd")
const Market=preload("res://scripts/club_market.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Life=preload("res://scripts/living_world.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const C=preload("res://scripts/amateur_circuit.gd")

func fixture() -> Dictionary:
	var c:=Game.fresh_career()
	c["day"]=80
	c["elo"]=1600
	c["matches"]=20
	c["skill"]=65.0
	var life: Dictionary={"mixes":{},"clubs":{},"next_mix":100,"events":[],"transfers":0,"created":0,"disbanded":0}
	c["living_world"]=life
	for i in range(19):
		var p: Dictionary={"id":"npc_%04d"%i,"name":"QA%d"%i,"elo":1600,"skill":65.0,"preferred_role":Roles.ROLES[i%5],"role_skills":{},"role_matches":{},"condition":{},"career_life":{},"history":[],"matches":100,"wins":50,"country":"EU"}
		Life._init_player(p,80)
		Roles.init_profile(p)
		Form.ensure(p)["fatigue"]=0.0
		c["faceit_players"].append(p)
	var clubs: Dictionary={}
	for tag in Game.club_tags():
		clubs[tag]={"tag":tag,"tier":0,"cash":100000,"roster":[],"ledger":[]}
		life["clubs"][tag]={"roster":[]}
	c["club_market"]={"startup_schema_v2":true,"clubs":clubs,"news":[],"last_day":80,"last_market":80}
	return c

func mix(c: Dictionary,key: String,ids: Array) -> void:
	c["living_world"]["mixes"][key]={"name":key,"roster":ids.duplicate(),"created":1,"maps":12,"wins":8,"titles":1,"vacant_since":80}
	for id in ids: A.owner(c,id)["career_life"]["mix"]=key

func team(key: String,ids: Array) -> Dictionary:
	var roles: Dictionary={}
	for i in range(ids.size()): roles[ids[i]]=Roles.ROLES[i]
	return {"key":key,"tier":"AMATEUR","ids":ids,"roles":roles}

func plan(c: Dictionary,day: int,kind: String,teams: Array) -> void:
	var ids: Dictionary={}
	for t in teams:
		for id in t["ids"]:
			if id!="you": ids[id]=true
	TL.state(c)["plan"]={"day":day,"sessions":[{"kind":kind,"teams":teams}],"reserved":ids,"settled":false}

func available(c: Dictionary,ids: Array,day: int) -> bool:
	return ids.all(func(id):return TL.available(c,A.owner(c,str(id)),day))

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	print("START short team fixtures")
	var c:=fixture()
	var ids: Array=["npc_0000","npc_0001","npc_0002","npc_0003"]
	mix(c,"qa",ids)
	assert(R.join_reason(c,"qa").is_empty())
	# Select a known accepted application roll without running calendar days.
	while posmod(("qa/application/"+str(c["day"])).hash(),10000)>=3500: c["day"]+=1
	assert(R.apply_to_mix(c,"qa")=="ACCEPTED")
	assert(R.active(c) and R.members(c)==ids and not c["living_world"]["mixes"].has("qa"))
	assert(c["pro_career"]["amateur"]["matches"]==0 and c["pro_career"]["amateur"]["prior_maps"]==12)
	assert(not R.remove(c,ids[0]))
	assert(R.leave(c) and not R.active(c))
	assert(c["living_world"]["mixes"]["qa"]["roster"]==ids and A.owner(c,ids[0])["career_life"]["mix"]=="qa")
	c["day"]+=7
	while posmod(("qa/application/"+str(c["day"])).hash(),10000)>=3500: c["day"]+=1
	assert(R.apply_to_mix(c,"qa")=="ACCEPTED")
	var day:=int(c["day"])
	while day<int(c["day"])+365 and not available(c,ids,day): day+=1
	assert(day<int(c["day"])+365,"No common available training date")
	c["day"]=day
	print("Training date: ",day)
	var human:=team("qa",["you"]+ids)
	var old_elo:=int(c["elo"])
	var old_matches:=int(c["matches"])
	var p:=A.owner(c,ids[0])
	var steps:=int(Form.ensure(p)["steps"])
	plan(c,day,"TRAIN",[human])
	assert(TL.reserved(c,ids[0],day,1080))
	assert(TL.scheduled(c,day)=="TRAIN")
	Calendar.state(c)["minute"]=1050
	assert(not Calendar.reason(c,"FACEIT").is_empty())
	var trained: Dictionary=await TL.advance(c,day,true)
	assert(trained.get("kind","")=="TRAIN")
	assert(int(Form.ensure(p)["steps"])>steps and TL.summary(c,"qa")["training"]==1)
	assert((await TL.advance(c,day,true)).is_empty())
	var enemies: Array=[]
	var scrim_day:=day+2
	for candidate_day in range(day+2,day+367):
		if not available(c,ids,candidate_day): continue
		enemies=[]
		for i in range(4,19):
			var id: String="npc_%04d"%i
			var person:=A.owner(c,id)
			person["career_life"]["mix"]="enemy"
			if available(c,[id],candidate_day): enemies.append(id)
			person["career_life"]["mix"]=""
			if enemies.size()==5: break
		if enemies.size()==5:
			scrim_day=candidate_day
			break
	assert(enemies.size()==5)
	mix(c,"enemy",enemies)
	c["day"]=scrim_day
	print("Scrim date: ",scrim_day)
	Form.ensure(c)["fatigue"]=0.0
	for id in ids: Form.ensure(A.owner(c,id))["fatigue"]=0.0
	# The manual map uses the same five, with independent time and rewards.
	var practice:=c.duplicate(true)
	var room:=preload("res://scripts/team_scrims.gd")
	Calendar.state(practice)["minute"]=960
	Calendar.state(practice)["energy"]=100
	var proposal: Dictionary={"club":"qa","day":scrim_day,"rival":"enemy","start":1080,"map":"NUKE","name":"enemy"}
	TL.state(practice).plan={"day":scrim_day,"invites":[proposal],"sessions":[]}
	assert(room.invitations(practice).size()==1)
	var captain:=preload("res://scripts/scrim_captain.gd")
	assert(captain.identity(practice) in ids)
	assert(not room.request(practice,"enemy",scrim_day,1080,"NUKE",true).ok)
	captain.tick(practice)
	assert(room.upcoming(practice).size()==1 and room.invitations(practice).is_empty())
	var booked: Dictionary=room.upcoming(practice)[0]
	assert(booked.incoming and booked.captain_id==captain.identity(practice))
	assert(captain.Ballot.match_info(practice).is_empty())
	assert(not room.cancel(practice,booked.id))
	print("PASS mix captain accepted offer, no duplicate prompt")
	assert(TL.reserved(practice,enemies[2],scrim_day,1060))
	assert(not room.request(practice,"enemy",scrim_day,1080,"NUKE",true).ok)
	Calendar.state(practice)["minute"]=1080
	var command:=preload("res://scripts/career/match_action.gd").new()
	assert(command.execute(practice,"scrim",booked.id)==command.Outcome.LIVE)
	while not command.finished(): command.play_round()
	assert(command.settle_live())
	assert(TL.summary(practice,"qa").history[0].report.map=="NUKE")
	assert(TL.summary(practice,"enemy").history[0].report.rounds==command.completed_rounds())
	assert(R.leave(practice))
	assert(preload("res://scripts/team_scrims.gd").key(practice).is_empty())
	print("PASS amateur manual practice and leave")
	var enemy:=team("enemy",enemies)
	plan(c,scrim_day,"SCRIM",[enemy,human])
	var played: Dictionary=await TL.advance(c,scrim_day,true)
	assert(played.get("kind","")=="SCRIM")
	assert(TL.summary(c,"qa")["scrims"]==1 and TL.summary(c,"enemy")["scrims"]==1)
	assert(int(c["elo"])==old_elo and int(c["matches"])==old_matches and int(c["pro_career"]["matches"])==0)
	var ours: Dictionary=TL.summary(c,"qa")["history"][0]["report"]
	var theirs: Dictionary=TL.summary(c,"enemy")["history"][0]["report"]
	assert(ours["own"]==theirs["enemy"] and ours["enemy"]==theirs["own"] and ours["won"]!=theirs["won"])
	assert(ours["board"].size()==5 and theirs["board"].size()==5)
	assert(ours["board"].all(func(r):return r["id"] in human["ids"]))
	assert(TL.completed_this_week(c,"qa",scrim_day,"SCRIM"))
	assert(not TL.completed_this_week(c,"qa",scrim_day+7,"SCRIM"))
	# A cancelled session does not consume the weekly allowance.
	TL.remember(c,human,scrim_day+7,"MISSED","Roster unavailable")
	assert(not TL.completed_this_week(c,"qa",scrim_day+7,"SCRIM"))
	assert(TL.appointment(c,"qa",scrim_day).is_empty())
	print("PASS compact reports with both sides, weekly retry guards and cancellation")
	# NPC promotion fixture: exact five, real-style archive evidence and expiring roster.
	var g:=fixture()
	var promoted: Array=["npc_0000","npc_0001","npc_0002","npc_0003","npc_0004"]
	mix(g,"champions",promoted)
	var board: Array=[]
	for id in promoted: board.append({"id":id,"team":0})
	var maps: Array=[]
	for i in range(4): maps.append({"winner":[0,0,1,0][i],"map":Attr.MAPS[i],"scoreboard":board.duplicate(true)})
	var event: Dictionary={"start":1,"teams":[{"key":"champions","roster":promoted}],"champion":0,"results":[{"a":0,"b":1,"kind":"PLAYED","round":0,"maps":maps.slice(0,1)},{"a":0,"b":1,"kind":"PLAYED","round":1,"best_of":3,"maps":maps.slice(1)}]}
	var second:=event.duplicate(true)
	second["start"]=15
	C.state(g)["archive"]=[event,event.duplicate(true),second]
	var proof:=TP.evidence(g,"champions",promoted)
	assert(proof=={"maps":8,"wins":6,"titles":2})
	var candidate:=TP.group(g,"champions",80)
	assert(not candidate.is_empty(),"Group eligibility")
	var tag:=str(Game.scene_rosters()[0]["teams"][0]["tag"])
	var club:=Market.club(g,tag)
	for i in range(5):
		var old:=A.owner(g,"npc_%04d"%(i+10))
		old["career_life"]["club"]=tag
		for role in Roles.ROLES: old["role_skills"][role]=40.0
		club["roster"].append(Market._new_deal(old,0,str(Roles.ROLES[i]),24,56))
	var offer:=TP.club_plan(g,candidate,tag,80)
	assert(not offer.is_empty(),"Club must have expired roster")
	club["roster"][0]["end"]=81
	assert(not TP.commit_group(g,offer,80),"No active contract termination")
	assert(g["living_world"]["mixes"].has("champions"))
	club["roster"][0]["end"]=80
	assert(TP.commit_group(g,offer,80))
	assert(not g["living_world"]["mixes"].has("champions"))
	for id in promoted:
		assert(A.owner(g,id)["career_life"]["club"]==tag and A.owner(g,id)["career_life"]["mix"].is_empty())
	assert(TP.state(g)["history"].size()==1)
	assert(not TP.commit_group(g,offer,80))
	print("PASS real vacancy, prior history separated, leave/rejoin, training, real scrim without Elo, expired-contract whole-five promotion and duplicate guard")
	quit()
