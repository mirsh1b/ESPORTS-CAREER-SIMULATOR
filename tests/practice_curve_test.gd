extends SceneTree

const A = preload("res://scripts/player_attributes.gd")
const Data = preload("res://scripts/game_data.gd")
const Forecast = preload("res://scripts/training/forecast.gd")
const Meter = preload("res://scripts/clock/practice_meter.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	assert(A.practice_rate(0.0)==1.0 and A.practice_rate(3.2)==1.0)
	assert(is_equal_approx(A.practice_rate(3.8),0.9453125))
	assert(is_equal_approx(A.practice_rate(4.4),0.825))
	assert(is_equal_approx(A.practice_rate(5.0),0.7046875))
	assert(is_equal_approx(A.practice_rate(5.6),0.65))
	var previous := 1.0
	var sum := 0.0
	for i in 560:
		var used := float(i)/100.0
		var rate := A.practice_rate(used+0.01)
		assert(rate<=previous and previous-rate<0.0022)
		var credit := A.Growth.practice_credit(used,0.01)
		assert(credit>=rate*0.01-1e-10 and credit<=previous*0.01+1e-10)
		sum+=credit
		previous=rate
	assert(is_equal_approx(sum,5.18))
	assert(is_equal_approx(A.Growth.practice_credit(3.0,1.0),0.2+A.Growth.practice_credit(3.2,0.8)))
	print("PASS: daily load curve and split credit ",sum)

	var c := Data.fresh_career()
	var d := A.ensure(c)
	var ledger := A.progress_state(d)
	var meter := Meter.new()
	root.add_child(meter)
	for load_before: float in [0.0,2.9,3.2,4.4,5.4]:
		ledger.used=load_before
		var forecast := Forecast.new(c,d,false)
		assert(forecast.ready() and forecast.drills[0].available)
		var drill := forecast.drills[0]
		assert(is_equal_approx(forecast.efficiency,A.practice_rate(load_before)))
		meter.sync(c,1)
		if load_before==4.4: assert(meter.tooltip_text.contains("82,5%"))
		A.train(c,drill.kind)
		assert(is_equal_approx(drill.units,ledger.last.units))
		assert(is_equal_approx(drill.gain,ledger.last.gain))
		assert(is_equal_approx(drill.remaining_budget,A.remaining_practice(c)))
		assert(is_equal_approx(ledger.used,minf(load_before+1.0,5.6)))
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
		log.used=3.2
		for i in 3: A.practice(profile,"MIRAGE","RIFLER",1.0,profile==npc,"FACEIT",24)
		assert(is_equal_approx(log.sources.FACEIT,1.98))
		assert(is_equal_approx(log.used,5.6))
		A.practice(profile,"MIRAGE","RIFLER",1.0,profile==npc,"FACEIT",24)
		assert(is_equal_approx(log.last.units,0.8*0.30))
		assert(is_equal_approx(log.match_overflow,0.8))
		profile.condition={"fatigue":50.0}
		assert(is_equal_approx(A.practice_efficiency(profile,4.4),0.7*0.825))
	print("PASS: player/NPC parity, match reserve and independent fatigue")
	quit()
