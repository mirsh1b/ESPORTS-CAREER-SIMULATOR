extends "res://scripts/faceit_world/common.gd"

const Matchmaking = preload("res://scripts/faceit_world/matchmaking.gd")

static func open_npc_parties(career: Dictionary) -> Array:
	var day := int(career.get("day",1))
	var minute := int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))
	var live := {}
	for id in live_ids(career): live[id]=true
	var blocked := {}
	var lfg_locked := LFG.locked(career)
	for id in Queue.reserved(career): lfg_locked[Accounts.owner_id(str(id))]=true
	# Resolve social state once for this synchronous query, not for each NPC.
	for id in Rules.social(career)["blocked"]: blocked[id]=true
	var candidates: Array = []
	for p in career.get("faceit_players",[]):
		var member := str(p["id"])
		if not live.has(member) and not lfg_locked.has(Accounts.owner_id(member)) and not blocked.has(member) and not blocked.has(Accounts.owner_id(member)) and not Moderation.banned(career,member,day) and not potential_account_buyer(p) and Activity.can_play(career,p,day,minute):
			candidates.append(p)
	return NPCParties.form(candidates,day,minute,career).map(func(group: Array) -> Array: return NPCParties.ids(group))

# Controller admission: the same search becomes an ordinary group in the
# dispatcher. Only validation and eventual result delivery know its controller.
static func registered_ranked_group(career: Dictionary, day: int, minute: int, by_id: Dictionary, busy: Dictionary) -> Array:
	var human: Dictionary=Queue.state(career)["human"]
	var now := Queue.stamp(day,minute)
	var since := int(human.get("since",now))
	if human.get("phase","")!="SEARCHING" or now<since or now-since>=Queue.MAX_WAIT_MINUTES: return []
	if not Accounts.signed_in(career) or Moderation.banned(career,"you",day) or Injuries.blocked(career,day) or Queue.cooldown_remaining(career,"you",now)>0: return []
	var party: Array=human.get("party",[])
	if not Rules.queue_party_reason(career,party).is_empty(): return []
	var group: Array=[player_profile(career)]
	var owners := {"you":true}
	for raw in party:
		var id := str(raw)
		var owner := Accounts.owner_id(id)
		var person: Dictionary=by_id.get(owner,{})
		if owners.has(owner) or busy.has(owner) or person.is_empty() or Moderation.banned(career,owner,day) or Moderation.banned(career,id,day) or Queue.cooldown_remaining(career,id,now)>0 or not Activity.can_play(career,person,day,minute): return []
		if Activity.aim_busy(person,day,minute) or Generations.retired(career,owner): return []
		var selected := profile(career,id)
		if selected.is_empty() or DarknetDuo.loan(selected): return []
		owners[owner]=true
		group.append(selected)
	return group

# A single assembly attempt, used by all live controller types and the
# historical fallback. Selection never prioritizes the interactive account.
static func ranked_blocked(career: Dictionary, person: Dictionary) -> bool:
	var id := str(person["id"])
	return id!="you" and (Rules.is_blocked(career,id) or Rules.is_blocked(career,Accounts.owner_id(id)))

# A failed random party roll is not proof that a lobby is impossible.
# Pack complete registered groups into the two five-slot sides. At most 36
# capacity states are retained per group. No unqueued person is introduced.
static func ranked_pack_registered(career: Dictionary, fixed: Array, pool: Array, picked: Array, paid_groups: Array, explicit_groups: Array, entries: Dictionary, now: int, rng: RandomNumberGenerator, wide: bool) -> Dictionary:
	var locked := LFG.locked(career)
	var occupied := Matchmaking.explicit_ranked_owners([fixed])
	var present: Dictionary={}
	for person in pool:
		present[str(person["id"])]=person
	for group in paid_groups:
		for person in group:
			present[str(person["id"])]=person
			locked[Accounts.owner_id(str(person["id"]))]=true
	for group in explicit_groups:
		if group.size()>1:
			for person in group: locked[Accounts.owner_id(str(person["id"]))]=true
	var explicit_owners := Matchmaking.explicit_ranked_owners(explicit_groups)
	var lfg_groups := LFG.ready_groups(career,pool,now).filter(func(group):
		return not group.any(func(person): return explicit_owners.has(Accounts.owner_id(str(person["id"])))))
	var groups: Array=[]
	var assigned: Dictionary={}
	for group in explicit_groups+paid_groups+lfg_groups:
		if group.size()<2 or group.size()>5: continue
		var members: Array=[]
		var owners: Dictionary={}
		for person in group:
			var id := str(person["id"])
			var owner := Accounts.owner_id(id)
			if not present.has(id) or occupied.has(owner) or assigned.has(owner) or owners.has(owner): break
			members.append(present[id])
			owners[owner]=true
		if members.size()!=group.size(): continue
		groups.append(members)
		assigned.merge(owners)
	groups.sort_custom(func(a: Array,b: Array) -> bool:
		var sa := Queue.group_since(entries,a,now)
		var sb := Queue.group_since(entries,b,now)
		if sa!=sb: return sa<sb
		var ka := ",".join(PackedStringArray(NPCParties.ids(a)))
		var kb := ",".join(PackedStringArray(NPCParties.ids(b)))
		var pa := RankedPolicy.priority_key(ka,now)
		var pb := RankedPolicy.priority_key(kb,now)
		return ka<kb if pa==pb else pa<pb)
	var solos := pool.filter(func(person):
		var owner := Accounts.owner_id(str(person["id"]))
		return not occupied.has(owner) and not locked.has(owner) and not assigned.has(owner))
	var states: Dictionary={Vector2i(fixed.size(),0):{"a":[],"b":[]}}
	for group in groups:
		var next := states.duplicate()
		for raw_key in states:
			var key: Vector2i=raw_key
			var plan: Dictionary=states[key]
			for side in range(2):
				var target := key+Vector2i(group.size(),0) if side==0 else key+Vector2i(0,group.size())
				if target.x>5 or target.y>5 or next.has(target): continue
				var a: Array=plan["a"].duplicate()
				var b: Array=plan["b"].duplicate()
				if side==0: a.append(group)
				else: b.append(group)
				next[target]={"a":a,"b":b}
		states=next
	var viable: Array=[]
	var smallest := 11
	for raw_key in states:
		var key: Vector2i=raw_key
		var count := key.x+key.y
		var remaining := 10-count
		if remaining<picked.size() or remaining>solos.size()+picked.size(): continue
		if count<smallest:
			smallest=count
			viable.clear()
		if count==smallest: viable.append(key)
	if viable.is_empty(): return {}
	var best: Dictionary=states[viable[rng.randi_range(0,viable.size()-1)]]
	var a: Array=fixed.duplicate()
	var b: Array=[]
	var marks: Array=[]
	if fixed.size()>1: marks.append(NPCParties.ids(fixed))
	for group in best["a"]:
		a.append_array(group)
		marks.append(NPCParties.ids(group))
	for group in best["b"]:
		b.append_array(group)
		marks.append(NPCParties.ids(group))
	var selected := picked.duplicate()
	var waiting := func(id: String) -> int: return Queue.waiting_in(entries,id,now)
	var chosen: Array=a+b+selected
	var no_rivals:=chosen.size()<9 and RankedPolicy.has_no_rival_inputs(solos,chosen)
	while a.size()+b.size()+selected.size()<10:
		if solos.is_empty(): return {}
		var choice:=RankedPolicy.pick_index(solos,rng,waiting,chosen,no_rivals)
		selected.append(solos.pop_at(choice))
		chosen.append(selected.back())
	var teams := RankedPolicy.partition(a,b,selected,rng,wide)
	if teams.is_empty(): return {}
	return {"ours":teams[0],"theirs":teams[1],"party_groups":marks}

static func ranked_assemble_viable(career: Dictionary, fixed: Array, pool: Array, picked: Array, paid_groups: Array, explicit_groups: Array, entries: Dictionary, day: int, minute: int, rng: RandomNumberGenerator, wide: bool) -> Dictionary:
	if fixed.is_empty() or fixed.size()>5 or pool.size()+paid_groups.size()*2+picked.size()<10-fixed.size(): return {}
	# Only the working pool and picked rows are consumed. assemble_ranked
	# reads its candidate source through filter() before the first take().
	var assembled := Matchmaking.assemble_ranked(career,fixed,pool.duplicate(),picked.duplicate(),pool,day,minute,rng,wide,true,paid_groups,explicit_groups,entries)
	if not assembled.is_empty(): return assembled
	var now := Queue.stamp(day,minute)
	assembled=ranked_pack_registered(career,fixed,pool,picked,paid_groups,explicit_groups,entries,now,rng,wide)
	# Optional rare accounts cannot make an otherwise valid room impossible.
	if assembled.is_empty() and not picked.is_empty():
		assembled=ranked_pack_registered(career,fixed,pool,[],paid_groups,explicit_groups,entries,now,rng,wide)
	return assembled

static func ranked_attempt(career: Dictionary, search: Dictionary, candidates: Array, duo_loans: Array, rare: Array, day: int, minute: int, rng: RandomNumberGenerator, explicit_groups: Array = [], entry_view: Variant = null, allow_rare: bool = true, diagnostics: Dictionary = {}, live_band: LiveBand.AnchorIndex = null) -> Dictionary:
	var now := Queue.stamp(day,minute)
	var fixed: Array=search["fixed"]
	var center := average(fixed)
	var radius := RankedPolicy.radius_at(center,int(search["since"]),now)
	if radius<0: return {}
	var paid_groups: Array=[]
	var blocked_by_anchor := fixed.any(func(person): return str(person["id"])=="you")
	var minimum_slots := 0 if blocked_by_anchor else 10-fixed.size()
	var pool: Array
	if live_band!=null and fixed.size()==1 and not blocked_by_anchor and explicit_groups.is_empty() and duo_loans.is_empty() and entry_view is Dictionary and live_band.covers(candidates,entry_view,now,fixed[0]):
		pool=live_band.pool(fixed[0],radius,minimum_slots)
	else:
		pool=Matchmaking.ranked_candidate_pool(career,candidates,duo_loans,fixed,center,radius,now,paid_groups,explicit_groups,entry_view,minimum_slots)
	# A block is a pre-existing incompatibility between two accounts, not a
	# priority. Filter it before assembly whenever the anchor makes it known.
	if blocked_by_anchor:
		pool=pool.filter(func(person): return not ranked_blocked(career,person))
		paid_groups=paid_groups.filter(func(group): return not group.any(func(person): return ranked_blocked(career,person)))
		if allow_rare: rare=rare.filter(func(person): return not ranked_blocked(career,person))
	if pool.size()+paid_groups.size()*2<10-fixed.size(): return {}
	var entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
	var picked: Array=[]
	if allow_rare:
		var eligible := Queue.compatible_pool(entries,rare,center,mini(radius,ACCOUNT_BUYER_MAX_GAP),now)
		if rare_account_buyer_roll(rng) and not eligible.is_empty():
			picked.append(eligible[rng.randi_range(0,eligible.size()-1)])
	if not diagnostics.is_empty(): diagnostics["viable_count"]=true
	var assembled := ranked_assemble_viable(career,fixed,pool,picked,paid_groups,explicit_groups,entries,day,minute,rng,radius>=400)
	if assembled.is_empty(): return {}
	# A blocked candidate must not prevent a valid unrelated NPC room.
	# Retry only without the incompatible controller group, never to give
	# that controller a better composition or a second invitation roll.
	var selected: Array=assembled["ours"]+assembled["theirs"]
	if selected.any(func(person): return str(person["id"])=="you") and selected.any(func(person): return ranked_blocked(career,person)):
		if blocked_by_anchor: return {}
		var controller_groups := explicit_groups.filter(func(group): return group.any(func(person): return str(person["id"])=="you"))
		var omitted := Matchmaking.explicit_ranked_owners(controller_groups)
		omitted["you"]=true
		var retry_pool := pool.filter(func(person): return not omitted.has(Accounts.owner_id(str(person["id"]))))
		assembled=ranked_assemble_viable(career,fixed,retry_pool,picked,paid_groups,explicit_groups,entries,day,minute,rng,radius>=400)
		if assembled.is_empty(): return {}
	assembled["radius"]=radius
	assembled["center"]=center
	return assembled

# Rotate the already selected teams for the interactive UI. No selection,
# reroll, extra player or Elo exception is performed at this boundary.
static func dispatched_player_lobby(career: Dictionary, assembled: Dictionary, day: int, now: int) -> Dictionary:
	var ours: Array=assembled["ours"]
	var theirs: Array=assembled["theirs"]
	if not ours.any(func(person): return str(person["id"])=="you"):
		var swap := ours
		ours=theirs
		theirs=swap
	# All interactive result consumers use scoreboard[0] for the human.
	# Preserve the chosen teams/party groups; only normalize presentation order.
	ours=ours.duplicate()
	var human_index := ours.find_custom(func(person): return str(person["id"])=="you")
	if human_index<0: return {}
	if human_index>0:
		ours.push_front(ours.pop_at(human_index))
	var human: Dictionary=Queue.state(career)["human"]
	var party: Array=human.get("party",[])
	var ranks := {}
	var table := account_ladder(career)
	for i in range(table.size()): ranks[table[i]["id"]]=i+1
	for person in ours+theirs:
		if not ranks.has(person["id"]): return {}
	var a := average(ours)
	var b := average(theirs)
	var mixed := Rules.mixed_party(career,party)
	var lobby := {"ranked_grief_v1":true,"grief_day":day,"ours":_snapshot(ours,ranks,career),"theirs":_snapshot(theirs,ranks,career),"our_avg":a,"enemy_avg":b,"gain":reward(a,b,true,mixed),"loss":reward(a,b,false,mixed),"mixed_party":mixed,"map":"MIRAGE","server":"EU CENTRAL","wide":int(assembled["radius"])>=400,"search_range":assembled["radius"],"search_center":assembled["center"],"search_wait_minutes":now-int(human.get("since",now)),"party_ids":party.duplicate(),"party_groups":assembled["party_groups"],"queue_accepted":9}
	MatchIdentity.freeze(career,lobby,ours,theirs)
	if not Accounts.matches_session(career,lobby) or not matches_npc_sessions(career,lobby): return {}
	Accounts.freeze_alt_motives(career,lobby,day,[ours,theirs])
	return lobby

# UI and planner consume only the offer already selected by the dispatcher.
# No second pass, private pool, random roll or reservation for a preferred user.
static func search_shared(career: Dictionary, _party: Array, map_name: String, _seed_value: int, _radius: int, _extra_excluded: Array = [], diagnostics: Variant = null) -> Dictionary:
	if diagnostics is Dictionary:
		diagnostics["queued"]=Queue.count(career)
		var human: Dictionary=Queue.state(career)["human"]
		var measured: Dictionary=human.get("diagnostics",{})
		if int(measured.get("stamp",-1))==int(diagnostics.get("stamp",-2)) and int(measured.get("radius",-1))==int(diagnostics.get("radius",-2)) and int(measured.get("queued",-1))==Queue.count(career):
			diagnostics["compatible"]=int(measured.get("compatible",-1))
	var lobby := Queue.take_offer(career)
	if not lobby.is_empty(): lobby["map"]=map_name
	return lobby

static func claim_shared(career: Dictionary, lobby: Dictionary) -> void:
	Queue.consume(career,lobby)
	var day := int(career.get("day",1))
	var minute := int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))
	for player in lobby.get("ours",[])+lobby.get("theirs",[]):
		if str(player["id"])!="you":
			Activity.recover_break(Accounts.owner(career,str(player["id"])),day,minute)
