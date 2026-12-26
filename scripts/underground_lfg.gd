extends RefCounted

# Public LFG is a persistent agreement layer over the existing owner queue.
# New advertisements require real individual arrivals. A complete agreement
# creates a voluntary joint request through SharedQueue after everyone is ready.
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Parties = preload("res://scripts/npc_parties.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Personality = preload("res://scripts/npc_chat_personality.gd")
const Decisions = preload("res://scripts/npc_party_decisions.gd")
const MAX_GROUPS := 12
const POST_COOLDOWN := 120
const ROLES := ["RIFLER","AWP","SUPPORT","IGL","ENTRY"]

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary=c.get("underground_lfg",{}) if c.get("underground_lfg",{}) is Dictionary else {}
	if not s.get("groups",null) is Dictionary: s["groups"]={}
	if not s.get("cooldown",null) is Dictionary: s["cooldown"]={}
	if not s.has("tick"): s["tick"]=-1
	c["underground_lfg"]=s
	return s

static func gap(elo: int) -> int:
	return Parties.rating_gap(elo)

static func compatible_elo(a: int,b: int) -> bool:
	return Parties.rating_compatible(a,b)

# Old or interrupted saves may contain duplicate agreements. Keep the
# already-playing group first, then the most advanced valid reservation.
static func _valid_row(row: Variant) -> bool:
	if not row is Dictionary or not row.get("members",null) is Array: return false
	if not str(row.get("phase","")) in ["OPEN","BREAK","QUEUED","PLAYING"]: return false
	var members: Array=row["members"]
	if members.is_empty() or members.size()>target_size(row): return false
	if row["phase"] in ["QUEUED","PLAYING"] and members.size()!=target_size(row): return false
	var owners: Dictionary={}
	for raw in members:
		if not raw is String: return false
		var id:=str(raw)
		if id.is_empty() or id=="you" or Accounts.owner_id(id)!=id or owners.has(id): return false
		owners[id]=true
	return true

static func _repair_groups(s: Dictionary,now: int) -> void:
	var groups: Dictionary=s["groups"]
	if groups.is_empty(): return
	var occupied: Dictionary={}
	var expired: Dictionary={}
	var keys:=groups.keys()
	keys.sort()
	for key in keys:
		if not _valid_row(groups[key]): groups.erase(key)
	for phase in ["PLAYING","QUEUED","BREAK","OPEN"]:
		for key in keys:
			if not groups.has(key): continue
			var row: Dictionary=groups[key]
			if row["phase"]!=phase: continue
			if now>=int(row.get("until",0)):
				for id in row["members"]: expired[id]=true
				groups.erase(key)
				continue
			if row["members"].any(func(id): return occupied.has(id)):
				# Do not impose cooldown on the valid surviving reservation.
				groups.erase(key)
				continue
			for id in row["members"]: occupied[id]=true
	# Expired duplicate records must not penalize the surviving agreement.
	for id in expired:
		if not occupied.has(id): s["cooldown"][id]=maxi(now+30,int(s["cooldown"].get(id,0)))

static func locked(c: Dictionary) -> Dictionary:
	var out: Dictionary={}
	var now:=_now(c)
	for row in c.get("underground_lfg",{}).get("groups",{}).values():
		if not _valid_row(row) or now>=int(row.get("until",0)): continue
		for id in row["members"]: out[str(id)]=row
	return out

# A preparation is not a solo search. The normal arrival pass must not
# draw another independent intent for a member who already agreed to a party.
static func preparing(c: Dictionary,now: int) -> Dictionary:
	var out: Dictionary={}
	for row in c.get("underground_lfg",{}).get("groups",{}).values():
		if not row is Dictionary or row.get("phase","")!="BREAK" or not _valid_row(row) or now>=int(row.get("until",0)): continue
		for id in row.get("members",[]): out[str(id)]=true
	return out

# Read-only proposals for the shared queue. The coordinator admits the
# entire group atomically or nobody. No artificial entries for busy players.
static func ready_continuations(c: Dictionary,day: int,minute: int,busy: Dictionary,cooldown: Dictionary) -> Array:
	var now: int=(day-1)*1440+minute
	var ready: Array=[]
	var seen: Dictionary={}
	# Preserve account migration even when no agreement is ready. Building
	# the alternate-account index is only necessary for actual admissions.
	Accounts.state(c)
	var aliases: Dictionary={}
	var indexed:=false
	for row in c.get("underground_lfg",{}).get("groups",{}).values():
		if not row is Dictionary or row.get("phase","")!="BREAK" or not _valid_row(row) or now<int(row.get("ready_at",0)) or now>=int(row.get("until",0)): continue
		var ids: Array=row.get("members",[])
		if ids.size()<2 or ids.size()>target_size(row): continue
		if not indexed:
			aliases=Accounts.aliases_by_owner(c)
			indexed=true
		var people: Array=[]
		var owners: Dictionary={}
		for raw in ids:
			var id:=str(raw)
			var owner:=Accounts.owner_id(id)
			if seen.has(owner) or owners.has(owner) or busy.has(owner) or int(cooldown.get(owner,0))>now: break
			var p:=Accounts.owner(c,id)
			if str(p.get("id",""))!=id or not _available(c,p,day,aliases) or not Activity.can_play(c,p,day,minute): break
			owners[owner]=true
			people.append(p)
		if people.size()!=ids.size() or not _valid_group(people): continue
		seen.merge(owners)
		ready.append(ids.duplicate())
	return ready

# Promote only the exact agreement admitted by SharedQueue. The queue
# writes all member timestamps in the same synchronous transaction.
static func activate_continuation(c: Dictionary,ids: Array,now: int,deadline: int) -> bool:
	for row in state(c)["groups"].values():
		if not _valid_row(row) or row["phase"]!="BREAK" or row["members"]!=ids: continue
		if now<int(row.get("ready_at",0)) or now>=int(row.get("until",0)): return false
		row["phase"]="QUEUED" if ids.size()==target_size(row) else "OPEN"
		row["posted"]=now
		row["ready_at"]=now
		row["until"]=deadline
		row.erase("recruit_until")
		if ids.size()==2 and target_size(row)==3:
			row["recruit_until"]=mini(now+Decisions.recruitment_budget(str(ids[0])),deadline-15)
		return true
	return false

static func _roll(key: String) -> float:
	return float(posmod(key.hash(),10000))/10000.0

# Fixed intention per person's four-hour play window, not per UI refresh.
static func desired_size(id: String,day: int,minute: int) -> int:
	return _desired_size(id,day,minute,Personality.traits(id))

static func _desired_size(id: String,day: int,minute: int,traits: Dictionary) -> int:
	var trio := clampf(0.20+float(traits["sociability"])*0.004+(float(traits["patience"])-50.0)*0.002,0.12,0.65)
	return 3 if _roll("%s/%d/%d/lfg-size"%[id,day,floori(float(minute)/240.0)])<trio else 2

static func captain_delay(id: String,now: int,after_match: bool=false) -> int:
	var traits := Personality.traits(id)
	var patience := float(traits["patience"])/100.0
	var ambition := float(traits["ambition"])/100.0
	var jitter := _roll("%s/%d/captain-delay/%s"%[id,now,str(after_match)])
	return clampi(roundi(3.0+patience*12.0+(1.0-ambition)*6.0+jitter*6.0+(5.0 if after_match else 0.0)),3,32)

static func target_size(row: Dictionary) -> int:
	# Old saves already had a duo; never turn that reservation into a partial trio.
	return clampi(int(row.get("target",2)),2,3)

static func _valid_group(players: Array) -> bool:
	if players.is_empty(): return false
	for i in range(players.size()):
		var a: Dictionary=players[i]
		if a.is_empty(): return false
		for j in range(i+1,players.size()):
			var b: Dictionary=players[j]
			if b.is_empty() or not compatible_elo(int(a.get("elo",650)),int(b.get("elo",650))) or not Parties.compatible(a,b) or not Parties.compatible(b,a): return false
	return true

static func _available(c: Dictionary,p: Dictionary,day: int,aliases: Dictionary) -> bool:
	var id:=str(p.get("id",""))
	if id.is_empty() or bool(p.get("faceit_no_account",false)) or bool(p.get("account_buyer",false)) or p.has("retired_day"): return false
	if Moderation.banned(c,id,day) or Parties.reputation(p)<25.0: return false
	var contracts: Dictionary=c.get("darknet_service",{})
	if id==str(contracts.get("active",{}).get("helper","")) or contracts.get("npc_active",{}).has(id) or contracts.get("npc_helpers",{}).has(id): return false
	if aliases.has(id):
		var active:=Accounts.background_profile(c,p,day,aliases)
		if str(active.get("id",""))!=id: return false
	return true

static func _drop(s: Dictionary,key: String,now: int) -> void:
	var row: Dictionary=s["groups"].get(key,{})
	for id in row.get("members",[]): s["cooldown"][str(id)]=maxi(now+30,int(s["cooldown"].get(str(id),0)))
	s["groups"].erase(key)

# Fast same-tick cleanup only. A timeout is a real departure, not a match.
static func prune(c: Dictionary,entries: Dictionary,now: int) -> void:
	var s:=state(c)
	_repair_groups(s,now)
	for key in s["groups"].keys():
		var row: Dictionary=s["groups"][key]
		var members: Array=row.get("members",[])
		var phase:=str(row.get("phase",""))
		if members.is_empty() or members.size()>target_size(row) or now>=int(row.get("until",0)):
			_drop(s,str(key),now)
			continue
		if phase in ["OPEN","QUEUED"] and not members.all(func(id): return entries.has(id) and now<int(entries[id].get("until",0))):
			var remaining: Array=members.filter(func(id): return entries.has(id) and now<int(entries[id].get("until",0)))
			# One declined offer or real departure should not destroy an
			# otherwise intact trio. The remaining two make a fresh agreement.
			if members.size()==3 and remaining.size()==2:
				var excluded: Array=row.get("excluded",[])
				for id in members:
					if id in remaining: continue
					if not id in excluded: excluded.append(id)
					s["cooldown"][str(id)]=maxi(now+30,int(s["cooldown"].get(str(id),0)))
				if members[0]!=remaining[0]:
					row["pressure"]={}
					row["captain_pressure"]={}
				row["excluded"]=excluded
				row["members"]=remaining
				row["target"]=3
				row["phase"]="BREAK"
				row["ready_at"]=now+captain_delay(str(remaining[0]),now)
				row["until"]=int(row["ready_at"])+Decisions.waiting_budget(str(remaining[0]))
				row.erase("recruit_until")
			else: _drop(s,str(key),now)

# Only entries can satisfy refresh's first predicate. Preserve the authoritative
# roster order (not arrival order), including after ready parties rejoin. No
# alias choice, eligibility, cooldown or relationship is retained here.
static func _queue_owners(c: Dictionary,entries: Dictionary,dispatch: Variant) -> Array:
	var people: Array=c.get("faceit_players",[])
	if entries.is_empty(): return []
	if dispatch==null or entries.size()>=people.size() or not dispatch.prepare(c): return people
	var slots: Array[int]=[]
	for id in entries:
		if not id is String: return people
		var slot:=int(dispatch.slot_of.get(id,-1))
		if slot<0 or slot>=people.size() or not is_same(people[slot],dispatch.by_id.get(id)) or people[slot].get("id")!=id: return people
		slots.append(slot)
	slots.sort()
	var candidates: Array=[]
	for slot in slots: candidates.append(people[slot])
	return candidates

static func refresh(c: Dictionary,entries: Dictionary,day: int,minute: int,tick: int,dispatch: Variant=null) -> void:
	var now:=(day-1)*1440+minute
	prune(c,entries,now)
	var s:=state(c)
	if int(s["tick"])==tick: return
	s["tick"]=tick
	for id in s["cooldown"].keys():
		if int(s["cooldown"][id])<=now: s["cooldown"].erase(id)
	var by_id: Dictionary={}
	var aliases:=Accounts.aliases_by_owner(c)
	for p in _queue_owners(c,entries,dispatch):
		var id:=str(p.get("id",""))
		if entries.has(id) and now<int(entries[id].get("until",0)) and _available(c,p,day,aliases): by_id[id]=p
	# Personality traits and desired group size are pure for this account
	# and timestamp. Group the eligible IDs once, in the same roster order;
	# cooldown, reservations, consent and rating checks remain live below.
	var targets: Dictionary={}
	var personality_by_id: Dictionary={}
	var target_ids: Dictionary={2:[],3:[]}
	for id in by_id:
		var traits:=Personality.traits(str(id))
		personality_by_id[id]=traits
		var target:=_desired_size(str(id),day,minute,traits)
		targets[id]=target
		target_ids[target].append(id)
	# Existing advertisements are authoritative. Only real queue arrivals
	# can answer; reopening LINK cannot create or reroll a proposal.
	for key in s["groups"].keys():
		var row: Dictionary=s["groups"][key]
		var members: Array=row["members"]
		var phase:=str(row["phase"])
		if phase in ["PLAYING","BREAK"]: continue
		if not members.all(func(id): return by_id.has(id)):
			_drop(s,str(key),now)
			continue
		if phase=="QUEUED":
			if members.size()!=target_size(row) or not _valid_group(members.map(func(id): return by_id[id])):
				_drop(s,str(key),now)
			continue
		if phase!="OPEN": continue
		if not _valid_group(members.map(func(id): return by_id[id])):
			_drop(s,str(key),now)
			continue
		# Repair old complete OPEN rows before recruitment; never overfill a duo.
		if members.size()>=target_size(row):
			row["phase"]="BREAK"
			row["ready_at"]=now+captain_delay(str(members[0]),now)
			row["until"]=int(row["ready_at"])+Decisions.waiting_budget(str(members[0]))
			row.erase("recruit_until")
			continue
		if members.size()==2 and target_size(row)==3 and now>=int(row.get("recruit_until",int(row["until"])-15)):
			row["target"]=2
			row["phase"]="QUEUED"
			row["ready_at"]=now
			row.erase("recruit_until")
			continue
		if now<=int(row["posted"]): continue
		var leader: Dictionary=by_id[members[0]]
		var taken:=locked(c)
		var best: String=""
		var best_score: float=-INF
		for raw in target_ids[target_size(row)]:
			var id:=str(raw)
			if taken.has(id) or s["cooldown"].has(id) or id in row.get("excluded",[]): continue
			var p: Dictionary=by_id[id]
			if not compatible_elo(int(leader["elo"]),int(p["elo"])): continue
			var bond:=Parties.bond(leader,p)
			if not Parties.compatible(leader,p,bond) or not Parties.compatible(p,leader): continue
			if not Parties.reputation_willing(leader,p,day,tick) or not Parties.reputation_willing(p,leader,day,tick): continue
			var fits := true
			# The leader was just checked both ways. Test any other members.
			for member_index in range(1,members.size()):
				var peer: Dictionary=by_id[members[member_index]]
				if not _valid_group([peer,p]) or not Parties.reputation_willing(peer,p,day,tick) or not Parties.reputation_willing(p,peer,day,tick):
					fits=false
					break
			if not fits: continue
			var role_fit:=str(p.get("preferred_role","RIFLER"))==str(row["role"])
			var fatigue:=maxf(float(leader.get("condition",{}).get("fatigue",0.0)),float(p.get("condition",{}).get("fatigue",0.0)))
			var distance:=absi(int(leader["elo"])-int(p["elo"]))
			var personality: Dictionary=personality_by_id[id]
			var sociability: float=(float(personality["sociability"])-50.0)*0.003
			var chance:=clampf(0.22+sociability+(0.10 if role_fit else 0.0)+(float(bond["trust"])-40.0)*0.004+(Parties.reputation(p)-50.0)*0.002-float(distance)*0.00035-maxf(0.0,fatigue-45.0)*0.004,0.04,0.62)
			if _roll("%s/%s/%d/lfg-answer"%[key,id,tick])>=chance: continue
			var score:=float(bond["trust"])-float(bond["tension"])-float(distance)*0.10+(15.0 if role_fit else 0.0)+Parties.reputation(p)*0.25
			if score>best_score or (score==best_score and id<best):
				best=id
				best_score=score
		if not best.is_empty():
			members.append(best)
			row["until"]=mini(int(row["until"]),int(entries[best]["until"]))
			if members.size()==target_size(row):
				# All have consented. Stop collecting solo entries and start
				# the shared search only after the captain's preparation.
				row["phase"]="BREAK"
				row.erase("recruit_until")
				row["ready_at"]=now+captain_delay(str(members[0]),now)
				row["until"]=int(row["ready_at"])+Decisions.waiting_budget(str(members[0]))
			else:
				var remaining_roles := ROLES.duplicate()
				for member in members: remaining_roles.erase(str(by_id[member].get("preferred_role","RIFLER")))
				if not remaining_roles.is_empty(): row["role"]=remaining_roles[posmod(("%s/%d/next-role"%[key,tick]).hash(),remaining_roles.size())]
				# Give a partial trio a bounded recruitment window; it may fall
				# back to a real duo before the original queue entry expires.
				row["recruit_until"]=mini(now+Decisions.recruitment_budget(str(members[0])),int(row["until"])-15)
			s["cooldown"][best]=now+POST_COOLDOWN
	# Small, rank-neutral supply cap: no reserved elite slots and no fake
	# low-Elo accounts. Each advert needs one full queue tick for replies.
	if by_id.size()<2: return
	var capacity:=mini(MAX_GROUPS,maxi(1,floori(float(by_id.size())/8.0)))
	if s["groups"].size()>=capacity: return
	var used:=locked(c)
	var ids:=by_id.keys()
	# Same initial order and comparator (including equal-hash ties).
	# Calculate each deterministic roll once, not twice per comparison.
	var order_rolls: Dictionary={}
	for id in ids: order_rolls[id]=_roll("%s/%d/lfg-order"%[id,tick])
	ids.sort_custom(func(a,b): return order_rolls[a]<order_rolls[b])
	for raw in ids:
		if s["groups"].size()>=capacity: break
		var id:=str(raw)
		if used.has(id) or s["groups"].has(id) or s["cooldown"].has(id) or now+15>=int(entries[id]["until"]): continue
		var p: Dictionary=by_id[id]
		var kind:=Activity.category(p)
		var traits:Dictionary=personality_by_id[id]
		var chance: float=(0.035 if kind in ["T1","T2","T3"] else 0.12)*lerpf(0.65,1.35,float(traits["sociability"])/100.0)
		if _roll("%s/%d/lfg-post"%[id,tick])>=chance: continue
		# Do not lock an isolated player behind an advert with no possible reply.
		var target := int(targets[id])
		var nearby:=0
		for other in target_ids[target]:
			if other!=id and not used.has(other) and not s["cooldown"].has(other) and compatible_elo(int(p["elo"]),int(by_id[other]["elo"])):
				nearby+=1
				if nearby>=target-1: break
		if nearby<target-1: continue
		var roles:=ROLES.duplicate()
		roles.erase(str(p.get("preferred_role","RIFLER")))
		var desired: String=roles[posmod(("%s/%d/lfg-role"%[id,tick]).hash(),roles.size())]
		s["groups"][id]={"members":[id],"target":target,"phase":"OPEN","role":desired,"posted":now,"until":mini(now+45,int(entries[id]["until"])),"matches":0}
		s["cooldown"][id]=now+POST_COOLDOWN
		used[id]=true

# Listing a stale agreement must not fall through to a retired person or
# reveal the private LINK name after their last FACEIT account was sold.
static func active_primary(c: Dictionary,id: String) -> bool:
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_"): return false
	var players: Variant=c.get("faceit_players")
	if not players is Array: return false
	var p:=Accounts.RosterLookup.active(players,id)
	if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)) or bool(p.get("is_alias",false)): return false
	if bool(p.get("faceit_no_account",false)) or bool(p.get("locked",false)) or bool(p.get("darknet_contract",false)): return false
	var nick: Variant=p.get("faceit_name",p.get("name",""))
	return nick is String and not nick.strip_edges().is_empty()

# Read-only catalogue. Completed agreements are visible, never recruitable.
# The finder can show active matches too; they must never be returned as
# possible invitations, reservations or join targets to gameplay callers.
static func listing_rows(c: Dictionary,include_playing: bool=false) -> Array:
	var entries: Dictionary=c.get("shared_faceit_queue",{}).get("entries",{})
	var now:=_now(c)
	var out: Array=[]
	var reserved: Array=c.get("shared_faceit_queue",{}).get("human",{}).get("ids",[])
	var seen := {}
	var groups: Dictionary=c.get("underground_lfg",{}).get("groups",{})
	var keys := groups.keys()
	keys.sort()
	for phase in ["PLAYING","QUEUED","BREAK","OPEN"]:
		for key in keys:
			var row: Variant=groups[key]
			if not _valid_row(row) or str(row["phase"])!=phase or now>=int(row.get("until",0)): continue
			var ids: Array=row["members"]
			if ids.any(func(id): return seen.has(id)): continue
			if c.has("faceit_players") and not ids.all(func(id): return active_primary(c,id)): continue
			for id in ids: seen[id]=true
			if (phase=="PLAYING" and not include_playing) or ids.any(func(id): return id in reserved): continue
			if phase in ["OPEN","QUEUED"] and not ids.all(func(id): return entries.has(id) and now<int(entries[id].get("until",0))): continue
			out.append(row.duplicate(true))
	return out

static func recruitment_deadline(row: Dictionary) -> int:
	var deadline:=int(row["until"])
	if row["members"].size()==2 and target_size(row)==3:
		deadline=mini(deadline,int(row.get("recruit_until",deadline-15)))
	return deadline

# A public vacancy and the current player's eligibility are distinct.
static func recruiting(row: Dictionary,now: int) -> bool:
	return row["phase"]=="OPEN" and row["members"].size()<target_size(row) and now<recruitment_deadline(row)

static func public_rows(c: Dictionary) -> Array:
	var now:=_now(c)
	return listing_rows(c).filter(func(row): return recruiting(row,now))

static func join_target_reason(c: Dictionary,ids: Array) -> String:
	for row in listing_rows(c):
		if row["members"]!=ids: continue
		if ids.size()>=target_size(row): return "Пати уже укомплектована."
		if row["phase"]!="OPEN": return "Пати не ищет участников."
		if _now(c)>=recruitment_deadline(row): return "Набор в трио завершён."
		return ""
	return "NO AVAILABLE NPC PARTY"

static func advert(c: Dictionary,id: String) -> Dictionary:
	for row in listing_rows(c):
		if id in row["members"]: return row
	return {}

static func members(c: Dictionary,id: String) -> Array:
	return advert(c,id).get("members",[])

# Materialize only complete, currently eligible primary-account groups.
# A missing member or selected alias never becomes an independent pick.
static func _now(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))

static func ready_groups(c: Dictionary,pool: Array,at: int=-2147483648) -> Array:
	var now:=_now(c) if at==-2147483648 else at
	var by_id: Dictionary={}
	var indexed := false
	var out: Array=[]
	for row in c.get("underground_lfg",{}).get("groups",{}).values():
		if not _valid_row(row) or str(row.get("phase",""))!="QUEUED": continue
		var ids: Array=row["members"]
		if ids.size()!=target_size(row) or int(row.get("ready_at",0))>now or now>=int(row.get("until",0)): continue
		# Most pools have no complete LFG reservation. Index only on demand,
		# preserving the original last-row rule and group iteration order.
		if not indexed:
			for p in pool: by_id[str(p["id"])]=p
			indexed=true
		if ids.all(func(id): return by_id.has(id)):
			var group: Array=ids.map(func(id): return by_id[id])
			if _valid_group(group): out.append(group)
	return out

static func transfer(c: Dictionary,id: String,now: int,expected: Array=[]) -> void:
	var offer:=advert(c,id)
	var ids: Array=offer.get("members",[])
	if ids.is_empty() or (not expected.is_empty() and ids!=expected) or not join_target_reason(c,ids).is_empty(): return
	var s:=state(c)
	# Remove every conflicting legacy copy, not whichever dictionary key
	# happens to come first. Unrelated reservations must remain untouched.
	for key in s["groups"].keys():
		var row: Variant=s["groups"][key]
		if not row is Dictionary or not row.get("members",null) is Array: continue
		if row["members"].any(func(member): return member in ids): s["groups"].erase(key)
	for member in ids: s["cooldown"][member]=maxi(now+30,int(s["cooldown"].get(member,0)))

# Last-line offer guard shared by manual and autonomous rooms. Group marks
# alone are insufficient: both actual IDs must be on the same recorded side.
static func invalid_members(c: Dictionary,lobby: Dictionary,at: int=-2147483648) -> Array:
	if c.get("underground_lfg",{}).get("groups",{}).is_empty(): return []
	var now:=_now(c) if at==-2147483648 else at
	var invalid: Array=[]
	var ours:=Parties.ids(lobby.get("ours",[]))
	var theirs:=Parties.ids(lobby.get("theirs",[]))
	var selected: Dictionary={}
	var ratings: Dictionary={}
	for p in lobby.get("ours",[])+lobby.get("theirs",[]):
		var id:=str(p.get("id",""))
		selected[Accounts.owner_id(id)]=true
		ratings[id]=int(p.get("elo",650))
	for row in c.get("underground_lfg",{}).get("groups",{}).values():
		if not _valid_row(row) or now>=int(row.get("until",0)): continue
		var ids: Array=row["members"]
		if not ids.any(func(id): return selected.has(id)): continue
		var same_side:=ids.all(func(id): return id in ours) or ids.all(func(id): return id in theirs)
		var marked: bool=lobby.get("party_groups",[]).any(func(group): return group is Array and group.size()==ids.size() and ids.all(func(id): return id in group))
		var rating_ok: bool=ids.size()==target_size(row) and ids.all(func(id): return ratings.has(id))
		if rating_ok:
			for a in ids:
				for b in ids:
					if not compatible_elo(int(ratings[a]),int(ratings[b])): rating_ok=false
		if row.get("phase","")!="QUEUED" or int(row.get("ready_at",0))>now or now>=int(row.get("until",0)) or not same_side or not marked or not rating_ok:
			for id in ours+theirs:
				if Accounts.owner_id(str(id)) in ids: invalid.append(id)
	return invalid

static func claim(c: Dictionary,lobby: Dictionary,at: int=-2147483648) -> void:
	var now:=_now(c) if at==-2147483648 else at
	var s:=state(c)
	if s["groups"].is_empty(): return
	var ours:=Parties.ids(lobby.get("ours",[]))
	var theirs:=Parties.ids(lobby.get("theirs",[]))
	for row in s["groups"].values():
		if not _valid_row(row) or str(row["phase"])!="QUEUED" or now<int(row.get("ready_at",0)) or now>=int(row.get("until",0)): continue
		var ids: Array=row["members"]
		if not ids.all(func(id): return id in ours) and not ids.all(func(id): return id in theirs): continue
		for group in lobby.get("party_groups",[]):
			if group is Array and group.size()==ids.size() and ids.all(func(id): return id in group):
				row["phase"]="PLAYING"
				row["until"]=now+360
				break

static func finish(c: Dictionary,lobby: Dictionary,won: bool,by_id: Dictionary,board: Array=[],at: int=-2147483648) -> void:
	var s:=state(c)
	var now:=_now(c) if at==-2147483648 else at
	var ours:=Parties.ids(lobby.get("ours",[]))
	var theirs:=Parties.ids(lobby.get("theirs",[]))
	for key in s["groups"].keys():
		var row: Dictionary=s["groups"][key]
		if not _valid_row(row) or str(row["phase"])!="PLAYING": continue
		var ids: Array=row["members"]
		if not ids.all(func(id): return id in ours) and not ids.all(func(id): return id in theirs): continue
		if not lobby.get("party_groups",[]).any(func(group): return group is Array and group.size()==ids.size() and ids.all(func(id): return id in group)): continue
		row["matches"]=int(row.get("matches",0))+1
		var victory: bool = won == (ids[0] in ours)
		var leader := str(ids[0])
		var captain: Dictionary=by_id.get(leader,{})
		var willing: Array=[]
		for id in ids:
			var p: Dictionary=by_id.get(id,{})
			if not p.is_empty() and wants_next(p,now,int(row["matches"]),victory): willing.append(id)
		if willing.size()<2:
			_drop(s,str(key),now)
			continue
		var pressure: Dictionary=row.get("pressure",{})
		if not leader in willing:
			leader=str(willing[0])
			captain=by_id[leader]
			pressure={}
			row["captain_pressure"]={}
		var dissent: Dictionary=row.get("captain_pressure",{})
		var survivors: Array=[leader]
		var match_key := "%s/%d/%d"%[key,now,row["matches"]]
		for id in ids:
			if id==leader: continue
			var p: Dictionary=by_id.get(id,{})
			if p.is_empty(): continue
			var bond := Parties.bond(captain,p)
			var decision := Decisions.review(leader,str(id),board,float(bond["trust"]),float(bond["tension"]),float(pressure.get(id,0.0)),match_key)
			pressure[id]=decision["pressure"]
			var reverse := Parties.bond(p,captain)
			var response := Decisions.captain_review(str(id),leader,board,float(reverse["trust"]),float(reverse["tension"]),float(dissent.get(id,0.0)),match_key)
			dissent[id]=response["pressure"]
			if decision["action"]!="KICK" and not bool(response["leave"]) and id in willing and _valid_group([captain,p]): survivors.append(id)
			else:
				s["cooldown"][str(id)]=now+POST_COOLDOWN
				if decision["action"]=="KICK":
					var excluded: Array=row.get("excluded",[])
					if not id in excluded: excluded.append(id)
					row["excluded"]=excluded
		if survivors.size()<2:
			_drop(s,str(key),now)
			continue
		var players: Array=survivors.map(func(id): return by_id.get(id,{}))
		if not _valid_group(players):
			_drop(s,str(key),now)
			continue
		row["members"]=survivors
		row["captain_pressure"]=dissent
		row["pressure"]=pressure
		row["target"]=3 if survivors.size()==3 or Decisions.wants_expansion(captain,victory,int(row["matches"]),match_key) else 2
		row["phase"]="BREAK"
		row.erase("recruit_until")
		row["ready_at"]=now+captain_delay(leader,now,true)
		row["until"]=now+120
		var roles:=ROLES.duplicate()
		for p in players:
			roles.erase(str(p.get("preferred_role","RIFLER")))
			row["ready_at"]=maxi(int(row["ready_at"]),int(Activity.ledger(p).get("until",now)))
		if not roles.is_empty(): row["role"]=roles[posmod(match_key.hash(),roles.size())]
		# Do not lock players through long obligations or all-night rests.
		row["until"]=mini(now+120,int(row["ready_at"])+Decisions.waiting_budget(leader))

# A human departure does not delete the NPCs' own agreement. Only retain a
# real compatible NPC duo; they must independently return to the real queue.
static func resume_npc_duo(c: Dictionary,ids: Array,played: int,pressure: Dictionary={},excluded: Array=[],already_agreed: bool=false) -> void:
	if ids.size()!=2 or ids[0]==ids[1]: return
	var s:=state(c)
	var taken:=locked(c)
	if taken.has(ids[0]) or taken.has(ids[1]) or s["groups"].has(str(ids[0])) or s["groups"].size()>=MAX_GROUPS: return
	for row in s["groups"].values():
		if row.get("members",[]).any(func(id): return id in ids): return
	var a:=Accounts.owner(c,str(ids[0]))
	var b:=Accounts.owner(c,str(ids[1]))
	if not _valid_group([a,b]): return
	var now:=_now(c)
	var aliases:=Accounts.aliases_by_owner(c)
	if not _available(c,a,int(c.get("day",1)),aliases) or not _available(c,b,int(c.get("day",1)),aliases): return
	if str(a.get("id",""))!=str(ids[0]) or str(b.get("id",""))!=str(ids[1]): return
	# If a human leaves before a match or after declining, the remaining
	# participants independently decide whether to keep their agreement.
	# A post-match decision already taken by both must not be rerolled.
	if not already_agreed:
		for p in [a,b]:
			var other: Dictionary=b if p==a else a
			var bond:=Parties.bond(p,other)
			var chance:=_rematch_chance(p,now,maxi(1,played),true,(float(bond["trust"])-40.0)*0.004-float(bond["tension"])*0.005)
			if _roll("%s/%s/%d/departure"%[str(p["id"]),str(other["id"]),now])>=chance: return
	var ready:=maxi(now+captain_delay(str(ids[0]),now,true),maxi(int(Activity.ledger(a).get("until",now)),int(Activity.ledger(b).get("until",now))))
	if ready>=now+120: return
	s["groups"][str(ids[0])]={"members":ids.duplicate(),"target":2,"phase":"BREAK","role":"RIFLER","posted":now,"ready_at":ready,"until":mini(now+120,ready+Decisions.waiting_budget(str(ids[0]))),"matches":played,"pressure":pressure.duplicate(true),"excluded":excluded.duplicate()}

# Candidates are real unreserved queue entrants, never generated on demand.
static func _recruitment_context(c: Dictionary,existing: Array) -> Dictionary:
	var taken:=locked(c)
	var human: Dictionary=c.get("shared_faceit_queue",{}).get("human",{})
	for raw in human.get("ids",[])+human.get("party",[]): taken[Accounts.owner_id(str(raw))]=true
	var peers: Array=[]
	if existing.is_empty(): return {}
	for id in existing:
		var p:=Accounts.owner(c,str(id))
		if p.is_empty(): return {}
		peers.append(p)
		taken[Accounts.owner_id(str(id))]=true
	return {"taken":taken,"peers":peers,"entries":c.get("shared_faceit_queue",{}).get("entries",{}),"now":_now(c),"day":int(c.get("day",1)),"aliases":Accounts.aliases_by_owner(c)}

static func _recruitment_eligible(c: Dictionary,p: Dictionary,ctx: Dictionary) -> bool:
	var id:=str(p.get("id",""))
	var now:=int(ctx["now"])
	var day:=int(ctx["day"])
	var entries: Dictionary=ctx["entries"]
	if id.is_empty() or ctx["taken"].has(id) or not entries.has(id) or int(entries[id].get("until",0))<=now: return false
	if not _available(c,p,day,ctx["aliases"]) or not Activity.can_play(c,p,day,posmod(now,1440)): return false
	if not compatible_elo(int(c.get("elo",650)),int(p.get("elo",650))) or desired_size(id,day,posmod(now,1440))!=3: return false
	return Decisions.compatible_candidate(p,ctx["peers"],day,floori(float(now)/15.0))

# Admission rechecks only the selected account, not the entire candidate list.
static func can_recruit(c: Dictionary,id: String,existing: Array) -> bool:
	var ctx:=_recruitment_context(c,existing)
	if ctx.is_empty(): return false
	var p:=Accounts.owner(c,id)
	return str(p.get("id",""))==id and _recruitment_eligible(c,p,ctx)

static func recruitment_candidates(c: Dictionary,existing: Array) -> Array:
	var ctx:=_recruitment_context(c,existing)
	if ctx.is_empty(): return []
	var peers: Array=ctx["peers"]
	var out: Array=[]
	for p in c.get("faceit_players",[]):
		var id:=str(p.get("id",""))
		if not _recruitment_eligible(c,p,ctx): continue
		var bond:=Parties.bond(peers[0],p)
		var score:=float(bond["trust"])-float(bond["tension"])+Parties.reputation(p)*0.25-float(absi(int(p.get("elo",650))-int(c.get("elo",650))))*0.04
		if str(p.get("preferred_role",""))!=str(peers[0].get("preferred_role","")): score+=8.0
		out.append({"id":id,"score":score})
	out.sort_custom(func(a,b): return float(a["score"])>float(b["score"]) if a["score"]!=b["score"] else str(a["id"])<str(b["id"]))
	return out

# Evaluate once at the decision, allowing for the break already on record.
# ready_continuations() only rechecks availability, never rolls again.
static func _rematch_chance(p: Dictionary,now: int,played: int,won: bool,bond_delta: float=0.0) -> float:
	var base:=Decisions.continuation_chance(p,played,won)
	if base<=0.0: return 0.0
	var state: Dictionary=p.get("npc_activity",{}) if p.get("npc_activity") is Dictionary else {}
	var ready:=maxi(now,int(state.get("until",now)))
	var day:=floori(float(ready)/1440.0)+1
	var scale:=Activity.ranked_session_scale(p,day,posmod(ready,1440),true)
	return clampf((base+bond_delta)*scale,0.0,0.96)

static func wants_next(p: Dictionary,now: int,played: int,won: bool) -> bool:
	if p.is_empty(): return false
	var id := str(p.get("id",""))
	return _roll("%s/%d/%d/captain-rematch"%[id,now,played])<_rematch_chance(p,now,played,won)
