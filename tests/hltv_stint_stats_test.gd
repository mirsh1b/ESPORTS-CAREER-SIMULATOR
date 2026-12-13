extends SceneTree

# Fixed archive, no clock, career generation or match simulation.
const Stint=preload("res://scripts/hltv_statistics/stint_stats.gd")
const Dossier=preload("res://scripts/identity_pro_dossier.gd")

func _map(serial: int,day: int,club: String,kills: int,side: int=0) -> Dictionary:
	var rows:=[]
	for i in 10:
		var id:="player" if i==side*5 else "member"+str(i)
		rows.append([id,"SameNick",i/5,kills,10,5,1200,5,10,1.25,"RIFLER"])
	return {"id":serial,"day":day,"a":club,"b":"B","map":"NUKE","event":"Masters Cup",
		"tier":"T2","score_a":16,"score_b":4,"rounds":20,"rows":rows,"series_id":"series-"+str(day)}

func _project(c: Dictionary,lineup: Array) -> void:
	var archive:Dictionary=c.pro_stats
	var before:=c.duplicate(true)
	var cache:={"archive":archive,"valid":Dossier.valid_maps(c)}
	Stint.fill(Stint.Periods.new(c),cache,"A",lineup)
	assert(before==c,"Must not touch the recorded maps or any deal")

func _initialize() -> void:
	var lineup:=[{"id":"player","maps":777,"rating":9.0},{"id":"unused"},{"id":"unknown"}]
	var c:={"day":8,"club_market":{"clubs":{"A":{"roster":[
		{"id":"player","signed_day":4,"end":10},
		{"id":"unused","signed_day":2,"end":11},
		{"id":"unknown","end":11}]}}},
		"pro_stats":{"serial":5,"discarded":0,"maps":[
			_map(1,1,"A",50),_map(2,3,"C",47),_map(3,4,"A",20),_map(4,4,"A",10),_map(5,5,"A",60,1)]}}
	_project(c,lineup)
	var p:Dictionary=lineup[0]
	assert(p.club_matches==1 and p.maps==2,"A BO3 is one match; count only the two maps on the right side since the transfer")
	assert(p.kd==1.5 and p.avg_kills==15.0 and p.adr==60.0 and p.rating==1.25)
	assert(lineup[1].club_matches==0 and lineup[1].maps==0 and not lineup[1].has("rating"))
	assert(not lineup[2].has("maps") and not lineup[2].has("club_matches"))
	c.club_market.clubs.A.roster[0].signed_day=6
	_project(c,lineup)
	assert(p.maps==0 and p.club_matches==0 and not p.has("kd"),"Returning to the same team starts a new period")
	c.club_market.clubs.A.roster[0].signed_day=4
	c.pro_stats.maps=c.pro_stats.maps.slice(2)
	c.pro_stats.discarded=2
	_project(c,lineup)
	assert(not p.has("maps") and not p.has("club_matches"),"The first remaining day could be split")
	c.pro_stats.discarded=0
	c.pro_stats.serial=3
	c.pro_stats.maps[0].rows[0][0]="you"
	c.pro_stats.maps[1].rows[0][0]="you"
	c.pro_career={"contract":{"tag":"A","start":1,"end":30},"last_loan_day":3}
	var human:=[{"id":"you"}]
	_project(c,human)
	assert(not human[0].has("maps"),"Missing return from loan cannot be inferred")
	c.dynamic_career={"events":[{"kind":"LOAN ENDED","detail":"A","day":4}]}
	_project(c,human)
	assert(human[0].club_matches==1 and human[0].maps==2 and human[0].stint_start==4)
	print("PASS: HLTV current stint, BO3, side, transfer, missing data, split archive, loan, unchanged source")
	quit()
