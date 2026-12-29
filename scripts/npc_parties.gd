extends RefCounted
const ControllerRules = preload("res://scripts/match_controller_rules.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const LinkPlans = preload("res://scripts/link_group_plans.gd")
const RankedContacts = preload("res://scripts/faceit_npc_contacts.gd")
const BondMemory = preload("res://scripts/npc_bond_memory.gd")
const PublicFriends = preload("res://scripts/link_public_friendships.gd")

# Long-lived, symmetric relationship records. Legacy relations remain readable.
const REPUTATION_HISTORY := "community_reputation_history"
const PARTICIPATION := "RANKED_PARTICIPATION"
# Many players start at 50 and take identical steps on the same day.
# Only the main thread uses this bounded lookup. No player references.
static var _participation_day: int
static var _participation_events: Dictionary={}
const PARTY_INITIATIVE := 60
const CLUB_INITIATIVE_BONUS := 10
const CLUB_PARTNER_PREFERENCE := 12.0
const UNRESTRICTED_ELO := 2000
const STANDARD_PARTY_GAP := 1000

static func rating_gap(elo: int) -> int:
	return STANDARD_PARTY_GAP if elo<UNRESTRICTED_ELO else 2147483647

# A low-ranked member imposes the same maximum spread regardless of host.
# Once every member has 2000+ Elo there is no rating ceiling.
static func rating_compatible(a: int,b: int) -> bool:
	return mini(a,b)>=UNRESTRICTED_ELO or absi(a-b)<=STANDARD_PARTY_GAP

static func reputation(p: Dictionary) -> float:
	return clampf(float(p.get("community_reputation",50.0)),0.0,100.0)

static func _reputation_event(day: int,reason: String,before: float,after: float) -> Dictionary:
	var reuse:=reason==PARTICIPATION and before>0.0 and after>0.0 and OS.get_thread_caller_id()==OS.get_main_thread_id()
	if reuse:
		if _participation_day!=day:
			_participation_day=day
			_participation_events.clear()
		var prior: Variant=_participation_events.get(before)
		if prior!=null and prior.before==before and prior.after==after: return prior
	var event:={"day":day,"reason":reason,"before":before,"after":after,"delta":snappedf(after-before,0.01)}
	event.make_read_only()
	if reuse and _participation_events.size()<256: _participation_events[before]=event
	return event

static func _record_reputation(p: Dictionary,day: int,reason: String,before: float,after: float) -> void:
	if is_equal_approx(before,after): return
	var raw: Variant=p.get(REPUTATION_HISTORY,[])
	var rows: Array=raw if raw is Array else []
	rows.append(_reputation_event(day,reason,before,after))
	p[REPUTATION_HISTORY]=rows

static func record_ranked(p: Dictionary, delta: int, day: int) -> void:
	var before:=reputation(p)
	ControllerRules.record_ranked(p,delta,day)
	# Reliability improves slowly through participation, not through wins alone.
	var after:=minf(75.0,before+0.04) if before<75.0 else before
	p["community_reputation"]=after
	_record_reputation(p,day,PARTICIPATION,before,after)

static func sanction(c: Dictionary,p: Dictionary,day: int,cheating: bool) -> void:
	if p.is_empty(): return
	var before:=reputation(p)
	var after:=maxf(0.0,before-(40.0 if cheating else 8.0))
	p["community_reputation"]=after
	_record_reputation(p,day,"CHEATING" if cheating else "CONDUCT_SANCTION",before,after)
	if not cheating: return
	for other in c.get("faceit_players",[]):
		if other["id"]==p["id"] or not friends(p,other): continue
		var severity := 3+posmod((str(other["id"])+"/integrity").hash(),10)
		interact(p,other,day,-severity,false,false,not bool(c.get("_world_generation_active",false)))

static func reputation_willing(a: Dictionary,b: Dictionary,day: int,session: int) -> bool:
	if reputation(b)>=30.0: return true
	return posmod(("%s/%s/%d/%d/reputation" % [a["id"],b["id"],day,session]).hash(),100)>=65

static func club_id(p: Dictionary) -> String:
	# Hidden alternate accounts must not advertise their owner's club.
	if bool(p.get("is_alias",false)) or str(p.get("id","")).begins_with("npc_alt_"): return ""
	return str(p.get("career_life",{}).get("club",""))

static func same_club(a: Dictionary,b: Dictionary) -> bool:
	var club := club_id(a)
	return not club.is_empty() and club==club_id(b)

static func _social_id(p: Dictionary) -> String:
	var id := str(p.get("id",""))
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()==4: return "npc_"+parts[2]
	return id

static func bond(a: Dictionary,b: Dictionary) -> Dictionary:
	var life: Dictionary = a.get("career_life",{})
	var saved = life.get("social_bonds",{})
	var record = saved.get(_social_id(b),{}) if saved is Dictionary else {}
	if record is Dictionary and not record.is_empty():
		var status := str(record.get("status","CONTACT"))
		return {"trust":clampi(int(record.get("trust",40)),0,100),"tension":clampi(int(record.get("tension",0)),0,100),"games":maxi(0,int(record.get("games",0))),"wins":clampi(int(record.get("wins",0)),0,maxi(0,int(record.get("games",0)))),"conflicts":maxi(0,int(record.get("conflicts",0))),"last_day":maxi(0,int(record.get("last_day",0))),"cooldown":maxi(0,int(record.get("cooldown",0))),"since":maxi(0,int(record.get("since",0))),"status":status if status in ["FRIEND","FORMER","CONTACT"] else "CONTACT"}
	var other: Dictionary = b.get("career_life",{})
	var score := mini(int(life.get("relations",{}).get(_social_id(b),0)),int(other.get("relations",{}).get(_social_id(a),0)))
	var club := str(life.get("club",""))
	var teammate := not club.is_empty() and club==str(other.get("club","")) and score>=0
	return {"trust":clampi(40+score*5+(15 if teammate else 0),0,100),"tension":maxi(0,-score*7),"games":0,"wins":0,"conflicts":0,"last_day":0,"cooldown":0,"since":0,"status":"FRIEND" if score>=2 or teammate else "CONTACT"}

# Internal matchmaking callers may reuse the bond they just read. It is never
# cached across calls or mutations; all legacy hostility checks remain intact.
static func friends(a: Dictionary,b: Dictionary,known_bond: Dictionary = {}) -> bool:
	if _social_id(a)==_social_id(b):
		return false
	var life: Dictionary = a.get("career_life",{})
	var other: Dictionary = b.get("career_life",{})
	# A saved bond is authoritative; legacy scores are the migration fallback.
	if life.get("social_bonds",{}) is Dictionary and life.get("social_bonds",{}).has(_social_id(b)):
		return str((bond(a,b) if known_bond.is_empty() else known_bond)["status"])=="FRIEND"
	if int(life.get("relations",{}).get(_social_id(b),0))<0 or int(other.get("relations",{}).get(_social_id(a),0))<0:
		return false
	return str((bond(a,b) if known_bond.is_empty() else known_bond)["status"])=="FRIEND"

# Preserve explicit feuds, including old saves without a detailed bond.
static func compatible(a: Dictionary,b: Dictionary,known_bond: Dictionary = {}) -> bool:
	var life: Dictionary = a.get("career_life",{})
	if not life.get("social_bonds",{}).has(_social_id(b)):
		var other: Dictionary = b.get("career_life",{})
		if int(life.get("relations",{}).get(_social_id(b),0))<0 or int(other.get("relations",{}).get(_social_id(a),0))<0:
			return false
	var row := bond(a,b) if known_bond.is_empty() else known_bond
	return int(row["tension"])<55 and str(row["status"])!="FORMER"

static func _store(a: Dictionary,b: Dictionary,row: Dictionary) -> void:
	var life: Dictionary = a["career_life"]
	if not life.get("social_bonds",{}) is Dictionary or not life.has("social_bonds"):
		life["social_bonds"] = {}
	life["social_bonds"][str(b["id"])] = row if row.is_read_only() else row.duplicate(true)

# Explicit events: party matches count once, other contacts do not inflate stats.
# A bad match can cause tension, but old friends need repeated friction to split.
static func interact(a: Dictionary,b: Dictionary,day: int,delta: int,played: bool=false,won: bool=false,remember: bool=true) -> String:
	if a["id"]==b["id"]:
		return ""
	var row := bond(a,b)
	var before := str(row["status"])
	var before_tension := int(row["tension"])
	row["last_day"] = day
	if played:
		row["games"] = int(row["games"])+1
		row["wins"] = int(row["wins"])+int(won)
	if delta<0:
		row["conflicts"] = int(row["conflicts"])+1
		row["tension"] = clampi(int(row["tension"])+absi(delta)*9,0,100)
		row["trust"] = clampi(int(row["trust"])+delta*5,0,100)
	elif delta>0:
		row["trust"] = clampi(int(row["trust"])+delta*4,0,100)
		row["tension"] = maxi(0,int(row["tension"])-delta*6)
	if before=="FRIEND" and (int(row["trust"])<=20 or int(row["tension"])>=80):
		row["status"] = "FORMER"
		row["cooldown"] = day+14
	elif before!="FRIEND" and day>=int(row["cooldown"]) and int(row["trust"])>=60 and int(row["tension"])<=25:
		row["status"] = "FRIEND"
		row["since"] = day
		row["cooldown"] = 0
	# bond() returns a fresh scalar record. A later interaction replaces it.
	row.make_read_only()
	_store(a,b,row)
	_store(b,a,row)
	if remember and (before!=str(row["status"]) or before_tension<55 and int(row["tension"])>=55 or before_tension>25 and int(row["tension"])<=25):
		BondMemory.observe(a,b,day,{"status":before,"tension":before_tension},row,"CONTACT")
	if before=="FRIEND" and row["status"]=="FORMER": PublicFriends.revoke(a,b,day)
	return str(row["status"]) if before!=str(row["status"]) else ""

static func friction(a: Dictionary,b: Dictionary) -> float:
	var ids: Array=[str(a["id"]),str(b["id"])]
	ids.sort()
	return float(posmod(("%s/%s/bond-friction"%ids).hash(),100))/100.0

# Only a neglected friendship can fade; review one edge, once per month.
# Strong friendships and current clubmates have substantially more patience.
static func review(a: Dictionary,b: Dictionary,day: int,remember: bool=true) -> String:
	var row := bond(a,b)
	if row["status"]!="FRIEND" or day-int(row["last_day"])<60: return ""
	var club := str(a.get("career_life",{}).get("club",""))
	if not club.is_empty() and club==str(b.get("career_life",{}).get("club","")): return ""
	var gap := absi(int(a.get("elo",0))-int(b.get("elo",0)))
	var patience := 120 if int(row["games"])>=10 or int(row["trust"])>=85 else 75
	if day-int(row["last_day"])<patience: return ""
	var before_tension := int(row["tension"])
	var loss := 3+int(gap>1000)*2+int(friction(a,b)>0.75)*2
	row["trust"]=maxi(0,int(row["trust"])-loss)
	# Drifting apart is not a feud: tension cools, and reconciliation is possible.
	row["tension"]=maxi(0,int(row["tension"])-3)
	var event := ""
	if int(row["trust"])<38:
		row["status"]="FORMER"
		row["cooldown"]=day+14
		event="FORMER"
	# bond() returns a fresh scalar record. A later interaction replaces it.
	row.make_read_only()
	_store(a,b,row)
	_store(b,a,row)
	if remember and (event=="FORMER" or before_tension>25 and int(row["tension"])<=25):
		BondMemory.observe(a,b,day,{"status":"FRIEND","tension":before_tension},row,"REVIEW")
	if event=="FORMER": PublicFriends.revoke(a,b,day)
	return event

static func can_group(a: Dictionary,b: Dictionary,day: int,known_bond: Dictionary = {}) -> bool:
	if not friends(a,b,known_bond):
		return false
	var row := bond(a,b) if known_bond.is_empty() else known_bond
	return int(row["tension"])<55 and day>=int(row["cooldown"])

# After a good game an unfamiliar teammate can suggest a short run.
# The same pair gets one decision per session, even on repeated UI reads.
static func rematch_pair(row: Dictionary,day: int,session: int,a: String,b: String) -> bool:
	var age:=day-int(row.get("last_day",-10))
	if age<0 or age>2 or int(row.get("games",0))<1 or int(row.get("wins",0))<1: return false
	if int(row.get("trust",0))<44 or int(row.get("tension",0))>=15 or row.get("status")!="CONTACT": return false
	var key:="%s/%s/%d/%d/replay"%[a if a<b else b,b if a<b else a,day,session]
	return posmod(key.hash(),100)<(12+mini(3,int(row.games))*4)/(age+1)

# Stable daily friend preference, rotating session windows and mutual compatibility.
# Groups are proposals from available players, not reservations until admitted.
static func form(players: Array,day: int,minute: int,c: Dictionary = {}) -> Array:
	# A duplicated slot or UID is ambiguous, not a second eligible player.
	# Reject both copies before choosing partners; never overwrite one owner.
	var counts := {}
	# Resolve each slot's immutable account once for this synchronous proposal.
	# Empty is a permanent ambiguity marker, never a valid account UID.
	var slots := {}
	var first_rows: Dictionary={}
	for raw in players:
		if not raw is Dictionary: continue
		var uid := RankedContacts.uid(raw)
		var id := str(raw.get("id",""))
		if uid.is_empty() or id.is_empty(): continue
		counts[uid]=int(counts.get(uid,0))+1
		if slots.has(id):
			slots[id]=""
		else:
			slots[id]=uid
			first_rows[id]=raw
	# Slots are now unique strings. Godot can sort them directly without
	# dispatching a GDScript comparison for every pair of full profiles.
	var ordered: Array=[]
	for id in first_rows:
		var uid: String=slots[id]
		if not uid.is_empty() and counts[uid]==1: ordered.append(id)
	ordered.sort()
	var by_id := {}
	var by_uid := {}
	var clubs := {}
	for id in ordered:
		var p: Dictionary=first_rows[id]
		by_id[id] = p
		by_uid[slots[id]]=p
		var club := club_id(p)
		if not club.is_empty():
			if not clubs.has(club):
				clubs[club] = []
			clubs[club].append(id)
	var planned := LinkPlans.partners(c,day,minute,by_id)
	if not planned.is_empty():
		# Stable partition of the already sorted IDs.
		var priority: Array=[]
		var ordinary: Array=[]
		for id in ordered:
			if planned.has(id): priority.append(id)
			else: ordinary.append(id)
		ordered=priority+ordinary
	var taken := {}
	var taken_owners := {}
	var groups: Array = []
	var session := floori(float(minute)/240.0)
	for id: String in ordered:
		var host: Dictionary=by_id[id]
		var host_owner := _social_id(host)
		if taken.has(id) or taken_owners.has(host_owner):
			continue
		var key := "%s/%d/%d/npc-party-v2" % [id,day,session]
		var roll := posmod(key.hash(),100)
		# A modest extra opportunity to initiate a club session, not a
		# guaranteed party. The extra roll may only recruit clubmates.
		var club_only := roll>=PARTY_INITIATIVE and not planned.has(id)
		if not planned.has(id) and (roll>=PARTY_INITIATIVE+CLUB_INITIATIVE_BONUS or (club_only and club_id(host).is_empty())):
			continue
		var primary := RankedContacts.original(host)
		var contacts: Array=RankedContacts.slots(c,host,by_uid,day)
		for source in [RankedContacts.social(host).get("friends",[]),clubs.get(club_id(host),[]) if primary else [],planned.get(id,[])]:
			if not source is Array: continue
			for member in source:
				if not member in contacts: contacts.append(member)
		var ranked: Array = []
		var checked := {}
		for raw in contacts:
			var member := str(raw)
			if member==id or taken.has(member) or not by_id.has(member) or checked.has(member):
				continue
			checked[member]=true
			var person: Dictionary = by_id[member]
			var owner := _social_id(person)
			if host_owner==owner or taken_owners.has(owner): continue
			var teammate := primary and RankedContacts.original(person) and same_club(host,person)
			if club_only and not teammate: continue
			var gap := absf(float(host["elo"])-float(person["elo"]))
			# An out-of-range contact cannot enter the ranked list, so avoid
			# constructing a bond or validating its chemistry record.
			if not rating_compatible(int(host["elo"]),int(person["elo"])): continue
			var row := RankedContacts.row(c,host,person,day)
			var affinity := clampf(50.0+(float(row["trust"])-40.0)*0.45-float(row["tension"])*0.35,25.0,85.0)
			var planned_pair: bool=member in planned.get(id,[])
			if row["status"]=="FORMER" or int(row["tension"])>=55 or int(row["cooldown"])>day: continue
			if row["status"]!="FRIEND" and not teammate and not planned_pair and not (int(row["games"])>=5 and affinity>=56.0):
				if day<=0 or c.get("_world_generation_active",false) or not rematch_pair(row,day,session,slots[id],slots[member]): continue
			if not reputation_willing(host,person,day,session): continue
			var score := float(row["trust"])*2.0-float(row["tension"])*2.0+minf(30.0,float(row["games"]))-gap/100.0+float(posmod((key+member).hash(),25))+(affinity-50.0)*1.25
			score+=(reputation(person)-50.0)*0.6
			if teammate: score+=CLUB_PARTNER_PREFERENCE
			if planned_pair: score+=1000.0
			ranked.append({"id":member,"score":score})
		ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a["score"])>float(b["score"]) if a["score"]!=b["score"] else str(a["id"])<str(b["id"]))
		var group: Array = [host]
		var limit := int(planned[id].size()) if planned.has(id) else (3 if posmod((key+"/size").hash(),100)<40 else 2)
		for option in ranked:
			var person: Dictionary = by_id[option["id"]]
			# The host's forward bond, gap and willingness already passed in
			# this proposal. Check reverse consent and each additional member.
			if not reputation_willing(person,host,day,session): continue
			var allowed := true
			for i in range(1,group.size()):
				var existing: Dictionary=group[i]
				var row := RankedContacts.row(c,existing,person,day)
				if _social_id(existing)==_social_id(person) or not reputation_willing(existing,person,day,session) or not reputation_willing(person,existing,day,session) or row["status"]=="FORMER" or int(row["tension"])>=55 or int(row["cooldown"])>day or not rating_compatible(int(existing["elo"]),int(person["elo"])):
					allowed=false
					break
			if not allowed:
				continue
			group.append(person)
			if group.size()==limit:
				break
		if group.size()>1:
			for member in group:
				taken[str(member["id"])]=true
				taken_owners[_social_id(member)]=true
			groups.append(group)
	return groups

static func ids(group: Array) -> Array:
	return group.map(func(p: Dictionary) -> String: return str(p["id"]))

static func take(groups: Array,pool: Array,slots: int,rng: RandomNumberGenerator) -> Array:
	# No possible selection, and therefore no RNG draw or roster indexing.
	if groups.is_empty() or slots<0: return []
	var eligible: Array = []
	var present := {}
	for p in pool:
		present[str(p["id"])] = true
	for group in groups:
		if group.size() > slots:
			continue
		if group.all(func(p: Dictionary) -> bool: return present.has(str(p["id"]))):
			eligible.append(group)
	if eligible.is_empty():
		return []
	var selected: Array = eligible[rng.randi_range(0,eligible.size()-1)]
	for p in selected:
		pool.erase(p)
	return selected.duplicate()

static func number(lobby: Dictionary,id: String) -> int:
	var groups: Array = lobby.get("party_groups",[]) if lobby.get("party_groups",[]) is Array else []
	if groups.is_empty() and lobby.get("party_ids",[]) is Array and not lobby.get("party_ids",[]).is_empty():
		groups = [["you"]+lobby["party_ids"]]
	for i in range(groups.size()):
		if groups[i] is Array and id in groups[i]:
			return i+1
	return 0

static func label(lobby: Dictionary,id: String) -> String:
	var n := number(lobby,id)
	return "[P%d] " % n if n>0 else ""

static func tint(lobby: Dictionary,id: String,fallback: Color) -> Color:
	var n := number(lobby,id)
	var colors := [Color("#73c7ff"),Color("#d9a1ff"),Color("#f6cf73"),Color("#7de3aa")]
	return colors[(n-1)%colors.size()] if n>0 else fallback

# Pin the group to a team and minimize average Elo difference.
static func balance(players: Array,members: Array) -> Array:
	# This solver only accepts complete 5v5 lobbies, as before.
	if players.size()!=10: return []
	var a: Array = []
	var rest: Array = []
	var ratings := PackedFloat64Array()
	var total := 0.0
	var fixed_sum := 0.0
	for p in players:
		var elo := float(p["elo"])
		total += elo
		if str(p["id"]) in members:
			a.append(p)
			fixed_sum += elo
		else:
			rest.append(p)
			ratings.append(elo)
	if a.size()>5: return []
	# Optional native kernel: the normal game does not require the extension.
	# Use the same input order and validate all returned slots before applying.
	if ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"compute"):
		var packed := PackedFloat64Array()
		packed.resize(20)
		for i in range(10):
			packed[i] = float(players[i]["elo"])
			packed[10+i] = float(str(players[i]["id"]) in members)
		var result = ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",0,packed)
		if result is PackedFloat64Array and result.size()==10:
			var ours: Array = []
			var theirs: Array = []
			var used := 0
			for i in range(10):
				var value: float = result[i]
				if not is_finite(value) or value<0.0 or value>=10.0 or value!=floorf(value): break
				var idx := int(value)
				if used & (1<<idx): break
				if i>=5 and packed[10+idx]==1.0: break
				used |= 1<<idx
				if i<5: ours.append(players[idx])
				else: theirs.append(players[idx])
			if used==1023: return [ours,theirs]
	# Enumerate only masks of the required cardinality, in the same ascending
	# numeric order as the exhaustive original. Sum in the same Float64 order.
	# Keep the first equal-gap solution. Build arrays only for the final winner.
	var need := 5-a.size()
	var mask := (1<<need)-1
	var best_mask := -1
	var best_gap := INF
	while mask<(1<<rest.size()):
		var sum := fixed_sum
		for i in range(rest.size()):
			if mask & (1<<i): sum += ratings[i]
		var gap := absf(2.0*sum-total)
		if gap<best_gap:
			best_gap=gap
			best_mask=mask
		if mask==0: break
		# Gosper's next combination, without division or floating-point math.
		var low := mask & -mask
		var ripple := mask+low
		var shift := 2
		while low>1:
			low >>= 1
			shift += 1
		mask = ripple | ((ripple ^ mask)>>shift)
	if best_mask<0: return []
	var ours := a.duplicate()
	var theirs: Array = []
	for i in range(rest.size()):
		if best_mask & (1<<i): ours.append(rest[i])
		else: theirs.append(rest[i])
	return [ours,theirs]
