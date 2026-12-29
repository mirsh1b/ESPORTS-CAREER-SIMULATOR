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

func _motivation_memory() -> void:
	var levels:={}
	for i in 200:
		var p:={"id":"npc_%04d"%i,"dynamic_career":{"motivation":70.0}}
		var base:=Rules.baseline(p)
		assert(base>=63 and base<=84)
		levels[base]=true
		p["career_life"]={"club":"NEW"}
		assert(Rules.baseline(p)==base)
		Rules.daily(p,42)
		assert(is_equal_approx(Rules.motivation(p),snappedf(70.0+(base-70.0)*0.08,0.01)))
	assert(levels.size()>=20)
	var fresh:={"id":"npc_0450"}
	Rules.daily(fresh,1)
	var normal:=Rules.baseline(fresh)
	assert(normal==Rules.baseline({"id":"npc_alt_0450_1"}))
	assert(Rules.motivation(fresh)==normal)
	fresh.dynamic_career.motivation=normal-1
	Rules.record_recovery(fresh,1,"REST")
	assert(Rules.motivation(fresh)==normal)
	var hero:={"dynamic_career":{"motivation":90.0,"motivation_day":10}}
	var single:=hero.duplicate(true)
	var streak:=hero.duplicate(true)
	var cup:=hero.duplicate(true)
	var title:=hero.duplicate(true)
	# A 0.8-rated win has zero immediate net change for this player.
	Rules.record_match(single,10,0.8,true)
	for i in 3: Rules.record_match(streak,10,0.8,true)
	cup.dynamic_career.motivation=84
	Rules.milestone(cup,"AMATEUR",10)
	title.dynamic_career.motivation=80
	Rules.milestone(title,"CHAMPION",10)
	for i in 3: Rules.record_match(title,10,0.8,true)
	assert(title.dynamic_career.inspired_until==17)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(title))
	for p in [hero,single,streak,cup,title,saved]:
		Rules.daily(p,17)
		var value:=Rules.motivation(p)
		Rules.daily(p,17)
		assert(Rules.motivation(p)==value)
	assert(Rules.motivation(hero)<Rules.motivation(single))
	assert(Rules.motivation(single)<Rules.motivation(streak))
	assert(Rules.motivation(streak)<Rules.motivation(cup))
	assert(Rules.motivation(cup)<Rules.motivation(title))
	assert(Rules.motivation(saved)==Rules.motivation(title))
	var high:=Rules.motivation(title)
	Rules.daily(title,18)
	assert(is_equal_approx(Rules.motivation(title),snappedf(high+(70.0-high)*0.08,0.01)))
	var broken:={"dynamic_career":{"motivation":40.0,"motivation_day":10}}
	for i in 2: Rules.record_match(broken,10,0.8,true)
	Rules.record_match(broken,10,1.2,false)
	Rules.record_match(broken,10,0.8,true)
	assert(broken.dynamic_career.win_streak==1 and not broken.dynamic_career.has("inspired_until"))
	Rules.daily(broken,11)
	assert(is_equal_approx(Rules.motivation(broken),42.4))
	Rules.record_match(broken,14,0.8,true)
	assert(broken.dynamic_career.win_streak==1)
	print("PASS stable individual levels, win, streak, slump, trophy duration and reload")

func _initialize() -> void:
	_motivation_memory()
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
	assert(is_equal_approx(Rules.motivation(hero),97.6))
	for i in 10: Rules.record_match(hero,31,0.4,false)
	assert(is_equal_approx(Rules.motivation(hero),91.6))
	Rules.record_recovery(hero,31,"SLEEP")
	assert(is_equal_approx(Rules.motivation(hero),91.6))
	hero.dynamic_career.motivation=50.0
	for i in 3: Rules.record_recovery(hero,32,"REST")
	assert(Rules.motivation(hero)==52)
	Rules.milestone(hero,"INVITE",32)
	Rules.milestone(hero,"INVITE",32)
	assert(Rules.motivation(hero)==55)
	hero.condition={"fatigue":65.0}
	Rules.daily(hero,32)
	assert(is_equal_approx(Rules.motivation(hero),56.2))
	Rules.daily(hero,33)
	assert(is_equal_approx(Rules.motivation(hero),55.30))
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
