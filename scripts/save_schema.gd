extends RefCounted
const WorldLinks=preload("res://scripts/save_manager/world_links.gd")
const ChemistryRestore=preload("res://scripts/career_chemistry_restore.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")

const Data = preload("res://scripts/game_data.gd")
const CreationBirth = preload("res://scripts/career_creation_birth.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const DerivedData = preload("res://scripts/save_derived_data.gd")

static func compatible(value: Variant, fallback: Variant) -> bool:
	if fallback is int or fallback is float:
		return (value is int or value is float) and is_finite(float(value))
	return typeof(value) == typeof(fallback)

static func fill(data: Dictionary, defaults: Dictionary) -> void:
	for key in defaults:
		if not data.has(key) or not compatible(data[key], defaults[key]):
			data[key] = defaults[key]

# For hot state readers only. A constant template is never inserted into
# the save: create fresh, writable containers only on repair or creation.
# Ordered validation and numeric compatibility are identical to fill().
static func fill_template(data: Dictionary,defaults: Dictionary) -> void:
	for key in defaults:
		var fallback: Variant=defaults[key]
		if data.has(key) and compatible(data[key],fallback): continue
		if fallback is Array:
			data[key]=[] if fallback.is_empty() else fallback.duplicate(true)
		elif fallback is Dictionary:
			data[key]={} if fallback.is_empty() else fallback.duplicate(true)
		else:
			data[key]=fallback

static func dictionary_rows(value: Variant) -> Array:
	var result: Array = []
	if value is Array:
		for entry in value:
			if entry is Dictionary:
				result.append(entry)
	return result

# Only the identity/rating are required to recognize a career. Optional
# ledgers added by different versions must not invalidate the entire file.
static func readable(data: Dictionary) -> bool:
	return data.get("player_name") is String and not str(data["player_name"]).strip_edges().is_empty() and compatible(data.get("elo"),0)

# The public default still preserves the caller's input. SaveManager owns
# its freshly parsed JSON tree, so loading from disk needs no second copy.
# Only mutates a profile owned by the detached restore. Keep the public
# normalizer's serial path, including malformed/legacy input handling.
static func _normalize_owned_profile(p: Dictionary,id: String) -> void:
	fill(p, {"name": id, "country": "EU", "elo": 650, "skill": 34.0, "matches": 0, "history": [], "role_skills": {}, "role_matches": {}, "development": {}, "condition": {}, "career_life": {}})
	p["elo"] = maxi(400, int(p["elo"]))
	p["history"] = dictionary_rows(p["history"])
	Chronicle.pack_existing(p)

static func normalize(data: Dictionary, take_ownership: bool = false, knowledge_linked: bool = false, private_json: bool = false, chemistry: ChemistryRestore = null, compact_graphs: bool = false) -> Dictionary:
	var c := data if take_ownership else data.duplicate(true)
	if not knowledge_linked: DerivedData.relink_knowledge(c)
	fill(c, Data.fresh_career())
	c["day"] = maxi(1, int(c["day"]))
	c["elo"] = maxi(400, int(c["elo"]))
	for key in ["matches", "wins", "losses"]:
		c[key] = maxi(0, int(c[key]))
	c["peak_elo"] = maxi(int(c["peak_elo"]), int(c["elo"]))
	for key in ["history", "faceit_history", "match_archive"]:
		c[key] = dictionary_rows(c[key])
	# Keep valid NPC records, even when a previous population migration was interrupted.
	var players: Array = []
	var identities := {}
	var parallel_profiles: bool=private_json and take_ownership and knowledge_linked and c["faceit_players"].size()>=128 and not OS.has_feature("web") and OS.get_processor_count()>=4 and WorkerThreadPool.get_caller_task_id()==-1 and int(OS.get_memory_info().get("available",0))>=2*1024*1024*1024
	var profile_ids: PackedStringArray=[]
	# Filter malformed rows and duplicate IDs in one pass. The intermediate
	# array of every valid NPC is unnecessary while building the final roster.
	for p in c["faceit_players"]:
		if not p is Dictionary: continue
		var id := str(p.get("id", ""))
		if id.is_empty() or id == "you" or identities.has(id):
			continue
		identities[id] = p
		if parallel_profiles: profile_ids.append(id)
		else: _normalize_owned_profile(p,id)
		players.append(p)
	if parallel_profiles and not players.is_empty():
		# Identities have already been filtered, so each worker owns a
		# distinct mutable row. Join before graph repair or publication.
		var ready:=func(i: int): _normalize_owned_profile(players[i],profile_ids[i])
		var group:=WorkerThreadPool.add_group_task(ready,players.size(),mini(4,players.size()),false,"Normalize detached NPC profiles")
		if group>=0: WorkerThreadPool.wait_for_group_task_completion(group)
		else:
			for i in players.size(): ready.call(i)
	c["faceit_players"] = players
	var compact:=compact_graphs and private_json and take_ownership
	var bonds_compacted:=false
	if private_json and take_ownership and knowledge_linked and identities.size()>=128 and not OS.has_feature("web") and OS.get_processor_count()>=4 and WorkerThreadPool.get_caller_task_id()==-1:
		if chemistry!=null and chemistry.apply_if_current(c):
			bonds_compacted=_contact_batches(identities,compact)
		else:
			bonds_compacted=_restore_graphs(c,identities,compact)
	else:
		normalize_npc_contacts(identities)
		reconcile_npc_bonds(identities,take_ownership,take_ownership and knowledge_linked)
		Chemistry.normalize(c)
	# A complete match report is needed for replay. Incomplete legacy reports
	# are retained separately, and the career's counters/history remain intact.
	var last: Dictionary = c["last_match"]
	if not last.is_empty() and not valid_match(last):
		c["legacy_last_match"] = last
		c["last_match"] = {}
	for key in ["development", "calendar", "club_market", "faceit_season_clock", "aim_hub", "cybershoke"]:
		if not c.get(key, {}) is Dictionary:
			c[key] = {}
	if c.has("development") and not c["development"].is_empty():
		CreationBirth.migrate_player(c,c["development"])
	c["live_faceit"] = normalize_live(c.get("live_faceit", {}))
	var calendar: Dictionary = c.get("calendar", {})
	if calendar.has("history"):
		var history: Array = []
		# Only the first 100 valid entries are retained by the existing schema.
		# Do not scan/allocate an intermediate array for the rest of the history.
		var raw_history: Variant=calendar["history"]
		for entry in (raw_history if raw_history is Array else []):
			if not entry is Dictionary: continue
			if compatible(entry.get("day"),0) and entry.get("activity") is String:
				fill(entry,{"start":"","end":"","detail":""})
				history.append(entry)
			if history.size() >= 100:
				break
		calendar["history"] = history
	# Revalidate after loading rather than trusting a flag written by an older build.
	# Archived identities are not active population slots. Preserve all history.
	if not c.get("npc_generations", {}) is Dictionary:
		c["npc_generations"] = {}
	var generations: Dictionary = c.get("npc_generations", {})
	fill(generations, {"retired": {}, "retired_aliases": {}, "news": [], "next_id": 1000, "last_review": 0, "elo_added": 0, "elo_removed": 0, "retired_count": 0, "newcomers": 0})
	# Keep damaged archive entries separately, rather than passing null rows to
	# profile/alias lookups or discarding their original contents.
	var damaged: Dictionary = c.get("recovery_archive",{}) if c.get("recovery_archive",{}) is Dictionary else {}
	for key in ["retired","retired_aliases"]:
		var archive: Dictionary = generations[key]
		for id in archive.keys():
			if not archive[id] is Dictionary:
				damaged[key+"/"+str(id)] = archive[id]
				archive.erase(id)
			else:
				Chronicle.pack_existing(archive[id])
	var accounts: Dictionary = c.get("faceit_accounts",{})
	var aliases: Variant = accounts.get("npc",{})
	if aliases is Dictionary:
		for alias in aliases.values():
			if alias is Dictionary: Chronicle.pack_existing(alias)
	if not damaged.is_empty():
		c["recovery_archive"] = damaged
	c["npc_generations"] = generations
	c.erase("population_schema_v3")
	c.erase("population_schema_v4")
	c.erase("world_fields_checked_v4")
	c["faceit_accounts"].erase("account_schema_v4")
	c["living_world"].erase("startup_schema_v3")
	c["player_mail"] = normalize_mail(c.get("player_mail",{}),int(c["day"]))
	if compact: WorldLinks.compact_owned(c,true,bonds_compacted)
	return c

static func valid_match(match_data: Dictionary) -> bool:
	if not match_data.get("rounds", []) is Array or not match_data.get("scoreboard", []) is Array or not match_data.get("lobby", {}) is Dictionary:
		return false
	var lobby: Dictionary = match_data.get("lobby", {})
	if lobby.is_empty():
		return match_data.has("won") and match_data.has("our_score") and match_data.has("enemy_score")
	if not lobby.get("ours") is Array or not lobby.get("theirs") is Array:
		return false
	if lobby["ours"].size() != 5 or lobby["theirs"].size() != 5 or match_data.get("scoreboard", []).size() != 10 or match_data.get("rounds", []).is_empty():
		return false
	if not lobby.has("map") or not lobby.has("server") or not match_data.has("won") or not match_data.has("our_score") or not match_data.has("enemy_score"):
		return false
	for p in lobby["ours"] + lobby["theirs"]:
		if not p is Dictionary or not p.has("id") or not p.has("name") or not p.has("elo") or not p.get("stats") is Dictionary:
			return false
	for key in ["our_avg","enemy_avg","gain","loss"]:
		if not compatible(lobby.get(key),0):
			return false
	if not compatible(match_data.get("elo_delta"),0):
		return false
	if lobby.has("role_plan_ours") and (not lobby["role_plan_ours"] is Dictionary or not compatible(lobby["role_plan_ours"].get("friction"),0)):
		return false
	for row in match_data["scoreboard"]:
		if not valid_scoreboard_row(row):
			return false
	for p in lobby["ours"]+lobby["theirs"]:
		if not compatible(p.get("rank"),0) or not compatible(p.get("matches"),0):
			return false
		for key in ["count","winrate","avg_kills","kd","hs"]:
			if not compatible(p["stats"].get(key),0):
				return false
	for entry in match_data["rounds"]:
		if not entry is Dictionary or not entry.get("side") is String or not entry.get("note") is String:
			return false
		for key in ["number","our_score","enemy_score"]:
			if not compatible(entry.get(key),0):
				return false
		if not entry.get("events",[]) is Array:
			return false
		for event in entry.get("events",[]):
			if not event is Dictionary or not event.get("text") is String:
				return false
	return true

static func valid_scoreboard_row(row: Variant) -> bool:
	if not row is Dictionary or not row.get("id") is String or not row.get("name") is String or not row.get("role") is String:
		return false
	for key in ["team","kills","deaths","assists","damage","headshots","multi","kas","rating"]:
		if not compatible(row.get(key),0):
			return false
	return int(row["team"]) in [0,1]


# Retain valid spectator matches independently; broken fixtures must not
# enter the simulator or reserve players forever.
static func live_owner(id: String) -> String:
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()==4:
			return "npc_"+parts[2]
	return id

static func normalize_live(value: Variant) -> Dictionary:
	var s: Dictionary = value if value is Dictionary else {}
	fill(s, {"active": [], "recent": [], "serial": 0, "carry": 0, "last_spawn": -1})
	var seen := {}
	var active_players := {}
	var serial := maxi(0, int(s["serial"]))
	for key in ["active", "recent"]:
		var rows: Array = []
		for game in dictionary_rows(s[key]):
			var id := str(game.get("id",""))
			if id.is_empty() or seen.has(id) or not valid_live_game(game):
				continue
			if key == "active":
				if bool(game.get("finished",false)):
					continue
				var conflict := false
				for p in game["lobby"]["ours"] + game["lobby"]["theirs"]:
					if active_players.has(live_owner(str(p["id"]))):
						conflict = true
				if conflict:
					continue
				for p in game["lobby"]["ours"] + game["lobby"]["theirs"]:
					active_players[live_owner(str(p["id"]))] = true
			game["finished"] = key == "recent"
			seen[id] = true
			if id.is_valid_int():
				serial = maxi(serial,int(id))
			rows.append(game)
			if key=="recent" and rows.size()>=20:
				break
			# Active rooms are in-flight games, not a history window.
			# All valid disjoint active rosters must survive a save/load.
		s[key] = rows
	s["serial"] = serial
	s["carry"] = maxi(0, int(s["carry"]))
	return s

static func valid_live_game(game: Dictionary) -> bool:
	if not compatible(game.get("seed"),0) or not compatible(game.get("rounds"),0):
		return false
	if int(game["rounds"]) < 0 or int(game["rounds"]) > 220:
		return false
	var lobby: Dictionary = game.get("lobby",{}) if game.get("lobby",{}) is Dictionary else {}
	if not lobby.get("ours") is Array or not lobby.get("theirs") is Array:
		return false
	if lobby["ours"].size()!=5 or lobby["theirs"].size()!=5 or not lobby.get("map") is String or not compatible(lobby.get("our_avg"),0.0) or not compatible(lobby.get("enemy_avg"),0.0):
		return false
	var ids := {}
	for p in lobby["ours"]+lobby["theirs"]:
		if not p is Dictionary or not p.get("id") is String or not p.get("name") is String:
			return false
		var id := live_owner(str(p["id"]))
		if id == "you" or id.is_empty() or ids.has(id) or not compatible(p.get("elo"),0) or not compatible(p.get("skill"),0.0):
			return false
		ids[id] = true
		for field in ["development","condition","role_skills","role_matches"]:
			if p.has(field) and not p[field] is Dictionary:
				return false
	return true


static func detailed_archive(value: Variant) -> Array:
	var rows: Array = []
	for row in dictionary_rows(value):
		var complete := true
		for key in ["number","kills","deaths","assists","adr","rating","elo","delta"]:
			if not compatible(row.get(key),0):
				complete = false
		for key in ["map","opponent","score"]:
			if not row.get(key) is String:
				complete = false
		if complete and row.get("won") is bool:
			rows.append(row)
	return rows

# Optional mail data must not prevent a valid career from opening. Keep valid
# letters and recover the serial from their IDs instead of trusting old counters.
static func normalize_mail(value: Variant,day: int) -> Dictionary:
	var s: Dictionary = value if value is Dictionary else {}
	fill(s,{"messages":[],"seen":{},"serial":0,"introduced":false,"salary_by_club":{}})
	var rows: Array = []
	var ids := {}
	var serial := maxi(0,int(s["serial"]))
	for m in dictionary_rows(s["messages"]):
		if not compatible(m.get("id"),0) or int(m["id"])<=0 or ids.has(int(m["id"])): continue
		if not m.get("kind") is String or not m.get("subject") is String: continue
		fill(m,{"sender":"","detail":"","tag":"","status":"","day":day,"expires":0,"read":false,"archived":false,"terms":{}})
		m["day"]=maxi(1,int(m["day"]))
		m["expires"]=maxi(0,int(m["expires"]))
		for field in ["daily","win_bonus","duration"]:
			if m["terms"].has(field) and not compatible(m["terms"][field],0): m["terms"][field]=0
		var id := int(m["id"])
		ids[id]=true
		serial=maxi(serial,id)
		rows.append(m)
	s["messages"]=rows
	s["serial"]=serial
	for k in s["seen"].keys():
		if not compatible(s["seen"][k],0): s["seen"].erase(k)
	for k in s["salary_by_club"].keys():
		if not compatible(s["salary_by_club"][k],0): s["salary_by_club"].erase(k)
	return s

# NPC identities are never recycled. A peer missing from the active roster is
# retired/archived, not stale; keep that relationship as historical memory.
static func prune_npc_contacts(by_id: Dictionary) -> void:
	for id in by_id:
		var life: Dictionary = by_id[id].get("career_life",{})
		for key in ["relations","social_bonds"]:
			var records = life.get(key,{})
			if not records is Dictionary: continue
			for other in records.keys():
				if str(other)==str(id) or str(other).is_empty(): records.erase(other)

# These defaults are scalars. No mutable child is shared between players.
const BOND_DEFAULTS := {"trust":40,"tension":0,"games":0,"wins":0,"conflicts":0,"last_day":0,"cooldown":0,"since":0,"status":"CONTACT"}
const BOND_STATES := ["CONTACT","FRIEND","FORMER"]

static func normalize_npc_contacts(by_id: Dictionary) -> void:
	for id in by_id:
		var life: Dictionary = by_id[id]["career_life"]
		# Empty life is initialized by LivingWorld, not by the save schema.
		if life.is_empty(): continue
		fill(life,{"relations":{},"social_bonds":{}})
		# Prune while repairing, without building two extra key arrays per NPC.
		var owner:=str(id)
		var relations: Dictionary=life["relations"]
		for other in relations.keys():
			var raw: Variant=relations[other]
			if str(other)==owner or str(other).is_empty() or not compatible(raw,0) or int(raw)==0: relations.erase(other)
			else: relations[other]=clampi(int(raw),-10,10)
		var bonds: Dictionary=life["social_bonds"]
		for other in bonds.keys():
			var row: Variant=bonds[other]
			if not row is Dictionary or str(other)==owner or str(other).is_empty():
				bonds.erase(other)
				continue
			if row.is_read_only():
				row=row.duplicate(true)
				bonds[other]=row
			_normalize_bond(row)

static func _normalize_bond(row: Dictionary) -> void:
	# Read each numeric field once. Keep the insertion order of BOND_DEFAULTS
	# for missing keys, and leave all imported extension fields untouched.
	for key in BOND_DEFAULTS:
		var value: Variant=row.get(key)
		if key=="status":
			if not value is String or value not in BOND_STATES: row[key]="CONTACT"
			continue
		var n: int=int(value) if (value is float or value is int) and is_finite(float(value)) else BOND_DEFAULTS[key]
		if key=="trust" or key=="tension": row[key]=clampi(n,0,100)
		elif key=="wins": row[key]=clampi(n,0,row["games"])
		else: row[key]=maxi(n,0)

static func _bond_priority(row: Dictionary) -> int:
	match str(row["status"]):
		"FRIEND": return 2
		"FORMER": return 1
	return 0

# Only for disjoint records from the private JSON loader. Public normalization
# still accepts shared and caller-owned dictionaries, and uses the serial path.
# Contact cleanup touches one profile at a time. Sorting happens in a separate
# phase after every profile has been repaired, with a read-only graph.
class ContactBatch:
	var owners: Dictionary={}
	var sorted: Dictionary={}
	var freeze: Array[Dictionary]=[]
	var cleaned:=false
	var complete:=false

static func _ordered_contacts(id: String,by_id: Dictionary,batch: ContactBatch,compact: bool) -> bool:
	var life: Dictionary=by_id[id].career_life
	if life.is_empty(): return true
	var links: Dictionary=life.social_bonds
	var share:=compact and by_id[id].get("id") is String
	var result: Dictionary={}
	var ordered: Array=[]
	for other in links:
		var row: Dictionary=links[other]
		if not by_id.has(other):
			# Historical peers are retained first, in their original order.
			result[other]=row
			continue
		var peer: Dictionary=by_id[other]
		var reverse: Variant=peer.career_life.get("social_bonds",{}).get(id)
		# Check both directions for missing links, compare each pair once.
		# Any asymmetric data must take the original merge/repair path.
		if not reverse is Dictionary: return false
		if id<other:
			if row!=reverse: return false
			# Both directions already have all nine normalized scalar fields.
			# Only reuse exact records, retaining order and imported extensions.
			# Keep the source graph writable until every batch has succeeded.
			if share and row.size()==BOND_DEFAULTS.size() and peer.get("id") is String and row.keys()==reverse.keys():
				row=reverse
				batch.freeze.append(row)
		var key:=id+"/"+str(other) if id<other else str(other)+"/"+id
		ordered.append([-_bond_priority(row),-int(row.games),-int(row.last_day),key,other,row])
	# Filtering the global edge order to one owner's links is identical to
	# sorting just those links by the very same (unique) canonical pair key.
	ordered.sort()
	for edge in ordered:
		var other: String=edge[4]
		result[other]=edge[5]
	batch.sorted[id]=result
	return true

static func _contact_batches(by_id: Dictionary,compact: bool) -> bool:
	var batches: Array[ContactBatch]=[]
	for id in by_id:
		if batches.is_empty() or batches[-1].owners.size()>=24:
			batches.append(ContactBatch.new())
		batches[-1].owners[id]=by_id[id]
	var clean:=func(i: int):
		normalize_npc_contacts(batches[i].owners)
		batches[i].cleaned=true
	var lanes:=mini(6,OS.get_processor_count()-2)
	var group:=WorkerThreadPool.add_group_task(clean,batches.size(),lanes,false,"Restore NPC contacts")
	if group>=0: WorkerThreadPool.wait_for_group_task_completion(group)
	for batch in batches:
		if not batch.cleaned: normalize_npc_contacts(batch.owners)
	var order:=func(i: int):
		var batch:=batches[i]
		for id in batch.owners:
			if "/" in id or not _ordered_contacts(id,by_id,batch,compact): return
		batch.complete=true
	group=WorkerThreadPool.add_group_task(order,batches.size(),lanes,false,"Order NPC contacts")
	if group>=0: WorkerThreadPool.wait_for_group_task_completion(group)
	for batch in batches:
		if not batch.complete:
			batches.clear()
			reconcile_npc_bonds(by_id,true,true)
			return false
	for batch in batches:
		for row in batch.freeze: row.make_read_only()
		for id in batch.sorted:
			by_id[id].career_life.social_bonds=batch.sorted[id]
	return compact

# Chemistry is a separate graph. Only pass the fields its migration consumes,
# never the growing career or a mutable roster to a background task.
static func _restore_graphs(c: Dictionary,by_id: Dictionary,compact: bool) -> bool:
	var graph: Dictionary={Chemistry.FIELD:c.get(Chemistry.FIELD,{}),Chemistry.BALANCE_KEY:c.get(Chemistry.BALANCE_KEY,0),"day":c.day}
	var task:=WorkerThreadPool.add_task(Chemistry.normalize.bind(graph),false,"Restore teammate chemistry")
	var shared:=_contact_batches(by_id,compact)
	if task<0 or WorkerThreadPool.wait_for_task_completion(task)!=OK:
		Chemistry.normalize(c)
		return shared
	c[Chemistry.FIELD]=graph[Chemistry.FIELD]
	c[Chemistry.BALANCE_KEY]=graph[Chemistry.BALANCE_KEY]
	return shared


# The sort key ends at the unique canonical pair. Payload objects are never
# compared, even for equal priorities/counters/dates. A native lexicographic
# sort therefore has exactly the former deterministic tie-breaker.
enum Bond { PRIORITY, GAMES, DAY, KEY, A, B, ROW }

static func reconcile_npc_bonds(by_id: Dictionary,detached: bool=false,normalized_json: bool=false) -> void:
	var edges: Dictionary={}
	var archived: Dictionary={}
	for id in by_id:
		var life: Dictionary=by_id[id]["career_life"]
		var stored: Variant=life.get("social_bonds",{})
		var retained: Dictionary={}
		if stored is Dictionary:
			for other in stored:
				var row: Variant=stored[other]
				if not by_id.has(str(other)):
					if row is Dictionary: retained[str(other)]=row.duplicate(true)
					continue
				if not row is Dictionary: continue
				var a := str(id) if str(id)<str(other) else str(other)
				var b := str(other) if a==str(id) else str(id)
				var key := a+"/"+b
				if not edges.has(key):
					edges[key]=[0,0,0,key,a,b,row.duplicate(true)]
				else:
					var previous: Dictionary=edges[key][Bond.ROW]
					if int(row["last_day"])>int(previous["last_day"]):
						edges[key][Bond.ROW]=row.duplicate(true)
					elif int(row["last_day"])==int(previous["last_day"]):
						# Owned JSON has just passed normalize_npc_contacts: counters are
						# ints and wins <= games. Equal canonical pairs merge to themselves.
						# Retain the same sorted rebuild and independent deep copies.
						if normalized_json and row.size()==BOND_DEFAULTS.size() and row==previous:
							continue
						previous["trust"]=mini(int(previous["trust"]),int(row["trust"]))
						previous["tension"]=maxi(int(previous["tension"]),int(row["tension"]))
						previous["cooldown"]=maxi(int(previous["cooldown"]),int(row["cooldown"]))
						previous["games"]=maxi(int(previous["games"]),int(row["games"]))
						previous["wins"]=mini(int(previous["games"]),maxi(int(previous["wins"]),int(row["wins"])))
						previous["conflicts"]=maxi(int(previous["conflicts"]),int(row["conflicts"]))
						if row["status"]=="FORMER" or previous["status"]=="FORMER": previous["status"]="FORMER"
						elif row["status"]!=previous["status"]: previous["status"]="CONTACT"
		# JSON rows have no aliases. On owned loads release each consumed
		# adjacency list immediately, rather than pinning the whole graph.
		if detached:
			if not life.is_empty(): life["social_bonds"]=retained
		else:
			archived[str(id)]=retained
	var ordered := edges.values()
	edges.clear()
	for edge in ordered:
		var row: Dictionary=edge[Bond.ROW]
		edge[Bond.PRIORITY]=-_bond_priority(row)
		edge[Bond.GAMES]=-int(row["games"])
		edge[Bond.DAY]=-int(row["last_day"])
	ordered.sort()
	if not detached:
		for id in by_id:
			var life: Dictionary=by_id[id]["career_life"]
			if not life.is_empty(): life["social_bonds"]=archived.get(str(id),{})
	for edge in ordered:
		var a: String=edge[Bond.A]
		var b: String=edge[Bond.B]
		if not by_id.has(a) or not by_id.has(b): continue
		var al: Dictionary=by_id[a]["career_life"]
		var bl: Dictionary=by_id[b]["career_life"]
		if al.is_empty() or bl.is_empty(): continue
		# The merged row is already a private deep copy. Transfer it to
		# one endpoint and clone only for the independent opposite view.
		al["social_bonds"][b]=edge[Bond.ROW]
		bl["social_bonds"][a]=edge[Bond.ROW].duplicate(true)
