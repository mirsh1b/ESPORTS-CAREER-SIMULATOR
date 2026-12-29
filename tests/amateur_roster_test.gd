extends SceneTree
const Game = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Pro = preload("res://scripts/pro_career.gd")
const R = preload("res://scripts/amateur_roster.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")

func _initialize() -> void:
	var c := Game.fresh_career()
	World.ensure_world(c)
	var social := Rules.social(c)
	var ids: Array = social["friends"].slice(0,4)
	assert(ids.size()==4)
	assert(R.invite(c,str(ids[0]))=="LOCKED")
	c["matches"] = 10
	assert(not Pro.create_amateur(c,"No Consent"))
	for raw in ids:
		var id := str(raw)
		Dialogue.bond(social,id)["trust"] = 90
		var result := ""
		for attempt in range(10):
			c["day"] = 1+attempt*7
			result = R.invite(c,id)
			if result=="ACCEPTED": break
			assert(result=="DECLINED",result)
			assert(R.invite(c,id)=="COOLDOWN")
		assert(result=="ACCEPTED")
		assert(R.invite(c,id)=="MEMBER")
	assert(R.members(c).size()==4)
	var draft_copy: Dictionary = JSON.parse_string(JSON.stringify(c.get("pro_career",{})))
	assert(draft_copy["amateur_draft"]["members"].size()==4)
	assert(not Pro.create_amateur(c,"x"))
	assert(Pro.create_amateur(c,"Night Shift"))
	assert(R.active(c) and R.members(c).size()==4)
	assert(not Pro.create_amateur(c,"Duplicate"))
	assert(R.match_reason(c).is_empty())
	_check_terms(c,str(ids[0]))
	var departing := Accounts.owner(c,str(ids[0]))
	departing["career_life"]["club"]="TEST"
	assert(R.match_reason(c)=="ROSTER CHANGED")
	R.reconcile(c)
	assert(R.members(c).size()==3 and R.match_reason(c)=="INCOMPLETE")
	assert(not Pro.amateur_match(c,123))
	assert(Pro.state(c)["amateur"]["departures"].size()==1)
	assert(R.invite(c,str(ids[0]))=="PRO CLUB")
	Pro.state(c)["contract"]={"tag":"TEST","tier":"T3"}
	R.reconcile(c)
	assert(not R.active(c) and Pro.state(c)["amateur"]["archived"])
	print("PASS explicit consent, cooldown, saved draft, founding, roster vacancy, transfer conflict and archive")
	quit()

func _check_terms(c: Dictionary,id: String) -> void:
	var market=preload("res://scripts/club_market.gd")
	var team: Dictionary=c.pro_career.amateur
	var start:=int(c.day)
	var end:=R.Commitment.until_day(team,id)
	assert(end==start+int(R.draft(c).requests[id].days) and end>=start+3)
	var copy: Dictionary=JSON.parse_string(JSON.stringify(team))
	assert(R.Commitment.until_day(copy,id)==end)
	c.day=start+1
	assert(R.Commitment.protected_ids(c,c.day).size()==4)
	assert(not market.free_agents(c,false).any(func(p):return p.id==id))
	var before: Dictionary=team.commitments.duplicate(true)
	assert(R.renew_term(c,id,99)!="ACCEPTED" and team.commitments==before)
	c.day=end
	assert(not R.Commitment.protected_ids(c,c.day).has(id))
	assert(market.free_agents(c,false).any(func(p):return p.id==id))
	assert(R.renew_term(c,id,3)=="ACCEPTED")
	assert(R.Commitment.until_day(team,id)==end+3)
	assert(R.renew_term(c,id,3)=="LOCKED")
	var veteran:={"skill":58,"career_life":{"pro_maps":20}}
	var rookie:={"skill":58,"career_life":{}}
	assert(R.Commitment.proposal(veteran,1200,70,0,9,false).days<=7)
	assert(R.Commitment.proposal(veteran,1200,70,0,9,false,1).days==0)
	assert(R.Commitment.proposal(rookie,1200,70,0,9,false).days==28)
	assert(R.Commitment.proposal(rookie,1200,70,0,9,true).days<28)
	rookie.skill=80
	assert(R.Commitment.proposal(rookie,1200,70,0,9,false).days<=7)
	assert(R.Commitment.until_day({"created":20,"roster":[id]},id)==23)
	print("PASS agreed terms, market exclusion, expiry, renewal, former pros, rookies and save compatibility")
