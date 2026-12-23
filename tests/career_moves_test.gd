extends SceneTree
const Market=preload("res://scripts/club_market.gd")
const Data=preload("res://scripts/game_data.gd")
const Pro=preload("res://scripts/pro_career.gd")
const Fixture=preload("res://tests/club_scout_fixture.gd")

func _initialize() -> void:
	var d:={"end":70,"signed_day":1,"maps":2,"daily":20,"buyout":700,"role":"ENTRY"}
	var p:={"id":"npc_check"}
	assert(Market.move_reason(p,d,27,0,1,10)=="")
	assert(Market.move_reason(p,d,29,0,1,10)=="ROTATION")
	assert(Market.move_reason(p,d,29,0,1,2)=="")
	assert(Market.move_reason(p,d,56,0,0,2)=="EXPIRING")
	assert(Market.move_reason(p,d,70,0,1,2)=="")
	assert(Market.negotiate_move(d,56,0,1,"EXPIRING",100,1400,6).is_empty())
	assert(Market.negotiate_move(d,56,0,1,"EXPIRING",10,20000,6).is_empty())
	var terms:=Market.negotiate_move(d,56,0,1,"EXPIRING",100,20000,6)
	assert(terms.counter and terms.fee>terms.initial_bid and terms.fee<700 and terms.daily==100)
	print("PASS move windows, refusal, wage and counteroffer")
	var c:=Data.fresh_career()
	Pro.state(c)
	Fixture.ranked(c,15,1.25)
	Pro._world_script().ensure_world(c)
	var m:=Market.state(c)
	var idx:=Market._profile_index(c)
	var seller: Dictionary={}
	var deal: Dictionary={}
	for b in m.clubs.values():
		for member in b.roster: member.end=110
		if b.tier!=0 or not seller.is_empty(): continue
		for member in b.roster:
			if b.roster.filter(func(v):return v.role==member.role).size()<2 or not Market.transfer_eligible(idx[member.id],member,70,0): continue
			seller=b
			deal=member
			break
	assert(not deal.is_empty())
	var prospect: Dictionary=idx[deal.id]
	prospect.skill=99.0
	prospect.preferred_role=deal.role
	prospect.role_skills={deal.role:99.0}
	prospect.elo=3900
	var archive: Array=[]
	for i in range(12):
		var rows: Array=[]
		var elo: Dictionary={}
		for j in range(10):
			var id: String=deal.id if j==0 else "npc_test_%d"%j
			rows.append([id,id,int(j>=5),14,13,4,1250,6,14,1.65 if j==0 else 1.0,deal.role if j==0 else "RIFLER"])
			elo[id]=3300 if j>=5 else 2400
		archive.append({"id":i+1,"day":58+i,"a":seller.tag,"b":"OTHER","tier":"T3","event":"LEAGUE","map":"MIRAGE","score_a":13,"score_b":9,"rounds":22,"rows":rows,"faceit_elo":elo})
	c.pro_stats={"maps":archive}
	c.day=70
	m.last_day=69
	m.last_market=63
	for b in m.clubs.values():
		if b.tier!=1: continue
		b.cash=1000000
		for member in b.roster:
			if member.role==deal.role: member.form=0.8; member.maps=8
	Market.advance(c)
	var transfers: Array=m.news.filter(func(n):return n.kind=="TRANSFER" and n.id==prospect.id)
	assert(transfers.size()==1)
	var move: Dictionary=transfers[0]
	var owners: Array=[]
	for b in m.clubs.values():
		for member in b.roster:
			if member.id==prospect.id:
				owners.append(b.tag)
				assert(member.daily==move.agreement.daily and member.buyout==member.daily*35)
				assert(int(prospect.paid_move_lock_until)==member.end)
				assert(Market.move_reason(prospect,member,member.end-1,b.tier,2,20)=="")
	assert(owners==[move.to] and prospect.career_life.club==move.to and seller.tag==move.from)
	assert(seller.transfer_in==move.fee and m.clubs[move.to].transfer_out==move.fee)
	print("PASS transfer ",move)
	quit()
