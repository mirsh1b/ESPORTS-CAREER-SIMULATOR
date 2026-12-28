extends RefCounted

# Reserved observer-local branch in the stage-6 knowledge graph. Only archive
# references are stored, not another copy of match or identity evidence.
const DiaryPages=preload("res://scripts/career_encounter_pages.gd")
const Encounters=preload("res://scripts/identity_encounters.gd")
const Suspicion=preload("res://scripts/identity_account_suspicion.gd")
const Refs=preload("res://scripts/identity_encounter_refs.gd")
const SimBatch=preload("res://scripts/simulation_batches.gd")
const FIELD:="identity_knowledge_v1"
const BRANCH:="_ranked_encounters"
const REPLY_BRANCH:="_ranked_reply_baseline"
const FAMILIAR_BRANCH:="_ranked_familiar_baseline"
const WINDOW:=Refs.WINDOW # existing recent-match window, now per physical observer

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _event(value: Variant) -> bool:
	return value is String and value.is_valid_int() and int(value)>0 and str(int(value))==value

static func _person(value: Variant) -> bool:
	return value is String and (value=="you" or (value.begins_with("npc_") and not value.begins_with("npc_alt_") and value.length()>4 and value==value.strip_edges()))

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and absf(float(value))<=9007199254740991.0 and floor(float(value))==float(value)

static func _settled(row: Dictionary) -> bool:
	for key in ["elo_before","elo_after","elo_delta_actual"]:
		if not _integer(row.get(key)): return false
	return int(row["elo_before"])>=0 and int(row["elo_after"])>=0 and int(row["elo_after"])-int(row["elo_before"])==int(row["elo_delta_actual"])

static func _refs(raw: Variant) -> Array:
	return Refs.normalize(raw)

# Only used synchronously inside remember_settled. The two consumers
# read teammate evidence, never opponents. Share the authenticated rows
# for reading and copy each compact sample before storing it in a diary.
static func _team_view(prepared: Dictionary,observer: String) -> Dictionary:
	var own: String=prepared["operators"].get(observer,"")
	if own.is_empty(): return {}
	var source: Dictionary=prepared["accounts"]
	var side: int=source[own]["team"]
	var teammates: Dictionary={}
	for uid in source:
		if uid!=own and source[uid]["team"]==side: teammates[uid]=source[uid]
	return {"accounts":teammates,"map":prepared["map"],"own_team":side}

# Called after archive Elo recording, never on a reservation or preview. A
# single match is authenticated once, then remembered by exactly its ten
# physical participants. No roster scan, owner lookup or additional RNG.
static func remember_settled(c: Dictionary,event: String) -> bool:
	if c.is_read_only() or not _event(event) or bool(c.get("_world_generation_active",false)): return false
	var archive:=_dict(c.get("profile_match_archive"))
	var card:=_dict(_dict(archive.get("maps")).get(event))
	var stamps:=_dict(_dict(archive.get("identity_by_match")).get(event))
	var day: Variant=card.get("day")
	var board: Variant=card.get("scoreboard")
	if not _integer(day) or int(day)<1 or int(day)>2147483647 or not board is Array or board.size()!=10 or stamps.size()!=10: return false
	var a: Variant=card.get("our_score")
	var b: Variant=card.get("enemy_score")
	if not _integer(a) or not _integer(b) or int(a)<0 or int(b)<0 or int(a)+int(b)<=0: return false
	var people: Dictionary={}
	for raw in board:
		if not raw is Dictionary or not _settled(raw): return false
		var id: Variant=raw.get("id")
		if not id is String: return false
		var stamp:=_dict(stamps.get(id))
		var operator: Variant=stamp.get("operator_id")
		var slot: Variant=stamp.get("slot")
		if not _person(operator) or people.has(operator) or not slot is String or slot.is_empty(): return false
		if id=="you":
			if operator!="you": return false
		elif id.begins_with("npc_alt_"):
			var parts: PackedStringArray=id.split("_")
			if parts.size()!=4 or operator!="npc_"+parts[2] or slot!=id: return false
		elif operator!=id or slot!=id: return false
		people[operator]=true
	# All current and overlapping prior boards are decoded at most once
	# during this settlement. No cache survives a save, transfer or match.
	var prepared:=Encounters._prepare_match(c,event,int(day))
	if prepared.is_empty(): return false
	var decoded: Dictionary={}
	decoded[event]=prepared
	var has_dialogue:=_dict(archive.get("dialogue_by_match")).has(event)
	var compact_rows: Dictionary={}
	var root: Variant=c.get(FIELD,{})
	if not root is Dictionary or root.is_read_only(): return false
	var changed:=false
	for observer in people:
		var local: Variant=root.get(observer,{})
		if not local is Dictionary or local.is_read_only(): continue
		var old: Variant=local.get(BRANCH,[])
		if not old is Array: continue # preserve malformed knowledge for repair
		var prior_refs:=_refs(old)
		var next:=Refs.with_event(prior_refs,event)
		if next==old: continue
		if not event in old and event in next and (prior_refs.is_empty() or int(event)>int(prior_refs[-1])):
			# The projection is private to this observer and is reused for
			# both their familiar teammate and communication observations.
			var view:=_team_view(prepared,str(observer))
			_compare_encounters(c,str(observer),event,prior_refs,int(day),archive,local,view,decoded,compact_rows,prepared["accounts"])
			if has_dialogue:
				_remember_replies(c,local,str(observer),event,int(day),view)
		local[BRANCH]=next
		root[observer]=local
		changed=true
	if changed: c[FIELD]=root
	return changed

# Read the same canonical string keys in ascending calendar order. Some
# teammate diaries may contain only one or two observations in a 90-day window.
# Dense or legacy-keyed histories keep the original bounded date scan.
static func _sample_dates(days: Dictionary,first: int,past_end: int) -> Array:
	if days.is_empty() or first>=past_end: return []
	if days.size()*4>=past_end-first: return range(first,past_end)
	var dates: Array=[]
	for key in days:
		if not key is String or not key.is_valid_int(): return range(first,past_end)
		var date := int(key)
		if str(date)!=key: return range(first,past_end)
		if date>=first and date<past_end: dates.append(date)
	if dates.size()>1: dates.sort()
	return dates

# Compare actual teammates against at least three earlier observations of
# the same stable account. No operator comparison or hidden skill input.
# A normal change of form or role can create the same weak clues.
static func _compare_encounters(c: Dictionary,observer: String,event: String,old: Array,day: int,archive: Dictionary,local: Dictionary,current: Dictionary,decoded: Dictionary,compact_rows: Dictionary={},score_targets: Dictionary={}) -> void:
	if current.is_empty(): return
	var targets: Dictionary={}
	for uid in current["accounts"]:
		if current["accounts"][uid]["team"]==current["own_team"]: targets[uid]={}
	if targets.is_empty(): return
	# Keep compact observations for every teammate from their first settled encounter.
	# The day map is an inference cache; the event map is the complete lifetime diary.
	var raw_ledger: Variant=local.get(FAMILIAR_BRANCH,{})
	if not raw_ledger is Dictionary or raw_ledger.is_read_only(): return
	var ledger: Dictionary=raw_ledger
	var first_day := maxi(1,day-Suspicion.WINDOW)
	# Reuse the normalized diary within this single observer's settlement.
	# In particular, migrate legacy rows only once before publishing them.
	var histories := {}
	for uid in targets:
		# A first meeting has no retained evidence, but can still overlap a
		# prior archived board and must still create a diary below.
		if not ledger.has(uid): continue
		var retained: Dictionary=_memory_history(DiaryPages.expand(ledger[uid]))
		histories[uid]=retained
		if _newer_sample(retained,day): continue
		var retained_days: Dictionary=retained["days"]
		# Only the live suspicion window is read for inference; older evidence stays stored.
		for date in _sample_dates(retained_days,first_day,day):
			var row: Variant=retained_days.get(str(date))
			if row is Dictionary:
				var clean:=_compact_sample(row,date)
				if not clean.is_empty(): targets[uid][date]=clean
	var maps := _dict(archive.get("maps"))
	var identities := _dict(archive.get("identity_by_match"))
	var matches:=PackedFloat64Array()
	if SimBatch.enabled and old.size()>=4:
		matches=SimBatch.run(old,[SimBatch.ENCOUNTER_OVERLAP,maps,identities,targets,first_day,day])
	var filtered:=not matches.is_empty() and matches[0]==old.size()
	var serial:=int(event)
	for i in range(1,matches.size()) if filtered else range(old.size()):
		var prior: Variant=old[int(matches[i]) if filtered else i]
		if int(prior)>=serial: continue
		# The native filter already checked both day bounds and account
		# overlap. Authentication below is mandatory on either path.
		if not filtered:
			var card:=_dict(maps.get(prior))
			var raw_day: Variant=card.get("day")
			if not _integer(raw_day) or int(raw_day)<first_day or int(raw_day)>=day: continue
			var overlap:=false
			var stamps := _dict(identities.get(prior))
			for key in stamps:
				var stamp: Variant=stamps[key]
				if stamp is Dictionary and targets.has(stamp.get("account_uid","")):
					overlap=true
					break
			if not overlap: continue
		# Preserve reference order: the last shared match on a day wins.
		Encounters._sample_teammates(c,observer,prior,day,decoded,targets,score_targets)
	for uid in targets:
		var retained: Dictionary=histories[uid] if histories.has(uid) else {"days":{},"events":{},"last_day":0}
		if _newer_sample(retained,day): continue
		var retained_days: Dictionary=retained["days"]
		var retained_events: Dictionary=retained["events"]
		var samples: Dictionary=targets[uid]
		var now: Dictionary=current["accounts"][uid]
		if not compact_rows.has(uid): compact_rows[uid]=_compact_sample(now,day)
		var compact: Dictionary=compact_rows[uid].duplicate()
		if compact.is_empty(): continue
		compact["map"]=current["map"]
		compact["event"]=event
		for date in samples:
			var sample: Dictionary=samples[date]
			# Retained rows above are already fresh compact copies. Only
			# authenticated scoreboard samples still have a team field.
			var clean := _compact_sample(sample,int(date)) if sample.has("team") else sample
			if not clean.is_empty():
				retained_days[str(int(date))]=clean
				var archive_key: String="archive_"+str(int(date))
				if not retained_events.has(archive_key):
					clean["event"]=archive_key
					retained_events[archive_key]=clean
		retained_days[str(day)]=compact
		retained_events[event]=compact
		retained["last_day"]=maxi(int(retained.get("last_day",0)),day)
		# Imported dictionaries can mix numeric types and custom fields.
		# Only compact diaries we created, always replacing the entire page
		# so a pending save can keep reading the preceding version.
		var own_book:=not ledger.has(uid) or ledger[uid] is DiaryPages.LiveDiary
		if own_book and not ledger.is_typed() and uid is String and uid.begins_with(DiaryPages.PREFIX):
			ledger[uid]=DiaryPages.compact_live(retained)
		else:
			ledger[uid]=retained
		if samples.size()<3: continue
		var ratings: Array=[]
		var hs_rates: Array=[]
		var roles: Dictionary={}
		var role_count:=0
		for date in samples:
			var sample: Dictionary = samples[date]
			if _comparable_rating(sample,now): ratings.append(float(sample["rating"]))
			if str(current["map"]).is_empty() or sample.get("map")!=current["map"]: continue
			if _valid_headshots(sample): hs_rates.append(float(sample["headshots"])/float(sample["kills"]))
			var role:=str(sample.get("role",""))
			if not role.is_empty():
				roles[role]=int(roles.get(role,0))+1
				role_count+=1
		if ratings.size()>=3:
			ratings.sort()
			var middle:=float(ratings[floori(ratings.size()/2.0)])
			var difference:=absf(float(now["rating"])-middle)
			if difference>=0.65 or difference<=0.20:
				Suspicion.observe(c,observer,str(uid),"ranked:"+event,day,"PERFORMANCE",difference>=0.65)
		var known_role: String=""
		for role in roles:
			if int(roles[role])>=3 and int(roles[role])*4>=role_count*3: known_role=str(role)
		var role_changed: bool=not known_role.is_empty() and not str(now.get("role","")).is_empty() and now["role"]!=known_role
		if hs_rates.size()>=3 and _valid_headshots(now):
			hs_rates.sort()
			var middle:=float(hs_rates[floori(hs_rates.size()/2.0)])
			var difference:=absf(float(now["headshots"])/float(now["kills"])-middle)
			if role_changed or difference>=0.30 or (difference<=0.10 and now.get("role","")==known_role and not known_role.is_empty()):
				Suspicion.observe(c,observer,str(uid),"ranked:"+event,day,"STYLE",role_changed or difference>=0.30)

	# Compact observer-local memories are lifetime records; no age or subject eviction.
	if not ledger.is_empty(): local[FAMILIAR_BRANCH]=ledger
	elif local.has(FAMILIAR_BRANCH): local.erase(FAMILIAR_BRANCH)

# A rare actual reply may be remembered much longer than the ordinary
# twenty recent maps. Store one compact classified response per day/account,
# never full texts, never hidden communication skill, never enemy dialogue.
static func _reply_kind(responses: Variant) -> String:
	if not responses is Array or responses.is_empty(): return ""
	var kind: String=""
	for action in responses:
		var next: String="COOPERATIVE" if action in ["FOCUS","CALM"] else ("HOSTILE" if action in ["RUDE","GRIEF"] else "")
		# A challenge or mixed responses are ambiguous, not evidence.
		if next.is_empty() or (not kind.is_empty() and next!=kind): return ""
		kind=next
	return kind

static func _remember_replies(c: Dictionary,local: Dictionary,observer: String,event: String,day: int,view: Dictionary) -> void:
	if view.is_empty(): return
	var old: Variant=local.get(REPLY_BRANCH,{})
	if not old is Dictionary or old.is_read_only(): return
	var ledger: Dictionary=old
	for uid in view["accounts"]:
		var account: Dictionary=view["accounts"][uid]
		var kind:=_reply_kind(account.get("responses",[]))
		if kind.is_empty(): continue
		var history: Dictionary=_memory_history(ledger.get(uid,[]))
		if _newer_sample(history,day): continue
		var history_days: Dictionary=history["days"]
		var history_events: Dictionary=history["events"]
		if history_events.has(event): continue
		# _sample_dates emits unique dates. Count each directly without
		# building a second day dictionary and a temporary values array.
		var already_today := false
		var counts: Dictionary={"COOPERATIVE":0,"HOSTILE":0}
		for date in _sample_dates(history_days,maxi(1,day-Suspicion.WINDOW),day+1):
			var raw: Variant=history_days.get(str(date))
			if raw is Dictionary and _event(raw.get("event")) and raw.get("kind") in ["COOPERATIVE","HOSTILE"]:
				counts[raw["kind"]]+=1
				if date==day: already_today=true
		var dominant: String="COOPERATIVE" if int(counts["COOPERATIVE"])>=int(counts["HOSTILE"]) else "HOSTILE"
		var total:=int(counts["COOPERATIVE"])+int(counts["HOSTILE"])
		if not already_today and int(counts[dominant])>=3 and int(counts[dominant])*4>=total*3:
			Suspicion.observe(c,observer,str(uid),"ranked:"+event,day,"COMMUNICATION",kind!=dominant)
		var reply_row: Dictionary={"day":day,"event":event,"kind":kind}
		history_events[event]=reply_row
		if not already_today: history_days[str(day)]=reply_row
		history["last_day"]=maxi(int(history.get("last_day",0)),day)
		ledger[uid]=history
	# Compact response memories remain attached to every observer/account for life.
	if not ledger.is_empty(): local[REPLY_BRANCH]=ledger

static func _newer_sample(rows: Variant,day: int) -> bool:
	if rows is Dictionary and rows.get("days") is Dictionary and rows.get("events") is Dictionary:
		return int(rows.get("last_day",0))>day
	if rows is Array:
		for row in rows:
			if row is Dictionary and _integer(row.get("day")) and int(row["day"])>day: return true
	return false

static func _memory_history(value: Variant) -> Dictionary:
	if value is Dictionary and value.get("days") is Dictionary:
		var days: Dictionary=value["days"]
		var events: Dictionary=value.get("events",{}) if value.get("events",{}) is Dictionary else {}
		# Migrate the intermediate day-indexed format without losing retained rows.
		if events.is_empty():
			for raw_day in days:
				var row: Variant=days[raw_day]
				if row is Dictionary:
					var event_id:=str(row.get("event",""))
					if event_id.is_empty(): event_id="legacy_"+str(raw_day)
					events[event_id]=row.duplicate(true)
		var newest:=int(value.get("last_day",0))
		if newest<=0:
			for raw_day in days: newest=maxi(newest,int(str(raw_day)))
		return {"days":days,"events":events,"last_day":newest}
	var days: Dictionary={}
	var events: Dictionary={}
	if value is Array:
		for row in value:
			if row is Dictionary and _integer(row.get("day")) and int(row["day"])>0:
				var date:=str(int(row["day"]))
				days[date]=row.duplicate(true)
				var event_id:=str(row.get("event",""))
				if event_id.is_empty(): event_id="legacy_"+date
				events[event_id]=row.duplicate(true)
	var newest:=0
	for raw_day in days: newest=maxi(newest,int(str(raw_day)))
	return {"days":days,"events":events,"last_day":newest}

static func _rating_value(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0 and float(value)<=5.0

static func _compact_sample(sample: Dictionary,day: int) -> Dictionary:
	if day<1: return {}
	var map_name: Variant=sample.get("map","")
	var role: Variant=sample.get("role","")
	var row: Dictionary={"day":day,"map":map_name if map_name is String and map_name.length()<=80 else "","role":role if role is String and role.length()<=80 else ""}
	if _rating_value(sample.get("rating")) and _integer(sample.get("rating_model_version")) and int(sample["rating_model_version"])>0:
		row["rating"]=float(sample["rating"])
		row["rating_model_version"]=int(sample["rating_model_version"])
	if _valid_headshots(sample):
		row["kills"]=int(sample["kills"])
		row["headshots"]=int(sample["headshots"])
	return row if row.has("rating") or row.has("kills") or not str(row["role"]).is_empty() else {}

static func _comparable_rating(sample: Dictionary,now: Dictionary) -> bool:
	return _rating_value(sample.get("rating")) and _rating_value(now.get("rating")) and _integer(sample.get("rating_model_version")) and _integer(now.get("rating_model_version")) and int(now["rating_model_version"])>0 and int(sample["rating_model_version"])==int(now["rating_model_version"])

static func _valid_headshots(row: Dictionary) -> bool:
	return _integer(row.get("kills")) and _integer(row.get("headshots")) and int(row["kills"])>=8 and int(row["headshots"])>=0 and int(row["headshots"])<=int(row["kills"])

# Detached references for other private observer-local projections. They do
# not authorize access; consumers must still validate the recorded operator.
static func references(c: Dictionary,observer: String) -> Array:
	if not _person(observer): return []
	return _refs(_dict(_dict(c.get(FIELD)).get(observer)).get(BRANCH,[]))

# Merge the old account-local recent history only as a read fallback. The
# original operator is rechecked before a reference can enter the view, so a
# purchased account's old history cannot become the buyer's personal memory.
static func recent_views(c: Dictionary,observer: String,legacy: Array,day: int) -> Array:
	if not _person(observer): return []
	var local:=_dict(_dict(c.get(FIELD)).get(observer))
	var candidates: Array=[]
	for id in _refs(local.get(BRANCH,[])): candidates.append({"profile_match_id":id})
	candidates.append_array(legacy.slice(-WINDOW))
	var by_id: Dictionary={}
	for view in Encounters.recent(c,observer,candidates,day): by_id[view["event"]]=view
	var out: Array=[]
	for id in _refs(by_id.keys()): out.append(by_id[id])
	return out

static func history(c: Dictionary,observer: String,legacy: Array,day: int) -> Array:
	var out: Array=[]
	for view in recent_views(c,observer,legacy,day): out.append({"profile_match_id":view["event"]})
	return out

static func has_encounter(c: Dictionary,observer: String,uid: String,legacy: Array,day: int) -> bool:
	if uid.is_empty(): return false
	for view in recent_views(c,observer,legacy,day):
		if view["accounts"].has(uid): return true
	return false

# Archive pruning already walks retained references. Keep only the existing
# personal recent window; these refs do not authorize any public view.
static func retain(c: Dictionary,used: Dictionary) -> void:
	var root:=_dict(c.get(FIELD))
	for observer in root:
		if not _person(observer): continue
		var raw: Variant=_dict(root[observer]).get(BRANCH)
		if not raw is Array: continue
		# Player/account histories are retained first. If even the entire
		# raw list is already protected, its normalized subset adds nothing.
		# Otherwise keep the normal bounded, sorted legacy repair unchanged.
		var covered:=true
		for id in raw:
			if not id is String or not is_same(used.get(id),true):
				covered=false
				break
		if not covered:
			for id in _refs(raw): used[id]=true
