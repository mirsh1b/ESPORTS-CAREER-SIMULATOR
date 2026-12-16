extends SceneTree
# Economic observations only. Canonical services on synthetic, isolated records.
# No user save, actual map simulation, period sweep, or launch of the UI.
const Data = preload("res://scripts/game_data.gd")
const Schema = preload("res://scripts/save_schema.gd")
const World = preload("res://scripts/faceit_world.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Schedule = preload("res://scripts/pro_cup_schedule.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Awards = preload("res://scripts/annual_awards.gd")
const Market = preload("res://scripts/club_market.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Scores = preload("res://scripts/match_score_rules.gd")
const Dates = preload("res://scripts/career_dates.gd")
const TimeModel = preload("res://scripts/life_activity_time.gd")
const Links = preload("res://tests/club_scout_fixture.gd")

const FIRST := 59
const FINAL := 62
const SIGNED_DAY := 46
const SHADOW := "res://tests/_club_cup_ledger_original.gd"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var c:=Data.fresh_career()
	c["world_seed"]=11072
	c["day"]=SIGNED_DAY
	c["elo"]=2100
	c["skill"]=88.0
	c["matches"]=15
	World.ensure_world(c,Callable(),false)
	Links.ranked(c,15,1.25)
	var s:=_week(c)
	var tag:=str(s["events"][0]["teams"][0])
	var signed:=_contract(c,tag)
	if signed.is_empty():
		push_error("Contract boundary checks did not finish")
		quit(1)
		return
	var before: Variant=null
	if "cup-ledger-ab" in OS.get_cmdline_user_args():
		before=load(SHADOW)
		if before==null or not before.can_instantiate():
			push_error("Missing exact original dispute-free cup source")
			quit(1)
			return
	for kind in ["immediate","overnight","legacy"]:
		if not await _case(signed,kind,before):
			push_error("Cup-ledger checks did not finish: "+kind)
			quit(1)
			return
	print("PASS: club signing, renewal, monthly boundary and exact cup-ledger receipts.")
	quit()

func _restored(c: Dictionary) -> Dictionary:
	var parsed: Variant=JSON.parse_string(JSON.stringify(c))
	assert(parsed is Dictionary)
	return Schema.normalize(parsed,true)

func _week(c: Dictionary) -> Dictionary:
	assert(Schedule.anchor(FIRST)==FIRST and Schedule.days_for(FIRST,"T3")==[FIRST,FIRST+1,FINAL])
	assert(Dates.month_bounds(FINAL).y==FINAL and Dates.month_bounds(FINAL+1).x==FINAL+1)
	var s:=Cups.state(c)
	s["pro_calendar"]={"version":Schedule.VERSION,"first_anchor":FIRST,"anchor":0}
	s["edition"]=2
	s["next_start"]=FIRST
	var matches:=Activity.regular_fixtures(c,FIRST-1)
	assert(matches.size()==24)
	Schedule.create(s,FIRST,matches)
	var e: Dictionary=s["events"][0]
	assert(e["tier"]=="T3" and e["qualifiers"].size()==8)
	for i in range(e["qualifiers"].size()):
		var q: Dictionary=e["qualifiers"][i]
		q["status"]="PLAYED"
		q["winner"]=q["a"]
		q["map_id"]=i+1
	assert(Schedule.seed(e))
	return s

func _contract(c: Dictionary,tag: String) -> Dictionary:
	var ps:=Pro.state(c)
	var offer:=Pro._offer(c,tag)
	assert(not offer.is_empty())
	ps["offers"]=[offer]
	# A valid previously issued offer. Negotiation and signing use the real
	# entry points; neither the salary nor the bonus is overridden.
	assert(Pro.negotiate_terms(c,tag,int(offer["daily"]),int(offer["win_bonus"]),28,int(offer["buyout"]),int(offer["expires"])))
	var wallet:=int(ps["balance"])
	assert(Pro.sign(c,tag) and int(ps["balance"])==wallet and not Pro.sign(c,tag))
	var salary:=int(ps["contract"]["daily"])
	var end_before:=int(ps["contract"]["end"])
	assert(int(ps["paid_through"])==SIGNED_DAY and end_before==SIGNED_DAY+28)
	var original:=c.duplicate(true)
	c["day"]=FINAL
	Pro.tick(c)
	var at_close:=wallet+(FINAL-SIGNED_DAY)*salary
	assert(int(ps["balance"])==at_close and int(ps["paid_through"])==FINAL)
	var archived:=_restored(c)
	assert(not archived.is_empty())
	var after:=Pro.state(archived)
	var club_before:=Market.club(archived,tag).duplicate(true)
	Pro.tick(archived)
	assert(int(after["balance"])==at_close)
	var unchanged:=Market.club(archived,tag)
	for key in ["cash","wages","income","sponsor","operations","roster","ledger"]:
		assert(unchanged[key]==club_before[key],"Same day after restore cannot collect wages twice")
	assert(Pro.renew(archived) and int(after["contract"]["end"])==end_before+28)
	assert(int(after["contract"]["daily"])==salary and int(after["paid_through"])==FINAL and int(after["balance"])==at_close)
	assert(not Pro.renew(archived))
	archived["day"]=FINAL+1
	Pro.tick(archived)
	assert(int(after["balance"])==at_close+salary and int(after["paid_through"])==FINAL+1)
	Pro.tick(archived)
	assert(int(after["balance"])==at_close+salary)
	var ids: Dictionary={}
	for club in Market.state(archived)["clubs"].values():
		for deal in club["roster"]:
			assert(not ids.has(str(deal["id"])),"Physical roster identity duplicated")
			ids[str(deal["id"])]=true
	print("CLUB_CONTRACT_MONTH ",JSON.stringify({"tag":tag,"signed":SIGNED_DAY,"signed_until":end_before,
		"renewed_until":end_before+28,"daily":salary,"close_wallet":at_close,"next_wallet":at_close+salary,
		"unique_roster_ids":ids.size()}))
	return original

func _side(c: Dictionary,a: String,b: String,human: bool) -> Array:
	var ours:=Market.lineup(c,a,human)
	var theirs:=Market.lineup(c,b,false)
	assert(ours.size()==5 and theirs.size()==5)
	var board: Array=[]
	for i in range(10):
		var member: Dictionary=ours[i] if i<5 else theirs[i-5]
		var id:=str(member["id"])
		board.append({"id":id,"name":str(member.get("name",id)),"team":int(i>=5),
			"rating":1.15,"kills":20,"deaths":16,"assists":5,"damage":1900,"headshots":8,"kas":13,
			"role":str(member.get("role","RIFLER"))})
	assert(not human or board[0]["id"]=="you")
	return [ours,theirs,board]

func _result(board: Array) -> Dictionary:
	var rounds: Array=[]
	var pts: Array=[0,0]
	var winners: Array=[]
	for _i in range(14): winners.append_array([0,1])
	winners.append_array([0,0])
	for side in winners:
		assert(not Scores.finished(int(pts[0]),int(pts[1]),Scores.CURRENT))
		pts[side]=int(pts[side])+1
		rounds.append({"winner":"YOU" if side==0 else "OPPONENT","our_score":pts[0],"enemy_score":pts[1],"events":[]})
	assert(Scores.finished(int(pts[0]),int(pts[1]),Scores.CURRENT))
	return {"scoreboard":board,"rounds":rounds,"our_score":pts[0],"enemy_score":pts[1],"won":true,
		"map":"MIRAGE","engine_version":"fixture","overtime_rules_version":Scores.CURRENT,
		"rating_model_version":2,"player_rating":1.15,"lobby":{"chemistry":{}}}

func _completed(box: Dictionary) -> Dictionary:
	return {"id":box["id"],"stage":box["stage"],"slot":box["slot"],"day":box["day"],"a":box["a"],"b":box["b"],
		"a_maps":1,"b_maps":0,"maps":[{"map":"MIRAGE","a":16,"b":14}],"winner":box["a"],
		"round_diff":2,"final":false,"player_tag":"","forfeit":false}

func _pending(signed: Dictionary,kind: String) -> Dictionary:
	var c:=signed.duplicate(true)
	var legacy:=kind=="legacy"
	var late:=kind!="immediate"
	var s: Dictionary=c["tournaments"]
	var e: Dictionary=s["events"][0]
	for date in [FIRST,FIRST+1]:
		for played in Schedule.series_on(e,date):
			assert(played["state"]=="READY")
			var m:=_completed(played)
			e["matches"].append(m)
			if not legacy:
				var previous:=_side(c,str(played["a"]),str(played["b"]),false)
				Awards.track_map(e,previous[2],previous[0],previous[1],str(played["a"]),str(played["b"]),true,false)
	var box: Dictionary=Schedule.series_on(e,FINAL)[0]
	assert(box["state"]=="READY")
	var a:=str(box["a"])
	var b:=str(box["b"])
	assert(Pro.state(c)["contract"]["tag"]==a)
	e["finalists"]=[a,b]
	var sides:=_side(c,a,b,true)
	var early_rounds:=47 if late else 30
	var early_high:=25 if late else 16
	var early_low:=22 if late else 14
	assert(Scores.finished(early_high,early_low,Scores.CURRENT))
	var earlier_map_time:=TimeModel.map_minutes(early_rounds)
	var previous_maps: Array=[{"map":"ANCIENT","a":early_high,"b":early_low},{"map":"INFERNO","a":early_low,"b":early_high}]
	if not legacy:
		for i in range(previous_maps.size()):
			Awards.track_map(e,sides[2],sides[0],sides[1],a,b,i==0,true)
	var day_start:=TimeModel.stamp(FINAL,TimeModel.FIXTURE_TIME)
	var start:=day_start+2*earlier_map_time
	var result:=_result(sides[2])
	var duration:=TimeModel.map_minutes(result["rounds"].size())
	var at:=start+duration
	var booking_day:=floori(float(at)/1440.0)+1
	assert(booking_day==FINAL+int(late))
	c["day"]=booking_day
	var clock=load("res://scripts/career_calendar.gd")
	clock.state(c)["minute"]=posmod(at,1440)
	var job: Dictionary={"regular":false,"day":FINAL,"a":a,"b":b,"edition":e["edition"],"tier":e["tier"],
		"final":true,"target":2,"wins_a":1,"wins_b":1,"maps":previous_maps,
		"start":start,"end":at,"duration":duration,"elapsed":2*earlier_map_time+duration,
		"slot_id":box["id"],"slot":box["slot"],"stage":"FINAL","round_diff":0,"rng":"81726",
		"ours":Cups._compact_lineup(sides[0]),"theirs":Cups._compact_lineup(sides[1]),"result":result,
		"player_tag":a,"human_map":true,"human_played":true}
	var teams: Array=e["teams"].duplicate()
	if legacy:
		# A supported, not-yet-completed legacy cup, before the next opt-in.
		var third:=str(teams[2])
		e["teams"]=[a,b,third]
		e["name"]="T3 Challenger Cup"
		for field in ["id","calendar_cycle","format","qualifier_day","end","days","status","qualifiers","award_maps","award_players"]:
			e.erase(field)
		e["matches"]=[]
		for group in [[a,b],[a,third],[b,third]]:
			e["matches"].append({"a":group[0],"b":group[1],"winner":group[0],"a_maps":1,"b_maps":0,
				"maps":[{"map":"MIRAGE","a":16,"b":14}],"final":false,"player_tag":"","round_diff":2})
		s["events"]=[e]
		s.erase("pro_calendar")
		for field in ["slot_id","stage","slot"]:
			job.erase(field)
		teams=e["teams"]
	s["last_day"]=FINAL
	s["pending_series"]=[job]
	s["pending_people"]={}
	for row in result["scoreboard"]:
		s["pending_people"][str(row["id"])]={"end":at,"kind":"IN TOURNAMENT"}
	return {"save":c,"at":at,"booking":booking_day,"champion":a,"teams":teams,"stale":e.duplicate(true)}

func _receipt(c: Dictionary,a: String,teams: Array) -> Dictionary:
	var s:=Cups.state(c)
	var typed: Dictionary=Pro.state(c)
	var clubs: Dictionary={}
	for tag in teams: clubs[tag]=Market.club(c,str(tag)).duplicate(true)
	return {"cup":s.duplicate(true),"clubs":clubs,"pro":{
		"wallet":typed["balance"],"earned":typed["earned"],"bonus":typed["win_bonuses"],"history":typed["history"],
		"appearances":typed["appearances"],"contract":typed["contract"],
		},"maps":c.get("pro_stats",{}).duplicate(true),"awards":c.get("annual_awards",{}).duplicate(true)}

func _row_by_prize(rows: Array) -> Dictionary:
	for row in rows:
		if row["category"]=="prizes": return row
	return {}

func _run_receipt(model: Variant,job: Dictionary) -> Dictionary:
	var c:=_restored(job["save"])
	assert(not c.is_empty())
	var before:=int(Pro.state(c)["balance"])
	if not Schedule.enabled(Cups.state(c)):
		Schedule.activate(Cups.state(c),int(c["day"]))
		assert(not Schedule.enabled(Cups.state(c)),"A pending legacy cup prevents format activation")
	await model.finish_due(c,int(job["at"]))
	var s:=Cups.state(c)
	assert(s["pending_series"].is_empty() and s["pending_people"].is_empty() and s["archive"].size()==1)
	assert(s["archive"][0]["finished"] and s["archive"][0]["champion"]==job["champion"])
	assert(int(s["player_prize"])==540 and int(Pro.state(c)["balance"])>before)
	var a:=str(job["champion"])
	var snapped:=_receipt(c,a,job["teams"])
	var serialized:=_restored(c)
	var serialized_before:=_receipt(serialized,a,job["teams"])
	assert(int(serialized_before["pro"]["wallet"])==int(snapped["pro"]["wallet"]))
	assert(int(serialized_before["cup"]["player_prize"])==int(snapped["cup"]["player_prize"]))
	assert(serialized_before["cup"]["archive"].size()==1)
	await model.finish_due(serialized,int(job["at"]))
	assert(_receipt(serialized,a,job["teams"])==serialized_before,"Completed queues must not settle again after a reload")
	var old_event: Dictionary=job["stale"].duplicate(true)
	model._finish(serialized,Cups.state(serialized),old_event,{"day":FINAL,"winner":a})
	assert(old_event["finished"] and _receipt(serialized,a,job["teams"])==serialized_before,"Retained archive prevents stale event payout")
	if not Schedule.enabled(Cups.state(serialized)):
		var closed: Array=Cups.state(serialized)["archive"].duplicate(true)
		Schedule.activate(Cups.state(serialized),int(serialized["day"]))
		assert(Schedule.enabled(Cups.state(serialized)) and Cups.state(serialized)["archive"]==closed)
	return snapped

func _case(signed: Dictionary,kind: String,original: Variant) -> bool:
	var job:=_pending(signed,kind)
	var a:=str(job["champion"])
	var receipt:=await _run_receipt(Cups,job)
	assert(not receipt.is_empty())
	var champion_rows: Array=receipt["clubs"][a]["ledger"]
	assert(champion_rows.size()>=4 and champion_rows[0]["category"]=="bonuses" and int(champion_rows[0]["amount"])==-540)
	assert(int(champion_rows[0]["day"])==FINAL and int(champion_rows[1]["day"])==FINAL)
	var difference:=0
	var old_booking_day:=int(job["booking"])
	if original!=null:
		var old:=await _run_receipt(original,job)
		assert(not old.is_empty())
		for tag in job["teams"]:
			var row:=_row_by_prize(old["clubs"][tag]["ledger"])
			var next_row:=_row_by_prize(receipt["clubs"][tag]["ledger"])
			assert(row.is_empty()==next_row.is_empty())
			if row.is_empty(): continue
			assert(int(row["day"])==old_booking_day and int(next_row["day"])==FINAL)
			difference+=int(int(row["day"])!=FINAL)
			row["day"]=FINAL
		assert(int(old["clubs"][a]["ledger"][0]["day"])==old_booking_day)
		difference+=int(old_booking_day!=FINAL)
		old["clubs"][a]["ledger"][0]["day"]=FINAL
		assert(old==receipt,"Only same-operation day metadata may differ.")
		assert(difference==(0 if kind=="immediate" else (4 if kind=="legacy" else 5)))
	print("CLUB_CUP_MONTH ",JSON.stringify({"case":kind,"series_day":FINAL,"booking_day":job["booking"],
		"prize_row_day":_row_by_prize(champion_rows)["day"],"hero_debit_day":champion_rows[0]["day"],
		"npc_debit_day":champion_rows[1]["day"],"legacy_metadata_differences":difference,"human_prize":receipt["cup"]["player_prize"]}))
	return true
