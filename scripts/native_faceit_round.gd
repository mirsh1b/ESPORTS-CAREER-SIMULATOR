extends RefCounted
# Native loop returns only ordered combat events. Godot retains authoritative
# purchases, scoreboards, economy, incidents, progression and save state.
const TACTICS := ["BALANCED","FAST","DEFAULT"]
const REASONS := ["ELIMINATION","DEFUSE","BOMB EXPLODED","TIME EXPIRED"]
const WEAPONS := {"PISTOL":0,"SMG":1,"RIFLE":2,"AWP":3}
const MAX_PLANT_STEP := 9
const MAX_TRACE_VALUES := 384
const INPUT_WORDS := 114+10*82
const PhaseBank = preload("res://scripts/native_live_phase_bank.gd")
const Perf = preload("res://scripts/match_performance.gd")
const Cuda = preload("res://scripts/cuda_hybrid.gd")
const Form = preload("res://scripts/player_form.gd")
const Ranked = preload("res://scripts/ranked_match_model.gd")
const RoundV4 = preload("res://scripts/faceit_round_model.gd")
const Positions = preload("res://scripts/ct_positions.gd")
var use_live_cpp_phases := PhaseBank.requested(OS.get_name(),OS.get_environment("NR_LIVE_CPP_PHASE_BANK"))
var _phase_bank := PackedFloat64Array()
var pair_factors := PackedFloat64Array()
var phase_cache: Array[Dictionary] = []
var static_rows: Array[PackedFloat64Array] = []
var headshot_cache: Array[Dictionary] = []
# Site access, planter and defuser scores depend only on immutable match
# attributes, the selected site, AWP status and current kit. At most 12
# rows per player (3 site classes x 2 weapon classes x 2 kit states).
const ROW_CACHE_LIMIT := 12
var row_cache: Array[Dictionary] = []
# Only autonomous LIVE enables row-tail reuse. These packed suffixes are
# never returned to callers, mutated, or shared across independent engines.
const LIVE_TAIL_LIMIT := 4
var live_tail_rows: Array[Dictionary] = []
var compact_live_rows := OS.get_environment("NR_LIVE_NATIVE_ROWS")!="0"
var _cuda_npc_only := false
static var enabled := available()
# Payload capability is immutable after native bootstrap. Older payloads
# still use the original combat entry point and script-side validator.
var _checked_combat := ClassDB.class_exists(&"NRNativeRoundV1") and ClassDB.class_has_method(&"NRNativeRoundV1",&"combat_checked")
var _terminal_combat := ClassDB.class_exists(&"NRNativeRoundV1") and ClassDB.class_has_method(&"NRNativeRoundV1",&"combat_terminal_v1")
var use_live_native_terminal := OS.get_environment("NR_LIVE_NATIVE_TERMINAL")!="0"

static func available() -> bool:
	return ClassDB.class_exists(&"NRNativeRoundV1") and ClassDB.class_has_method(&"NRNativeRoundV1",&"combat")

func reset() -> void:
	_phase_bank=PackedFloat64Array()
	pair_factors.clear()
	phase_cache.clear()
	static_rows.clear()
	headshot_cache.clear()
	row_cache.clear()
	live_tail_rows.clear()
	_cuda_npc_only=false

func _prepare(sim) -> void:
	if not static_rows.is_empty(): return
	if use_live_cpp_phases and Cuda.mode==0 and sim.owned_live_context:
		_phase_bank=PhaseBank.build(sim)
	if Cuda.mode!=0: _cuda_npc_only=Cuda.npc_only(sim.result.get("scoreboard",[]))
	for i in range(10):
		var p: Dictionary = sim.players[i]
		var a: Dictionary = p["development"]["attributes"]
		var role: String = sim.result["scoreboard"][i]["role"]
		var support_bonus: float = 0.22+float(p["role_skill"])*0.002 if role=="SUPPORT" else 0.0
		static_rows.append(PackedFloat64Array([float(a["clutch"])*0.12,float(a["communication"]),Perf.trade_exposure(str(p["playing_style"])),0.10+float(a["utility"])*0.005+support_bonus,int(role=="SUPPORT"),Ranked.support_quality(a),Ranked.assist_weight(a,0,role,1.0),Ranked.assist_weight(a,1,role,1.0),Ranked.utility_chance(a,role),Ranked.flash_chance(a,role)]))
		phase_cache.append({})
		headshot_cache.append({})
		row_cache.append({})
	for a in range(10):
		for b in range(10): pair_factors.append(sim._pair_factor(a,b))

func _phase_data(sim,i:int,weapon:String,ct:bool,tactic:String,code:int) -> PackedFloat64Array:
	var cache: Dictionary = phase_cache[i]
	# All three tactic offsets are already in every phase. Only FAST
	# changes contact weights, just like the scripted live factor cache.
	var key := code*4+int(ct)*2+int(tactic=="FAST")
	if cache.has(key): return cache[key]
	if not _phase_bank.is_empty() and code>=0:
		var start:=((i*4+code)*2+int(ct))*63
		var phases:=_phase_bank.slice(start,start+60)
		if tactic=="FAST":
			for j in range(3): phases[j*20+19]=_phase_bank[start+60+j]
		cache[key]=phases
		return phases
	var data := PackedFloat64Array()
	var p: Dictionary = sim.players[i]
	var role: String = sim.result["scoreboard"][i]["role"]
	for step in [0,3,4]:
		var phase := 0 if step==0 else (1 if step==3 else 2)
		data.append_array(sim._round_terms(i,step,ct,weapon,phase))
		var contact := Perf.contact_weight(role,step,ct,tactic)*Perf.match_contact_multiplier(float(p["match_variation"]))*Perf.style_contacts(str(p["playing_style"]),step,weapon)*Positions.contact(str(p["ct_type"]),step,ct)
		if sim.round_balance_model>=Ranked.VERSION: contact*=Ranked.initiative(p["development"]["attributes"],weapon)
		data.append(contact*float(sim._cheat_contact(i,step,ct)))
	cache[key]=data
	return data

func _input(sim,ct:int,tactic:String,enemy:String,emergency:bool,captain:Array,site:String) -> PackedFloat64Array:
	_prepare(sim)
	var tactic_code:=TACTICS.find(tactic)
	var enemy_code:=TACTICS.find(enemy)
	var site_code:=0 if site=="A" else (1 if site=="B" else -1)
	var compact: bool=compact_live_rows and sim.owned_live_context and site_code>=0 and tactic_code>=0 and enemy_code>=0
	if compact and live_tail_rows.is_empty():
		for i in range(10): live_tail_rows.append({})
	var data := PackedFloat64Array([sim.round_balance_model,ct,tactic_code,enemy_code,int(emergency),sim.decider_team,sim.cohesion[0],sim.cohesion[1],sim.morale[0],sim.morale[1],int(int(sim.meta_snapshot.get("serial",0))>0),int(sim.chemistry_active)])
	data.append_array(pair_factors)
	data.append_array(PackedFloat64Array(captain))
	var anchors: Array = RoundV4.ANCHORS.get(str(sim.result["map"]).to_upper(),{}).get(site,[])
	for i in range(10):
		var p: Dictionary = sim.players[i]
		var weapon: String = p["weapon"]
		var code := int(WEAPONS.get(weapon,-1))
		if code<0: return PackedFloat64Array()
		var condition := float(p["condition_power"])
		var kit:=int(p["kit"])
		data.append_array(PackedFloat64Array([code,kit,int(p["armor"]),int(p["utility"]),float(p["form"]),float(p["match_variation"]),condition]))
		var hs: Dictionary = headshot_cache[i]
		if hs.get("condition",INF)!=condition:
			hs.clear()
			hs["condition"]=condition
			if not live_tail_rows.is_empty(): live_tail_rows[i].clear()
		if not hs.has(code): hs[code]=sim._cheat_headshot(i,weapon,condition)
		var headshot:=float(hs[code])
		var is_ct:=int(i>=5)==ct
		var team_tactic:=tactic if i<5 else enemy
		if compact and kit in [0,1]:
			# The actual tactic stays in the packet header, outside this tail.
			var key:=code*16+int(is_ct)*8+int(team_tactic=="FAST")*4+site_code*2+kit
			var tails: Dictionary=live_tail_rows[i]
			if not tails.has(key):
				if tails.size()>=LIVE_TAIL_LIMIT: tails.erase(tails.keys()[0])
				# Exactly the existing ABI order: ten immutable stats, one
				# headshot term, four geometry terms, three 20-word phases.
				var tail:=static_rows[i].duplicate()
				tail.append(headshot)
				tail.append_array(_geometry(sim,i,weapon,site,anchors))
				tail.append_array(_phase_data(sim,i,weapon,is_ct,team_tactic,code))
				tails[key]=tail
			data.append_array(tails[key])
		else:
			data.append_array(static_rows[i])
			data.append(headshot)
			data.append_array(_geometry(sim,i,weapon,site,anchors))
			data.append_array(_phase_data(sim,i,weapon,is_ct,team_tactic,code))
	return data

func _geometry(sim,i:int,weapon:String,site:String,anchors:Array) -> PackedFloat64Array:
	var p: Dictionary = sim.players[i]
	var site_code := 0 if site=="A" else (1 if site=="B" else 2)
	var key := (site_code*2+int(weapon=="AWP"))*2+int(p["kit"])
	var cache: Dictionary = row_cache[i]
	if cache.has(key): return cache[key]
	var a: Dictionary = p["development"]["attributes"]
	var board: Dictionary = sim.result["scoreboard"][i]
	var role := str(board["role"])
	var readiness := 0.7+0.3*(float(a.get("positioning",34.0))+float(a.get("game_sense",34.0)))/200.0
	var cover := readiness*(1.0 if board.get("ct_position","") in anchors else 0.30)
	var planter := 0.25*(float(a.get("game_sense",34.0))+float(a.get("positioning",34.0)))+(15.0 if role=="SUPPORT" else (8.0 if role=="IGL" else 0.0))-(20.0 if weapon=="AWP" else 0.0)
	var defuser := (100.0 if p["kit"] else 0.0)+float(a.get("positioning",34.0))*0.5+float(a.get("game_sense",34.0))*0.5
	var values := PackedFloat64Array([RoundV4.trade_exposure(a,weapon),cover,planter,defuser])
	cache[key]=values
	return values

# Reject invalid ABI/results before changing game data. Every draw is rolled
# back on failure, so an unavailable or rejected native call is deterministic.
static func _valid(trace: PackedFloat64Array) -> bool:
	if trace.size()<13 or trace.size()>MAX_TRACE_VALUES or (trace.size()-6)%7!=0: return false
	for v in trace:
		if not is_finite(v) or v!=floorf(v) or v< -1.0 or v>100.0: return false
	if trace[0]<0 or trace[0]>1 or trace[1]<0 or trace[1]>3 or trace[2]<0 or trace[2]>1: return false
	if trace[3]< -1 or trace[3]>4 or (trace[4]!=-1 and (trace[4]<5 or trace[4]>9)): return false
	if trace[5]< -1 or trace[5]>MAX_PLANT_STEP: return false
	var live := 1023
	var last := -1
	for at in range(6,trace.size(),7):
		var k := int(trace[at])
		var a := int(trace[at+1])
		var b := int(trace[at+2])
		var h := int(trace[at+3])
		var flags := int(trace[at+4])
		if k<1 or k>9 or flags<0 or flags>31: return false
		if (k==1 or k==2 or k==3 or k==5) and (a<0 or a>9 or not (live & (1<<a))): return false
		if k==8 or k==9:
			if a<0 or a>9 or b<0 or b>9 or (a<5)==(b<5) or not (live & (1<<a)) or not (live & (1<<b)): return false
			if h!=-1 and (h<0 or h>9 or h==a or (h<5)!=(a<5) or not (live & (1<<h))): return false
			if h<0 and (flags&3): return false
			if k==8 and (flags&8): return false
			if k==8 and (flags&16) and (flags!=16 or h!=-1): return false
			if k==9 and (flags&24): return false
			if (k==8 and (trace[at+5]<=0 or trace[at+5]>=100)) or (k==9 and trace[at+5]!=0): return false
			last=-1
			continue
		if k!=1: continue
		if b<0 or b>9 or (a<5)==(b<5) or not (live & (1<<b)): return false
		if h!= -1 and (h<0 or h>9 or h==a or (h<5)!=(a<5) or not (live & (1<<h))): return false
		if h<0 and (flags&3): return false
		if flags&16: return false
		if flags&8 and (last<0 or trace[at+6]!=last): return false
		if trace[at+5]<0 or trace[at+5]>100: return false
		live &= ~(1<<b)
		last=b
	return true

# The transport validator above also recognizes historical HIT/MISS records.
# They are not legal output of the current lethal-duel engine. Verify the
# terminal outcome as well: a structurally valid but truncated trace must
# never be published as a completed round. No RNG or game state is touched.
static func _current_round_valid(trace: PackedFloat64Array,ct: int,model: int=1,emergency: bool=false,decider: int=-1) -> bool:
	if ct<0 or ct>1 or model<1 or (emergency and decider not in [0,1]) or not _valid(trace): return false
	var t := 1-ct
	var winner := int(trace[0])
	var reason := int(trace[1])
	var alive: Array[int] = [5,5]
	var kills := 0
	var plant_step := -1
	var terminal := 0
	var last_kind := 0
	var saved := 0
	for at in range(6,trace.size(),7):
		var kind := int(trace[at])
		var actor := int(trace[at+1])
		if terminal!=0 or kind>=8 or (emergency and kind!=1): return false
		if saved!=0 and kind not in [5,6]: return false
		match kind:
			1:
				if alive[0]==0 or alive[1]==0 or (plant_step>=0 and kills-plant_step>=4): return false
				if emergency and int(actor>=5)!=decider: return false
				var victim := int(trace[at+2])
				var helper := int(trace[at+3])
				var flags := int(trace[at+4])
				if (helper<0 or (flags&2)!=0) and trace[at+5]!=0: return false
				alive[int(victim>=5)]-=1
				kills+=1
			2:
				if plant_step>=0 or int(actor>=5)!=t or alive[0]==0 or alive[1]==0 or kills<(3 if model>=4 else 2): return false
				plant_step=kills
			3:
				if plant_step<0 or int(actor>=5)!=ct: return false
				terminal=kind
			4:
				if plant_step<0 or kills-plant_step<4: return false
				terminal=kind
			6:
				if plant_step<0 or saved==0 or saved!=alive[ct]: return false
				terminal=kind
			5:
				if plant_step<0 or int(actor>=5)!=ct or kills-plant_step<2 or kills-plant_step>=4 or alive[ct]>2 or alive[t]<alive[ct]+2: return false
				# Every surviving CT is saved exactly once, in roster order.
				# Transport validation already guarantees the actor is alive.
				for earlier in range(6,at,7):
					if int(trace[earlier])==5 and int(trace[earlier+1])>=actor: return false
				saved+=1
			7:
				if plant_step>=0 or kills<6 or alive[0]==0 or alive[1]==0: return false
				terminal=kind
		last_kind=kind
	if kills<1 or kills>9 or int(trace[5])!=plant_step or bool(trace[2])!=(plant_step>=0): return false
	match reason:
		0: return terminal==0 and last_kind==1 and alive[1-winner]==0 and alive[winner]>0 and (winner==t or plant_step<0)
		1: return winner==ct and terminal==3 and alive[ct]>0 and alive[t]==0
		2: return winner==t and terminal in [4,6]
		3: return winner==ct and terminal==7
	return false

func prepare_input(sim,ct:int,tactic:String,enemy:String,emergency:bool,captain:Array,site:String) -> PackedFloat64Array:
	# A malformed ABI header would be rejected by the native validator. Reject
	# it before caching phase rows: tactic=-1 can otherwise alias a valid key.
	if ct not in [0,1] or tactic not in TACTICS or enemy not in TACTICS or captain.size()!=2: return PackedFloat64Array()
	if not sim.match_constants_enabled or not sim.round_terms_enabled or not sim.power_cache_enabled or sim.round_balance_model not in [1,2,3,4,5,Perf.LOW_VARIANCE_VERSION,Form.COMBAT_BALANCE_VERSION] or Ranked.VERSION!=3 or RoundV4.VERSION!=4: return PackedFloat64Array()
	return _input(sim,ct,tactic,enemy,emergency,captain,site)

func run(sim,ct:int,tactic:String,enemy:String,emergency:bool,captain:Array,site:String) -> PackedFloat64Array:
	return run_prepared(sim,prepare_input(sim,ct,tactic,enemy,emergency,captain,site),ct,emergency)

func run_prepared(sim,data: PackedFloat64Array,ct: int,emergency: bool,allow_cuda: bool=true) -> PackedFloat64Array:
	if data.is_empty(): return PackedFloat64Array()
	# The shipping native module exposes combat_checked; older payloads
	# retain combat. Both use the same lethal-duel and objective-timing model.
	var saved_rng: int = sim.rng.state
	var cuda_scope: int=sim.cuda_batch_scope if _cuda_npc_only else 0
	var observe_cuda: bool=allow_cuda and cuda_scope>0 and Cuda.available(Cuda.FACEIT)
	if observe_cuda and cuda_scope==2:
		var candidate:=Cuda.offer(Cuda.FACEIT,data,saved_rng)
		if not candidate.is_empty():
			var gpu_trace: PackedFloat64Array=candidate["trace"]
			# GPU candidates must pass the same current-rules gate as CPU output.
			if _current_round_valid(gpu_trace,ct,int(sim.round_balance_model),emergency,int(sim.decider_team)):
				sim.rng.state=int(candidate["state"])
				return gpu_trace
			Cuda.reject(Cuda.FACEIT)
	var started: int=Time.get_ticks_usec() if observe_cuda else 0
	var trace: Variant
	# Only the new verified CPU capability may return an already terminal-
	# checked result. Mismatching callers, old payloads and all GPU traces
	# still use the original script verifier and exact RNG rollback.
	var terminal_checked: bool=use_live_native_terminal and _terminal_combat and sim.owned_live_context and data.size()==INPUT_WORDS and data[0]==float(sim.round_balance_model) and data[1]==float(ct) and data[4]==float(int(emergency)) and data[5]==float(sim.decider_team)
	if terminal_checked:
		trace=ClassDB.class_call_static(&"NRNativeRoundV1",&"combat_terminal_v1",data,sim.rng)
	elif _checked_combat:
		trace=ClassDB.class_call_static(&"NRNativeRoundV1",&"combat_checked",data,sim.rng)
	else:
		trace=ClassDB.class_call_static(&"NRNativeRoundV1",&"combat",data,sim.rng)
	if not trace is PackedFloat64Array or trace.is_empty() or (not terminal_checked and not _current_round_valid(trace,ct,int(sim.round_balance_model),emergency,int(sim.decider_team))):
		sim.rng.state=saved_rng
		return PackedFloat64Array()
	if observe_cuda: Cuda.observe(Cuda.FACEIT,data,saved_rng,trace,sim.rng.state,Time.get_ticks_usec()-started)
	return trace
