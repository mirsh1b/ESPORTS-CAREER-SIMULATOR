extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
const A = preload("res://scripts/player_attributes.gd")
const Data = preload("res://scripts/game_data.gd")
const Form = preload("res://scripts/player_form.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Coach = preload("res://scripts/dm_career.gd")
const TrainingPlan = preload("res://scripts/npc_training_plan.gd")

func _initialize() -> void:
	var c := Data.fresh_career()
	var d := A.ensure(c)
	var before: Dictionary = d["attributes"].duplicate(true)
	var preview := A.preview_training(c, "AIM")
	assert(d["attributes"] == before)
	assert(A.progress_state(d)["used"] == 0.0)
	A.train(c, "AIM")
	assert(float(d["attributes"]["aim"]) > float(before["aim"]))
	assert(d["attributes"]["utility"] == before["utility"])
	assert(is_equal_approx(float(A.progress_state(d)["last"]["gain"]), float(preview["gain"])))
	var after_training := A.average(d["attributes"], A.MECHANICS+A.MENTAL)
	A.practice(c,"MIRAGE","RIFLER",0.6,false,"FACEIT",24)
	assert(A.average(d["attributes"],A.MECHANICS+A.MENTAL) > after_training)
	A.practice(c,"NUKE","SUPPORT",1.0,false,"TOURNAMENT",30)
	assert(A.progress_state(d)["sources"].has("TOURNAMENT"))
	assert(A.progress_state(d)["sources"].has("FACEIT"))
	assert(float(A.progress_state(d)["used"]) <= A.DAILY_PRACTICE_LIMIT)
	# The initial focus session and two matches leave unused daily practice.
	# Check that the remaining budget is usable, then test the exhausted cap.
	var remaining := A.remaining_practice(c)
	assert(remaining > 0.0, "Fixture must leave room for another drill.")
	var before_fill := float(d["training_units"])
	A.train(c,"GAME SENSE")
	assert(float(d["training_units"]) > before_fill)
	assert(A.remaining_practice(c) < remaining)
	for i in range(ceili(A.DAILY_PRACTICE_LIMIT / float(A.SOURCE_UNITS["FOCUS"]))):
		if A.remaining_practice(c) <= 0.00001:
			break
		A.train(c,"GAME SENSE")
	assert(is_equal_approx(float(A.progress_state(d)["used"]),A.DAILY_PRACTICE_LIMIT))
	assert(is_zero_approx(A.remaining_practice(c)))
	var total := float(d["training_units"])
	var saved_attrs: Dictionary = d["attributes"].duplicate(true)
	var sessions := int(d["training_sessions"])
	for i in range(50):
		A.train(c,"GAME SENSE")
	assert(is_equal_approx(float(d["training_units"]),total) and d["attributes"] == saved_attrs)
	assert(int(d["training_sessions"]) == sessions)
	assert(is_zero_approx(float(A.progress_state(d)["last"]["gain"])))
	Report.day(1,1,{"phase":"budget","used":A.progress_state(d)["used"],"sessions":sessions})
	c["day"] = 2
	A.sync_age(c,2)
	assert(float(A.progress_state(d)["used"]) == 0.0)
	A.practice(c,"ANUBIS","IGL",1.0,false,"TEAM",24)
	assert(A.progress_state(d)["sources"].has("TEAM"))
	var fresh := Data.fresh_career()
	var tired: Dictionary = fresh.duplicate(true)
	tired["condition"] = {"fatigue":55.0}
	A.train(fresh,"AIM")
	A.train(tired,"AIM")
	assert(float(A.progress_state(A.ensure(fresh))["last"]["gain"]) > float(A.progress_state(A.ensure(tired))["last"]["gain"]))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	assert(is_equal_approx(float(A.ensure(restored)["training_units"]),float(d["training_units"])))
	assert(A.progress_state(A.ensure(restored))["sources"].has("TEAM"))
	_match_parity()
	_condition_parity()
	_fractional_growth()
	_coach_history()
	_npc_match_history()
	print("PASS: preview, targeted drills, loss learning, official/team credits, fatigue, daily budget, rollover, persistence, complete player/NPC coaching history.")
	quit()

func _coach_history() -> void:
	var p: Dictionary={"id":"you"}
	for day in range(1,31):
		Coach.observe(p,{"rating":1.0,"won":true,"profile_match_id":"coach_%d"%day},day)
	assert(p["dm_coach_matches"].size()==30,"DM coach must retain more than the former 20-match cap.")
	assert(p["dm_coach_recent_matches"].size()==30 and p["dm_coach_match_ids"].size()==30)
	Coach.observe(p,{"rating":1.0,"won":true,"profile_match_id":"coach_30"},30)
	assert(p["dm_coach_matches"].size()==30,"Repeated settlement must not duplicate a DM coach match.")
	Coach.observe(p,{"rating":1.0,"won":true,"profile_match_id":"coach_31"},31)
	assert(p["dm_coach_matches"].size()==31 and p["dm_coach_recent_matches"].size()==30)
	assert(int(p["dm_coach_recent_matches"][0]["day"])==2)
	assert(int(Coach.report(p,{},"you",31)["matches"])==30)

func _npc_match_history() -> void:
	var npc: Dictionary={"id":"npc_training_history","skill":70.0}
	for day in range(1,41):
		TrainingPlan.observe(npc,{"rating":1.0,"won":true,"rounds":24,"profile_match_id":"npc_match_%d"%day},day)
	var state: Dictionary=npc["adaptive_training"]
	assert(state["matches"].size()==40,"NPC training history must retain every settled match.")
	assert(state["recent_matches"].size()==30 and int(state["recent_matches"][0]["day"])==11,"The rolling coaching window must remain separate from lifetime history.")
	TrainingPlan.observe(npc,{"rating":1.0,"won":true,"rounds":24,"profile_match_id":"npc_match_40"},40)
	assert(state["matches"].size()==40,"Duplicate match settlement must not duplicate the NPC career history.")

	# Old careers omit one or both derived indexes. Rebuild the same
	# review window even with an out-of-order match and a repeated result.
	var expected:=npc.duplicate(true)
	var entry:={"rating":0.8,"won":false,"rounds":24,"profile_match_id":"next"}
	TrainingPlan.observe(expected,entry,41)
	for missing in [["recent_matches"],["match_ids"],["recent_matches","match_ids"]]:
		var restored:=npc.duplicate(true)
		for key in missing: restored.adaptive_training.erase(key)
		TrainingPlan.observe(restored,entry,41)
		TrainingPlan.observe(restored,entry,41)
		assert(restored==expected,"Partial training indexes must not change settlement.")
	var legacy: Dictionary=npc.duplicate(true)
	legacy.adaptive_training.erase("recent_matches")
	legacy.adaptive_training.erase("match_ids")
	legacy.adaptive_training.matches.append({"day":80,"id":123})
	legacy.adaptive_training.matches.append({"day":2,"id":"0"})
	TrainingPlan.observe(legacy,entry,41)
	assert(legacy.adaptive_training.recent_matches==expected.adaptive_training.recent_matches)
	assert(legacy.adaptive_training.match_ids.has("123") and not legacy.adaptive_training.match_ids.has("0"))

# Matched initial skills and neutral talent, away from either age ceiling.
func _match_parity() -> void:
	var human := Data.fresh_career()
	var hd := A.ensure(human)
	for key in A.MECHANICS+A.MENTAL:
		hd["attributes"][key]=30.0
	for map_name in A.MAPS: hd["maps"][map_name]=30.0
	hd["potential"]=99.0
	hd["start_ceiling"]=70.0
	# Equal effective map/attribute caps: control for individual potential.
	hd["talent_class"]="ORDINARY"
	var npc: Dictionary = human.duplicate(true)
	npc["id"]="npc_987654321"
	npc["matches"]=0
	var nd: Dictionary = npc["development"]
	nd["is_player"]=false
	nd["talent_class"]="ORDINARY"
	var before := A.average(hd["attributes"],A.MECHANICS+A.MENTAL)
	for day in range(1,31):
		for match_no in range(3):
			npc["matches"]=int(npc["matches"])+1
			var kind: String = ["FACEIT","TEAM","TOURNAMENT"][match_no]
			var old := float(nd["attributes"]["aim"])
			A.practice(human,"MIRAGE","RIFLER",1.0,false,kind,24,day)
			A.practice(npc,"MIRAGE","RIFLER",1.0,true,kind,24,day)
			assert(float(nd["attributes"]["aim"])>old,"NPC match learning skipped")
			assert(hd["attributes"]==nd["attributes"] and hd["maps"]==nd["maps"],"Same inputs must give identical learning")
		assert(float(nd["practice_v2"]["used"])<=A.NPC_DAILY_PRACTICE_LIMIT)
		Report.day(day,30,{"phase":"match_parity","maps":3,"hero_used":hd.practice_v2.used,"npc_used":nd.practice_v2.used})
	var delta := A.average(nd["attributes"],A.MECHANICS+A.MENTAL)-before
	assert(delta>0.0 and delta<10.0)
	assert(int(nd["practice_v2"]["counts"]["FACEIT"])==30)
	assert(int(nd["practice_v2"]["counts"]["TEAM"])==30)
	assert(int(nd["practice_v2"]["counts"]["TOURNAMENT"])==30)
	for i in range(30):
		A.practice(npc,"MIRAGE","RIFLER",1.0,true,"FACEIT",24,31)
	var capped: Dictionary = nd["attributes"].duplicate(true)
	var capped_maps: Dictionary = nd["maps"].duplicate(true)
	A.practice(npc,"MIRAGE","RIFLER",1.0,true,"FACEIT",24,31)
	assert(nd["attributes"]==capped and nd["maps"]==capped_maps)
	assert(float(nd["practice_v2"]["match_overflow"])<=A.MATCH_OVERFLOW_LIMIT)
	A.practice(npc,"MIRAGE","RIFLER",1.0,true,"FACEIT",24,32)
	assert(float(nd["attributes"]["aim"])>float(capped["aim"]))
	var persisted: Dictionary=JSON.parse_string(JSON.stringify(npc))
	var loaded: Dictionary = A.ensure(persisted)["practice_v2"]
	assert(int(loaded["day"])==32 and is_equal_approx(float(loaded["used"]),float(nd["practice_v2"]["used"])))
	assert(int(loaded["counts"]["FACEIT"])==int(nd["practice_v2"]["counts"]["FACEIT"]))
	# Training, aim and DM all consume the same daily budget, not separate farms.
	A.train_npc(npc,"RIFLER",1.0,32)
	assert(nd["practice_v2"]["sources"].has("ROLE"))
	A.practice_aim(npc,"RIFLE",32)
	assert(nd["practice_v2"]["sources"].has("AIM_DUEL"))
	A.practice_dm_credit(npc,nd,["aim","spray"],1.0,32)
	assert(nd["practice_v2"]["sources"].has("DEATHMATCH"))
	assert(is_equal_approx(float(nd["practice_v2"]["used"]),0.8+0.9/3.0+0.18+0.045))
	for i in range(50): A.train_npc(npc,"RIFLER",1.0,32)
	assert(is_equal_approx(float(nd["practice_v2"]["used"]),A.NPC_DAILY_PRACTICE_LIMIT))
	var full: Dictionary=nd["attributes"].duplicate(true)
	A.practice_dm_credit(npc,nd,["aim"],1.0,32)
	assert(nd["attributes"]==full,"DM bypassed the shared daily practice budget")
	print("PASS: player/NPC identical match learning, 90 maps over 30 days, overflow, persistence; OVR gain=",delta)

func _condition_parity() -> void:
	var human := {"id":"qa_equal_condition","skill":30.0}
	var hd := A.ensure(human)
	for key in A.MECHANICS+A.MENTAL: hd["attributes"][key]=30.0
	Form.ensure(human)
	var npc: Dictionary = human.duplicate(true)
	for action in ["MATCH","AIM_DUEL","MATCH"]:
		Form.update(human,action,1,1.15,true,24,false)
		Form.update(npc,action,1,1.15,true,24,true)
		for key in ["form","fatigue","strain","confidence","trend","steps"]:
			assert(human["condition"][key]==npc["condition"][key],"Different condition by controller: "+key)
	var strain_before := Form.strain(npc["condition"])
	Form.npc_sleep(npc,2)
	assert(Form.strain(npc["condition"])<strain_before)
	var after: Dictionary = npc["condition"].duplicate(true)
	Form.npc_sleep(npc,2)
	assert(npc["condition"]==after,"Sleep recovered twice")
	# Autonomous batching and ten ordinary manual DM steps share the exact units.
	var a := {"id":"qa_equal_dm","skill":30.0}
	var ad := A.ensure(a)
	Form.ensure(a)
	var b: Dictionary=a.duplicate(true)
	for i in range(10):
		DM._dm_condition_load(a["condition"],DM.STEP)
		A.practice_dm(a,DM.focus("AK-47","SPRAY"),1.0)
	DM._npc_load(b,"AK-47","SPRAY",1,30,10)
	assert(ad["attributes"]==b["development"]["attributes"])
	assert(is_equal_approx(float(ad["practice_v2"]["used"]),float(b["development"]["practice_v2"]["used"])))
	assert(is_equal_approx(float(a["condition"]["fatigue"]),float(b["condition"]["fatigue"])))
	assert(is_equal_approx(Form.strain(a["condition"]),Form.strain(b["condition"])))
	print("PASS: identical match/aim condition, shared DM steps, overnight strain recovery")


# Daily aging uses 0.0001 precision; training uses 0.001 precision. On a
# saturated ceiling neither native nor script training may silently lose skill.
func _fractional_growth() -> void:
	for i in range(1,1000):
		var old := 75.0+float(i)/10000.0
		assert(A._bounded_growth(old,old,old)==old)
		assert(A._bounded_growth(old,old+1.0,old)==old)
		var cap := old+0.0002
		var grown := A._bounded_growth(old,old+0.1,cap)
		assert(grown>=old and grown<=cap)
	var c := Data.fresh_career()
	var d := A.ensure(c)
	d["peak_age"]=24
	d["potential"]=99.0
	c["day"]=int(d["birth_day"])+roundi(41.0*A.YEAR_DAYS)
	A.sync_age(c,int(c["day"]),false)
	for key in A.MECHANICS+A.MENTAL:
		d["attributes"][key]=90.0004 if key in A.MENTAL else 60.0004
	A.AgeModel.enforce_ceiling(d,A.MECHANICS+A.MENTAL)
	var before: Dictionary=d["attributes"].duplicate(true)
	var native_enabled := A.native_growth_enabled
	for enabled in [false,native_enabled]:
		A.native_growth_enabled=enabled
		d["attributes"]=before.duplicate(true)
		d.erase("practice_v2")
		A.train(c,"AIM",1.0)
		A.practice_aim(c,"RIFLE",int(c["day"]))
		for key in before:
			assert(float(d["attributes"][key])+0.00000001>=float(before[key]))
		assert(A.average(d["attributes"],A.MECHANICS+A.MENTAL)<=A.age_ceiling(d)+0.00001)
	A.native_growth_enabled=native_enabled
	print("PASS: fractional skill growth and veteran ceiling are monotonic")
