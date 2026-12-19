extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")
const Bridge := preload("res://scripts/native_faceit_round.gd")
const NATIVE := &"NRNativeRoundV1"

var checks := 0
var failures := 0
var valid := 0
var invalid := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<8: printerr("LIVE NATIVE TERMINAL FAIL ",label)

func _verify(trace: PackedFloat64Array,ct: int,model: int,emergency: bool,decider: int) -> void:
	var data:=PackedFloat64Array([ct,model,int(emergency),decider])
	data.append_array(trace)
	var expected:=Bridge._current_round_valid(trace,ct,model,emergency,decider)
	var accepted:=int(ClassDB.class_call_static(NATIVE,&"validate_terminal_v1",data))==1
	valid+=int(expected)
	invalid+=int(not expected)
	_check(accepted==expected,"terminal diagnostic must agree with script for valid and invalid traces")

func _fixture(n: int) -> Dictionary:
	var players: Array=[]
	for i in range(10):
		players.append({"id":"npc_%04d"%(n*10+i),"name":"Native %d"%i,"elo":865+i*83,"skill":34.0+i*5.7,
			"preferred_role":["ENTRY","RIFLER","AWP","SUPPORT","IGL"][i%5],"_ac_mode":["WH","AIM","","LEGIT","RAGE"][i%5],"_ac_model":1+n%2})
	return {"id":"native-terminal/%d"%n,"rounds":0,"seed":838369+n*13,
		"lobby":{"map":["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"][n%5],"round_balance_model":6+n%2,
			"rating_model_version":Match.RatingV2.CURRENT,"overtime_rules_version":Match.ScoreRules.CURRENT,
			"ours":players.slice(0,5),"theirs":players.slice(5,10),"our_avg":1031.0,"enemy_avg":1450.0,"auto_role_seed":41737}}

func _run() -> void:
	if not ClassDB.class_exists(NATIVE) or not ClassDB.class_has_method(NATIVE,&"combat_terminal_v1") or not ClassDB.class_has_method(NATIVE,&"validate_terminal_v1"):
		printerr("LIVE NATIVE TERMINAL requires the rebuilt native capability; fallback is not a pass")
		quit(2)
		return
	var custom:=PackedFloat64Array([0,0,0,-1,-1,-1])
	for victim in range(5,10): custom.append_array(PackedFloat64Array([1,0,victim,-1,0,0,-1]))
	for ct in range(2):
		for model in range(1,8):
			for decider in [-1,0,1,7]:
				_verify(custom,ct,model,false,decider)
				_verify(custom,ct,model,true,decider)
				_verify(custom.slice(0,-7),ct,model,false,decider)
	var rounds:=0
	for n in range(16):
		var room:=_fixture(n)
		var oracle:=Live._start_engine(room)
		var candidate:=Live._start_engine(room)
		oracle.native_round_enabled=true
		candidate.native_round_enabled=true
		var old:=Bridge.new()
		var strict:=Bridge.new()
		old.use_live_native_terminal=false
		strict.use_live_native_terminal=true
		oracle._native_round=old
		candidate._native_round=strict
		for i in range(38):
			if oracle.finished or candidate.finished: break
			var tactic: String=["AUTO_META","FAST","DEFAULT","BALANCED"][i%4]
			var buy: String=["AUTO","SAVE","FORCE"][i%3]
			if i in [3,16]:
				oracle.grief_plan={"round":i+1,"actor":1,"target":2,"penalty":41.25}
				candidate.grief_plan=oracle.grief_plan.duplicate(true)
			var expected:=oracle.play_round(tactic,buy)
			var actual:=candidate.play_round(tactic,buy)
			_check(var_to_bytes(expected)==var_to_bytes(actual),"same complete native events and round ordering")
			_check(oracle.rng.state==candidate.rng.state and var_to_bytes(oracle.players)==var_to_bytes(candidate.players),"same RNG and equipment after real native round")
			if i%3==0:
				var ct:=int(not candidate.starts_ct) if i<12 else int(candidate.starts_ct)
				var captain: Array=[0.35,0.70]
				var input:=strict.prepare_input(candidate,ct,"FAST","DEFAULT",false,captain,"B")
				var state_before:=candidate.rng.state
				var trace: PackedFloat64Array=ClassDB.class_call_static(NATIVE,&"combat_terminal_v1",input,candidate.rng)
				candidate.rng.state=state_before
				_check(not trace.is_empty(),"actual capability produced a nonempty native trace")
				_verify(trace,ct,candidate.round_balance_model,false,candidate.decider_team)
				for j in range(0,trace.size(),2):
					var changed:=trace.duplicate()
					changed[j]=[-1.0,0.5,8.0,99.0,INF,NAN][(j+i+n)%6]
					_verify(changed,ct,candidate.round_balance_model,false,candidate.decider_team)
			rounds+=1
		_check(var_to_bytes(oracle.result)==var_to_bytes(candidate.result),"whole exact native report")
		_check(oracle.native_round_count==oracle.result["rounds"].size() and candidate.native_round_count==candidate.result["rounds"].size(),"no silent script fallback across full matches")
	_check(valid>0 and invalid>0,"positive and negative validation branches both covered")
	print("LIVE NATIVE TERMINAL ",checks," checks; ",failures," failures; ",rounds," native rounds; ",valid," positive and ",invalid," negative trace checks")
	quit(0 if failures==0 else 1)
