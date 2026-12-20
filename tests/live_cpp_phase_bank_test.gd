extends SceneTree

const Live = preload("res://scripts/live_faceit.gd")
const Match = preload("res://scripts/match_simulator.gd")
const Bridge = preload("res://scripts/native_faceit_round.gd")
const Bank = preload("res://scripts/native_live_phase_bank.gd")
var checks:=0
var failures:=0
var packets:=0
var games:=0
var played:=0
var native_played:=0

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		if failures<8: printerr("LIVE PHASE FAIL ",label)
		failures+=1

func room(n: int, model: int=7) -> Dictionary:
	var people: Array=[]
	for i in range(10):
		var base:=31.25+i*5.31
		people.append({"id":"npc_%04d"%(201+n*11+i),"name":"Phase %d"%i,
			"elo":860+i*107,"skill":base,"preferred_role":Bank.ROLES[(n+i)%5],
			"role_skills":{"AWP":base+0.125},"_ac_mode":["","LEGIT","WH","AIM","RAGE"][i%5],"_ac_model":1+(i+n)%2})
	var lobby: Dictionary={"map":["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"][n%5],
		"ours":people.slice(0,5),"theirs":people.slice(5,10),"our_avg":1120.0,"enemy_avg":1500.0,
		"auto_role_seed":47543+n,"round_balance_model":model,"rating_model_version":Match.RatingV2.CURRENT,
		"overtime_rules_version":Match.ScoreRules.CURRENT}
	if n%2==0: Match.CSMeta.freeze(lobby,110)
	return {"id":"phase/%d"%n,"seed":593021+n*13,"rounds":0,"lobby":lobby}

func _packet_grid(n: int) -> void:
	var sim:=Live._start_engine(room(n,6+n%2))
	var old:=Bridge.new()
	var cpp:=Bridge.new()
	old.use_live_cpp_phases=false
	cpp.use_live_cpp_phases=true
	# Vary actual immutable coefficients before either implementation snapshots.
	for i in range(10):
		var p: Dictionary=sim.players[i]
		var attrs: Dictionary=p["development"]["attributes"]
		for k in range(Bank.ATTRS.size()): attrs[Bank.ATTRS[k]]=0.015625 + fmod(21.1173*i+11.9146*k+n*2.731,99.5)
		p["role_skill"]=37.125+(i+1)*1.113+n*0.02
		p["playing_style"]=Bank.STYLES[(i+n)%7]
		p["ac_mode"]=["","LEGIT","WH","AIM","RAGE"][i%5]
		p["ac_effects_version"]=1+(i+n)%2
		p["match_variation"]=[-37.1,28.125,7.99,-1.7,0.625][i%5]
		p["pro_game_factor"]=0.63+0.01731*i
		# Randomize map familiarity, all five positions and unassigned fallback.
		var bp: Dictionary=sim.result["scoreboard"][i]
		bp["ct_position"]=sim.RoleSystem.positions(sim.result["map"])[(n+i)%5] if i!=9 or n%2==0 else ""
		p["ct_type"]=sim.CTPositions.kind(sim.result["map"],bp["ct_position"])
	sim._reset_match_constants()
	var captains: Array=[0.35,0.77]
	for frame in range(48):
		var ct:=frame%2
		var tactic: String=Bridge.TACTICS[(frame/2)%3]
		var enemy: String=Bridge.TACTICS[(frame/4)%3]
		for i in range(10):
			var p: Dictionary=sim.players[i]
			p["weapon"]=Bank.WEAPONS[(i+frame/6)%4]
			p["kit"]=bool((frame/3+i)%2)
			p["armor"]=bool((i+frame)%2)
			p["utility"]=(i+frame)%4
			p["form"]=(frame-i)*0.156
			if frame in [3,20,29]: p["condition_power"]-=17.25
		var a:=old.prepare_input(sim,ct,tactic,enemy,false,captains,"B" if frame%2 else "A")
		var b:=cpp.prepare_input(sim,ct,tactic,enemy,false,captains,"B" if frame%2 else "A")
		var same:=a.size()==934 and a.to_byte_array()==b.to_byte_array()
		if not same and failures==0:
			for j in range(mini(a.size(),b.size())):
				if a.slice(j,j+1).to_byte_array()!=b.slice(j,j+1).to_byte_array():
					printerr("PACKET OFFSET ",j," a=",a[j]," b=",b[j]," map=",n," frame=",frame)
					break
		check(same,"934 packed double components")
		packets+=1
	check(cpp._phase_bank.size()==Bank.WORDS and old._phase_bank.is_empty(),"actually compiled bank")
	var held:=cpp._phase_bank
	cpp.reset()
	check(cpp._phase_bank.is_empty() and held.size()==Bank.WORDS,"local bank forgotten without invalidating old bytes")

func _actual_map(n: int) -> void:
	var frozen:=room(n,6+n%2)
	var original:=var_to_bytes(frozen)
	var ref:=Live._start_engine(frozen)
	var candidate:=Live._start_engine(frozen)
	var old:=Bridge.new()
	var cpp:=Bridge.new()
	old.use_live_cpp_phases=false
	cpp.use_live_cpp_phases=true
	ref._native_round=old
	candidate._native_round=cpp
	while not ref.finished and not candidate.finished and ref.score[0]+ref.score[1]<150:
		var j:=int(ref.result["rounds"].size())
		if j in [3,10]:
			# The real incident update changes this dynamic input mid-map.
			for i in range(10):
				ref.players[i]["condition_power"]-=12.75
				candidate.players[i]["condition_power"]-=12.75
		var tactic: String=["AUTO_META","FAST","DEFAULT","BALANCED"][(j+n)%4]
		var buy: String=["AUTO","SAVE","FORCE"][(j+n)%3]
		var expected:=ref.play_round(tactic,buy)
		var actual:=candidate.play_round(tactic,buy)
		check(var_to_bytes(expected)==var_to_bytes(actual),"round ledger, purchases, ordering")
		check(candidate.rng.state==ref.rng.state and var_to_bytes(ref.players)==var_to_bytes(candidate.players),"RNG and mutable players")
		check(var_to_bytes(ref.result["scoreboard"])==var_to_bytes(candidate.result["scoreboard"]),"cumulative board")
		played+=1
	check(ref.finished and candidate.finished and var_to_bytes(candidate.result)==var_to_bytes(ref.result),"whole game including chat, MVP, chemistry and rating")
	check(candidate.native_round_count==ref.native_round_count and candidate.native_round_count==candidate.result["rounds"].size(),"no script combat substituted")
	check(cpp._phase_bank.size()==Bank.WORDS and old._phase_bank.is_empty(),"active production phase path")
	check(var_to_bytes(frozen)==original,"read-only save fixture")
	native_played+=candidate.native_round_count
	games+=1

func _worker_path() -> void:
	var frozen: Array=[]
	var left:=Live.new()
	var right:=Live.new()
	var refs: Array=[]
	var cands: Array=[]
	for i in range(5):
		var r:=room(30+i,6+i%2)
		frozen.append(r)
		refs.append(left.engine(r))
		cands.append(right.engine(r))
		var a:=Bridge.new()
		var b:=Bridge.new()
		a.use_live_cpp_phases=false
		b.use_live_cpp_phases=true
		refs[i]._native_round=a
		cands[i]._native_round=b
	var original:=var_to_bytes(frozen)
	for step in range(4):
		await left._play_round_group_cooperative(frozen,0,refs,2,self)
		await right._play_round_group_cooperative(frozen,0,cands,2,self)
		for i in range(5):
			var a: Match=refs[i]
			var b: Match=cands[i]
			check(a.rng.state==b.rng.state and var_to_bytes(a.result)==var_to_bytes(b.result),"published worker round and RNG")
			check(var_to_bytes(a.players)==var_to_bytes(b.players) and b.native_round_count==step+1 and b._native_round._phase_bank.size()==Bank.WORDS,"native work ran on isolated live engines")
	check(var_to_bytes(frozen)==original and right._round_views.is_empty() and left._round_views.is_empty(),"joined without touching persisted rooms")
	var counts:=right.cpu_round_dispatch_counts()
	check(int(counts.get("groups",0))==4 and int(counts.get("round_calls",0))==20,"cooperative shard actually processed all 20 rounds")
	print("LIVE_PHASE_WORKER ",JSON.stringify(counts))

func _run() -> void:
	if not ClassDB.class_exists(&"NRNativeCoreV1") or not Bridge.available():
		printerr("Native core and real native round payload required")
		quit(2)
		return
	if "--bench" in OS.get_cmdline_user_args():
		_bench()
		return
	var bad:=PackedFloat64Array()
	bad.resize(609)
	bad[42]=NAN
	check(ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",60,bad).is_empty(),"malformed numeric packet")
	check(ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",60,PackedFloat64Array([1])).is_empty(),"bad length")
	for n in range(10): _packet_grid(n)
	print("PHASE PACKET ",packets," immutable-plus-dynamic round packets; ",failures," failures")
	for n in range(16): _actual_map(n)
	await _worker_path()
	var legacy:=Live._start_engine(room(0,5))
	check(Bank.build(legacy).is_empty(),"historical unsupported room stays in script")
	var h:=room(0)
	h["lobby"]["ours"][0]["id"]="you"
	var human:=Live._start_engine(h)
	check(Bank.build(human).is_empty(),"human context excluded")
	print("LIVE_PHASE_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"full_native_games":games,"rounds":played,"native_rounds":native_played,"packets":packets,"packet_words":934}))
	quit(1 if failures else 0)

func _bench() -> void:
	# End-to-end map start, round input packing, CPU fights, publication in the
	# engine, chat and finish. Independent warmed reference, balanced AB/BA.
	for rep in range(8):
		var times: Array[int]=[0,0]
		var ptime: Array[int]=[0,0]
		var rounds: Array[int]=[0,0]
		var active: Array[int]=[0,0]
		for arm_offset in range(2):
			var arm: int=(arm_offset+rep)%2
			for i in range(6):
				var r:=room(i*2+(rep%2),6+(i+rep)%2)
				var start:=Time.get_ticks_usec()
				var sim:=Live._start_engine(r)
				var bridge:=Bridge.new()
				bridge.use_live_cpp_phases=bool(arm)
				sim._native_round=bridge
				while not sim.finished: sim.play_round()
				times[arm]+=Time.get_ticks_usec()-start
				rounds[arm]+=sim.native_round_count
				active[arm]+=int(not bridge._phase_bank.is_empty())
				var packet_sim:=Live._start_engine(r)
				var pb:=Bridge.new()
				pb.use_live_cpp_phases=bool(arm)
				var ps:=Time.get_ticks_usec()
				for j in range(24):
					for k in range(10): packet_sim.players[k]["weapon"]=Bank.WEAPONS[(k+j/3)%4]
					pb.prepare_input(packet_sim,j%2,Bridge.TACTICS[(j/2)%3],Bridge.TACTICS[(j/4)%3],false,[0.39,0.63],"A" if j%2 else "B")
				ptime[arm]+=Time.get_ticks_usec()-ps
		check(rounds[0]==rounds[1] and rounds[0]>0 and active==[0,6],"timed real complete native route")
		print("LIVE_PHASE_BENCH ",JSON.stringify({"rep":rep,"maps":6,"rounds":rounds,"accepted":active,"full_us":times,"packets_144_us":ptime}))
	quit(1 if failures else 0)
