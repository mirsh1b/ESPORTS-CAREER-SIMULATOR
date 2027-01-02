extends "res://scripts/cybershoke/common.gd"

const Slots = preload("res://scripts/scrim_slots.gd")
const Arrivals = preload("res://scripts/cybershoke/arrivals.gd")
const Combat = preload("res://scripts/cybershoke/combat.gd")
const HabitsModule = preload("res://scripts/cybershoke/habits.gd")
const Records = preload("res://scripts/cybershoke/records.gd")

static func sync(c: Dictionary, at: int, excluded: Array = [],use_busy_index: bool = true,dispatch: Variant = null) -> void:
	_sync_roster(c,at,excluded,use_busy_index,dispatch,null)

static func _roster_checkpoint(tree: SceneTree,started: int) -> int:
	var elapsed:=Time.get_ticks_usec()-started
	if _dm_measure_on_coordinator():
		_dm_route_totals["roster_slice_peak_us"]=maxi(elapsed,int(_dm_route_totals.get("roster_slice_peak_us",0)))
		_dm_route_totals["roster_yields"]=int(_dm_route_totals.get("roster_yields",0))+1
	await tree.process_frame
	return Time.get_ticks_usec()

static func _admit_row(c: Dictionary,p: Dictionary,at: int,day: int,minute: int,busy_index: Variant,fixtures: Activity.FixtureView,indexed_busy: bool,rows: Array,used: Dictionary,camp: bool,presence: Variant=null) -> void:
	var departure := Arrivals._departure_bucket(c,p,at,busy_index,fixtures,indexed_busy,presence)
	if departure<0: return
	var drill := CareerDM.npc_drill(c,p,at)
	var w := Arrivals._admission_weapon(p,day,at,drill)
	var selected_style := Arrivals._admission_style(p,w,day,drill)
	if not selected_style in _styles_read(w): selected_style="BALANCED"
	Activity.recover_break(p,day,minute)
	# Only reuse a completed normalization in this synchronous admission.
	# OPENING/TAP can bypass it. Recovery changes form, which row still reads.
	var data: Variant=Arrivals._admission_data(p,w,day)
	var entry := HabitsModule.row(p,w,selected_style,data)
	entry["joined_at"] = at
	entry["departure_bucket"] = departure
	entry["training_focus"] = str(TrainingPlan.current(p,day).get("focus",""))
	entry["habit"] = HabitsModule.npc_habit(p,day)
	if camp: entry["camp"]=TrainingPlan.club(p)
	rows.append(entry)
	used[str(p["id"])] = true

# All pending profiles have passed availability. Never look beyond the
# remaining seats or across a reserve threshold, yield, camp or duplicate
# owner. Commit in route order, with the original per-person fallback.
static func _flush_interest(c: Dictionary,pending: Array,packet: PackedFloat64Array,at: int,day: int,minute: int,bucket: int,factor: float,busy: Dictionary,fixtures: Activity.FixtureView,rows: Array,used: Dictionary,presence: Variant=null) -> void:
	var result:=SimBatch.run([packet,_preferred_distance],[SimBatch.DM_INTEREST])
	var valid:=result.size()==pending.size()
	if valid and _dm_measure_on_coordinator():
		_dm_route_totals["interest_batches"]=int(_dm_route_totals.get("interest_batches",0))+1
		_dm_route_totals["interest_rows"]=int(_dm_route_totals.get("interest_rows",0))+pending.size()
	for i in pending.size():
		var person: Dictionary=pending[i]
		if valid and result[i] in [0.0,1.0]:
			if result[i]==0.0: continue
		elif not Arrivals._arrival_wins(person,day,minute,bucket,Activity.category(person),factor,int(packet[i*15])):
			continue
		if not Moderation.banned(c,str(person["id"]),day):
			_admit_row(c,person,at,day,minute,busy,fixtures,true,rows,used,false,presence)
	packet.clear()
	pending.clear()

# camp_for requires a roster deal with the same ID. Inspect only clubs
# scheduled today, then reconstruct exact physical slot order.
static func _camp_slots(c: Dictionary,day: int,dispatch: Variant) -> Array:
	var slots: Dictionary={}
	for tag in c.get("club_market",{}).get("clubs",{}):
		if not TrainingPlan.camp_day(str(tag),day): continue
		var club: Dictionary=c["club_market"]["clubs"][tag]
		for deal in club.get("roster",[]):
			var slot:=int(dispatch.slot_of.get(str(deal.get("id","")),-1))
			if slot>=0: slots[slot]=true
	var ordered:=slots.keys()
	ordered.sort()
	return ordered

static func _camp_routes(base: Array,camps: Dictionary,slots: Dictionary) -> Array:
	if camps.is_empty(): return base
	var routes:=base.duplicate(true)
	for id in camps:
		var old:=posmod((str(id)+"/dm-server").hash(),3)
		var dest:=int(camps[id])
		if dest==old: continue
		var slot: int=slots[id]
		routes[old].erase(slot)
		routes[dest].insert(routes[dest].bsearch(slot),slot)
	return routes

static func _sync_roster(c: Dictionary,at: int,excluded: Array,use_busy_index: bool,dispatch: Variant,tree: SceneTree,settled: Dictionary=EMPTY_RECORD,normalized: Variant=null) -> void:
	var slice_start:=Time.get_ticks_usec() if tree!=null else 0
	var s: Dictionary=normalized if normalized is Dictionary and is_same(normalized,c.get("cybershoke")) else Records.state(c)
	var bucket := floori(float(at)/WINDOW)
	# A cooperative calendar step can publish the next roster before it
	# publishes the public clock. Never let an old view rewind that roster
	# or its last settled score. Restored careers reset their own bucket.
	if bucket<int(s["bucket"]): return
	var day := floori(float(at)/1440.0)+1
	CareerDM.sync_awards(c,s,day)
	var minute := posmod(at,1440)
	# Borrow the clock's verified owner set. It may have hundreds of LIVE
	# players. Never add DM-only exclusions to that sealed dictionary.
	var shared: Variant=null
	if dispatch is Object:
		if shared_dm_inputs and dispatch.has_method("room_snapshot"):
			var snapshot: Dictionary=dispatch.room_snapshot(c)
			shared=snapshot.get("owners")
		elif dispatch.has_method("room_members"):
			shared=dispatch.room_members(c)
	var live_owners: Dictionary=shared if shared!=null else Rules.live_owners(c)
	# No aliasing write on the common empty-exclusions path. Every boundary
	# still re-reads current owners before touching or publishing a roster.
	# Build the busy index before extending this fresh local owner set. An
	# exclusion is not necessarily a FACEIT reservation.
	var same_bucket := int(s["bucket"]) == bucket
	var busy_index: Variant = Activity.faceit_busy_index(c,live_owners) if use_busy_index and not same_bucket else null
	var forbidden := live_owners
	if not excluded.is_empty() and shared!=null and shared_dm_inputs: forbidden=live_owners.duplicate()
	for id in excluded:
		forbidden[str(id)] = true
	# Apply the reservation before retention, native batches and same-bucket
	# refreshes. The daily NPC plan does not include player-booked scrims.
	for slot in Slots.on_day(c,day):
		var span:=Slots.span(slot)
		if minute<span.x or minute>=span.y: continue
		if shared!=null and shared_dm_inputs and is_same(forbidden,live_owners): forbidden=live_owners.duplicate()
		for team in slot.teams:
			if team.has("backup_id"): forbidden[team.backup_id]=true
			for id in team.roles:
				if id!="you" and (not same_bucket or s.ids.has(id)): forbidden[id]=true
	var active: Dictionary = s["session"]
	if same_bucket:
		if forbidden.is_empty():
			_reindex(s)
			_notify_pro(c,s,at)
			return
		# Party membership or another activity may change without advancing time.
		var server_id := int(active.get("server",-1))
		var changed := false
		for index in range(MAPS.size()):
			var server: Dictionary = s["servers"][index]
			var rows: Array = server["rows"]
			var sealed := false
			for i in range(rows.size()-1,-1,-1):
				if forbidden.has(str(rows[i]["id"])) and rows[i]["id"]!="you":
					if not sealed:
						if index!=server_id:
							Combat._seal_background(c,s,index,at)
						elif _live and _live.matches(active):
							# A receipt belongs to the exact old rows. Do not
							# remove a member if this batch cannot be sealed.
							if not bool(_live.flush_pending.call(c)): break
							_live.invalidate()
						sealed = true
					Arrivals._rest_after_dm(World.profile(c,str(rows[i]["id"])),bucket,at,int(rows[i].get("joined_at",Activity.LifeTime.NONE)))
					rows.remove_at(i)
					if server_id>=0 and server_id<s["servers"].size() and is_same(server,s["servers"][server_id]):
						changed = true
		if changed:
			DMRoute.roster(active,s["servers"][server_id]["rows"])
		_reindex(s)
		_notify_pro(c,s,at)
		return
	# Keep all three old rosters readable until the new membership and
	# ID index can be published together. A live session never yields here.
	if not active.is_empty(): tree=null
	var staged: Array[Array]=[]
	var players: Array = c.get("faceit_players",[])
	# Only default destinations are stable over multiple windows. Camp
	# choices and every admission decision must still read the live world.
	var camp_hour := minute>=19*60 and minute<20*60
	var indexed: bool = dispatch!=null and (not camp_hour or dispatch.idle_dm) and dispatch.prepare(c)
	# All existing visits get a retention check on their own server.
	# In particular, a 19:00 camp cannot pull an occupant from a later
	# server before that server has considered their normal departure.
	var already_here := {}
	for server in s["servers"]:
		for old in server["rows"]: already_here[str(old.get("id",""))]=true
	# Legacy duplicate IDs retain the original last-match lookup rule.
	# The fallback uses this table both for membership and for the last
	# matching profile. Replacing a value never changes key membership.
	var by_id: Dictionary = dispatch.by_id if indexed else already_here
	var used := forbidden.duplicate()
	var indexed_busy: bool=busy_index is Dictionary
	var try_prefilter: bool=indexed and indexed_busy and OS.get_thread_caller_id()==OS.get_main_thread_id() and OS.get_environment("NR_ENABLE_DM_INTENT_PREFILTER")=="1"
	# The calendar checkpoint owns the same-day schedules during this fill.
	# Personal commitments, queue owners and changing session flags stay live.
	var fixtures:=Activity.fixture_view(minute)
	var camp_candidates := [[],[],[]]
	var camp_maps := {}
	# Camp membership is stable during this calendar transaction. Cache only
	# this window's positive decisions; non-camp hours need no roster scan.
	if camp_hour:
		var candidates:=_camp_slots(c,day,dispatch) if indexed else range(players.size())
		for slot in candidates:
			var p: Dictionary=players[slot]
			if tree!=null and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
				slice_start=await _roster_checkpoint(tree,slice_start)
			var target := Arrivals.camp_target(c,p,day,minute)
			if target>=0:
				camp_candidates[target].append(p)
				camp_maps[str(p["id"])]=target
	var rng := RandomNumberGenerator.new()
	rng.seed = ("dm-roster/%d"%bucket).hash()
	# Calendar advances world services before publishing its new clock.
	# Use the timestamp of this fill, not the previous window's membership.
	var own_reserve: bool = Membership.player_pro(c,day) or _tier_at(s,at)!="FREE"
	var time_factor := Arrivals._arrival_time_factor(minute)
	var pending_sleep: Variant=Activity.sleep_guard(c,day)
	# Build the ascending projection once per physical roster on MAX. Leave
	# temporarily forbidden slots in that projection: used.has below filters
	# them before any admission checks or draws, using this window's owners.
	var routes: Array = dispatch.dm_routes if indexed else []
	var population := players.size()
	if routes.is_empty():
		routes=[[],[],[]]
		var next_slot:=0
		var route_overrides: Dictionary={} if indexed else camp_maps
		var use_batch:=SimBatch.enabled and population>=32
		var skip: Dictionary={} if indexed else forbidden
		var current: Dictionary={} if indexed else by_id
		while next_slot<population:
			if tree!=null and next_slot%32==0 and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
				slice_start=await _roster_checkpoint(tree,slice_start)
			if use_batch:
				var stop:=mini(population,next_slot+256)
				if SimBatch.route_span(players,route_overrides,skip,current,routes,next_slot,stop):
					next_slot=stop
					continue
				use_batch=false
			var slot:=next_slot
			next_slot+=1
			var p: Dictionary = players[slot]
			var id := str(p["id"])
			if not indexed:
				if by_id.has(id): by_id[id]=p
				if forbidden.has(id): continue
			var destination := int(route_overrides.get(id,-1))
			if destination<0: destination=posmod((id+"/dm-server").hash(),3)
			routes[destination].append(slot)
		if indexed: dispatch.dm_routes=routes
	if indexed and camp_hour: routes=_camp_routes(routes,camp_maps,dispatch.slot_of)
	var scheduled:=PackedFloat64Array()
	if indexed and SimBatch.world and dispatch.aim.rolls!=null:
		var snapshot: Dictionary=dispatch.aim.rolls.at(day,minute)
		var quarter: int=(minute%60)/WINDOW
		if snapshot.get("dm",[]).size()>quarter and snapshot.get("ids")==dispatch.aim.ids:
			scheduled=snapshot.dm[quarter]
	# Guards are borrowed only during an uninterrupted scan. A server may
	# finish on a different frame. Never reuse guards after such a switch.
	var scan: SharedQueue._ScanInputs
	var scan_frame:=-1
	for index in range(MAPS.size()):
		var server: Dictionary = s["servers"][index]
		var player_here := not active.is_empty() and int(active.get("server",-1))==index
		var scopes: Dictionary = Records.record_book(s,player_here)["record_scopes"]
		var cap := CAPACITY-int(player_here)
		var target := cap
		var rows: Array = []
		# A queue claims the next naturally vacated eligible seat; never evict a
		# retained occupant just to admit a subscription holder.
		var queued := int(s["queue_server"])==index and not player_here
		var queue_limit := (PUBLIC_CAPACITY if not own_reserve else CAPACITY)-1
		var retained:=PackedFloat64Array()
		var occupants: Array=server["rows"]
		if indexed and indexed_busy and tree!=null and SimBatch.enabled and SimBatch.world and SimBatch.clock_batches and occupants.size()>=4 and minute>=0 and minute<1440 and (minute<1140 or minute>=1260):
			if not shared_dm_inputs or scan_frame!=Engine.get_process_frames():
				scan=SharedQueue._scan_inputs(c,day,minute,false)
				scan_frame=Engine.get_process_frames()
			# Retention reverses the live exclusion. Admission below still
			# needs the original DM IDs, so never overwrite the shared packet.
			var guards: Array=scan.guards.duplicate()
			if not guards.is_empty():
				# DM occupants block FACEIT. For retention the exclusion is reversed.
				guards[4]=busy_index
				retained=SimBatch.run(occupants,[SimBatch.DM_RETAIN,day,minute,guards,0,occupants.size(),by_id])
		var member_slot:=-1
		for member in occupants:
			member_slot+=1
			if tree!=null and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
				retained.clear()
				slice_start=await _roster_checkpoint(tree,slice_start)
			var old: Dictionary=member.duplicate() if tree!=null else member
			var id := str(old.get("id",""))
			if id=="you" or not by_id.get(id) is Dictionary:
				continue
			var p: Dictionary = by_id[id]
			if used.has(id) or rows.size()>=target:
				if forbidden.has(id) or rows.size()>=target: Arrivals._rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
				continue
			var decision:=int(retained[member_slot]) if member_slot<retained.size() else -1
			if decision>=0 and (p.is_read_only() or p.condition.is_read_only()): decision=-1
			var available:=decision==1 and HabitsModule.npc_minutes(p,day)<NPC_DM_LIMIT if decision>=0 else Arrivals.dm_available(c,p,day,minute,busy_index,false,fixtures)
			if not available or Moderation.banned(c,id,day):
				Arrivals._rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
				continue
			# Legacy rows have no actual start timestamp. Give them one valid
			# remaining session without clearing existing kills/deaths.
			if not old.has("joined_at") or not old.has("departure_bucket"):
				var departure := Arrivals._departure_bucket(c,p,at,busy_index,fixtures,indexed_busy)
				if departure<0:
					Arrivals._rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
					continue
				old["departure_bucket"]=departure
				old["joined_at"]=at
			if Habits.tilt_exit(old,at,WINDOW):
				Arrivals._rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
				continue
			if not old.has("habit"): old["habit"]=HabitsModule.npc_habit(p,day)
			if bucket>=int(old["departure_bucket"]):
				# Record hunters may stay for one extra interval only if their
				# measured pace is close to a real personal record.
				var probe := {"id":id,"map":MAPS[index],"weapon":old["weapon"],"elo":old["elo"]}
				var best: Dictionary = scopes.get(Records._record_key(probe),{})
				if (Habits.wants_record(old,best) or int(old.get("record_pressure_until",0))>=at) and not bool(old.get("record_extension",false)) and NPC_DM_LIMIT-HabitsModule.npc_minutes(p,day)>=WINDOW and Activity.available_fatigue(p,day,minute)<55.0 and Arrivals.dm_available(c,p,day,minute+WINDOW-1,busy_index,false,fixtures):
					old["departure_bucket"]=bucket+1
					old["record_extension"]=true
				else:
					Arrivals._rest_after_dm(p,bucket,at,int(old.get("joined_at",Activity.LifeTime.NONE)))
					continue
			# The just-settled window already normalized these profiles.
			# Keep reading live attributes and form after admission checks.
			# A replaced profile, a split slice or a new arrival normalizes
			# through the usual path.
			HabitsModule._refresh_power(p,old,null,settled.get(id))
			# Existing occupants keep their seats; only new admissions check reserves.
			rows.append(old)
			used[id] = true
		var fill_target := target
		var public_limit:=PUBLIC_CAPACITY-int(player_here and not own_reserve)
		if queued:
			fill_target = mini(target,queue_limit)
		if population>0:
			# Keep one draw per server, even if retained occupants fill it.
			var offset := rng.randi_range(0,population-1)
			var camp: Array = camp_candidates[index]
			var camp_count := camp.size()
			# The draw still spans the entire population. Lower bound gives
			# the first matching slot at/after it, then wrap in the same order.
			var route: Array=routes[index]
			var route_cursor := route.bsearch(offset)
			var presence: SharedQueue._ScanInputs
			if SimBatch.world and indexed_busy:
				if not shared_dm_inputs or scan_frame!=Engine.get_process_frames():
					scan=SharedQueue._scan_inputs(c,day,minute,false)
					scan_frame=Engine.get_process_frames()
				presence=scan
			var decisions:=PackedFloat64Array()
			if scheduled.size()!=population and SimBatch.world and route.size()>=16 and rows.size()<fill_target:
				decisions=SimBatch.run(players,[SimBatch.DRAWS,route,day,bucket])
			var filter_route:=SimBatch.enabled and indexed_busy and route.size()>=32
			var paid_accounts: Variant=c.get("skin_market",EMPTY_RECORD).get("npc",EMPTY_RECORD)
			var accepted:=PackedFloat64Array()
			var first:=-1
			var next:=1
			var last:=0
			var pending: Array=[]
			var packet:=PackedFloat64Array()
			var grouped: bool=indexed and indexed_busy and tree!=null and not camp_hour and not try_prefilter and SimBatch.world and (scheduled.size()==population or decisions.size()==route.size()) and OS.get_environment("NR_DM_BATCH_INTEREST")!="0"
			var route_end:=route.size()+camp_count
			var cursor:=0
			while cursor<route_end:
				if rows.size()>=fill_target:
					break
				if tree!=null and Time.get_ticks_usec()-slice_start>=ROSTER_SLICE_US:
					if not pending.is_empty():
						_flush_interest(c,pending,packet,at,day,minute,bucket,time_factor,busy_index,fixtures,rows,used,presence)
						if rows.size()>=fill_target: break
					slice_start=await _roster_checkpoint(tree,slice_start)
					last=0 # discard speculative decisions on every yield
					if presence!=null:
						scan=SharedQueue._scan_inputs(c,day,minute,false)
						scan_frame=Engine.get_process_frames()
						presence=scan
					paid_accounts=c.get("skin_market",EMPTY_RECORD).get("npc",EMPTY_RECORD)
				# Camp priority is a separate pass. Keep its ordinary second
				# chance at the same wrapped slot and re-read mutable state.
				var slot := -1
				var admission:=-1
				var j:=cursor
				cursor+=1
				if j>=camp_count:
					if route_cursor==route.size(): route_cursor=0
					if filter_route and j>=last:
						first=j
						last=mini(j+64,route_end)
						next=1
						var request: Array=[SimBatch.ADMISSION,route,route_cursor,last-j,day,bucket,NPC_DM_LIMIT,int(rows.size()>=public_limit),used,already_here,busy_index,paid_accounts]
						if SimBatch.world and SimBatch.updates and pending_sleep is Dictionary:
							request.append(pending_sleep)
							request.append(at)
						if request.size()==14 and SimBatch.clock_batches and presence!=null and not presence.guards.is_empty():
							request[0]=SimBatch.DM_ROUTE
							request.append(presence.guards)
							# The compact scan may skip a presence query only if
							# the live plan already has its member index.
							if not Activity.tiers.is_empty() and Activity.commitment_probe_readonly(c,day):
								request.append(Activity.tiers)
								request.append(camp_maps)
						accepted=SimBatch.run(players,request)
						if accepted.is_empty() and request.size()==17:
							# Older payloads lack the per-person camp override.
							request.resize(15 if camp_hour else 16)
							accepted=SimBatch.run(players,request)
						if accepted.is_empty() and request[0]==SimBatch.DM_ROUTE:
							request.resize(14)
							request[0]=SimBatch.ADMISSION
							accepted=SimBatch.run(players,request)
						if accepted.is_empty(): filter_route=false
					if filter_route:
						# Native offsets are ordered within one block. Walk only
						# survivors, keeping the wrapped draw index in sync. A
						# frame yield above invalidates the entire unread suffix.
						var code:=int(accepted[next]) if next<accepted.size() else -1
						var target_index:=first+(code&127) if code>=0 else last
						if target_index>j:
							route_cursor+=target_index-j
							if route_cursor>=route.size(): route_cursor-=route.size()
							if target_index==last:
								cursor=last
								continue
							cursor=target_index+1
						admission=(code>>7)-1
						next+=1
					slot=int(route[route_cursor])
					route_cursor+=1
				var p: Dictionary = camp[j] if slot<0 else players[slot]
				# A native rejection needs no owner lookup. Keep the script
				# fallback for camp overrides and read-only profiles.
				if not camp_hour and (admission==0 or admission==3):
					if not p.is_read_only() and not p.condition.is_read_only(): continue
					admission=-1
				var id := str(p["id"])
				if used.has(id) or already_here.has(id): continue
				var camp_map := int(camp_maps.get(id,-1)) if camp_hour else -1
				if slot<0 and camp_map!=index: continue
				if admission>=0 and (p.is_read_only() or p.condition.is_read_only() or camp_map>=0): admission=-1
				if admission==0 or admission==3: continue
				# This is the same owner check dm_available would make from
				# this exact synchronous snapshot. All gates in front of it
				# are read-only (including cup bookings and daily intent).
				# Don't move this to retention or cache it between boundaries.
				# Once public seats are full, reject free accounts before
				# looking up the physical owner. Both reads are side-effect free.
				if rows.size()>=public_limit and not Arrivals.npc_pass(c,p,at):
					continue
				# ADMISSION already checked this physical ID against the
				# current busy index. An alias still needs owner resolution.
				if indexed_busy and (slot<0 or not filter_route or id.begins_with("npc_alt_")) and Activity.faceit_busy(c,id,busy_index):
					continue
				var draws:=-1
				if slot>=0:
					if scheduled.size()==population: draws=int(scheduled[slot])
					elif decisions.size()==route.size(): draws=int(decisions[route_cursor-1])
				if not Arrivals.wants(c,p,day,minute,bucket,busy_index,EMPTY_RECORD,camp_map,time_factor,pending_sleep,indexed_busy,try_prefilter,fixtures,draws,presence,packet if grouped else null,admission):
					continue
				if grouped:
					pending.append(p)
					var limit:=mini(fill_target,public_limit) if rows.size()<public_limit else fill_target
					if rows.size()+pending.size()>=limit:
						_flush_interest(c,pending,packet,at,day,minute,bucket,time_factor,busy_index,fixtures,rows,used,presence)
					continue
				if Moderation.banned(c,id,day): continue
				_admit_row(c,p,at,day,minute,busy_index,fixtures,indexed_busy,rows,used,camp_map==index,presence if indexed and tree!=null else null)
			if not pending.is_empty():
				_flush_interest(c,pending,packet,at,day,minute,bucket,time_factor,busy_index,fixtures,rows,used,presence)
		if player_here:
			var own := HabitsModule.row(World.player_profile(c),str(active["weapon"]),str(active["style"]))
			for old in server["rows"]:
				if old["id"]=="you":
					own = old
					break
			rows.append(own)
		if tree!=null:
			staged.append(rows)
		else:
			server["rows"] = rows
			if player_here: DMRoute.roster(active,rows)
			server["last"] = at
	if tree!=null:
		if _dm_measure_on_coordinator():
			_dm_route_totals["roster_slice_peak_us"]=maxi(Time.get_ticks_usec()-slice_start,int(_dm_route_totals.get("roster_slice_peak_us",0)))
		for index in range(staged.size()):
			s["servers"][index]["rows"]=staged[index]
			s["servers"][index]["last"]=at
	s["bucket"] = bucket
	s["roster_until"] = (bucket+1)*WINDOW
	_reindex(s)
	_notify_pro(c,s,at)

static func _notify_pro(c: Dictionary,s: Dictionary,at: int) -> void:
	var day := floori(float(at)/1440.0)+1
	if str(s["subscription"])!="ELITE" or int(s["expires"])<=at or not bool(s.get("pro_alerts",true)) or int(s.get("last_pro_alert_day",-1))>=day or not s["session"].is_empty():
		return
	# One alert per rolling day, including 23:59 → 00:00 and reloads.
	if at-int(s.get("last_pro_alert_at",-1440))<1440: return
	for index in range(MAPS.size()):
		var names: Array[String] = []
		for member in s["servers"][index]["rows"]:
			if bool(member.get("pro",false)) and str(member.get("id","")) not in ["you",""] and not str(member.get("name","")).is_empty():
				names.append(str(member["name"]))
				if names.size()==3: break
		if not names.is_empty():
			s["last_pro_alert_day"] = day
			s["last_pro_alert_at"] = at
			Mail.send(c,"dm-pro:%d"%day,"INFO","CYBERSHOKE","DM_PRO_ONLINE",", ".join(names),str(MAPS[index]),0,day,{"map":str(MAPS[index])},posmod(at,1440))
			return

static func _reindex(s: Dictionary) -> void:
	if SimBatch.world and SimBatch.updates:
		var result: Variant=SimBatch.roster_ids(s["servers"])
		if result is Dictionary:
			s["ids"]=result
			return
	var ids := {}
	for server in s["servers"]:
		for p in server["rows"]:
			if p["id"]!="you":
				ids[str(p["id"])] = true
	s["ids"] = ids
