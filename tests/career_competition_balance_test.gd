extends SceneTree
const Data=preload("res://scripts/game_data.gd")
const Pro=preload("res://scripts/pro_career.gd")
const Clock=preload("res://scripts/career_calendar.gd")
const Cups=preload("res://scripts/tournaments.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const World=preload("res://scripts/faceit_world.gd")
const Parties=preload("res://scripts/npc_parties.gd")
const Attr=preload("res://scripts/player_attributes.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Network=preload("res://scripts/career_network.gd")
const Planner=preload("res://scripts/career_planner.gd")
const Generations=preload("res://scripts/npc_generations.gd")

func _initialize() -> void:
	call_deferred("_run")

func person(id:String,elo:int,club:String="")->Dictionary:
	return {"id":id,"name":id,"elo":elo,"career_life":{"club":club,"relations":{}}}

func _run()->void:
	var c:=Data.fresh_career()
	c["skill"]=85.0
	c["elo"]=900
	c["matches"]=100
	c.erase("development")
	var p:=Pro.state(c)
	p["appearances"]["T3"]=25
	p["professionalism"]=95
	for i in range(20): p["history"].append({"tier":"T3","rating":1.25,"trial":false})
	var report:=Pro.assessment(c,1)
	assert(report["hard_gates"] and report["required_elo"]==0)
	assert(Pro.eligible(c,1)==(float(report["score"])>=float(report["minimum"])))
	var lower_score:=float(report["score"])
	c["elo"]=1500
	report=Pro.assessment(c,1)
	assert(report["hard_gates"] and float(report["score"])>lower_score)
	p["appearances"]["T3"]=17
	assert(not Pro.assessment(c,1)["hard_gates"])
	assert(not Network.referral_ready(Pro.assessment(c,1),17,85.0,1,95.0))
	p["appearances"]["T3"]=25
	for row in p["history"]: row["rating"]=0.8
	assert(not Pro.assessment(c,1)["hard_gates"])
	for row in p["history"]: row["rating"]=1.25; row["tier"]="T1"
	assert(not Pro.assessment(c,1)["hard_gates"])
	print("PASS: Tier-2 weights Elo and requires 18 lower-tier maps plus recent lower-tier performance")
	var a:=person("a",1200)
	var b:=person("b",2500)
	for i in range(5): Parties.interact(a,b,1,2,true,true)
	assert(Parties.friends(a,b))
	var ended:=false
	for day in range(28,449,28):
		if Parties.review(a,b,day)=="FORMER": ended=true
	assert(ended and not Parties.friends(a,b) and Parties.bond(a,b)==Parties.bond(b,a))
	for i in range(20): Parties.interact(a,b,500,2)
	assert(Parties.friends(a,b))
	var mate:=person("mate",1300,"POL")
	a["career_life"]["club"]="POL"
	Parties.interact(a,mate,1,2,true,true)
	var before:=Parties.bond(a,mate)
	for day in range(28,729,28): Parties.review(a,mate,day)
	assert(Parties.bond(a,mate)==before)
	print("PASS: neglected friendships fade, clubmates persist, reunion works and bonds remain symmetric")
	var career:=Data.fresh_career()
	World.ensure_world(career)
	var ps:=Pro.state(career)
	var tag:=str(Data.scene_rosters()[0]["teams"][0]["tag"])
	var deal:=Pro.terms(tag)
	deal["start"]=1
	deal["end"]=200
	deal["win_bonus"]=1
	ps["contract"]=deal
	ps["confidence"]=100
	var cups:=Cups.state(career)
	cups["next_start"]=3
	cups["events"]=[]
	var count:=0
	for day in range(1,57):
		if not Activity.regular_fixture(career,day).is_empty(): count+=1
	assert(count>=10 and count<=18,"Expected regular non-cup match windows")
	assert(not Activity.regular_fixture(career,21).is_empty(),"Third Sunday should add a fixture")
	assert(Activity.regular_fixture(career,14).is_empty(),"Ordinary Sunday must remain free")
	var reserve_career: Dictionary = {}
	var reserve := Generations.state(reserve_career)
	reserve["elo_removed"]=100
	reserve["elo_added"]=98
	var winners := [{"id":"npc_0001"},{"id":"npc_0002"},{"id":"npc_0003"}]
	var deltas := {"npc_0001":25,"npc_0002":25,"npc_0003":25}
	Generations.recycle_win(reserve_career,deltas,winners)
	assert(deltas["npc_0001"]==26 and deltas["npc_0002"]==26 and deltas["npc_0003"]==25)
	assert(Generations.ledger_adjustment(reserve_career)==0)
	Generations.recycle_win(reserve_career,deltas,winners)
	assert(deltas["npc_0001"]==26 and int(reserve["elo_recycled"])==2)
	# Day 8 is a Monday after the first cup. Real calendar settlement.
	career["day"]=8
	cups["last_day"]=7
	cups["next_start"]=17
	assert(Cups.player_reserve(career,8)==1)
	var fixture:=Activity.regular_fixture(career,8)
	assert(fixture["tag"]!=fixture["opponent"])
	var clock:=Clock.state(career)
	clock["minute"]=990
	assert(not Clock.begin(career,"TRAINING"))
	Clock.advance(career,90,false)
	assert(int(ps["matches"])==1 and int(ps["tournament_maps"])==0)
	assert(int(clock["energy"])==80 and int(clock["matches"])==1)
	assert(ps["history"][0]["tournament"]=="Regular club fixture")
	assert(Cups.player_reserve(career,8)==0)
	Cups.advance(career,true)
	assert(int(ps["matches"])==1,"Duplicate scheduled official map")
	var restored: Dictionary=JSON.parse_string(JSON.stringify(career))
	Cups.advance(restored,true)
	assert(int(Pro.state(restored)["matches"])==1)
	print("PASS: regular official map in real calendar, energy, archive, no cup rewards and reload idempotency; windows=",count)
	quit()
