extends RefCounted

# Both observers append one new match and one unique string key in order.
# In this exact shape the existing keys prove uniqueness without allocating
# and populating a second dictionary. A reordered, partial or legacy index
# must still go through the full comparison in _compact_diary.
static func _ordered_diary_ids(diary: Array,ids: Dictionary) -> bool:
	if ids.size()!=diary.size(): return false
	var i:=0
	for key in ids:
		if not key is String or key.is_empty() or key=="0": return false
		var flag: Variant=ids[key]
		if not flag is bool or not flag: return false
		var row: Variant=diary[i]
		if not row is Dictionary: return false
		var recorded: Variant=row.get("id")
		if not recorded is String or recorded!=key: return false
		i+=1
	return i==diary.size()

# Disk-only removal of optional, exactly reproducible caches. The authoritative
# diaries are never edited. Keep the existing JSON/NRZ formats and old readers:
# both training systems already rebuild absent indexes and recent windows.
static func _compact_diary(data: Dictionary, diary_key: String, ids_key: String, recent_key: String) -> Dictionary:
	var diary: Variant=data.get(diary_key)
	if not diary is Array: return data
	var recent: Variant=data.get(recent_key)
	# If the window equals the entire diary, filtering the diary for any date
	# produces exactly the same observations, including historical reports.
	# Retain partial/nonmatching windows: late results can change their scope.
	var drop_recent: bool=recent is Array and recent.size()==diary.size() and recent==diary
	var drop_ids:=false
	var ids: Variant=data.get(ids_key)
	if ids is Dictionary and _ordered_diary_ids(diary,ids):
		drop_ids=true
	elif ids is Dictionary:
		var expected: Dictionary={}
		var valid:=true
		for row in diary:
			if not row is Dictionary:
				valid=false
				break
			var id:=str(row.get("id",""))
			if not id.is_empty() and id!="0": expected[id]=true
		drop_ids=valid and expected==ids
	if not drop_ids and not drop_recent: return data
	var out:=data.duplicate()
	if drop_ids: out.erase(ids_key)
	if drop_recent: out.erase(recent_key)
	return out

static func _profile(profile: Dictionary) -> Dictionary:
	var out:=_compact_diary(profile,"dm_coach_matches","dm_coach_match_ids","dm_coach_recent_matches")
	var training: Variant=profile.get("adaptive_training")
	if training is Dictionary:
		var compact:=_compact_diary(training,"matches","match_ids","recent_matches")
		if not is_same(compact,training):
			if is_same(out,profile): out=profile.duplicate()
			out["adaptive_training"]=compact
	return out

# Only shallow replacement branches are allocated on the save worker.
# The large immutable prehistory and cold pages retain reference identity.
static func checkpoint(career: Dictionary) -> Dictionary:
	var out:=_profile(career)
	var roster: Variant=career.get("faceit_players")
	if roster is Array:
		var copy: Array=[]
		var changed:=false
		for i in range(roster.size()):
			var person: Variant=roster[i]
			if not person is Dictionary: continue
			var compact:=_profile(person)
			if is_same(compact,person): continue
			if not changed:
				copy=roster.duplicate()
				changed=true
			copy[i]=compact
		if changed:
			if is_same(out,career): out=career.duplicate()
			out["faceit_players"]=copy
	return out

# JSON cannot preserve reference identity. Reconnect equal observer-local
# records after parsing, like the live encounter writer already does.
# Keep any nonidentical/malformed row untouched. Never share across observers,
# accounts or different events, and never reconstruct unseen information.
static func relink_knowledge(career: Dictionary) -> void:
	var knowledge: Variant=career.get("identity_knowledge_v1")
	if not knowledge is Dictionary: return
	for local in knowledge.values():
		if local is Dictionary: relink_observer(local)

static func relink_observer(local: Dictionary) -> void:
	for branch in ["_ranked_familiar_baseline","_ranked_reply_baseline"]:
		var histories: Variant=local.get(branch)
		if not histories is Dictionary: continue
		for memory in histories.values(): relink_memory(memory)

static func relink_memory(memory: Variant) -> void:
	if not memory is Dictionary: return
	var days: Variant=memory.get("days")
	var events: Variant=memory.get("events")
	if not days is Dictionary or not events is Dictionary or days.is_read_only(): return
	for date in days:
		var row: Variant=days[date]
		if not row is Dictionary: continue
		var event: Variant=row.get("event")
		if not event is String or event.is_empty(): continue
		var original: Variant=events.get(event)
		if original is Dictionary and not is_same(original,row) and original==row:
			days[date]=original
