extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const Staff = preload("res://scripts/club_staff.gd")
const Market = preload("res://scripts/club_market.gd")
const Life = preload("res://scripts/living_world.gd")
const Amateur = preload("res://scripts/amateur_roster.gd")
const UI = preload("res://scripts/club_staff_ui.gd")
const Lookup = preload("res://scripts/russian_streamers.gd")

func _person(id: String,nickname: String,role: String) -> Dictionary:
	return {"id":id,"name":nickname,"elo":2400,"skill":75.0,"day":12,"preferred_role":role,
		"career_life":{"club":"","mix":"","offer":{},"events":[],"pro_maps":12}}

func _fresh_clubs() -> void:
	var c:=Data.fresh_career()
	for i in range(300):
		var member:=_person("npc_%04d"%(i+400),"Candidate%d"%i,Market.Roles.ROLES[i%5])
		member.erase("career_life")
		c.faceit_players.append(member)
	for id in Staff.COACH_CLUBS:
		var coach:=_person(str(id),"Coach"+str(id),"IGL")
		coach.elo=4000
		coach.erase("career_life")
		c.faceit_players.append(coach)
	var world:=Life.ensure(c)
	var clubs: Dictionary=Market.state(c).clubs
	var lookup:=Market.lineup_context(c,true)
	var used:={}
	for tag in Data.club_tags():
		var b: Dictionary=clubs[tag]
		assert(b.coach_id==world.clubs[tag].coach_id and b.scout_id==world.clubs[tag].scout_id)
		assert(b.roster.size()==6 and world.clubs[tag].roster.size()==6)
		for deal in b.roster:
			assert(not Staff.is_staff(deal.id) and not used.has(deal.id))
			used[deal.id]=true
		var five:=Market.lineup(c,tag,false,Callable(),lookup,true)
		assert(five.size()==5 and Market.ClubRoles.unique(five))
	for p in Market.free_agents(c): assert(not Staff.is_staff(p.id))
	print("STAFF fresh ",clubs.size()," clubs, ",used.size()," unique contracts and 5 roles each")

	# A legacy five with a coach as its only caller needs cover immediately.
	var target: Dictionary=clubs.VRX
	var four: Array=[]
	for deal in target.roster.slice(0,5):
		if deal.role!="IGL": four.append(deal)
	assert(four.size()==4)
	var coach_id:=Staff.coach_id("VRS005")
	target.roster=four+[{"id":coach_id,"role":"IGL","daily":200}]
	target.erase("coach_id")
	world.clubs.VRX.roster=target.roster.map(func(d): return d.id)
	c.club_market.erase("staff_slots_v1")
	world.erase("staff_slots_v1")
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	Life.ensure(restored)
	var five:=Market.lineup(restored,"VRX",false)
	assert(five.size()==5 and Market.ClubRoles.unique(five))
	for member in five: assert(not Staff.is_staff(member.id))
	assert(five.any(func(p):return p.role=="IGL" and p.get("medical_standin",false)))
	assert(restored.club_market.clubs.VRX.roster.size()==4)
	assert(Market.Vacancy.seats(restored,restored.club_market.clubs.VRX,12).occupied==4)
	assert(restored.club_market.clubs.VRS005.coach_id==coach_id)
	print("STAFF JSON restore and emergency IGL OK")

func _initialize() -> void:
	_fresh_clubs()
	var c:=Data.fresh_career()
	c.day=12
	var market:={"clubs":{},"startup_schema_v2":true,"salary_distribution_v1":true,
		"club_role_schema_v1":true,"club_role_training_v1":true,"team_friend_links_v1":true}
	c.club_market=market
	c.living_world={"clubs":{},"startup_schema_v3":true,"mixes":{}}
	for tag in Data.club_tags():
		market.clubs[tag]={"tag":tag,"tier":0,"roster":[]}
		c.living_world.clubs[tag]={"roster":[]}
	var ids:={}
	for tag in Data.club_tags():
		var pair:=Staff.slots(tag)
		assert(pair.size()==2 and pair[0].job=="Тренер" and pair[1].job=="Скаут")
		for slot in pair:
			if not slot.has("id"):
				assert(tag in ["VRS036","VRS011","BCG"] and slot.job=="Тренер")
				continue
			assert(Staff.is_staff(slot.id) and not ids.has(slot.id))
			ids[slot.id]=true
		assert(pair[1].id==Staff.Scouts.for_club(tag).id)
		if Staff.COACH_CLUBS.has(pair[0].get("id","")):
			var id:String=pair[0].id
			var nickname:String=Market.Nicknames.NAMES[11] if id=="npc_0011" else Lookup.roster_profile(id).name
			assert(pair[0].name==nickname)
			var p:=_person(id,"Другой ник","IGL")
			p.career_life.merge({"club":"POL","club_role":"IGL","club_tier":"T3","mix":"mix_1","offer":{"tag":"LBC"}},true)
			c.faceit_players.append(p)
	print("STAFF directory ",ids.size()," unique club contacts")
	var coach: String=Staff.coach_id("VRS005")
	var scout: String=Staff.Scouts.for_club("VRX").id
	var club: Dictionary=market.clubs.POL
	var world: Dictionary=c.living_world.clubs.POL
	var team: Array=[]
	for i in range(5):
		var id:="npc_%04d"%(800+i)
		var role:String=Market.Roles.ROLES[i]
		var p:=_person(id,"B1ad3" if i==0 else "Test%d"%i,role)
		p.career_life.club="POL"
		c.faceit_players.append(p)
		team.append(id)
		club.roster.append({"id":id,"role":role,"daily":20,"end":64,"form":1.0,"maps":3})
		world.roster.append(id)
	var clean: Array=club.roster.duplicate(true)
	club.roster.push_front({"id":coach,"role":"IGL","daily":95})
	club.roster.append({"id":scout,"role":"AWP","daily":90})
	club.captain=coach
	world.roster.push_front(coach)
	world.roster.append(scout)
	market.clubs.LBC.roster=[{"id":coach,"role":"RIFLER","daily":90}]
	c.living_world.mixes.mix_1={"roster":[coach,"npc_0850","npc_0851","npc_0852","npc_0853"],"role_plan_v1":{coach:"IGL"}}
	c.pro_career={"amateur":{"roster":[scout,"npc_0854"],"captain":scout},"amateur_draft":{"members":[coach]}}
	c.match_archive=[{"id":coach,"role":"IGL"}]
	market.scouting_v1={"boards":{"0":{"IGL":[{"id":coach},{"id":"npc_0800"}]}}}
	c.pro_career.amateur_draft.requests={"npc_0854":1}
	var snapshot:=c.duplicate(true)
	Life.ensure(c)
	Market.state(c)
	for tag in Data.club_tags():
		for b in [market.clubs[tag],c.living_world.clubs[tag]]:
			assert(b.coach_id==Staff.coach_id(tag) and b.scout_id==Staff.Scouts.for_club(tag).id)
	assert(club.roster==clean and world.roster==team and market.clubs.LBC.roster.is_empty())
	assert(club.captain==team[Market.Roles.ROLES.find("IGL")] and c.pro_career.amateur.captain=="npc_0854")
	assert(c.pro_career.amateur_draft.requests==snapshot.pro_career.amateur_draft.requests)
	assert(c.pro_career.amateur_draft.members.is_empty() and c.living_world.mixes.mix_1.roster.size()==4)
	assert(c.living_world.mixes.mix_1.role_plan_v1.is_empty() and c.living_world.mixes.mix_1.vacant_since==12)
	assert(c.match_archive==snapshot.match_archive and market.scouting_v1.boards["0"].IGL==[{"id":"npc_0800"}])
	assert(Market.wage_bill(c,"POL")==100 and Market.Vacancy.seats(c,club,12).occupied==5)
	for p in c.faceit_players.slice(0,4):
		assert(p.career_life.club=="" and p.career_life.club_role=="" and p.career_life.mix=="")
		assert(p.career_life.offer.is_empty() and p.career_life.pro_maps==12)
		assert(not Market.transfer_eligible(p,{"signed_day":1},150,0))
		assert(not Market.Academy.available(p,12) and not Amateur.membership_reason(c,p.id).is_empty())
	assert(Market.free_agents(c).is_empty())
	assert(Market.club(snapshot,"POL").roster==clean)
	var migrated:=c.duplicate(true)
	Market.state(c)
	Life.ensure(c)
	assert(c==migrated)
	print("STAFF migration, captain, payroll, eligibility and repeat load OK")
	var lineup:=Market.lineup(c,"POL",false)
	assert(lineup.size()==5 and Market.ClubRoles.unique(lineup))
	for member in lineup: assert(team.has(member.id))
	var people:=preload("res://scripts/link_people.gd")
	assert(people._coaches(c).size()==46 and Staff.Catalog.SCOUT_IDS.size()==2 and people._scouts(c).size()==49)
	assert(people.Occupations.describe({"id":coach},true).kind=="COACH")
	assert(Staff.coach_tag({"id":coach,"is_alias":true})=="")
	var parent:=Control.new()
	var strip:=UI.bar(parent,"VRS005")
	assert(strip.get_child_count()==2 and strip.get_node("ClubCoach").get_meta("staff_id")==coach)
	assert(strip.get_node("ClubScout").get_meta("staff_id")=="npc_scout_VRS005")
	parent.free()
	print("PASS club staff")
	quit()
