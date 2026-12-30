extends SceneTree
const Cups=preload("res://scripts/tournaments.gd")
const S=Cups.Schedule
const C=S.Circuit
const D=Cups.Data
const Dates=preload("res://scripts/career_dates.gd")
var serial:=0

func _initialize()->void:
	var first:=C.anchor(45)
	var majors:={}
	var editions:={}
	while first<=730:
		var y:=int(Dates.date(first).year)
		for delta in range(-1,6): assert(not C.Phase.offseason(first+delta))
		if C.major(first): majors[y]=int(majors.get(y,0))+1
		editions[y]=int(editions.get(y,0))+1
		first=C.anchor(first+7)
	assert(majors[2027]==2 and majors[2028]==2)
	print("PASS: calendar dates ",editions," majors ",majors)
	_run(45,1)
	_run(C.anchor(183),2)
	quit()

func _run(start:int,n:int)->void:
	var c:={"day":start-1,"tournaments":{}}
	var s:=Cups.state(c)
	s.pro_calendar={"version":1,"first_anchor":start}
	s.edition=n-1
	var rows:=Cups._rank_rows(s,D.scene_rosters(),{})
	S.create_circuit(s,start,rows)
	if n==1: _estimate_four_weeks(s,rows)
	var before:=serial
	var counts:={}
	for phase in range(-1,6):
		var day:=start+phase
		c.day=day
		var used:={}
		var fixtures:=Cups.Activity.regular_fixtures(c,day)
		assert(fixtures.size()==(5 if phase==-1 else (12 if phase==3 else 0)))
		for f in fixtures:
			for tag in [f.tag,f.opponent]:
				assert(not used.has(tag))
				used[tag]=true
				assert(Cups.Activity.regular_fixture(c,day,tag).tag==tag)
			if phase!=-1: continue
			var q:=S.qualifier(s,f.tier,day,f.tag,f.opponent)
			serial+=1
			var result:={"a":f.tag,"b":f.opponent,"a_maps":1,"b_maps":0,"winner":f.tag,"maps":[{}]}
			assert(S.settle_qualifier(s,{"day":day,"tier":f.tier,"qualifier_id":q.id},result,serial))
			Cups._seed_results(s,f.tier)
		for e in s.events:
			assert(e.teams.size()==16)
			for box in S.series_on(e,day):
				assert(box.state=="READY")
				var games:=int((box.best_of+1)/2)
				if phase>=3: assert(box.best_of==(5 if phase==5 and e.major else 3))
				for tag in [box.a,box.b]:
					assert(not used.has(tag))
					used[tag]=true
					assert(S.maps_on(e,tag,day)==box.best_of)
					counts[tag]=int(counts.get(tag,0))+1
				var upset:=n==2 and int(box.slot)%2==0
				var maps:=[]
				for i in games:
					serial+=1
					maps.append({"map_id":serial,"a":9 if upset else 13,"b":13 if upset else 9})
				var result:={"a":box.a,"b":box.b,"a_maps":0 if upset else games,"b_maps":games if upset else 0,"winner":box.b if upset else box.a,"id":box.id,"day":day,
					"stage":box.stage,"best_of":box.best_of,"slot":box.slot,"final":box.stage=="FINAL","round_diff":(-4 if upset else 4)*games,"maps":maps}
				Cups._record(s,e,result)
				Cups._record(s,e,result)
				if box.stage=="FINAL":
					e.champion=result.winner
					e.runner_up=box.a if upset else box.b
					e.status="COMPLETE"
					e.finished=true
		s.events=JSON.parse_string(JSON.stringify(s.events))
		print("DRAW_PHASE ",n," stage=",phase," clubs=",used.size()," receipts=",serial-before)
	assert(counts.size()==48)
	for tag in counts: assert(counts[tag]>=2 and counts[tag]<=6)
	var admitted:={}
	for e in s.events:
		assert(e.matches.size()==27 and C.valid(e,{}))
		for tag in e.teams:
			assert(not admitted.has(tag))
			admitted[tag]=true
	assert(not Cups.Divisions._collect(s.events,n,s.clubs).is_empty())
	assert(not Cups._world_points(s.events,start+5).is_empty())
	var wrong_feed:Array=s.events.duplicate(true)
	var lower:Dictionary=wrong_feed[0]
	var ids:Array=lower.feeds
	var temp:String=lower.lower_seeds[ids[0]]
	lower.lower_seeds[ids[0]]=lower.lower_seeds[ids[1]]
	lower.lower_seeds[ids[1]]=temp
	assert(Cups.Divisions._collect(wrong_feed,n,s.clubs).is_empty())
	var forged:Dictionary=s.events[0].duplicate(true)
	forged.matches[-1].maps[0].map_id=forged.matches[0].maps[0].map_id
	assert(Cups._world_points([forged],start+5).is_empty())
	print("PASS: 48 participants, 81 GSL and playoff series, JSON, rank, promotion evidence, no overlaps")

# Estimate only. Every side has 50% map odds, including in the qualifiers.
func _estimate_four_weeks(s:Dictionary,rows:Array)->void:
	var divisions:={}
	var sizes:={"T1":0,"T2":0,"T3":0}
	var maps:={"T1":0.0,"T2":0.0,"T3":0.0}
	var per_entry:={}
	var fallback:={}
	for row in rows:
		divisions[row.tag]=row.tier
		sizes[row.tier]+=1
	for e in s.events:
		var total:=8.0 # Four extra BO1 fixtures between eliminated teams.
		for box in C.bracket(e):
			total+=2.0*{1:1.0,3:2.5,5:4.125}[box.best_of]
		per_entry[e.tier]=total/16.0
		for id in e.feeds: fallback[id]=e.tier
	for e in s.events:
		for tag in e.direct: maps[divisions[tag]]+=per_entry[e.tier]
		for q in e.qualifiers:
			for tag in [q.a,q.b]:
				maps[divisions[tag]]+=1.0+0.5*(per_entry[e.tier]+per_entry.get(fallback.get(q.id),0.0))
	for tier in sizes:
		var forecast:float=(3*maps[tier]+3*16)/sizes[tier]
		assert(forecast>={"T1":18,"T2":22,"T3":25}[tier] and forecast<={"T1":30,"T2":35,"T3":40}[tier])
		print("ESTIMATE ",tier," maps/club/28d (three standard draws, three league dates): %.2f"%forecast)
