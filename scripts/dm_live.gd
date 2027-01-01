extends RefCounted

# A foreground-only coordinator. Kept outside the generic DM pipeline to avoid
# imposing per-tick simulation on planner, generation and background servers.
const DM = preload("res://scripts/cybershoke.gd")
const LiveMinute = preload("res://scripts/dm_view/minute.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const DMRoute = preload("res://scripts/dm_view/cadence.gd")
const DMReceipt = preload("res://scripts/dm_view/ledger.gd")
const DailyProfile = preload("res://scripts/mode_daily_stats.gd")
const CareerDM = preload("res://scripts/dm_career.gd")
const Form = preload("res://scripts/player_form.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const DuelStats = preload("res://scripts/dm_duel_stats.gd")

# Live 3D and its roster tab share one coordinator. Planner DM does not open
# this clock. No nodes, arrays of route frames or random generators are saved.
static func open_live(c: Dictionary) -> bool:
	var s := DM.state(c)
	var active: Dictionary = s.session
	if active.is_empty(): return false
	if DM._live and DM._live.matches(active): return true
	var index := int(active.get("server",-1))
	if index<0 or index>=DM.MAPS.size() or active.has("live_ticks") or int(active.minutes)!=0: return false
	var rows: Array = s.servers[index].rows
	if rows.is_empty() or rows.size()>DM.CAPACITY: return false
	var now := DM.stamp(c)
	var serial := maxi(0,int(s.get("live_serial",0)))+1
	s["live_serial"] = serial
	active["live_visit"] = serial
	active["live_ticks"] = 0
	active["elapsed_ticks"] = 0
	active["spent"] = false
	DM._live = LiveMinute.new(active,index,now,serial)
	DM._live.flush_pending = live_flush
	DMRoute.start(active,rows,now)
	return true

static func live_reason(c: Dictionary) -> String:
	return DM._training_reason(c,1)

static func live_pulse(c: Dictionary,ticks: int) -> bool:
	if not DM._live or ticks<1 or ticks>2: return false
	var s: Dictionary = c.get("cybershoke",{})
	var active: Dictionary = s.get("session",{})
	if not DM._live.matches(active) or bool(active.get("spent",false)): return false
	var pos := int(active.live_ticks)
	if pos==0 and DM._live.start!=DM.stamp(c): return false
	if pos<0 or pos+ticks>Trail.TICKS_PER_MINUTE or pos%Trail.WINDOW+ticks>Trail.WINDOW: return false
	# The ordinary training step debits exactly one point per three minutes. The
	# remainder belongs to the account, not to this server or visit.
	var energy := int(Calendar.state(c)["energy"])
	if energy<=0: return false
	var cost := DM.STEP*Trail.TICKS_PER_MINUTE
	var debt := clampi(int(s.get("dm_energy_ticks",0)),0,cost-1)
	if energy==1: ticks = mini(ticks,cost-debt)
	var rows: Array = s.servers[DM._live.index].rows
	if rows.is_empty() or rows.size()>DM.CAPACITY: return false
	if not DM._live.inputs.is_empty() and not DM._live.contains(rows):
		# Normal membership changes are settled before replacing a row.
		# Refuse to pair one roster's indices against another one's IDs.
		if not DM._live.packet.is_empty(): return false
		DM._live.invalidate()
	if DM._live.inputs.is_empty():
		var prepared := DM._prepare_slice_combat(c,DM._live.index,1,DM._live.start+1,s,false,ticks)
		if not DM._live.begin(prepared,rows,ticks): return false
	# Nonempty inputs reached here only after contains(rows) above. This
	# scope did not yield or replace a row between validation and use.
	elif not DM._live._resume_checked(rows,ticks):
		return false
	pos += ticks
	active.live_ticks = pos
	active.elapsed_ticks += ticks
	debt += ticks
	if debt>=cost:
		debt -= cost
		Calendar.add_energy(c,-1)
		active.energy += 1
		active.spent = energy==1
	s["dm_energy_ticks"] = debt
	if pos%Trail.WINDOW==0 or bool(active.spent): return live_flush(c)
	return true

static func live_flush(c: Dictionary) -> bool:
	if not DM._live: return false
	var s: Dictionary = c.get("cybershoke",{})
	var active: Dictionary = s.get("session",{})
	if not DM._live.matches(active): return false
	if DM._live.packet.is_empty(): return true
	var rows: Array = s.servers[DM._live.index].rows
	if not DM._live.contains(rows): return false
	if not DM._live.seal(): return false
	var packet := DM._live.packet
	var arena_only := DM._live.arena_only_slots(s.servers[DM._live.index])
	var own_credited := true
	for i in rows.size():
		if rows[i].id=="you" and (arena_only & (1<<i))!=0:
			# The kernel writes the player's encounter immediately. This duel
			# still plays out in full, but cannot enter the career rivalry.
			packet.encounters = {}
			own_credited = false
			break
	DM._roll_slice_packet(packet)
	DM._live.account(arena_only)
	var day := floori(float(DM._live.start)/1440.0)+1
	if own_credited: DuelStats.observe_slice(active,rows,packet.slice_pairs,day)
	var duration: int = packet.journey.frames.size()-1
	# Live rows always match the animation ledger. Keep the extra counters
	# on their original visit/weapon so finish and recovery agree exactly.
	for i in rows.size():
		var row: Dictionary = rows[i]
		var credited := (arena_only & (1<<i))==0
		var id: String = row.id
		var count: Array = packet.counts[id]
		var weapon: String = row.weapon
		if int(count[0])+int(count[1])>0:
			row.k += int(count[0])
			row.d += int(count[1])
			row.hs += int(count[2])
			if credited:
				DM._record_npc_combat(s,row,count,0,day)
				DailyProfile.dm(s,id,day,weapon,count,0)
				CareerDM.record_totals(s,row,str(DM.MAPS[DM._live.index]),day,0,count)
			elif id!="you":
				_track_extra(row,count)
		if id!="you": continue
		var total: Dictionary = active.weapon_stats.get(weapon,{"k":0,"d":0,"hs":0,"minutes":0})
		if not credited: _track_extra(total,count)
		total.k += int(count[0])
		total.d += int(count[1])
		total.hs += int(count[2])
		total["elapsed_ticks"] = int(total.get("elapsed_ticks",0))+duration
		active.weapon_stats[weapon] = total
		active.k = row.k
		active.d = row.d
		active.hs = row.hs
	DMRoute.settle(active,packet.journey)
	if packet.has("receipt"): DMReceipt.publish(active,packet.receipt,rows)
	DM._live.packet = {}
	# Apply a mid-packet loadout only after the participants already paired in
	# this packet have been scored. The choice cannot force another RNG roll.
	if active.has("queued_setup") and int(active.live_ticks)<Trail.TICKS_PER_MINUTE:
		_install_setup(c,active)
	return true

static func _track_extra(target: Dictionary,count: Array) -> void:
	var extra: Array = target.get("arena_extra",[0,0,0])
	for j in 3: extra[j] += int(count[j])
	target["arena_extra"] = extra

static func _install_setup(c: Dictionary,active: Dictionary) -> void:
	var queued: Dictionary = active.queued_setup
	active.erase("queued_setup")
	DM.change_loadout(c,queued.weapon,queued.style)

static func live_minute(c: Dictionary) -> bool:
	if not DM._live: return false
	var s := DM.state(c)
	var active: Dictionary = s.session
	if not DM._live.matches(active) or int(active.get("live_ticks",-1))!=Trail.TICKS_PER_MINUTE: return false
	if DM._live.start!=DM.stamp(c) or DM._live.ticks!=Trail.TICKS_PER_MINUTE or not DM._live.packet.is_empty(): return false
	var index := DM._live.index
	var server: Dictionary = s.servers[index]
	var rows: Array = server.rows
	if not DM._live.contains(rows) or not DM._live.full("you"): return false
	var end := DM._live.start+1
	var setup := DM._live.setup()
	var opponents := maxi(0,DM._live.occupancy-1)
	active.minutes += 1
	active.weapon_stats[setup.weapon].minutes += 1
	DM._dm_condition_load(Form.ensure(c),1)
	if opponents>=2:
		active["combat_minutes"] = int(active.get("combat_minutes",0))+1
		if setup.weapon=="AK-47" and setup.style=="TAP":
			active["opening_drill_minutes"] = int(active.get("opening_drill_minutes",0))+1
		var data := Attributes.ensure(c)
		var quality := clampf(float(opponents)/10.0,0.65,1.0)
		for trial: Dictionary in DM._live.practiced.values():
			var units := float(trial.ticks)/(DM.STEP*Trail.TICKS_PER_MINUTE)
			Attributes.practice_dm_credit(c,data,DM.focus(trial.weapon,trial.style),quality,int(data.age_day),units)
			var gains: Dictionary = data["practice_v2"]["last"].get("attributes",{})
			for key in gains:
				active.gain[key] = float(active.gain.get(key,0.0))+float(gains[key])
	if rows.size()==1:
		DM._simulate_slice(c,index,1,end,s)
	else:
		for row in rows:
			if DM._live.profiles.has(row.id) and DM._live.full(row.id):
				DM._rhythm_step(DM._live.profiles[row.id],1,end,true)
		DM._commit_slice_combat(c,index,1,end,s,DM._live.settle())
	# Mark this one minute as already simulated before advancing the shared
	# calendar. Both the cooperative and synchronous paths respect 'last'.
	server.last = end
	active.live_ticks = 0
	DM._live.next()
	if active.has("queued_setup"): _install_setup(c,active)
	return true
