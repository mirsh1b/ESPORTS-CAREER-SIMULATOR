extends "res://scripts/cybershoke/common.gd"

const HabitsModule = preload("res://scripts/cybershoke/habits.gd")
const Records = preload("res://scripts/cybershoke/records.gd")
const Rhythm = preload("res://scripts/cybershoke/rhythm.gd")

# An actual join or interruption, never a camera or UI switch. Settle the
# old NPC roster up to this instant before anyone enters or leaves. This
# includes a zero-gap hand-off after another live session. Drop eligibility
# never leaks across the 2<->3 participant boundary; the original credit
# routine clips paid time, applies the caps and rejects repeated minutes.
static func _seal_background(c: Dictionary,s: Dictionary,index: int,at: int) -> void:
	var server: Dictionary = s["servers"][index]
	var last := int(server.get("last",-1))
	if at<last: return # never rewind a server beyond its committed ledger
	if last>=0 and last<at:
		_simulate(c,index,mini(at-last,WINDOW),at,s)
	server["last"] = at
	var pending := BackgroundCadence.take_window(server,at,WINDOW)
	if pending.is_empty(): return
	var contacts: Dictionary = pending["contacts"]
	var start := int(pending["start"])
	for row in server["rows"]:
		if contacts.get(str(row["id"]),false)!=true: continue
		var profile := HabitsModule._row_profile(c,row)
		if not profile.is_empty() and row["id"]!="you":
			Drops.credit_npc(c,profile,maxi(start,int(row.get("joined_at",start))),at)

static func _simulate(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary = {}) -> void:
	# Joining halfway into a roster window can leave different sample offsets.
	# Split at the next completed 15-minute sample rather than dropping it.
	# No await or external roster replacement occurs inside this window.
	if minutes<=0: return
	if s.is_empty(): s=Records.state(c)
	# A foreground visit has a single writer even if the calendar is forced
	# to a later boundary. Never feed this server to the aggregate sampler.
	if _live and _live.index==index and _live.matches(s.session): return
	# Split NPC windows have the same single writer as a detached packet.
	# Every participant can finish at most one sample before this call returns.
	var frontier: Records.ScopePruneFrontier
	var seats: int=s["servers"][index]["rows"].size()
	if minutes<=WINDOW and seats>=6 and seats<=CAPACITY and s["session"].is_empty() and s["record_scopes"].size()+seats>RECORD_SCOPE_CAP:
		frontier=Records.ScopePruneFrontier.new()
	var cursor := end-minutes
	while cursor<end:
		var step := end-cursor
		var rows: Array = s["servers"][index]["rows"]
		var active: Dictionary = s["session"]
		if not active.is_empty() and int(active.get("server",-1))==index:
			step = mini(step,STEP)
			step = mini(step,RHYTHM_WINDOW-posmod(int(active.get("timeline_minutes",0)),RHYTHM_WINDOW))
		if rows.size()>=6:
			for participant in rows:
				step = mini(step,WINDOW-clampi(int(participant.get("sample_minutes",0)),0,WINDOW-1))
		_simulate_slice(c,index,step,cursor+step,s,frontier)
		cursor += step

static func set_dm_route_measurement(enabled: bool) -> void:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id(): return
	_measure_dm_route=enabled
	_dm_route_totals={}

static func dm_route_metrics() -> Dictionary:
	return _dm_route_totals.duplicate() if OS.get_thread_caller_id()==OS.get_main_thread_id() else {}

static func _count_dm_route(context: Dictionary,events: int,pooled: bool) -> void:
	var backend := str(context.get("backend",""))
	if backend.is_empty() or events<=0: return
	var label := backend+("_pool" if pooled else "_serial")
	_dm_route_totals[label+"_jobs"]=int(_dm_route_totals.get(label+"_jobs",0))+1
	_dm_route_totals[label+"_events"]=int(_dm_route_totals.get(label+"_events",0))+events
	if bool(context.get("worker",false)):
		_dm_route_totals[label+"_worker_jobs"]=int(_dm_route_totals.get(label+"_worker_jobs",0))+1
	_dm_route_totals["max_events_per_job"]=maxi(int(_dm_route_totals.get("max_events_per_job",0)),events)
	for flag: String in ["native_rejected","cuda_rejected"]:
		if bool(context.get(flag,false)): _dm_route_totals[flag]=int(_dm_route_totals.get(flag,0))+1

static func _simulate_slice(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary = {},frontier: Records.ScopePruneFrontier=null) -> void:
	if minutes<=0:
		return
	if s.is_empty(): s=Records.state(c)
	var rows: Array = s["servers"][index]["rows"]
	var n := rows.size()
	if n<2:
		for p in rows:
			_reset_sample(p)
			var profile := HabitsModule._row_profile(c,p)
			if not profile.is_empty():
				var snapshot := Rhythm._rhythm_step(profile,minutes,end,false)
				p["rhythm"] = snapshot
				if p["id"]!="you": Form.record_dm_warmup_at(profile,end,minutes,0)
				if p["id"]=="you" and not s["session"].is_empty():
					var prior: Array = [0,0,0]
					if _live and _live.index==index and _live.matches(s.session):
						# The last opponent may have left after an earlier receipt.
						prior = _live.totals.get("you",prior)
					Rhythm._track_rhythm(s["session"],snapshot,prior,minutes,0)
		return
	var prepared := _prepare_slice_combat(c,index,minutes,end,s)
	var packet: Dictionary=prepared["packet"]
	if _dm_measure_on_coordinator():
		var context := {"measure_route":true}
		_roll_slice_packet(packet,context)
		_commit_slice_combat(c,index,minutes,end,s,prepared,false,frontier)
		_count_dm_route(context,int(packet["events"]),false)
	else:
		_roll_slice_packet(packet)
		_commit_slice_combat(c,index,minutes,end,s,prepared,false,frontier)

# Coordinator owns all normalization and personal rhythm updates. Workers
# receive only the independent contact calculation, never a career/profile.
static func _prepare_slice_combat(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary,detached: bool=false,live_ticks: int=0,samples: Variant=null) -> Dictionary:
	var rows: Array=s["servers"][index]["rows"]
	var n := rows.size()
	var rng: RandomNumberGenerator
	var counts := {}
	var active: Dictionary = s["session"]
	var connected := not active.is_empty() and int(active.get("server",-1))==index
	var encounters := {}
	if live_ticks<=0:
		rng = RandomNumberGenerator.new()
		rng.seed = ("dm-score/%d/%d/%d"%[index,end,minutes]).hash()
		if connected: encounters = active.get("encounters",{})
	var slice_pairs := {}
	var profiles := {}
	# Live score updates are not new ELITE qualification windows. Keep
	# the old end-of-roster and partial record-sample boundaries.
	var defer_contacts := not connected and n>=3 and active.has("live_ticks") and end%WINDOW!=0
	for p in rows:
		if defer_contacts and n>=6 and int(p.get("sample_minutes",0))+minutes==WINDOW:
			defer_contacts = false
		if live_ticks<=0: counts[p["id"]] = [0,0,0]
		var profile := HabitsModule._row_profile(c,p)
		if not profile.is_empty():
			profiles[p["id"]] = profile
			# The detached packet can reuse the consistency just normalized here.
			var fatigue:=HabitsModule._refresh_power(profile,p)
			p["rhythm"] = Rhythm._rhythm_step(profile,minutes,end,n>=2,live_ticks==0,fatigue,float(p["consistency"]) if detached else -1.0)
	var total_base_power := 0.0
	var fluctuating := {}
	var prefix: Array[float] = []
	var weights: Array[float] = []
	var total_weight := 0.0
	var form_samples: Variant = samples
	if not detached and _live and _live.matches(active):
		form_samples = _live.window_samples(floori(float(maxi(0,end-1))/WINDOW))
	var packed:=PackedFloat64Array()
	if SimBatch.world and not connected and live_ticks==0 and n>=2 and n<=CAPACITY:
		var shocks:=PackedFloat64Array()
		for p in rows:
			shocks.append(HabitsModule._window_variation(str(p["id"]),float(p.get("consistency",60.0)),end,form_samples))
		packed=SimBatch.run(rows,[SimBatch.PREPARE,shocks,"AWP"])
	if packed.size()==3*n+2:
		total_base_power=packed[-2]
		total_weight=packed[-1]
		for i in n:
			fluctuating[rows[i].id]=packed[3*i]
			weights.append(packed[3*i+1])
			prefix.append(packed[3*i+2])
	else:
		for member in rows: total_base_power+=float(member["power"])
		for p in rows:
			var shock := HabitsModule._window_variation(str(p["id"]),float(p.get("consistency",60.0)),end,form_samples)
			var rhythm: Dictionary = p.get("rhythm",{})
			var modifier := float(rhythm.get("modifier",0.0))
			fluctuating[p["id"]] = float(p["power"])+shock+modifier
			var focus_factor := lerpf(0.88,1.04,clampf(float(rhythm.get("focus",80.0))/100.0,0.0,1.0))
			var sniper := str(p["weapon"])=="AWP"
			var minimum := 0.35 if sniper else 0.50
			var weight := clampf(float(p.get("tempo",1.0))*clampf(1.0+shock*0.012,0.78,1.22)*focus_factor,minimum,1.75)
			weights.append(weight)
			total_weight += weight
			prefix.append(total_weight)
	if live_ticks>0:
		# Inputs only. LiveMinute opens the route with its packet RNG before
		# sampling the first tick. Neither preparation nor the view rolls it.
		if not connected or detached: return {}
		var live := {"fluctuating":fluctuating,"prefix":prefix,"weights":weights,"total_weight":total_weight}
		return {"packet":live,"profiles":profiles,"base_power":total_base_power}
	# The planner and NPC-only servers settle whole minutes with the
	# same original budget, weights and combat seed as before.
	var budget := BackgroundCadence.budget(s["servers"][index],n,total_weight,minutes)
	var ranking := {}
	var packet := {"rows":CombatKernel.detached_wave_rows(rows) if detached else rows,"fluctuating":fluctuating,"prefix":prefix,"weights":weights,"total_weight":total_weight,"events":budget.x,"rng":rng,"counts":counts,"connected":connected,"encounters":encounters,"slice_pairs":slice_pairs,"ranking":ranking}
	packet[BackgroundCadence.FRACTION] = budget.y
	if defer_contacts: packet["defer_contacts"] = true
	return {"packet":packet,"profiles":profiles,"base_power":total_base_power}

static func _roll_slice_packet(packet: Dictionary,wave_context: Dictionary={}) -> void:
	if int(packet["events"])<=0: return
	if bool(wave_context.get("measure_route",false)):
		wave_context["worker"]=OS.get_thread_caller_id()!=OS.get_main_thread_id()
	var prefix: Array[float]=packet["prefix"]
	var weights: Array[float]=packet["weights"]
	# Reuse the validated CPU kernel on isolated NPC packets. Keep the
	# existing scheduler, GPU policy and explicit opt-outs intact.
	if SimBatch.world and not CombatKernel.native_dm_enabled and not packet.connected and OS.get_environment("NR_ENABLE_NATIVE_DM")!="0" and CombatKernel.native_available():
		if CombatKernel._try_native(packet.rows,packet.fluctuating,prefix,weights,packet.total_weight,packet.events,packet.rng,packet.counts,packet.ranking,WEAPON_POWER,wave_context): return
	CombatKernel.roll(packet["rows"],packet["fluctuating"],prefix,weights,float(packet["total_weight"]),int(packet["events"]),packet.get("rng"),packet["counts"],bool(packet["connected"]),packet["encounters"],packet["slice_pairs"],packet["ranking"],WEAPON_POWER,wave_context,packet.get("journey"))

# One fixed roster per settled slice. ELITE counts time in paid training,
# not personal kills: a participant can move for a whole slice without
# meeting anyone. Clip to the arrival of the host, third distinct player
# and each member. Never count empty seats, aliases or queue entries.
static func _arena_credit_starts(rows: Array,profiles: Dictionary,start: int,until: int) -> Dictionary:
	if until<=start or rows.size()<3 or not profiles.has("you"): return {}
	var starts := {}
	var arrivals: Array[int] = []
	for row in rows:
		var id := str(row.get("id",""))
		if id.is_empty() or starts.has(id) or not profiles.has(id): continue
		var person: Dictionary = profiles[id]
		if id!="you":
			if str(person.get("id",""))!=id or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): continue
			if bool(person.get("retired",false)) or person.has("retired_day"): continue
		var joined := maxi(start,int(row.get("joined_at",start)))
		if joined>=until: continue
		starts[id] = joined
		arrivals.append(joined)
	if arrivals.size()<3 or not starts.has("you"): return {}
	arrivals.sort()
	var ready := maxi(arrivals[2],int(starts["you"]))
	for id in starts:
		starts[id] = maxi(ready,int(starts[id]))
	return starts

# Publication retains server and participant order, including all ranking,
# equipment, practice, condition, market drops and historical records.
static func _commit_slice_combat(c: Dictionary,index: int,minutes: int,end: int,s: Dictionary,prepared: Dictionary,detached: bool=false,frontier: Records.ScopePruneFrontier=null) -> void:
	var rows: Array=s["servers"][index]["rows"]
	var n := rows.size()
	var packet: Dictionary=prepared["packet"]
	if packet.has(BackgroundCadence.FRACTION):
		s["servers"][index][BackgroundCadence.FRACTION] = packet[BackgroundCadence.FRACTION]
	if detached:
		var rolled: Array=packet["rows"]
		for i in range(n):
			for key in ["death_streak","worst_streak"]:
				if rolled[i].has(key): rows[i][key]=rolled[i][key]
	var counts: Dictionary=packet["counts"]
	var ranking: Dictionary=packet["ranking"]
	var profiles: Dictionary=prepared["profiles"]
	var total_base_power:=float(prepared["base_power"])
	var connected:=bool(packet["connected"])
	var active: Dictionary=s["session"]
	var encounters: Dictionary=packet["encounters"]
	var slice_pairs: Dictionary=packet["slice_pairs"]
	var combat_day := floori(float(maxi(0,end-1))/1440.0)+1
	var arena := connected and not detached
	var posted := bool(packet.get("posted",false))
	var credit_starts := {}
	var credit_until := end
	var npc_start := end-minutes
	var npc_contacts := {}
	var defer_contacts := bool(packet.get("defer_contacts",false))
	if not connected and n>=3:
		var server: Dictionary = s["servers"][index]
		var pending := BackgroundCadence.take_window(server,npc_start,WINDOW)
		if not pending.is_empty():
			npc_start = int(pending["start"])
			npc_contacts = pending["contacts"]
		if defer_contacts:
			server[BackgroundCadence.WINDOW_KEY] = {"start":npc_start,"end":end,"contacts":npc_contacts}
	if connected and not posted:
		DuelStats.observe_slice(active,rows,slice_pairs,combat_day)
	if arena:
		# Snapshot before _track_rhythm advances the human's timeline. All
		# members see the same interval regardless of their row order.
		var charged := clampi(int(active.get("minutes",0))-int(active.get("timeline_minutes",0)),0,minutes)
		credit_until = end-minutes+charged
		if not posted or _live.occupancy>=3:
			credit_starts = _arena_credit_starts(rows,profiles,end-minutes,credit_until)
	if detached and not connected and n>=6 and n<=CAPACITY and s["record_scopes"].size()+n>RECORD_SCOPE_CAP:
		frontier = Records.ScopePruneFrontier.new()
	var ledger:=PackedFloat64Array()
	if SimBatch.world and not connected and not posted and n<=CAPACITY:
		var args: Array=[SimBatch.SETTLE,counts,minutes,WINDOW,total_base_power]
		if SimBatch.updates and detached:
			args.append(s["npc_totals"])
			if SimBatch.clock_batches and s.get("profile_days") is Dictionary:
				args.append(s.profile_days)
				args.append(str(combat_day))
		ledger=SimBatch.run(rows,args)
	var stride:=22 if ledger.size()==22*n else (18 if ledger.size()==18*n else 10)
	var compiled:=ledger.size()==stride*n
	var offset:=-stride
	var loads:=PackedFloat64Array()
	if compiled and detached and SimBatch.clock_batches and n>=3 and minutes==15 and STEP==3 and Form.STRAIN_MAX==60.0:
		loads=SimBatch.run(rows,[SimBatch.DM_LOAD,profiles,combat_day,minutes,NPC_DM_LIMIT])
	var load_offset:=-14
	var publication:=CareerDM.Publication.new() if detached and not connected else null
	if publication!=null and compiled and SimBatch.clock_batches and not posted:
		publication.bind(s,str(MAPS[index]))
	for p in rows:
		load_offset+=14
		offset+=stride
		if posted and not _live.full(p.id):
			_reset_sample(p)
			continue
		var count: Array = counts[p["id"]]
		var opposing := ledger[offset] if compiled else (total_base_power-float(p["power"]))/float(n-1)
		var fresh: Array = [0,0,0] if posted else count
		var record: Dictionary = p
		if posted and p.id=="you" and _live.practiced.size()>1:
			record = p.duplicate(false)
			record.weapon = _live.setup().weapon
		_record_npc_combat(s,record,fresh,minutes,combat_day,ledger,offset+10 if stride>=18 else -1)
		var entry:=DailyProfile.bucket(s,str(p["id"]),combat_day)
		if stride==22 and ledger[offset+18]>=0:
			var values: Array=entry.weapons[record.weapon]
			for k in 4: values[k]=int(ledger[offset+18+k])
		else:
			DailyProfile.add_dm(entry,str(record["weapon"]),fresh,minutes)
		var write_day: Variant=entry if shared_dm_inputs and detached and not connected else null
		if p["id"]!="you" or connected:
			var rank_sample: Array=ranking.get(p["id"],_RANK_NO_CONTACTS if int(count[0])+int(count[1])==0 else _EMPTY_ROWS)
			var eligible: bool = (not posted or _live.occupancy>=6) and not Moderation.banned(c,str(p["id"]),combat_day)
			CareerDM.record(s,record,str(MAPS[index]),combat_day,minutes,count,n,opposing,rank_sample,eligible,posted,publication)
		if compiled:
			p.k=int(ledger[offset+4])
			p.d=int(ledger[offset+6])
			p.hs=int(ledger[offset+8])
			if ledger[offset+1]>0:
				p.sample_minutes=int(ledger[offset+1])
				p.sample_density=int(ledger[offset+2])
				p.sample_opposition=ledger[offset+3]
				p.sample_k=int(ledger[offset+5])
				p.sample_d=int(ledger[offset+7])
				p.sample_hs=int(ledger[offset+9])
				if p.sample_minutes==WINDOW:
					Records._score(c,p,index,end,s,frontier,write_day)
					_reset_sample(p)
			else:
				_reset_sample(p)
		else:
			if not posted:
				for i in range(3):
					var key: String = _COMBAT_COUNTERS[i]
					p[key] = int(p[key])+int(count[i])
			if connected or bool(p.get("sample_arena",false)): Records._set_record_pace(p,arena) # Includes new arrivals after a roster change.
			var comparable: bool = not posted or (_live.occupancy>=6 and (p.id!="you" or _live.practiced.size()==1))
			if comparable and n>=6 and int(p["sample_minutes"])+minutes<=WINDOW:
				p["sample_minutes"] = int(p["sample_minutes"])+minutes
				p["sample_density"] = int(p.get("sample_density",0))+n*minutes
				# Comparable conditions include actual mean opponent power, not Elo.
				p["sample_opposition"] = float(p.get("sample_opposition",0.0))+opposing*minutes
				p["sample_k"] = int(p["sample_k"])+int(count[0])
				p["sample_d"] = int(p["sample_d"])+int(count[1])
				p["sample_hs"] = int(p["sample_hs"])+int(count[2])
				if int(p["sample_minutes"])==WINDOW:
					Records._score(c,p,index,end,s,frontier,write_day)
					_reset_sample(p)
			else:
				_reset_sample(p)
		if p["id"]=="you" and connected:
			var by_weapon: Dictionary = active.get("weapon_stats",{})
			var weapon := str(p["weapon"])
			var weapon_stat: Dictionary = by_weapon.get(weapon,{"k":0,"d":0,"hs":0,"minutes":0})
			for i in range(3):
				var key: String = _COMBAT_COUNTERS[i]
				weapon_stat[key] = int(weapon_stat[key])+int(fresh[i])
			by_weapon[weapon] = weapon_stat
			active["weapon_stats"] = by_weapon
			active["k"] = p["k"]
			active["d"] = p["d"]
			active["hs"] = p["hs"]
			if p.get("rhythm") is Dictionary:
				Rhythm._track_rhythm(active,p["rhythm"],count,minutes,n-1)
			if credit_starts.has("you"):
				Drops.credit(c,s,int(credit_starts["you"]),credit_until,str(MAPS[index]))
		elif profiles.has(p["id"]):
			var profile: Dictionary = profiles[p["id"]]
			# _npc_load normalizes development before training and records
			# the final skill/history. Reuse it only within this synchronous
			# NPC publication. Legacy/special profiles keep their migrations.
			var reuse: bool=(detached and n>=3 and HabitsModule.npc_minutes(profile,combat_day)<NPC_DM_LIMIT
				and not Special.is_identity(str(p["id"])) and not profile.has("day")
				and not profile.has("pro_career") and not Activity.Athlete.is_athlete(profile))
			var condition:=HabitsModule._npc_load(profile,str(p["weapon"]),str(p["style"]),combat_day,minutes,n-1,loads,load_offset if loads.size()==14*n else -1)
			var trained_data: Variant=profile.get("development") if reuse else null
			# Same requirement as train_step: two or more opponents for effective warm-up.
			Form.record_dm_warmup_at(profile,end,minutes,minutes if n>=3 else 0,condition)
			if not connected and n>=3:
				var touched := int(count[0])+int(count[1])>0
				var owner_id := str(p["id"])
				if defer_contacts:
					if touched: npc_contacts[owner_id] = true
				elif touched or npc_contacts.get(owner_id,false)==true:
					Drops.credit_npc(c,profile,maxi(npc_start,int(p.get("joined_at",npc_start))),end)
			elif arena and credit_starts.has(p["id"]):
				Drops.credit_npc(c,profile,int(credit_starts[p["id"]]),credit_until)
			HabitsModule._refresh_power(profile,p,condition,trained_data)
	if connected:
		active["encounters"] = encounters

# Exact cumulative combat totals, independent of the bounded comparison
# windows. Track each simulated slice exactly once, never on a UI refresh.
static func _record_npc_combat(s: Dictionary,p: Dictionary,count: Array,minutes: int,day: int,sums: PackedFloat64Array=PackedFloat64Array(),start: int=-1) -> void:
	var id := str(p["id"])
	if id=="you" or minutes<0 or (minutes==0 and int(count[0])+int(count[1])==0): return
	var totals: Dictionary = s["npc_totals"]
	if start>=0 and sums[start]>=0:
		var existing: Dictionary=totals[id]
		var gun: Dictionary=existing["weapons"][p["weapon"]]
		existing["k"]=int(sums[start+2])
		gun["k"]=int(sums[start+3])
		existing["d"]=int(sums[start+4])
		gun["d"]=int(sums[start+5])
		existing["hs"]=int(sums[start+6])
		gun["hs"]=int(sums[start+7])
		existing["minutes"]=int(sums[start])
		gun["minutes"]=int(sums[start+1])
		return
	var total: Dictionary = totals[id] if totals.has(id) else {"since":day,"minutes":0,"k":0,"d":0,"hs":0,"weapons":{}}
	var weapon := str(p["weapon"])
	var weapons: Dictionary = total["weapons"]
	var weapon_totals: Dictionary = weapons[weapon] if weapons.has(weapon) else {"minutes":0,"k":0,"d":0,"hs":0}
	for i in range(3):
		var key: String = _COMBAT_COUNTERS[i]
		total[key] = int(total[key])+int(count[i])
		weapon_totals[key] = int(weapon_totals[key])+int(count[i])
	total["minutes"] = int(total["minutes"])+minutes
	weapon_totals["minutes"] = int(weapon_totals["minutes"])+minutes
	total["weapons"][weapon] = weapon_totals
	totals[id] = total
