extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
const Profile = preload("res://scripts/dm_profile_view.gd")
const CareerDM = preload("res://scripts/dm_career.gd")

func _initialize() -> void:
	var s := {}
	var a := {"id":"you","name":"Human","weapon":"AK-47","joined_at":1}
	var b := {"id":"npc_test","name":"NPC","weapon":"AWP","joined_at":1}
	# Same observed K/D, but the NPC exceeded its actual expectation by more.
	for day in range(1,8):
		for i in range(3):
			CareerDM.record(s,a,"MIRAGE",day,15,[45,30,20],20,55.0,[40.0,74.0])
			CareerDM.record(s,b,"INFERNO",day,15,[45,30,20],20,75.0,[35.0,74.0])
		if day<7: assert(CareerDM.ladder(s,1).is_empty())
		var total: Array=s.career_seasons["1"].you.total
		Report.day(day,7,{"phase":"dm_qualification","minutes_total":total[0],"kills_total":total[1],"deaths_total":total[2]})
	var ranks := CareerDM.ladder(s,1)
	assert(ranks.size()==2 and ranks[0]["id"]=="npc_test")
	assert(int(ranks[0]["rank_days"])==7)
	assert(s["career_profiles"]["you"]["sessions"]==1)
	assert(s["career_profiles"]["you"]["total"]==[315,945,630,420])
	CareerDM.record(s,a,"MIRAGE",32,15,[10,20,5],20,55.0,[15.0,30.0])
	assert(CareerDM.ladder(s,32).is_empty() and CareerDM.ladder(s,1).size()==2)
	var f := {"balance":100}
	assert(CareerDM.buy(f,100,50) and int(f["balance"])==50)
	assert(not CareerDM.buy(f,101) and CareerDM.active(f,100))
	assert(not CareerDM.active(f,100+CareerDM.TERM))
	assert(CareerDM.buy(f,100+CareerDM.TERM) and int(f["balance"])==0)
	assert(not CareerDM.buy({"balance":49},0))
	var person := {}
	assert(CareerDM.report(person,s,"you",1)["reason"]=="INSUFFICIENT")
	for i in range(5): CareerDM.observe(person,{"rating":0.8,"won":false,"opening_win":1,"opening_loss":4},1)
	assert(CareerDM.report(person,s,"you",1)["reason"]=="OPENING")
	CareerDM.observe(person,{"profile_match_id":"unique","rating":1.0,"won":true},1)
	CareerDM.observe(person,{"profile_match_id":"unique","rating":1.0,"won":true},1)
	assert(person["dm_coach_matches"].size()==6)
	var saved: Dictionary=JSON.parse_string(JSON.stringify(s))
	assert(CareerDM.ladder(saved,1)[0]["id"]=="npc_test")
	var banned := {"day":7,"faceit_moderation":{"bans":{"npc_test":10}}}
	assert(CareerDM.ladder(saved,1,banned).size()==1)
	# Identical performance relative to expectations no longer erases K and K/D.
	assert(CareerDM.points({"total":[300,580,420,0],"expected":580.0,"exposure":974.4},1000)==1070)
	assert(CareerDM.points({"total":[300,250,750,0],"expected":250.0,"exposure":750.0},1000)==575)
	_check_monthly_scores()
	var legacy := {"career_seasons":{"1":{"you":{"name":"Human","total":[120,300,200,0],"weighted_k":300.0,"weighted_d":200.0}}}}
	CareerDM.migrate_rankings(legacy,12)
	assert(CareerDM.ladder(legacy,1).is_empty())
	assert(CareerDM.legacy_snapshot(legacy,1)["rows"].size()==1)
	assert(int(legacy["ranking_started_day"])==12)
	CareerDM.migrate_rankings(legacy,13)
	assert(int(legacy["ranking_started_day"])==12)
	# Expired provisional legacy data must never generate a fresh payout.
	var legacy_c := {"day":32,"pro_career":{"balance":0}}
	CareerDM.sync_awards(legacy_c,legacy,32)
	assert(int(legacy_c["pro_career"]["balance"])==0)
	assert(legacy["season_awards"]["archive"]["1"]["awards"].is_empty())
	# Month-end uses the same filtered standings as the live view.
	var payout_c := {"day":32,"pro_career":{"balance":0},"faceit_moderation":{"bans":{"npc_test":40}}}
	CareerDM.sync_awards(payout_c,saved,32)
	var final: Dictionary=saved["season_awards"]["archive"]["1"]
	assert(final["rows"].size()==1 and final["rows"][0]["id"]=="you")
	assert(final["awards"]=={"you":200} and final["paid_days"].has("you"))
	assert(int(payout_c["pro_career"]["balance"])==200)
	var restored: Dictionary=JSON.parse_string(JSON.stringify(saved))
	CareerDM.sync_awards(payout_c,restored,33)
	assert(int(payout_c["pro_career"]["balance"])==200)
	assert(int(restored["season_awards"]["earned"]["you"])==200)
	# Optional ranking accounting must not affect a single combat result.
	_check_kernel_accounting()
	print("PASS: DM career profiles, monthly ladder, exact purchases and evidence")
	quit()

func _check_monthly_scores() -> void:
	var human := {"name":"Игрок","total":[1500,5000,5000,0],"rank_days":7,"expected":5000.0,"exposure":10000.0,
		"rate_days":4,"rate_sum":2.0,"rate_sq":1.0}
	var npc := {"name":"Соперник","total":[300,1000,600,0],"rank_days":7,"expected":800.0,"exposure":1600.0,
		"rate_days":4,"rate_sum":2.0,"rate_sq":1.0}
	# Exercise each contribution independently, including the zero-death limit.
	assert(CareerDM.points(human,5000)==1550)
	assert(CareerDM.points(human,10000)==1050)
	var probe := human.duplicate(true)
	probe.total[2]=0
	probe.expected=2500
	assert(CareerDM.points(probe,5000)==1900)
	probe.expected=0
	assert(CareerDM.points(probe,5000)==2000)
	probe.rate_sq=2.0
	assert(CareerDM.points(probe,5000)==1900)
	probe.rate_days=2
	probe.rate_sum=1.0
	probe.rate_sq=0.5
	assert(CareerDM.points(probe,5000)==1900)
	probe.day_contacts=50
	assert(CareerDM.points(probe,5000)==2000)
	probe.total=[300,0,500,0]
	probe.expected=250
	assert(CareerDM.points(probe,0)==200)
	var banned := human.duplicate(true)
	banned.total[1]=20000
	var unqualified := banned.duplicate(true)
	unqualified.rank_days=6
	var c := {"day":31,"faceit_moderation":{"bans":{"npc_banned":32}},"pro_career":{"balance":0}}
	var book := {"you":human,"npc_test":npc,"npc_banned":banned,"npc_new":unqualified}
	var s := {"ranking_version":2,"ranking_started_day":1,"career_seasons":{"1":book}}
	var awards := CareerDM.award_state(s,1)
	var old := {"ranking_version":2,"rows":[{"id":"you","points":1021}],"awards":{"you":200},"paid_days":{"you":1},"notified":true}
	awards.archive["0"]=old.duplicate(true)
	CareerDM.migrate_rankings(s,31)
	assert(s.ranking_started_day==1 and s.ranking_version==3 and not s.has("legacy_career_seasons"))
	assert(CareerDM.ladder(s,0,c)==old.rows)
	var rows := CareerDM.ladder(s,1,c)
	assert(rows.size()==2 and rows[0].id=="you" and rows[0].points==1550 and rows[1].points==838)
	for i in rows.size():
		var shown := Profile.season(c,s,rows[i].id,1,31)
		assert(shown.rank==i+1 and shown.note=="Очки DM: %d"%rows[i].points)
	print("DM_MONTHLY 5000/5000=",rows[0].points," 1000/600=",rows[1].points)
	c.day=32
	c["skin_market"]={"npc":{"npc_test":{"balance":0}}}
	CareerDM.sync_awards(c,s,32)
	assert(awards.archive["0"]==old and awards.archive["1"].ranking_version==3)
	assert(awards.archive["1"].rows==rows and awards.archive["1"].awards.you==200)
	assert(c.pro_career.balance==200 and CareerDM.ladder(s,1,c)==rows)
	assert(c.skin_market.npc.npc_test.balance==120 and awards.pending.is_empty())
	CareerDM.sync_awards(c,s,33)
	assert(c.pro_career.balance==200 and c.skin_market.npc.npc_test.balance==120)

func _check_kernel_accounting() -> void:
	var kernel := preload("res://scripts/dm_combat_kernel.gd")
	var rows: Array=[]
	var powers := {}
	var prefix: Array[float]=[]
	var weights: Array[float]=[]
	var counts := {}
	var offsets := {"AK-47":0.0,"AWP":1.5,"Glock-18":-6.5}
	for i in range(6):
		var id := "npc_%d"%i
		var weapon: String=["AK-47","AWP","Glock-18"][i%3]
		rows.append({"id":id,"weapon":weapon,"hs_rate":0.2})
		powers[id]=65.0+float(offsets[weapon])
		prefix.append(float(i+1))
		weights.append(1.0)
		counts[id]=[0,0,0]
	var other_rows := rows.duplicate(true)
	var other_counts := counts.duplicate(true)
	var rng := RandomNumberGenerator.new()
	var other_rng := RandomNumberGenerator.new()
	rng.seed=1234
	other_rng.seed=1234
	var rank := {}
	kernel.roll(rows,powers,prefix,weights,6.0,120,rng,counts,false,{},{})
	kernel.roll(other_rows,powers,prefix,weights,6.0,120,other_rng,other_counts,false,{},{},rank,offsets)
	assert(counts==other_counts and rows==other_rows and rng.state==other_rng.state)
	var sum := 0.0
	for id in rank:
		var contacts := int(counts[id][0])+int(counts[id][1])
		assert(float(rank[id][0])>=0.0 and float(rank[id][0])<=float(contacts)+0.00001)
		assert(float(rank[id][1])>=0.0 and float(rank[id][1])<=float(contacts)+0.00001)
		sum+=float(rank[id][0])
	assert(is_equal_approx(sum,120.0))
