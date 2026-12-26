extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")
const Rating := preload("res://scripts/match_rating_v2.gd")
const WEAPONS := ["RIFLE","AWP","SMG","PISTOL"]

var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<8: printerr("LIVE FLAT RATING FAIL ",label)

func _case(n: int, rating_version: int) -> Dictionary:
	var players: Array=[]
	for i in range(10):
		players.append({"id":"npc_%04d"%(n*10+i),"name":"Exact rate %d"%i,"elo":920+i*101,"skill":29.0+i*5.7,
			"preferred_role":["ENTRY","RIFLER","AWP","SUPPORT","IGL"][i%5]})
	return {"id":"flat/%d"%n,"rounds":0,"seed":84771+n*733,
		"lobby":{"map":["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"][n%5],"round_balance_model":6+n%2,
			"rating_model_version":rating_version,"overtime_rules_version":Match.ScoreRules.CURRENT,
			"ours":players.slice(0,5),"theirs":players.slice(5,10),"our_avg":1135.0,"enemy_avg":1640.0,"auto_role_seed":41737}}

func _flat(events: Array, buys: Array, winner: int, scratch: PackedFloat64Array) -> bool:
	var expected:=Rating.round_contributions(events,buys,winner)
	var packed:=Rating.round_contributions_flat(events,buys,winner,scratch)
	if packed.size()!=30: return false
	for i in range(10):
		for f in range(Rating.FIELDS.size()):
			if var_to_bytes(packed[f*10+i])!=var_to_bytes(expected[i][Rating.FIELDS[f]]): return false
	return true

func _run() -> void:
	var scratch:=PackedFloat64Array()
	var rng:=RandomNumberGenerator.new()
	rng.seed=2741864
	for n in range(750):
		var purchases: Array=[]
		var events: Array=[]
		for i in range(12): purchases.append({"player":i-1,"weapon":WEAPONS[(n+i)%4]})
		for i in range(18):
			var event: Dictionary={"type":["plant","defuse","kill","kill","assist","flash","grenade","clutch","save"][(i+n)%9],
				"actor":rng.randi_range(-1,10),"target":rng.randi_range(-1,10),"damage":rng.randf_range(-10.0,90.0),"trade":i%2==0}
			if i%3==0: event["weapon"]=WEAPONS[(i+n)%4]
			events.append(event)
		_check(_flat(events,purchases,n%2,scratch),"ordered mixed and stale actors, gear and objective bonuses")
	var rounds:=0
	var native:=Rating.Batch.enabled and Rating.Batch.clock_batches and OS.get_environment("NR_ENABLE_NATIVE_BATCH_RATING")!="1"
	var prior_trace: bool=Rating.Batch.trace
	Rating.Batch.trace=true
	var runs_before: int=Rating.Batch.receipts[Rating.Batch.LIVE_BOARD]
	var modern_rounds:=0
	for n in range(12):
		var version:=Rating.LEGACY if n%4==0 else Rating.CURRENT
		var room:=_case(n,version)
		var a:=Live._start_engine(room)
		var b:=Live._start_engine(room)
		a.flat_live_rating=false
		b.flat_live_rating=true
		a.native_round_enabled=Match.NativeRound.available()
		b.native_round_enabled=a.native_round_enabled
		for i in range(38):
			if a.finished or b.finished: break
			var tactic: String=["AUTO_META","FAST","DEFAULT","BALANCED"][i%4]
			var buy: String=["AUTO","SAVE","FORCE"][i%3]
			var expected:=a.play_round(tactic,buy)
			var actual:=b.play_round(tactic,buy)
			_check(var_to_bytes(expected)==var_to_bytes(actual),"same full ordinary combat and economy")
			_check(a.rng.state==b.rng.state and var_to_bytes(a.result["scoreboard"])==var_to_bytes(b.result["scoreboard"]),"same cumulative rating and RNG")
			_check(_flat(actual["events"],actual["purchases"],int(actual["winner"]!="YOU"),scratch),"same weighted contribution bits on real round")
			if version==Rating.CURRENT:
				modern_rounds+=1
				var exact:=Rating.round_contributions_flat(actual.events,actual.purchases,int(actual.winner!="YOU"),scratch)
				_check(b._live_round_contributions.to_byte_array()==exact.to_byte_array(),"actual reward columns match reference bit-for-bit")
			rounds+=1
		_check(var_to_bytes(a.result)==var_to_bytes(b.result) and a.finished==b.finished,"whole map retains exact final ratings, MVP and finish")
		_check(b._live_round_contributions.size()==(30 if version==Rating.CURRENT else 0),"only modern rating uses the flat scratch")
	var resolved:=int(Rating.Batch.receipts[Rating.Batch.LIVE_BOARD])-runs_before
	Rating.Batch.trace=prior_trace
	print("LIVE BOARD rounds=",modern_rounds," native=",resolved)
	if native: _check(resolved==modern_rounds and resolved>0,"native rating covers ordinary modern rooms only")
	print("LIVE FLAT RATING ",checks," checks; ",failures," failures; ",rounds," actual rounds; native=",Match.NativeRound.available())
	quit(0 if failures==0 else 1)
