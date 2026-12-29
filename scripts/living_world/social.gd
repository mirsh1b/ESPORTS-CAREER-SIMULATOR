extends "res://scripts/living_world/common.gd"

const SimBatch=preload("res://scripts/simulation_batches.gd")

static func party_match(c: Dictionary, lobby: Dictionary, won: bool, rng: RandomNumberGenerator, known_players: Dictionary = {}, day: int = -1) -> void:
	if lobby.get("party_groups",[]).is_empty():
		return
	var by_id := index(c) if known_players.is_empty() else known_players
	var own := {}
	for p in lobby.get("ours",[]):
		own[str(p.get("id",""))] = true
	for group in lobby.get("party_groups",[]):
		if not group is Array or group.size()<2:
			continue
		var victory := won == own.has(str(group[0]))
		for i in range(group.size()):
			for j in range(i+1,group.size()):
				var a := Schema.live_owner(str(group[i]))
				var b := Schema.live_owner(str(group[j]))
				if not by_id.has(a) or not by_id.has(b):
					continue
				var person: Dictionary = by_id[a]
				var mate: Dictionary = by_id[b]
				var stress := NPCParties.friction(person,mate)
				var row := NPCParties.bond(person,mate)
				var chance := 0.18+stress*0.20+float(row["tension"])*0.003
				var delta := 1 if victory else (-2 if rng.randf()<chance else 0)
				_social_link(c,person,mate,delta,day if day>=0 else int(c.get("day",1)),true,victory)

# Legacy ordering remains authoritative when aliases/keys or Elo values are
# ambiguous. Only ordinary well-formed rosters use the primitive sort.
static func _social_order_legacy(by_id: Dictionary) -> Array:
	var ordered := by_id.values()
	ordered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["elo"]) < int(b["elo"]) if int(a["elo"])!=int(b["elo"]) else str(a["id"])<str(b["id"]))
	return ordered

static func _social_order(by_id: Dictionary) -> Array:
	var size:=by_id.size()
	if size<2: return by_id.values()
	# Even at the signed 32-bit array-slot bound, (1e9+1)*size
	# fits in signed 64 bits. Large retired populations use the same path.
	if size>2147483647: return _social_order_legacy(by_id)
	var ids:=by_id.keys()
	for id in ids:
		if not id is String: return _social_order_legacy(by_id)
	ids.sort()
	var keys: Array[int]=[]
	keys.resize(size)
	for slot in range(size):
		var id: String=ids[slot]
		var row: Variant=by_id[id]
		if not row is Dictionary or not row.get("id") is String or row["id"]!=id: return _social_order_legacy(by_id)
		var elo: Variant=row.get("elo")
		if not (elo is int or elo is float) or not is_finite(float(elo)) or absf(float(elo))>1000000000.0: return _social_order_legacy(by_id)
		# A lexical ID rank breaks ties identically to the original
		# comparator. The bounded product fits exactly in a signed int.
		keys[slot]=int(elo)*size+slot
	keys.sort()
	var ordered: Array=[]
	ordered.resize(size)
	for slot in range(size): ordered[slot]=by_id[ids[posmod(keys[slot],size)]]
	return ordered

# Sparse, deterministic social activity. Preserve close friendships and let
# acquaintances slowly grow or former friends reconcile after cooling down.
static func social_day(c: Dictionary, day: int, known_players: Dictionary = {}, tree: SceneTree = null) -> void:
	var rng := _rng("npc-friendships-v2-%d" % day)
	var by_id := index(c) if known_players.is_empty() else known_players
	var ordered:=_social_order(by_id)
	var slice_started := Time.get_ticks_usec()
	for i in range(ordered.size()):
		if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
			await tree.process_frame
			slice_started = Time.get_ticks_usec()
		var a: Dictionary = ordered[i]
		var life: Dictionary = a["career_life"]
		var records: Dictionary = life.get("social_bonds",{})
		# Inactivity and retirement never erase a social bond. Relationship state
		# remains in the person's lifetime graph; active peers can still reconcile.
		if day%28==0:
			var self_id:=str(a["id"])
			var ids:=records.keys()
			var cursor:=0
			var batch:=SimBatch.enabled and SimBatch.clock_batches
			while cursor<ids.size():
				if tree!=null and Time.get_ticks_usec()-slice_started>=4000:
					await tree.process_frame
					slice_started=Time.get_ticks_usec()
				# Skip only definite non-candidates. Resume from live records
				# after a review or a frame boundary, keeping the key snapshot.
				if batch and ids.size()-cursor>=16:
					var stop:=mini(cursor+256,ids.size())
					var next:=SimBatch.run(ids,[SimBatch.SOCIAL_REVIEW,records,by_id,self_id,day,cursor,stop])
					if next.size()==1 and next[0]>=cursor and next[0]<=stop and next[0]==int(next[0]):
						cursor=int(next[0])
						if cursor==stop: continue
					else:
						batch=false
				var id: Variant=ids[cursor]
				cursor+=1
				if self_id>=str(id) or not by_id.has(id): continue
				var mate: Dictionary=by_id[id]
				# review() can only act on a friendship inactive for 60+
				# days. Leave missing, legacy and alias bonds to bond(), which
				# can infer friendship from the two relation scores instead.
				var saved: Variant=records.get(id)
				if id is String and mate.get("id")==id and not id.begins_with("npc_alt_") and saved is Dictionary and not saved.is_empty():
					if str(saved.get("status","CONTACT"))!="FRIEND" or day-maxi(0,int(saved.get("last_day",0)))<60: continue
				if NPCParties.review(a,mate,day,not bool(c.get("_world_generation_active",false)))=="FORMER":
					var state: Dictionary=c.get("living_world",{})
					_note(state,a,day,"%s drifted apart from %s."%[a["name"],mate["name"]])
					_note(state,mate,day,"%s drifted apart from %s."%[mate["name"],a["name"]])
		if rng.randf()>=0.045:
			continue
		# Both sources already have unique keys. Preserve the union's order
		# without rebuilding a third hash table for each social visit.
		var relations: Dictionary=life["relations"]
		var contacts: Array=relations.keys()
		for id in records:
			if not relations.has(id): contacts.append(id)
		contacts.sort()
		var candidates: Array = contacts.filter(func(id: Variant) -> bool: return by_id.has(str(id)))
		if not candidates.is_empty() and rng.randf()<0.8:
			var b: Dictionary = by_id[str(candidates[rng.randi_range(0,candidates.size()-1)])]
			var row := NPCParties.bond(a,b)
			if day<int(row["cooldown"]):
				continue
			var chance := 0.09+NPCParties.friction(a,b)*0.13+float(row["tension"])*0.003
			var conflict := NPCParties.friends(a,b) and rng.randf()<chance
			# Only the already selected real social visit may carry a private rumor.
			# No extra interaction, random draw, relationship change or global fan-out.
			var trusted:=not conflict and int(row["trust"])>=55 and int(row["tension"])<=25 and NPCParties.friends(a,b,row) and NPCParties.friends(b,a)
			if trusted and day>0 and not bool(c.get("_world_generation_active",false)):
				Suspicion.conversation(c,str(a["id"]),str(b["id"]),"visit:%s:%s:%d"%[a["id"],b["id"],day],day,true)
			_social_link(c,a,b,-2 if conflict else 2,day)
			if trusted and not bool(c.get("_world_generation_active",false)):
				PublicFriends.consider(a,b,day)
				WallReactions.visit(a,b,day)
				WallReactions.visit(b,a,day)
		else:
			var b: Dictionary = ordered[rng.randi_range(maxi(0,i-35),mini(ordered.size()-1,i+35))]
			if a["id"]!=b["id"]:
				_social_link(c,a,b,2,day)

static func _dissolve(s: Dictionary, by_id: Dictionary, id: String, day: int) -> void:
	if not s["mixes"].has(id):
		return
	var mix: Dictionary = s["mixes"][id]
	for member in mix["roster"]:
		if not by_id.has(member): continue
		var p: Dictionary = by_id[member]
		p["career_life"]["mix"] = ""
		_note(s, p, day, "%s disbanded." % mix["name"])
	s["mixes"].erase(id)
	s["disbanded"] = int(s["disbanded"]) + 1

static func _review_mixes(s: Dictionary, by_id: Dictionary, day: int, rng: RandomNumberGenerator, c: Dictionary = {}) -> void:
	for id in s["mixes"].keys():
		var mix: Dictionary = s["mixes"][id]
		var members: Array = mix["roster"]
		var registered:=false
		for entry in c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{}).get("teams",[]):
			if str(entry.get("key",""))==str(id): registered=true; break
		if registered: continue
		if members.size()==4 and not mix.has("vacant_since"): mix["vacant_since"]=day
		if members.size()<4 or not members.all(func(member: Variant) -> bool: return by_id.has(member)) or (members.size()==5 and day-int(mix["created"])>=21 and rng.randf()<0.10):
			_dissolve(s, by_id, str(id), day)
	var player_team: Dictionary = c.get("pro_career",{}).get("amateur",{})
	var player_roster: Array=[]
	if c.get("pro_career",{}).get("contract",{}).is_empty() and not bool(player_team.get("archived",false)):
		player_roster=player_team.get("roster",[])+player_team.get("reserves",[])
	var free: Array = by_id.values().filter(func(p: Dictionary) -> bool: return not Staff.is_staff(str(p["id"])) and not p["id"] in player_roster and str(p.get("npc_category",""))!="ATHLETE" and not Special.is_identity(str(p["id"])) and str(p["career_life"]["club"]).is_empty() and str(p["career_life"]["mix"]).is_empty() and p["career_life"]["offer"].is_empty())
	# Open vacancies for at least a week. NPCs use the same rating compatibility
	# as applications and do not recruit a player from another roster.
	for key in s["mixes"].keys():
		var mix: Dictionary=s["mixes"][key]
		if mix["roster"].size()!=4 or day-int(mix.get("vacant_since",day))<7: continue
		var locked:=false
		for entry in c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{}).get("teams",[]):
			if str(entry.get("key",""))==str(key): locked=true; break
		if locked: continue
		var captain: Dictionary=by_id.get(mix["roster"][0],{})
		if captain.is_empty(): continue
		var remaining: Array=[]
		for member in mix["roster"]: remaining.append(by_id[member])
		var missing:=ClubRoles.missing_roles(remaining,mix)
		var best: Dictionary={}
		var score: float=-INF
		for candidate in free:
			var gap:=absf(float(candidate["elo"])-float(captain["elo"]))
			if gap>350.0: continue
			var fit:=0.0
			for role in missing: fit=maxf(fit,ClubRoles.recruitment_bonus(candidate,role))
			var value:=float(captain["career_life"]["relations"].get(candidate["id"],0))*100.0-gap+fit
			if value>score: best=candidate; score=value
		if not best.is_empty():
			mix["roster"].append(best["id"])
			remaining.append(best)
			ClubRoles.stable_plan(remaining,mix)
			best["career_life"]["mix"]=str(key)
			mix.erase("vacant_since")
			free.erase(best)
			_note(s,best,day,"Joined %s."%mix["name"])
		elif day-int(mix.get("vacant_since",day))>=21:
			_dissolve(s,by_id,str(key),day)
	_form_mixes(s,free,day,rng,c,3)

# Use the same recruiting process as the weekly review. Never move a
# contracted player, take a pending recruit or add synthetic opponents.
static func recruit_for_cup(c: Dictionary,start: int,shortfall: int,rookie: bool) -> void:
	var s: Dictionary=c.get("living_world",{})
	if not s.has("next_mix") or s.mixes.size()>=MAX_MIXES or shortfall<=0: return
	var roster=load("res://scripts/amateur_roster.gd")
	var excluded: Array=roster.members(c).duplicate()
	excluded.append_array(roster.draft(c).members)
	if roster.active(c): excluded.append_array(c.pro_career.amateur.get("reserves",[]))
	var free: Array=[]
	for p in c.get("faceit_players",[]):
		var id:=str(p.get("id",""))
		var life: Dictionary=p.get("career_life",{})
		if life.is_empty() or id in excluded or not life.get("offer",{}).is_empty(): continue
		if rookie and Data.tier_for_elo(int(p.get("elo",650)))!="ROOKIE": continue
		if not roster.membership_reason(c,id).is_empty() or roster.Moderation.banned(c,id,start): continue
		if Injuries.blocked(p,start) or not Activity.work_status(p,start,1080).is_empty(): continue
		free.append(p)
	_form_mixes(s,free,start-1,_rng("mix-cup/%d"%start),c,shortfall)

static func _form_mixes(s: Dictionary,free: Array,day: int,rng: RandomNumberGenerator,c: Dictionary,attempts: int,cache_scores: bool=true) -> void:
	for attempt in range(attempts):
		if s["mixes"].size() >= MAX_MIXES or free.size() < 5:
			break
		var captain: Dictionary = free[rng.randi_range(0, free.size() - 1)]
		var members: Array = [captain]
		var candidates: Array = free.filter(func(p: Dictionary) -> bool: return p["id"] != captain["id"] and absf(float(p["elo"]) - float(captain["elo"])) <= 350.0)
		var rel: Dictionary = captain["career_life"]["relations"]
		var authority := {}
		for candidate in candidates:
			authority[candidate["id"]] = Respect.score(c,candidate,0)
		# Scores and role qualifications cannot change during this synchronous
		# selection. Keep the original comparator, including equal scores;
		# ambiguous legacy IDs must keep the original per-row evaluation.
		var base: Dictionary={}
		var cached:=cache_scores
		if cached:
			for candidate in candidates:
				var key: Variant=candidate["id"]
				if not key is String or base.has(key):
					cached=false
					break
				base[key]=float(rel.get(key,0))*100.0-absf(float(candidate["elo"])-float(captain["elo"]))+float(authority[key])*3.0
		if cached:
			candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(base[a["id"]])>float(base[b["id"]]))
		else:
			candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var av := float(rel.get(a["id"], 0)) * 100.0 - absf(float(a["elo"]) - float(captain["elo"])) + float(authority[a["id"]])*3.0
				var bv := float(rel.get(b["id"], 0)) * 100.0 - absf(float(b["elo"]) - float(captain["elo"])) + float(authority[b["id"]])*3.0
				return av > bv)
		if candidates.size() < 4:
			continue
		# Preserve social/ELO ranking, but prefer covering an unfilled
		# specialty over a fifth player of the same role when possible.
		var covered: Dictionary={}
		var captain_role:=ClubRoles.preferred(captain)
		if not captain_role.is_empty(): covered[captain_role]=true
		var bonuses: Dictionary={}
		if cached:
			for candidate in candidates:
				var scores: Dictionary={}
				for role in Roles.ROLES:
					if not covered.has(role): scores[role]=ClubRoles.recruitment_bonus(candidate,role)
				bonuses[candidate["id"]]=scores
		for slot in range(4):
			var pick:=0
			var best_value: float=-INF
			for i in range(candidates.size()):
				var candidate: Dictionary=candidates[i]
				var value:=float(base[candidate["id"]]) if cached else float(rel.get(candidate["id"],0))*100.0-absf(float(candidate["elo"])-float(captain["elo"]))+float(authority[candidate["id"]])*3.0
				var fit:=0.0
				for role in Roles.ROLES:
					if not covered.has(role): fit=maxf(fit,float(bonuses[candidate["id"]][role]) if cached else ClubRoles.recruitment_bonus(candidate,role))
				value+=fit
				if value>best_value:
					best_value=value
					pick=i
			var chosen: Dictionary=candidates.pop_at(pick)
			members.append(chosen)
			var main:=ClubRoles.preferred(chosen)
			if not main.is_empty() and not covered.has(main): covered[main]=true
			else:
				for role in Roles.ROLES:
					if not covered.has(role) and ClubRoles.qualified(chosen,role):
						covered[role]=true
						break
		var id := "mix_%04d" % int(s["next_mix"])
		s["next_mix"] = int(s["next_mix"]) + 1
		var name := "team_%s_%d" % [captain["name"], int(s["next_mix"]) - 1]
		var roster: Array = []
		for p in members:
			free.erase(p)
			roster.append(p["id"])
			p["career_life"]["mix"] = id
			_note(s, p, day, "%s formed %s." % [captain["name"], name])
		s["mixes"][id] = {"name": name, "roster": roster, "created": day, "maps": 0, "wins": 0}
		ClubRoles.stable_plan(members,s["mixes"][id])
		s["created"] = int(s["created"]) + 1

static func _mix_fixtures(s: Dictionary, by_id: Dictionary, day: int, rng: RandomNumberGenerator, c: Dictionary = {}, tree: SceneTree = null, clocked: bool=false,excluded: Array=[]) -> void:
	var event: Dictionary=c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{})
	var format = preload("res://scripts/amateur_format.gd")
	var ids: Array = s["mixes"].keys().filter(func(key):return not format.reserved_mix(event,str(key),day))
	var jobs: Array = []
	var fixtures: Array = []
	var busy:=Activity.faceit_busy_index(c) if clocked else {}
	for id in excluded: busy[Activity.Accounts.owner_id(str(id))]=true
	var claimed: Dictionary={}
	for i in range(0, ids.size() - 1, 2):
		var a: Dictionary = s["mixes"][ids[i]]
		var b: Dictionary = s["mixes"][ids[i + 1]]
		var aa: Array = []
		var bb: Array = []
		for id in a["roster"]:
			if by_id.has(id): aa.append(by_id[id])
		for id in b["roster"]:
			if by_id.has(id): bb.append(by_id[id])
		if aa.size() != 5 or bb.size() != 5:
			continue
		var owners: Dictionary={}
		var conflict:=false
		for person in aa+bb:
			var id:=Activity.Accounts.owner_id(str(person.get("id","")))
			if id.is_empty() or claimed.has(id) or owners.has(id): conflict=true
			owners[id]=true
		if conflict: continue
		# An amateur mix without a healthy five skips this fixture.
		if (aa+bb).any(func(p: Dictionary) -> bool: return Injuries.blocked(p,day)):
			continue
		if clocked and (aa+bb).any(func(p: Dictionary)->bool: return busy.has(str(p["id"])) or not Activity.work_status(p,day,1080).is_empty() or Activity.dm_busy(c,str(p["id"]),day,1080) or Activity.aim_busy(p,day,1080) or not Activity.LifeTime.status(p,day,1080).is_empty() or Activity.personal_day_off(p,day) or Activity.available_fatigue(p,day,1080)>=60.0): continue
		for id in owners: claimed[id]=true
		var map_name: String = Attributes.MAPS[rng.randi_range(0, Attributes.MAPS.size() - 1)]
		var job := Batch.job(aa, bb, map_name, int(rng.randi()))
		ClubRoles.apply_plan(job["lobby"]["ours"],ClubRoles.stable_plan(aa,a))
		ClubRoles.apply_plan(job["lobby"]["theirs"],ClubRoles.stable_plan(bb,b))
		Market.prepare_lobby(job["lobby"],map_name)
		job["lobby"]["chemistry_official"]=true
		Chemistry.freeze(c,job["lobby"],day)
		jobs.append(job)
		fixtures.append({"a": a, "b": b, "aa": aa, "bb": bb})
	var batch := Batch.new()
	var results: Array = []
	if tree!=null:
		results=await batch.run_cooperative(jobs,tree)
	else:
		results=batch.run(jobs)
	for n in range(results.size()):
		var result: Dictionary = results[n]
		var fixture: Dictionary = fixtures[n]
		var a: Dictionary = fixture["a"]
		var b: Dictionary = fixture["b"]
		var won := bool(result["won"])
		if clocked: Activity.reserve_roster(c,result["scoreboard"],day,1080,Activity.LifeTime.map_minutes(int(result["round_count"])),"TEAM MATCH DAY")
		a["maps"] = int(a["maps"]) + 1
		b["maps"] = int(b["maps"]) + 1
		a["wins"] = int(a["wins"]) + int(won)
		b["wins"] = int(b["wins"]) + int(not won)
		for row in result["scoreboard"]:
			var person: Dictionary = by_id[str(row["id"])]
			var life: Dictionary = person["career_life"]
			life["amateur_maps"] = int(life.get("amateur_maps", 0)) + 1
			life["amateur_rating_sum"] = float(life.get("amateur_rating_sum", 0.0)) + float(row["rating"])
			var match_row: Dictionary = row.duplicate()
			match_row["map"] = result.get("map","")
			Chronicle.match_result(person,match_row,day,"AMATEUR")
			Attributes.ProGame.record(Attributes.ensure(person),"AMATEUR",int(result["round_count"]),"SCRIM")
			Attributes.practice(person,str(result["map"]),str(row["role"]),float(row["rating"]),true,"AMATEUR",int(result["round_count"]),day)
			Roles.experience(person,str(row["role"]),0.35)
			Form.update(person,"MATCH",day,float(row["rating"]),won==(int(row["team"])==0),int(result["round_count"]),true)
		Chemistry.record(c,result,day)
		social_match(fixture["aa"], fixture["bb"], won, rng,c,day)

static func _prepare_person_training(p: Dictionary,day: int,rng: RandomNumberGenerator) -> Dictionary:
	var life: Dictionary=p["career_life"]
	life["training"]=int(life["training"])+1
	var main:=str(p["preferred_role"])
	var aptitude: Variant=p.get("development",{}).get("role_aptitude_v1")
	var contract_role:=str(life.get("club_role",""))
	if not str(life.get("club","")).is_empty() and contract_role in Roles.ROLES: main=contract_role
	var course:=Academy.active(p,day)
	if not course.is_empty(): main=str(course["role"])
	var role:=main
	var draw:=rng.randf()
	if draw>=0.7:
		var pick:=rng.randi_range(0,4)
		role=str(Roles.ROLES[pick])
		if aptitude is Dictionary and pick<3:
			var secondary:=str(aptitude.get("secondary",""))
			if secondary in Roles.ROLES: role=secondary
	role=Academy.focus_role(course,role,draw)
	var intensity:=ControllerRules.training_factor(p)
	return {"role":role,"intensity":intensity,"academy":not course.is_empty()}

static func _finish_person_training(p: Dictionary,role: String,intensity: float,day: int,credit: float,academy: bool) -> void:
	if credit>0.0: Roles.train(p,role,0.9*Attributes.practice_quality(p)*intensity*credit/float(Attributes.SOURCE_UNITS["ROLE"]))
	Form.npc_training_load(p,day)
	AdaptiveTraining.practice(p,day,30)
	if academy: Academy.record_session(p,day,role,Activity.LifeTime.TRAIN_MINUTES)

static func _train_person_private(p: Dictionary,day: int,rng: RandomNumberGenerator) -> void:
	var plan:=_prepare_person_training(p,day,rng)
	var role:=str(plan["role"])
	var intensity:=float(plan["intensity"])
	_finish_person_training(p,role,intensity,day,Attributes.train_npc(p,role,intensity,day),bool(plan["academy"]))
