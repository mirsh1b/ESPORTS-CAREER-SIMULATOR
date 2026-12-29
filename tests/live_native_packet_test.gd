extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")
const Bridge := preload("res://scripts/native_faceit_round.gd")
const WORDS := 12+100+2+10*82
const WEAPONS := ["PISTOL","SMG","RIFLE","AWP"]

var failures := 0
var checks := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE NATIVE PACKET FAIL ",label)

func _room(model: int, map_name: String) -> Dictionary:
	var rows: Array=[]
	for i in range(10):
		rows.append({"id":"npc_%04d"%i,"name":"ABI %d"%i,"elo":945+i*97,"skill":35.0+i*4.9,
			"preferred_role":["IGL","SUPPORT","ENTRY","AWP","RIFLER"][i%5],"_ac_mode":["WH","AIM","","RAGE","LEGIT"][i%5],"_ac_model":1+i%2})
	return {"id":"packed/%d"%model,"seed":14771+model,"rounds":0,
		"lobby":{"map":map_name,"round_balance_model":model,"rating_model_version":Match.RatingV2.CURRENT,
			"overtime_rules_version":Match.ScoreRules.CURRENT,"ours":rows.slice(0,5),"theirs":rows.slice(5,10),
			"our_avg":1139.0,"enemy_avg":1624.0,"auto_role_seed":493}}

func _run() -> void:
	var native_cases:=0
	var frames:=0
	for model in range(1,Match.ROUND_BALANCE_VERSION+1):
		var sim:=Live._start_engine(_room(model,["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"][model%5]))
		# Force the packet builder on all accepted ABI layouts; product only
		# takes this path for current autonomous LIVE engines.
		sim.owned_live_context=true
		var ref:=Bridge.new()
		var candidate:=Bridge.new()
		ref.compact_live_rows=false
		candidate.compact_live_rows=true
		var retained:=PackedFloat64Array()
		var retained_bytes:=PackedByteArray()
		var captain: Array=[Match.RoundV4.captain_quality(sim.players,sim.result["scoreboard"],0),Match.RoundV4.captain_quality(sim.players,sim.result["scoreboard"],1)]
		# Compare shared contacts to a fresh packet for each tactic. The
		# header must still distinguish DEFAULT from BALANCED.
		for tactic_name in ["BALANCED","DEFAULT","FAST"]:
			var fresh:=Bridge.new()
			fresh.compact_live_rows=false
			var cold:=fresh.prepare_input(sim,0,tactic_name,tactic_name,false,captain,"A")
			var warm:=candidate.prepare_input(sim,0,tactic_name,tactic_name,false,captain,"A")
			_check(cold.size()==WORDS and var_to_bytes(cold)==var_to_bytes(warm),"cold tactic packet "+tactic_name)
			var expected_rows:=2 if tactic_name=="FAST" else 1
			for seat in range(10):
				_check(candidate.phase_cache[seat].size()==expected_rows and candidate.live_tail_rows[seat].size()==expected_rows,"only distinct contact weights cached")
		candidate.reset()
		for i in range(48):
			var ct:=i%2
			var tactic: String=Bridge.TACTICS[floori(float(i)/8.0)%3]
			var enemy: String=Bridge.TACTICS[floori(float(i)/6.0)%3]
			var site: String=["A","B"][floori(float(i)/2.0)%2]
			for player in range(10):
				var p: Dictionary=sim.players[player]
				p["weapon"]=WEAPONS[(player+floori(float(i)/4.0))%WEAPONS.size()]
				p["armor"]=bool((i+player)%2)
				p["kit"]=bool((player+floori(float(i)/3.0))%2)
				p["form"]=0.125*float(i-player)
				p["utility"]=(i+player)%4
				if i in [3,20,29]: p["condition_power"]=float(p["condition_power"])-10.85
			sim.morale.assign([float(i)*0.03125,-float(i)*0.0625])
			var expected:=ref.prepare_input(sim,ct,tactic,enemy,false,captain,site)
			var actual:=candidate.prepare_input(sim,ct,tactic,enemy,false,captain,site)
			_check(actual.size()==WORDS and var_to_bytes(actual)==var_to_bytes(expected),"ABI bytes %d/%d"%[model,i])
			if i==0:
				retained=actual
				retained_bytes=var_to_bytes(retained)
			else:
				_check(var_to_bytes(retained)==retained_bytes,"later preparation cannot mutate a returned payload")
				if not actual.is_empty(): actual[0]=999.0
				var repeat:=candidate.prepare_input(sim,ct,tactic,enemy,false,captain,site)
				_check(var_to_bytes(repeat)==var_to_bytes(expected),"receiver cannot mutate cached values")
			if Bridge.available() and not expected.is_empty() and i%8==0:
				var rng_before:=sim.rng.state
				var native_ref:=ref.run_prepared(sim,expected,ct,false,false)
				var rng_after:=sim.rng.state
				sim.rng.state=rng_before
				var native_packed:=candidate.run_prepared(sim,candidate.prepare_input(sim,ct,tactic,enemy,false,captain,site),ct,false,false)
				_check(var_to_bytes(native_packed)==var_to_bytes(native_ref) and sim.rng.state==rng_after,"native ordered trace and exact RNG state")
				if not native_packed.is_empty(): native_cases+=1
			frames+=1
		_check(candidate.live_tail_rows.size()==10,"owned path actually prepared ten caches")
		for row in candidate.live_tail_rows:
			_check(row.size()<=Bridge.LIVE_TAIL_LIMIT,"packed row cache is bounded per player")
		candidate.reset()
		_check(candidate.live_tail_rows.is_empty(),"engine restart discards old packed rows")
	if Bridge.available(): _check(native_cases>0,"native backend accepted at least one packet")
	print("LIVE NATIVE PACKET ",checks," checks; ",failures," failures; ",frames," payloads; ",native_cases," accepted native traces")
	quit(0 if failures==0 else 1)
