extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")

const Data = preload("res://scripts/game_data.gd")
const A = preload("res://scripts/player_attributes.gd")
const W = preload("res://scripts/faceit_world.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

const Roles = preload("res://scripts/role_system.gd")

func _paired_age() -> void:
	var checkpoints := 0
	for peak in range(22,27):
		for potential in [46.0,65.0,83.0,95.0,99.0]:
			for signature in [false,true]:
				var human := {"is_player":true,"peak_age":peak,"potential":potential,"signature_initialized_v3":signature,"age_exact":16.0,"attributes":{"aim":60.0,"utility":60.0}}
				var npc := human.duplicate(true)
				npc["is_player"]=false
				for month in range(361):
					var previous := float(human["age_exact"])
					var years := 16.0+float(month)/12.0
					human["age_exact"]=years
					npc["age_exact"]=years
					var expected: float = float(potential)*lerpf(0.70,1.0,clampf((years-18.0)/float(peak-18),0.0,1.0))
					if signature: expected=maxf(expected,potential-0.8)
					var progress := clampf((years-peak-4.0)/(36.0-peak),0.0,1.0)
					expected=maxf(15.0,expected-float(potential)/99.0*(24.0*pow(progress,1.15)+maxf(0.0,years-40.0)*2.4))
					assert(is_equal_approx(A.age_ceiling(npc),expected))
					if years>=peak:
						assert(A.age_ceiling(human)==A.age_ceiling(npc))
					else:
						var hero_cap := 85.0+4.0*clampf(years-18.0,0.0,2.0)+3.5*clampf(years-20.0,0.0,1.0)+2.5*clampf(years-21.0,0.0,1.0)
						assert(is_equal_approx(A.age_ceiling(human),minf(potential,hero_cap)))
					A.AgeModel.decay(human,previous,years,["aim"],["utility"])
					A.AgeModel.decay(npc,previous,years,["aim"],["utility"])
					assert(human["attributes"]==npc["attributes"])
					checkpoints+=1
				human["age_exact"]=40.0
				assert(is_equal_approx(A.age_ceiling(human),float(potential)*75.0/99.0))
				human["attributes"]={"aim":99.0,"utility":99.0}
				A.AgeModel.enforce_ceiling(human,["aim","utility"])
				assert(A.average(human["attributes"],["aim","utility"])<=A.age_ceiling(human)+0.00001)
				assert(A.AgeModel.growth_budget(human,["aim","utility"])<0.0003)
	print("PASS: ",checkpoints," paired age checkpoints")

func _player_training_cap() -> void:
	var human := Data.fresh_career()
	var d := A.ensure(human)
	d["peak_age"]=25
	d["attributes"]["aim"]=70.0
	d["attributes"]["spray"]=84.999
	d["attributes"]["reaction"]=86.0
	var saved: Dictionary=JSON.parse_string(JSON.stringify(human))
	var loaded: Dictionary=saved["development"]["attributes"].duplicate()
	var restored := A.ensure(saved)
	assert(restored["attributes"]==loaded)
	assert(A.age_ceiling(restored)==85.0)
	A.train(saved,"AIM",1.0)
	assert(restored["attributes"]["aim"]>70.0)
	assert(restored["attributes"]["spray"]==85.0)
	assert(restored["attributes"]["reaction"]==86.0)
	print("PASS: hero gains above old cap, stops at 85 and keeps earned skills")

func _career_pair() -> void:
	var human := Data.fresh_career()
	var data := A.ensure(human)
	data["peak_age"]=23
	Roles.player_data(human)
	var npc := human.duplicate(true)
	npc["id"]="age_qa_npc"
	npc["development"]["is_player"]=false
	# Keep individual limits below both age curves to isolate workload and decay.
	var nd: Dictionary=npc["development"]
	for p in [human,npc]:
		p["development"]["talent_class"]="ORDINARY"
		p["development"]["potential"]=83.0
		for key in A.MECHANICS+A.MENTAL:
			p["development"]["attributes"][key]=35.0
			p["development"]["attribute_caps"][key]=58.0
		for role in Roles.ROLES: p["role_skills"][role]=50.0
	var prime_attributes: Dictionary={}
	for day in range(1,20*366+1):
		human["day"]=day
		npc["day"]=day
		A.sync_age(human,day)
		A.sync_age(npc,day)
		Roles.age_roles(human,day)
		Roles.age_roles(npc,day)
		if day%7<5 and day<8*366:
			A.train(human,"AIM",0.9)
			A.train(npc,"AIM",0.9)
			A.practice(human,"MIRAGE","RIFLER",1.0,false,"FACEIT",24)
			A.practice(npc,"MIRAGE","RIFLER",1.0,true,"FACEIT",24)
		assert(data["attributes"]==nd["attributes"] and data["maps"]==nd["maps"])
		assert(human["role_skills"]==npc["role_skills"])
		assert(data["peak_age"]==23 and nd["peak_age"]==23)
		if data["age_exact"]<23.0:
			assert(A.age_ceiling(data)==83.0 and A.age_ceiling(nd)<83.0)
		else:
			assert(A.age_ceiling(data)==A.age_ceiling(nd))
		if day==8*366:
			prime_attributes=data["attributes"].duplicate(true)
		if day==365*15:
			var saved: Dictionary=JSON.parse_string(JSON.stringify(human))
			assert(A.ensure(saved)["attributes"]==data["attributes"])
			var role_before: Dictionary=saved["role_skills"].duplicate(true)
			Roles.age_roles(saved,day)
			assert(saved["role_skills"]==role_before)
		Report.day(day,20*366,{"human_aim":data["attributes"]["aim"],"npc_aim":nd["attributes"]["aim"],"human_age":data["age_exact"]})
	assert(not prime_attributes.is_empty())
	var aim_loss := float(prime_attributes["aim"])-float(data["attributes"]["aim"])
	var utility_loss := float(prime_attributes["utility"])-float(data["attributes"]["utility"])
	var loss := A.AgeModel.decline_loss(data,float(data["age_exact"]))
	assert(aim_loss>utility_loss and utility_loss>0.0)
	assert(absf(aim_loss-1.5*loss)<0.25)
	assert(absf(utility_loss-0.5*loss)<0.25)
	assert(float(human["role_skills"]["AWP"])<50.0)
	assert(float(data["peak_ovr"])>=A.overall(data))
	# Existing saves keep their earned skills and dates when adopting the new rule.
	var old := human.duplicate(true)
	old["development"].erase("age_model_version")
	var before: Dictionary=old["development"].duplicate(true)
	A.ensure(old)
	assert(old["development"]["age_model_version"]==3)
	for key in ["attributes","birth_day","peak_age","peak_ovr","training_units"]:
		assert(old["development"][key]==before[key])
	# Explicit non-decaying date repair cannot consume the interval through ensure.
	var repair := human.duplicate(true)
	var attrs: Dictionary=repair["development"]["attributes"].duplicate(true)
	repair["day"]=int(repair["day"])+365
	A.sync_age(repair,int(repair["day"]),false)
	assert(repair["development"]["attributes"]==attrs)
	print("PASS: 20-year matched career, role aging, same-day idempotency, save migration")

func _veteran_training_cap() -> void:
	var human := Data.fresh_career()
	var d := A.ensure(human)
	d["peak_age"]=24
	d["potential"]=99.0
	var day := int(d["birth_day"])+roundi(40.0*A.YEAR_DAYS)+1
	human["day"]=day
	A.sync_age(human,day,false)
	for key in A.MECHANICS+A.MENTAL:
		d["attributes"][key]=90.0 if key in A.MENTAL else 60.0
	A.AgeModel.enforce_ceiling(d,A.MECHANICS+A.MENTAL)
	var before := A.overall(d)
	assert(before<=75.0)
	for i in range(10):
		A.train(human,"AIM",1.0)
		A.practice(human,"MIRAGE","RIFLER",1.0,false,"FACEIT",24)
		assert(A.overall(d)<=75.0)
	assert(A.overall(d)==before)

func _initialize() -> void:
	_paired_age()
	_player_training_cap()
	_veteran_training_cap()
	_career_pair()
	var fresh := Data.fresh_career()
	var d := A.ensure(fresh)
	assert(d["age"] == 18 and d["age_exact"]==18.0 and A.is_birthday(d, 1))
	assert(int(d["peak_age"])>=22 and int(d["peak_age"])<=25)
	assert(d["age_model_version"]==3)
	for n in range(500):
		A.train(fresh, ["AIM","UTILITY","GAME SENSE","MOVEMENT"][n%4])
	assert(A.overall(d)<=A.age_ceiling(d))
	var birthday_career := Data.fresh_career()
	birthday_career["day"] = 365
	W.ensure_world(birthday_career)
	Calendar.state(birthday_career)["minute"] = 1439
	assert(int(A.ensure(birthday_career)["age"]) == 18)
	Calendar.advance(birthday_career, 1)
	assert(int(A.ensure(birthday_career)["age"]) == 19)
	Report.day(1,1,{"phase":"birthday","age":birthday_career["development"]["age"]})
	assert(Calendar.state(birthday_career)["history"][0]["activity"] == "BIRTHDAY")
	var legacy := Data.fresh_career()
	legacy["day"] = 367
	assert(int(A.ensure(legacy)["age"]) == 19)
	W.ensure_world(legacy)
	var npc: Dictionary = legacy["faceit_players"][0]
	var age := int(npc["development"]["age"])
	var old_day := int(npc["development"]["age_day"])
	A.sync_age(npc, old_day + 367)
	assert(int(npc["development"]["age"]) >= age + 1 and int(npc["development"]["age"]) <= age + 2)
	assert(npc["career_life"]["birth_day"] == npc["development"]["birth_day"])
	var old_ovr := float(npc["skill"])
	A.sync_age(npc, old_day + 367)
	assert(float(npc["skill"]) == old_ovr)
	print("PASS: hero and NPC ceilings, birthdays, decline, NPC aging, migration and save persistence.")
	quit()
