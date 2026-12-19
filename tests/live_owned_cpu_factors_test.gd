extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")

var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE OWNED CPU FACTORS FAIL ",label)

func _fixture(model: int, n: int) -> Dictionary:
	var people: Array=[]
	for i in range(10):
		people.append({"id":"npc_%04d"%(n*10+i),"name":"Detached %d"%i,"elo":740+i*117+n*57,
			"skill":29.0+i*4.8,"preferred_role":["ENTRY","SUPPORT","IGL","AWP","RIFLER"][i%5],
			"_ac_mode":["","LEGIT","WH","AIM","RAGE"][(i+n)%5],"_ac_model":1+n%2,
			"role_skills":{"AWP":32.0+i*6.9},"condition":{"form":float(i-4)*0.7}})
	var result: Dictionary={"id":"factors/%d/%d"%[model,n],"seed":4282031+n*11,"rounds":0,
		"lobby":{"ours":people.slice(0,5),"theirs":people.slice(5,10),"our_avg":1275.0,"enemy_avg":1630.0,
			"map":["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"][n%5],"round_balance_model":model,
			"rating_model_version":Match.RatingV2.CURRENT,"overtime_rules_version":Match.ScoreRules.CURRENT}}
	if n%2==0: Match.CSMeta.freeze(result["lobby"],110)
	return result

func _run() -> void:
	var cases := 0
	var played := 0
	for model in range(6,Match.ROUND_BALANCE_VERSION+1):
		for n in range(5):
			var room:=_fixture(model,n)
			var ref:=Live._start_engine(room)
			var candidate:=Live._start_engine(room)
			ref.reuse_owned_live_factors=false
			candidate.reuse_owned_live_factors=true
			ref.native_round_enabled=false
			candidate.native_round_enabled=false
			for round_no in range(40):
				if ref.finished or candidate.finished: break
				if round_no in [3,11,16]:
					# Same authoritative update as an incident; old probabilities
					# must not survive the new condition, even on a saved weapon.
					for sim in [ref,candidate]:
						for p in sim.players: p["condition_power"]=float(p["condition_power"])-17.25
				var tactic: String=["AUTO_META","FAST","DEFAULT","BALANCED"][round_no%4]
				var buy: String=["AUTO","FORCE","AUTO","SAVE"][(n+round_no)%4]
				var expected:=ref.play_round(tactic,buy)
				var actual:=candidate.play_round(tactic,buy)
				_check(var_to_bytes(expected)==var_to_bytes(actual),"events, score and economy, case %d round %d"%[cases,round_no])
				_check(ref.rng.state==candidate.rng.state and var_to_bytes(ref.players)==var_to_bytes(candidate.players),"RNG, gear and condition")
				played+=1
			_check(not candidate._live_contacts.is_empty() and not candidate._live_captains.is_empty(),"private factors were actually used")
			_check(var_to_bytes(ref.result)==var_to_bytes(candidate.result),"whole ordered match report")
			_check(ref.finished==candidate.finished and ref.rng.state==candidate.rng.state,"same complete/recoverable state")
			cases+=1
	var rejected:=_fixture(Match.ROUND_BALANCE_VERSION,0)
	rejected["lobby"]["ours"][0]["id"]="you"
	_check(not Live._start_engine(rejected).reuse_owned_live_factors,"human fixture uses general-purpose engine path")
	_check(not Live._start_engine(_fixture(5,0)).reuse_owned_live_factors,"legacy V5 keeps previous derivation path")
	print("LIVE OWNED CPU FACTORS ",checks," checks; ",failures," failures; ",played," replayed rounds across ",cases," matches")
	quit(0 if failures==0 else 1)
