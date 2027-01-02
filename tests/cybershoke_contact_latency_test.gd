extends SceneTree

const DM = preload("res://scripts/cybershoke.gd")
const Kernel = preload("res://scripts/dm_combat_kernel.gd")
const Route = preload("res://scripts/dm_view/cadence.gd")
const Minute = preload("res://scripts/dm_view/minute.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")
const Flow = preload("res://scripts/dm_view/timeline.gd")
const Beat = preload("res://scripts/dm_view/beat.gd")
const MapNames = preload("res://scripts/dm_view/maps/catalog.gd")
const STAMP := 981
const PACKETS := 24


func _rows(n: int) -> Array:
	var rows := []
	for i in range(n):
		var id := "you" if i==0 else "test_%02d"%i
		var weapons := ["AK-47","M4A1-S","AWP","Desert Eagle"]
		rows.append({"id":id,"name":id,"joined_at":STAMP,"weapon":weapons[i%4],
			"style":"BALANCED","k":0,"d":0,"hs":0,"hs_rate":0.12+0.07*(i%7),
			"rhythm":{"modifier":float(i%5)-2.0},"habit":"TILT" if i%2==0 else "",
			"death_streak":1,"worst_streak":3})
	return rows


func _inputs(rows: Array) -> Dictionary:
	var powers := {}
	var prefix: Array[float] = []
	var weights: Array[float] = []
	for row in rows:
		var i := prefix.size()
		powers[row.id] = 27.0+float(i%12)*6.0
		weights.append(1.0)
		prefix.append(float(i+1))
	return {"fluctuating":powers,"prefix":prefix,"weights":weights,"total_weight":float(rows.size())}


func _counts(rows: Array) -> Dictionary:
	var counts := {}
	for row in rows: counts[row.id] = [0,0,0]
	return counts


func _roll(payload: Dictionary, rows: Array, path: Trail, rng: RandomNumberGenerator) -> Array:
	var counts := _counts(rows)
	var encounters := {}
	var pairs := {}
	var rating := {}
	Kernel.roll(rows,payload.fluctuating,payload.prefix,payload.weights,payload.total_weight,path.pairs.size(),rng,
		counts,true,encounters,pairs,rating,DM.WEAPON_POWER,{},path)
	return [counts,encounters,pairs,rating,rows]


func _kernel_equivalence() -> void:
	var rows := _rows(8)
	var input := _inputs(rows)
	var original := Trail.new()
	var resolved := Trail.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 53117
	var roller := Kernel.paced_roll(rows,input.fluctuating,rng.seed)
	for j in range(Trail.WINDOW+1): resolved.frames.append(Trail.Frame.new())
	for i in range(4):
		var a := i
		var b := 7-i
		var tick := 2+2*i
		original.pairs.append((a<<5)|b)
		original.codes.append(-1)
		resolved.append_pair(a,b,tick,2,Kernel.paced_contact(a,b,roller))
		var fire := resolved.due_at[i]
		resolved.fired_at.append(fire)
		resolved.return_at.append(fire+9)
	resolved.closed = true
	resolved.pre_scored = true
	assert(resolved.valid_results(rows.size()))
	var cold := _roll(input,rows.duplicate(true),original,rng)
	var confirmed := _roll(input,rows.duplicate(true),resolved,null)
	assert(original.codes==resolved.codes and rng.state==roller.rng.state)
	assert(cold==confirmed, "A fixed set of contacts changed K/D, HS, encounters, rank or tilt")
	resolved.fired_at[0] += 1
	assert(not resolved.valid_results(rows.size()))
	var empty := _roll(input,rows.duplicate(true),resolved,null)
	assert(empty[0]==_counts(rows) and empty[4]==rows, "Invalid receipt wrote to a row")


func _validate_trajectory(path: Trail) -> Array:
	assert(path.valid_results(path.profiles.size()))
	var contacts := []
	var previous := 0
	var max_wait := 0
	var tail_still := 0
	for i in range(path.codes.size()):
		var code := path.codes[i]
		var winner := code>>6
		var loser := (code>>1)&31
		var fire := path.fired_at[i]
		var wait := fire-path.at[i]
		max_wait = maxi(max_wait,wait)
		assert(fire>=previous and wait<=Trail.reply_ticks(PI))
		previous = fire
		var frame: Trail.Frame = path.frames[fire]
		assert((frame.states[winner]&Trail.DOWN)==0)
		assert((frame.states[loser]&Trail.DOWN)!=0)
		var generation := frame.states[loser]>>Trail.GENERATION
		for j in range(fire,min(path.return_at[i],path.frames.size())):
			var pose: Trail.Frame = path.frames[j]
			assert((pose.states[loser]&Trail.DOWN)!=0 and pose.states[loser]>>Trail.GENERATION==generation)
		if path.return_at[i]<path.frames.size():
			var returned: Trail.Frame = path.frames[path.return_at[i]]
			assert((returned.states[loser]&Trail.DOWN)==0 and (returned.states[loser]>>Trail.GENERATION)>generation)
		for j in range(fire+1,path.frames.size()):
			var pose: Trail.Frame = path.frames[j]
			var just_before: Trail.Frame = path.frames[j-1]
			if Vector2(pose.pose[winner].x,pose.pose[winner].z)==Vector2(just_before.pose[winner].x,just_before.pose[winner].z):
				tail_still += 1
		contacts.append([code,path.sequence-(path.frames.size()-1)+fire,path.at[i],path.due_at[i]])
	return [contacts,max_wait,tail_still]


func _run_route(server: int, n: int, widened: bool) -> Array:
	var rows := _rows(n)
	var active := {"server":server,"minutes":0,"start":STAMP,"live_visit":1,"live_ticks":0,
		"elapsed_ticks":0,"k":0,"d":0,"hs":0,"encounters":{}}
	var host := Minute.new(active,server,STAMP,1)
	var trace := Ledger.new()
	var flow := Flow.new()
	var started_tick := Time.get_ticks_usec()
	var packet_input := {"packet":_inputs(rows),"profiles":{},"base_power":0.0}
	var contacts := []
	var max_wait := 0
	var tail_still := 0
	Route.start(active,rows,STAMP)
	for packet_i in range(PACKETS):
		var observing := not widened or packet_i%4<2
		if observing and (packet_i==0 or (widened and packet_i%4==0)):
			trace = Ledger.new()
			trace.open(active)
			flow = Flow.new()
			var snapshot := Route.display(active)
			flow.open(Ledger.snapshot(rows),snapshot.pose,snapshot.sight,snapshot.levels)
		elif not observing:
			trace.close()
		var i := 0
		while i<Trail.WINDOW:
			var pulse := mini(2,Trail.WINDOW-i) if widened else 1
			if host.inputs.is_empty():
				assert(host.begin(packet_input,rows,pulse))
			else:
				assert(host.resume(rows,pulse))
			i += pulse
			active.live_ticks += pulse
			active.elapsed_ticks += pulse
		assert(host.seal())
		var packet := host.packet
		var path: Trail = packet.journey
		var report := _validate_trajectory(path)
		contacts.append_array(report[0])
		max_wait = maxi(max_wait,int(report[1]))
		tail_still += int(report[2])
		DM._roll_slice_packet(packet)
		host.account()
		for row in rows:
			var count: Array = packet.counts[row.id]
			row.k += count[0]
			row.d += count[1]
			row.hs += count[2]
		active.k = rows[0].k
		active.d = rows[0].d
		active.hs = rows[0].hs
		Route.settle(active,path)
		if observing:
			assert(packet.has("receipt"))
			Ledger.publish(active,packet.receipt,rows)
			var delivery := trace.read()
			assert(delivery.slices.size()==1)
			# Duplicate publication must never create a second result or old sound.
			Ledger.publish(active,packet.receipt,rows)
			assert(trace.read().slices.is_empty())
			var snapshot := Route.display(active)
			flow.receive(delivery,Ledger.snapshot(rows),snapshot.pose,snapshot.sight,snapshot.levels)
			var old_phase := flow.phase
			assert(flow.advance(0.0,true).is_empty() and flow.phase==old_phase)
			if widened:
				assert(flow.advance(1.0,false).is_empty())
				assert(flow.footsteps.is_empty())
			else:
				for paint in range(32):
					flow.advance(0.05,true)
			assert(flow.phase>=1.0)
			assert(flow.levels==snapshot.levels)
			for row in rows:
				var viewed: Dictionary = flow.people[row.id]
				assert(viewed.k==row.k and viewed.d==row.d and viewed.hs==row.hs)
		else:
			assert(not packet.has("receipt"))
		host.packet = {}
	assert(not contacts.is_empty(), "Invalid test seed: no DM contacts")
	var earned := [0,0,0]
	var per_person := []
	for row in rows:
		assert(row.hs<=row.k)
		earned[0] += row.k
		earned[1] += row.d
		earned[2] += row.hs
		per_person.append([row.k,row.d,row.hs])
	assert(earned[0]==contacts.size() and earned[1]==contacts.size())
	trace.close()
	Route.stop(active)
	print("DM_CONTACT ",JSON.stringify({"map":MapNames.IDS[server],"n":n,"pulse":2 if widened else 1,
		"ticks":active.elapsed_ticks,"events":contacts.size(),"max_reserved_ticks":max_wait,
		"stationary_winner_tail_ticks":tail_still,"counts":earned,"host_cpu_us":Time.get_ticks_usec()-started_tick}))
	return [contacts,per_person,active.encounters,host.ranking,host.ticks,max_wait,tail_still]


func _partial_reply() -> void:
	var rows := _rows(2)
	var active := {"server":0}
	Route.start(active,rows,STAMP)
	var street = Route._street
	var path := Trail.new()
	path.pre_scored = true
	path.profiles.append(0)
	path.profiles.append(0)
	path.frames.append(street._frame([]))
	path.frames.append(street._frame([]))
	# Accepted seat 0 faces seat 1, but 1 wins and needs three ticks to turn.
	# Closing after one tick settles the paid result, never the missing shot.
	path.append_pair(0,1,1,3,1<<6)
	street._pending = path
	assert(Route.close_packet(active,path))
	assert(not Route.close_packet(active,path) and path.fired_at.size()==1)
	assert(path.due_at[0]==4 and path.fired_at[0]==1 and path.return_at[0]==10)
	var receipt := Ledger.Receipt.new()
	receipt.path = path
	receipt.roster = Ledger.snapshot(rows)
	receipt.codes = path.codes
	var beat := Beat.new(receipt)
	assert(beat.marks[0].response and beat.marks[0].cut)
	Route.settle(active,path)
	Route.stop(active)


func _ready_at_visible_target() -> void:
	var street := Route.new()
	var a := Route.Member.new()
	var q := Route.Member.new()
	a.sight_ticks = 5
	q.sight_ticks = 5
	a.aim_ticks = 3
	q.aim_ticks = 3
	a.delay = 3.5
	q.delay = 3.5
	assert(street._mutual_ready(a,q), "A mutual hold must not wait out search cooldown")
	q.aim_ticks = 1
	assert(not street._mutual_ready(a,q), "A glance is not a mutual contact")
	a.ready_turn = 2
	assert(not street._available(a), "Minimum post-contact recovery remains")


func _initialize() -> void:
	_kernel_equivalence()
	_ready_at_visible_target()
	_partial_reply()
	for map in range(3):
		for n in [18,20]:
			assert(_run_route(map,n,false)==_run_route(map,n,true),
				"Frame batching, pause, or switching views changed authoritative outcomes")
	print("PASS: CYBERSHOKE contact clock and ledger")
	quit()
