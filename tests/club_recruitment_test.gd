extends SceneTree

const Market=preload("res://scripts/club_market.gd")
const Review=preload("res://scripts/club_scout_review.gd")
const Board=preload("res://scripts/club_scout_board.gd")
const Vacancy=preload("res://scripts/club_scout_vacancy.gd")
const DAY=200

# Independent weekly decisions, no calendar advancement. Only the test
# archive is synthetic. The market, scouts, contracts and ledgers are real.
func _person(c:Dictionary,id:String,role:String)->Dictionary:
	var p:={"id":id,"name":id,"preferred_role":role,"skill":74.0,"elo":2400,
		"career_life":{"events":[],"club":"","mix":"","pro_maps":12}}
	c.faceit_players.append(p)
	return p

func _fixture()->Dictionary:
	var s:={"startup_schema_v2":true,"staff_slots_v1":true,"club_role_schema_v1":true,
		"club_role_training_v1":true,"salary_distribution_v1":true,"team_friend_links_v1":true,"clubs":{},"news":[]}
	var c:={"day":DAY,"club_market":s,"faceit_players":[],"pro_stats":{"maps":[]},"tournaments":{"clubs":{"AUR":{"titles":4}}}}
	var tags:=["AUR","NTH"]
	for tag in Market.Data.club_tags():
		if not tag in tags: tags.append(tag)
	for tag in tags:
		var b:={"tag":tag,"tier":2 if tag=="AUR" else 0,"cash":700000,"income":0,"ledger":[],"roster":[],"transfer_in":0,"transfer_out":0}
		s.clubs[tag]=b
		for role in Market.Roles.ROLES:
			var id:="npc_%d"%(910000+c.faceit_players.size())
			_person(c,id,role)
			b.roster.append({"id":id,"role":role,"signed_day":1,"end":300,"daily":25,"buyout":875,"form":1.0,"maps":10})
	return c

func _entry(b:Dictionary)->Dictionary:
	for d in b.roster:
		if d.role=="ENTRY": return d
	return {}

func _evidence(c:Dictionary,id:String,tag:String,tier:String,rating:float)->void:
	var archive:Array=c.pro_stats.maps
	for i in 10:
		var rows:=[]
		for j in 10:
			var player:=id if j==0 else "fixture_%d_%d"%[archive.size(),j]
			rows.append([player,player,int(j>=5),14,13,4,1250,6,14,rating if j==0 else 1.0,"ENTRY" if j==0 else "RIFLER"])
		archive.append({"id":archive.size()+1,"day":DAY-10+i,"a":tag,"b":"POL","tier":tier,"event":"LEAGUE",
			"map":"MIRAGE","score_a":13,"score_b":9,"rounds":22,"rows":rows})

func _review(c:Dictionary)->void:
	Market._market_day(c,DAY,Market._profile_index(c))
	var seen:={}
	for b in c.club_market.clubs.values():
		assert(b.roster.size()>=5 and b.roster.size()<=7)
		for d in b.roster:
			assert(not seen.has(d.id))
			seen[d.id]=true

func _contracts()->void:
	var c:=_fixture()
	var club:Dictionary=c.club_market.clubs.AUR
	var d:=_entry(club)
	d.form=0.64
	_evidence(c,d.id,"AUR","T1",0.63)
	var w:=Review.window(c,DAY)
	assert(Market._early_review(w,"AUR",d))
	assert(not Market._early_review(w,"NTH",d))
	var short_window:={"official":{d.id:w.official[d.id].slice(0,4)}}
	assert(Market._early_review(short_window,"AUR",d))
	short_window.official[d.id].pop_back()
	assert(not Market._early_review(short_window,"AUR",d))
	d.maps=7
	assert(not Market._early_review(w,"AUR",d))
	d.maps=10
	var expiring:=c.duplicate(true)
	var old:=_entry(expiring.club_market.clubs.AUR)
	old.end=DAY
	_review(expiring)
	assert(old.end==DAY+14 and old.daily==25 and old.signed_day==1)
	var no_cover:=c.duplicate(true)
	_review(no_cover)
	assert(_entry(no_cover.club_market.clubs.AUR)==d)
	var reserve:=c.duplicate(true)
	var sub:=_person(reserve,"npc_920002","ENTRY")
	reserve.club_market.clubs.AUR.roster.append(Market._new_deal(sub,2,"ENTRY",DAY-5))
	_review(reserve)
	assert(_entry(reserve.club_market.clubs.AUR).id==sub.id)
	var replacement:=_person(c,"npc_920000","ENTRY")
	_evidence(c,replacement.id,"VRS001","T1",1.35)
	_review(c)
	assert(_entry(club).id==replacement.id and club.roster.size()==5)
	assert(c.club_market.news.any(func(x):return x.kind=="RELEASE" and x.id==d.id))
	print("PASS: early termination, short extension, protected five and single move")

func _sale()->void:
	var c:=_fixture()
	var buyer:Dictionary=c.club_market.clubs.AUR
	var seller:Dictionary=c.club_market.clubs.NTH
	var star:=_entry(seller)
	_evidence(c,star.id,"NTH","T3",1.25)
	var need:=Vacancy.position(Vacancy.plan(c,buyer,DAY),"ENTRY")
	var prior:={"day":DAY-7,"work":{},"official":{}}
	var desk:=Board.transfer_round(prior,buyer,need)
	assert(not Board.transfer_ready(desk,prior,"AUR",star.id,2))
	Board.publish(prior,buyer)
	var blocked:=c.duplicate(true)
	_review(blocked)
	assert(_entry(blocked.club_market.clubs.NTH).id==star.id and blocked.club_market.clubs.AUR.transfer_out==0)
	var backup:=_person(c,"npc_920001","ENTRY")
	_evidence(c,backup.id,"VRS041","T3",1.09)
	var poor:=c.duplicate(true)
	poor.club_market.clubs.NTH.cash=0
	_review(poor)
	assert(_entry(poor.club_market.clubs.NTH).id==star.id and poor.club_market.clubs.AUR.transfer_out==0)
	_review(c)
	assert(buyer.roster.any(func(d):return d.id==star.id))
	assert(_entry(seller).id==backup.id and seller.roster.size()==5)
	assert(buyer.transfer_out>0 and buyer.transfer_out==seller.transfer_in and buyer.cash+seller.cash==1400000)
	print("PASS: starter buyout, same-role successor, failed negotiations and balanced ledgers")

func _priority()->void:
	var c:=_fixture()
	var player:=_person(c,"npc_920005","ENTRY")
	_evidence(c,player.id,"VRS041","T3",0.76)
	var w:=Review.window(c,DAY)
	var weak:=Review.report(w,player)
	assert(weak.pro==10 and not Review.signing_standard(w,weak,2,"AUR"))
	# Even an excellent mixed average cannot erase a poor official series.
	weak.mean=1.30
	var strong:=weak.duplicate(true)
	strong.pro_mean=1.25
	strong.mean=0.95
	for tier in [1,2]:
		assert(Review._base(strong,{"elo":2300},"ENTRY",tier,0)>Review._base(weak,{"elo":4000},"ENTRY",tier,0))
	print("PASS: verified professional form takes priority over FACEIT in T1/T2")

func _backing()->void:
	assert(Market.sponsor_daily({"tag":"VRS026","tier":1})>Market.SPONSOR[1])
	assert(Market.sponsor_daily({"tag":"BCG","tier":1})>Market.SPONSOR[1])
	assert(Market.sponsor_daily({"tag":"AUR","tier":0})>Market.SPONSOR[0])
	assert(Market.prestige("NTH",{"NTH":2})==Market.prestige("AUR",{}))
	var c:=_fixture()
	var seller:Dictionary=c.club_market.clubs.NTH
	var buyer:Dictionary=c.club_market.clubs.AUR
	var star:=_entry(seller)
	var weak:=_entry(buyer)
	star.form=1.28
	weak.form=0.65
	_evidence(c,star.id,"NTH","T3",1.28)
	_evidence(c,weak.id,"AUR","T1",0.65)
	var veteran:=_person(c,"npc_920008","ENTRY")
	veteran.career_life.pro_rating_sum=12.6
	_review(c)
	assert(_entry(buyer).id==star.id and buyer.roster.size()==5)
	assert(_entry(seller).id==veteran.id and _entry(seller).end==DAY+28)
	assert(buyer.transfer_out==star.buyout and buyer.transfer_out==seller.transfer_in)
	assert(c.club_market.news.any(func(x):return x.kind=="RELEASE" and x.id==weak.id))
	print("PASS: sponsor, full buyout, same-day replacement and veteran bridge")

func _legacy_bcg()->void:
	var c:=_fixture()
	var seller:Dictionary=c.club_market.clubs.NTH
	var buyer:Dictionary=c.club_market.clubs.BCG
	buyer.tier=1
	var awp:Dictionary=seller.roster.filter(func(d):return d.role=="AWP")[0]
	var p:Dictionary=Market._profile_index(c)[awp.id]
	p.id="npc_0043"
	awp.id=p.id
	awp.form=1.12
	p.paid_move_lock_until=DAY+1
	var backup:=_person(c,"npc_920011","AWP")
	backup.career_life.pro_rating_sum=13.0
	for d in buyer.roster: d.bcg_cover=true
	_review(c)
	assert(buyer.bcg_recruitment_v1.reviews[p.id].status=="LOCKED")
	assert(buyer.transfer_out==0)
	p.paid_move_lock_until=DAY
	_review(c)
	assert(buyer.bcg_recruitment_v1.reviews[p.id].status=="SIGNED")
	assert(buyer.roster.size()==5 and buyer.roster.any(func(d):return d.id==p.id and d.role=="AWP"))
	assert(seller.roster.size()==5 and seller.roster.any(func(d):return d.id==backup.id))
	assert(buyer.transfer_out==awp.buyout and seller.transfer_in==awp.buyout)
	var restored:Dictionary=JSON.parse_string(JSON.stringify(c))
	var reloaded:Dictionary=Market.state(restored).clubs.BCG
	assert(not reloaded.bcg_recruitment_v1.pending.has(p.id))
	assert(reloaded.bcg_recruitment_v1.until==DAY+112)
	print("PASS: named bid, transfer lock, replacement, reload")

func _initialize()->void:
	_legacy_bcg()
	_backing()
	var w:={"titles":{"AUR":4}}
	var r:={"pro":8,"pro_mean":0.97,"division":2.0}
	assert(Review.signing_standard(w,r,2,"NVP") and not Review.signing_standard(w,r,2,"AUR"))
	r.pro_mean=0.77
	assert(not Review.signing_standard(w,r,1,"NVP"))
	print("PASS: tier and club standards")
	_priority()
	_contracts()
	_sale()
	quit(0)
