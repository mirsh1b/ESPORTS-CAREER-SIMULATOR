extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Market = preload("res://scripts/club_market.gd")
const Pro = preload("res://scripts/pro_career.gd")
const ClubRoles = preload("res://scripts/club_role_plan.gd")
const Scout = preload("res://scripts/club_scouting.gd")
const Academy = preload("res://scripts/club_academy.gd")
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const Roles = preload("res://scripts/role_system.gd")

func _initialize() -> void:
	var c := Data.fresh_career()
	World.ensure_world(c)
	var s := Market.state(c)
	assert(s["clubs"].size()==Data.club_tags().size())
	for tag in Data.club_tags():
		assert(s["clubs"].has(tag))
	var used := {}
	for tag in s["clubs"]:
		var b: Dictionary = s["clubs"][tag]
		assert(b["roster"].size()==6)
		for d in b["roster"]:
			assert(not used.has(d["id"]))
			used[d["id"]]=true
		var starters:=Market.lineup(c,tag,false)
		assert(starters.size()==5 and ClubRoles.unique(starters))
	_check_spirit_roles(c,s)
	_check_reserve_cover()
	_check_scouting()
	_check_academy()
	var pol := Market.club(c,"POL")
	var balance := int(pol["cash"])
	var payroll := Market.wage_bill(c,"POL")
	c["day"] = 2
	Market.advance(c)
	var expected := balance+Market.SPONSOR[0]-Market.OPERATIONS[0]-payroll+int(pol["transfer_in"])-int(pol["transfer_out"])
	assert(int(pol["cash"])==expected)
	var after := int(pol["cash"])
	Market.advance(c)
	assert(int(pol["cash"])==after)
	Market.transfer(c,"POL","LBC",100)
	assert(int(pol["cash"])==after+100)
	var saved := int(pol["cash"])
	pol["cash"]=0
	assert(not Market.affordable(c,"POL",20))
	pol["cash"]=saved
	var agents := Market.free_agents(c)
	for agent in agents:
		assert(str(agent["career_life"]["club"]).is_empty())
	var ps := Pro.state(c)
	ps["contract"]={"tag":"POL","tier":"T3","daily":20,"start":2,"end":100,"duration":56,"buyout":100}
	c["preferred_role"]="ENTRY"
	c["role_skills"]["ENTRY"]=1.0
	ps["confidence"]=40
	c["day"]=5
	Pro._update_selection(c)
	assert(int(ps["bench_since"])>0)
	c["role_skills"]["ENTRY"]=100.0
	c["skill"]=100.0
	ps["confidence"]=100
	Pro._update_selection(c)
	assert(int(ps["bench_since"])==0)
	var five := Market.lineup(c,"POL",true)
	assert(five[0]["id"]=="you")
	var lobby := {"ours":five,"theirs":Market.lineup(c,"LBC",false)}
	Market.prepare_lobby(lobby,"MIRAGE")
	assert(lobby["role_plan_ours"]["roles"]["you"]=="ENTRY")
	var occupied := {}
	for member in five:
		assert(not occupied.has(member["role"]))
		occupied[member["role"]]=true
	c["day"]=100
	Market.advance(c)
	used.clear()
	for tag in s["clubs"]:
		for d in s["clubs"][tag]["roster"]:
			assert(not used.has(d["id"]))
			used[d["id"]]=true
		assert(Market.lineup(c,tag,false).size()==5)
	assert(not s["news"].is_empty())
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(Market.state(restored)["last_day"]==100)
	# Explicit boundary and old-save fallback checks.
	for tier in range(3):
		var minimum: int = Market.CONTRACT_DAYS[tier]
		assert(not Market.transfer_eligible({"career_life":{"joined":10}},{},10+minimum-1,tier))
		assert(Market.transfer_eligible({"career_life":{"joined":10}},{},10+minimum,tier))
		assert(not Market.transfer_eligible({"career_life":{"joined":1}},{"signed_day":100},100+minimum-1,tier))
	_audit_transfers()
	print("PASS: persistent club identities, financial ledger, market, role competition, save migration.")
	quit()

# Regression for the alphabetic seed-order bug, not a match simulation.
func _check_spirit_roles(c: Dictionary,s: Dictionary) -> void:
	var tag := ""
	for division in Data.scene_rosters():
		for club in division["teams"]:
			if club["name"]=="Spirit": tag=str(club["tag"])
	assert(not tag.is_empty())
	var expected := {"chopper":"IGL","donk":"ENTRY","sh1ro":"AWP","tN1R":"RIFLER","zweih":"SUPPORT"}
	var club: Dictionary=s["clubs"][tag]
	var roster: Array=club["roster"]
	var originals := {}
	for name in expected:
		var slot: int=Nicknames.NAMES.find(name)
		assert(slot>=0)
		originals["npc_%04d"%slot]=expected[name]
	var checked := 0
	for deal in roster:
		var id := str(deal["id"])
		if originals.has(id):
			assert(deal["role"]==originals[id])
			checked+=1
	assert(checked==5)
	# Reproduce the old saved contract order, keeping financial/history fields.
	for i in range(5): roster[i]["role"]=Roles.ROLES[i]
	var before: Array=roster.duplicate(true)
	s.erase("club_role_schema_v1")
	club.erase("club_role_schema_v1")
	assert(Market._migrate_seed_roles(s,Market._profile_index(c)))
	for i in range(roster.size()):
		var deal: Dictionary=roster[i]
		var id := str(deal["id"])
		if originals.has(id): assert(deal["role"]==originals[id])
		var copy: Dictionary=deal.duplicate(true)
		copy.erase("role")
		before[i].erase("role")
		assert(copy==before[i])
	assert(ClubRoles.unique(Market.lineup(c,tag,false)))

# Advance the real market one day at a time, before the bounded news log
# can discard events. This isolates the market, not full match simulation.
func _audit_transfers() -> void:
	var c := Data.fresh_career()
	World.ensure_world(c)
	var s := Market.state(c)
	var start := int(c["day"])
	var counts := {}
	var last_paid := {}
	var total := 0
	var signs := 0
	var releases := 0
	for elapsed in range(1,366):
		var day := start+elapsed
		c["day"] = day
		var tiers := {}
		for tag in s["clubs"]:
			for deal in s["clubs"][tag]["roster"]:
				tiers[str(deal["id"])] = int(s["clubs"][tag]["tier"])
		Market.advance(c)
		var changed := {}
		for event in s["news"]:
			if int(event["day"])!=day: continue
			var kind := str(event["kind"])
			if not kind in ["TRANSFER","SIGN","RELEASE"]: continue
			var id := str(event["id"])
			assert(not changed.has(id),"Multiple market changes for "+id)
			changed[id]=true
			if kind=="SIGN": signs+=1
			elif kind=="RELEASE": releases+=1
			else:
				if last_paid.has(id):
					assert(day-int(last_paid[id])>=Market.CONTRACT_DAYS[int(tiers.get(id,0))],"Premature paid transfer: "+id)
				last_paid[id]=day
				counts[id]=int(counts.get(id,0))+1
				total+=1
		if elapsed in [30,180,365]:
			var max_moves := 0
			for count in counts.values(): max_moves=maxi(max_moves,int(count))
			print("TRANSFER AUDIT days=",elapsed," paid=",total," signs=",signs," releases=",releases," unique_paid_players=",counts.size()," max_paid_per_player=",max_moves)
			var occupied := {}
			for tag in s["clubs"]:
				for deal in s["clubs"][tag]["roster"]:
					assert(not occupied.has(deal["id"]),"Duplicate roster membership")
					occupied[deal["id"]]=true
				assert(Market.lineup(c,tag,false).size()==5)

# Pure roster-selection fixture; no games, Elo changes or random outcomes.
func _check_reserve_cover() -> void:
	var awp: Dictionary={"id":"reserve_a","preferred_role":"AWP","skill":70.0,"role_skills":{"AWP":83.0,"IGL":40.0},"role_matches":{}}
	var igl: Dictionary={"id":"reserve_b","preferred_role":"IGL","skill":65.0,"role_skills":{"AWP":45.0,"IGL":78.0},"role_matches":{}}
	var generic: Dictionary={"id":"reserve_c","preferred_role":"RIFLER","skill":85.0,"role_skills":{"AWP":60.0,"IGL":60.0},"role_matches":{}}
	var candidates: Array=[{"person":generic},{"person":igl},{"person":awp}]
	var before:=candidates.duplicate(true)
	var picks:=ClubRoles.select_cover(candidates,["AWP","IGL"])
	assert(picks.size()==2)
	var roles: Dictionary={}
	for pick in picks: roles[pick["role"]]=pick["person"]["id"]
	assert(roles=={"AWP":"reserve_a","IGL":"reserve_b"})
	assert(candidates==before)
	assert(ClubRoles.select_cover([{"person":awp}],["AWP","IGL"]).size()==1)
	assert(ClubRoles.select_cover([{"person":awp},{"person":awp}],["AWP","IGL"]).size()==1)

# Pure observation fixture; no match simulation or settlement.
func _check_scouting() -> void:
	var p: Dictionary={"id":"prospect","name":"prospect","elo":1600,"development":{"age":19,"potential":99.0},"preferred_role":"AWP","role_skills":{"AWP":55.0},"role_matches":{},"history":[]}
	for i in range(8): p["history"].append({"day":100-i,"rating":1.2,"role":"AWP"})
	var before:=p.duplicate(true)
	var report:=Scout.evidence(p,100)
	assert(report["maps"]==8 and report["rating"]==1.2)
	assert(not report.has("potential") and not report.has("skill"))
	assert(Scout.priority(report,"AWP")>0.0)
	var board:=Scout.build([p],100)
	assert(board["boards"]["0"]["AWP"].size()==1)
	# An observed prospect is not hidden from a tier by a rating floor.
	assert(board["boards"]["1"]["AWP"].size()==1)
	assert(board["boards"]["2"]["AWP"].size()==1)
	assert(board["boards"]["2"]["IGL"].is_empty())
	for tag in Data.club_tags():
		var staff:=Scout.Review.Staff.for_club(tag)
		assert(not staff.is_empty() and Scout.Review.Staff.person(staff["id"])==staff)
		assert(staff["faceit_no_account"] and staff["id"]=="npc_scout_"+str(tag))
		assert(staff.profile_id==Scout.Review.Staff.Catalog.SCOUT_IDS.get(tag,""))
	_check_scout_samples()
	assert(Scout.evidence(p,200).is_empty())
	assert(p==before)

# Same role and ability. A single highlight or an inflated ladder score
# cannot replace repeated, verified performances against a strong field.
func _check_scout_samples() -> void:
	var a: Dictionary={"id":"prospect","elo":1850,"skill":84.0,"preferred_role":"AWP","role_skills":{"AWP":85.0}}
	var b:=a.duplicate(true)
	b["id"]="rival"
	b["elo"]=3200
	var archive: Array=[]
	for i in range(12):
		var rows: Array=[]
		var elo: Dictionary={}
		for j in range(10):
			var id:=str(a["id"]) if j==0 else (str(b["id"]) if j==1 else "member_%d"%j)
			rows.append([id,id,int(j>=5),14,13,4,1250,6,14,1.35 if j==0 else (0.75 if j==1 else 1.0),"AWP" if j<2 else "RIFLER"])
			elo[id]=3300 if j>=5 else 2400
		archive.append({"id":i+1,"day":88+i,"a":"POL","b":"NTH","tier":"T2","event":"LEAGUE",
			"map":"MIRAGE","score_a":13,"score_b":9,"rounds":22,"rows":rows,"faceit_elo":elo})
	var w:=Scout.Review.window({"pro_stats":{"maps":archive}},100)
	var one:=Scout.Review.window({"pro_stats":{"maps":archive.slice(0,1)}},100)
	assert(Scout.Review.report(w,a)["samples"]==12 and Scout.Review.report(w,a)["opposition"]>3200.0)
	assert(Scout.Review.report(w,a)["confidence"]>Scout.Review.report(one,a)["confidence"])
	assert(Scout.Review.grade(w,a,"AWP",2,"VRS001")>Scout.Review.grade(one,a,"AWP",2,"VRS001"))
	assert(Scout.Review.grade(w,a,"AWP",2,"VRS001")>Scout.Review.grade(w,b,"AWP",2,"VRS001"))
	var stale:=Scout.Review.window({"pro_stats":{"maps":archive}},200)
	assert(Scout.Review.report(stale,a)["samples"]==0)
	var duplicate:=Scout.Review.window({"pro_stats":{"maps":[archive[0],archive[0]]}},100)
	assert(Scout.Review.report(duplicate,a)["samples"]==0)

# Pure lifecycle fixture. No synthetic matches or skill grants.
func _check_academy() -> void:
	var p: Dictionary={"id":"academy_fixture","elo":1250,"development":{"age":18},"career_life":{},"role_skills":{"AWP":40.0}}
	var before: Dictionary=p["role_skills"].duplicate()
	assert(Academy.enroll(p,"POL","AWP",100,120))
	assert(not Academy.enroll(p,"LBC","IGL",100,120))
	assert(Academy.active(p,100).is_empty())
	var club: Dictionary={"academy_v1":{"id":p["id"],"role":"AWP","start":101,"until":129},"cash":500}
	var index: Dictionary={p["id"]:p}
	assert(Academy.refresh_club(club,index,"POL",100))
	var restored: Dictionary=JSON.parse_string(JSON.stringify(club))
	assert(Academy.refresh_club(restored,index,"POL",101))
	assert(restored["cash"]==500)
	var stale: Dictionary=club.duplicate(true)
	stale["academy_v1"]["start"]=99
	assert(not Academy.refresh_club(stale,index,"POL",101))
	assert(not p["academy_v1"].has("closed_day"))
	assert(not Academy.active(p,101).is_empty())
	assert(Academy.focus_role(Academy.active(p,101),"IGL",0.85)=="AWP")
	assert(Academy.focus_role(Academy.active(p,101),"IGL",0.95)=="IGL")
	assert(Academy.focus_role({},"IGL",0.1)=="IGL")
	Academy.record_session(p,101,"AWP",30)
	Academy.record_session(p,101,"AWP",30)
	Academy.record_session(p,102,"IGL",30)
	assert(p["academy_v1"]["sessions"]==2 and p["academy_v1"]["focus_sessions"]==1 and p["academy_v1"]["minutes"]==60)
	assert(p["role_skills"]==before and p["elo"]==1250)
	assert(Academy.active(p,129).is_empty())
	assert(not Academy.refresh_club(club,index,"POL",129))
	assert(not club.has("academy_v1") and club["cash"]==500)
	var report: Dictionary=club["academy_last_report_v1"]
	assert(report["sessions"]==2 and report["elo_end"]==1250 and report["closed_day"]==129)
	assert(not Academy.refresh_club(club,index,"POL",130))
	assert(club["academy_last_report_v1"]==report and club["cash"]==500)
	assert(not Academy.available(p,156))
	assert(Academy.enroll(p,"LBC","IGL",157,120))
	assert(p["academy_history_v1"].size()==1)
	p["career_life"]["club"]="LBC"
	assert(Academy.active(p,158).is_empty())
	Academy.finish(p,"LBC",158)
	assert(p["academy_v1"]["outcome"]=="SIGNED" and p["academy_v1"]["signed_club"]=="LBC")
	assert(club["academy_last_report_v1"]["outcome"]=="ENDED")
	assert(p["academy_history_v1"][0]["outcome"]=="ENDED")
