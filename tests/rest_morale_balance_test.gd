extends SceneTree
const Cal=preload("res://scripts/career_calendar.gd")
const Form=preload("res://scripts/player_form.gd")
const Rules=preload("res://scripts/match_controller_rules.gd")

const World=preload("res://scripts/living_world.gd")
const Activity=preload("res://scripts/npc_activity.gd")

func _early_shift() -> void:
	var day:=23
	var worker:={"id":"npc_0450","staff_start":7,"condition":{"sleep_debt_minutes":720.0}}
	var wake:=Activity.work_window(worker,day).x
	var goal:=Form.npc_sleep_target(worker,day)
	var span:=Activity.sleep_window(worker,day)
	assert(wake==420 and span.y<=wake and span.y-span.x>=goal)
	for late in [false,true]:
		var p:=worker.duplicate(true)
		var state:={"personal_clock_day":day,"sleep_slots":{}}
		var c:={"day":day,"faceit_players":[p],"living_world":state}
		World._plan_personal_sleep(state,p,day)
		if late: Activity.LifeTime.reserve(p,day,span.y-210,30,"IN MATCH")
		World.advance_personal(c,day,span.y)
		var sleep:Dictionary=Activity.LifeTime.entries(p)[-1]
		assert(sleep.kind=="SLEEPING" and sleep.end==Activity.LifeTime.stamp(day,span.y))
		assert(sleep.end-sleep.start==(180 if late else goal))
		assert(int(p.condition.sleep_debt_minutes)==(720 if late else mini(720,1200-goal)))
	print("PASS early shift respects the commute and late match settlement")

func _initialize() -> void:
	_early_shift()
	var legacy:={"day":320,"condition":{"sleep_debt_minutes":120.0},"calendar":{"history":[{"activity":"SLEEP","day":320}]}}
	var forecast:=Cal.sleep_projection(legacy,320,60,true,60)
	assert(forecast.hours==1.0 and not legacy.calendar.has("sleep_credit_day"))
	Cal.complete_sleep(legacy,60,true)
	assert(legacy.condition.sleep_debt==forecast.hours)
	var first:={"day":1}
	Cal.complete_sleep(first,15,true)
	assert(first.condition.sleep_debt==0.0)
	var partial:={"id":"npc_0450","dynamic_career":{"motivation":45.0}}
	Form.update(partial,"REST",1,1.0,false,24,true,480,15)
	assert(Rules.motivation(partial)==45.0)
	Form.update(partial,"REST",1,1.0,false,24,true,480,60)
	assert(Rules.motivation(partial)==47.0)
	print("PASS legacy nap forecast, fresh morning and actual rest duration")
	for debt in [0,240,720]:
		var c:={"day":21,"condition":{"sleep_debt_minutes":debt}}
		Cal.complete_sleep(c,300)
		var saved: Dictionary=JSON.parse_string(JSON.stringify(c))
		Cal.complete_sleep(saved,180)
		assert(is_equal_approx(saved.condition.sleep_debt_minutes,float(debt)))
		Cal.complete_sleep(saved,60)
		assert(saved.condition.sleep_debt_minutes==maxi(0,debt-60))
		saved.day=22
		Cal.complete_sleep(saved,360)
		assert(saved.condition.sleep_debt_minutes==mini(720,maxi(0,debt-60)+120))
	for i in 13: assert(is_equal_approx(Form.sleep_penalty({"sleep_debt":i}),Form.SLEEP_PENALTIES[i]))
	var p:={"id":"npc_test","condition":{"sleep_debt_minutes":720.0}}
	var target:=Form.npc_sleep_target(p,21)
	p.condition.sleep_debt_minutes=0
	assert(target==mini(540,Form.npc_sleep_target(p,21)+120))
	print("PASS split sleep, JSON reload, high debt, capped target and all combat knots")
	var hero:={"dynamic_career":{"motivation":100.0,"last_day":30}}
	Rules.daily(hero,31)
	Rules.daily(hero,31)
	assert(Rules.motivation(hero)==97)
	for i in 10: Rules.record_match(hero,31,0.4,false)
	assert(Rules.motivation(hero)==91)
	Rules.record_recovery(hero,31,"SLEEP")
	assert(Rules.motivation(hero)==91)
	hero.dynamic_career.motivation=50.0
	for i in 3: Rules.record_recovery(hero,32,"REST")
	assert(Rules.motivation(hero)==52)
	Rules.milestone(hero,"INVITE",32)
	Rules.milestone(hero,"INVITE",32)
	assert(Rules.motivation(hero)==55)
	hero.condition={"fatigue":65.0}
	Rules.daily(hero,32)
	assert(Rules.motivation(hero)==56.5)
	Rules.daily(hero,33)
	assert(is_equal_approx(Rules.motivation(hero),55.85))
	var prior:=0.0
	for i in 1001:
		hero.dynamic_career.motivation=i/10.0
		var rate:=Rules.training_factor(hero)
		assert(rate>=prior and rate-prior<0.005 if i>0 else is_equal_approx(rate,0.70))
		prior=rate
	assert(is_equal_approx(prior,1.12))
	var types: Dictionary={}
	for i in 100:
		var id:="npc_%04d"%i
		types[Rules.temperament({"id":id})]=true
	assert(types.size()==6)
	print("PASS morale limits, daily mean reversion, smooth curve and stable personalities")
	quit()
