extends RefCounted
const WorldLinks=preload("res://scripts/save_manager/world_links.gd")
const ChemistryRestore=preload("res://scripts/career_chemistry_restore.gd")
const MatchIdentities=preload("res://scripts/save_manager/match_identity_snapshot.gd")

# Development replaces a whole daily sample, including for late settlements.
# Form only appends events. Keep both arrays mutable and private to each owner.
const NpcPages=preload("res://scripts/npc_history_pages.gd")
const DIARIES := {"development":"history_v1","condition":"history"}
const TRAINING_WINDOWS := ["matches","recent_matches"]
const TRAINING_NUMBERS := ["day","rating","k","d","ow","ol"]
const REPUTATION := "community_reputation_history"
const REPUTATION_NUMBERS := ["day","before","after","delta"]
enum RowKind { DIARY, TRAINING, REPUTATION_EVENT, RANKED }

# Only the disk owner submits freshly decoded, independent JSON profiles.
# Always join even on a failed digest or a truncated later section. Workers
# own detached batches; none can see the live roster or the growing array.
class Restore:
	# Only ordinary JSON leaves can be shared. A read-only parent alone says
	# nothing about a nested dictionary, array or an imported custom field.
	static func _scalar_fields(data: Dictionary) -> bool:
		for key in data:
			if not key is String or typeof(data[key])>TYPE_STRING: return false
		return true

	# Only completed NPC score lines. Highlights and extension data can
	# contain mutable subtrees even under a read-only Dictionary.
	static func ranked_sample(row: Dictionary) -> bool:
		var id: Variant=row.get("id")
		if not id is String or not id.begins_with("npc_") or not row.get("won") is bool: return false
		if not row.get("profile_match_id",row.get("prehistory_id")) is String: return false
		return row.has_all(["map","day","rounds","kills","deaths","rating","elo_before","elo_after"]) and _scalar_fields(row)

	# Production samples have string-typed keys and are sealed by their
	# producers. JSON cannot carry either property. Validate imported rows
	# once before giving them that same in-memory representation.
	static func _loaded_sample(row: Dictionary,previous: Variant,schemas: Dictionary={}) -> Dictionary:
		for key in row:
			if not key is String: return row
			var cell: Variant=row[key]
			if typeof(cell)<=TYPE_STRING: continue
			if key not in ["attributes","maps"] or not cell is Dictionary or not _scalar_fields(cell): return row
		var sample: Dictionary[String,Variant]={}
		# Decoded JSON allocates repeated key strings. Reuse just the keys of
		# matching schemas within this private diary, never mutable rows.
		if schemas.is_empty(): schemas["row"]=row.keys()
		if row.keys()==schemas.row:
			for field in schemas.row: sample[field]=row[field]
		else:
			sample.assign(row)
		for key in ["attributes","maps"]:
			var value: Variant=sample.get(key)
			if not value is Dictionary: continue
			if previous is Dictionary and previous.is_read_only() and previous.get(key)==value:
				sample[key]=previous[key]
			else:
				if not schemas.has(key): schemas[key]=value.keys()
				elif not value.is_typed() and value.keys()==schemas[key]:
					var block: Dictionary={}
					for field in schemas[key]: block[field]=value[field]
					value=block
					sample[key]=block
				value.make_read_only()
		sample.make_read_only()
		return sample

	# Only the scalar record produced by TrainingPlan.observe is immutable.
	# A read-only extension may still contain mutable arrays or dictionaries.
	static func training_sample(row: Dictionary) -> bool:
		if row.size()!=9 or not row.get("id") is String or not row.get("won") is bool or not row.get("opening_known") is bool: return false
		for key in TRAINING_NUMBERS:
			var value: Variant=row.get(key)
			if not (value is int or value is float): return false
		return true

	static func _seal_training(training: Dictionary) -> void:
		var matches: Variant=training.get("matches")
		for field in TRAINING_WINDOWS:
			var rows: Variant=training.get(field)
			if not rows is Array or rows.is_read_only(): continue
			var offset: int=matches.size()-rows.size() if field=="recent_matches" and matches is Array else -1
			for i in rows.size():
				var row: Variant=rows[i]
				if not row is Dictionary or not training_sample(row): continue
				row.make_read_only()
				# JSON loses the link between the two windows. Reuse an exact
				# suffix entry only, preserving types, order and late results.
				if offset<0: continue
				var original: Variant=matches[offset+i]
				if original is Dictionary and original.is_read_only() and original==row and var_to_bytes(original)==var_to_bytes(row):
					rows[i]=original

	static func reputation_sample(row: Dictionary) -> bool:
		if row.size()!=5 or not row.get("reason") is String: return false
		for key in REPUTATION_NUMBERS:
			var value: Variant=row.get(key)
			if not (value is int or value is float): return false
		return true

	static func _seal_reputation(rows: Array) -> void:
		if rows.is_read_only(): return
		for row in rows:
			if row is Dictionary and not row.is_read_only() and reputation_sample(row):
				row.make_read_only()

	# Only on the detached, parsed roster. Never freeze live caller-owned
	# imports during a save, or affect the standalone JSON/NRZ readers.
	static func seal_loaded(person: Dictionary) -> void:
		var training: Variant=person.get("adaptive_training")
		if training is Dictionary: _seal_training(training)
		var reputation: Variant=person.get(REPUTATION)
		if reputation is Array: _seal_reputation(reputation)
		for key in DIARIES:
			var parent: Variant=person.get(key)
			if not parent is Dictionary: continue
			var rows: Variant=parent.get(DIARIES[key])
			if not rows is Array or rows.is_read_only(): continue
			var previous: Variant=null
			var schemas: Dictionary={}
			for i in rows.size():
				var row: Variant=rows[i]
				if not row is Dictionary or row.is_read_only(): continue
				previous=_loaded_sample(row,previous,schemas)
				rows[i]=previous

	var pending: Array[int]=[]
	var received:=false
	var compact:=false
	var live:=false
	# Non-null only after every live field was processed and the reader
	# accepted the complete stream, including its final digest.
	var identity_blocks: MatchIdentities.PackedBoards
	var chemistry: ChemistryRestore

	func submit(players: Array) -> void:
		received=true
		var prepare:=func(i: int):
			var person: Variant=players[i]
			if not person is Dictionary: return
			if compact:
				# Older files contain complete rows. Move their eligible prefix
				# into the same representation as a newly loaded page.
				NpcPages.roll_profile(person,true,live)
				var history: Variant=person.get("history")
				if history is Array:
					for row in history:
						if row is Dictionary and not row.is_read_only() and ranked_sample(row):
							row.make_read_only()
			else:
				for branch in DIARIES:
					var parent: Variant=person.get(branch)
					if parent is Dictionary: NpcPages.expand(parent,DIARIES[branch])
			seal_loaded(person)
		if players.size()>=2 and OS.get_processor_count()>=4 and not OS.has_feature("web") and WorkerThreadPool.get_caller_task_id()==-1:
			if pending.size()>=3: WorkerThreadPool.wait_for_group_task_completion(pending.pop_front())
			var group:=WorkerThreadPool.add_group_task(prepare,players.size(),mini(4,players.size()),false,"Career history")
			if group>=0:
				pending.append(group)
				return
		for i in players.size(): prepare.call(i)

	func finish(parsed: Dictionary) -> void:
		if not received and parsed.get("faceit_players") is Array: submit(parsed.faceit_players)
		var generations: Variant=parsed.get("npc_generations")
		if generations is Dictionary and generations.get("retired") is Dictionary:
			submit(generations.retired.values())
		for group in pending: WorkerThreadPool.wait_for_group_task_completion(group)
		pending.clear()

static func _copy_rows(rows: Array,kind: RowKind=RowKind.DIARY) -> Array:
	var copy:=rows.duplicate()
	if kind==RowKind.DIARY and rows.size()>=64 and ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"frozen_history_v1"):
		if ClassDB.class_call_static(&"NRNativeCoreV1",&"frozen_history_v1",rows)==true: return copy
	for i in rows.size():
		var row: Variant=rows[i]
		if row is Dictionary and row.is_read_only():
			if kind==RowKind.TRAINING:
				if Restore.training_sample(row): continue
			elif kind==RowKind.REPUTATION_EVENT:
				if Restore.reputation_sample(row): continue
			elif kind==RowKind.RANKED:
				if Restore.ranked_sample(row): continue
			elif row.get_typed_key_builtin()==TYPE_STRING: continue
		if row is Dictionary or row is Array: copy[i]=row.duplicate(true)
	return copy

static func profile(person: Dictionary,periodic: bool=false) -> Dictionary:
	var source:=person
	var histories: Dictionary={}
	for key in DIARIES:
		var parent: Variant=person.get(key)
		if not parent is Dictionary: continue
		var field: String=DIARIES[key]
		var rows: Variant=parent.get(field)
		if not rows is Array or rows.is_empty(): continue
		if histories.is_empty(): source=person.duplicate()
		histories[key]=rows
		source[key]=parent.duplicate()
		source[key][field]=[]
	var training: Variant=person.get("adaptive_training")
	var windows: Dictionary={}
	if training is Dictionary:
		for field in TRAINING_WINDOWS:
			var rows: Variant=training.get(field)
			if not rows is Array or rows.is_empty(): continue
			if windows.is_empty():
				if histories.is_empty(): source=person.duplicate()
				source["adaptive_training"]=training.duplicate()
			windows[field]=rows
			source["adaptive_training"][field]=[]
	var reputation: Variant=person.get(REPUTATION)
	var has_reputation: bool=reputation is Array and not reputation.is_empty()
	if has_reputation:
		if is_same(source,person): source=person.duplicate()
		source[REPUTATION]=[]
	var ranked: Variant=person.get("history")
	var has_ranked: bool=ranked is Array and not ranked.is_empty()
	if has_ranked:
		if is_same(source,person): source=person.duplicate()
		source["history"]=[]
	var life: Variant=person.get("career_life") if periodic else null
	var links: Variant=life.get(WorldLinks.BONDS) if life is Dictionary else null
	if links is Dictionary and not links.is_empty():
		if is_same(source,person): source=person.duplicate()
		source["career_life"]=life.duplicate()
		source["career_life"][WorldLinks.BONDS]={}
	var owned:=source.duplicate(true)
	if links is Dictionary and not links.is_empty():
		owned["career_life"][WorldLinks.BONDS]=WorldLinks.copy_bonds(links)
	for key in histories:
		owned[key][DIARIES[key]]=_copy_rows(histories[key])
	for field in windows:
		owned["adaptive_training"][field]=_copy_rows(windows[field],RowKind.TRAINING)
	if has_reputation: owned[REPUTATION]=_copy_rows(reputation,RowKind.REPUTATION_EVENT)
	if has_ranked: owned["history"]=_copy_rows(ranked,RowKind.RANKED)
	return owned

# Used only by the periodic writer, after joining the preceding write.
# No live player references or save metadata are retained. The comparison
# includes nested values and their types, even for an in-place correction
# under the same ID. Reordering the roster can only cause extra copies.
class Roster:
	const LIMIT:=2048
	const CHUNK:=64
	var previous: Array=[]
	var reused:=0
	var helpers:=0

	func clear() -> void:
		previous=[]
		reused=0
		helpers=0

class Slice:
	var live: Array
	var prior: Array
	var owned: Array
	var reused:=0
	var task:=-1

# Only this task writes its slice. In particular, never populate a shared
# Godot Array concurrently, even through disjoint indices.
static func _capture_slice(job: Slice) -> void:
	var owned:=job.live.slice(0,0)
	var hits:=0
	# Consume the private slice in roster order. pop_back releases stale
	# profiles as we go, including for typed arrays that cannot store null.
	job.prior.reverse()
	for i in job.live.size():
		var person: Variant=job.live[i]
		var previous: Variant=job.prior.pop_back() if not job.prior.is_empty() else null
		if person is Dictionary and previous is Dictionary and person==previous:
			owned.append(previous)
			hits+=1
		else:
			previous=null
			var copy: Variant=profile(person,true) if person is Dictionary else _copy_person(person)
			# Deep-copy the packed columns first: read-only page dictionaries do
			# not make their PackedArrays immutable. This snapshot belongs only
			# to the periodic writer, and its encoder rechecks every byte.
			if copy is Dictionary: NpcPages.seal_snapshot_pages(copy)
			owned.append(copy)
	job.owned=owned
	job.reused=hits

# Synchronous fork/join at a settled save point. Do not yield or pass
# live data to the asynchronous writer. Only the owner assembles output.
static func capture(cache: Roster,players: Array,parallel: bool=true) -> Array:
	var count:=players.size()
	cache.reused=0
	cache.helpers=0
	var lanes:=1
	if parallel and count>=4*Roster.CHUNK and not OS.has_feature("web") and OS.get_processor_count()>=4 and WorkerThreadPool.get_caller_task_id()==-1:
		lanes=4
		if count>=16*Roster.CHUNK and OS.get_environment("NR_LEGACY_AUTOSAVE")!="1":
			# Leave capacity for the clock and the OS. Small rosters retain
			# the four-way split and high cache hit rates stay serial.
			lanes=clampi(OS.get_processor_count()-3,4,8)
	var width:=maxi(1,ceili(float(count)/lanes))
	var jobs: Array[Slice]=[]
	for first in range(0,count,width):
		var job:=Slice.new()
		job.live=players.slice(first,first+width)
		job.prior=cache.previous.slice(first,mini(first+width,count))
		jobs.append(job)
	cache.previous=[]
	for i in jobs.size():
		var job:=jobs[i]
		if i+1<jobs.size():
			job.task=WorkerThreadPool.add_task(_capture_slice.bind(job),true,"Autosave NPC profiles")
		if job.task<0: _capture_slice(job)
		else: cache.helpers+=1
	var result:=players.slice(0,0)
	for job in jobs:
		if job.task>=0: WorkerThreadPool.wait_for_task_completion(job.task)
		if job.owned.size()!=job.live.size():
			job.owned=job.live.duplicate(true)
			job.reused=0
		result.append_array(job.owned)
		cache.reused+=job.reused
	cache.previous=result.slice(0,mini(count,Roster.LIMIT))
	return result

static func career(source: Dictionary,cache: Roster=null) -> Dictionary:
	var players: Variant=source.get("faceit_players")
	var generations: Variant=source.get("npc_generations")
	var retired: Variant=generations.get("retired") if generations is Dictionary else null
	var detached:=source.duplicate()
	if players is Array: detached["faceit_players"]=[]
	if retired is Dictionary:
		detached["npc_generations"]=generations.duplicate()
		detached["npc_generations"]["retired"]={}
	var owned:=detached.duplicate(true)
	if players is Array and cache!=null:
		# When the preceding capture hit most slots, joining workers can
		# cost more than comparing those rows on the owner thread.
		var parallel: bool=cache.reused*4<players.size()*3
		owned["faceit_players"]=capture(cache,players,parallel)
	elif players is Array:
		var roster: Array=players.duplicate()
		for i in players.size(): roster[i]=_copy_person(players[i])
		owned["faceit_players"]=roster
	if retired is Dictionary:
		var archive: Dictionary=retired.duplicate()
		for id in retired: archive[id]=_copy_person(retired[id])
		owned["npc_generations"]["retired"]=archive
	return owned

static func _copy_person(person: Variant) -> Variant:
	if person is Dictionary: return profile(person)
	if person is Array: return person.duplicate(true)
	return person
