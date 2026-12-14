extends SceneTree

const GameData = preload("res://scripts/game_data.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Save = preload("res://scripts/save_manager.gd")
const Agents = preload("res://scripts/career_agents.gd")
const Market = preload("res://scripts/club_market.gd")

func _initialize() -> void:
	var c := GameData.fresh_career()
	var s := Pro.state(c)
	Pro.scout(c)
	assert(s["invitations"].is_empty())
	c["elo"] = 2100
	c["skill"] = 90.0
	c.erase("development")
	c["role_skills"] = {}
	c["matches"] = 15
	Pro.scout(c)
	assert(s["invitations"].is_empty(),"A match counter alone is not evidence")
	preload("res://tests/club_scout_fixture.gd").ranked(c,15,1.25)
	s["next_scout"]=c["day"]
	Pro.scout(c)
	assert(s["invitations"].size() >= 2)
	var tag := str(s["invitations"][0]["tag"])
	assert(Pro.team(tag)["tier"] == "T3")
	var review:=Pro.ScoutDesk.note(s,tag)
	assert(review["samples"]==15 and Pro.ScoutDesk.rows(s,review).size()==15)
	assert(Pro.ScoutDesk.status(c,tag,review)["key"]=="INVITE")
	assert(not Pro.ScoutDesk.rows(s,review)[0].has("account_uid"))
	assert(not Pro.ScoutDesk.same_binding(c,review),"A private link cannot reveal a scouting report in messages")
	var refusal: Dictionary={"club_scout_notes_v1":{}}
	refusal[Pro.ScoutDesk.NOTES][tag]=review.duplicate(true)
	var at:=int(c["day"])
	Pro.ScoutDesk.mark(refusal,tag,"DECLINED",at)
	assert(not Pro.ScoutDesk.can_review(refusal,tag,at+13,at+1))
	assert(not Pro.ScoutDesk.can_review(refusal,tag,at+14,at))
	assert(Pro.ScoutDesk.can_review(refusal,tag,at+14,at+1))
	assert(not Pro.ScoutDesk.stale({"day":at+29},tag,review).is_empty())
	assert(not Pro.sign(c))
	assert(Pro.start_trial(c, tag))
	assert(not Pro.start_trial(c, tag))
	var good := {"player_rating": 1.2, "won": true, "opponent": "TEST", "map": "MIRAGE", "our_score": 13, "enemy_score": 8}
	var bad := {"player_rating": 0.5, "won": false, "opponent": "TEST", "map": "MIRAGE", "our_score": 4, "enemy_score": 13}
	for i in range(3):
		Pro.record(c, true, good)
	assert(s["trial"]["offer"])
	assert(Pro.ScoutDesk.note(s,tag)["review_maps"].size()==3)
	assert(Pro.ScoutDesk.status(c,tag,Pro.ScoutDesk.note(s,tag))["key"]=="OFFER")
	assert(Pro.sign(c))
	assert(not Pro.sign(c))
	assert(s["contract"]["tier"] == "T3")
	c["day"] += 7
	Pro.tick(c)
	assert(int(s["balance"]) == int(s["contract"]["daily"])*7)
	Pro.tick(c)
	assert(int(s["balance"]) == int(s["contract"]["daily"])*7)
	var elo := int(c["elo"])
	var matches := int(c["matches"])
	var scene_before := float(c["development"].get("pro_game_xp",0.0))
	var npc_before := {}
	for p in c["faceit_players"]:
		npc_before[p["id"]]=float(p.get("development",{}).get("pro_game_xp",0.0))
	assert(Pro.play(c, false, 42))
	assert(float(c["development"]["pro_game_xp"])>scene_before,"Official player settlement must grant adaptation XP")
	var advanced := 0
	for p in c["faceit_players"]:
		if float(p.get("development",{}).get("pro_game_xp",0.0))>float(npc_before.get(p["id"],0.0)): advanced+=1
	assert(advanced==9,"Only the nine NPC participants should gain official XP")
	assert(int(c["elo"]) == elo and int(c["matches"]) == matches)
	assert(int(s["matches"]) == 1 and int(s["appearances"]["T3"]) == 1)
	assert(s["history"].size() == 4)
	for i in range(15):
		if int(s["bench_since"]) > 0:
			break
		Pro.record(c, false, bad)
	assert(int(s["bench_since"]) > 0)
	assert(not Pro.play(c, false, 42))
	for i in range(8):
		c["day"] += 1
		Pro.tick(c, 6)
	assert(int(s["bench_since"]) == 0)
	s["appearances"]["T3"] = 25
	s["tournament_maps"] = 15
	s["professionalism"] = 90
	c["development"]["consistency"] = 90
	for role in c["role_skills"]:
		c["role_skills"][role] = 95.0
	s["history"] = []
	for i in range(20):
		s["history"].append({"trial":false,"rating":1.25,"tier":"T3"})
	_supply_official_cards(c,tag,"T3")
	s["invitations"] = []
	s["offers"] = []
	s["next_scout"] = c["day"]
	Pro.scout(c)
	assert(not s["offers"].is_empty())
	tag = str(s["offers"][0]["tag"])
	assert(Pro.team(tag)["tier"] == "T2")
	assert(Pro.sign(c,tag))
	s["appearances"]["T2"] = 30
	for row in s["history"]: row["tier"]="T2"
	_supply_official_cards(c,tag,"T2")
	s["next_scout"] = c["day"]
	Pro.scout(c)
	assert(not s["offers"].is_empty())
	tag = str(s["offers"][0]["tag"])
	assert(Pro.team(tag)["tier"] == "T1")
	assert(Pro.sign(c,tag))
	var saves := Save.new()
	saves.save_path = "user://pro_test_%d.json" % Time.get_ticks_usec()
	assert(saves.save_career(c))
	var loaded := saves.load_career()
	assert(Pro.state(loaded)["contract"]["tier"] == "T1")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	saves.free()
	c["day"] = int(s["contract"]["end"])
	Pro.tick(c)
	assert(s["contract"].is_empty())
	_agent_regression(c)
	print("PASS: scouting gates, trial, contract, salary, official simulation, bench, recovery, transfers to T1, save and expiry.")
	quit()

# A direct offer now needs settled official evidence as well as the
# counters above. Use the same compact identity and map ledger as a career.
func _supply_official_cards(c: Dictionary,tag: String,tier: String) -> void:
	var board: Array=[]
	var left: Array=[]
	var right: Array=[]
	for i in range(10):
		var id:="you" if i==0 else "npc_fixture_%d"%i
		var member:={"id":id,"name":id,"team":int(i>=5),"elo":3000,"kills":17,"deaths":14,"assists":5,
			"role":str(c["preferred_role"]) if i==0 else "RIFLER","rating":1.25 if i==0 else 1.0}
		board.append(member)
		if i<5: left.append(member)
		else: right.append(member)
	for i in range(12):
		var result:={"scoreboard":board,"our_score":13,"enemy_score":8,"map":"MIRAGE"}
		var recorded:=Pro.ProStats.record(c,result,maxi(1,int(c["day"])-11+i),tag,"OPPONENT",tier,"LEAGUE",left,right)
		assert(recorded)

func _agent_regression(c: Dictionary) -> void:
	var s := Pro.state(c)
	var tag := str(GameData.scene_rosters()[0]["teams"][0]["tag"])
	Market.club(c,tag)["cash"] = 100000000
	var offer := Pro._offer(c,tag)
	s["offers"] = [offer]
	var base := Agents.baseline(offer)
	var daily := int(base["daily"])
	var bonus := int(base["bonus"])
	var duration := int(base["duration"])
	var buyout := int(base["buyout"])
	var expiry := int(offer["expires"])
	assert(Pro.hire_agent(c,"elite"))
	assert(not Pro.hire_agent(c,"local"))
	assert(not Pro.negotiate_terms(c,tag,daily,bonus,duration,buyout,expiry+1))
	assert(int(offer["rounds"])==0)
	assert(Pro.negotiate_terms(c,tag,daily,bonus,duration-7,roundi(buyout*0.85),expiry))
	assert(int(offer["duration"])==duration-7)
	assert(int(offer["buyout"])==roundi(buyout*0.85))
	assert(not Pro.negotiate_terms(c,tag,daily*10,bonus,duration,buyout,expiry))
	assert(int(offer["daily"])==daily and int(offer["rounds"])==2)
	assert(Pro.negotiate_terms(c,tag,daily+1,bonus,duration-7,roundi(buyout*0.85),expiry))
	assert(not Pro.negotiate_terms(c,tag,daily,bonus,duration,buyout,expiry))
	assert(Pro.dismiss_agent(c))
	assert(Pro.sign(c,tag))
	var deal: Dictionary = s["contract"]
	assert(int(deal["agent_fee"])==8 and int(deal["duration"])==duration-7)
	var gross := int(deal["daily"])*7
	var before := int(s["balance"])
	var fees := int(Agents.state(c)["fees_paid"])
	c["day"] += 7
	Pro.tick(c)
	assert(int(s["balance"])-before==gross-floori(gross*0.08))
	assert(int(Agents.state(c)["fees_paid"])-fees==floori(gross*0.08))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(c))
	assert(int(Pro.state(saved)["contract"]["agent_fee"])==8)
	assert(int(Agents.state(saved)["fees_paid"])==int(Agents.state(c)["fees_paid"]))
	var cost := int(deal["buyout"])
	var end_day := int(deal["end"])
	s["balance"] = maxi(0,cost-1)
	assert(not Pro.self_buyout(c,tag,end_day,cost))
	s["balance"] = cost+100
	assert(Pro.self_buyout(c,tag,end_day,cost))
	assert(int(s["balance"])==100 and s["contract"].is_empty())
	print("PASS: agent hiring, term negotiation, rejected counteroffers, locked commission, save/load and paid release.")
