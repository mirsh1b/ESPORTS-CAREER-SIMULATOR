extends "res://scripts/faceit_world/common.gd"

const Population = preload("res://scripts/faceit_world/population.gd")

# Shared lobby assembly for queued human, planner and LIVE anchors. A fixed
# party is simply an accepted party; no special selection weight for "you".
# Shared autonomous anchors: actual queued owners, complete LFG/paid pairs,
# oldest group first. A group has the age of its youngest member. Neither
# rating nor a lifestyle label can jump the line.
static func explicit_ranked_owners(groups: Array) -> Dictionary:
	var owners := {}
	for group in groups:
		for person in group: owners[Accounts.owner_id(str(person["id"]))]=true
	return owners

static func ranked_paid_pairs(career: Dictionary,candidates: Array,duo_loans: Array,now: int,explicit_owners: Dictionary = {}) -> Array:
	if duo_loans.is_empty(): return []
	var entries:=Queue.entries_of(career)
	var locked:=LFG.locked(career)
	var result: Array=[]
	var used_owners: Dictionary={}
	for group in DarknetDuo.pairs(duo_loans+candidates):
		var valid:=true
		var owners: Dictionary={}
		for p in group:
			var owner:=Accounts.owner_id(str(p["id"]))
			var row: Dictionary=entries.get(owner,Queue._EMPTY_ENTRY)
			if owner.is_empty() or owners.has(owner) or used_owners.has(owner) or explicit_owners.has(owner) or locked.has(owner) or row.is_empty() or int(row.get("since",now+1))>now or int(row.get("until",0))<=now:
				valid=false
				break
			owners[owner]=true
		if valid:
			result.append(group)
			used_owners.merge(owners)
	result.sort_custom(func(a,b):
		var sa:=Queue.group_since(entries,a,now)
		var sb:=Queue.group_since(entries,b,now)
		return sa<sb if sa!=sb else str(a[0]["id"])<str(b[0]["id"]))
	return result

static func ranked_anchors(career: Dictionary, candidates: Array, duo_loans: Array, now: int, explicit_groups: Array = [], entry_view: Variant = null) -> Array:
	var entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
	var locked := LFG.locked(career)
	var ready: Dictionary = {}
	var explicit_owners := explicit_ranked_owners(explicit_groups)
	var paid_pairs:=ranked_paid_pairs(career,candidates,duo_loans,now,explicit_owners)
	var paid_owners: Dictionary = {}
	for group in paid_pairs:
		for p in group: paid_owners[Accounts.owner_id(str(p["id"]))]=true
	for group in LFG.ready_groups(career,candidates,now):
		if group.any(func(p):
			var owner := Accounts.owner_id(str(p["id"]))
			return paid_owners.has(owner) or explicit_owners.has(owner)): continue
		for p in group: ready[str(p["id"])]=group
	var fixed_groups: Array = paid_pairs+explicit_groups
	for p in candidates:
		var id := str(p["id"])
		var owner := Accounts.owner_id(id)
		if paid_owners.has(owner) or explicit_owners.has(owner): continue
		if ready.has(id):
			var group: Array = ready[id]
			if str(group[0]["id"])==id: fixed_groups.append(group)
		elif not locked.has(owner):
			fixed_groups.append([p])
	var out: Array = []
	for group in fixed_groups:
		# A solo anchor already has its canonical key. No member array,
		# uniqueness scan or sort is needed for this common case.
		if group.size()==1:
			var owner:=Accounts.owner_id(str(group[0]["id"]))
			var row: Dictionary=entries.get(owner,Queue._EMPTY_ENTRY)
			if row.is_empty() or int(row.get("until",0))<=now: continue
			var joined:=int(row.get("since",now+1))
			if joined>now: continue
			out.append({"fixed":group,"since":maxi(-2147483648,joined),"key":owner,"priority":RankedPolicy.priority_key(owner,now)})
			continue
		var valid := true
		var ids: Array[String] = []
		# Same youngest-member rule as Queue.group_since. Each owner and
		# queue row is already resolved here to validate the assignment.
		var since := -2147483648
		for p in group:
			var owner := Accounts.owner_id(str(p["id"]))
			var row: Dictionary = entries.get(owner,Queue._EMPTY_ENTRY)
			if row.is_empty() or int(row.get("until",0))<=now:
				valid=false
				break
			var joined := int(row.get("since",now+1))
			if joined>now or owner in ids:
				valid=false
				break
			ids.append(owner)
			since=maxi(since,joined)
		if not valid: continue
		if ids.is_empty(): since=now
		ids.sort()
		var key:=",".join(PackedStringArray(ids))
		out.append({"fixed":group,"since":since,"key":key,"priority":RankedPolicy.priority_key(key,now)})
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if int(a["since"])!=int(b["since"]): return int(a["since"])<int(b["since"])
		if int(a["priority"])!=int(b["priority"]): return int(a["priority"])<int(b["priority"])
		return str(a["key"])<str(b["key"]))
	return out

# Do not split a ready paid pair to fill an unrelated lobby. Registered LFG
# groups are protected separately by assemble_ranked and Queue.invite.
static func ranked_candidate_pool(career: Dictionary, candidates: Array, duo_loans: Array, fixed: Array, center: float, radius: int, now: int, compatible_paid: Array=[], explicit_groups: Array=[], entry_view: Variant=null, minimum_slots: int=0) -> Array:
	var paid_pairs:=ranked_paid_pairs(career,candidates,duo_loans,now,explicit_ranked_owners(explicit_groups)) if not duo_loans.is_empty() else []
	var protected: Dictionary = {}
	var entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
	compatible_paid.clear()
	for group in paid_pairs:
		for p in group: protected[Accounts.owner_id(str(p["id"]))]=true
		if group.any(func(p):return p in fixed): continue
		if Queue.compatible_pool(entries,group,center,radius,now).size()==2:
			compatible_paid.append(group)
	# One ordered filter, not an intermediate array per anchor. Keep the
	# canonical sort (including tied Elo) before any party or seeded pick.
	var has_protected:=not protected.is_empty()
	var pool: Array=[]
	if SimBatch.enabled and not has_protected and candidates.size()>=10:
		var slots:=SimBatch.run(candidates,[SimBatch.MATCH,entries,fixed,center,radius,now,minimum_slots])
		if not slots.is_empty() and slots[0]==slots.size()-1:
			for i in range(1,slots.size()): pool.append(candidates[int(slots[i])])
			return pool
	for p in candidates:
		# Reject out-of-range candidates before account resolution and deep
		# profile equality. Keep the two-sided policy and original tie order.
		if absf(float(p["elo"])-center)>radius: continue
		if p in fixed or (has_protected and protected.has(Accounts.owner_id(str(p["id"])))): continue
		if Queue.compatible_candidate(entries,p,center,radius,now): pool.append(p)
	# A failed attempt cannot use a rare substitution as the tenth player.
	# Skip only the sort for a provably short pool. Keep full, ordered lists
	# for diagnostics and controller block checks, including old-save repairs.
	if pool.size()+2*compatible_paid.size()<minimum_slots: return pool
	RankedPolicy.order_candidates(pool,center)
	return pool

static func assemble_ranked(career: Dictionary, fixed: Array, pool: Array, picked: Array, candidates: Array, day: int, minute: int, rng: RandomNumberGenerator, wide: bool, queued_only: bool, paid_groups: Array=[], explicit_groups: Array=[], entry_view: Variant=null) -> Dictionary:
	if fixed.is_empty() or fixed.size()>5 or pool.size()+picked.size()+paid_groups.size()*2<10-fixed.size(): return {}
	# Use another whole paid pair only when ordinary candidates cannot fill
	# the room. Keep every pair on one side and never synthesize solo slots.
	var paid_allies: Array=[]
	var paid_enemies: Array=[]
	var paid_marks: Array=[]
	for group in paid_groups:
		if pool.size()+picked.size()+paid_allies.size()+paid_enemies.size()>=10-fixed.size(): break
		if group.size()!=2: continue
		if fixed.size()+paid_allies.size()+2<=5:
			paid_allies.append_array(group)
		elif paid_enemies.size()+2<=5:
			paid_enemies.append_array(group)
		else: break
		paid_marks.append(NPCParties.ids(group))
	var paid_count:=paid_allies.size()+paid_enemies.size()
	if pool.size()+picked.size()+paid_count<10-fixed.size(): return {}
	# Registered LFG duos are indivisible. Other NPC friend groups retain
	# their existing selection logic. Never silently fill with half a duo.
	var locked:=LFG.locked(career) if queued_only else {}
	var registered:=LFG.ready_groups(career,pool,Queue.stamp(day,minute)) if queued_only else []
	var explicit_owners := explicit_ranked_owners(explicit_groups)
	if not registered.is_empty() and not explicit_owners.is_empty():
		registered=registered.filter(func(group):
			return not group.any(func(person): return explicit_owners.has(Accounts.owner_id(str(person["id"])))))
	for group in explicit_groups:
		if group.size()>1:
			registered.append(group)
			for person in group: locked[Accounts.owner_id(str(person["id"]))]=true
	# Freeze the same candidate sequence before take() mutates pool.
	# form() is a read-only deterministic proposal builder; only evaluate it
	# if a party roll actually needs a non-LFG group. No RNG draw is moved.
	var group_candidates:=candidates
	if not locked.is_empty() or not explicit_owners.is_empty():
		group_candidates=candidates.filter(func(p):
			var owner := Accounts.owner_id(str(p["id"]))
			return not locked.has(owner) and not explicit_owners.has(owner))
	elif is_same(pool,candidates):
		group_candidates=candidates.duplicate()
	var groups: Array = []
	var groups_prepared := false
	var enemy_group: Array = []
	var ally_group: Array = []
	if rng.randf() < 0.75:
		var slots := mini(5-paid_enemies.size(),10-fixed.size()-picked.size()-paid_count)
		enemy_group = NPCParties.take(registered,pool,slots,rng)
		if enemy_group.is_empty() and slots>=2:
			groups=NPCParties.form(group_candidates,day,minute,career)
			groups_prepared=true
			enemy_group=NPCParties.take(groups,pool,slots,rng)
	if rng.randf() < 0.65:
		var slots := mini(5-fixed.size()-paid_allies.size(),10-fixed.size()-picked.size()-paid_count-enemy_group.size())
		ally_group = NPCParties.take(registered,pool,slots,rng)
		if ally_group.is_empty() and slots>=2:
			if not groups_prepared: groups=NPCParties.form(group_candidates,day,minute,career)
			ally_group=NPCParties.take(groups,pool,slots,rng)
	if not locked.is_empty():
		pool=pool.filter(func(p): return not locked.has(Accounts.owner_id(str(p["id"]))))
	if pool.size()+picked.size()+paid_count+ally_group.size()+enemy_group.size()<10-fixed.size(): return {}
	var party_groups: Array = []
	if fixed.size()>1:
		party_groups.append(NPCParties.ids(fixed))
	party_groups.append_array(paid_marks)
	for group in [ally_group,enemy_group]:
		if not group.is_empty():
			party_groups.append(NPCParties.ids(group))
	var waiting := Callable()
	if queued_only:
		var now := Queue.stamp(day,minute)
		var waiting_entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
		if SimBatch.enabled and native_assembly:
			var assembled:=SimBatch.assemble(pool,waiting_entries,now,fixed+paid_allies+ally_group,paid_enemies+enemy_group,picked,rng,wide)
			if not assembled.is_empty():
				return {"ours":assembled[0],"theirs":assembled[1],"party_groups":party_groups}
		waiting = func(id: String) -> int: return Queue.waiting_in(waiting_entries,id,now)
	# pick_index reads but never mutates its selected list. Preserve the
	# exact concatenation order without rebuilding the same prefix each draw.
	var slots_left:=10-fixed.size()-picked.size()-paid_count-ally_group.size()-enemy_group.size()
	if slots_left>0:
		# Native assembly only reads the pool. Detach just before script
		# selection removes candidates, unless the filter already did so.
		if locked.is_empty(): pool=pool.duplicate()
		var chosen: Array=fixed+paid_allies+paid_enemies+ally_group+enemy_group+picked
		# Nothing writes a candidate here; waiting only reads the queue. An
		# empty rivalry graph stays empty as rows move into this selection.
		var no_rivals:=slots_left>1 and RankedPolicy.has_no_rival_inputs(pool,chosen)
		for i in range(slots_left):
			var choice:=RankedPolicy.pick_index(pool,rng,waiting,chosen,no_rivals)
			picked.append(pool.pop_at(choice))
			chosen.append(picked.back())
	var teams := RankedPolicy.partition(fixed+paid_allies+ally_group,paid_enemies+enemy_group,picked,rng,wide,22.0 if queued_only else 35.0)
	if teams.is_empty(): return {}
	return {"ours":teams[0],"theirs":teams[1],"party_groups":party_groups}

static func make_lobby(career: Dictionary, party: Array, map_name: String, seed_value: int = -1, search_range: int = -1, queued_only: bool = false, extra_excluded: Array = [], diagnostics: Variant = null) -> Dictionary:
	Population.ensure_world(career)
	if not Accounts.has_account(career) or Injuries.blocked(career,int(career.get("day",1))) or Moderation.banned(career, "you") or not Rules.queue_party_reason(career,party).is_empty():
		return {}
	var live := {}
	for id in live_ids(career)+extra_excluded+Queue.reserved(career): live[Accounts.owner_id(str(id))]=true
	for id in party:
		if Injuries.blocked(Accounts.owner(career,str(id)),int(career.get("day",1))) or Generations.retired(career, str(id)) or live.has(id) or live.has(Accounts.owner_id(str(id))) or Moderation.banned(career, str(id)) or (search_range >= 0 and not Rules.available(career,str(id),int(career.get("day",1)),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60)))):
			return {}
	var hour := Rules.queue_hour(career)
	var day := int(career.get("day", 1))
	var minute := int(career.get("calendar",{}).get("minute",hour*60))
	if queued_only:
		Queue.refresh(career,day,minute,live.keys(),party)
		# Distinct owners are a necessary lower bound for a real 5v5.
		# No full account ladder, role partition or random offer is useful
		# until at least this many actual queue entries exist.
		if Queue.count(career)<9-party.size(): return {}
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var table := account_ladder(career)
	var by_id := {}
	var ranks := {}
	for i in range(table.size()):
		var p: Dictionary = table[i]
		by_id[p["id"]] = p
		ranks[p["id"]] = i + 1
	var fixed: Array = [by_id["you"]]
	var used := {"you": true}
	for id in party:
		if fixed.size() >= PARTY_LIMIT + 1:
			break
		var owner := Accounts.owner_id(str(id))
		if not used.has(owner) and by_id.has(id) and not DarknetDuo.loan(by_id[id]) and not live.has(owner) and Rules.party_reason(career, str(id)).is_empty():
			fixed.append(by_id[id])
			used[owner] = true
	if fixed.size() != party.size()+1:
		return {}
	var center := average(fixed)
	var search_now := Queue.stamp(day,minute)
	if queued_only:
		var human: Dictionary = Queue.state(career)["human"]
		if human.get("phase","")=="SEARCHING":
			search_range=RankedPolicy.radius_at(center,int(human.get("since",search_now)),search_now)
			if search_range<0: return {}
	var candidates: Array = []
	var rare_candidates: Array = []
	var fixed_has_suspect := false
	for p in fixed:
		if potential_account_buyer(p):
			fixed_has_suspect = true
	var allow_rare := rare_account_buyer_roll(rng) and not fixed_has_suspect
	var queued_owners := Queue.entries_of(career) if queued_only else {}
	var compatible := 0
	var aliases := Accounts.aliases_by_owner(career)
	var selected_accounts := {}
	# The human search may use ordinary arrivals, but must not take half
	# of a ready autonomous paid pair. Evaluate only live contract workers,
	# independently of the human ELO radius; no full roster rescan.
	var paid_owners: Dictionary={}
	if queued_only:
		var loans: Array=[]
		var helpers: Array=[]
		for contract in career.get("darknet_service",{}).get("npc_active",{}).values():
			if not contract is Dictionary: continue
			var lead:=str(contract.get("executor",""))
			var mate:=str(contract.get("helper",""))
			if lead.is_empty() or mate.is_empty() or lead==mate: continue
			if used.has(lead) or used.has(mate) or live.has(lead) or live.has(mate) or not queued_owners.has(lead) or not queued_owners.has(mate): continue
			var a: Dictionary=Accounts.owner(career,lead)
			var h: Dictionary=Accounts.owner(career,mate)
			if a.is_empty() or h.is_empty() or not Activity.can_play(career,a,day,minute) or not Activity.can_play(career,h,day,minute): continue
			var loan:=Accounts.background_profile(career,a,day,aliases,minute)
			var helper:=Accounts.background_profile(career,h,day,aliases,minute)
			if loan.is_empty() or helper.is_empty() or not DarknetDuo.loan(loan) or str(loan.get("darknet_duo_partner",""))!=str(helper.get("id","")): continue
			if Moderation.banned(career,str(loan["id"]),day) or Moderation.banned(career,str(helper["id"]),day): continue
			loans.append(loan)
			helpers.append(helper)
		for group in ranked_paid_pairs(career,helpers,loans,search_now):
			for worker in group: paid_owners[Accounts.owner_id(str(worker["id"]))]=true
	var blocked := {}
	for blocked_id in Rules.social(career)["blocked"]:
		blocked[blocked_id] = true
	for p in table:
		if DarknetDuo.loan(p): continue
		var id := str(p["id"])
		var owner := Accounts.owner_id(id)
		if queued_only and (not queued_owners.has(owner) or paid_owners.has(owner)): continue
		# Exactly one autonomous account per physical NPC in both LIVE and
		# human searches. Explicit party invitations were handled above.
		if owner!="you" and (aliases.has(owner) or career.get("darknet_service",{}).get("npc_active",{}).has(owner) or career.get("darknet_service",{}).get("npc_helpers",{}).has(owner)):
			if not selected_accounts.has(owner):
				var person: Dictionary=Accounts.owner(career,owner)
				selected_accounts[owner]=Accounts.background_profile(career,person,day,aliases,minute) if not person.is_empty() else {}
			var selected: Dictionary=selected_accounts[owner]
			if selected.is_empty() or str(selected["id"])!=id or DarknetDuo.loan(selected): continue
			p=selected
		if not used.has(owner) and not live.has(owner) and not live.has(id) and not blocked.has(id) and not blocked.has(owner) and not Moderation.banned(career, id, day) and Activity.commitment(career,by_id.get(owner,{}),day,minute).is_empty() and (search_range < 0 or Activity.can_play(career,by_id.get(owner,{}),day,minute)):
			if queued_only and search_range>=0 and not Queue.compatible_candidate(queued_owners,p,center,search_range,search_now): continue
			if potential_account_buyer(p):
				var gap := absf(float(p["elo"]) - center)
				if gap <= ACCOUNT_BUYER_MAX_GAP and (search_range < 0 or gap <= float(search_range)):
					rare_candidates.append(p)
			else:
				candidates.append(p)
				if diagnostics is Dictionary and (search_range<0 or absf(float(p["elo"])-center)<=float(search_range)):
					compatible+=1
	if diagnostics is Dictionary:
		# Exactly the ordinary eligible pool used by this attempt. Special
		# account rolls cannot replace the required ordinary minimum.
		diagnostics["compatible"]=compatible
		diagnostics["queued"]=Queue.count(career)
	if candidates.size() < 10-fixed.size():
		return {}
	RankedPolicy.order_candidates(candidates,center)
	RankedPolicy.order_candidates(rare_candidates,center)
	# Normal searches sample nearby players; wide searches occasionally mix much larger rank ranges.
	var wide := rng.randf() < 0.22
	var pool_size := mini(candidates.size(), 260 if wide else 34)
	var pool: Array = candidates.slice(0, pool_size)
	# Unscheduled simulations use the same elite diversity, without changing
	# explicit search ranges or the ordinary beginner simulation.
	if search_range < 0 and center >= 2000.0:
		var preferred_radius := Rules.base_search_radius(center)
		var preferred: Array = candidates.filter(func(p: Dictionary) -> bool: return absf(float(p["elo"])-center) <= preferred_radius)
		if preferred.size() >= 10-fixed.size():
			pool = preferred
			wide = true
	if search_range >= 0:
		pool = RankedPolicy.within(candidates,center,search_range)
		if pool.size() < 10-fixed.size():
			return {}
		wide = search_range >= 400
		if search_range >= 999999:
			pool = candidates.duplicate()
	var picked: Array = []
	# Exactly one rare roll per successful ordinary lobby; never roll per slot.
	if allow_rare and not rare_candidates.is_empty():
		picked.append(rare_candidates[rng.randi_range(0, rare_candidates.size() - 1)])
	var assembled := assemble_ranked(career,fixed,pool,picked,pool.duplicate() if queued_only else candidates,day,minute,rng,wide,queued_only)
	if assembled.is_empty(): return {}
	var best_a: Array = assembled["ours"]
	var best_b: Array = assembled["theirs"]
	var party_groups: Array = assembled["party_groups"]
	var our_avg := average(best_a)
	var enemy_avg := average(best_b)
	var mixed := Rules.mixed_party(career,party)
	if search_range>=0 and not queued_only:
		for player in best_a+best_b:
			if str(player["id"])!="you":
				Activity.recover_break(Accounts.owner(career,str(player["id"])),day,minute)
	var lobby := {"ranked_grief_v1":true,"grief_day":int(career.get("day",1)),"ours": _snapshot(best_a, ranks, career), "theirs": _snapshot(best_b, ranks, career), "our_avg": our_avg, "enemy_avg": enemy_avg, "gain": reward(our_avg, enemy_avg, true,mixed), "loss": reward(our_avg, enemy_avg, false,mixed), "mixed_party": mixed, "map": map_name, "server": "EU CENTRAL", "wide": wide, "search_range": search_range, "search_center": center, "party_ids": party.duplicate(), "party_groups": party_groups}
	MatchIdentity.freeze(career,lobby,best_a,best_b)
	Accounts.freeze_alt_motives(career,lobby,day,[best_a,best_b])
	return lobby
