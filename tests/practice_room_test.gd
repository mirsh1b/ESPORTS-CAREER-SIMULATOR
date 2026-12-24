extends SceneTree

const GameData = preload("res://scripts/game_data.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Market = preload("res://scripts/club_market.gd")
const Fixture = preload("res://tests/club_scout_fixture.gd")

const Action = preload("res://scripts/career/match_action.gd")
const Room = preload("res://scripts/team_scrims.gd")
const Page = preload("res://scripts/scrims_ui.gd")
const Team = preload("res://scripts/team_life.gd")

const Tryouts=Market.Tryouts
const Live=preload("res://scripts/pro_live_match_ui.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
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
	Fixture.ranked(c,15,1.25)
	Pro._world_script().ensure_world(c)
	Fixture.rotation(c,0)
	var social: Dictionary=Pro.Rules.social(c)
	for b in Market.state(c).clubs.values():
		if b.tier!=0 or b.roster.is_empty(): continue
		var member_id: String=b.roster[0].id
		social.shared_matches[member_id]={"played":3,"wins":2,"our_rating_sum":3.5,"recent":[{"day":c.day}]}
	s["next_scout"]=c["day"]
	Pro.scout(c)
	assert(s["invitations"].size() >= 2)
	var tag := str(s["invitations"][0]["tag"])
	assert(Action.new().execute(c,"scrim","MIRAGE")==Action.Outcome.BLOCKED)
	var sponsor: String=Market.state(c).clubs[tag].roster[0].id
	assert(s.invitations[0].get("recommended_by")==sponsor)
	assert(Tryouts.recommend_human(c,Market.state(c).clubs[tag]).get("recommended_by")==sponsor)
	social.blocked.append(sponsor)
	assert(Tryouts.recommend_human(c,Market.state(c).clubs[tag]).is_empty())
	social.blocked.erase(sponsor)
	assert(Pro.start_trial(c,tag))
	assert(s.trial.recommended_by==sponsor)
	social.shared_matches.clear()
	for i in 3:
		assert(Pro.play(c,true,133+i,false))
	print("TRIAL ",tag," ",Pro.ScoutDesk.note(s,tag).get("review_maps",[]).size()," offer ",s.trial.get("offer"))
	assert(Pro.sign(c))
	var calendar:=Room.Calendar.state(c)
	calendar.minute=600
	calendar.energy=100
	var before: Array=[c.elo,c.matches]
	var cmd:=Action.new()
	print("PRACTICE ",Room.key(c)," / ",Room.reason(c))
	assert(cmd.execute(c,"scrim","MIRAGE")==Action.Outcome.LIVE)
	var game=Control.new()
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1364,768)
	root.add_child(game)
	game.set_script(load("res://scripts/main.gd"))
	game.career=c
	game.page_container=VBoxContainer.new()
	root.add_child(game.page_container)
	game.page_container.size=Vector2(1280,640)
	Live.build(game,game.page_container,cmd.session,"PRE-MATCH")
	while not cmd.finished(): cmd.play_round()
	Live.refresh(game,game.page_container,cmd.session,"FINAL")
	Page.K.clear(game.page_container)
	assert(cmd.settle_live())
	assert(not cmd.settle_live())
	assert(cmd.participants.size()==10 and cmd.duration>0)
	var report: Dictionary=Team.summary(c,tag).history[0].report
	assert(report.board.size()==5 and report.opponent_board.size()==5)
	assert(report.round_log.size()==cmd.completed_rounds() and report.start_minute==600)
	assert(report.board.any(func(p):return p.id=="you"))
	assert([c.elo,c.matches]==before)
	print("PASS practice ",tag," ",report.own,":",report.enemy," ",report.opponent," rounds ",report.rounds)
	Page.build(game)
	await process_frame
	var desk: Control=game.page_container.get_node("PracticeRoom")
	assert(desk.find_children("*","OptionButton",true,false).size()==1)
	assert(desk.get_combined_minimum_size().x<=1280)
	print("PASS live view, practice desk and 1280px layout ",desk.get_combined_minimum_size())
	var deal: Dictionary=s.contract
	s.contract={}
	desk.refresh_from_clock()
	assert(desk.find_children("*","OptionButton",true,false).is_empty())
	assert(desk.find_children("*","Button",true,false).size()==1)
	s.contract=deal
	game.page_container.free()
	game.free()
	_npc(c)
	quit()


func _npc(c: Dictionary) -> void:
	# Supply three stamped ranked cards for one test free agent. The club,
	# invitation, trial boards and market decision come from production code.
	var s:=Market.state(c)
	var index:=Market._profile_index(c)
	var archive: Dictionary=preload("res://scripts/profile_match_archive.gd").state(c)
	var p: Dictionary={}
	for free in Market.free_agents(c):
		if not str(free.get("career_life",{}).get("mix","")).is_empty() or free.has("retired_day"): continue
		if free.get("career_life",{}).get("club","")!="": continue
		p=free
		break
	print("POOL ",Market.free_agents(c).size()," candidate ",p.get("id")," ",p.get("skill"))
	assert(not p.is_empty())
	p.skill=95.0
	p.elo=2600
	p.matches=100
	p.history=[]
	for record in c.faceit_history.slice(0,3):
		var mid: String=record.profile_match_id
		var card: Dictionary=archive.maps[mid]
		var stamp: Dictionary=archive.identity_by_match[mid]
		stamp.erase("npc_scout_fixture_1")
		stamp[p.id]={"operator_id":p.id,"owner_id":p.id,"slot":p.id,"nick":p.name,"account_uid":p.get("faceit_account_uid","faceit_primary_"+p.id)}
		var row: Dictionary=card.scoreboard[1]
		row.id=p.id
		row.role=p.preferred_role
		row.rating=1.38
		var saved:=row.duplicate()
		saved.merge({"day":card.day,"map":card.map,"profile_match_id":mid,"won":true,"rounds":23,"score":"13:10"})
		p.history.append(saved)
	var contacts:=Tryouts.Contacts.ensure(c)
	var mate: Dictionary=index[s.clubs[Room.key(c)].roster[0].id]
	Tryouts.Contacts._store(contacts,Tryouts.Contacts.uid(mate),Tryouts.Contacts.uid(p),
		{"trust":68,"games":3,"last_day":c.day,"wins":2,"tension":0,"status":"CONTACT"},c.day)
	var referrals:=Tryouts.recommendations(c,s.clubs[Room.key(c)],Tryouts.Contacts.index(c),index,c.day)
	assert(referrals.get(p.id,{}).get("id")==mate.id)
	var w:=Market.Review.window(c,c.day)
	print("ranked ",Market.Review.report(w,p).samples," role ",p.preferred_role)
	Market._market_day(c,c.day,index)
	var offers: Array=s.clubs.values().filter(func(b):return b.has("tryout"))
	print("NPC offers ",offers.size())

	assert(offers.size()==1)
	var club: Dictionary=offers[0]
	var t: Dictionary=club.tryout
	assert(t.id==p.id and t.maps.is_empty() and not club.roster.any(func(d):return d.id==p.id))
	Market._sync_life(c,s,c.day,index)
	var ctx:=Market.lineup_context(c)
	var tier: String=["T3","T2","T1"][int(club.tier)]
	for minute in range(600,1350,60):
		if t.maps.size()==3: break
		var base:=Room._entry(c,club.tag,tier,false,ctx,minute)
		if base.is_empty(): continue
		var home:=Tryouts.visiting(c,base,c.day)
		if not home.has("trial_id") or Team.lineup(c,home,c.day,[],minute).size()!=5: continue
		for rival in s.clubs.values():
			if rival.tag in [Room.key(c),club.tag] or rival.tier!=club.tier: continue
			var enemy:=Room._entry(c,rival.tag,tier,false,ctx,minute)
			if enemy.is_empty() or Team.lineup(c,enemy,c.day,[],minute).size()!=5: continue
			var plan:={"day":c.day,"sessions":[],"reserved":{},"ends":{},"by_person":{},"settled":false}
			Team.state(c).plan=plan
			Team._book(plan,"SCRIM",[home,enemy],minute,100,"SCRIM")
			Team.advance(c,c.day,false,null,true,minute)
			Team.finish_due(c,Team.LifeTime.stamp(c.day,minute+100))
			assert(t.maps.size()>0)
			break
	print("Completed ",t.maps.size())
	assert(t.maps.size()==3)
	var report: Dictionary=Team.summary(c,club.tag).history[0].report
	assert(report.round_log.size()==report.rounds)
	assert(report.board.any(func(row):return row.id==p.id))
	var pay:=Market.Review.window(c,c.day)
	pay.taken={}
	pay.work={"ids":{},"roles":[],"with_maps":0,"with_official":0}
	var declined:=club.duplicate(true)
	for m in declined.tryout.maps: m.rating=0.6
	assert(not Tryouts.review(c,s,declined,pay,Market.free_agents(c),index))
	assert(declined.last_tryout.decision=="Не прошёл просмотр")
	var signed:=Tryouts.review(c,s,club,pay,Market.free_agents(c),index)
	print("NPC ",club.tag," ",club.last_tryout.decision," rating ",club.last_tryout.rating)
	assert(signed==club.roster.any(func(d):return d.id==p.id))
	assert(not club.has("tryout"))
	print("PASS referrals, NPC trial, rejection and roster decision")
