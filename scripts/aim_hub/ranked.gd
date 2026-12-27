extends "res://scripts/aim_hub/common.gd"

const Motivation = preload("res://scripts/aim_hub/motivation.gd")

static func eligible_players(c: Dictionary) -> Array:
	var pool: Array = []
	var blocked: Array = Rules.social(c)["blocked"]
	var live := World.live_ids(c)
	var hour := Rules.queue_hour(c)
	var day := int(c["day"])
	var busy_index := Activity.faceit_busy_index(c)
	for p in c.get("faceit_players", []):
		var id := str(p["id"])
		if id in blocked or id in live or p.has("retired_day") or Moderation.banned(c,id) or not Activity.can_train_aim(c,p,day,int(c.get("calendar",{}).get("minute",hour*60)),busy_index):
			continue
		pool.append(p)
	return pool

# The old per-discipline projection is still needed for cash invitations and
# historical diagnostics. Ranked duels use all arrivals, not that projection.
static func _cash_arrival_end(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	var hour := floori(float(minute)/60.0)
	var interest := float(Activity.life_roll(p,day,"aim-arrival/%d"%hour,10000))/10000.0
	if interest>=Motivation.activity_weight(c,p): return -1
	var arrival := Activity.life_roll(p,day,"aim-minute/%d"%hour,48)
	var patience := 5+Activity.life_roll(p,day,"aim-patience/%d"%hour,8)
	if minute%60<arrival or minute%60>=arrival+patience: return -1
	return (day-1)*1440+hour*60+arrival+patience

static func _ranked_window(c: Dictionary,p: Dictionary,start: int,now: int,after: int,minute_roll: int=-1) -> Vector2i:
	if start<0 or after>=start+59: return Vector2i.ZERO
	var day := floori(float(start)/1440.0)+1
	# All three deterministic rolls use the same owner/day bytes. Build
	# them per window, so the previous hour still uses yesterday at 00:00.
	var hour := str((start%1440)/60)
	var prefix := "%s/%d/"%[str(p.get("id","")),day]
	var arrival := start+(minute_roll if minute_roll>=0 else Activity.life_roll(p,day,"aim-minute/"+hour,60,prefix))
	if arrival<=after or now<arrival or now>=arrival+RANKED_MAX_PATIENCE: return Vector2i.ZERO
	var until := arrival+5+Activity.life_roll(p,day,"aim-patience/"+hour,8,prefix)
	if now>=until: return Vector2i.ZERO
	var interest := float(Activity.life_roll(p,day,"aim-arrival/"+hour,10000,prefix))/10000.0
	return Vector2i(arrival,until) if interest<Motivation.activity_weight(c,p,false,day) else Vector2i.ZERO

static func _arrival(c: Dictionary,p: Dictionary,now: int,after: int=-1,current_roll: int=-1) -> Vector2i:
	var start := now-posmod(now,60)
	# If two windows overlap, keep the first invitation's original deadline.
	if after<start-1 and now-start<RANKED_MAX_PATIENCE-1:
		var carry := _ranked_window(c,p,start-60,now,after)
		if carry.y>now: return carry
	# The cached minute belongs only to the current hour, never its tail.
	return _ranked_window(c,p,start,now,after,current_roll)

static func _arrival_end(c: Dictionary,p: Dictionary,day: int,minute: int) -> int:
	var window:=_arrival(c,p,(day-1)*1440+minute)
	return window.y if window.y>0 else -1

static func queue_snapshot(c: Dictionary) -> Dictionary:
	var pools := {"RIFLE":[],"PISTOL":[],"AWP":[]}
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))
	var hour := floori(float(minute)/60.0)
	for p in eligible_players(c):
		if _cash_arrival_end(c,p,day,minute)<0: continue
		var preferred: String = MODES[Activity.life_roll(p,day,"aim-mode/%d"%hour,MODES.size())]
		pools[preferred].append(p)
	return pools

static func _restricted_until(s: Dictionary,id: String) -> int:
	var limits: Variant=s.get("ranked_suspensions")
	if not limits is Dictionary or not Schema.compatible(limits.get(id),0): return 0
	return int(limits[id])

static func ranked_wait(c: Dictionary,id: String="you") -> int:
	return maxi(0,_restricted_until(state(c),id)-_stamp(c))

static func _last_dispatch(s: Dictionary) -> int:
	return int(s.npc_duel_stamp) if Schema.compatible(s.get("npc_duel_stamp"),0) and s.get("npc_waiting") is Dictionary else -1

static func ranked_pool(c: Dictionary,for_display: bool=false) -> Array:
	var s:=state(c)
	var pool: Array=[]
	var day:=int(c.get("day",1))
	var minute:=int(c.get("calendar",{}).get("minute",480))
	var previous:=_last_dispatch(s)
	var blocked: Array=Rules.social(c)["blocked"]
	var candidates: Variant=null
	# In a settled minute _scan_arrivals rejects every non-waiter. Only
	# the counter can ignore roster order. Pairing and unsampled minutes
	# always use the full ordered scan. Never count the waiting map raw:
	# blocks, other commitments, expiry and the human reserve still apply.
	if for_display and previous>=0 and previous==(day-1)*1440+minute and not c.has("_calendar_checkpoint_inflight"):
		var waiting: Dictionary=s["npc_waiting"]
		if waiting.is_empty(): return pool
		# Normal dispatch leaves at most a spare and a held offer. A long
		# legacy list uses one linear scan, not many fallback ID lookups.
		if waiting.size()<=2:
			var roster: Array=c.get("faceit_players",[])
			candidates=[]
			for id in waiting:
				var person:=Accounts.RosterLookup.active(roster,str(id))
				if not person.is_empty(): candidates.append(person)
	_scan_arrivals(c,s,day,minute,previous,blocked,pool,{},false,null,candidates)
	return pool

# The owner of a match draws once, after finding two different opponents.
# Neither a participant's choice of training/cash mode nor ability enters it.
static func draw_ranked_mode(rng: RandomNumberGenerator) -> String:
	return MODES[rng.randi_range(0,MODES.size()-1)]

static func _ranked_partner(s: Dictionary,anchor: Dictionary,pool: Array,offset: int=0,unavailable_to_human: Dictionary={}) -> int:
	var index := -1
	var distance := 999999
	var id := str(anchor.get("id","you"))
	var target := _rating_from_state(s,anchor)
	var human_rating: Variant=s.get("elo")
	var current_rating: bool=int(s.get("rating_version",0))>=RATING_VERSION and s.get("npc_delta") is Dictionary and human_rating is int and human_rating>=0 and human_rating<=4000
	var count:=pool.size()
	for j in range(count):
		var i := j if offset==0 else posmod(offset+j,count)
		var peer: Dictionary=pool[i]
		var peer_id:=str(peer.get("id",""))
		if peer_id.is_empty() or peer_id==id: continue
		if (id=="you" and unavailable_to_human.has(peer_id)) or (peer_id=="you" and unavailable_to_human.has(id)): continue
		var gap := absi(_rating_from_state(s,peer)-target)
		if gap<distance:
			index=i
			distance=gap
			# Zero cannot be beaten, and the original comparison retains
			# the first tie in this exact wrapped order. Legacy ratings can
			# normalize later profiles via Attributes.ensure: keep all of them.
			if current_rating and gap==0: break
	return index

# One saved offer per career, shared by every browser tab and the coach.
# Unavailability ends the pairing, not the draw: waiting for the NPC to walk
# away cannot reroll the discipline. No extra timeout or unattended penalty.
static func ranked_offer(c: Dictionary) -> Dictionary:
	var s := state(c)
	var saved: Variant=s.get("ranked_offer")
	if not saved is Dictionary or saved.is_empty(): return {}
	for key in ["ticket","created","until"]:
		if not Schema.compatible(saved.get(key),0): return {}
	if not Schema.compatible(s.get("ranked_ticket"),0) or int(saved.ticket)<=0 or int(saved.ticket)!=int(s.ranked_ticket): return {}
	var id := str(saved.get("id",""))
	var now := _stamp(c)
	if id in ["","you"] or not saved.get("mode","") in MODES or int(saved.created)>now or int(saved.until)<=now: return {}
	if _restricted_until(s,"you")>now or _restricted_until(s,id)>now: return {}
	var p := World.profile(c,id)
	if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id) or Rules.is_blocked(c,id) or id in World.live_ids(c): return {}
	var day := int(c.get("day",1))
	var minute := now-(day-1)*1440
	# An issued ticket keeps its persisted deadline, including a ticket
	# drawn by the previous 48-minute schedule. Still check real availability.
	if int(saved.until)-int(saved.created)>RANKED_MAX_PATIENCE: return {}
	if not Activity.can_train_aim(c,p,day,minute): return {}
	return saved.duplicate()

static func find_ranked(c: Dictionary,seed_value: int) -> Dictionary:
	if ranked_wait(c)>0 or Injuries.blocked(c,int(c.get("day",1))): return {}
	var existing := ranked_offer(c)
	if not existing.is_empty(): return existing
	var s := state(c)
	var pool := ranked_pool(c)
	if pool.is_empty(): return {}
	var index := _ranked_partner(s,c,pool,posmod(seed_value,pool.size()))
	if index<0: return {}
	return _issue_ranked(c,s,pool[index],seed_value)

static func _issue_ranked(c: Dictionary,s: Dictionary,p: Dictionary,seed_value: int) -> Dictionary:
	var now := _stamp(c)
	var day := int(c.get("day",1))
	var until := _arrival_end(c,p,day,now-(day-1)*1440)
	if until<=now: return {}
	var mode := str(s.get("ranked_draw",""))
	if not mode in MODES:
		var rng := RandomNumberGenerator.new()
		rng.seed=seed_value ^ 0x41D97
		mode=draw_ranked_mode(rng)
		s["ranked_draw"]=mode
	var serial := int(s.ranked_ticket) if Schema.compatible(s.get("ranked_ticket"),0) else 0
	s["ranked_ticket"]=maxi(0,serial)+1
	s["ranked_offer"]={"id":str(p.id),"mode":mode,"ticket":s.ranked_ticket,"created":now,"until":until}
	return s.ranked_offer.duplicate()

# Consume only after the career clock has actually reserved the activity.
# A stale click, tab close, or failed reservation cannot consume a new offer.
static func take_ranked(c: Dictionary,ticket: int) -> bool:
	var s := state(c)
	var pending: Variant=s.get("ranked_offer")
	if ticket<=0 or not pending is Dictionary or int(pending.get("ticket",0))!=ticket: return false
	s.erase("ranked_offer")
	s.erase("ranked_draw")
	return true

static func decline_ranked(c: Dictionary,ticket: int,actor: String="you") -> Dictionary:
	var offer := ranked_offer(c)
	if offer.is_empty() or int(offer.ticket)!=ticket or actor not in ["you",str(offer.id)]: return {}
	var person := c if actor=="you" else World.profile(c,actor)
	if person.is_empty() or not take_ranked(c,ticket): return {}
	var s := state(c)
	var old := _rating_from_state(s,person)
	var modern := int(s.rating_version)>=RATING_VERSION
	var next := maxi(0 if modern else 100,old-DECLINE_ELO)
	if actor=="you":
		s.elo=next
	elif modern:
		s.npc_delta[actor]=next
	else:
		s.npc_delta[actor]=clampi(int(s.npc_delta.get(actor,0))+next-old,-800,800)
	var until := _stamp(c)+DECLINE_MINUTES
	if not s.get("ranked_suspensions") is Dictionary: s["ranked_suspensions"]={}
	s.ranked_suspensions[actor]=until
	# The other party was never booked for play: their original search
	# window remains intact. Do not write a loss, practice or duel history.
	return {"actor":actor,"until":until,"delta":_rating_from_state(s,person)-old}

static func queue_pool(c: Dictionary,mode: String = "RIFLE") -> Array:
	if not mode in MODES: return []
	return queue_snapshot(c)[mode]

static func opponents(c: Dictionary, count: int, seed_value: int, mode: String = "RIFLE") -> Array:
	if count<=0 or not mode in MODES: return []
	var pool := queue_pool(c,mode)
	var candidates: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var aim_state := state(c)
	var target := int(aim_state["elo"])
	var own_power := power(c, mode)
	for p in pool:
		var id := str(p["id"])
		# Stable availability for the current hour prevents endless search rerolls
		# from forcing an elite professional into the queue.
		candidates.append({"id": id, "distance": absf(float(_rating_from_state(aim_state,p) - target)) + absf(power(p, mode) - own_power) * 3.0 + rng.randf_range(0.0, 180.0)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["distance"]) < float(b["distance"]))
	var ids: Array = []
	for row in candidates:
		var id := str(row["id"])
		if not Moderation.banned(c, id):
			ids.append(id)
		if ids.size() >= count:
			break
	return ids

# The bucket holds only immutable slot numbers from one physical roster.
# Merge last poll's waiters at their original positions; a carried arrival
# can also be due this minute. Do not iterate in hash or deadline order.
static func _poll_rows(roster: Array,dispatch: Variant,waiting: Dictionary,offset: int,prepared: Variant=null) -> Array:
	var slots: Array=prepared if prepared is Array else dispatch.aim.due.get(offset,[])
	if not waiting.is_empty():
		slots=slots.duplicate()
		for id in waiting:
			var position:=int(dispatch.slot_of.get(id,-1))
			if position<0: continue
			var insertion:=slots.bsearch(position)
			if insertion==slots.size() or slots[insertion]!=position:
				slots.insert(insertion,position)
	var rows: Array=[]
	for slot in slots: rows.append(roster[slot])
	return rows

# Both searches read the same rolling supply. A new arrival is checked once;
# only genuinely waiting entrants may carry over into a later poll. Recheck
# their original expiry, interest, suspension and physical calendar every time.
# Busy people never join retroactively merely because they became free.
static func _scan_arrivals(c: Dictionary,s: Dictionary,day: int,minute: int,previous: int,excluded: Array,pool: Array,entered: Dictionary,autonomous: bool,tree: SceneTree=null,candidates: Variant=null, dispatch: Variant = null) -> void:
	var now := (day-1)*1440+minute
	var waiting: Dictionary=s.npc_waiting if previous>=0 else {}
	# Fast path for a regular poll: the clock and salt are common to the
	# whole cohort. Only newly due IDs and carry-overs need full life checks.
	var hour_start:=now-posmod(now,60)
	var salt:="aim-minute/%d"%floori(float(minute)/60.0)
	var reserve:=NPC_DUEL_RESERVE if autonomous else Activity.AIM_RESERVE
	var deadline: int=Time.get_ticks_usec()+4000 if dispatch==null else dispatch.frame.scan_deadline()
	var roster: Array=candidates if candidates is Array else c.get("faceit_players",[])
	var pre_career := bool(c.get("_world_generation_active",false))
	# Use the clock index only for adjacent polls. At :00, waiters and
	# :58/:59 of the indexed previous hour retain their original windows.
	# Jumps, date/roster changes and UI requests keep the broad lookup.
	var adjacent: bool=dispatch!=null and (tree!=null or pre_career) and autonomous and candidates==null and previous>=0 and now-previous==RANKED_POLL_MINUTES and minute%RANKED_POLL_MINUTES==0 and dispatch.prepare(c)
	var regular: bool=adjacent and previous>=hour_start
	var grouped: bool=regular and dispatch.aim.hour==hour_start
	var world_seed:=str(c.get("world_seed","")) if adjacent else ""
	# The ordered group only knows when to check each slot. Reuse its
	# exact arrival-minute roll only for the same identity/date/salt.
	# A rewind or detached career goes through the original formula.
	var same_roll_source: bool=grouped and dispatch.aim.roll_day==day and dispatch.aim.roll_salt==salt and dispatch.aim.roll_seed==world_seed
	var available_rolls: Dictionary=dispatch.aim.minute_rolls if same_roll_source and dispatch.aim.roll_poll==previous else {}
	# Manual MAX advances by just one poll. Build on that first scan too,
	# then reuse only the ordered slot numbers for the same absolute hour.
	var building: bool=adjacent and not grouped
	var prepared_minutes: Dictionary={}
	var prepared: Dictionary={}
	if building and dispatch.aim.rolls!=null:
		prepared=dispatch.aim.rolls.at(day,minute)
		prepared_minutes=prepared.get("aim",{})
	var wrapped: bool=adjacent and now==hour_start and dispatch.aim.hour==hour_start-60
	var tail: Dictionary={}
	if wrapped:
		for position in dispatch.aim.due.get(60,[]): tail[roster[position]["id"]]=true
	var version: int=int(dispatch.revision) if building else -1
	var buckets: Dictionary={}
	var minute_rolls: Dictionary={}
	var slot: int=-1
	# On a normal hour change, only :58/:59 from the previous hour,
	# :00 now and current waiters can have a live invitation. Without
	# the previous index keep the complete scan, including after a jump.
	var indexed: bool=building and (regular or wrapped) and prepared.get("poll_minutes")==RANKED_POLL_MINUTES and prepared.get("ids")==dispatch.aim.ids and prepared_minutes.size()==roster.size()
	if indexed:
		buckets=prepared["due"]
		minute_rolls=prepared_minutes
		var carry_ids:=waiting
		if wrapped and not tail.is_empty():
			carry_ids=waiting.duplicate()
			carry_ids.merge(tail)
		roster=_poll_rows(roster,dispatch,carry_ids,0,buckets.get(now-hour_start,[]))
	if grouped:
		roster=_poll_rows(roster,dispatch,waiting,now-hour_start)
		if roster.is_empty():
			if same_roll_source: dispatch.aim.roll_poll=now
			return
	var rooms: Dictionary=dispatch.room_snapshot(c) if dispatch is Object and dispatch.has_method("room_snapshot") else {}
	var busy := Activity.faceit_busy_index(c,rooms.get("owners"))
	for id in excluded: busy[Accounts.owner_id(str(id))]=true
	busy["you"]=true
	# Carry-overs and hour boundaries retain the original two-window path.
	var native:=grouped and regular and SimBatch.enabled and SimBatch.clock_batches and reserve<=Activity.CUP_FACEIT_RESERVE and not pre_career
	var answers:=PackedFloat64Array()
	var first:=0
	var inputs: SharedQueue._ScanInputs=null
	for pos in roster.size():
		var p: Variant=roster[pos]
		if tree!=null and Time.get_ticks_usec()>=deadline:
			answers.clear()
			inputs=null
			await tree.process_frame
			deadline=Time.get_ticks_usec()+4000 if dispatch==null else dispatch.frame.scan_deadline()
		var id := str(p.get("id",""))
		var carry:=waiting.has(id)
		var arrival:=int(available_rolls.get(id,-1)) if grouped else -1
		if indexed:
			arrival=int(prepared_minutes[id])
		elif building:
			# Learn the deterministic due slot on the first normal scan.
			# Include waiters too: they can leave before their own arrival.
			slot+=1
			arrival=int(prepared_minutes.get(id,-1))
			if arrival<0: arrival=Activity.life_roll(p,day,salt,60)
			minute_rolls[id]=arrival
			var poll:=arrival+posmod(-arrival,RANKED_POLL_MINUTES)
			if not buckets.has(poll): buckets[poll]=[]
			buckets[poll].append(slot)
		if pre_career and not _present_in_prehistory(p): continue
		if not grouped and not carry and previous>=hour_start:
			if previous==now: continue
			var due:=hour_start+(arrival if building else Activity.life_roll(p,day,salt,60))
			if due<=previous or due>now: continue
		if id.is_empty() or busy.has(id) or p.has("retired_day") or Accounts.owner_id(id)!=id: continue
		# Other owners have no prior invitation after the last poll. Only a
		# zero-minute roll in this hour can yield a fresh arrival now.
		if wrapped and not carry and not tail.has(id):
			if arrival<0: arrival=Activity.life_roll(p,day,salt,60)
			if arrival!=0: continue
		if native and not carry:
			if pos>=first+answers.size():
				first=pos
				if inputs==null: inputs=SharedQueue._scan_inputs(c,day,minute,false)
				var last:=mini(first+64,roster.size())
				if not inputs.guards.is_empty():
					var clubs: Variant=c.get("club_market",{}).get("clubs",{})
					answers=SimBatch.run(roster,[SimBatch.DUELS,day,minute,inputs.guards,first,last,busy,waiting,previous,clubs])
				if answers.size()!=last-first:
					answers.clear()
					native=false
			if native and answers[pos-first]!=-1 and not p.is_read_only() and p.get("condition") is Dictionary and not p.condition.is_read_only():
				var encoded:=int(answers[pos-first])
				if encoded!=0 and _restricted_until(s,id)<=now and not Moderation.banned(c,id,day):
					if encoded<0 and not Activity.can_train_aim(c,p,day,minute,busy,reserve): continue
					pool.append(p)
					entered[id]=-encoded-2 if encoded<0 else encoded-1
					busy[id]=true
				continue
		var window:=_arrival(c,p,now,-1 if carry else previous,arrival)
		if window.y<=now or _restricted_until(s,id)>now or int(p.get("npc_activity",{}).get("until",0))>now: continue
		if Moderation.banned(c,id,day) or not Activity.can_train_aim(c,p,day,minute,busy,reserve): continue
		pool.append(p)
		entered[id]=window.x
		busy[id]=true
	if building and dispatch.prepare(c) and version==dispatch.revision:
		dispatch.aim.due=buckets
		dispatch.aim.hour=hour_start
		dispatch.aim.minute_rolls=minute_rolls
		dispatch.aim.roll_day=day
		dispatch.aim.roll_salt=salt
		dispatch.aim.roll_seed=world_seed
		dispatch.aim.roll_poll=now
	elif same_roll_source and dispatch.aim.hour==hour_start and dispatch.aim.roll_day==day and dispatch.aim.roll_salt==salt and dispatch.aim.roll_seed==world_seed:
		dispatch.aim.roll_poll=now

static func _present_in_prehistory(p: Variant) -> bool:
	return not p is Dictionary or not bool(p.get("cs2_media_live_debut_v1",false))
