extends SceneTree
# Compare the real synchronous queue refresh with its frozen pre-index search.
# No world generation, match result fabrication or game-day simulation.
const LFG=preload("res://scripts/underground_lfg.gd")
const Accounts=LFG.Accounts
const Parties=LFG.Parties
const Activity=LFG.Activity
const Personality=LFG.Personality
const Decisions=LFG.Decisions
const ROLES=LFG.ROLES
const MAX_GROUPS=LFG.MAX_GROUPS
const POST_COOLDOWN=LFG.POST_COOLDOWN

func _fixture(n: int,seed_value: int,kind: int) -> Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var people:Array=[]
	var entries:Dictionary={}
	var groups:Dictionary={}
	var cooldown:Dictionary={}
	var day:=30+seed_value%3
	var minute:=1080
	var now:=(day-1)*1440+minute
	var c={"day":day,"calendar":{"minute":minute},"faceit_players":people,"shared_faceit_queue":{"entries":entries},"faceit_accounts":{"account_schema_v5":true,"account_schema_v4":true,"own":{},"npc":{},"active":""},"underground_lfg":{"groups":groups,"cooldown":cooldown,"tick":-1}}
	for i in n:
		var id:="npc_%04d"%i
		var elo:=rng.randi_range(650,4500)
		if kind==4: elo=[999,1000,1999,2000,2999,3000][i%6]
		people.append({"id":id,"elo":elo,"name":id,"community_reputation":rng.randi_range(22,75),"condition":{"fatigue":float(i%90)},"career_life":{},"preferred_role":["RIFLER","ENTRY","AWP","IGL","SUPPORT"][i%5]})
		entries[id]={"since":now-20,"until":now+30}
		if kind>=3:
			if i%17==0: people.back()["faceit_no_account"]=true
			if i%19==0: cooldown[id]=now+5
			if i%23==0: entries[id]["until"]=now-1
			if i%29==0: people.back()["retired_day"]=day-1
		if i<kind*2 and kind>0:
			groups[id]={"members":[id],"target":LFG.desired_size(id,day,minute),"phase":"OPEN","role":"RIFLER","posted":now-15,"until":now+20,"matches":0}
	if kind>=4 and n>=16:
		# Old malformed or overlapping advertisements must still be repaired by
		# the same prune and membership logic, not admitted as standalone slots.
		groups["legacy-duplicate"]={"members":["npc_0001","npc_0001"],"phase":"QUEUED","until":now+15}
		groups["legacy-row"]=["malformed"]
		groups["old-partial"]={"members":["npc_0010","npc_0011"],"target":3,"phase":"OPEN","role":"AWP","posted":now-20,"until":now+10,"recruit_until":now-1,"matches":1}
		groups["queued-reservation"]={"members":["npc_0012","npc_0013"],"phase":"QUEUED","role":"AWP","posted":now-20,"until":now+25,"ready_at":now-5,"matches":0}
		c["faceit_moderation"]={"bans":{"npc_0003":day+1}}
	return c

func _initialize() -> void:
	var checks:=0
	for n in [8,64,160,320]:
		for k in range(12):
			for kind in range(6):
				var before:=_fixture(n,k*43+kind,kind)
				var after:=before.duplicate(true)
				var day:int=before.day
				# Poll twice at the same tick, then once at a new tick, keeping
				# every original group's expiry and deterministic hash inputs.
				for step in [0,0,1]:
					var minute:int=1080+int(step)*15
					before.calendar.minute=minute
					after.calendar.minute=minute
					_reference_refresh(before,before.shared_faceit_queue.entries,day,minute,100+step)
					LFG.refresh(after,after.shared_faceit_queue.entries,day,minute,100+step)
					assert(before==after and JSON.stringify(before,"",false,true)==JSON.stringify(after,"",false,true),"LFG refresh differs %d/%d/%d/%d"%[n,k,kind,step])
					checks+=1
		print("LFG_REFRESH_PHASE queue=",n," compared=",checks)
	print("PASS LFG refresh complete career and insertion-order serialization parity: ",checks)
	quit()

# Reference is the previous refresh loop; helper semantics remain shared.
static func _reference_refresh(c: Dictionary,entries: Dictionary,day: int,minute: int,tick: int,dispatch: Variant=null) -> void:
	var now:=(day-1)*1440+minute
	LFG.prune(c,entries,now)
	var s:=LFG.state(c)
	if int(s["tick"])==tick: return
	s["tick"]=tick
	for id in s["cooldown"].keys():
		if int(s["cooldown"][id])<=now: s["cooldown"].erase(id)
	var by_id: Dictionary={}
	var aliases:=Accounts.aliases_by_owner(c)
	for p in LFG._queue_owners(c,entries,dispatch):
		var id:=str(p.get("id",""))
		if entries.has(id) and now<int(entries[id].get("until",0)) and LFG._available(c,p,day,aliases): by_id[id]=p
	# Resolve the preference once per eligible account for this refresh.
	var targets: Dictionary={}
	for id in by_id: targets[id]=LFG.desired_size(str(id),day,minute)
	# Existing advertisements are authoritative. Only real queue arrivals
	# can answer; reopening LINK cannot create or reroll a proposal.
	for key in s["groups"].keys():
		var row: Dictionary=s["groups"][key]
		var members: Array=row["members"]
		var phase:=str(row["phase"])
		if phase in ["PLAYING","BREAK"]: continue
		if not members.all(func(id): return by_id.has(id)):
			LFG._drop(s,str(key),now)
			continue
		if phase=="QUEUED":
			if members.size()!=LFG.target_size(row) or not LFG._valid_group(members.map(func(id): return by_id[id])):
				LFG._drop(s,str(key),now)
			continue
		if phase!="OPEN": continue
		if not LFG._valid_group(members.map(func(id): return by_id[id])):
			LFG._drop(s,str(key),now)
			continue
		# Repair old complete OPEN rows before recruitment; never overfill a duo.
		if members.size()>=LFG.target_size(row):
			row["phase"]="BREAK"
			row["ready_at"]=now+LFG.captain_delay(str(members[0]),now)
			row["until"]=int(row["ready_at"])+Decisions.waiting_budget(str(members[0]))
			row.erase("recruit_until")
			continue
		if members.size()==2 and LFG.target_size(row)==3 and now>=int(row.get("recruit_until",int(row["until"])-15)):
			row["target"]=2
			row["phase"]="QUEUED"
			row["ready_at"]=now
			row.erase("recruit_until")
			continue
		if now<=int(row["posted"]): continue
		var leader: Dictionary=by_id[members[0]]
		var taken:=LFG.locked(c)
		var best: String=""
		var best_score: float=-INF
		for raw in by_id:
			var id:=str(raw)
			if taken.has(id) or s["cooldown"].has(id) or id in row.get("excluded",[]) or int(targets[id])!=LFG.target_size(row): continue
			var p: Dictionary=by_id[id]
			if not LFG.compatible_elo(int(leader["elo"]),int(p["elo"])): continue
			var bond:=Parties.bond(leader,p)
			if not Parties.compatible(leader,p,bond) or not Parties.compatible(p,leader): continue
			if not Parties.reputation_willing(leader,p,day,tick) or not Parties.reputation_willing(p,leader,day,tick): continue
			var fits := true
			# The leader was just checked both ways. Test any other members.
			for member_index in range(1,members.size()):
				var peer: Dictionary=by_id[members[member_index]]
				if not LFG._valid_group([peer,p]) or not Parties.reputation_willing(peer,p,day,tick) or not Parties.reputation_willing(p,peer,day,tick):
					fits=false
					break
			if not fits: continue
			var role_fit:=str(p.get("preferred_role","RIFLER"))==str(row["role"])
			var fatigue:=maxf(float(leader.get("condition",{}).get("fatigue",0.0)),float(p.get("condition",{}).get("fatigue",0.0)))
			var distance:=absi(int(leader["elo"])-int(p["elo"]))
			var personality: Dictionary=Personality.traits(id)
			var sociability: float=(float(personality["sociability"])-50.0)*0.003
			var chance:=clampf(0.22+sociability+(0.10 if role_fit else 0.0)+(float(bond["trust"])-40.0)*0.004+(Parties.reputation(p)-50.0)*0.002-float(distance)*0.00035-maxf(0.0,fatigue-45.0)*0.004,0.04,0.62)
			if LFG._roll("%s/%s/%d/lfg-answer"%[key,id,tick])>=chance: continue
			var score:=float(bond["trust"])-float(bond["tension"])-float(distance)*0.10+(15.0 if role_fit else 0.0)+Parties.reputation(p)*0.25
			if score>best_score or (score==best_score and id<best):
				best=id
				best_score=score
		if not best.is_empty():
			members.append(best)
			row["until"]=mini(int(row["until"]),int(entries[best]["until"]))
			if members.size()==LFG.target_size(row):
				# All have consented. Stop collecting solo entries and start
				# the shared search only after the captain's preparation.
				row["phase"]="BREAK"
				row.erase("recruit_until")
				row["ready_at"]=now+LFG.captain_delay(str(members[0]),now)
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
	var used:=LFG.locked(c)
	var ids:=by_id.keys()
	# Same initial order and comparator (including equal-hash ties).
	# Calculate each deterministic roll once, not twice per comparison.
	var order_rolls: Dictionary={}
	for id in ids: order_rolls[id]=LFG._roll("%s/%d/lfg-order"%[id,tick])
	ids.sort_custom(func(a,b): return order_rolls[a]<order_rolls[b])
	for raw in ids:
		if s["groups"].size()>=capacity: break
		var id:=str(raw)
		if used.has(id) or s["groups"].has(id) or s["cooldown"].has(id) or now+15>=int(entries[id]["until"]): continue
		var p: Dictionary=by_id[id]
		var kind:=Activity.category(p)
		var traits:=Personality.traits(id)
		var chance: float=(0.035 if kind in ["T1","T2","T3"] else 0.12)*lerpf(0.65,1.35,float(traits["sociability"])/100.0)
		if LFG._roll("%s/%d/lfg-post"%[id,tick])>=chance: continue
		# Do not lock an isolated player behind an advert with no possible reply.
		var target := int(targets[id])
		var nearby:=0
		for other in by_id:
			if other!=id and not used.has(other) and not s["cooldown"].has(other) and int(targets[other])==target and LFG.compatible_elo(int(p["elo"]),int(by_id[other]["elo"])):
				nearby+=1
				if nearby>=target-1: break
		if nearby<target-1: continue
		var roles:=ROLES.duplicate()
		roles.erase(str(p.get("preferred_role","RIFLER")))
		var desired: String=roles[posmod(("%s/%d/lfg-role"%[id,tick]).hash(),roles.size())]
		s["groups"][id]={"members":[id],"target":target,"phase":"OPEN","role":desired,"posted":now,"until":mini(now+45,int(entries[id]["until"])),"matches":0}
		s["cooldown"][id]=now+POST_COOLDOWN
		used[id]=true
