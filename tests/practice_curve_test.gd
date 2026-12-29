extends SceneTree

const A = preload("res://scripts/player_attributes.gd")
const Data = preload("res://scripts/game_data.gd")
const Forecast = preload("res://scripts/training/forecast.gd")
const Meter = preload("res://scripts/clock/practice_meter.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check_curve(true,6.0,10.0,9.3)
	_check_curve(false,3.2,5.6,5.18)

	var c := Data.fresh_career()
	var d := A.ensure(c)
	var ledger := A.progress_state(d)
	var meter := Meter.new()
	root.add_child(meter)
	for load_before: float in [0.0,5.6,5.9,6.0,8.0,9.8]:
		ledger.used=load_before
		var forecast := Forecast.new(c,d,false)
		assert(forecast.ready() and forecast.drills[0].available)
		var drill := forecast.drills[0]
		assert(is_equal_approx(forecast.efficiency,A.practice_rate(load_before)))
		meter.sync(c,1)
		if load_before==8.0:
			assert(meter.tooltip_text.contains("82,5%"))
			var saved: Dictionary=JSON.parse_string(JSON.stringify(c))
			assert(A.remaining_practice(saved)==2.0 and A.practice_used_on(saved,1)==8.0)
			assert(A.practice_used_on(saved,2)==0.0 and A.practice_used_on(saved,1)==8.0)
		A.train(c,drill.kind)
		assert(is_equal_approx(drill.units,ledger.last.units))
		assert(is_equal_approx(drill.gain,ledger.last.gain))
		assert(is_equal_approx(drill.remaining_budget,A.remaining_practice(c)))
		assert(is_equal_approx(ledger.used,minf(load_before+1.0,10.0)))
		assert(is_equal_approx(ledger.last.units,A.Growth.practice_credit(load_before,ledger.used-load_before)))
	assert(Forecast.new(c,d,false).efficiency==0.0)
	meter.sync(c,1)
	assert(meter.tooltip_text.contains("исчерпан"))
	meter.sync(c,2)
	assert(meter.tooltip_text.contains("100,0%") and ledger.day==1)
	meter.free()
	print("PASS: meter, preview, depleted budget and non-mutating rollover")

	var hero := Data.fresh_career()
	var npc := {"id":"npc_load_test","skill":34.0}
	for profile in [hero,npc]:
		var dev := A.ensure(profile)
		var log := A.progress_state(dev)
		var player: bool = profile==hero
		log.used=6.0 if player else 3.2
		for i in (5 if player else 3): A.practice(profile,"MIRAGE","RIFLER",1.0,profile==npc,"FACEIT",24)
		assert(is_equal_approx(log.sources.FACEIT,3.30 if player else 1.98))
		assert(is_equal_approx(log.used,10.0 if player else 5.6))
		A.practice(profile,"MIRAGE","RIFLER",1.0,profile==npc,"FACEIT",24)
		assert(is_equal_approx(log.last.units,0.8*0.30))
		assert(is_equal_approx(log.match_overflow,0.8))
		profile.condition={"fatigue":50.0}
		assert(is_equal_approx(A.practice_efficiency(profile,8.0 if player else 4.4),0.7*0.825))
	print("PASS: separate player/NPC limits, match reserve and independent fatigue")
	quit()

func _check_curve(player: bool,full: float,limit: float,total: float) -> void:
	var rates := [1.0,0.9453125,0.825,0.7046875,0.65]
	for i in rates.size():
		var load_value := lerpf(full,limit,i/4.0)
		assert(is_equal_approx(A.Growth.practice_rate(load_value,player),rates[i]))
	var previous := 1.0
	var sum := 0.0
	for i in roundi(limit*100.0):
		var used := float(i)/100.0
		var rate := A.Growth.practice_rate(used+0.01,player)
		assert(rate<=previous and previous-rate<0.0022)
		var credit := A.Growth.practice_credit(used,0.01,player)
		assert(credit>=rate*0.01-1e-10 and credit<=previous*0.01+1e-10)
		sum+=credit
		previous=rate
	assert(is_equal_approx(sum,total))
	assert(is_equal_approx(A.Growth.practice_credit(full-0.2,1.0,player),0.2+A.Growth.practice_credit(full,0.8,player)))
	print("PASS: daily load curve and split credit ",sum)
