extends RefCounted
const HistorySnapshot = preload("res://scripts/profile_history_snapshot.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const Special = preload("res://scripts/special_npc.gd")

const Attributes = preload("res://scripts/player_attributes.gd")
const Roles = preload("res://scripts/role_system.gd")
const Form = preload("res://scripts/player_form.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Market = preload("res://scripts/club_market.gd")
const Schema = preload("res://scripts/save_schema.gd")
const REVIEW_INTERVAL := 28
const SCREAM_ID := "npc_0319"
const FIRST_ID := 1000
const Blueprint = preload("res://scripts/generation_blueprint.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const Dates = preload("res://scripts/career_dates.gd")

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("npc_generations", {}) if c.get("npc_generations", {}) is Dictionary else {}
	Schema.fill(s, {"next_id": FIRST_ID, "last_review": 0, "retired": {}, "retired_aliases": {}, "retired_count": 0, "newcomers": 0, "elo_removed": 0, "elo_added": 0, "elo_recycled": 0, "news": [], "pending_retirements_v2": {}, "review_replacements_v2": 0, "last_attempt_v2": 0, "annual_v2": [], "schema": 1})
	if int(s["next_id"]) < FIRST_ID:
		s["next_id"] = FIRST_ID
	c["npc_generations"] = s
	return s

static func retired(c: Dictionary, id: String) -> bool:
	var s: Dictionary = c.get("npc_generations", {})
	return s.get("retired", {}).has(Accounts.owner_id(id))

static func archived(c: Dictionary, id: String) -> Dictionary:
	var s: Dictionary = c.get("npc_generations", {})
	return s.get("retired", {}).get(id, {})

static func ledger_adjustment(c: Dictionary) -> int:
	var s: Dictionary = c.get("npc_generations", {})
	return int(s.get("elo_removed", 0)) - int(s.get("elo_added", 0)) - int(s.get("elo_recycled", 0))

# Return retired rating to active competition gradually, only through earned wins.
# Never create more rating than the net amount removed by generation turnover.
static func recycle_win(c: Dictionary, deltas: Dictionary, winners: Array) -> void:
	var s := state(c)
	var available := maxi(0, ledger_adjustment(c))
	for p in winners:
		if available <= 0: break
		var id := str(p["id"])
		if Accounts.owner_id(id) != id or int(deltas.get(id,0)) <= 0: continue
		deltas[id] = int(deltas[id]) + 1
		s["elo_recycled"] = int(s["elo_recycled"]) + 1
		available -= 1

static func retirement_probability(age: int, professional: bool, skill: float) -> float:
	var minimum := 33 if professional else 28
	if age < minimum:
		return 0.0
	if age >= Market.PRO_MAX_AGE:
		return 1.0 if professional else 0.0
	var chance := 0.008 + float(age - minimum) * 0.007
	if age >= 36:
		chance += float(age - 35) * 0.018
	if professional and skill >= 75.0:
		chance *= 0.55
	elif skill < 40.0:
		chance *= 1.35
	return clampf(chance, 0.0, 0.50)

static func _reserved(c: Dictionary, external: Array) -> Dictionary:
	var result := {}
	var client := str(c.get("darknet_service",{}).get("active",{}).get("client",""))
	if not client.is_empty(): result[client]=true
	var helper:=str(c.get("darknet_service",{}).get("active",{}).get("helper",""))
	if not helper.is_empty(): result[helper]=true
	for owner in c.get("darknet_service",{}).get("posted_clients",{}): result[str(owner)]=true
	for active in c.get("darknet_service",{}).get("npc_active",{}).values():
		result[str(active["executor"])]=true
		result[str(active["client"])]=true
		var partner:=str(active.get("helper",""))
		if not partner.is_empty(): result[partner]=true
	for id in external:
		result[Accounts.owner_id(str(id))] = true
	# Do not retire a person in a LIVE room, active DM session, human match or duel.
	for room in Schema.dictionary_rows(c.get("live_faceit",{}).get("active",[])):
		var lobby: Dictionary=room.get("lobby",{})
		for member in Schema.dictionary_rows(lobby.get("ours",[]))+Schema.dictionary_rows(lobby.get("theirs",[])):
			result[Accounts.owner_id(str(member.get("id","")))]=true
	var dm: Dictionary = c.get("cybershoke",{})
	for id in dm.get("ids",{}):
		if str(id)!="you": result[Accounts.owner_id(str(id))] = true
	var human: Dictionary = c.get("shared_faceit_queue",{}).get("human",{})
	for id in human.get("ids",[])+human.get("party",[]):
		result[Accounts.owner_id(str(id))] = true
	var now := (int(c.get("day",1))-1)*1440+int(c.get("calendar",{}).get("minute",0))
	var life_time=preload("res://scripts/life_activity_time.gd")
	for person in c.get("faceit_players",[]):
		var activity: Dictionary=person.get("npc_activity",{})
		if int(activity.get("aim_until",-1))>now or int(activity.get("aim_cup_until",-1))>now or life_time.latest_end(person)>now:
			result[str(person["id"])] = true
	var cup: Dictionary = c.get("aim_hub", {}).get("cup", {})
	if cup.get("status", "") == "ACTIVE":
		for id in cup.get("remaining", []):
			result[Accounts.owner_id(str(id))] = true
	# Preserve existing player-run amateur lineups until that legacy feature is
	# replaced by joining NPC mixes. Do not silently break their roster.
	var pro: Dictionary = c.get("pro_career", {})
	if pro.get("contract", {}).is_empty() and not bool(pro.get("amateur",{}).get("recruitment_v1",false)):
		for id in pro.get("amateur", {}).get("roster", []):
			result[Accounts.owner_id(str(id))] = true
	return result

static func _unique_id(c: Dictionary, reserved: Dictionary = {}) -> String:
	var s := state(c)
	var taken := {}
	for p in c.get("faceit_players", []):
		if p is Dictionary: taken[str(p.get("id",""))] = true
	var id := "npc_%04d" % int(s["next_id"])
	while taken.has(id) or reserved.has(id) or s["retired"].has(id) or Streamers.seed_slot(id)>=0:
		s["next_id"] = int(s["next_id"]) + 1
		id = "npc_%04d" % int(s["next_id"])
	s["next_id"] = int(s["next_id"]) + 1
	return id

# Bind once to this career's unique prehistory seed. Legacy saves get their
# own persisted random seed without changing any existing player's identity.
static func _birth_seed(c: Dictionary,s: Dictionary) -> String:
	var seed := str(s.get("birth_seed_v2",""))
	if not seed.is_empty(): return seed
	seed=str(c.get("world_prehistory",{}).get("generation_seed",""))
	if seed.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		seed=str(rng.seed)
	s["birth_seed_v2"]=seed
	return seed

static func newcomer(c: Dictionary, slot: int, day: int, recovery: Dictionary = {}) -> Dictionary:
	var id := _unique_id(c, recovery.get("ids",{}))
	var s := state(c)
	var serial := maxi(int(s.get("birth_serial_v2",0)),int(s["newcomers"]))
	var spec := Blueprint.make(_birth_seed(c,s),serial)
	s["birth_serial_v2"]=serial+1
	var age := int(spec["age"])
	var birth := day - ceili(float(age) * Attributes.YEAR_DAYS) - int(spec["birthday_offset"])
	# Same initial account rating as the human; real wins/losses earn all changes.
	var elo := Accounts.START_ELO
	var name := Accounts.npc_nickname(c, str(spec["seed"]), str(spec["name"]), recovery.get("names",{}))
	spec["name"] = name
	if recovery.has("names"): recovery["names"][name.to_lower()] = true
	var p := {"id":id,"name":name,"country":"EU","elo":elo,"skill":float(spec["start"]),"matches":0,"history":[],"population_slot":slot,"debut_day":day,"day":day,"career_life":{"birth_day":birth},"generation_v2":spec,"preferred_role":str(spec["role"]),"npc_category":"FACEIT","elo_calibrated_v2":true}
	var development := Attributes.ensure(p)
	Attributes.sync_age(p,day,false)
	Roles.init_generated_specialization(p)
	Roles.init_profile(p)
	Form.ensure(p)
	p.erase("day")
	LinkConnections.initialize_npc(p)
	p["career_life"]={"birth_day":int(development["birth_day"]),"talent":Attributes.talent_rate(development),"form":0.0,"club":"","mix":"","relations":{},"training":0,"pro_maps":0,"pro_wins":0,"pro_rating_sum":0.0,"peak_elo":elo,"events":[],"joined":day,"offer":{},"released_day":0}
	return p

static func _news(c: Dictionary, p: Dictionary, day: int, text: String, kind: String) -> void:
	var event := {"day": day, "id": p["id"], "name": p["name"], "text": text, "kind": kind}
	var s := state(c)
	s["news"].push_front(event)
	while s["news"].size() > 100:
		s["news"].pop_back()
	var life: Dictionary = c.get("living_world", {})
	if life.get("events", []) is Array and life.has("events"):
		life["events"].push_front(event.duplicate())
		while life["events"].size() > 80:
			life["events"].pop_back()
	p["career_life"]["events"].push_front(event.duplicate())

# One atomic replacement between completed matches. No identity is ever reused.
static func replace(c: Dictionary, slot: int, day: int, reason: String = "") -> bool:
	var players: Array = c.get("faceit_players", [])
	if slot < 0 or slot >= players.size():
		return false
	var p: Dictionary = players[slot]
	var id := str(p["id"])
	var s := state(c)
	if s["retired"].has(id):
		return false
	var former_club := str(p["career_life"].get("club", ""))
	if not Market.replace_retiree(c,id,day,"CATALOG_REMOVED" if reason=="CATALOG_REMOVED" else "RETIREMENT"):
		return false
	# A retirement opens a real vacancy; the remaining team can recruit.
	var life: Dictionary = c["living_world"]
	var mix_id := str(p["career_life"].get("mix", ""))
	if life["mixes"].has(mix_id):
		life["mixes"][mix_id]["roster"].erase(id)
		life["mixes"][mix_id]["vacant_since"]=day
	p["career_life"]["club"] = ""
	Attributes.Nicknames.sync_club_category(p,"")
	p["career_life"]["mix"] = ""
	p["career_life"]["offer"] = {}
	p["career_life"]["peak_elo"] = maxi(int(p["career_life"]["peak_elo"]), int(p["elo"]))
	p["retired_day"] = day
	if p.get("academy_v1") is Dictionary:
		load("res://scripts/club_academy.gd").finish(p,str(p["academy_v1"].get("club","")),day)
	Chronicle.observe(p,day,true)
	p["last_club"] = former_club
	var injury := Injuries.episode(Injuries.condition(p))
	var medical := reason=="INJURY" or (not injury.is_empty() and bool(injury.get("career_ending",false)) and int(injury["severity"]) == 3)
	p["retirement_reason"]="CATALOG_REMOVED" if reason=="CATALOG_REMOVED" else ("INJURY" if medical else "CAREER_END")
	if reason!="CATALOG_REMOVED": _news(c,p,day,("%s завершил карьеру после тяжёлой травмы." if medical else "%s завершил карьеру.") % p["name"],"RETIREMENT")
	LinkConnections.cancel_pending(c,id)
	var archived_person := HistorySnapshot.profile(p)
	LinkConnections.strip_account_consent(archived_person)
	s["retired"][id] = archived_person
	s["pending_retirements_v2"].erase(id)
	s["retired_count"] = int(s["retired_count"]) + 1
	s["elo_removed"] = int(s["elo_removed"]) + (0 if bool(p.get("faceit_no_account",false)) else int(p["elo"]))
	var accounts := Accounts.state(c)
	for alias_id in accounts["npc"].keys():
		var alias: Dictionary = accounts["npc"][alias_id]
		if alias["owner"] != id:
			continue
		var archived_alias := alias.duplicate(true)
		LinkConnections.strip_account_consent(archived_alias)
		s["retired_aliases"][alias_id] = archived_alias
		s["elo_removed"] = int(s["elo_removed"]) + int(alias["elo"])
		accounts["npc"].erase(alias_id)
	var fresh := newcomer(c, slot, day)
	if bool(p.get("public_return_extra_v1",false)): fresh["public_return_extra_v1"]=true
	Chronicle.observe(fresh,day,true)
	players[slot] = fresh
	s["newcomers"] = int(s["newcomers"]) + 1
	s["elo_added"] = int(s["elo_added"]) + int(fresh["elo"])
	_news(c, fresh, day, "%s зарегистрировался на FACEIT." % fresh["name"], "DEBUT")
	return true

# One-time catalog removal. Existing match snapshots and rating ledgers are
# historical evidence; do not rewrite another player's results or reuse the ID.
static func _remove_media_social(s: Dictionary,id: String) -> void:
	for key in ["friends","team_friends","contacts","invites","legacy_contacts","muted","blocked"]:
		var rows: Variant=s.get(key,[])
		if rows is Array:
			for value in rows.duplicate():
				if Accounts.owner_id(str(value))==id: rows.erase(value)
	for key in ["friend_requests","friend_links","invite_expiry","invite_cooldown","requeue_offers","requeue_until","party_cooldown","reciprocal_offers","opponent_party_offers","duel_offers","dm_pending_offer","delayed_dm","dm_threads"]:
		var rows: Variant=s.get(key,{})
		if rows is Dictionary:
			for value in rows.keys():
				if Accounts.owner_id(str(value))==id: rows.erase(value)
	var sessions: Dictionary=s.get("party_sessions",{})
	for key in ["plans","series","requests","breaks"]:
		var rows: Variant=sessions.get(key,{})
		if rows is Dictionary:
			for value in rows.keys():
				if Accounts.owner_id(str(value))==id: rows.erase(value)
	for stack in sessions.get("stacks",{}).values():
		if stack is Dictionary and stack.get("members") is Array:
			for value in stack["members"].duplicate():
				if Accounts.owner_id(str(value))==id: stack["members"].erase(value)

static func remove_catalog_media(c: Dictionary,day: int) -> void:
	if bool(c.get("catalog_media_removed_v2",false)): return
	for id in Streamers.REMOVED_MEDIA_IDS:
		if not _remove_catalog_identity(c, day, id): return
	c["catalog_media_removed_v2"]=true

static func _remove_catalog_identity(c: Dictionary, day: int, id: String) -> bool:
	var players: Array=c.get("faceit_players",[])
	for slot in range(players.size()):
		if str(players[slot].get("id",""))!=id: continue
		# Reuse the normal replacement transaction (contracts, mix, aliases,
		# rating accounting, unique newcomer and inherited population slot).
		if not replace(c,slot,day,"CATALOG_REMOVED"): return false
		break
	var s := state(c)
	if s["retired"].has(id): s["retired"][id]["retirement_reason"]="CATALOG_REMOVED"
	s["pending_retirements_v2"].erase(id)
	var accounts := Accounts.state(c)
	# Also repair stale aliases on already-archived legacy identities.
	for alias_id in accounts["npc"].keys():
		var alias: Dictionary=accounts["npc"][alias_id]
		if str(alias.get("owner",""))!=id: continue
		if not s["retired_aliases"].has(alias_id):
			var archived_alias := alias.duplicate(true)
			archived_alias["retired_day"]=day
			archived_alias["retirement_reason"]="CATALOG_REMOVED"
			LinkConnections.strip_account_consent(archived_alias)
			s["retired_aliases"][alias_id]=archived_alias
			s["elo_removed"]=int(s["elo_removed"])+int(alias.get("elo",0))
		accounts["npc"].erase(alias_id)
	LinkConnections.cancel_pending(c,id)
	_remove_media_social(c.get("faceit_social",{}),id)
	for account in accounts["own"].values():
		if account is Dictionary: _remove_media_social(account.get("data",{}).get("faceit_social",{}),id)
	var private_people: Dictionary=c.get("link_private_inbox",{}).get("people",{})
	private_people.erase("link:"+id)
	for inbox in private_people.values():
		if inbox is Dictionary: _remove_media_social(inbox,id)
	var groups: Dictionary=c.get("link_groups",{}).get("groups",{})
	for key in groups.keys():
		var group: Dictionary=groups[key]
		if group.get("members") is Array:
			group["members"].erase(id)
	var queue: Dictionary=c.get("shared_faceit_queue",{})
	for key in ["entries","cooldown"]:
		if queue.get(key) is Dictionary: queue[key].erase(id)
	var lfg: Dictionary=c.get("underground_lfg",{}).get("groups",{})
	for key in lfg.keys():
		if id in lfg[key].get("members",[]): lfg.erase(key)
	var amateur: Dictionary=c.get("pro_career",{}).get("amateur",{})
	if amateur.get("roster") is Array: amateur["roster"].erase(id)
	return true

# News is based on actual earned peak/pro maps, not potential or talent labels.
# Each milestone is emitted once, on a monthly review, never for a mere cap.
static func _observe_generation(c: Dictionary,p: Dictionary,day: int) -> void:
	if not p.has("generation_v2"): return
	var life: Dictionary=p.get("career_life",{})
	var d: Dictionary=p.get("development",{})
	var reached: Dictionary=p.get("generation_milestones_v2",{})
	var milestone := ""
	var message := ""
	if float(d.get("peak_ovr",p["skill"]))>=96.0 and not reached.has("WORLD_CLASS"):
		milestone="WORLD_CLASS"
		message="%s достиг 96 OVR — новое поколение мировой элиты."%p["name"]
		reached["ELITE"]=day
	elif float(d.get("peak_ovr",p["skill"]))>=90.0 and not reached.has("ELITE"):
		milestone="ELITE"
		message="%s достиг 90 OVR благодаря матчам и тренировкам."%p["name"]
	elif int(life.get("pro_maps",0))>0 and not reached.has("PRO_DEBUT"):
		milestone="PRO_DEBUT"
		message="%s сыграл первый профессиональный матч."%p["name"]
	if not milestone.is_empty():
		reached[milestone]=day
		_news(c,p,day,message,milestone)
	p["generation_milestones_v2"]=reached

static func distribution(c: Dictionary, day: int) -> Dictionary:
	var counts := [0,0,0,0,0,0,0]
	var youth := 0
	var generated := 0
	var sum := 0.0
	var players: Array=c.get("faceit_players",[])
	for p in players:
		var skill := float(p.get("skill",0.0))
		sum+=skill
		var band := 0 if skill>=96.0 else (1 if skill>=90.0 else (2 if skill>=80.0 else (3 if skill>=70.0 else (4 if skill>=60.0 else (5 if skill>=40.0 else 6)))))
		counts[band]+=1
		if int(p.get("development",{}).get("age",99))<21: youth+=1
		if p.has("debut_day"): generated+=1
	var s := state(c)
	return {"day":day,"population":players.size(),"mean_ovr":snappedf(sum/maxi(1,players.size()),0.01),"bands":counts,"under_21":youth,"generated":generated,"retired":int(s["retired_count"]),"born":int(s["newcomers"]),"pending":s["pending_retirements_v2"].size()}

# Restore ScreaM from the retired archive when upgrading an existing save.
# The replacement NPC remains active; no existing career or FACEIT Elo is discarded.
static func _restore_scream_prime(c: Dictionary,day: int,s: Dictionary) -> void:
	var retired: Dictionary=s.get("retired",{}) if s.get("retired",{}) is Dictionary else {}
	if not retired.has(SCREAM_ID):
		return
	var players: Array=c.get("faceit_players",[])
	for active in players:
		if active is Dictionary and Accounts.owner_id(str(active.get("id","")))==SCREAM_ID:
			retired.erase(SCREAM_ID)
			s["retired"]=retired
			return
	var p: Dictionary=retired[SCREAM_ID].duplicate(true)
	var restored_elo := int(p.get("elo",0))
	var account_state := Accounts.state(c)
	var aliases: Dictionary=s.get("retired_aliases",{}) if s.get("retired_aliases",{}) is Dictionary else {}
	for alias_id in aliases.keys():
		var alias: Dictionary=aliases[alias_id] if aliases[alias_id] is Dictionary else {}
		if Accounts.owner_id(str(alias.get("owner","")))==SCREAM_ID:
			account_state["npc"][str(alias_id)]=alias.duplicate(true)
			restored_elo+=int(alias.get("elo",0))
			aliases.erase(alias_id)
	s["retired_aliases"]=aliases
	p.erase("retired_day")
	p.erase("retirement_reason")
	p["day"]=day
	p["population_slot"]=players.size()
	p["public_return_extra_v1"]=true
	var life: Dictionary=p.get("career_life",{}) if p.get("career_life",{}) is Dictionary else {}
	life["club"]=""
	Attributes.Nicknames.sync_club_category(p,"")
	life["mix"]=""
	life["offer"]={}
	p["career_life"]=life
	Attributes.ensure(p,SCREAM_ID,false)
	Attributes.sync_age(p,day,false)
	players.append(p)
	c["faceit_players"]=players
	retired.erase(SCREAM_ID)
	s["retired"]=retired
	s["retired_count"]=maxi(0,int(s.get("retired_count",0))-1)
	s["elo_removed"]=maxi(0,int(s.get("elo_removed",0))-restored_elo)
	_news(c,p,day,"%s вернулся в активную карьеру в своей прайм-версии."%str(p.get("name","ScreaM")),"CAREER_RETURN")

# Media and sports NPCs have careers outside Counter-Strike. Age-based
# retirement from competitive esports must not remove them from casual play.
static func _casual_public(person: Dictionary) -> bool:
	return str(person.get("pre_club_category",person.get("npc_category",""))) in ["STREAMER","ATHLETE"] or bool(person.get("streamer_pack",false))

# A professional exit releases the roster position, not the person or account.
static func retire_pro(c: Dictionary,p: Dictionary,day: int,reason: String="RETIREMENT",club_tag: String="") -> bool:
	var id:=str(p["id"])
	var life: Dictionary=p["career_life"]
	var former:=club_tag if not club_tag.is_empty() else str(life.get("club",""))
	if former.is_empty(): return true
	if not Market.replace_retiree(c,id,day,reason): return false
	p["pro_retired_day_v1"]=int(p.get("pro_retired_day_v1",day))
	if Special.is_identity(id): Special.team_left(p,day)
	p["last_club"]=former
	life["club"]=""
	Attributes.Nicknames.sync_club_category(p,"")
	life["offer"]={}
	if p.get("academy_v1") is Dictionary:
		load("res://scripts/club_academy.gd").finish(p,str(p["academy_v1"].get("club","")),day)
	p.erase("life_phase_v1")
	_news(c,p,day,"%s завершил профессиональную карьеру, но продолжает играть в CS в свободное время."%str(p.get("name",id)),"PRO_RETIREMENT")
	Chronicle.observe(p,day,true)
	return true

# Daily hard cap, independent of monthly retirement rolls and authored arcs.
# An already started match keeps its frozen lineup; no new pro lineup may
# include an ineligible player. The roster contract itself ends on this day.
static func enforce_pro_age_limit(c: Dictionary,day: int) -> int:
	var market:=Market.state(c)
	var index:=Market._profile_index(c)
	var due: Dictionary={}
	for tag in market["clubs"]:
		for deal in market["clubs"][tag]["roster"]:
			var id:=str(deal.get("id",""))
			var person: Dictionary=index.get(id,{})
			if not person.is_empty() and not Market.pro_age_eligible(person,day):
				due[id]=str(tag)
	var count:=0
	var pending: Dictionary=state(c)["pending_retirements_v2"]
	for id in due:
		if retire_pro(c,index[id],day,"AGE_LIMIT",str(due[id])):
			if pending.get(id,{}).get("reason")=="CAREER_END": pending.erase(id)
			count+=1
	return count

static func restore_public_careers(c: Dictionary,day: int) -> int:
	var s := state(c)
	var retired: Dictionary=s["retired"]
	var players: Array=c.get("faceit_players",[])
	var active := {}
	var indexed := false
	var count := 0
	for id in retired.keys():
		var old: Variant=retired[id]
		if str(id) in Streamers.REMOVED_MEDIA_IDS or not old is Dictionary: continue
		# Legacy archives sometimes lack the explicit reason. Never restore an
		# explicitly medical retirement or an unresolved career-ending injury.
		var reason:=str(old.get("retirement_reason",""))
		if reason!="CAREER_END":
			if not reason.is_empty() or not old.has("retired_day"): continue
			# Both injury accessors only inspect the saved condition.
			var medical:=Injuries.episode(Injuries.condition(old))
			if bool(medical.get("career_ending",false)): continue
		# Most days the archive is empty or contains only permanent exits.
		# Build the duplicate guard once, only when a return is possible.
		if not indexed:
			for current in players:
				if current is Dictionary: active[str(current.get("id",""))]=true
			indexed=true
		if active.has(str(id)): continue
		var p: Dictionary=old.duplicate(true)
		var exit_day:=int(p.get("retired_day",day))
		if not str(p.get("last_club","")).is_empty() or int(p.get("career_life",{}).get("pro_maps",0))>0:
			p["pro_retired_day_v1"]=exit_day
		p.erase("retired_day")
		p.erase("retired")
		p.erase("retirement_reason")
		p.erase("_npc_account_intents")
		p["day"]=day
		p["population_slot"]=players.size()
		p["public_return_extra_v1"]=true
		var life: Dictionary=p.get("career_life",{})
		life["club"]=""
		Attributes.Nicknames.sync_club_category(p,"")
		life["mix"]=""
		life["offer"]={}
		p["career_life"]=life
		p.erase("life_phase_v1")
		# Preserve saved identity, all stats and existing relationships; only
		# restore missing catalog lifestyle metadata for old archived people.
		var source:=Streamers.roster_profile(str(id))
		if not source.is_empty():
			if not p.has("npc_category"): p["npc_category"]=str(source.get("category","FACEIT"))
			if not p.has("npc_occupation") and source.has("occupation"): p["npc_occupation"]=str(source["occupation"])
			if not p.has("performer_schedule_profile") and source.has("schedule_profile"): p["performer_schedule_profile"]=str(source["schedule_profile"])
			if not p.has("life_preferences") and source.get("life_preferences") is Dictionary: p["life_preferences"]=source["life_preferences"].duplicate(true)
		Attributes.ensure(p,str(id),false)
		Attributes.sync_age(p,day,false)
		players.append(p)
		Accounts.repair_registered_nickname(c,p,str(p.get("faceit_account_uid","")),"faceit_name")
		active[str(id)]=true
		retired.erase(id)
		s["pending_retirements_v2"].erase(id)
		s["retired_count"]=maxi(0,int(s["retired_count"])-1)
		if not bool(p.get("faceit_no_account",false)):
			s["elo_removed"]=int(s["elo_removed"])-int(p.get("elo",0))
		_news(c,p,day,"%s снова играет в CS в свободное время."%str(p.get("name",id)),"CAREER_RETURN")
		count+=1
	c["faceit_players"]=players
	return count

# Preserve historical accounts and their rating ledger, but stop offering them
# as live smurfs. Busy owners and contract accounts are deferred until safe.
static func archive_public_aliases(c: Dictionary,day: int,excluded: Array = []) -> void:
	var accounts: Dictionary=Accounts.state(c)["npc"]
	var needed := {}
	for id in accounts:
		var row: Dictionary=accounts[id]
		if not bool(row.get("locked",false)) and not bool(row.get("darknet_contract",false)):
			needed[str(row.get("owner",""))]=true
	if needed.is_empty(): return
	var owners := {}
	for p in c.get("faceit_players",[]):
		if not p is Dictionary: continue
		var uid:=str(p.get("id",""))
		if needed.has(uid) and LinkConnections.public_identity(p): owners[uid]=p
	# Retain account order and last matching public owner on legacy duplicates.
	var candidates: Array=[]
	for id in accounts:
		var row: Dictionary=accounts[id]
		if owners.has(str(row.get("owner",""))) and not bool(row.get("locked",false)) and not bool(row.get("darknet_contract",false)):
			candidates.append(id)
	if candidates.is_empty(): return
	var reserved := _reserved(c,excluded)
	var s := state(c)
	for id in candidates:
		var row: Dictionary=accounts[id]
		var owner_id := str(row.get("owner",""))
		if reserved.has(owner_id) or s["retired_aliases"].has(id): continue
		var archived: Dictionary=row.duplicate(true)
		archived["retired_day"]=day
		archived["retirement_reason"]="PUBLIC_PRIMARY_ONLY"
		LinkConnections.cancel_pending(c,owner_id,str(id),str(row.get("account_uid","")))
		LinkConnections.strip_account_consent(archived)
		s["retired_aliases"][id]=archived
		s["elo_removed"]=int(s["elo_removed"])+int(row.get("elo",0))
		accounts.erase(id)
		owners[owner_id].erase("_npc_account_intents")

# Decisions survive busy sessions and reloads. Every unreserved pending
# retirement is processed; no monthly quota silently delays life-cycle events.
static func review(c: Dictionary, day: int, excluded: Array = []) -> int:
	var s := state(c)
	_restore_scream_prime(c,day,s)
	var restored := restore_public_careers(c,day)
	if restored>0: LinkConnections.sync_pro_connections(c)
	archive_public_aliases(c,day,excluded)
	var pending: Dictionary=s["pending_retirements_v2"]
	var scheduled := day%REVIEW_INTERVAL==0 and day>int(s["last_review"])
	if not scheduled and pending.is_empty():
		return restored
	if day<=int(s["last_attempt_v2"]): return restored
	s["last_attempt_v2"]=day
	var players: Array=c.get("faceit_players",[])
	if scheduled:
		s["last_review"]=day
		s["review_replacements_v2"]=0
		for p in players:
			_observe_generation(c,p,day)
			var id := str(p["id"])
			if pending.has(id): continue
			if Special.is_identity(id) and Special.arc_elapsed(p,day)<=Special.ARC_DAYS: continue
			var age := int(Attributes.ensure(p)["age"])
			var professional := not str(p["career_life"].get("club","")).is_empty()
			var chance := retirement_probability(age,professional,float(p["skill"]))
			# Age alone never removes casual players from public servers.
			if not professional or p.has("pro_retired_day_v1"): chance=0.0
			var injury := Injuries.episode(Injuries.condition(p))
			if not injury.is_empty() and bool(injury.get("career_ending",false)) and int(injury["severity"])==3 and day>=int(injury["start"])+28 and day<int(injury["end"]):
				pending[id]={"day":day,"age":100+age,"reason":"INJURY"}
				continue
			if chance<=0.0: continue
			var rng := RandomNumberGenerator.new()
			rng.seed=("%s/retire/%d"%[id,day]).hash()
			if rng.randf()<chance:
				pending[id]={"day":day,"age":age,"reason":"CAREER_END"}
	var count := 0
	if not pending.is_empty():
		var reserved := _reserved(c,excluded)
		var slots := {}
		for i in range(players.size()): slots[str(players[i]["id"])]=i
		var candidates: Array=[]
		for id in pending.keys():
			if not slots.has(id):
				pending.erase(id)
				continue
			if reserved.has(id): continue
			var decision: Dictionary=pending[id]
			var person: Dictionary=players[int(slots[id])]
			if decision.get("reason")=="CAREER_END" and (str(person.get("career_life",{}).get("club","")).is_empty() or person.has("pro_retired_day_v1")):
				pending.erase(id)
				continue
			candidates.append({"id":id,"slot":slots[id],"age":int(decision["age"]),"day":int(decision["day"]),"reason":str(decision["reason"])})
		candidates.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
			if int(a["age"])!=int(b["age"]): return int(a["age"])>int(b["age"])
			if int(a["day"])!=int(b["day"]): return int(a["day"])<int(b["day"])
			return str(a["id"])<str(b["id"]))
		for candidate in candidates:
			var slot:=int(candidate["slot"])
			if str(candidate["reason"])=="CAREER_END":
				if retire_pro(c,players[slot],day):
					pending.erase(str(candidate["id"]))
					count+=1
			else:
				if replace(c,slot,day,str(candidate["reason"])):
					count+=1
					s["review_replacements_v2"]=int(s["review_replacements_v2"])+1
	if scheduled:
		var report := distribution(c,day)
		s["latest_distribution_v2"]=report
		# One small snapshot per calendar year, retained for the whole career.
		var year := int(Dates.date(day)["year"])
		var annual: Array=s["annual_v2"]
		if annual.is_empty() or int(annual[-1].get("year",-1))!=year:
			report["year"]=year
			annual.append(report.duplicate(true))
	return count+restored
