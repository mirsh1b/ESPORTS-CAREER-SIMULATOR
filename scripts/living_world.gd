extends RefCounted
const HistorySnapshot = preload("res://scripts/profile_history_snapshot.gd")
const Staff = preload("res://scripts/club_staff.gd")
const Special = preload("res://scripts/special_npc.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const PublicFriends = preload("res://scripts/link_public_friendships.gd")
const WallReactions = preload("res://scripts/link_wall_reactions.gd")
const Suspicion = preload("res://scripts/identity_account_suspicion.gd")
const Respect = preload("res://scripts/player_respect.gd")
const Activity = preload("res://scripts/npc_activity.gd")

const Batch = preload("res://scripts/npc_match_batch.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const TrainingDelta = preload("res://scripts/profile_training_delta.gd")
const Data = preload("res://scripts/game_data.gd")
const Roles = preload("res://scripts/role_system.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const ControllerRules = preload("res://scripts/match_controller_rules.gd")
const Market = preload("res://scripts/club_market.gd")
const UI_ALL_TIERS := "*" # HLTV rankings can inspect a club from any tier.
const ClubRoles = preload("res://scripts/club_role_plan.gd")
const Academy = preload("res://scripts/club_academy.gd")
const SkinFinance = preload("res://scripts/skin_market.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Generations = preload("res://scripts/npc_generations.gd")
const YEAR := 365
const MAX_MIXES := 24
const TIERS := ["T3", "T2", "T1"]
const MIN_SKILL := [55.0, 70.0, 85.0]
const MIN_ELO := [1400, 1750, 2100]

static func index(c: Dictionary) -> Dictionary:
	var out := {}
	for p in c.get("faceit_players", []):
		out[str(p["id"])] = p
	return out

static func _rng(key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(key.hash()) + 37491
	return rng

static func _init_player(p: Dictionary, day: int) -> void:
	if p.get("career_life", {}) is Dictionary and not p.get("career_life", {}).is_empty():
		return
	var rng := _rng(str(p["id"]))
	var development := Attributes.ensure(p)
	Attributes.sync_age(p, day, false)
	p["career_life"] = {"birth_day": int(development["birth_day"]), "talent": Attributes.talent_rate(development), "form": rng.randf_range(-5.0, 5.0), "club": "", "mix": "", "relations": {}, "training": 0, "pro_maps": 0, "pro_wins": 0, "pro_rating_sum": 0.0, "peak_elo": int(p["elo"]), "events": [], "joined": day, "offer": {}, "released_day": 0}

static func _note(s: Dictionary, p: Dictionary, day: int, message: String) -> void:
	var event := {"day": day, "id": str(p["id"]), "text": message}
	var history: Array = p["career_life"]["events"]
	history.push_front(event.duplicate())
	var news: Array = s["events"]
	news.push_front(event)
	if news.size() > 80:
		news.pop_back()

static func _advance_retired_person(c: Dictionary,p: Dictionary,day: int,today_hint: Variant=null) -> bool:
	var retired_day:=int(p.get("retired_day",p.get("day",0)))
	if retired_day>=day or int(p.get("day",retired_day))>=day: return false
	var life: Variant=p.get("career_life",{})
	if not life is Dictionary: life={}
	if not life.get("events") is Array: life["events"]=[]
	if not life.get("relations") is Dictionary: life["relations"]={}
	if not life.get("social_bonds") is Dictionary: life["social_bonds"]={}
	p["career_life"]=life
	p["day"]=day
	var medical:=Injuries.daily(p,day,int(c.get("world_seed",0)),false)
	if not medical.is_empty():
		var world_state: Dictionary=c.get("living_world",{})
		if str(medical["event"])=="RETURNED":
			_note(world_state,p,day,"%s returned from the injury; recovery continues."%p.get("name",p.get("id","NPC")))
		elif str(medical["event"])=="RECOVERED":
			_note(world_state,p,day,"%s fully recovered from the injury."%p.get("name",p.get("id","NPC")))
	var condition: Dictionary=Form.npc_sleep(p,day)
	AdaptiveTraining.daily(p,day)
	Attributes.sync_age(p,day,true,today_hint)
	Attributes.prospect_daily_decay(p,day)
	Roles.age_roles(p,day)
	life["form"]=float(condition.get("form",55.0))-55.0
	p["career_life"]=life
	return true

static func ensure(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("living_world", {}) if c.get("living_world", {}) is Dictionary else {}
	var day := int(c.get("day", 1))
	if not s.is_empty():
		if not s.get("staff_slots_v1",false): preload("res://scripts/club_staff_migration.gd").ensure(c)
		var repair := not bool(s.get("startup_schema_v3", false))
		if not repair:
			for tag in Data.club_tags():
				if not s.get("clubs",{}).has(tag):
					repair = true
					break
		if repair:
			var defaults := {"last_day": day, "clubs": {}, "mixes": {}, "next_mix": 1, "events": [], "transfers": 0, "created": 0, "disbanded": 0, "days": 0}
			for key in defaults:
				if not s.has(key) or not Schema.compatible(s[key], defaults[key]):
					s[key] = defaults[key]
			for p in c.get("faceit_players", []):
				_init_player(p, day)
				var details: Dictionary = p["career_life"]
				var fields := {"birth_day": int(Attributes.ensure(p).get("birth_day", 1)), "talent": 1.0, "form": 0.0, "club": "", "mix": "", "relations": {}, "training": 0, "pro_maps": 0, "pro_wins": 0, "pro_rating_sum": 0.0, "peak_elo": int(p["elo"]), "events": [], "joined": day, "offer": {}, "released_day": 0}
				for key in fields:
					if not details.has(key) or not Schema.compatible(details[key], fields[key]):
						details[key] = fields[key]
			var available := index(c)
			var claimed := {}
			for current_club in s["clubs"].values():
				if current_club is Dictionary and current_club.get("roster",[]) is Array:
					for member in current_club.get("roster",[]):
						claimed[str(member)] = true
			for current_mix in s["mixes"].values():
				if current_mix is Dictionary and current_mix.get("roster",[]) is Array:
					for member in current_mix.get("roster",[]):
						claimed[str(member)] = true
			var handle_index := {}
			for p in available.values():
				handle_index[str(p.get("public_handle",p["name"]))] = p
			for division in Data.scene_rosters(c):
				for club in division["teams"]:
					var tag := str(club["tag"])
					var row: Dictionary = s["clubs"].get(tag, {}) if s["clubs"].get(tag, {}) is Dictionary else {}
					var club_defaults := {"tier": str(division["tier"]), "roster": [], "offer": {}, "maps": 0, "wins": 0}
					for key in club_defaults:
						if not row.has(key) or (club_defaults[key] is Array and not row[key] is Array) or (club_defaults[key] is Dictionary and not row[key] is Dictionary):
							row[key] = club_defaults[key]
					if row["roster"].is_empty():
						for nickname in club["players"]:
							var candidate: Dictionary = handle_index.get(str(nickname),{})
							if not candidate.is_empty() and not claimed.has(candidate["id"]) and Market.pro_age_eligible(candidate,day):
								row["roster"].append(candidate["id"])
								claimed[candidate["id"]] = true
								candidate["career_life"]["club"] = tag
					while row["roster"].size()<5:
						var chosen := ""
						for member in available:
							if not Special.is_identity(str(member)) and not claimed.has(member) and Market.pro_age_eligible(available[member],day) and (chosen.is_empty() or int(available[member]["elo"])>int(available[chosen]["elo"])):
								chosen = str(member)
						if chosen.is_empty():
							break
						row["roster"].append(chosen)
						claimed[chosen] = true
						available[chosen]["career_life"]["club"] = tag
					Staff.assign(row,tag)
					s["clubs"][tag] = row
			s["startup_schema_v2"] = true
			s["startup_schema_v3"] = true
		return s
	s = {"last_day": day, "clubs": {}, "mixes": {}, "next_mix": 1, "events": [], "transfers": 0, "created": 0, "disbanded": 0, "days": 0, "startup_schema_v2": true, "startup_schema_v3": true}
	var by_id := index(c)
	var by_name := {}
	var reserved := {}
	for division in Data.scene_rosters():
		for club in division["teams"]:
			for nickname in club["players"]:
				reserved[str(nickname)] = true
	for p in by_id.values():
		_init_player(p, day)
		by_name[str(p.get("public_handle",p["name"]))] = p
	var assigned := {}
	var backups: Array = by_id.values().filter(func(p: Dictionary) -> bool: return not Special.is_identity(str(p["id"])) and Market.pro_age_eligible(p,day) and not reserved.has(str(p.get("public_handle",p["name"]))))
	backups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["elo"]) > int(b["elo"]) if int(a["elo"]) != int(b["elo"]) else str(a["id"]) < str(b["id"]))
	for division in Data.scene_rosters(c):
		for club in division["teams"]:
			var tag := str(club["tag"])
			var roster: Array = []
			for nickname in club["players"]:
				var p: Dictionary = by_name.get(str(nickname), {})
				if p.is_empty() or assigned.has(str(p["id"])) or not Market.pro_age_eligible(p,day):
					if backups.is_empty():
						continue
					p = backups.pop_front()
				var id := str(p["id"])
				assigned[id] = true
				roster.append(id)
				p["career_life"]["club"] = tag
			s["clubs"][tag] = {"tier": str(division["tier"]), "roster": roster, "offer": {}, "maps": 0, "wins": 0}
	c["living_world"] = s
	preload("res://scripts/club_staff_migration.gd").ensure(c)
	return s

static func age(p: Dictionary, day: int) -> int:
	Attributes.sync_age(p, day)
	return int(p["development"]["age"])

static func strength(p: Dictionary) -> float:
	return Form.effective_ovr(float(p["skill"]),Form.ensure(p)) + clampf(float(int(p["elo"]) - 1400) / 180.0,-7.0,12.0)

static func club_players(c: Dictionary, tag: String) -> Array:
	var s := ensure(c)
	var by_id := index(c)
	var out: Array = []
	for id in s["clubs"].get(tag, {}).get("roster", []):
		if by_id.has(id):
			out.append(by_id[id])
	return out

# Hydrate only the requested club with exactly the same live roster rules as
# the full scene. Never cache lineups across maps: injuries/form can change.
static func _scene_club(c: Dictionary,club: Dictionary,s: Dictionary,by_id: Dictionary,market_context: Dictionary={},ui_lineup: bool=false,ui_compact: bool=false) -> void:
	var roster: Array=[]
	if not c.get("club_market",{}).is_empty():
		roster=Market.lineup(c,str(club["tag"]),false,Callable(),market_context,ui_compact)
		if ui_compact:
			# The planner runs the same selection, cover and role repair, returning
			# owned IDs/roles instead of deep-copying entire NPC biographies.
			# Read strength inputs from this call's exact roster. Form.ensure
			# normalizes its argument, so the condition must stay private.
			for member in roster:
				var selected: Dictionary=market_context["first"][str(member["id"])]
				member["name"]=selected["name"]
				member["skill"]=selected["skill"]
				member["elo"]=selected["elo"]
				if selected.get("condition") is Dictionary:
					member["condition"]=selected["condition"].duplicate(true)
	else:
		for id in s["clubs"].get(str(club["tag"]),{}).get("roster",[]):
			if by_id.has(id) and Market.pro_age_eligible(by_id[id],int(c.get("day",1))): roster.append(by_id[id])
		roster.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return strength(a)>strength(b))
		roster=roster.slice(0,5)
	# An incomplete lineup must not display the old seed names as active players.
	var names: Array=[]
	var ids: Array=[]
	var total:=0.0
	for p in roster:
		names.append(p["name"])
		ids.append(p["id"])
		total+=strength(p)
	Staff.assign(club,str(club["tag"]))
	club["players"]=names
	club["player_ids"]=ids
	club["star"]=str(names[0]) if not names.is_empty() else ""
	club["rating"]=clampi(roundi(total/maxf(1.0,roster.size())),0,100)
	if ui_lineup and not c.get("club_market",{}).is_empty():
		# Keep the coach's assignment for this five, including substitutes.
		# Do not retain full NPC histories or reuse the player's usual role.
		# ELO and account availability are read from the live profile on rendering.
		var preview: Array=[]
		for p in roster:
			preview.append({"id":p["id"],"name":p["name"],"role":p.get("role",""),"_ui_roster_preview":true})
		club["_ui_lineup"]=preview

static func scene(c: Dictionary,ui_tier: String="",batch_rankings: bool=false) -> Array[Dictionary]:
	var divisions:=Data.scene_rosters(c)
	var s:=ensure(c)
	# Only the pre-market fallback in _scene_club reads this map.
	var legacy: bool=c.get("club_market",{}).is_empty()
	var by_id:=index(c) if legacy else {}
	# Recompute for every scene read; never persist medical or roster selections.
	var market_context: Dictionary=Market.lineup_context(c,true) if (batch_rankings or not ui_tier.is_empty()) and not legacy else {}
	# Only HLTV requests a displayed tier. The non-UI and legacy duplicate-ID
	# paths keep the full selected objects; no lookup may conflate identities.
	var ui_compact: bool=not ui_tier.is_empty() and not market_context.is_empty() and market_context["first"].size()==c.get("faceit_players",[]).size()
	for division in divisions:
		var preview:=ui_tier==UI_ALL_TIERS or (not ui_tier.is_empty() and str(division["tier"])==ui_tier)
		for club in division["teams"]:
			_scene_club(c,club,s,by_id,market_context,preview,ui_compact)
	return divisions

# The match engine needs one team, not the entire league presentation.
static func scene_team(c: Dictionary,tag: String) -> Dictionary:
	var club:=Data.scene_club(tag,c)
	if club.is_empty(): return {}
	var s:=ensure(c)
	var by_id:=index(c) if c.get("club_market",{}).is_empty() else {}
	_scene_club(c,club,s,by_id)
	return club


static func _link(a: Dictionary, b: Dictionary, delta: int) -> void:
	var aid := str(a["id"])
	var bid := str(b["id"])
	if aid == bid:
		return
	var ar: Dictionary = a["career_life"]["relations"]
	var br: Dictionary = b["career_life"]["relations"]
	var score := clampi(int(ar.get(bid, 0)) + delta, -10, 10)
	if score == 0:
		ar.erase(bid)
		br.erase(aid)
	else:
		ar[bid] = score
		br[aid] = score

static func social_match(a: Array, b: Array, won: bool, rng: RandomNumberGenerator, c: Dictionary = {}, day: int = -1) -> void:
	if a.is_empty() or b.is_empty(): return
	for team in [a, b]:
		var other: Array = b if team == a else a
		for i in range(team.size()):
			var teammate: Dictionary = team[(i + 1) % team.size()]
			if rng.randf() < 0.35:
				var delta := 1 if won == (team == a) or rng.randf() < 0.55 else -1
				if c.is_empty(): _link(team[i],teammate,delta)
				else: _social_link(c,team[i],teammate,delta,day if day>=0 else int(c.get("day",1)))
			if rng.randf() < 0.20:
				var opponent: Dictionary = other[rng.randi_range(0,other.size()-1)]
				var delta := -1 if rng.randf()<0.7 else 1
				if c.is_empty(): _link(team[i],opponent,delta)
				else: _social_link(c,team[i],opponent,delta,day if day>=0 else int(c.get("day",1)))

static func _social_link(c: Dictionary, a: Dictionary, b: Dictionary, delta: int, day: int, played: bool=false, won: bool=false) -> void:
	var event := NPCParties.interact(a,b,day,delta,played,won,not bool(c.get("_world_generation_active",false)))
	if delta!=0:
		_link(a,b,delta)
	if event in ["FRIEND","FORMER"]:
		var state: Dictionary = c.get("living_world",{})
		if not state.get("events") is Array: return
		var message := "%s added %s to friends." if event=="FRIEND" else "%s removed %s from friends."
		_note(state,a,day,message % [a["name"],b["name"]])
		_note(state,b,day,message % [b["name"],a["name"]])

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
	if size>8192: return _social_order_legacy(by_id)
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
			for id in records.keys():
				if tree!=null and Time.get_ticks_usec()-slice_started>=4000:
					await tree.process_frame
					slice_started=Time.get_ticks_usec()
				if str(a["id"])>=str(id) or not by_id.has(id): continue
				var mate: Dictionary=by_id[id]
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
	var player_roster: Array = player_team.get("roster",[]) if c.get("pro_career",{}).get("contract",{}).is_empty() and not bool(player_team.get("archived",false)) else []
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

static func _form_mixes(s: Dictionary,free: Array,day: int,rng: RandomNumberGenerator,c: Dictionary,attempts: int) -> void:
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
		for slot in range(4):
			var pick:=0
			var best_value: float=-INF
			for i in range(candidates.size()):
				var candidate: Dictionary=candidates[i]
				var value:=float(rel.get(candidate["id"],0))*100.0-absf(float(candidate["elo"])-float(captain["elo"]))+float(authority[candidate["id"]])*3.0
				var fit:=0.0
				for role in Roles.ROLES:
					if not covered.has(role): fit=maxf(fit,ClubRoles.recruitment_bonus(candidate,role))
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
			Attributes.practice(person,str(result["map"]),str(row["role"]),float(row["rating"]),true,"AMATEUR",int(result["round_count"]),day)
			Roles.experience(person,str(row["role"]),0.35)
			Form.update(person,"MATCH",day,float(row["rating"]),won==(int(row["team"])==0),int(result["round_count"]),true)
		Chemistry.record(c,result,day)
		social_match(fixture["aa"], fixture["bb"], won, rng,c,day)

const AdaptiveTraining = preload("res://scripts/npc_training_plan.gd")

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

static func _training_working_copy(before: Dictionary) -> Dictionary:
	return TrainingDelta.working_copy(before)

# A single packed native call for several independent owned profiles.
# Original per-NPC seed, role selection and post-growth effects are retained.
static func _native_training_batch(jobs: Array,day: int,results: Array) -> void:
	var profiles: Array=[]
	var roles: Array=[]
	var intensities: Array=[]
	var academy_flags: Array[bool]=[]
	for item in jobs:
		var owned: Dictionary=_training_working_copy(item["before"])
		var plan:=_prepare_person_training(owned,day,_rng("individual-practice/%d/%s"%[day,item["id"]]))
		profiles.append(owned)
		roles.append(plan["role"])
		intensities.append(plan["intensity"])
		academy_flags.append(bool(plan["academy"]))
	var credits:=Attributes.train_npc_batch(profiles,roles,intensities,day)
	if credits.size()!=jobs.size(): return
	for i in range(jobs.size()):
		_finish_person_training(profiles[i],str(roles[i]),float(intensities[i]),day,credits[i],academy_flags[i])
		results[i]=_build_training_delta(jobs[i]["before"],profiles[i])

static func _record_person_training(p: Dictionary,day: int) -> void:
	if Activity.category(p) in Activity.PRO_KINDS:
		Activity.record_calendar(p,day,"pro_individual_sessions")
		Activity.record_calendar(p,day,"pro_individual_minutes",30)

static func _train_person(p: Dictionary,day: int,rng: RandomNumberGenerator) -> void:
	_train_person_private(p,day,rng)
	_record_person_training(p,day)

static func _training_due(p: Dictionary,day: int,minute: int) -> bool:
	if p.is_empty(): return false
	var ledger:=Activity.ledger(p)
	return int(ledger.get("training_started_day",Activity.LifeTime.NONE))==day and int(ledger.get("training_completed_day",Activity.LifeTime.NONE))!=day and Activity.LifeTime.status(p,day,minute-1)=="TRAINING"

# Preserve root and nested dictionary identity; apply only computed changes.
static func _apply_training_patch(live: Dictionary,before: Dictionary,after: Dictionary) -> void:
	for key in before:
		if not after.has(key): live.erase(key)
	for key in after:
		if before.has(key) and before[key]==after[key]: continue
		var previous: Variant=live.get(key)
		var next: Variant=after[key]
		if previous is Dictionary and next is Dictionary and before.get(key) is Dictionary:
			_apply_training_patch(previous,before[key],next)
		else:
			live[key]=next

# Compatibility wrappers for the individual-training path.
static func _build_training_delta(before: Dictionary,after: Dictionary) -> Array:
	return TrainingDelta.build(before,after)

static func _commit_training_delta(live: Dictionary,ops: Array) -> void:
	TrainingDelta.commit(live,ops)

static func _settle_person_training(p: Dictionary,day: int,id: String,job: Dictionary={}) -> void:
	if not job.is_empty() and job.get("delta") is Array and p==job.get("before"):
		_commit_training_delta(p,job["delta"])
		_record_person_training(p,day)
	elif not job.is_empty() and job.get("after") is Dictionary and p==job.get("before"):
		_apply_training_patch(p,job["before"],job["after"])
		_record_person_training(p,day)
	else:
		_train_person(p,day,_rng("individual-practice/%d/%s"%[day,id]))
	var ledger:=Activity.ledger(p)
	ledger["training_completed_day"]=day
	ledger.erase("training_started_day")
	Attributes.ensure(p) # also publishes the current skill

# Only wake-ups and training slots need these lookups. Walk from the back:
# the full index(c) overwrites duplicate legacy IDs with their final row.
# Never retain a profile across a worker handoff instead of re-resolving it.
static func _appointment_index(c: Dictionary,owners: Array, dispatch: Variant = null) -> Dictionary:
	var players: Array=c.get("faceit_players",[])
	if dispatch!=null and dispatch.prepare(c):
		# Resolve every requested identity again, also after worker joins.
		# Fall back to the full live lookup on a missing/replaced profile.
		for raw in owners:
			var uid:=str(raw)
			var slot:=int(dispatch.slot_of.get(uid,-1))
			if slot<0 or slot>=players.size() or not is_same(players[slot],dispatch.by_id.get(uid)) or players[slot].get("id")!=uid:
				return _appointment_index(c,owners)
		return dispatch.by_id
	if owners.size()>=players.size(): return index(c)
	var needed := {}
	for raw in owners: needed[str(raw)]=true
	var out := {}
	if needed.is_empty(): return out
	for i in range(players.size()-1,-1,-1):
		var person: Dictionary=players[i]
		var raw_id: Variant=person["id"]
		var id: String=raw_id if raw_id is String else str(raw_id)
		if not needed.has(id): continue
		out[id]=person
		needed.erase(id)
		if needed.is_empty(): break
	return out

# Training jobs operate on detached physical NPC rows. Keep the due list
# intact while calculating, then validate and credit in original order.
static func _complete_person_training(c: Dictionary,finished: Array,day: int,minute: int,tree: SceneTree, dispatch: Variant = null) -> void:
	if finished.is_empty(): return
	var started:=Time.get_ticks_usec()
	var by_id:=_appointment_index(c,finished,dispatch)
	var generation := tree==null and Scheduler.generation_coordinator()
	var budget := Scheduler.capacity(generation)
	# Scale cooperative training to the full gameplay pool as well.
	# Native growth retains its direct fast path; snapshots stay bounded.
	var batch_size := maxi(8,budget*2) if generation else maxi(8,budget)
	var minimum := 2 if generation or tree!=null else 4
	var native_batch:=Attributes.native_growth_enabled and OS.get_environment("NR_ENABLE_NATIVE_BATCH_TRAINING")=="1"
	while not finished.is_empty():
		var count:=mini(batch_size,finished.size())
		var jobs: Array=[]
		var job_by_id: Dictionary={}
		if (tree!=null or generation) and count>=minimum and budget>=2 and (not Attributes.native_growth_enabled or native_batch):
			for i in range(count):
				var id:=str(finished[finished.size()-1-i])
				var person: Dictionary=by_id.get(id,{})
				if job_by_id.has(id) or not _training_due(person,day,minute): continue
				if str(person.get("id",""))!=id or not id.begins_with("npc_") or id.begins_with("npc_alt_"): continue
				var job:={"id":id}
				job_by_id[id]=job
				jobs.append(job)
		if jobs.size()>=minimum:
			# Do not deep-copy NPC histories for a batch that will run serially.
			# No yield between selection and capture; workers see only snapshots.
			for job in jobs:
				var person: Dictionary=by_id[job["id"]]
				job["before"]=HistorySnapshot.profile(person)
			var results: Array=[]
			results.resize(jobs.size())
			var lock:=Mutex.new()
			var execute:=func(i: int):
				var item: Dictionary=jobs[i]
				var owned: Dictionary=_training_working_copy(item["before"])
				_train_person_private(owned,day,_rng("individual-practice/%d/%s"%[day,item["id"]]))
				var delta:=_build_training_delta(item["before"],owned)
				lock.lock()
				results[i]=delta
				lock.unlock()
			if native_batch:
				# Four independent profiles per packed call; separate chunks
				# can use multiple CPU slots without sharing profile data.
				var chunks:=ceili(float(jobs.size())/4.0)
				var batch:=func(chunk: int):
					var offset:=chunk*4
					var group:=jobs.slice(offset,mini(jobs.size(),offset+4))
					var local_results: Array=[]
					local_results.resize(group.size())
					_native_training_batch(group,day,local_results)
					lock.lock()
					for k in range(local_results.size()): results[offset+k]=local_results[k]
					lock.unlock()
				if generation: Scheduler.run_sync(batch,chunks,budget,Scheduler.GENERATION,"Native NPC training batch")
				else: await Scheduler.run_cooperative(batch,chunks,budget,tree,Scheduler.WORLD,"Native NPC training batch")
			elif generation:
				Scheduler.run_sync(execute,jobs.size(),budget,Scheduler.GENERATION,"Independent NPC training")
			else:
				await Scheduler.run_cooperative(execute,jobs.size(),Scheduler.capacity(),tree,Scheduler.WORLD,"Independent NPC training")
			for i in range(jobs.size()):
				if results[i] is Array: jobs[i]["delta"]=results[i]
			by_id=_appointment_index(c,finished,dispatch)
		else:
			job_by_id.clear()
		for i in range(count):
			if finished.is_empty(): break
			var id:=str(finished.pop_back())
			var person: Dictionary=by_id.get(id,{})
			if _training_due(person,day,minute):
				_settle_person_training(person,day,id,job_by_id.get(id,{}))
		# A worker may have completed on a later frame. Charge its settlement,
		# not the wait that has already returned control to the UI.
		if dispatch!=null: started=maxi(started,int(dispatch.frame.started_us))
		if tree!=null and Time.get_ticks_usec()-started>=4000:
			await tree.process_frame
			if not finished.is_empty(): by_id=_appointment_index(c,finished,dispatch)
			started=Time.get_ticks_usec()

static func _add_slot(slots: Dictionary,minute: int,id: String) -> void:
	var key:=str(minute)
	if not slots.has(key): slots[key]=[]
	slots[key].append(id)

# Both existing people and debuting NPCs use the same appointment rules.
static func _plan_personal_sleep(s: Dictionary,p: Dictionary,day: int,newcomer: bool=false) -> void:
	var window:=Activity.sleep_window(p,day)
	var ledger:=Activity.ledger(p)
	ledger["sleep_plan_day"]=day
	# The new identity has no recorded time before its debut day.
	var start:=maxi(0,window.x) if newcomer else window.x
	ledger["sleep_plan_start"]=Activity.LifeTime.stamp(day,start)
	# Keep the wake boundary occupied until recovery has been credited.
	ledger["sleep_plan_end"]=Activity.LifeTime.stamp(day,window.y)+1
	_add_slot(s["sleep_slots"],window.y,str(p["id"]))

static func _plan_personal_training(s: Dictionary,p: Dictionary,day: int) -> void:
	var minute:=Activity.training_plan_minute(p,day)
	var ledger:=Activity.ledger(p)
	ledger["training_retries"]=0
	if minute>=0:
		ledger["training_plan_day"]=day
		ledger["training_plan_minute"]=minute
		_add_slot(s["training_slots"],minute,str(p["id"]))

static func personal_boundaries(c: Dictionary,day: int) -> Array:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("personal_clock_day",Activity.LifeTime.NONE))!=day: return []
	var result: Array=[]
	var seen: Dictionary={}
	for key in ["sleep_slots","training_slots","training_finish_slots"]:
		for minute in s.get(key,{}):
			var value:=int(minute)
			if not seen.has(value):
				seen[value]=true
				result.append(value)
	return result

# Calendar only needs the nearest strictly future boundary. Read live slots
# on every step because a completed activity can schedule a retry or finish.
static func next_personal_boundary(c: Dictionary,day: int,minute: int,limit: int, dispatch: Variant = null) -> int:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("personal_clock_day",Activity.LifeTime.NONE))!=day: return limit
	if limit<=minute+1: return limit
	# A regular AIM step can contain at most two interior minutes. Probe
	# live slot membership, so retries and new completions are seen at once.
	# Legacy noncanonical keys and longer ranges keep the exact full scan.
	if dispatch!=null and limit<=minute+3 and dispatch.canonical_slots(s,day):
		for probe in range(minute+1,limit):
			var lookup:=str(probe)
			if s["sleep_slots"].has(lookup) or s["training_slots"].has(lookup) or s["training_finish_slots"].has(lookup): return probe
		return limit
	var next:=limit
	for key in ["sleep_slots","training_slots","training_finish_slots"]:
		for raw in s.get(key,{}):
			var boundary:=int(raw)
			if boundary>minute and boundary<next:
				next=boundary
				if next==minute+1: return next
	return next

static func advance_personal(c: Dictionary,day: int,minute: int,excluded: Array=[],tree: SceneTree=null, dispatch: Variant = null) -> void:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("personal_clock_day",Activity.LifeTime.NONE))!=day: return
	var key:=str(minute)
	var sleeping: Dictionary=s.get("sleep_slots",{})
	var training: Dictionary=s.get("training_slots",{})
	var finishing: Dictionary=s.get("training_finish_slots",{})
	if not sleeping.has(key) and not training.has(key) and not finishing.has(key): return
	# Wake-ups, training starts and completions often occupy different
	# slots. Only build a roster for a phase that actually consumes it.
	var sleepers: Array=sleeping.get(key,[])
	var by_id: Dictionary=_appointment_index(c,sleepers,dispatch) if not sleepers.is_empty() else {}
	# Completion alone never consults the FACEIT/party exclusion snapshot.
	var busy := {}
	if not sleepers.is_empty() or not training.get(key,[]).is_empty():
		busy=Activity.faceit_busy_index(c)
		for id in excluded: busy[str(id)]=true
	var at:=Activity.LifeTime.stamp(day,minute)
	var started:=Time.get_ticks_usec()
	while not sleepers.is_empty():
		var id:=str(sleepers.pop_back())
		var p: Dictionary=by_id.get(id,{})
		if p.is_empty(): continue
		var ledger:=Activity.ledger(p)
		var start:=int(ledger.get("sleep_plan_start",at))
		start=maxi(start,Activity.LifeTime.latest_end(p))
		for field in ["last_end","aim_until","aim_cup_until"]:
			start=maxi(start,int(ledger.get(field,Activity.LifeTime.NONE)))
		start=maxi(start,int(p.get("dm_last_end",Activity.LifeTime.NONE)))
		var minutes:=mini(Form.npc_sleep_target(p,day),maxi(0,at-start))
		if busy.has(id) or Activity.dm_busy(c,id,day,minute) or Activity.aim_busy(p,day,minute): minutes=0
		ledger["sleep_plan_end"]=at
		Form.npc_sleep(p,day,minutes,at)
		if minutes>0: Activity.LifeTime.reserve(p,day,minute-minutes,minutes,"SLEEPING")
		if tree!=null and Time.get_ticks_usec()-started>=4000:
			await tree.process_frame
			started=Time.get_ticks_usec()
	sleeping.erase(key)
	# Progress is credited only when the reserved 30 minutes have elapsed.
	var finished: Array=finishing.get(key,[])
	if not finished.is_empty():
		if tree!=null: await _complete_person_training(c,finished,day,minute,tree,dispatch)
		else: _complete_person_training(c,finished,day,minute,null)
	# Settlement can yield. Resolve trainees against the current roster,
	# never a stale index captured before the wake-up/settlement phase.
	finishing.erase(key)
	var trainees: Array=training.get(key,[])
	if not trainees.is_empty(): by_id=_appointment_index(c,trainees,dispatch)
	started=Time.get_ticks_usec()
	# Club fixtures and mix membership are shared within a synchronous slice.
	# Each probe still checks its own timestamp, reservations and live ledger.
	var fixtures:=Activity.fixture_view(minute+29) if not trainees.is_empty() else null
	while not trainees.is_empty():
		# Failed starts and retries also consume the frame budget.
		if tree!=null and Time.get_ticks_usec()-started>=4000:
			await tree.process_frame
			started=Time.get_ticks_usec()
			by_id=_appointment_index(c,trainees,dispatch)
			fixtures=Activity.fixture_view(minute+29)
		var id:=str(trainees.pop_back())
		var p: Dictionary=by_id.get(id,{})
		if p.is_empty(): continue
		var ledger:=Activity.ledger(p)
		ledger.erase("training_plan_day")
		ledger.erase("training_plan_minute")
		if int(ledger.get("training_started_day",Activity.LifeTime.NONE))==day or int(ledger.get("training_completed_day",Activity.LifeTime.NONE))==day: continue
		var status:=Activity.routine_status(c,p,day,minute,false,false,false,false,fixtures)
		var unavailable:=busy.has(id) or Activity.dm_busy(c,id,day,minute) or Activity.aim_busy(p,day,minute) or Activity.cup_overlaps(p,day,minute,Activity.LifeTime.TRAIN_MINUTES) or Activity.personal_busy(p,day,minute) or not status in ["ONLINE","OFFLINE","TRAINING"]
		for offset in [15,29]:
			# Old saves can lazily build a team plan in commitment().
			if unavailable and Activity.commitment_probe_readonly(c,day): break
			var probe:=minute+int(offset)
			if not Activity.commitment(c,p,day,probe,false,false,fixtures).is_empty() or Activity.personal_busy(p,day,probe): unavailable=true
		if unavailable:
			var retry:=minute+60
			var attempts:=int(ledger.get("training_retries",0))
			if attempts<2 and retry<=1230 and not Injuries.blocked(p,day) and not Activity.personal_day_off(p,day):
				ledger["training_retries"]=attempts+1
				ledger["training_plan_day"]=day
				ledger["training_plan_minute"]=retry
				_add_slot(training,retry,id)
			continue
		Activity.recover_break(p,day,minute)
		Activity.reserve_activity(p,day,minute,Activity.LifeTime.TRAIN_MINUTES,"TRAINING")
		ledger["training_started_day"]=day
		_add_slot(finishing,minute+Activity.LifeTime.TRAIN_MINUTES,id)
		s["training_finish_slots"]=finishing
	training.erase(key)

static func advance_mix_fixtures(c: Dictionary,day: int,excluded: Array=[],tree: SceneTree=null) -> void:
	var s: Dictionary=c.get("living_world",{})
	if int(s.get("mix_fixture_pending_day",Activity.LifeTime.NONE))!=day: return
	# Consume the actual appointment once. Old saves with no pending marker
	# already settled their weekend matches at the old daily boundary.
	s.erase("mix_fixture_pending_day")
	if tree!=null: await _mix_fixtures(s,index(c),day,_rng("mix-fixtures/%d"%day),c,tree,true,excluded)
	else: _mix_fixtures(s,index(c),day,_rng("mix-fixtures/%d"%day),c,null,true,excluded)

static func daily(c: Dictionary, day: int, excluded: Array = [], tree: SceneTree = null, clocked: bool=false, profile: Dictionary={}) -> void:
	var s := ensure(c)
	Market.state(c)
	if day <= int(s["last_day"]):
		return
	# Check birthdays before any club lineups, team training or wages.
	Generations.enforce_pro_age_limit(c,day)
	if clocked:
		s["personal_clock_day"]=day
		s["sleep_slots"]={}
		s["training_slots"]={}
		s["training_finish_slots"]={}
		if Activity.weekend(day): s["mix_fixture_pending_day"]=day
		else: s.erase("mix_fixture_pending_day")
	var rng := _rng("career-day-%d" % day)
	var injury_seed := Injuries.seed_for(c)
	var by_id: Dictionary
	var starters: Dictionary={}
	var club_competition: Dictionary={}
	if clocked:
		# Market's index uses the same last-row rule as index(c), even on
		# legacy duplicates. No person update precedes this selection pass.
		var lineup_context:=Market.lineup_context(c,true)
		by_id=lineup_context["index"]
		var club_budget:=Time.get_ticks_usec()
		for tag in lineup_context["clubs"]:
			if tree!=null and Time.get_ticks_usec()-club_budget>=4000:
				await tree.process_frame
				club_budget=Time.get_ticks_usec()
			var human: bool=str(c.get("pro_career",{}).get("contract",{}).get("tag",""))==str(tag) and int(c.get("pro_career",{}).get("bench_since",0))==0
			for member in Market.lineup(c,str(tag),human,Callable(),lineup_context,true): starters[str(member.get("id",""))]=true
			club_competition[str(tag)]=not Activity.pending_club_fixture(c,{"career_life":{"club":str(tag)}},day).is_empty()
	else:
		by_id=index(c)
	var occupied := {}
	for id in excluded:
		occupied[str(id)] = true
	var today_hint:=Attributes.age_date(day)
	# Keep RNG order and every NPC update intact; only yield between people.
	var slice_started := Time.get_ticks_usec()
	for p in by_id.values():
		if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
			await tree.process_frame
			slice_started = Time.get_ticks_usec()
		# LifePhase.update (clocked) or npc_sleep (background) initializes
		# condition before it is consumed below; avoid a redundant full history
		# validation here; reuse the condition dictionary returned by the
		# clocked life-phase or background sleep transition below.
		var condition: Dictionary
		if clocked:
			var club:=str(p.get("career_life",{}).get("club",""))
			var competitive: bool=bool(club_competition.get(club,false)) if not club.is_empty() else Activity.category(p) in ["TALENT","GRINDER","SEMI_PRO"]
			condition=Activity.LifePhase.update(p,day,club,not club.is_empty() and not starters.has(str(p["id"])),competitive)
		var medical := Injuries.daily(p,day,injury_seed)
		if not medical.is_empty():
			var e: Dictionary = medical["episode"]
			match str(medical["event"]):
				"INJURY": _note(s,p,day,"%s: %s (%d дн. до полного восстановления)." % [p["name"],Injuries.title(e,true),int(e["end"])-day])
				"RETURNED": _note(s,p,day,"%s вернулся к игре после травмы, восстановление продолжается." % p["name"])
				"RECOVERED": _note(s,p,day,"%s полностью восстановился после травмы." % p["name"])
		if clocked:
			_plan_personal_sleep(s,p,day)
		else: condition=Form.npc_sleep(p,day)
		AdaptiveTraining.daily(p,day)
		var life: Dictionary = p["career_life"]
		# Age synchronization already normalizes/migrates development and
		# recalculates skill. Reuse its dictionary instead of repeating that
		# full pass for every NPC every day.
		var development: Dictionary = Attributes.sync_age(p,day,true,today_hint)
		life["peak_elo"] = maxi(int(life["peak_elo"]), int(p["elo"]))
		life["form"] = float(condition["form"])-55.0
		life["talent"] = Attributes.talent_rate(development)
		if not Attributes.prospect_kind(p).is_empty(): Chronicle.phase(p,day,Attributes.prospect_phase(p,day))
		Attributes.prospect_daily_decay(p,day)
		if clocked:
			_plan_personal_training(s,p,day)
		elif Activity.training_today(c,p,day) and float(Form.ensure(p)["fatigue"])<60.0 and not occupied.has(str(p["id"])):
			_train_person(p,day,rng)
		Roles.age_roles(p,day)
		if Special.is_identity(str(p["id"])):
			Special.daily_post(p,day)
		if day % 28 == 0:
			var rel: Dictionary = life["relations"]
			for id in rel.keys():
				var score := int(rel[id])
				score -= signi(score)
				if score == 0:
					rel.erase(id)
				else:
					rel[id] = score
		if day % 28 == 0:
			# Preserve the old world RNG draw; specialization itself now uses
			# accumulated match evidence instead of a random monthly flip.
			rng.randf()
			if not occupied.has(str(p["id"])):
				var next_role:=Roles.review_specialization(p,day)
				if not next_role.is_empty():
					_note(s,p,day,"%s switched role to %s."%[p["name"],next_role])
	if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
		await tree.process_frame
		slice_started = Time.get_ticks_usec()
	if tree != null:
		await Market.advance(c,day,tree,by_id)
	else:
		Market.advance(c,day,null,by_id)
	if tree != null and Time.get_ticks_usec()-slice_started >= 4000:
		await tree.process_frame
	if clocked:
		# A transfer may change the phase after the morning evaluation.
		for p in by_id.values():
			var club:=str(p.get("career_life",{}).get("club",""))
			if club!=str(p.get("life_phase_v1",{}).get("club","")):
				Activity.LifePhase.update(p,day,club,false,not Activity.pending_club_fixture(c,p,day).is_empty())
	if tree != null:
		await SkinFinance.advance(c,day,tree)
	else:
		SkinFinance.advance(c,day)
	var trace_max:=profile.has("trace_max")
	var review_started:=Time.get_ticks_usec() if trace_max else 0
	if Generations.review(c, day, excluded) > 0:
		SkinFinance.bootstrap(c,day)
		var previous_ids:=by_id
		by_id = index(c)
		Schema.prune_npc_contacts(by_id)
		if clocked:
			# Review runs after the daily appointment pass. New identities
			# must participate in this day's clock, not wait until tomorrow.
			for id in by_id:
				if previous_ids.has(id): continue
				var fresh: Dictionary=by_id[id]
				var competitive:=Activity.category(fresh) in ["TALENT","GRINDER","SEMI_PRO"]
				Activity.LifePhase.update(fresh,day,"",false,competitive)
				_plan_personal_sleep(s,fresh,day,true)
				AdaptiveTraining.daily(fresh,day)
				_plan_personal_training(s,fresh,day)
	if trace_max: profile["review_us"]=int(profile.get("review_us",0))+Time.get_ticks_usec()-review_started
	var generation_state: Dictionary=Generations.state(c)
	var retired_profiles: Dictionary=generation_state.get("retired",{})
	var retired_ids: Array=retired_profiles.keys()
	retired_ids.sort()
	var retired_slice_started:=Time.get_ticks_usec()
	var retired_started:=retired_slice_started
	for retired_id in retired_ids:
		var retired_person: Variant=retired_profiles[retired_id]
		if not retired_person is Dictionary: continue
		_advance_retired_person(c,retired_person,day,today_hint)
		if tree!=null and Time.get_ticks_usec()-retired_slice_started>=4000:
			await tree.process_frame
			retired_slice_started=Time.get_ticks_usec()
	if trace_max:
		profile["retired_us"]=int(profile.get("retired_us",0))+Time.get_ticks_usec()-retired_started
		profile["retired_count"]=retired_ids.size()
	if Activity.weekday(day)==6:
		_review_mixes(s, by_id, day, rng, c)
	if Activity.weekend(day) and not clocked:
		if tree!=null:
			await _mix_fixtures(s,by_id,day,rng,c,tree)
		else:
			_mix_fixtures(s,by_id,day,rng,c)
	# Retired people leave competition, not the world. They keep aging and
	# remain part of the social graph, while the active roster stays unchanged.
	var social_started:=Time.get_ticks_usec() if trace_max else 0
	var social_by_id: Dictionary=by_id.duplicate() if not retired_profiles.is_empty() else by_id
	for retired_id in retired_profiles:
		var retired_person: Variant=retired_profiles[retired_id]
		if retired_person is Dictionary: social_by_id[str(retired_id)]=retired_person
	if tree != null:
		await social_day(c,day,social_by_id,tree)
	else:
		social_day(c,day,social_by_id)
	if trace_max: profile["social_day_us"]=int(profile.get("social_day_us",0))+Time.get_ticks_usec()-social_started
	s["last_day"] = day
	s["days"] = int(s["days"]) + 1

const ProGame = preload("res://scripts/pro_game_skill.gd")

static func record_pro(c: Dictionary, tag: String, team: Array, won: bool, board: Array = [], map_name: String = "", source: String = "TEAM", played_day: int = -1, rounds: int = 24) -> void:
	var day := int(c["day"]) if played_day<0 else played_day
	var s := ensure(c)
	var by_id := index(c)
	if not s["clubs"].has(tag):
		return
	var club: Dictionary = s["clubs"][tag]
	club["maps"] = int(club["maps"]) + 1
	club["wins"] = int(club["wins"]) + int(won)
	var ratings := {}
	var round_counts := {}
	var recorded := {}
	for row in board:
		recorded[str(row["id"])] = row
		ratings[str(row["id"])] = float(row.get("rating", 1.0))
		round_counts[str(row["id"])] = int(row.get("rounds", 24))
	for entry in team:
		var id := str(entry["id"])
		if not by_id.has(id):
			continue
		var p: Dictionary = by_id[id]
		var life: Dictionary = p["career_life"]
		var rating := float(ratings.get(id, clampf(0.75 + float(p["skill"]) / 250.0 + Form.modifier(Form.ensure(p)) / 100.0 + (0.08 if won else -0.08), 0.3, 2.5)))
		# Only the actual participants learn, including emergency stand-ins.
		if recorded.has(id):
			var played: Dictionary = recorded[id]
			var actual_rounds := int(played.get("rounds",rounds))
			ProGame.record(Attributes.ensure(p),str(club.get("tier","")),actual_rounds)
			Attributes.practice(p,str(played.get("map",map_name)),str(played.get("role",p["preferred_role"])),rating,true,source,actual_rounds,day)
			Roles.experience(p,str(played.get("role",p["preferred_role"])),0.45)
		life["pro_maps"] = int(life["pro_maps"]) + 1
		life["pro_wins"] = int(life["pro_wins"]) + int(won)
		life["pro_rating_sum"] = float(life["pro_rating_sum"]) + rating
		if recorded.has(id):
			Chronicle.match_result(p,recorded[id],day,"PRO")
			Form.update(p,"MATCH",day,rating,won,int(recorded[id].get("rounds",rounds)),true)
		life["form"] = float(Form.ensure(p)["form"])-55.0
