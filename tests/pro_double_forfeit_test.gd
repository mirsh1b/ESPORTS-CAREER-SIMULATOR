extends SceneTree
# Isolated bracket fixtures, no clock advancement or simulated results.
const Cups=preload("res://scripts/tournaments.gd")
const S=Cups.Schedule
const C=S.Circuit
const Desk=preload("res://scripts/hltv_playoff_desk.gd")
var serial:=0

func _fixture(circuit: bool) -> Dictionary:
	var e:=S.circuit_draft(45,1,"T2") if circuit else S.draft(45,1,"T2")
	e.status="BRACKET"
	e.invite_ranks={}
	e.invite_points={}
	for i in (16 if circuit else 8):
		var tag:="Team%d"%i
		e.teams.append(tag)
		e.table[tag]={"wins":0,"losses":0,"round_diff":0}
		e.invite_ranks[tag]=i+1
		e.invite_points[tag]=0
	if circuit: e.direct=e.teams.duplicate()
	return e

func _state(e: Dictionary) -> Dictionary:
	var s:={"clubs":{},"archive":[],"events":[e],"pending_series":[]}
	for tag in e.teams:
		s.clubs[tag]={"series":0,"wins":0,"maps_won":0,"maps_lost":0}
	return s

func _fixture_result(box: Dictionary,both: bool=false) -> Dictionary:
	var wins:=0 if both else int((box.best_of+1)/2)
	var maps:=[]
	for i in wins:
		serial+=1
		maps.append({"map_id":serial,"a":13,"b":9})
	return {"id":box.id,"day":box.day,"stage":box.stage,"slot":box.slot,"best_of":box.best_of,
		"a":box.a,"b":box.b,"a_maps":wins,"b_maps":0,"winner":"" if both else box.a,
		"maps":maps,"round_diff":wins*4,"forfeit":both,"final":box.stage=="FINAL","player_tag":""}

func _playoff(clocked: bool) -> void:
	var e:=_fixture(false)
	var s:=_state(e)
	var qf:=S.series_on(e,e.days[0])
	for i in 3: Cups._record(s,e,_fixture_result(qf[i]))
	assert(S.series_on(e,e.days[1])[1].state=="WAITING")
	Cups._record(s,e,_fixture_result(qf[3],true))
	# Restore a save with no explicit bye flags on the old double forfeit.
	var restored: Dictionary=JSON.parse_string(JSON.stringify(s))
	s=restored
	e=s.events[0]
	var day:=int(e.days[1])
	var sf:=S.series_on(e,day)
	assert(sf[0].state=="READY" and sf[1].state=="BYE")
	assert(S.maps_on(e,sf[1].a,day)==0)
	Cups._record(s,e,_fixture_result(sf[0]))
	var before: Dictionary=s.clubs.duplicate(true)
	var c:={"tournaments":s,"day":day}
	for i in 2: await Cups._advance_playoff(c,s,e,day,false,null,clocked)
	assert(s.clubs==before and not e.finished and e.matches.size()==6 and s.archive.is_empty())
	var bye: Dictionary=e.matches.back()
	assert(bye.bye and bye.maps.is_empty() and bye.winner==sf[1].a)
	var receipt:=Desk.match_for(S.series_on(e,day)[1],Desk.receipts(e))
	assert(receipt==bye and Desk._status(sf[1],receipt)=="Без соперника")
	var final: Dictionary=S.series_on(e,e.end)[0]
	assert(final.state=="READY" and final.b==bye.winner)
	var result:=_fixture_result(final)
	Cups._record(s,e,result)
	e.finished=true
	e.status="COMPLETE"
	e.champion=result.winner
	e.runner_up=result.b
	assert(Cups._archive_final_day(e,"T2",int(e.start))==e.end)
	assert(S.semifinal_losers(e).size()==1)
	bye.winner="Team0"
	assert(Cups._archive_final_day(e,"T2",int(e.start))==0)
	print("PASS playoff double absence, independent branch, reload, no extra stats, clocked=",clocked)

func _circuit(drop_stage: String) -> void:
	var e:=_fixture(true)
	var s:=_state(e)
	var byes:=0
	for day in e.days:
		for box in S.series_on(e,day):
			assert(box.state in ["READY","BYE"])
			var m: Dictionary
			if box.state=="BYE":
				byes+=1
				m=C.Outcomes.advance(box)
				assert(m.maps.is_empty())
				for tag in [box.a,box.b]:
					if tag!="": assert(S.maps_on(e,tag,day)==0)
			else:
				m=_fixture_result(box,box.stage==drop_stage and box.slot==0)
			Cups._record(s,e,m)
			if m.final:
				e.status="COMPLETE"
				e.finished=true
				e.champion=m.winner
				e.runner_up=m.b if m.winner==m.a else m.a
	assert(byes>0 and e.matches.size()==27 and C.valid(e,{}))
	for f in C.fixtures(s,e.days[3]): assert(f.tag!="" and f.opponent!="")
	var altered: Dictionary=e.duplicate(true)
	for m in altered.matches:
		if m.get("bye",false):
			m.a_maps=1
			break
	assert(not C.valid(altered,{}))
	print("PASS GSL routing, no invented loser or map, stage=",drop_stage)

func _reasons() -> void:
	var p:={"id":"npc_0000","retired_day":1}
	var c:={"faceit_players":[p],"club_market":{"clubs":{"A":{"roster":[{"id":p.id}]}}}}
	var short:=Cups._shortages(c,5,1110,[],"A","B",[1,2,3,4],[1,2,3,4,5])
	assert(short.size()==1 and short.A.ready==4 and short.A.minute==1110)
	var hint:=Desk._shortage_text({"shortages":short})
	assert("A · собрались 4 из 5" in hint and "завершил карьеру" in hint)
	assert(Desk._shortage_text({}).is_empty())
	var e:=_fixture(false)
	var s:=_state(e)
	var qf:=S.series_on(e,e.days[0])
	var single:=_fixture_result(qf[0],true)
	single.winner=single.b
	Cups._record(s,e,single)
	Cups._record(s,e,_fixture_result(qf[1]))
	var sf:=S.series_on(e,e.days[1])
	assert(sf[0].state=="READY" and sf[0].a==single.b and sf[1].state=="WAITING")
	print("PASS one-sided walkover, missing receipts and recorded availability")

func _no_finalist() -> void:
	var e:=_fixture(false)
	var s:=_state(e)
	var c:={"tournaments":s,"day":e.end}
	for day in e.days:
		for box in S.series_on(e,day):
			var m:=_fixture_result(box,box.stage=="FINAL")
			Cups._record(s,e,m)
			if not m.final: continue
			for i in 2: Cups._finish(c,s,e,m)
	assert(e.finished and e.status=="CANCELLED" and e.champion=="" and e.reason=="NO_FINAL_WINNER")
	assert(s.archive.size()==1 and s.archive[0].matches.size()==7)
	assert(Cups._archive_final_day(e,"T2",int(e.start))==0)
	print("PASS double absence in final, no invented champion, archive exactly once")

func _initialize() -> void:
	_no_finalist()
	_reasons()
	await _playoff(false)
	await _playoff(true)
	for stage in ["OPEN","LOWER","UPPER","DECIDER","QF","SF"]: _circuit(stage)
	quit()
