extends SceneTree
const Data=preload("res://scripts/game_data.gd")
const Pro=preload("res://scripts/pro_career.gd")
const Fixture=preload("res://tests/club_scout_fixture.gd")
const Review=preload("res://scripts/club_scout_review.gd")
const Market=preload("res://scripts/club_market.gd")
const Tryouts=preload("res://scripts/club_tryouts.gd")

func _initialize() -> void:
	var young:={"development":{"age":17}}
	assert(Review.youth_interest(young,0,0)==3.0)
	assert(Review.youth_interest(young,1,0)==0.0 and Review.youth_interest(young,0,1)==0.0)
	assert(Review.youth_interest({"development":{"age":22}},0,0)==0.0)
	var c:=Data.fresh_career()
	c.day=30
	c.elo=4500
	c.matches=20
	c.skill=40.0
	var s:=Pro.state(c)
	Fixture.ranked(c,20,1.4)
	Pro._world_script().ensure_world(c)
	var p:=Pro._scout_player(c)
	var r:=Review.report(Review.window(c,c.day,true),p)
	var role:=str(p.preferred_role)
	assert(Review.ranked_trial(r,role,1,c.day))
	assert(not Review.ranked_trial(r,role,2,c.day))
	assert(not Review.ranked_trial(r,role,1,c.day+15))
	var weaker:=r.duplicate(true)
	weaker.performances[role].opponent_sum=1500.0*weaker.performances[role].opponents
	assert(not Review.ranked_trial(weaker,role,1,c.day))
	assert(Review.ranked_trial(weaker,role,0,c.day))
	var short:=r.duplicate(true)
	short.ranked=14
	assert(not Review.ranked_trial(short,role,1,c.day))
	var one_day:=r.duplicate(true)
	one_day.performances[role].days={30:true}
	assert(not Review.ranked_trial(one_day,role,1,c.day))
	var boundary:=r.duplicate(true)
	boundary.role_sum[role]=1.20*boundary.by_role[role]
	boundary.performances[role].opponent_sum=2000.0*boundary.performances[role].opponents
	assert(Review.ranked_trial(boundary,role,1,c.day))
	var changed: Dictionary=c.profile_match_archive.identity_by_match
	var saved:=changed.duplicate(true)
	for key in changed: changed[key]["you"]["account_uid"]="old_account"
	var invalid:=Review.report(Review.window(c,c.day,true),p)
	assert(invalid.ranked==0 and not Review.ranked_trial(invalid,role,0,c.day))
	c.profile_match_archive.identity_by_match=saved
	print("PASS ranked evidence, opponent strength, dates, ownership and T1 exclusion")
	_rank_boundary(c,p,role)
	Fixture.rotation(c,1)
	s.next_scout=c.day
	Pro.scout(c)
	assert(not s.invitations.is_empty() and s.offers.is_empty())
	var tag:=str(s.invitations[0].tag)
	assert(Market.club(c,tag).tier==1)
	assert("FACEIT" in Pro.ScoutDesk.note(s,tag).reason)
	assert(Pro.start_trial(c,tag))
	for i in range(3):
		Pro.record(c,true,{"player_rating":1.45,"won":true,"opponent":"TEST","map":"MIRAGE","our_score":13,"enemy_score":8})
	assert(s.trial.offer)
	assert(Pro.sign(c))
	assert(s.contract.tier=="T2")
	print("PASS FACEIT to T2 trial and signed contract")
	_parallel_trials()
	_entry_level()
	_npc(1,20,1.35)
	_npc(0,8,1.13)
	quit()

func _rank_boundary(c: Dictionary,p: Dictionary,role: String) -> void:
	var probe:=c.duplicate()
	probe.faceit_players=[]
	probe.faceit_accounts=c.faceit_accounts.duplicate()
	probe.faceit_accounts.npc={}
	for i in range(99):
		probe.faceit_players.append({"id":"npc_%04d"%i,"elo":4600})
	probe.faceit_players.append({"id":"hidden","elo":5000,"faceit_no_account":true})
	var edge:=Review.report(Review.window(probe,c.day,true),p)
	assert(Review.ranked_trial(edge,role,1,c.day))
	# At equal Elo the NPC ID sorts before "you" on the global ladder.
	probe.faceit_players.append({"id":"npc_tie","elo":4500})
	var outside:=Review.report(Review.window(probe,c.day,true),p)
	assert(not Review.ranked_trial(outside,role,1,c.day))
	assert(Review.ranked_trial(outside,role,0,c.day))
	probe.faceit_accounts.own={"main":c.faceit_accounts.own.main.duplicate()}
	probe.faceit_accounts.own.main.data={"elo":4500}
	probe.faceit_accounts.own.alt_1={"owner":"you","data":{}}
	probe.faceit_accounts.active="alt_1"
	probe.elo=5000
	assert(not Review.report(Review.window(probe,c.day,true),p).t2_access)
	probe.pro_career=c.pro_career.duplicate()
	probe.pro_career.matches=1
	assert(Review.report(Review.window(probe,c.day,true),p).t2_access)
	print("PASS T2 ranks 100/101, ties, hidden accounts, main account and past official maps")

func _entry_level() -> void:
	var c:=Data.fresh_career()
	c.day=30
	c.skill=40.0
	c.matches=8
	c.elo=1850
	var s:=Pro.state(c)
	Fixture.ranked(c,8,1.12)
	Pro._world_script().ensure_world(c)
	Fixture.rotation(c,0)
	s.next_scout=c.day
	assert(not Pro.assessment(c,0).eligible)
	Pro.scout(c)
	assert(not s.invitations.is_empty() and s.offers.is_empty())
	var tag:=str(s.invitations[0].tag)
	assert(Market.club(c,tag).tier==0 and Pro.start_trial(c,tag))
	for i in range(3):
		Pro.record(c,true,{"player_rating":1.3,"won":true,"opponent":"TEST","map":"MIRAGE","our_score":13,"enemy_score":8})
	assert(s.trial.offer and Pro.sign(c) and s.contract.tier=="T3")
	print("PASS FACEIT to T3 without a hidden skill threshold")

# A second participant in the verified FACEIT fixtures is a real free agent.
# No referral, club contract, trial or pro appearance is supplied to the market.
func _npc(tier: int,games: int,rating: float) -> void:
	var c:=Data.fresh_career()
	c.day=30
	c.elo=2300
	c.matches=games
	Fixture.ranked(c,games,1.0)
	Pro._world_script().ensure_world(c)
	var s:=Market.state(c)
	var p: Dictionary={}
	for person in Market.free_agents(c,false):
		var life: Dictionary=person.get("career_life",{})
		if not str(life.get("mix","")).is_empty() or not str(life.get("club","")).is_empty(): continue
		if person.get("faceit_no_account",false) or not Market.LinkConnections.npc_pro_linkable(person): continue
		if int(life.get("pro_maps",0))!=0: continue
		p=person
		break
	assert(not p.is_empty())
	p.history=[]
	p.elo=4500 if tier==1 else 2300
	p.matches=games
	p.skill=42.0
	p.preferred_role="AWP"
	c.preferred_role="AWP"
	var archive: Dictionary=c.profile_match_archive
	for record in c.faceit_history:
		var mid:=str(record.profile_match_id)
		var card: Dictionary=archive.maps[mid]
		var stamp: Dictionary=archive.identity_by_match[mid]
		stamp.erase("npc_scout_fixture_1")
		stamp[p.id]={"operator_id":p.id,"owner_id":p.id,"slot":p.id,"nick":p.name,"account_uid":p.get("faceit_account_uid","faceit_primary_"+p.id)}
		var row: Dictionary=card.scoreboard[1]
		row.id=p.id
		row.role="AWP"
		row.rating=rating
		var saved:=row.duplicate()
		saved.merge({"day":card.day,"map":card.map,"profile_match_id":mid,"won":true,"rounds":23,"score":"13:10"})
		p.history.append(saved)
	Fixture.rotation(c,tier)
	var index:=Market._profile_index(c)
	var proof:=Review.report(Review.window(c,c.day),p)
	assert(proof.pro==0 and proof.ranked==games)
	if tier==1:
		assert(Review.ranked_trial(proof,"AWP",tier,c.day))
		p.elo=100
		var window:=Review.window(c,c.day)
		var outside:=Review.report(window,p)
		assert(not Review.in_field(outside,"AWP",c.day,tier,0))
		assert(Market._find_candidate([p],"AWP",1,0.0,c,window).is_empty())
		var veteran:=p.duplicate()
		veteran.career_life=p.get("career_life",{}).duplicate()
		veteran.career_life.pro_maps=1
		assert(Review.report(Review.window(c,c.day),veteran).t2_access)
		assert(Review.ranked_trial(outside,"AWP",0,c.day))
		p.elo=4500
		print("PASS NPC outside top 100 excluded from T2 only")
	Market._market_day(c,c.day,index)
	var offers: Array=s.clubs.values().filter(func(b):return b.get("tryout",{}).get("id")==p.id)
	var deals: Array=s.clubs.values().filter(func(b):return b.roster.any(func(d):return d.id==p.id))
	print("NPC T",3-tier," trials ",offers.map(func(b):return b.tag)," signed ",deals.map(func(b):return b.tag))
	assert(offers.size()==1 and deals.is_empty())
	var b: Dictionary=offers[0]
	assert(b.tier==tier and b.tryout.role=="AWP")
	var team:={"key":b.tag,"ids":[],"roles":{}}
	for d in b.roster.slice(0,5):
		team.ids.append(d.id)
		team.roles[d.id]=d.role
	var visiting:=Tryouts.visiting(c,team,c.day)
	assert(visiting.get("trial_id")==p.id)
	for i in range(3):
		Tryouts.record(c,visiting,0,{"start_minute":600+100*i,"map":"NUKE","won":true,
			"scoreboard":[{"id":p.id,"team":0,"role":"AWP","rating":1.4,"kills":22,"deaths":16}]},c.day)
	assert(b.tryout.maps.size()==3)
	var w:=Review.window(c,c.day+7)
	w.taken={}
	w.work={"ids":{},"roles":[],"with_maps":0,"with_official":0}
	var bad:=b.duplicate(true)
	for m in bad.tryout.maps: m.rating=0.7
	assert(not Tryouts.review(c,s,bad,w,Market.free_agents(c,false),index))
	assert(bad.last_tryout.decision=="Не прошёл просмотр")
	assert(Tryouts.review(c,s,b,w,Market.free_agents(c,false),index))
	assert(b.roster.any(func(d):return d.id==p.id and d.role=="AWP"))
	print("PASS free FACEIT NPC, T",3-tier," tryout, rejection and signing")

func _parallel_trials() -> void:
	var c:=Data.fresh_career()
	c.day=30
	c.elo=4500
	c.matches=20
	var s:=Pro.state(c)
	Fixture.ranked(c,20,1.4)
	Pro._world_script().ensure_world(c)
	Fixture.rotation(c,1)
	Fixture.rotation(c,0)
	s.next_scout=c.day
	Pro.scout(c)
	var tiers: Array=s.invitations.map(func(x):return x.scout_fit.tier)
	assert(tiers.size()<=3 and "T2" in tiers and "T3" in tiers,str(tiers))
	var lower: Dictionary=s.invitations[tiers.find("T3")]
	var tag:=str(s.invitations[tiers.find("T2")].tag)
	assert(Pro.start_trial(c,tag))
	for map_name in ["MIRAGE","NUKE","ANCIENT"]:
		Pro.record(c,true,{"player_rating":0.65,"won":false,"opponent":"TEST","map":map_name,"our_score":8,"enemy_score":16})
	assert(s.trial.is_empty() and lower in s.invitations and s.t3_review_day==31)
	var reports: Array=c.player_mail.messages.filter(func(x):return x.subject=="TRIAL_REPORT")
	assert(reports.size()==1)
	for value in ["MIRAGE","NUKE","ANCIENT","0.650","8:16","TEST"]:
		assert(value in reports[0].detail)
	var regular:=int(s.next_scout)
	c.day=31
	Pro.scout(c)
	assert(not s.has("t3_review_day") and s.next_scout==regular)
	assert(lower in s.invitations and s.invitations.size()<=3)
	assert(s.invitations.any(func(x):return x.tag!=lower.tag and x.scout_fit.tier=="T3"))
	print("PASS simultaneous T2/T3, coach letter and independent T3 follow-up")
