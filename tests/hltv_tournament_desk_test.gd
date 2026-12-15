extends SceneTree

const Desk=preload("res://scripts/tournament_ui.gd")
const Result=preload("res://scripts/tournament_result_ui.gd")
const Playoffs=preload("res://scripts/hltv_playoff_desk.gd")
const Links=preload("res://scripts/hltv_tournament_report_routes.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Projection only: no career bootstrap, match simulation or disk writes.
	var group:={"a":"SPIRIT","b":"NAVI","day":20,"a_maps":1,"b_maps":0,"maps":[{"map":"NUKE","a":16,"b":12}],"winner":"SPIRIT"}
	var e:={"name":"Premier Cup","tier":"T1","edition":2,"start":20,"teams":["NAVI","SPIRIT","G2"],"matches":[group],"finalists":["SPIRIT","NAVI"]}
	var pending:={"a":"NAVI","b":"SPIRIT","day":23,"final":true,"tier":"T1","edition":2,"maps":[{"map":"MIRAGE","a":6,"b":16}],
		"wins_a":0,"wins_b":1,"rng":"secret","result":{"map":"UNSETTLED","secret_score":99}}
	var other: Dictionary=pending.duplicate(true)
	other["edition"]=1
	other["result"]={"map":"OTHER"}
	var slots:=Desk._pro_schedule(e,{"pending_series":[other,pending]},[])
	assert(slots.size()==4 and int(slots[3]["day"])==23)
	assert(str(slots[0]["match"]["a"])=="SPIRIT","Recorded BO1 orientation was flipped")
	assert(slots[1]["match"].is_empty() and not bool(slots[1]["live"]),"An open fixture got an invented score")
	var live: Dictionary=slots[3]["match"]
	assert(bool(slots[3]["live"]) and live["maps"].size()==1)
	assert(not live.has("result") and not live.has("rng"),"An unannounced result leaked")
	assert(str(live["maps"][0]["map"])=="MIRAGE" and int(live["b_maps"])==1)
	assert(not Desk._map_in_progress({"pending_series":[other]},e),"A matching day from an older edition looked live")
	var saved_map:={"a":"NAVI","b":"SPIRIT","tier":"T1","day":24,"event":"Premier Cup"}
	assert(Links._identity_date(saved_map,"SPIRIT","NAVI","T1",23,true,"Premier Cup"),"The final can finish after midnight")
	assert(not Links._identity_date(saved_map,"SPIRIT","NAVI","T2",23,true,"Premier Cup"),"Other-tier match reused")
	assert(not Links._identity_date(saved_map,"SPIRIT","NAVI","T1",23,false,"Premier Cup"),"BO1 cannot borrow tomorrow's record")
	assert(not Links._identity_date(saved_map,"SPIRIT","NAVI","T1",23,true,"Masters Cup"),"Other-edition title leaked")
	var archived:={"name":"Premier Cup","tier":"T1","edition":1,"start":9,"matches":[{"final":true,"day":12}]}
	assert(Desk._end_day(archived)==12 and Desk._end_day({"start":20,"format":"PLAYOFF_8"})==0)
	assert(Desk._newest({"archive":[archived]},{"archive":[{"start":10,"results":[{"round":1,"day":17}]}]})["start"]==10)
	var open:={"results":[{"round":0,"a":2,"b":3,"score":"13:9"},{"round":0,"a":1,"b":0,"score":"16:14"}]}
	assert(Desk._open_result(open,0,[0,1])["score"]=="16:14","Amateur semifinal attached a foreign score")
	assert(Result.standings([{"a":"NAVI","b":"SPIRIT","a_maps":0,"b_maps":1,"maps":[null]}]).is_empty(),"Bad legacy evidence generated a group table")
	var seven:={"id":"pro-cup/v1/22/t3","tier":"T3","edition":8,"format":"PLAYOFF_8","start":22,"end":25,"qualifier_day":21,"days":[22,23,25],"teams":[],"matches":[],
		"qualifiers":[{"id":"qual-1","day":21,"a":"NAVI","b":"SPIRIT","status":"PENDING"}]}
	assert(Playoffs.published_dates(seven)=={"QUALIFIER":21,"QF":22,"SF":23,"FINAL":25})
	var boxes:=Desk._playoff_slots(seven)
	assert(boxes.size()==7 and Playoffs.stage_slots(boxes,"QF").size()==4 and Playoffs.stage_slots(boxes,"SF").size()==2)
	assert(str(boxes[0]["a"]).is_empty(),"Before qualifier settlement there are no seeded clubs")
	var qjob:={"tier":"T3","edition":0,"regular":true,"day":21,"qualifier_id":"qual-1","a":"SPIRIT","b":"NAVI","result":{"future_winner":"SPIRIT"}}
	assert(Desk._playoff_live({"pending_series":[qjob]},seven)["qualifiers"].has("qual-1"),"A real regular qualifier did not appear live")
	assert(Playoffs.receipts({"matches":[{"id":"dup"},{"id":"dup"}]}).is_empty(),"Two identical slot IDs were combined")
	print("PASS hltv_tournament_desk: edition, dates, settled evidence, legacy archive")
	quit()
