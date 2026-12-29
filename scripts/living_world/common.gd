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
			var claimed:=preload("res://scripts/mix_commitment.gd").protected_ids(c,day)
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
								Attributes.Nicknames.sync_club_category(candidate,tag)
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
						Attributes.Nicknames.sync_club_category(available[chosen],tag)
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
				Attributes.Nicknames.sync_club_category(p,tag)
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

const AdaptiveTraining = preload("res://scripts/npc_training_plan.gd")
const ProGame = preload("res://scripts/pro_game_skill.gd")
