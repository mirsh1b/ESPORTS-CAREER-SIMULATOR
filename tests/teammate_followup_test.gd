extends SceneTree
const Data=preload("res://scripts/game_data.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const Fixture=preload("res://tests/club_scout_fixture.gd")
const World=preload("res://scripts/faceit_world.gd")
const Invites=preload("res://scripts/faceit_rules/invites.gd")
const Contacts=preload("res://scripts/faceit_npc_contacts.gd")

func _initialize() -> void:
	var c:=Data.fresh_career()
	Fixture.ranked(c,15,1.25)
	World.ensure_world(c)
	var s:=Rules.social(c)
	c.day=2
	c.calendar={"minute":1080}
	var peers: Array=[]
	for p in c.faceit_players:
		if p.id in s.friends or not Contacts.original(p) or Rules.presence(c,p.id)!="ONLINE": continue
		peers.append(p)
		if peers.size()==12: break
	assert(peers.size()==12)
	c.day=1
	for p in peers:
		var id: String=p.id
		p.elo=c.elo
		s.shared_matches[id]={"played":1,"wins":1}
		s.impressions[id]={"party_day":1,"party_impact":0.65}
		var stamp:={"slot":id,"operator_id":"you","owner_id":id,"account_uid":Contacts.uid(p)}
		Invites.remember_teammate(c,s,id,stamp)
		assert(not s.get(Invites.FOLLOW_UP,{}).has(id))
		stamp.operator_id=id
		Invites.remember_teammate(c,s,id,stamp)
		assert(Invites.follow_up_chance(c,s,id,1080)==0.0)
	c.day=2
	var first: String=peers[0].id
	assert(Invites.follow_up_chance(c,s,first,2520)>0.0)
	s.muted.append(first)
	assert(Invites.follow_up_chance(c,s,first,2520)==0.0)
	s.muted.erase(first)
	var received:=false
	for minute in range(480,1440,120):
		c.calendar.minute=minute
		if not Rules.process_reciprocal_invite(c): continue
		var id: String=s.invites[0]
		assert(id not in s.friends and s.requeue_offers.has(id))
		assert(not s.requeue_until.has(id))
		assert(Rules.consume_invite(c,id,true,true))
		assert(s.requeue_until.has(id) and id not in s.friends)
		assert(not Rules.process_reciprocal_invite(c))
		received=true
		break
	assert(received)
	c.day=5
	assert(Invites.follow_up_chance(c,s,first,6840)==0.0)
	print("PASS recent teammates, account consent, temporary invitation and expiry")
	quit()
