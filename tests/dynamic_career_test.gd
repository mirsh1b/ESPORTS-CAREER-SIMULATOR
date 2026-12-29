extends SceneTree

const D = preload("res://scripts/dynamic_career.gd")
const Ledger = preload("res://scripts/career_contract_data.gd")

func _initialize() -> void:
	var c := {"day":10,"player_name":"Probe","skill":50.0}
	assert(is_zero_approx(D.modifier(c)))
	assert(not c.has("dynamic_career"), "Match power lookup must not mutate career.")
	var s := D.state(c)
	assert(D.choose_goal(c,"DEVELOPMENT"))
	assert(not D.choose_goal(c,"FACEIT FORM"))
	for index in range(5):
		D.activity(c,"TRAINING")
	assert(s["goal"]["status"]=="COMPLETED")
	assert(is_equal_approx(s.motivation,75.0))
	# A single bad day cannot erase a healthy player's motivation.
	s.motivation=58.0
	for index in range(5):
		D.match_result(c,"FACEIT",0.5,false)
	assert(s["phase"]=="CAREER CRISIS")
	assert(D.modifier(c)<0.0)
	var initial := float(s["motivation"])
	for index in range(3):
		D.activity(c,"REST")
	assert(is_equal_approx(initial,52.0))
	assert(is_equal_approx(float(s["motivation"]),initial+2.0))
	D.activity(c,"SLEEP")
	assert(is_equal_approx(s.motivation,54.0))
	s.motivation=67.0
	for index in range(5):
		D.match_result(c,"FACEIT",1.5,true)
	assert(s["phase"]=="BREAKTHROUGH")
	var ps := Ledger.state(c)
	ps["contract"]={"tag":"POL","tier":"T3","daily":20,"buyout":1000,"duration":56,"start":10,"end":66}
	ps["bench_since"]=10
	assert(D.request_transfer(c))
	assert(not D.request_transfer(c))
	c["day"]=13
	D.tick(c)
	assert(D.transfer_approved(c))
	assert(D.transfer_fee(c)==650)
	assert(D.withdraw_request(c))
	assert(D.transfer_fee(c)==1000)
	var late:=c.duplicate(true)
	late.day=59
	assert(D.transfer_fee(late)==700 and Ledger.state(late).contract.buyout==1000)
	late.day=66
	assert(D.transfer_fee(late)==0)
	assert(not D.request_transfer(c))
	D.released(c,"POL","test")
	ps["contract"]={}
	assert(not D.transfer_approved(c))
	D.signed(c,"POL","")
	assert(int(s["comebacks"])==1)
	var old := float(s["motivation"])
	D.tick(c)
	D.tick(c)
	assert(is_equal_approx(float(s["motivation"]),old))
	assert(D.choose_goal(c,"FACEIT FORM"))
	c["day"]=30
	D.tick(c)
	assert(s["goal"]["status"]=="FAILED")
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(int(D.state(restored)["comebacks"])==1)
	assert(D.state(restored)["goal"]["status"]=="FAILED")
	var damaged := {"day":30,"dynamic_career":{"motivation":INF,"phase":"BAD","events":[null,{"day":30,"kind":"NEW CONTRACT"},{"kind":"broken"}],"recent":[{"rating":"bad"},{"rating":1.2}],"goal":{"status":"ACTIVE","kind":"DEVELOPMENT","target":0,"progress":99,"deadline":40},"request":{"status":"PENDING","club":"POL","expires":"bad","decision_day":31}}}
	assert(is_zero_approx(D.modifier(damaged)))
	var repaired := D.state(damaged)
	assert(repaired["motivation"]==70.0 and repaired["phase"]=="STEADY CAREER")
	assert(repaired["events"].size()==1 and repaired["recent"].size()==1)
	assert(repaired["goal"]["target"]==5 and repaired["goal"]["progress"]==5 and repaired["request"].is_empty())
	D.match_result(damaged,"FACEIT",NAN,false)
	assert(repaired["recent"].size()==1)
	print("PASS: dynamic career goals, crisis, recovery, transfers, persistence")
	quit()
